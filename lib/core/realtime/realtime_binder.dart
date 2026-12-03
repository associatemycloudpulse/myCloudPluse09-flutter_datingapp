import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/config/app_config.dart';
import '../../app/config/environment.dart';
import '../../app/router/app_router.dart';
import '../../app/router/route_names.dart';
import '../../features/auth/presentation/viewmodels/session_view_model.dart';
import '../../features/calls/domain/entities/call.dart';
import '../../features/calls/presentation/viewmodels/active_call_controller.dart';
import '../../features/chat/presentation/viewmodels/conversation_view_model.dart';
import '../../features/chat/presentation/viewmodels/conversations_view_model.dart';
import '../../features/matches/presentation/viewmodels/matches_view_model.dart';
import '../../features/subscriptions/presentation/viewmodels/subscription_view_model.dart';
import '../di/core_providers.dart';
import '../di/repository_providers.dart';
import '../push/push_notifications.dart';
import '../widgets/top_snack.dart';
import 'chat_events.dart';
import 'chat_socket.dart';

/// Keeps the socket connected while the member is signed in — including when
/// the app is backgrounded — and shows local notifications for messages,
/// matches, and incoming calls outside the open chat.
class RealtimeBinder extends ConsumerStatefulWidget {
  const RealtimeBinder({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<RealtimeBinder> createState() => _RealtimeBinderState();
}

class _RealtimeBinderState extends ConsumerState<RealtimeBinder>
    with WidgetsBindingObserver {
  final _notifications = FlutterLocalNotificationsPlugin();
  var _notificationsReady = false;
  var _messagesEnabled = true;
  var _matchesEnabled = true;
  var _lifecycle = AppLifecycleState.resumed;

  static const _messagesChannel = AndroidNotificationDetails(
    'dating_cloud_messages',
    'Messages',
    channelDescription: 'New matches and messages',
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.message,
  );

  static const _callsChannel = AndroidNotificationDetails(
    'dating_cloud_calls',
    'Calls',
    channelDescription: 'Incoming voice and video calls',
    importance: Importance.max,
    priority: Priority.max,
    category: AndroidNotificationCategory.call,
    fullScreenIntent: true,
    playSound: true,
    enableVibration: true,
    visibility: NotificationVisibility.public,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncSession();
      _consumePendingPush();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool get _isForeground =>
      _lifecycle == AppLifecycleState.resumed ||
      _lifecycle == AppLifecycleState.inactive;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycle = state;
    final config = ref.read(appConfigProvider);
    if (_realtimeDisabled(config)) return;

    // Keep Socket.IO connected in background so message/call events still
    // arrive and can raise local notifications. Only reconnect/refresh on
    // resume (OS may have suspended the connection).
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncSession());
      _consumePendingPush();
    }
  }

  bool _realtimeDisabled(AppConfig config) =>
      config.usesMockFor(DataFeature.chat) &&
      config.usesMockFor(DataFeature.live);

  Future<void> _syncSession() async {
    if (!mounted) return;
    final config = ref.read(appConfigProvider);
    if (_realtimeDisabled(config)) return;
    final session = ref.read(sessionViewModelProvider).value;
    final socket = ref.read(chatSocketProvider);
    if (session == null) {
      socket.disconnect();
      return;
    }
    final tokens = await ref.read(tokenStoreProvider).read();
    if (!mounted || tokens == null) return;
    await socket.connect(tokens.accessToken);
    await _prepareNotifications();
    if (config.featureFlags.calls) {
      // ignore: discarded_futures
      ref.read(activeCallProvider.notifier).restoreActive();
    }
    try {
      final platform = ref.read(platformRepositoryProvider);
      await platform.registerDevice();
      // Re-register when FCM rotates the token (app can be killed between).
      PushNotifications.onTokenRefresh = (_) {
        unawaited(platform.registerDevice());
      };
      final prefs = await platform.notificationPreferences();
      _messagesEnabled = prefs.messages;
      _matchesEnabled = prefs.newMatches;
    } catch (_) {}
    _consumePendingPush();
  }

