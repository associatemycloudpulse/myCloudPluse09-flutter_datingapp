import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';

/// Outlined continue button with a leading brand mark (email / Google).
class AuthProviderButton extends StatelessWidget {
  const AuthProviderButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.leading,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final Widget leading;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OutlinedButton(
      onPressed: enabled ? onPressed : null,
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.colorScheme.onSurface,
        backgroundColor: AppColors.white,
        side: const BorderSide(color: AppColors.outline),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          sizedBoxLogo(leading),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget sizedBoxLogo(Widget child) =>
      SizedBox(width: 22, height: 22, child: child);
}

class EmailGlyph extends StatelessWidget {
  const EmailGlyph({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.mail_rounded, size: 16, color: AppColors.primary),
    );
  }
}

/// Multicolor Google "G" mark (no asset dependency).
class GoogleGlyph extends StatelessWidget {
  const GoogleGlyph({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(painter: _GoogleGPainter(), size: Size(22, 22));
  }
}

class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.18
      ..strokeCap = StrokeCap.butt;

    final rect = Rect.fromLTWH(
      size.width * 0.12,
      size.height * 0.12,
      size.width * 0.76,
      size.height * 0.76,
    );

    // Blue arc (right)
    stroke.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.4, 1.6, false, stroke);
    // Green arc (bottom)
    stroke.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 1.2, 1.1, false, stroke);
    // Yellow arc (left-bottom)
    stroke.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.3, 0.9, false, stroke);
    // Red arc (top)
    stroke.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.2, 1.4, false, stroke);

    final bar = Paint()..color = const Color(0xFF4285F4);
    final midY = size.height * 0.48;
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.48, midY, size.width * 0.4, size.width * 0.16),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        const Expanded(child: Divider(color: AppColors.outline)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            'or',
            style: theme.textTheme.labelLarge?.copyWith(
              color: AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const Expanded(child: Divider(color: AppColors.outline)),
      ],
    );
  }
}
