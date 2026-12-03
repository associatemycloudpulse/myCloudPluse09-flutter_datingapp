import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Holds Create-account fields so onboarding can prefill birthday (and name).
class SignupDraft {
  const SignupDraft({this.displayName, this.dateOfBirth});

  final String? displayName;
  final DateTime? dateOfBirth;

  SignupDraft copyWith({
    String? displayName,
    DateTime? dateOfBirth,
  }) => SignupDraft(
    displayName: displayName ?? this.displayName,
    dateOfBirth: dateOfBirth ?? this.dateOfBirth,
  );
}

class SignupDraftNotifier extends Notifier<SignupDraft> {
  @override
  SignupDraft build() => const SignupDraft();

  void save({required String displayName, required DateTime dateOfBirth}) {
    state = SignupDraft(
      displayName: displayName.trim(),
      dateOfBirth: DateTime.utc(
        dateOfBirth.year,
        dateOfBirth.month,
        dateOfBirth.day,
      ),
    );
  }

  void clear() => state = const SignupDraft();
}

final signupDraftProvider =
    NotifierProvider<SignupDraftNotifier, SignupDraft>(SignupDraftNotifier.new);
