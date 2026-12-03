import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/errors/failure.dart';

/// Obtains a Google ID token for `POST /auth/social/google`.
class GoogleAuthService {
  GoogleAuthService({this.serverClientId = '', this.clientId = ''});

  final String serverClientId;
  final String clientId;
  var _ready = false;

  Future<void> _ensureInitialized() async {
    if (_ready) return;
    await GoogleSignIn.instance.initialize(
      clientId: clientId.isEmpty ? null : clientId,
      serverClientId: serverClientId.isEmpty ? null : serverClientId,
    );
    _ready = true;
  }

  /// Returns a non-empty Google ID token, or throws [Failure].
  Future<String> idToken() async {
    try {
      await _ensureInitialized();
      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw const Failure(
          ErrorCode.featureNotConfigured,
          message: 'Google Sign-In is not available on this device.',
        );
      }
      final account = await GoogleSignIn.instance.authenticate();
      final token = account.authentication.idToken?.trim() ?? '';
      if (token.isEmpty) {
        throw const Failure(
          ErrorCode.featureNotConfigured,
          message:
              'Google did not return an ID token. Add GOOGLE_SERVER_CLIENT_ID '
              '(Web client ID) in .env and ensure Google Sign-In is set up.',
        );
      }
      return token;
    } on Failure {
      rethrow;
    } on GoogleSignInException catch (error) {
      debugPrint('Google Sign-In failed: $error');
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const Failure(
          ErrorCode.validationError,
          message: 'Google Sign-In was cancelled.',
        );
      }
      throw Failure(
        ErrorCode.featureNotConfigured,
        message: error.description?.trim().isNotEmpty == true
            ? error.description!
            : 'Google Sign-In failed. Check Google Cloud / Play Console setup.',
      );
    } catch (error, stack) {
      debugPrint('Google Sign-In error: $error\n$stack');
      throw const Failure(
        ErrorCode.featureNotConfigured,
        message:
            'Google Sign-In is not configured yet. Use email or phone, or add '
            'GOOGLE_SERVER_CLIENT_ID and SHA-1 in Google Cloud.',
      );
    }
  }
}
