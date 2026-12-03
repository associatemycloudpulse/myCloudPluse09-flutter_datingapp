import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/repository_providers.dart';
import '../../../../core/errors/failure.dart';
import '../../data/services/google_auth_service.dart';
import '../../domain/legal.dart';
import '../../domain/phone_number.dart';
import '../providers/signup_draft_provider.dart';
import 'session_view_model.dart';

enum SignInStep { phone, otp, email }

class SignInState {
  const SignInState({
    this.step = SignInStep.phone,
    this.phoneNumber = '',
    this.isSubmitting = false,
    this.failure,
    this.resendAfter = Duration.zero,
    this.codesSent = 0,
    this.otpInputEpoch = 0,
  });

  final SignInStep step;

  /// E.164, e.g. `+919876543210`.
  final String phoneNumber;
  final bool isSubmitting;
  final Failure? failure;

  /// How long after the latest code was sent before another may be requested.
  final Duration resendAfter;

  /// Increments on every successful send so the view can restart its timer.
  final int codesSent;

  /// Bumps when the OTP text field should be cleared (resend / wrong code).
  final int otpInputEpoch;

  SignInState copyWith({
    SignInStep? step,
    bool? isSubmitting,
    Failure? failure,
    Duration? resendAfter,
    int? codesSent,
    int? otpInputEpoch,
  }) => SignInState(
    step: step ?? this.step,
    phoneNumber: phoneNumber,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    failure: failure,
    resendAfter: resendAfter ?? this.resendAfter,
    codesSent: codesSent ?? this.codesSent,
    otpInputEpoch: otpInputEpoch ?? this.otpInputEpoch,
  );
}

class SignInViewModel extends Notifier<SignInState> {
  @override
  SignInState build() => const SignInState();

  Future<void> requestOtp({
    required String dialCode,
    required String nationalNumber,
  }) async {
    final phone = PhoneNumberRules.combine(dialCode, nationalNumber);
    final invalid = PhoneNumberRules.validationMessage(
      dialCode: dialCode,
      nationalNumber: nationalNumber,
    );
    if (invalid != null) {
      state = SignInState(
        phoneNumber: phone,
        failure: Failure(
          ErrorCode.validationError,
          message: invalid,
          details: const [
            FieldError(field: 'phoneNumber', reason: 'INVALID_FORMAT'),
          ],
        ),
      );
      return;
    }
    state = SignInState(phoneNumber: phone, isSubmitting: true);
    await _send(failureStep: SignInStep.phone);
  }

  Future<void> resendOtp() async {
    if (state.isSubmitting || state.phoneNumber.isEmpty) return;
    state = state.copyWith(isSubmitting: true, failure: null);
    await _send(failureStep: SignInStep.otp);
  }

  Future<void> _send({required SignInStep failureStep}) async {
    try {
      final challenge = await ref
          .read(authRepositoryProvider)
          .requestOtp(state.phoneNumber);
      if (!ref.mounted) return;
      state = state.copyWith(
        step: SignInStep.otp,
        isSubmitting: false,
        resendAfter: challenge.resendAfter,
        codesSent: state.codesSent + 1,
        otpInputEpoch: state.otpInputEpoch + 1,
      );
    } on Failure catch (failure) {
      if (!ref.mounted) return;
      state = state.copyWith(
        step: failureStep,
        isSubmitting: false,
        failure: failure,
      );
    }
  }

  Future<void> verifyOtp(String code) async {
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      state = state.copyWith(
        failure: const Failure(
          ErrorCode.validationError,
          message: 'Enter the 6-digit code.',
        ),
      );
      return;
    }
    state = state.copyWith(isSubmitting: true);
    try {
      final session = await ref
          .read(authRepositoryProvider)
          .verifyOtp(phoneNumber: state.phoneNumber, code: code);
      if (!ref.mounted) return;
      ref.read(sessionViewModelProvider.notifier).signedIn(session);
    } on Failure catch (failure) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        failure: _friendlyOtpFailure(failure),
        otpInputEpoch: state.otpInputEpoch + 1,
      );
    }
  }

  Failure _friendlyOtpFailure(Failure failure) {
    if (failure.code == ErrorCode.otpInvalid) {
      return const Failure(
        ErrorCode.otpInvalid,
        message: 'Incorrect OTP. Please fill correct OTP.',
      );
    }
    if (failure.code == ErrorCode.otpExpired) {
      return const Failure(
        ErrorCode.otpExpired,
        message: 'That code has expired. Request a new one.',
      );
    }
    return failure;
  }

  void clearFailure() {
    if (state.failure != null) {
      state = state.copyWith();
    }
  }

  void changePhoneNumber() =>
      state = SignInState(phoneNumber: state.phoneNumber);

  void useEmail() => state = const SignInState(step: SignInStep.email);

  void usePhone() => state = const SignInState();

  Future<void> loginWithEmail({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isSubmitting: true, failure: null);
    try {
      final session = await ref
          .read(authRepositoryProvider)
          .login(email: email, password: password);
      if (!ref.mounted) return;
      ref.read(sessionViewModelProvider.notifier).signedIn(session);
    } on Failure catch (failure) {
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false, failure: failure);
    }
  }

  Future<void> registerWithEmail({
    required String email,
    required String password,
    required String displayName,
    required DateTime dateOfBirth,
  }) async {
    state = state.copyWith(isSubmitting: true, failure: null);
    try {
      final session = await ref.read(authRepositoryProvider).register(
        email: email,
        password: password,
        displayName: displayName,
        dateOfBirth: dateOfBirth,
        acceptedTermsVersion: LegalDocuments.currentTermsVersion,
      );
      if (!ref.mounted) return;
      ref.read(signupDraftProvider.notifier).save(
        displayName: displayName,
        dateOfBirth: dateOfBirth,
      );
      ref.read(sessionViewModelProvider.notifier).signedIn(session);
    } on Failure catch (failure) {
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false, failure: failure);
    }
  }

  Future<void> socialSignIn(String provider) async {
    state = state.copyWith(isSubmitting: true, failure: null);
    try {
      final idToken = provider == 'google'
          ? await GoogleAuthService(
              serverClientId: const String.fromEnvironment(
                'GOOGLE_SERVER_CLIENT_ID',
              ),
              clientId: const String.fromEnvironment('GOOGLE_CLIENT_ID'),
            ).idToken()
          : '';
      if (provider == 'google' && idToken.isEmpty) {
        throw const Failure(
          ErrorCode.featureNotConfigured,
          message: 'Google Sign-In did not return a token.',
        );
      }
      final session = await ref
          .read(authRepositoryProvider)
          .socialSignIn(provider: provider, idToken: idToken);
      if (!ref.mounted) return;
      ref.read(sessionViewModelProvider.notifier).signedIn(session);
    } on Failure catch (failure) {
      if (!ref.mounted) return;
      state = state.copyWith(isSubmitting: false, failure: failure);
    }
  }
}

final signInViewModelProvider =
    NotifierProvider.autoDispose<SignInViewModel, SignInState>(
      SignInViewModel.new,
    );
