import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../dev/mock/mock_auth_defaults.dart';
import '../../domain/phone_number.dart';
import '../viewmodels/sign_in_view_model.dart';
import '../widgets/auth_field_style.dart';
import '../widgets/auth_provider_buttons.dart';

class SignInView extends ConsumerStatefulWidget {
  const SignInView({super.key});

  /// Flip to `true` when email / Google sign-in should show again.
  static const showEmailAndGoogleLogin = false;

  @override
  ConsumerState<SignInView> createState() => _SignInViewState();
}

class _SignInViewState extends ConsumerState<SignInView> {
  late final MockAuthDefaults? _defaults = ref.read(mockAuthDefaultsProvider);
  late final _phone = TextEditingController(text: _defaults?.nationalNumber);
  late final _code = TextEditingController(text: _defaults?.otpCode);
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _obscure = true;
  late String _countryCode = () {
    final dial = _defaults?.dialCode ?? PhoneNumberRules.dialCodes.first.code;
    for (final item in PhoneNumberRules.dialCodes) {
      if (item.code == dial) return item.countryCode;
    }
    return PhoneNumberRules.dialCodes.first.countryCode;
  }();

  String get _dialCode =>
      PhoneNumberRules.dialCodes
          .firstWhere(
            (item) => item.countryCode == _countryCode,
            orElse: () => PhoneNumberRules.dialCodes.first,
          )
          .code;

