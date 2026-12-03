import '../../../../core/errors/failure.dart';
import '../../../../core/network/json.dart';
import '../../domain/entities/live_stream.dart';

abstract final class LiveDto {
  static String? _asString(Object? value) {
    if (value == null) return null;
    if (value is String) return value;
    if (value is num || value is bool) return value.toString();
    return null;
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static Never _bad(String field) => throw Failure(
    ErrorCode.serverError,
    message: 'The server sent an unexpected response ($field).',
  );

  static LiveAgoraCredentials? credentials(
    Object? value, {
    String? channelName,
  }) {
    if (value == null) return null;
    if (value is! Map) return null;
    final json = asJson(value, 'agora');
    final appId = _asString(json['appId']) ?? '';
    final channel = _asString(json['channelName']) ?? channelName ?? '';
    final token = _asString(json['token']) ?? '';
    final uid = _asInt(json['uid']) ?? 0;
    if (appId.isEmpty && token.isEmpty) return null;
    return LiveAgoraCredentials(
      appId: appId,
      channelName: channel,
      token: token,
      uid: uid,
      expiresAt: json.optDate('expiresAt'),
    );
  }

  static LiveStreamCard stream(Json json) {
    final host = json['host'];
    Json? hostJson;
    if (host is Map) hostJson = asJson(host, 'host');
    final hostName =
        hostJson?.opt<String>('displayName') ??
        hostJson?.opt<String>('name') ??
        _asString(json['hostName']) ??
        'Host';
    final hostId =
        _asString(hostJson?['id']) ?? _asString(json['hostId']) ?? '';
    final hostPhoto =
        hostJson?.opt<String>('profileImage') ??
        hostJson?.opt<String>('photoUrl') ??
        _asString(json['hostPhotoUrl']);
    final id = _asString(json['id']) ?? _asString(json['streamId']);
    if (id == null || id.isEmpty) _bad('id');
    return LiveStreamCard(
      id: id,
      hostId: hostId,
      hostName: hostName,
      title: _asString(json['title']) ?? 'Live',
      viewerCount: _asInt(json['viewerCount']) ?? 0,
      category: _asString(json['category']) ?? 'Live',
      hostPhotoUrl: hostPhoto,
      thumbnailUrl:
          _asString(json['thumbnailUrl']) ??
          _asString(json['coverUrl']) ??
          hostPhoto,
      status: _asString(json['status']) ?? 'live',
      allowComments: json['allowComments'] is bool
          ? json['allowComments'] as bool
          : true,
      allowGifts: json['allowGifts'] is bool
          ? json['allowGifts'] as bool
          : true,
    );
  }

  /// Accepts either a bare stream object or `{ stream: {...} }`.
  static LiveStreamCard streamFrom(Object? data) {
    final json = asJson(data, 'stream');
    final nested = json['stream'];
    if (nested is Map) return stream(asJson(nested, 'stream'));
    return stream(json);
  }

  static LiveComment comment(Json json) {
    final user = json['user'];
    Json? userJson;
    if (user is Map) userJson = asJson(user, 'user');
    final name =
        userJson?.opt<String>('name') ??
        userJson?.opt<String>('displayName') ??
        _asString(json['userName']) ??
        'Member';
    final userId =
        _asString(userJson?['id']) ?? _asString(json['userId']) ?? '';
    final sent =
        json.optDate('timestamp') ??
        json.optDate('sentAt') ??
        json.optDate('createdAt') ??
        DateTime.now().toUtc();
    return LiveComment(
      id:
          _asString(json['commentId']) ??
          _asString(json['id']) ??
          'c_${sent.microsecondsSinceEpoch}',
      userId: userId,
      userName: name,
      text: _asString(json['text']) ?? '',
      sentAt: sent,
      userPhotoUrl:
          userJson?.opt<String>('profileImage') ??
          userJson?.opt<String>('photoUrl'),
    );
  }

  static LiveJoinResult join(Json json) {
    final streamRaw = json['stream'];
    final card = streamRaw is Map
        ? stream(asJson(streamRaw, 'stream'))
        : streamFrom(json);
    final channel = _asString(json['channelName']);
    final agora = credentials(
      json['agora'] ?? json['credentials'],
      channelName: channel,
    );
    final count = _asInt(json['viewerCount']) ?? card.viewerCount;
    return LiveJoinResult(
      stream: card.copyWith(viewerCount: count),
      viewerCount: count,
      credentials: agora,
    );
  }

  static LiveStartResult start(Json json) {
    final streamRaw = json['stream'];
    final card = streamRaw is Map
        ? stream(asJson(streamRaw, 'stream'))
        : streamFrom(json);
    final channel = _asString(json['channelName']) ?? card.id;
    final agora = credentials(
      json['agora'] ?? json['credentials'],
      channelName: channel,
    );
    if (agora == null) {
      throw const Failure(
        ErrorCode.serverError,
        message: 'The server sent an unexpected response (agora).',
      );
    }
    return LiveStartResult(stream: card, credentials: agora);
  }
}
