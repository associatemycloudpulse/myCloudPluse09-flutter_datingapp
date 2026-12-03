import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

/// High-contrast text styles so typed values stay visible on auth screens.
abstract final class AuthFieldStyle {
  static TextStyle value(BuildContext context) {
    final base = Theme.of(context).textTheme.titleMedium;
    return (base ?? const TextStyle(fontSize: 17)).copyWith(
      color: AppColors.darkGray,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.1,
    );
  }

  static TextStyle dropdown(BuildContext context) => value(context);
}
