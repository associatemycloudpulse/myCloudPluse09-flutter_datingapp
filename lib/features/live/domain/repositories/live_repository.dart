import '../entities/live_stream.dart';

abstract interface class LiveRepository {
  Future<List<LiveStreamCard>> listStreams({
    int page = 1,
    int limit = 20,
    String? category,
    String? search,
  });

  Future<LiveStreamCard> getStream(String streamId);

  Future<LiveStartResult> startStream({
    required String title,
    String? category,
    String? thumbnailUrl,
    bool allowComments = true,
    bool allowGifts = true,
  });

  Future<LiveJoinResult> joinStream(String streamId);

  Future<void> leaveStream(String streamId);

  Future<LiveStreamCard> endStream(String streamId);

  Future<void> heartbeat(String streamId);

  Future<LiveAgoraCredentials> renewToken(String streamId);

  Future<List<LiveComment>> listComments(String streamId, {int limit = 50});

  Future<LiveComment> sendComment(String streamId, String text);

  Future<void> removeComment({
    required String streamId,
    required String commentId,
  });

  Future<void> removeViewer({
    required String streamId,
    required String userId,
  });

  Future<void> sendLike(String streamId, {String reaction = 'LIKE'});

  Future<LiveGiftResult> sendGift({
    required String streamId,
    required String giftId,
    int quantity = 1,
    String? recipientUserId,
    required String idempotencyKey,
  });

  Future<void> reportStream({
    required String streamId,
    required String reason,
    String? details,
    bool alsoBlock = true,
  });

  Future<List<String>> categories();
}
