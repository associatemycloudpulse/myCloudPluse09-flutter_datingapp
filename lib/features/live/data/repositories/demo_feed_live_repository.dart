import '../../domain/entities/live_stream.dart';
import '../../domain/repositories/live_repository.dart';
import 'mock_live_repository.dart';

/// Live feed stays on dummy cards; Go Live / host Agora uses the real API.
class DemoFeedLiveRepository implements LiveRepository {
  DemoFeedLiveRepository({
    required LiveRepository api,
    MockLiveRepository? demo,
  }) : _api = api,
       _demo = demo ?? MockLiveRepository();

  final LiveRepository _api;
  final MockLiveRepository _demo;

  static bool isDemoId(String streamId) =>
      streamId.startsWith('demo_') || streamId.startsWith('demo_host_');

  bool _demoStream(String streamId) => isDemoId(streamId);

  /// Used by Go Live resume when the feed list is demo-only.
  Future<List<LiveStreamCard>> listApiStreams({
    int page = 1,
    int limit = 50,
    String? category,
    String? search,
  }) => _api.listStreams(
    page: page,
    limit: limit,
    category: category,
    search: search,
  );

  @override
  Future<List<LiveStreamCard>> listStreams({
    int page = 1,
    int limit = 20,
    String? category,
    String? search,
  }) => _demo.listStreams(
    page: page,
    limit: limit,
    category: category,
    search: search,
  );

  @override
  Future<LiveStreamCard> getStream(String streamId) => _demoStream(streamId)
      ? _demo.getStream(streamId)
      : _api.getStream(streamId);

  @override
  Future<LiveStartResult> startStream({
    required String title,
    String? category,
    String? thumbnailUrl,
    bool allowComments = true,
    bool allowGifts = true,
  }) => _api.startStream(
    title: title,
    category: category,
    thumbnailUrl: thumbnailUrl,
    allowComments: allowComments,
    allowGifts: allowGifts,
  );

  @override
  Future<LiveJoinResult> joinStream(String streamId) => _demoStream(streamId)
      ? _demo.joinStream(streamId)
      : _api.joinStream(streamId);

  @override
  Future<void> leaveStream(String streamId) => _demoStream(streamId)
      ? _demo.leaveStream(streamId)
      : _api.leaveStream(streamId);

  @override
  Future<LiveStreamCard> endStream(String streamId) => _demoStream(streamId)
      ? _demo.endStream(streamId)
      : _api.endStream(streamId);

  @override
  Future<void> heartbeat(String streamId) => _demoStream(streamId)
      ? _demo.heartbeat(streamId)
      : _api.heartbeat(streamId);

  @override
  Future<LiveAgoraCredentials> renewToken(String streamId) =>
      _demoStream(streamId)
      ? _demo.renewToken(streamId)
      : _api.renewToken(streamId);

  @override
  Future<List<LiveComment>> listComments(
    String streamId, {
    int limit = 50,
  }) => _demoStream(streamId)
      ? _demo.listComments(streamId, limit: limit)
      : _api.listComments(streamId, limit: limit);

  @override
  Future<LiveComment> sendComment(String streamId, String text) =>
      _demoStream(streamId)
      ? _demo.sendComment(streamId, text)
      : _api.sendComment(streamId, text);

  @override
  Future<void> removeComment({
    required String streamId,
    required String commentId,
  }) => _demoStream(streamId)
      ? _demo.removeComment(streamId: streamId, commentId: commentId)
      : _api.removeComment(streamId: streamId, commentId: commentId);

  @override
  Future<void> removeViewer({
    required String streamId,
    required String userId,
  }) => _demoStream(streamId)
      ? _demo.removeViewer(streamId: streamId, userId: userId)
      : _api.removeViewer(streamId: streamId, userId: userId);

  @override
  Future<void> sendLike(String streamId, {String reaction = 'LIKE'}) =>
      _demoStream(streamId)
      ? _demo.sendLike(streamId, reaction: reaction)
      : _api.sendLike(streamId, reaction: reaction);

  @override
  Future<LiveGiftResult> sendGift({
    required String streamId,
    required String giftId,
    int quantity = 1,
    String? recipientUserId,
    required String idempotencyKey,
  }) => _demoStream(streamId)
      ? _demo.sendGift(
          streamId: streamId,
          giftId: giftId,
          quantity: quantity,
          recipientUserId: recipientUserId,
          idempotencyKey: idempotencyKey,
        )
      : _api.sendGift(
          streamId: streamId,
          giftId: giftId,
          quantity: quantity,
          recipientUserId: recipientUserId,
          idempotencyKey: idempotencyKey,
        );

  @override
  Future<void> reportStream({
    required String streamId,
    required String reason,
    String? details,
    bool alsoBlock = true,
  }) => _demoStream(streamId)
      ? _demo.reportStream(
          streamId: streamId,
          reason: reason,
          details: details,
          alsoBlock: alsoBlock,
        )
      : _api.reportStream(
          streamId: streamId,
          reason: reason,
          details: details,
          alsoBlock: alsoBlock,
        );

  @override
  Future<List<String>> categories() async {
    final api = await _api.categories();
    if (api.isNotEmpty) return api;
    return _demo.categories();
  }
}
