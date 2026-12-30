import 'package:flutter/material.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_typography.dart';

class EditorialSectionHeader extends StatelessWidget {
  const EditorialSectionHeader({
    super.key,
    required this.title,
    required this.locale,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.onDark = false,
  });

  final String title;
  final String locale;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: MusnadTypography.display(
                  locale,
                  size: locale == 'en' ? 24 : 23,
                  color: onDark ? MusnadColors.surface : MusnadColors.charcoal,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: MusnadTypography.caption(
                    locale,
                    size: 13,
                    color: onDark
                        ? MusnadColors.textOnDarkMuted
                        : MusnadColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(width: 12),
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontFamily: MusnadTypography.uiFamily(locale),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: onDark
                      ? MusnadColors.antiqueGoldSoft
                      : MusnadColors.sabaeanRed,
                  decoration: TextDecoration.underline,
                  decorationColor: (onDark
                          ? MusnadColors.antiqueGoldSoft
                          : MusnadColors.sabaeanRed)
                      .withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.locale,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  final String locale;
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: p.surfaceSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.hairline),
              ),
              child: Icon(icon, size: 25, color: p.accent),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: MusnadTypography.heading(locale, size: 17, color: p.text),
            ),
            if (message != null && message!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: MusnadTypography.body(
                  locale,
                  size: 13.5,
                  color: p.textMuted,
                ),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class BrandLogoMark extends StatelessWidget {
  const BrandLogoMark({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Image.asset(
        'assets/images/brand/logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
    );
  }
}

class MusnadDraftingBackdrop extends StatelessWidget {
  const MusnadDraftingBackdrop({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: MusnadColors.obsidian,
      ),
      child: CustomPaint(
        painter: _DraftingGridPainter(),
        child: child,
      ),
    );
  }
}

class _DraftingGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = MusnadColors.antiqueGold.withValues(alpha: 0.055)
      ..strokeWidth = 0.8;
    const step = 64.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
    final arcPaint = Paint()
      ..color = MusnadColors.antiqueGold.withValues(alpha: 0.11)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(Offset(size.width * 0.1, -60), 220, arcPaint);
    canvas.drawCircle(Offset(size.width * 0.9, size.height + 60), 190, arcPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
