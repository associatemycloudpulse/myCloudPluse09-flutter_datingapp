import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/di/repository_providers.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/realtime/chat_events.dart';
import '../../../../core/realtime/chat_socket.dart';
import '../../../auth/presentation/viewmodels/session_view_model.dart';
import '../../data/demo_live_fixtures.dart';
import '../../data/repositories/demo_feed_live_repository.dart';
import '../../data/services/agora_live_engine.dart';
import '../../domain/entities/live_stream.dart';
import '../../domain/repositories/live_repository.dart';
import 'live_feed_view_model.dart';
import 'pending_live_start.dart';

class LiveRoomState {
  const LiveRoomState({
    this.stream,
    this.comments = const [],
    this.likes = 0,
    this.viewerCount = 0,
    this.loading = true,
    this.joining = false,
    this.ended = false,
    this.kicked = false,
    this.giftBusy = false,
    this.likedByMe = false,
    this.isHost = false,
    this.remoteUids = const {},
    this.credentials,
    this.error,
    this.statusLabel,
  });

  final LiveStreamCard? stream;
  final List<LiveComment> comments;
  final int likes;
  final int viewerCount;
  final bool loading;
  final bool joining;
  final bool ended;
  final bool kicked;
  final bool giftBusy;
  final bool likedByMe;
  final bool isHost;
  final Set<int> remoteUids;
  final LiveAgoraCredentials? credentials;
  final String? error;
  final String? statusLabel;

  LiveRoomState copyWith({
    LiveStreamCard? stream,
    List<LiveComment>? comments,
    int? likes,
    int? viewerCount,
    bool? loading,
    bool? joining,
    bool? ended,
    bool? kicked,
    bool? giftBusy,
    bool? likedByMe,
    bool? isHost,
    Set<int>? remoteUids,
    LiveAgoraCredentials? credentials,
    String? error,
    String? statusLabel,
    bool clearError = false,
    bool clearStatus = false,
  }) => LiveRoomState(
    stream: stream ?? this.stream,
    comments: comments ?? this.comments,
    likes: likes ?? this.likes,
    viewerCount: viewerCount ?? this.viewerCount,
    loading: loading ?? this.loading,
    joining: joining ?? this.joining,
    ended: ended ?? this.ended,
    kicked: kicked ?? this.kicked,
    giftBusy: giftBusy ?? this.giftBusy,
    likedByMe: likedByMe ?? this.likedByMe,
    isHost: isHost ?? this.isHost,
    remoteUids: remoteUids ?? this.remoteUids,
    credentials: credentials ?? this.credentials,
    error: clearError ? null : (error ?? this.error),
    statusLabel: clearStatus ? null : (statusLabel ?? this.statusLabel),
  );
}

class LiveRoomViewModel extends Notifier<LiveRoomState> {
  LiveRoomViewModel(this.streamId);

  final String streamId;
  static const _uuid = Uuid();

  AgoraLiveEngine? _engine;
  StreamSubscription<ChatEvent>? _socketSub;
  StreamSubscription<Set<int>>? _remoteSub;
  Timer? _heartbeat;
  Timer? _demoPulse;
  var _demoPulseTick = 0;
  var _joinedRest = false;
  var _leaving = false;
  var _cleaned = false;
  void Function()? _releaseKeepAlive;
  late final LiveRepository _repo;
  late final ChatSocket _socket;

  AgoraLiveEngine get engine => _engine ??= AgoraLiveEngine();

  bool _isDemo([LiveStreamCard? stream]) =>
      stream?.isDemo == true || DemoFeedLiveRepository.isDemoId(streamId);

  @override
  LiveRoomState build() {
    // Survive orientation changes — autoDispose was tearing down the room
    // mid-stream and then calling leave() with a disposed Ref.
    final link = ref.keepAlive();
    _releaseKeepAlive = link.close;
    _repo = ref.read(liveRepositoryProvider);
    _socket = ref.read(chatSocketProvider);
    ref.onDispose(() {
      unawaited(_disposeEngineOnly());
    });
    Future.microtask(join);
    return const LiveRoomState();
  }

