import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../app/config/app_config.dart';
import '../../app/config/environment.dart';
import '../../features/calls/data/models/call_dto.dart';
import '../../features/calls/domain/entities/call.dart';
import '../../features/chat/data/models/chat_dto.dart';
import '../../features/platform/data/api_platform_repository.dart';
import '../di/core_providers.dart';
import '../network/api_endpoints.dart';
import '../network/json.dart';
import '../storage/secure_storage_service.dart';
import 'chat_events.dart';

abstract class ChatSocket {
  Stream<ChatEvent> get events;

  Future<void> connect(String accessToken);

  void disconnect();

  void typing(String conversationId, bool isTyping);

  /// Lobby feed: receive `live:started` / `live:ended`.
  void liveSubscribe();

  void liveUnsubscribe();

  /// Join the stream room after REST `/join` (or as host).
  void liveJoin(String streamId);

  void liveLeave(String streamId);

  void liveHeartbeat(String streamId);

  void liveComment(String streamId, String text);

  void liveReaction(String streamId, {String reaction = 'LIKE'});

  void dispose();
}

class DisabledChatSocket implements ChatSocket {
  final _events = StreamController<ChatEvent>.broadcast();

  @override
  Stream<ChatEvent> get events => _events.stream;

  @override
  Future<void> connect(String accessToken) async {}

  @override
  void disconnect() {}

  @override
  void typing(String conversationId, bool isTyping) {}

  @override
  void liveSubscribe() {}

  @override
  void liveUnsubscribe() {}

  @override
  void liveJoin(String streamId) {}

  @override
  void liveLeave(String streamId) {}

  @override
  void liveHeartbeat(String streamId) {}

  @override
  void liveComment(String streamId, String text) {}

  @override
  void liveReaction(String streamId, {String reaction = 'LIKE'}) {}

  @override
  void dispose() {
    _events.close();
  }
}

class ApiChatSocket implements ChatSocket {
  ApiChatSocket({required this.config, required this.tokenStore});

  final AppConfig config;
  final TokenStore tokenStore;
  final _events = StreamController<ChatEvent>.broadcast();
  io.Socket? _socket;
  bool _refreshing = false;

  @override
  Stream<ChatEvent> get events => _events.stream;

  @override
  Future<void> connect(String accessToken) async {
    disconnect();
    final root = config.socketBaseUrl.replaceAll(RegExp(r'/+$'), '');
    final socket = io.io(
      '$root/v1',
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableForceNew()
          .enableReconnection()
          .setReconnectionDelay(1000)
          .setReconnectionDelayMax(30000)
          .setAuth({'token': accessToken})
          .setExtraHeaders(
            root.contains('ngrok')
                ? {'ngrok-skip-browser-warning': 'true'}
                : const <String, String>{},
          )
          .build(),
    );
    _socket = socket;
    socket
      ..onConnect((_) => _add(const SocketConnected()))
      ..on('message:new', _onMessage)
      ..on('message:read', _onRead)
      ..on('message:deleted', _onMessageDeleted)
      ..on('message:unsent', _onMessageUnsent)
      ..on('conversation:deleted', _onConversationDeleted)
      ..on('typing', _onTyping)
      ..on('presence', _onPresence)
      ..on('user:online', (data) => _onPresence(data, forced: true))
      ..on('user:offline', (data) => _onPresence(data, forced: false))
      ..on('match:new', (_) => _add(const MatchArrived()))
      ..on('match:removed', _onMatchRemoved)
      ..on('entitlement:updated', (_) => _add(const EntitlementChanged()))
      ..on('call:incoming', (data) => _onCall(data, CallIncoming.new))
      ..on('call:accepted', (data) => _onCall(data, CallAccepted.new))
      ..on('call:rejected', (data) => _onCall(data, CallRejected.new))
      ..on('call:cancelled', (data) => _onCall(data, CallCancelled.new))
      ..on('call:ended', (data) => _onCall(data, CallEnded.new))
      ..on('call:missed', (data) => _onCall(data, CallMissed.new))
      ..on('call:busy', (data) => _onCall(data, CallBusy.new))
      ..on('notification:new', _onNotification)
      ..on('live:started', _onLiveStarted)
      ..on('live:ended', _onLiveEnded)
      ..on('live:viewer_count', _onLiveViewerCount)
      ..on('live:comment', _onLiveComment)
      ..on('live:comment_removed', _onLiveCommentRemoved)
      ..on('live:reaction', _onLiveReaction)
      ..on('live:gift', _onLiveGift)
      ..on('live:kicked', _onLiveKicked)
      ..on('live:error', _onLiveError)
      ..on('session:expired', (_) => _refresh())
      ..connect();
  }

