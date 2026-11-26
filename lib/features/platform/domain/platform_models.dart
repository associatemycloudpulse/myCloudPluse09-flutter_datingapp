import '../../profile/domain/entities/user_profile.dart';

class LikedPerson {
  const LikedPerson({
    required this.user,
    required this.action,
    required this.likedAt,
  });

  final UserProfile user;
  final String action;
  final DateTime likedAt;
}

class BlockedMember {
  const BlockedMember({
    required this.id,
    required this.displayName,
    required this.blockedAt,
  });

  final String id;
  final String displayName;
  final DateTime blockedAt;
}

class FaqItem {
  const FaqItem({
    required this.id,
    required this.category,
    required this.question,
    required this.answer,
  });

  final String id;
  final String category;
  final String question;
  final String answer;
}

class SupportTicketMessage {
  const SupportTicketMessage({
    required this.id,
    required this.author,
    required this.body,
    required this.createdAt,
  });

  final String id;

  /// `USER` or `SUPPORT`.
  final String author;
  final String body;
  final DateTime createdAt;

  bool get isMine => author == 'USER';
}

class SupportTicketSummary {
  const SupportTicketSummary({
    required this.id,
    required this.category,
    required this.subject,
    required this.status,
    required this.messageCount,
    required this.createdAt,
    this.contactName,
    this.contactEmail,
    this.lastMessageAt,
    this.lastMessageAuthor,
    this.lastMessagePreview,
  });

  final String id;
  final String category;
  final String subject;
  final String status;
  final String? contactName;
  final String? contactEmail;
  final int messageCount;
  final DateTime? lastMessageAt;
  final String? lastMessageAuthor;
  final String? lastMessagePreview;
  final DateTime createdAt;

  bool get isClosed => status == 'CLOSED';
}

class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.category,
    required this.subject,
    required this.status,
    required this.createdAt,
    required this.messages,
    this.contactName,
    this.contactEmail,
  });

  final String id;
  final String category;
  final String subject;
  final String status;
  final String? contactName;
  final String? contactEmail;
  final DateTime createdAt;
  final List<SupportTicketMessage> messages;

  bool get isClosed => status == 'CLOSED';
}

/// Kept for older call sites; prefer [SupportTicket].
class SupportTicketCreated {
  const SupportTicketCreated({required this.id, required this.subject});

  final String id;
  final String subject;
}

class DeletionSchedule {
  const DeletionSchedule({
    required this.scheduledFor,
    required this.activeStoreSubscription,
    this.status = 'SCHEDULED',
  });

  final String status;
  final DateTime scheduledFor;
  final bool activeStoreSubscription;
}

class InboxNotification {
  const InboxNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    this.type = 'SYSTEM',
    this.data = const {},
    this.readAt,
  });

  final String id;
  final String title;
  final String body;

  /// `NEW_MATCH`, `NEW_MESSAGE`, `NEW_LIKE`, `VERIFICATION_RESULT`, `SYSTEM`.
  final String type;
  final Map<String, String> data;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  String? get destination => data['destination'];
  String? get conversationId => data['conversationId'];
  String? get ticketId => data['ticketId'];
  String? get kind => data['kind'];
}

class NotificationPreferences {
  const NotificationPreferences({
    required this.newMatches,
    required this.messages,
    required this.likes,
    required this.promotions,
  });

  final bool newMatches;
  final bool messages;
  final bool likes;
  final bool promotions;

  NotificationPreferences copyWith({
    bool? newMatches,
    bool? messages,
    bool? likes,
    bool? promotions,
  }) => NotificationPreferences(
    newMatches: newMatches ?? this.newMatches,
    messages: messages ?? this.messages,
    likes: likes ?? this.likes,
    promotions: promotions ?? this.promotions,
  );
}
