import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/config/app_config.dart';
import '../../../../core/di/core_providers.dart';
import '../../../../core/di/repository_providers.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/realtime/chat_socket.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/repositories/auth_repository.dart';

/// App-wide session. `null` data means signed out; an error means the session
/// could not be checked (e.g. offline) and the splash screen offers retry.
class SessionViewModel extends AsyncNotifier<AuthSession?> {
  @override
  Future<AuthSession?> build() async {
    final auth = ref.watch(authRepositoryProvider);
    // Skip network entirely when there is no stored token — splash → sign-in.
    if (ref.read(appConfigProvider).usesAnyApi) {
      final tokens = await ref.read(tokenStoreProvider).read();
      if (tokens == null) return null;
    }
    return _restoreSession(auth);
  }

  Future<AuthSession?> _restoreSession(AuthRepository auth) async {
    try {
      return await auth.currentSession();
    } on Failure catch (failure) {
      debugPrint('Session restore failed: $failure');
      if (!_isTransient(failure)) rethrow;
      // Keep local tokens on transient network issues so a retry can succeed
      // without forcing the user through sign-in again.
      throw Failure(
        ErrorCode.networkError,
        message:
            'Cannot reach Dating Cloud right now. Check Wi‑Fi or mobile data, '
            'then tap retry.',
        statusCode: failure.statusCode,
      );
    }
  }

  bool _isTransient(Failure failure) =>
      failure.code == ErrorCode.networkError ||
      failure.code == ErrorCode.serverError ||
      failure.code == ErrorCode.rateLimited ||
      (failure.code == ErrorCode.validationError &&
          failure.statusCode == 400 &&
          failure.details.isEmpty);

  void signedIn(AuthSession session) => state = AsyncData(session);

  void onboardingCompleted() {
    final session = state.value;
    if (session == null) return;
    state = AsyncData(session.copyWith(needsOnboarding: false));
  }

  Future<void> signOut({bool allDevices = false}) async {
    try {
      await ref.read(platformRepositoryProvider).unregisterDevice();
    } catch (_) {}
    await ref.read(authRepositoryProvider).signOut(allDevices: allDevices);
    state = const AsyncData(null);
  }

  /// Clears tokens locally only. Use after account deletion — the server already
  /// revoked every session, so logout/unregister calls would fail as "wrong".
  Future<void> clearLocalSession() async {
    try {
      ref.read(chatSocketProvider).disconnect();
    } catch (_) {}
    await ref.read(tokenStoreProvider).clear();
    state = const AsyncData(null);
  }
}

final sessionViewModelProvider =
    AsyncNotifierProvider<SessionViewModel, AuthSession?>(SessionViewModel.new);