  void _consumePendingPush() {
    final payload = PendingPushNavigation.payload;
    if (payload == null || payload.isEmpty) return;
    final session = ref.read(sessionViewModelProvider).value;
    if (session == null) return;
    PendingPushNavigation.payload = null;
    _opened(
      NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        payload: payload,
      ),
    );
  }

  void _openCall(String callId) {
    if (!mounted || callId.isEmpty) return;
    final router = ref.read(routerProvider);
    final location = router.routerDelegate.currentConfiguration.uri.toString();
    final target = RoutePaths.call(callId);
    if (location.contains(target)) return;
    router.push(target);
  }

  Future<void> _prepareNotifications() async {
    if (_notificationsReady) return;
    try {
      final android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          'dating_cloud_messages',
          'Messages',
          description: 'New matches and messages',
          importance: Importance.high,
        ),
      );
      await android?.createNotificationChannel(
        const AndroidNotificationChannel(
          'dating_cloud_calls',
          'Calls',
          description: 'Incoming voice and video calls',
          importance: Importance.max,
        ),
      );
      await _notifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: true,
          ),
        ),
        onDidReceiveNotificationResponse: _opened,
      );
      await android?.requestNotificationsPermission();
      _notificationsReady = true;
    } catch (_) {}
  }

  void _opened(NotificationResponse response) {
    final id = response.payload;
    if (id == null || id.isEmpty || !mounted) return;
    if (id.startsWith('call:')) {
      final callId = id.substring(5);
      unawaited(
        ref.read(activeCallProvider.notifier).restoreActive().then((_) {
          _openCall(callId);
        }),
      );
      return;
    }
    if (id.startsWith('ticket:')) {
      ref.read(routerProvider).go(RoutePaths.me);
      return;
    }
    if (id == 'matches' || id == 'matches_received' || id == 'profile_verify') {
      ref.read(routerProvider).go(
        id == 'profile_verify' ? RoutePaths.me : RoutePaths.matches,
      );
      return;
    }
    ref.read(routerProvider).go(RoutePaths.conversation(id));
  }

  Future<void> _notify({
    required int id,
    required String title,
    required String body,
    String? payload,
    bool isCall = false,
  }) async {
    if (!_notificationsReady) await _prepareNotifications();
    if (!_notificationsReady) return;
    try {
      await _notifications.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: isCall ? _callsChannel : _messagesChannel,
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: payload,
      );
    } catch (_) {}
  }

  void _onEvent(ChatEvent event) {
    if (!mounted) return;
    switch (event) {
      case SocketConnected():
        ref.invalidate(conversationsViewModelProvider);
        ref.invalidate(matchesViewModelProvider);
        final open = ref.read(openConversationProvider);
        if (open != null) ref.invalidate(conversationViewModelProvider(open));
        if (ref.read(appConfigProvider).featureFlags.calls) {
          unawaited(ref.read(activeCallProvider.notifier).restoreActive());
        }
      case SessionLost():
        ref.read(sessionViewModelProvider.notifier).signOut();
      case MessageArrived(:final message):
        ref.invalidate(conversationsViewModelProvider);
        final me = ref.read(sessionViewModelProvider).value?.userId;
        final open = ref.read(openConversationProvider);
        if (message.senderId == me || open == message.conversationId) return;
        final preview = message.preview.trim();
        final body = preview.isEmpty ? 'You have a new message' : preview;
        // Foreground: snackbar only. Local notification would double with FCM
        // onMessage for the same chat event.
        if (_isForeground) {
          showTopSnackBar(context, body);
          return;
        }
        if (!_messagesEnabled) return;
        _notify(
          id: message.conversationId.hashCode & 0x7fffffff,
          title: 'New message',
          body: body,
          payload: message.conversationId,
        );
      case MatchArrived():
        ref.invalidate(matchesViewModelProvider);
        ref.invalidate(conversationsViewModelProvider);
        if (_matchesEnabled) {
          _notify(id: 1, title: 'New match', body: 'You have a new match');
        }
      case MatchRemoved(:final conversationId):
        ref.invalidate(matchesViewModelProvider);
        ref.invalidate(conversationsViewModelProvider);
        if (ref.read(openConversationProvider) == conversationId) {
          ref.read(routerProvider).go(RoutePaths.chats);
        }
      case ConversationDeleted(:final conversationId):
        ref.invalidate(conversationsViewModelProvider);
        if (ref.read(openConversationProvider) == conversationId) {
          ref.read(routerProvider).go(RoutePaths.chats);
        }
      case MessageDeleted():
      case MessageUnsent():
        ref.invalidate(conversationsViewModelProvider);
      case EntitlementChanged():
        ref.invalidate(subscriptionViewModelProvider);
      case CallIncoming(:final call):
        if (!ref.read(appConfigProvider).featureFlags.calls) return;
        final active = ref.read(activeCallProvider);
        if (active.isActive && active.call?.id != call.id) {
          if (_isForeground) {
            showTopSnackBar(context, 'Another call is already active');
          }
          return;
        }
        // Works while minimized if the process + socket are still alive.
        // When the app is force-killed, FCM is required (see PushNotifications).
        _notify(
          id: call.id.hashCode & 0x7fffffff,
          title:
              'Incoming ${call.type == CallType.video ? 'video' : 'voice'} call',
          body: 'Tap to answer',
          payload: 'call:${call.id}',
          isCall: true,
        );
        if (_isForeground) {
          _openCall(call.id);
          showTopSnackBar(
            context,
            'Incoming ${call.type == CallType.video ? 'video' : 'voice'} call',
          );
        }
      case CallMissed(:final call):
        ref.invalidate(conversationsViewModelProvider);
        if (!_isForeground) {
          _notify(
            id: call.id.hashCode & 0x7fffffff,
            title:
                'Missed ${call.type == CallType.video ? 'video' : 'voice'} call',
            body: 'Tap to open chat',
            payload: call.conversationId,
          );
        }
      case CallRejected(:final call):
      case CallCancelled(:final call):
      case CallEnded(:final call):
      case CallBusy(:final call):
        ref.invalidate(conversationsViewModelProvider);
        if (!_isForeground &&
            (event is CallEnded || event is CallRejected)) {
          final label = call.chatLabel(
            myUserId: ref.read(sessionViewModelProvider).value?.userId ?? '',
          );
          if (label.isNotEmpty) {
            _notify(
              id: call.id.hashCode & 0x7fffffff,
              title: label,
              body: 'Tap to open chat',
              payload: call.conversationId,
            );
          }
        }
      case NotificationArrived(:final notification):
        final title = notification.title.trim().isEmpty
            ? 'Notification'
            : notification.title;
        final body = notification.body.trim().isEmpty
            ? 'You have a new update'
            : notification.body;
        if (_isForeground) {
          showTopSnackBar(context, body);
        }
        final payload = notification.conversationId ??
            (notification.ticketId != null
                ? 'ticket:${notification.ticketId}'
                : notification.destination);
        _notify(
          id: notification.id.hashCode & 0x7fffffff,
          title: title,
          body: body,
          payload: payload,
        );
      case CallAccepted():
      case MessagesRead():
      case TypingChanged():
      case PresenceChanged():
        // Call lifecycle is owned by ActiveCallController.
        break;
      case LiveStarted():
      case LiveEndedEvent():
      case LiveViewerCountChanged():
      case LiveCommentArrived():
      case LiveCommentRemovedEvent():
      case LiveReactionArrived():
      case LiveGiftArrived():
      case LiveKicked():
      case LiveSocketError():
        // Live feed/room view-models own these events.
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionViewModelProvider, (previous, next) {
      final wasSignedIn = previous?.value != null;
      final signedIn = next.value != null;
      if (wasSignedIn != signedIn) _syncSession();
    });
    final socket = ref.watch(chatSocketProvider);
    _subscription ??= socket.events.listen(_onEvent);
    return widget.child;
  }

  StreamSubscription<ChatEvent>? _subscription;
}
