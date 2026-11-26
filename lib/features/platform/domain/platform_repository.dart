import 'platform_models.dart';

abstract interface class PlatformRepository {
  Future<List<LikedPerson>> likesReceived();

  Future<List<LikedPerson>> likesSent();

  Future<void> blockUser(String userId);

  Future<void> unblockUser(String userId);

  Future<List<BlockedMember>> blocks();

  Future<void> reportUser({
    required String userId,
    required String reason,
    String? details,
    bool alsoBlock = true,
  });

  Future<void> reportMessage({
    required String messageId,
    required String reason,
    bool alsoBlock = true,
  });

  Future<List<InboxNotification>> notifications();

  Future<int> unreadNotificationCount();

  Future<void> markNotificationRead(String notificationId);

  Future<int> markAllNotificationsRead();

  Future<NotificationPreferences> notificationPreferences();

  Future<NotificationPreferences> updateNotificationPreferences(
    NotificationPreferences preferences,
  );

  /// Registers the device and returns the server `deviceId` when provided.
  Future<String?> registerDevice();

  /// Best-effort revoke of the last registered device (logout).
  Future<void> unregisterDevice();

  Future<List<FaqItem>> faqs();

  Future<List<SupportTicketSummary>> supportTickets();

  Future<SupportTicket> supportTicket(String ticketId);

  Future<SupportTicket> createTicket({
    required String category,
    required String subject,
    required String message,
    String? name,
    String? email,
  });

  Future<SupportTicket> replyToTicket({
    required String ticketId,
    required String body,
  });

  Future<DeletionSchedule> requestDeletion({
    String? reason,
    String? feedback,
  });

  Future<String> exportStatus();

  Future<void> submitVerification(String selfieMediaId);
}
