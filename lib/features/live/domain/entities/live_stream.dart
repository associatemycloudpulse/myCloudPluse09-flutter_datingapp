/// Agora credentials for Live Broadcasting (host = broadcaster, viewer = audience).
class LiveAgoraCredentials {
  const LiveAgoraCredentials({
    required this.appId,
    required this.channelName,
    required this.token,
    required this.uid,
    this.expiresAt,
  });

  final String appId;
  final String channelName;
  final String token;
  final int uid;
  final DateTime? expiresAt;

  bool get isJoinable =>
      appId.isNotEmpty &&
      channelName.isNotEmpty &&
      token.isNotEmpty &&
      uid >= 0;
}

class LiveStreamCard {
  const LiveStreamCard({
    required this.id,
    required this.hostId,
    required this.hostName,
    required this.title,
    required this.viewerCount,
    required this.category,
    this.hostPhotoUrl,
    this.thumbnailUrl,
    this.videoUrl,
    this.status = 'live',
    this.allowComments = true,
    this.allowGifts = true,
    this.isDemo = false,
  });

  final String id;
  final String hostId;
  final String hostName;
  final String title;
  final int viewerCount;
  final String category;
  final String? hostPhotoUrl;
  final String? thumbnailUrl;

  /// Demo / preview video (network or asset). Used instead of still photo.
  final String? videoUrl;
  final String status;
  final bool allowComments;
  final bool allowGifts;
  final bool isDemo;

  LiveStreamCard copyWith({
    int? viewerCount,
    String? status,
    String? videoUrl,
  }) => LiveStreamCard(
    id: id,
    hostId: hostId,
    hostName: hostName,
    title: title,
    viewerCount: viewerCount ?? this.viewerCount,
    category: category,
    hostPhotoUrl: hostPhotoUrl,
    thumbnailUrl: thumbnailUrl,
    videoUrl: videoUrl ?? this.videoUrl,
    status: status ?? this.status,
    allowComments: allowComments,
    allowGifts: allowGifts,
    isDemo: isDemo,
  );
}

class LiveComment {
  const LiveComment({
    required this.id,
    required this.userId,
    required this.userName,
    required this.text,
    required this.sentAt,
    this.userPhotoUrl,
  });

  final String id;
  final String userId;
  final String userName;
  final String text;
  final DateTime sentAt;
  final String? userPhotoUrl;
}

class LiveJoinResult {
  const LiveJoinResult({
    required this.stream,
    required this.viewerCount,
    this.credentials,
  });

  final LiveStreamCard stream;
  final int viewerCount;
  final LiveAgoraCredentials? credentials;
}

class LiveStartResult {
  const LiveStartResult({
    required this.stream,
    required this.credentials,
  });

  final LiveStreamCard stream;
  final LiveAgoraCredentials credentials;
}

class LiveGiftResult {
  const LiveGiftResult({
    required this.remainingBalance,
    this.replayed = false,
  });

  final int remainingBalance;
  final bool replayed;
}