  int get _nationalLength =>
      PhoneNumberRules.findDialCode(_dialCode)?.nationalLength ?? 15;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(signInViewModelProvider);
    final viewModel = ref.read(signInViewModelProvider.notifier);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: AppColors.textMuted,
    );
    final isOtp = state.step == SignInStep.otp;
    final isEmail = state.step == SignInStep.email;

    ref.listen(signInViewModelProvider, (previous, next) {
      if (previous == null) return;
      if (next.otpInputEpoch > previous.otpInputEpoch &&
          next.step == SignInStep.otp) {
        _code.clear();
      }
      if (next.failure != null &&
          previous.failure != next.failure &&
          next.step == SignInStep.otp) {
        Future<void>.delayed(const Duration(seconds: 3), () {
          if (!mounted) return;
          final current = ref.read(signInViewModelProvider);
          if (identical(current.failure, next.failure)) {
            ref.read(signInViewModelProvider.notifier).clearFailure();
          }
        });
      }
    });

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE8F1), AppColors.background],
            stops: [0, 0.38],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: RoundIconButton(
                  key: const Key('signIn.back'),
                  icon: Icons.chevron_left_rounded,
                  tooltip: isOtp
                      ? 'Use a different number'
                      : isEmail
                      ? 'Back'
                      : 'Back',
                  onPressed: state.isSubmitting
                      ? null
                      : isOtp
                      ? viewModel.changePhoneNumber
                      : isEmail
                      ? viewModel.usePhone
                      : () => context.canPop()
                          ? context.pop()
                          : context.go(RoutePaths.welcome),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (!isOtp && !isEmail) ...[
                const BrandMark(size: 64, color: AppColors.primary),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Welcome back',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  SignInView.showEmailAndGoogleLogin
                      ? 'Sign in with your phone, email, or Google.'
                      : 'Sign in with your phone number.',
                  textAlign: TextAlign.center,
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.xl),
              ] else ...[
                Text(
                  isOtp
                      ? 'Enter your code'
                      : 'Continue with email',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              if (isEmail) ...[
                Text(
                  'Use the email and password for your Dating Cloud account.',
                  style: muted,
                ),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: _email,
                  enabled: !state.isSubmitting,
                  style: AuthFieldStyle.value(context),
                  cursorColor: AppColors.primary,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    hintText: 'you@email.com',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _password,
                  enabled: !state.isSubmitting,
                  obscureText: _obscure,
                  style: AuthFieldStyle.value(context),
                  cursorColor: AppColors.primary,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: state.isSubmitting
                        ? null
                        : () => context.push(RoutePaths.forgotPassword),
                    child: const Text('Forgot password?'),
                  ),
                ),
              ] else if (isOtp) ...[
                Text(
                  'We sent a 6-digit code to ${state.phoneNumber}.',
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: AppSpacing.xl),
                _CodeInput(
                  controller: _code,
                  enabled: !state.isSubmitting,
                  onSubmitted: () => viewModel.verifyOtp(_code.text.trim()),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Didn’t get anything? No worries, let’s try again.',
                  style: muted,
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _ResendButton(
                    key: ValueKey(state.codesSent),
                    wait: state.resendAfter,
                    enabled: !state.isSubmitting,
                    onResend: viewModel.resendOtp,
                  ),
                ),
              ] else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 108,
                      child: DropdownButtonFormField<String>(
                        key: const Key('signIn.dialCode'),
                        initialValue: _countryCode,
                        isExpanded: true,
                        style: AuthFieldStyle.dropdown(context),
                        dropdownColor: AppColors.white,
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                        ),
                        icon: const Icon(
                          Icons.arrow_drop_down_rounded,
                          color: AppColors.darkGray,
                        ),
                        items: [
                          for (final d in PhoneNumberRules.dialCodes)
                            DropdownMenuItem(
                              value: d.countryCode,
                              child: Text(
                                d.code,
                                overflow: TextOverflow.ellipsis,
                                style: AuthFieldStyle.dropdown(context),
                              ),
                            ),
                        ],
                        onChanged: state.isSubmitting
                            ? null
                            : (value) => setState(() => _countryCode = value!),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TextField(
                        key: const Key('signIn.phone'),
                        controller: _phone,
                        enabled: !state.isSubmitting,
                        keyboardType: TextInputType.phone,
                        style: AuthFieldStyle.value(context),
                        cursorColor: AppColors.primary,
                        autofillHints: const [
                          AutofillHints.telephoneNumberNational,
                        ],
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(_nationalLength),
                        ],
                        decoration: const InputDecoration(
                          hintText: 'Mobile number',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _sendCode(viewModel),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'We’ll text a code to sign in. Your number stays private.',
                  style: muted,
                ),
              ],
              if (state.failure != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  state.failure!.message,
                  key: const Key('signIn.error'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                key: const Key('signIn.submit'),
                onPressed: state.isSubmitting ||
                        (!isOtp &&
                            !isEmail &&
                            !PhoneNumberRules.isValidNational(
                              dialCode: _dialCode,
                              nationalNumber: _phone.text,
                            ))
                    ? null
                    : () {
                        if (isOtp) {
                          viewModel.verifyOtp(_code.text.trim());
                        } else if (isEmail) {
                          viewModel.loginWithEmail(
                            email: _email.text.trim(),
                            password: _password.text,
                          );
                        } else {
                          _sendCode(viewModel);
                        }
                      },
                child: state.isSubmitting
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(
                        isOtp
                            ? 'Submit'
                            : isEmail
                            ? 'Sign in'
                            : 'Continue with phone',
                      ),
              ),
              if (!isOtp && !isEmail) ...[
                if (SignInView.showEmailAndGoogleLogin) ...[
                  const SizedBox(height: AppSpacing.lg),
                  const AuthOrDivider(),
                  const SizedBox(height: AppSpacing.lg),
                  AuthProviderButton(
                    key: const Key('signIn.email'),
                    label: 'Continue with Email',
                    leading: const EmailGlyph(),
                    enabled: !state.isSubmitting,
                    onPressed: viewModel.useEmail,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AuthProviderButton(
                    key: const Key('signIn.google'),
                    label: 'Continue with Google',
                    leading: const GoogleGlyph(),
                    enabled: !state.isSubmitting,
                    onPressed: () => viewModel.socialSignIn('google'),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('New here?', style: muted),
                    TextButton(
                      onPressed: state.isSubmitting
                          ? null
                          : () => context.push(RoutePaths.signUp),
                      child: const Text('Create account'),
                    ),
                  ],
                ),
              ],
              if (isEmail) ...[
                const SizedBox(height: AppSpacing.md),
                TextButton(
                  onPressed: state.isSubmitting
                      ? null
                      : () => context.push(RoutePaths.signUp),
                  child: const Text('Need an account? Sign up'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _sendCode(SignInViewModel viewModel) =>
      viewModel.requestOtp(dialCode: _dialCode, nationalNumber: _phone.text);
}

class _CodeInput extends StatefulWidget {
  const _CodeInput({
    required this.controller,
    required this.enabled,
    required this.onSubmitted,
  });

  static const length = 6;

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSubmitted;

  @override
  State<_CodeInput> createState() => _CodeInputState();
}

class _CodeInputState extends State<_CodeInput> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Stack(
      children: [
        ListenableBuilder(
          listenable: Listenable.merge([widget.controller, _focus]),
          builder: (context, _) {
            final code = widget.controller.text;
            final active = code.length.clamp(0, _CodeInput.length - 1);
            return Row(
              children: [
                for (var i = 0; i < _CodeInput.length; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _focus.hasFocus && i == active
                              ? AppColors.primary
                              : i < code.length
                              ? theme.colorScheme.onSurfaceVariant
                              : theme.colorScheme.outline,
                          width: _focus.hasFocus && i == active ? 2 : 1.5,
                        ),
                      ),
                      child: Text(
                        i < code.length ? code[i] : '',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: AppColors.darkGray,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        Positioned.fill(
          child: TextField(
            key: const Key('signIn.code'),
            controller: widget.controller,
            focusNode: _focus,
            enabled: widget.enabled,
            autofocus: true,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(_CodeInput.length),
            ],
            showCursor: false,
            enableInteractiveSelection: false,
            autocorrect: false,
            enableSuggestions: false,
            style: const TextStyle(color: Colors.transparent),
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              counterText: '',
              semanticCounterText: '6-digit code',
            ),
            onSubmitted: (_) => widget.onSubmitted(),
          ),
        ),
      ],
    );
  }
}

class _ResendButton extends StatefulWidget {
  const _ResendButton({
    super.key,
    required this.wait,
    required this.enabled,
    required this.onResend,
  });

  final Duration wait;
  final bool enabled;
  final VoidCallback onResend;

  @override
  State<_ResendButton> createState() => _ResendButtonState();
}

class _ResendButtonState extends State<_ResendButton> {
  late int _secondsLeft = widget.wait.inSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (_secondsLeft > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() => _secondsLeft--);
        if (_secondsLeft <= 0) timer.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _secondsLeft > 0;
    return TextButton(
      key: const Key('signIn.resend'),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: waiting || !widget.enabled ? null : widget.onResend,
      child: Text(waiting ? 'Resend code in ${_secondsLeft}s' : 'Resend code'),
    );
  }
}