  void _onNotification(dynamic data) {
    final raw = _map(data)['notification'];
    if (raw is! Map) return;
    try {
      _add(NotificationArrived(ApiPlatformRepository.inboxFromJson(_map(raw))));
    } catch (_) {}
  }

  void _onCall(dynamic data, ChatEvent Function(CallSession call) wrap) {
    final raw = _map(data)['call'];
    if (raw is! Map) return;
    try {
      _add(wrap(CallDto.fromJson(_map(raw))));
    } catch (_) {}
  }

  @override
  void disconnect() {
    final socket = _socket;
    _socket = null;
    socket?.dispose();
  }

  @override
  void typing(String conversationId, bool isTyping) {
    _socket?.emit('typing', {
      'conversationId': conversationId,
      'isTyping': isTyping,
    });
  }

  @override
  void liveSubscribe() => _socket?.emit('live:subscribe');

  @override
  void liveUnsubscribe() => _socket?.emit('live:unsubscribe');

  @override
  void liveJoin(String streamId) {
    _socket?.emit('live:join', {'streamId': streamId});
  }

  @override
  void liveLeave(String streamId) {
    _socket?.emit('live:leave', {'streamId': streamId});
  }

  @override
  void liveHeartbeat(String streamId) {
    _socket?.emit('live:heartbeat', {'streamId': streamId});
  }

  @override
  void liveComment(String streamId, String text) {
    _socket?.emit('live:comment', {'streamId': streamId, 'text': text});
  }

  @override
  void liveReaction(String streamId, {String reaction = 'LIKE'}) {
    _socket?.emit('live:reaction', {
      'streamId': streamId,
      'reaction': reaction,
    });
  }

  @override
  void dispose() {
    disconnect();
    _events.close();
  }

  void _onLiveStarted(dynamic data) {
    final json = _map(data);
    final streamId = json['streamId'];
    if (streamId is! String || streamId.isEmpty) return;
    final host = json['host'];
    String? hostId;
    String? hostName;
    if (host is Map) {
      final hostJson = _map(host);
      final id = hostJson['id'];
      final name = hostJson['displayName'] ?? hostJson['name'];
      if (id is String) hostId = id;
      if (name is String) hostName = name;
    }
    _add(
      LiveStarted(
        streamId: streamId,
        title: json['title'] is String ? json['title'] as String : 'Live',
        hostId: hostId,
        hostName: hostName,
      ),
    );
  }

  void _onLiveEnded(dynamic data) {
    final json = _map(data);
    final streamId = json['streamId'];
    if (streamId is! String) return;
    _add(
      LiveEndedEvent(
        streamId: streamId,
        reason: json['reason'] is String ? json['reason'] as String : null,
      ),
    );
  }

  void _onLiveViewerCount(dynamic data) {
    final json = _map(data);
    final streamId = json['streamId'];
    final count = json['viewerCount'];
    if (streamId is! String || count is! num) return;
    _add(
      LiveViewerCountChanged(
        streamId: streamId,
        viewerCount: count.toInt(),
      ),
    );
  }

