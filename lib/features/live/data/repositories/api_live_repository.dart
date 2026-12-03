import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/json.dart';
import '../../domain/entities/live_stream.dart';
import '../../domain/repositories/live_repository.dart';
import '../models/live_dto.dart';

class ApiLiveRepository implements LiveRepository {
  ApiLiveRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<LiveStreamCard>> listStreams({
    int page = 1,
    int limit = 20,
    String? category,
    String? search,
  }) async {
    final data = asJson(
      await _client.get(
        ApiEndpoints.liveStreams,
        query: {
          'page': page,
          'limit': limit.clamp(1, 50),
          if (category != null && category.isNotEmpty) 'category': category,
          if (search != null && search.isNotEmpty) 'search': search,
        },
      ),
    );
    final items = data['items'];
    if (items is! List) return const [];
    return [
      for (final item in items)
        if (item is Map) LiveDto.stream(asJson(item, 'stream')),
    ];
  }

  @override
  Future<LiveStreamCard> getStream(String streamId) async =>
      LiveDto.streamFrom(await _client.get(ApiEndpoints.liveStream(streamId)));

  @override
  Future<LiveStartResult> startStream({
    required String title,
    String? category,
    String? thumbnailUrl,
    bool allowComments = true,
    bool allowGifts = true,
  }) async => LiveDto.start(
    asJson(
      await _client.post(
        ApiEndpoints.liveStreams,
        body: {
          'title': title,
          if (category != null) 'category': category,
          if (thumbnailUrl != null) 'thumbnailUrl': thumbnailUrl,
          'allowComments': allowComments,
          'allowGifts': allowGifts,
        },
      ),
    ),
  );

  @override
  Future<LiveJoinResult> joinStream(String streamId) async => LiveDto.join(
    asJson(await _client.post(ApiEndpoints.liveStreamJoin(streamId))),
  );

  @override
  Future<void> leaveStream(String streamId) async {
    await _client.post(ApiEndpoints.liveStreamLeave(streamId));
  }

  @override
  Future<LiveStreamCard> endStream(String streamId) async {
    final data = asJson(
      await _client.post(ApiEndpoints.liveStreamEnd(streamId)),
    );
    if (data.containsKey('id') || data.containsKey('host')) {
      return LiveDto.stream(data);
    }
    final nested = data['stream'];
    if (nested is Map) return LiveDto.stream(asJson(nested, 'stream'));
    return LiveStreamCard(
      id: data.opt<String>('streamId') ?? streamId,
      hostId: '',
      hostName: 'Host',
      title: 'Live',
      viewerCount: data.opt<num>('viewerCount')?.toInt() ?? 0,
      category: 'Live',
      status: data.opt<String>('status') ?? 'ended',
    );
  }

  @override
  Future<void> heartbeat(String streamId) async {
    await _client.post(ApiEndpoints.liveStreamHeartbeat(streamId));
  }

  @override
  Future<LiveAgoraCredentials> renewToken(String streamId) async {
    final data = asJson(
      await _client.post(ApiEndpoints.liveStreamToken(streamId)),
    );
    final agora = LiveDto.credentials(
      data['agora'] ?? data['credentials'] ?? data,
      channelName: data.opt<String>('channelName'),
    );
    if (agora == null) {
      throw StateError('Token renew response missing Agora credentials.');
    }
    return agora;
  }

  @override
  Future<List<LiveComment>> listComments(
    String streamId, {
    int limit = 50,
  }) async {
    final data = await _client.get(
      ApiEndpoints.liveStreamComments(streamId),
      query: {'limit': limit.clamp(1, 100)},
    );
    if (data is List) {
      return [
        for (final item in data)
          if (item is Map) LiveDto.comment(asJson(item, 'comment')),
      ];
    }
    final json = asJson(data);
    final items = json['items'] ?? json['comments'];
    if (items is! List) return const [];
    return [
      for (final item in items)
        if (item is Map) LiveDto.comment(asJson(item, 'comment')),
    ];
  }

  @override
  Future<LiveComment> sendComment(String streamId, String text) async {
    final data = asJson(
      await _client.post(
        ApiEndpoints.liveStreamComments(streamId),
        body: {'text': text.trim()},
      ),
    );
    final nested = data['comment'];
    if (nested is Map) return LiveDto.comment(asJson(nested, 'comment'));
    return LiveDto.comment(data);
  }

  @override
  Future<void> removeComment({
    required String streamId,
    required String commentId,
  }) async {
    await _client.post(
      ApiEndpoints.liveStreamCommentRemove(streamId, commentId),
    );
  }

  @override
  Future<void> removeViewer({
    required String streamId,
    required String userId,
  }) async {
    await _client.post(ApiEndpoints.liveStreamRemoveViewer(streamId, userId));
  }

  @override
  Future<void> sendLike(String streamId, {String reaction = 'LIKE'}) async {
    await _client.post(
      ApiEndpoints.liveStreamLikes(streamId),
      body: {'reaction': reaction},
    );
  }

  @override
  Future<LiveGiftResult> sendGift({
    required String streamId,
    required String giftId,
    int quantity = 1,
    String? recipientUserId,
    required String idempotencyKey,
  }) async {
    final data = asJson(
      await _client.post(
        ApiEndpoints.liveStreamGifts(streamId),
        body: {
          'giftId': giftId,
          'quantity': quantity.clamp(1, 10),
          if (recipientUserId != null) 'recipientUserId': recipientUserId,
          'idempotencyKey': idempotencyKey,
        },
        idempotencyKey: idempotencyKey,
      ),
    );
    final wallet = data['wallet'];
    final balance = data.opt<num>('remainingBalance')?.toInt() ??
        (wallet is Map
            ? asJson(wallet, 'wallet').opt<num>('coinBalance')?.toInt()
            : null) ??
        0;
    return LiveGiftResult(
      remainingBalance: balance,
      replayed: data.opt<bool>('replayed') ?? false,
    );
  }

  @override
  Future<void> reportStream({
    required String streamId,
    required String reason,
    String? details,
    bool alsoBlock = true,
  }) async {
    await _client.post(
      ApiEndpoints.liveStreamReport(streamId),
      body: {
        'reason': reason,
        if (details != null && details.isNotEmpty) 'details': details,
        'alsoBlock': alsoBlock,
      },
    );
  }

  @override
  Future<List<String>> categories() async {
    try {
      final data = await _client.get(ApiEndpoints.liveCategories);
      if (data is List) {
        return [
          for (final item in data)
            if (item is String)
              item
            else if (item is Map)
              (asJson(item)['name'] ?? asJson(item)['id'] ?? '').toString(),
        ].where((name) => name.isNotEmpty).toList();
      }
      final json = asJson(data);
      final items = json['items'] ?? json['categories'];
      if (items is! List) return const [];
      return [
        for (final item in items)
          if (item is String)
            item
          else if (item is Map)
            (asJson(item)['name'] ?? asJson(item)['id'] ?? '').toString(),
      ].where((name) => name.isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }
}
