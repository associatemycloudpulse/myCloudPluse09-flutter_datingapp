import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_controls.dart';
import '../viewmodels/sign_in_view_model.dart';
import '../widgets/auth_field_style.dart';

class SignUpView extends ConsumerStatefulWidget {
  const SignUpView({super.key});

  @override
  ConsumerState<SignUpView> createState() => _SignUpViewState();
}

class _SignUpViewState extends ConsumerState<SignUpView> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  var _obscure = true;
  DateTime _dob = DateTime.utc(2000, 1, 1);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(signInViewModelProvider);
    final viewModel = ref.read(signInViewModelProvider.notifier);
    final theme = Theme.of(context);

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE8F1), AppColors.background],
            stops: [0, 0.35],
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
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Back',
                  onPressed: state.isSubmitting
                      ? null
                      : () => context.canPop()
                          ? context.pop()
                          : context.go(RoutePaths.signIn),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const BrandMark(size: 56, color: AppColors.primary),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Create your account',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Join Dating Cloud and meet people nearby.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              TextField(
                controller: _name,
                enabled: !state.isSubmitting,
                style: AuthFieldStyle.value(context),
                cursorColor: AppColors.primary,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Display name',
                  hintText: 'How others will see you',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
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
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _password,
                enabled: !state.isSubmitting,
                obscureText: _obscure,
                style: AuthFieldStyle.value(context),
                cursorColor: AppColors.primary,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: 'Password',
                  hintText: 'At least 10 characters',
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
              const SizedBox(height: AppSpacing.md),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Date of birth',
                  style: AuthFieldStyle.value(context),
                ),
                subtitle: Text(
                  '${_dob.year}-${_dob.month.toString().padLeft(2, '0')}-${_dob.day.toString().padLeft(2, '0')}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.darkGray,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                trailing: const Icon(Icons.calendar_month_outlined),
                onTap: state.isSubmitting
                    ? null
                    : () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _dob,
                          firstDate: DateTime(1950),
                          lastDate: DateTime.now().subtract(
                            const Duration(days: 365 * 18),
                          ),
                        );
                        if (picked != null) {
                          setState(
                            () => _dob = DateTime.utc(
                              picked.year,
                              picked.month,
                              picked.day,
                            ),
                          );
                        }
                      },
              ),
              if (state.failure != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  state.failure!.message,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: state.isSubmitting
                    ? null
                    : () => viewModel.registerWithEmail(
                        email: _email.text.trim(),
                        password: _password.text,
                        displayName: _name.text.trim(),
                        dateOfBirth: _dob,
                      ),
                child: state.isSubmitting
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Create account'),
              ),
              const SizedBox(height: AppSpacing.lg),
              TextButton(
                onPressed: state.isSubmitting
                    ? null
                    : () => context.go(RoutePaths.signIn),
                child: const Text('Already have an account? Sign in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
