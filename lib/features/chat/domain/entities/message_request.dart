import '../../../profile/domain/entities/user_profile.dart';

enum MessageRequestStatus { pending, accepted, declined }

/// Instagram-style message request (client-persisted until a real match opens).
class MessageRequest {
  const MessageRequest({
    required this.id,
    required this.otherUser,
    required this.outgoing,
    required this.preview,
    required this.createdAt,
    this.status = MessageRequestStatus.pending,
  });

  final String id;
  final UserProfile otherUser;
  final bool outgoing;
  final String preview;
  final DateTime createdAt;
  final MessageRequestStatus status;

  bool get isPending => status == MessageRequestStatus.pending;

  MessageRequest copyWith({
    MessageRequestStatus? status,
    String? preview,
  }) => MessageRequest(
    id: id,
    otherUser: otherUser,
    outgoing: outgoing,
    preview: preview ?? this.preview,
    createdAt: createdAt,
    status: status ?? this.status,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'otherUser': {
      'id': otherUser.id,
      'displayName': otherUser.displayName,
      'age': otherUser.age,
      'bio': otherUser.bio,
      'interests': otherUser.interests,
      'photos': [
        for (final url in otherUser.photoUrls) {'url': url, 'id': url},
      ],
      'city': otherUser.city,
      'occupation': otherUser.occupation,
      'isVerified': otherUser.isVerified,
    },
    'outgoing': outgoing,
    'preview': preview,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'status': status.name,
  };

  static MessageRequest fromJson(Map<String, dynamic> json) {
    final user = json['otherUser'];
    final userMap = user is Map
        ? Map<String, dynamic>.from(user)
        : <String, dynamic>{};
    final photos = userMap['photos'];
    final photoUrls = <String>[];
    if (photos is List) {
      for (final photo in photos) {
        if (photo is Map && photo['url'] is String) {
          photoUrls.add(photo['url'] as String);
        } else if (photo is String) {
          photoUrls.add(photo);
        }
      }
    }
    final statusName = '${json['status'] ?? 'pending'}';
    return MessageRequest(
      id: '${json['id']}',
      otherUser: UserProfile(
        id: '${userMap['id'] ?? ''}',
        displayName: '${userMap['displayName'] ?? 'Member'}',
        age: (userMap['age'] as num?)?.toInt() ?? 18,
        bio: '${userMap['bio'] ?? ''}',
        interests: [
          for (final item in (userMap['interests'] as List?) ?? const [])
            if (item is String) item,
        ],
        photoUrls: photoUrls,
        city: '${userMap['city'] ?? ''}',
        occupation: userMap['occupation'] as String?,
        isVerified: userMap['isVerified'] == true,
      ),
      outgoing: json['outgoing'] == true,
      preview: '${json['preview'] ?? ''}',
      createdAt:
          DateTime.tryParse('${json['createdAt']}')?.toUtc() ??
          DateTime.now().toUtc(),
      status: MessageRequestStatus.values.firstWhere(
        (value) => value.name == statusName,
        orElse: () => MessageRequestStatus.pending,
      ),
    );
  }
}
