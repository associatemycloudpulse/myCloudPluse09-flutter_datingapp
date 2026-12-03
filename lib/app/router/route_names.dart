abstract final class RoutePaths {
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const signIn = '/sign-in';
  static const signUp = '/sign-up';
  static const forgotPassword = '/forgot-password';
  static const onboarding = '/onboarding';
  static const legal = '/legal';
  static const terms = '/legal/terms';
  static const privacy = '/legal/privacy';
  static const discover = '/discover';
  static const matches = '/matches';
  static const live = '/live';
  static const chats = '/chats';
  static const me = '/me';
  static const calls = '/calls';

  static String conversation(String conversationId) => '$chats/$conversationId';
  static String call(String callId) => '$calls/$callId';
  static String liveRoom(String streamId) => '$live/$streamId';
}
