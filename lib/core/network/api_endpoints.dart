/// Member API routes. Paths are relative to `API_BASE_URL` (`{HOST}/api/v1`).
///
/// Contract: member API only. Do not call `/admin/*` or `/auth/login/2fa`.
abstract final class ApiEndpoints {
  static const health = '/health';

  static const otpRequest = '/auth/otp/request';
  static const otpVerify = '/auth/otp/verify';
  static const tokenRefresh = '/auth/token/refresh';
  static const logout = '/auth/logout';
  static const logoutAll = '/auth/logout-all';
  static const register = '/auth/register';
  static const login = '/auth/login';
  static String social(String provider) => '/auth/social/$provider';

  static const myProfile = '/profile/me';
  static const onboarding = '/profile/onboarding';
  static const myPreferences = '/profile/preferences';
  static const interests = '/interests';
  static const profileInterests = '/profile/interests';
  static const profilePhotos = '/profile/photos';
  static const profilePhotoOrder = '/profile/photos/order';
  static String profilePhoto(String photoId) => '/profile/photos/$photoId';
  static const profileVerification = '/profile/verification';
  static const profileLoginActivity = '/profile/login-activity';
  static String profile(String userId) => '/profiles/$userId';

  static const mediaUpload = '/media/upload';
  static String media(String mediaId) => '/media/$mediaId';

  static const discovery = '/discovery';
  static const swipes = '/swipes';
  static const swipesUndo = '/swipes/undo';
  static const likesReceived = '/likes/received';
  static const likesSent = '/likes/sent';

  static const matches = '/matches';
  static String match(String matchId) => '/matches/$matchId';
  static String unmatch(String matchId) => '/matches/$matchId/unmatch';

  static const conversations = '/conversations';
  static String conversation(String conversationId) =>
      '/conversations/$conversationId';
  static String messages(String conversationId) =>
      '/conversations/$conversationId/messages';
  static String conversationGifts(String conversationId) =>
      '/conversations/$conversationId/gifts';
  static String message(String messageId) => '/messages/$messageId';
  static String messageRead(String messageId) => '/messages/$messageId/read';
  static String messageUnsend(String messageId) =>
      '/messages/$messageId/unsend';
  static String messageReport(String messageId) =>
      '/messages/$messageId/report';

  static const calls = '/calls';
  static const callsActive = '/calls/active';
  static String call(String callId) => '/calls/$callId';
  static String callAccept(String callId) => '/calls/$callId/accept';
  static String callReject(String callId) => '/calls/$callId/reject';
  static String callCancel(String callId) => '/calls/$callId/cancel';
  static String callEnd(String callId) => '/calls/$callId/end';
  static String callGifts(String callId) => '/calls/$callId/gifts';

  static const storeCatalog = '/store/catalog';
  static const storeWallet = '/store/wallet';
  static const storeHistory = '/store/history';
  static const storeCheckout = '/store/checkout';
  static const storeVerify = '/store/verify';
  static const storeBuyWithCoins = '/store/buy-with-coins';
  static const storeSendGift = '/store/send-gift';

  static String blockUser(String userId) => '/users/$userId/block';
  static const blocks = '/blocks';
  static const reports = '/reports';

  static const devices = '/devices';
  static String device(String deviceId) => '/devices/$deviceId';
  static const notifications = '/notifications';
  static const notificationsUnreadCount = '/notifications/unread-count';
  static const notificationsReadAll = '/notifications/read-all';
  static String notificationRead(String notificationId) =>
      '/notifications/$notificationId/read';
  static const notificationPreferences = '/notification-preferences';

  static const subscriptionProducts = '/subscriptions/products';
  static const subscriptionEntitlement = '/subscriptions/entitlement';
  static const subscriptionHistory = '/subscriptions/history';
  static const subscriptionCheckout = '/subscriptions/checkout';
  static const subscriptionVerify = '/subscriptions/verify';
  static const subscriptionRestore = '/subscriptions/restore';
  static const subscriptionCancel = '/subscriptions/cancel';

  static const supportFaqs = '/support/faqs';
  static const supportTickets = '/support/tickets';
  static String supportTicket(String ticketId) => '/support/tickets/$ticketId';
  static String supportTicketMessages(String ticketId) =>
      '/support/tickets/$ticketId/messages';

  static const accountDeletionRequest = '/account/deletion-request';
  static const accountExportStatus = '/account/export-status';
}
