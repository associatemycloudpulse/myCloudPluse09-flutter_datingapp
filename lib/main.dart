import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/config/app_config.dart';
import 'app/config/environment.dart';
import 'core/errors/app_exception.dart';
import 'core/push/push_notifications.dart';
import 'dev/mock/mock_account_store.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Register background handler before runApp (required by Firebase).
  if (DefaultFirebaseOptions.isConfigured) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  final AppConfig config;
  try {
    config = AppConfig.fromEnvironment();
  } on ConfigException catch (error) {
    runApp(ConfigErrorApp(message: error.message));
    return;
  }

  // Fast local mock store only — never block the first frame on push/FCM.
  MockAccountStore? mockAccounts;
  if (config.usesMockFor(DataFeature.auth)) {
    try {
      mockAccounts = await DeviceMockAccountStore.load();
    } on Object catch (error) {
      debugPrint('Mock account store unavailable, using memory: $error');
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        if (mockAccounts != null)
          mockAccountStoreProvider.overrideWithValue(mockAccounts),
      ],
      retry: (_, _) => null,
      child: const DatingCloudApp(),
    ),
  );

  // Push / FCM after splash is already on screen.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(
      PushNotifications.initialize().catchError((Object error, StackTrace st) {
        debugPrint('Push init deferred failure: $error\n$st');
      }),
    );
  });
}