  void _onLiveComment(dynamic data) {
    final json = _map(data);
    final streamId = json['streamId'];
    if (streamId is! String) return;
    final user = json['user'];
    var userId = json['userId'] is String ? json['userId'] as String : '';
    var userName = json['userName'] is String ? json['userName'] as String : 'Member';
    String? photo;
    if (user is Map) {
      final userJson = _map(user);
      if (userJson['id'] is String) userId = userJson['id'] as String;
      final name = userJson['name'] ?? userJson['displayName'];
      if (name is String) userName = name;
      final image = userJson['profileImage'] ?? userJson['photoUrl'];
      if (image is String) photo = image;
    }
    final text = json['text'];
    final commentId =
        json['commentId'] ?? json['id'] ?? 'c_${DateTime.now().microsecondsSinceEpoch}';
    if (text is! String || text.isEmpty) return;
    final ts = json['timestamp'] ?? json['sentAt'] ?? json['createdAt'];
    DateTime timestamp = DateTime.now().toUtc();
    if (ts is String) {
      timestamp = DateTime.tryParse(ts)?.toUtc() ?? timestamp;
    }
    _add(
      LiveCommentArrived(
        streamId: streamId,
        commentId: commentId.toString(),
        userId: userId,
        userName: userName,
        text: text,
        timestamp: timestamp,
        userPhotoUrl: photo,
      ),
    );
  }

  void _onLiveCommentRemoved(dynamic data) {
    final json = _map(data);
    final streamId = json['streamId'];
    final commentId = json['commentId'];
    if (streamId is! String || commentId is! String) return;
    _add(
      LiveCommentRemovedEvent(streamId: streamId, commentId: commentId),
    );
  }

  void _onLiveReaction(dynamic data) {
    final json = _map(data);
    final streamId = json['streamId'];
    final userId = json['userId'];
    if (streamId is! String || userId is! String) return;
    _add(
      LiveReactionArrived(
        streamId: streamId,
        userId: userId,
        reaction: json['reaction'] is String
            ? json['reaction'] as String
            : 'LIKE',
      ),
    );
  }

  void _onLiveGift(dynamic data) {
    final json = _map(data);
    final streamId = json['streamId'];
    if (streamId is! String) return;
    final sender = json['sender'];
    var senderName = 'Someone';
    if (sender is Map) {
      final s = _map(sender);
      final name = s['displayName'] ?? s['name'];
      if (name is String) senderName = name;
    } else if (json['senderName'] is String) {
      senderName = json['senderName'] as String;
    }
    final gift = json['gift'];
    var giftName = 'a gift';
    if (gift is Map) {
      final g = _map(gift);
      final name = g['name'] ?? g['title'];
      if (name is String) giftName = name;
    } else if (json['giftName'] is String) {
      giftName = json['giftName'] as String;
    }
    final qty = json['quantity'];
    _add(
      LiveGiftArrived(
        streamId: streamId,
        senderName: senderName,
        giftName: giftName,
        quantity: qty is num ? qty.toInt() : 1,
      ),
    );
  }

  void _onLiveKicked(dynamic data) {
    final streamId = _map(data)['streamId'];
    if (streamId is! String) return;
    _add(LiveKicked(streamId: streamId));
  }

  void _onLiveError(dynamic data) {
    final json = _map(data);
    final message = json['message'];
    if (message is! String || message.isEmpty) return;
    _add(
      LiveSocketError(
        message: message,
        streamId: json['streamId'] is String
            ? json['streamId'] as String
            : null,
        code: json['code'] is String ? json['code'] as String : null,
      ),
    );
  }

  void _onMessage(dynamic data) {
    final message = _map(data)['message'];
    if (message is! Map) return;
    _add(MessageArrived(MessageDto.fromJson(_map(message))));
  }

  void _onRead(dynamic data) {
    final json = _map(data);
    final conversationId = json['conversationId'];
    final readerId = json['readerId'];
    final upToMessageId = json['upToMessageId'];
    if (conversationId is! String || readerId is! String || upToMessageId is! String) {
      return;
    }
    _add(
      MessagesRead(
        conversationId: conversationId,
        readerId: readerId,
        upToMessageId: upToMessageId,
      ),
    );
  }

