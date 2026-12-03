import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_controls.dart';
import '../../../../core/widgets/state_views.dart';
import '../viewmodels/session_view_model.dart';

class SplashView extends ConsumerStatefulWidget {
  const SplashView({super.key});

  @override
  ConsumerState<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends ConsumerState<SplashView> {
  var _autoRetried = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      sessionViewModelProvider,
      (previous, next) {
        if (!next.hasError || next.isLoading || _autoRetried) return;
        _autoRetried = true;
        Future<void>.delayed(const Duration(seconds: 2), () {
          if (!mounted) return;
          ref.invalidate(sessionViewModelProvider);
        });
      },
      fireImmediately: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionViewModelProvider);
    if (session.hasError && !session.isLoading) {
      return Scaffold(
        body: SafeArea(
          child: ErrorView(
            error: session.error!,
            onRetry: () {
              _autoRetried = false;
              ref.invalidate(sessionViewModelProvider);
            },
          ),
        ),
      );
    }
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandMark(size: 80, color: AppColors.white),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Dating Cloud',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: AppColors.white),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
