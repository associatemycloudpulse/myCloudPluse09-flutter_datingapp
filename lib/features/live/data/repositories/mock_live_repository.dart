import 'package:uuid/uuid.dart';

import '../../../../core/errors/failure.dart';
import '../../../../dev/mock/mock_fixtures.dart';
import '../../domain/entities/live_stream.dart';
import '../../domain/repositories/live_repository.dart';
import '../demo_live_fixtures.dart';

class MockLiveRepository implements LiveRepository {
  static const _uuid = Uuid();
  final _extra = <LiveStreamCard>[];

  List<LiveStreamCard> get _all => [..._extra, ...DemoLiveFixtures.streams];

  @override
  Future<List<LiveStreamCard>> listStreams({
    int page = 1,
    int limit = 20,
    String? category,
    String? search,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    var items = _all;
    if (category != null && category.isNotEmpty) {
      items = [
        for (final item in items)
          if (item.category.toLowerCase() == category.toLowerCase()) item,
      ];
    }
    if (search != null && search.trim().isNotEmpty) {
      final q = search.trim().toLowerCase();
      items = [
        for (final item in items)
          if (item.title.toLowerCase().contains(q) ||
              item.hostName.toLowerCase().contains(q))
            item,
      ];
    }
    return items;
  }

  @override
  Future<LiveStreamCard> getStream(String streamId) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return _all.firstWhere(
      (item) => item.id == streamId,
      orElse: () => DemoLiveFixtures.streams.first,
    );
  }

  @override
  Future<LiveStartResult> startStream({
    required String title,
    String? category,
    String? thumbnailUrl,
    bool allowComments = true,
    bool allowGifts = true,
  }) async {
    if (_extra.any(
      (item) =>
          item.hostId == MockFixtures.currentUserId && item.status == 'live',
    )) {
      throw const Failure(
        ErrorCode.conflict,
        message: 'You are already live.',
        details: [FieldError(field: 'stream', reason: 'ALREADY_LIVE')],
      );
    }
    final id = 'demo_host_${_uuid.v4().substring(0, 8)}';
    final stream = LiveStreamCard(
      id: id,
      hostId: MockFixtures.currentUserId,
      hostName: 'You',
      title: title,
      viewerCount: 0,
      category: category ?? 'Live',
      thumbnailUrl: thumbnailUrl,
      allowComments: allowComments,
      allowGifts: allowGifts,
      isDemo: true,
    );
    _extra.insert(0, stream);
    return LiveStartResult(
      stream: stream,
      credentials: LiveAgoraCredentials(
        appId: '',
        channelName: id,
        token: '',
        uid: 1,
      ),
    );
  }

  @override
  Future<LiveJoinResult> joinStream(String streamId) async {
    final stream = await getStream(streamId);
    return LiveJoinResult(
      stream: stream,
      viewerCount: stream.viewerCount,
    );
  }

  @override
  Future<void> leaveStream(String streamId) async {}

  @override
  Future<LiveStreamCard> endStream(String streamId) async {
    final stream = await getStream(streamId);
    _extra.removeWhere((item) => item.id == streamId);
    return stream.copyWith(status: 'ended');
  }

  @override
  Future<void> heartbeat(String streamId) async {}

  @override
  Future<LiveAgoraCredentials> renewToken(String streamId) async =>
      LiveAgoraCredentials(
        appId: '',
        channelName: streamId,
        token: '',
        uid: 1,
      );

  @override
  Future<List<LiveComment>> listComments(
    String streamId, {
    int limit = 50,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return DemoLiveFixtures.seedComments(streamId).take(limit).toList();
  }

  @override
  Future<LiveComment> sendComment(String streamId, String text) async =>
      LiveComment(
        id: 'local_${DateTime.now().microsecondsSinceEpoch}',
        userId: 'me',
        userName: 'You',
        text: text.trim(),
        sentAt: DateTime.now().toUtc(),
      );

  @override
  Future<void> removeComment({
    required String streamId,
    required String commentId,
  }) async {}

  @override
  Future<void> removeViewer({
    required String streamId,
    required String userId,
  }) async {}

  @override
  Future<void> sendLike(String streamId, {String reaction = 'LIKE'}) async {}

  @override
  Future<LiveGiftResult> sendGift({
    required String streamId,
    required String giftId,
    int quantity = 1,
    String? recipientUserId,
    required String idempotencyKey,
  }) async => const LiveGiftResult(remainingBalance: 0);

  @override
  Future<void> reportStream({
    required String streamId,
    required String reason,
    String? details,
    bool alsoBlock = true,
  }) async {}

  @override
  Future<List<String>> categories() async => const [
    'Dating',
    'Lifestyle',
    'Music',
    'Fitness',
    'Social',
  ];
}