  void _onPresence(dynamic data, {bool? forced}) {
    final json = _map(data);
    final userId = json['userId'] ?? json['id'];
    if (userId is! String || userId.isEmpty) return;
    final isOnline = forced ?? _isOnline(json);
    if (isOnline == null) return;
    _add(PresenceChanged(userId: userId, isOnline: isOnline));
  }

  bool? _isOnline(Map<String, dynamic> json) {
    final value = json['isOnline'] ?? json['online'];
    if (value is bool) return value;
    final status = json['status'] ?? json['presence'];
    if (status is String) {
      switch (status.toLowerCase()) {
        case 'online':
          return true;
        case 'offline':
          return false;
      }
    }
    return null;
  }

  void _onTyping(dynamic data) {
    final json = _map(data);
    final conversationId = json['conversationId'];
    final userId = json['userId'];
    if (conversationId is! String || userId is! String) return;
    _add(
      TypingChanged(
        conversationId: conversationId,
        userId: userId,
        isTyping: json['isTyping'] == true,
      ),
    );
  }

  void _onMatchRemoved(dynamic data) {
    final json = _map(data);
    final matchId = json['matchId'];
    final conversationId = json['conversationId'];
    if (matchId is! String || conversationId is! String) return;
    _add(MatchRemoved(matchId: matchId, conversationId: conversationId));
  }

  void _onConversationDeleted(dynamic data) {
    final conversationId = _map(data)['conversationId'];
    if (conversationId is! String) return;
    _add(ConversationDeleted(conversationId: conversationId));
  }

  void _onMessageDeleted(dynamic data) {
    final json = _map(data);
    final conversationId = json['conversationId'];
    final messageId = json['messageId'];
    if (conversationId is! String || messageId is! String) return;
    _add(
      MessageDeleted(conversationId: conversationId, messageId: messageId),
    );
  }

  void _onMessageUnsent(dynamic data) {
    final json = _map(data);
    final conversationId = json['conversationId'];
    final messageId = json['messageId'];
    final raw = json['message'];
    if (conversationId is! String || messageId is! String) return;
    final message = raw is Map
        ? MessageDto.fromJson(_map(raw))
        : null;
    if (message == null) return;
    _add(
      MessageUnsent(
        conversationId: conversationId,
        messageId: messageId,
        message: message,
      ),
    );
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final tokens = await tokenStore.read();
      if (tokens == null) {
        _add(const SessionLost());
        return;
      }
      final dio = Dio(
        BaseOptions(
          baseUrl: config.apiBaseUrl,
          headers: {
            if (config.apiBaseUrl.contains('ngrok'))
              'ngrok-skip-browser-warning': 'true',
          },
        ),
      );
      final response = await dio.post<dynamic>(
        ApiEndpoints.tokenRefresh,
        data: {'refreshToken': tokens.refreshToken},
      );
      final data = asJson(asJson(response.data)['data'], 'data');
      final next = AuthTokens(
        accessToken: data.req<String>('accessToken'),
        refreshToken: data.req<String>('refreshToken'),
      );
      await tokenStore.save(next);
      await connect(next.accessToken);
    } catch (_) {
      await tokenStore.clear();
      _add(const SessionLost());
    } finally {
      _refreshing = false;
    }
  }

  void _add(ChatEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    return {};
  }
}

final chatSocketProvider = Provider<ChatSocket>((ref) {
  final config = ref.watch(appConfigProvider);
  final realtimeMock = config.usesMockFor(DataFeature.chat) &&
      config.usesMockFor(DataFeature.live);
  if (realtimeMock || config.socketBaseUrl.isEmpty) {
    final socket = DisabledChatSocket();
    ref.onDispose(socket.dispose);
    return socket;
  }
  final socket = ApiChatSocket(
    config: config,
    tokenStore: ref.watch(tokenStoreProvider),
  );
  ref.onDispose(socket.dispose);
  return socket;
});

class OpenConversation extends Notifier<String?> {
  @override
  String? build() => null;

  void open(String id) => state = id;

  void close(String id) {
    if (state == id) state = null;
  }
}

final openConversationProvider = NotifierProvider<OpenConversation, String?>(
  OpenConversation.new,
);