  Future<void> join() async {
    if (state.joining || _joinedRest) return;
    state = state.copyWith(joining: true, loading: true, clearError: true);
    final me = ref.read(sessionViewModelProvider).value?.userId;

    try {
      final pending = ref.read(pendingLiveStartProvider.notifier).take(streamId);
      final details = pending?.stream ?? await _repo.getStream(streamId);
      var isHost = pending != null || (me != null && me == details.hostId);
      LiveJoinResult? joinResult;
      LiveAgoraCredentials? credentials = pending?.credentials;

      if (isHost) {
        if (credentials == null || !credentials.isJoinable) {
          try {
            credentials = await _repo.renewToken(streamId);
          } catch (_) {
            credentials ??= pending?.credentials;
          }
        }
      } else {
        try {
          joinResult = await _repo.joinStream(streamId);
          credentials = joinResult.credentials;
        } on Failure catch (error) {
          // Host opened their own room without pending start credentials.
          if (error.details.any((d) => d.reason == 'HOST_CANNOT_JOIN')) {
            isHost = true;
            credentials = await _repo.renewToken(streamId);
          } else if (error.details.any((d) => d.reason == 'STREAM_ENDED')) {
            state = state.copyWith(
              stream: details.copyWith(status: 'ended'),
              loading: false,
              joining: false,
              ended: true,
              statusLabel: 'Live ended',
            );
            return;
          } else {
            rethrow;
          }
        }
      }

      final comments = await _repo.listComments(streamId);
      final stream = joinResult?.stream ?? details;
      final viewerCount = joinResult?.viewerCount ?? stream.viewerCount;
      final demo = _isDemo(stream);

      state = state.copyWith(
        stream: stream.copyWith(viewerCount: viewerCount),
        comments: comments,
        viewerCount: viewerCount,
        likes: demo ? (stream.viewerCount ~/ 12).clamp(0, 999) : 0,
        loading: false,
        joining: false,
        isHost: isHost,
        credentials: credentials,
        ended: stream.status == 'ended',
        clearError: true,
        clearStatus: true,
      );
      _joinedRest = true;

      // Demo cards are local. Real Go Live joins socket + Agora (camera/mic).
      if (!demo) {
        _listenSocket(_socket);
        _socket.liveJoin(streamId);
      } else {
        _startDemoPulse();
      }
      _startHeartbeat(_socket);

      final creds = credentials;
      if (!demo && creds != null && creds.isJoinable) {
        engine.onTokenWillExpire = () {
          unawaited(_renewToken());
        };
        _remoteSub?.cancel();
        _remoteSub = engine.remoteUids.listen((uids) {
          if (_cleaned) return;
          state = state.copyWith(remoteUids: uids);
        });
        await engine.join(credentials: creds, asHost: isHost);
        if (!_cleaned) {
          state = state.copyWith(remoteUids: engine.currentRemoteUids);
        }
      }
    } catch (error) {
      state = state.copyWith(
        loading: false,
        joining: false,
        error: error is Failure ? error.message : error.toString(),
      );
    }
  }

  Future<void> leave({bool endAsHost = false}) async {
    if (_leaving || _cleaned) return;
    _leaving = true;
    _cleaned = true;
    _heartbeat?.cancel();
    _demoPulse?.cancel();
    await _socketSub?.cancel();
    await _remoteSub?.cancel();
    _socketSub = null;
    _remoteSub = null;
    final demo = _isDemo(state.stream);
    try {
      if (!demo) {
        _socket.liveLeave(streamId);
      }
      if (endAsHost && state.isHost) {
        await _repo.endStream(streamId);
        try {
          ref.invalidate(liveFeedViewModelProvider);
        } catch (_) {}
      } else if (_joinedRest && !state.isHost) {
        await _repo.leaveStream(streamId);
      }
    } catch (_) {
      // Best-effort leave.
    } finally {
      await _engine?.leave();
      await _engine?.dispose();
      _engine = null;
      _joinedRest = false;
      _leaving = false;
      _releaseKeepAlive?.call();
      _releaseKeepAlive = null;
    }
  }

  Future<void> sendComment(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.ended || state.kicked) return;
    if (!(state.stream?.allowComments ?? true)) {
      state = state.copyWith(statusLabel: 'Comments are disabled');
      return;
    }

