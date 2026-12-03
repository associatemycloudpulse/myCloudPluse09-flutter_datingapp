import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/entities/auth_session.dart';
import 'route_names.dart';

const _authRoutes = {
  RoutePaths.welcome,
  RoutePaths.signIn,
  RoutePaths.signUp,
  RoutePaths.forgotPassword,
};

/// Pure redirect logic so it can be unit-tested without a widget tree.
///
/// Startup is splash-only while session loads. Signed-out users land on
/// sign-in (welcome remains reachable). Forgot-password stays open while
/// signed in so Settings can open it.
String? redirectFor({
  required AsyncValue<AuthSession?> session,
  required String location,
}) {
  if (!session.hasValue || session.hasError) {
    return location == RoutePaths.splash ? null : RoutePaths.splash;
  }
  if (location.startsWith(RoutePaths.legal)) return null;

  final current = session.requireValue;
  if (current == null) {
    if (_authRoutes.contains(location)) return null;
    // Skip welcome marketing screen — splash → sign-in.
    return RoutePaths.signIn;
  }
  if (current.needsOnboarding) {
    return location == RoutePaths.onboarding ? null : RoutePaths.onboarding;
  }
  if (location == RoutePaths.forgotPassword) return null;
  if (location == RoutePaths.splash ||
      location == RoutePaths.onboarding ||
      location == RoutePaths.welcome ||
      location == RoutePaths.signIn ||
      location == RoutePaths.signUp) {
    return RoutePaths.discover;
  }
  return null;
}