    final demo = _isDemo(state.stream);
    if (!demo) {
      _socket.liveComment(streamId, trimmed);
    }
    try {
      final comment = await _repo.sendComment(streamId, trimmed);
      _upsertComment(comment);
    } catch (error) {
      state = state.copyWith(
        error: error is Failure ? error.message : error.toString(),
      );
    }
  }

  Future<void> sendLike() async {
    if (state.ended || state.kicked) return;
    final demo = _isDemo(state.stream);
    // Optimistic UI — fill the heart immediately.
    state = state.copyWith(
      likes: state.likes + 1,
      likedByMe: true,
      clearError: true,
    );
    if (!demo) {
      _socket.liveReaction(streamId);
    }
    try {
      await _repo.sendLike(streamId);
    } catch (error) {
      if (!demo) {
        state = state.copyWith(
          error: error is Failure ? error.message : error.toString(),
        );
      }
    }
  }

  Future<void> sendGift(String giftId, {String? giftName, String? emoji}) async {
    if (state.giftBusy || giftId.isEmpty || state.ended || state.kicked) {
      return;
    }
    if (!(state.stream?.allowGifts ?? true)) {
      state = state.copyWith(statusLabel: 'Gifts are disabled');
      return;
    }
    final demo = _isDemo(state.stream);
    final label = (giftName == null || giftName.isEmpty) ? 'a gift' : giftName;
    final glyph = (emoji == null || emoji.isEmpty) ? '🎁' : emoji;
    final me = ref.read(sessionViewModelProvider).value?.userId ?? 'me';
    // Instant feedback — don't wait on network for demo / UI feel.
    _upsertComment(
      LiveComment(
        id: 'gift_${DateTime.now().microsecondsSinceEpoch}',
        userId: me,
        userName: 'You',
        text: 'sent $label $glyph',
        sentAt: DateTime.now().toUtc(),
      ),
    );
    state = state.copyWith(
      giftBusy: false,
      statusLabel: 'Gift sent',
      clearError: true,
    );
    if (demo) {
      unawaited(
        _repo.sendGift(
          streamId: streamId,
          giftId: giftId,
          idempotencyKey: _uuid.v4(),
          recipientUserId: state.stream?.hostId,
        ),
      );
      return;
    }
    state = state.copyWith(giftBusy: true);
    try {
      await _repo.sendGift(
        streamId: streamId,
        giftId: giftId,
        idempotencyKey: _uuid.v4(),
        recipientUserId: state.stream?.hostId,
      );
      state = state.copyWith(giftBusy: false, statusLabel: 'Gift sent');
    } catch (error) {
      state = state.copyWith(
        giftBusy: false,
        error: error is Failure ? error.message : error.toString(),
      );
      rethrow;
    }
  }

  Future<void> report({required String reason, String? details}) async {
    await _repo.reportStream(
      streamId: streamId,
      reason: reason,
      details: details,
    );
    await leave();
    state = state.copyWith(ended: true, statusLabel: 'Reported');
  }

  void _listenSocket(ChatSocket socket) {
    _socketSub?.cancel();
    _socketSub = socket.events.listen((event) {
      if (_cleaned) return;
      switch (event) {
        case SocketConnected():
          socket.liveJoin(streamId);
        case LiveViewerCountChanged(:final streamId, :final viewerCount):
          if (streamId != this.streamId) return;
          state = state.copyWith(
            viewerCount: viewerCount,
            stream: state.stream?.copyWith(viewerCount: viewerCount),
          );
        case LiveCommentArrived(
          :final streamId,
          :final commentId,
          :final userId,
          :final userName,
          :final text,
          :final timestamp,
          :final userPhotoUrl,
        ):
          if (streamId != this.streamId) return;
          _upsertComment(
            LiveComment(
              id: commentId,
              userId: userId,
              userName: userName,
              text: text,
              sentAt: timestamp,
              userPhotoUrl: userPhotoUrl,
            ),
          );
        case LiveCommentRemovedEvent(:final streamId, :final commentId):
          if (streamId != this.streamId) return;
          state = state.copyWith(
            comments: [
              for (final c in state.comments)
                if (c.id != commentId) c,
            ],
          );
        case LiveReactionArrived(:final streamId):
          if (streamId != this.streamId) return;
          state = state.copyWith(likes: state.likes + 1);
        case LiveGiftArrived(
          :final streamId,
          :final senderName,
          :final giftName,
          :final quantity,
        ):
          if (streamId != this.streamId) return;
          _upsertComment(
            LiveComment(
              id: 'gift_evt_${DateTime.now().microsecondsSinceEpoch}',
              userId: '',
              userName: senderName,
              text: quantity > 1
                  ? 'sent $quantity× $giftName'
                  : 'sent $giftName',
              sentAt: DateTime.now().toUtc(),
            ),
          );
        case LiveEndedEvent(:final streamId):
          if (streamId != this.streamId) return;
          state = state.copyWith(
            ended: true,
            statusLabel: 'Live ended',
            stream: state.stream?.copyWith(status: 'ended'),
          );
          unawaited(engine.leave());
          _heartbeat?.cancel();
        case LiveKicked(:final streamId):
          if (streamId != this.streamId) return;
          state = state.copyWith(
            kicked: true,
            ended: true,
            statusLabel: 'Removed from stream',
          );
          unawaited(leave());
        case LiveSocketError(:final streamId, :final message):
          if (streamId != null && streamId != this.streamId) return;
          state = state.copyWith(error: message);
        default:
          break;
      }
    });
  }

  void _startHeartbeat(ChatSocket socket) {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_cleaned) return;
      final demo = _isDemo(state.stream);
      if (demo) {
        unawaited(_repo.heartbeat(streamId));
        return;
      }
      socket.liveHeartbeat(streamId);
      unawaited(_repo.heartbeat(streamId));
    });
  }

  /// Fake live engagement so testers see views/likes/comments move.
  void _startDemoPulse() {
    _demoPulse?.cancel();
    _demoPulseTick = 0;
    _demoPulse = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_cleaned || state.ended || state.kicked) return;
      _demoPulseTick += 1;
      final bumpViews = 1 + (_demoPulseTick % 4);
      final nextViews = state.viewerCount + bumpViews;
      var nextLikes = state.likes;
      if (_demoPulseTick.isEven) {
        nextLikes += 1 + (_demoPulseTick % 3);
      }
      LiveComment? autoComment;
      if (_demoPulseTick % 2 == 0) {
        final line = DemoLiveFixtures.fakeChatLines[
            _demoPulseTick % DemoLiveFixtures.fakeChatLines.length];
        autoComment = LiveComment(
          id: 'demo_auto_${DateTime.now().microsecondsSinceEpoch}',
          userId: 'bot_$_demoPulseTick',
          userName: line.$1,
          text: line.$2,
          sentAt: DateTime.now().toUtc(),
        );
      }
      state = state.copyWith(
        viewerCount: nextViews,
        likes: nextLikes,
        stream: state.stream?.copyWith(viewerCount: nextViews),
        comments: autoComment == null
            ? null
            : [...state.comments, autoComment],
      );
    });
  }

  Future<void> _renewToken() async {
    try {
      final next = await _repo.renewToken(streamId);
      await engine.renewToken(next.token);
      if (!_cleaned) state = state.copyWith(credentials: next);
    } catch (_) {}
  }

  void _upsertComment(LiveComment comment) {
    if (_cleaned) return;
    if (state.comments.any((c) => c.id == comment.id)) return;
    state = state.copyWith(comments: [...state.comments, comment]);
  }

  Future<void> _disposeEngineOnly() async {
    _heartbeat?.cancel();
    _demoPulse?.cancel();
    await _socketSub?.cancel();
    await _remoteSub?.cancel();
    if (!_cleaned) {
      if (!_isDemo(state.stream)) {
        try {
          _socket.liveLeave(streamId);
        } catch (_) {}
      }
      await _engine?.leave();
    }
    await _engine?.dispose();
    _engine = null;
  }
}

final liveRoomViewModelProvider = NotifierProvider.autoDispose
    .family<LiveRoomViewModel, LiveRoomState, String>(LiveRoomViewModel.new);
