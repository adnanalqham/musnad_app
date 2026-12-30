import 'package:flutter/material.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';

/// Shared mobile-native museum primitives: open surfaces, hairline rules,
/// generous touch targets, full Light/Dark awareness.

class MusnadSheetHandle extends StatelessWidget {
  const MusnadSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    return Center(
      child: Container(
        width: 36,
        height: 4,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: p.hairline,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// Hairline-separated key/value row styled like a museum wall placard.
class MusnadSpecRow extends StatelessWidget {
  const MusnadSpecRow({
    super.key,
    required this.label,
    required this.value,
    required this.locale,
    this.ltrValue = false,
    this.showDivider = true,
  });

  final String label;
  final String value;
  final String locale;
  final bool ltrValue;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(bottom: BorderSide(color: p.hairline))
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 106,
            child: Text(
              label,
              style: MusnadTypography.caption(locale, size: 12.2, color: p.textMuted),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ltrValue
                ? Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      value,
                      textAlign: locale == 'ar' ? TextAlign.right : TextAlign.left,
                      style: MusnadTypography.body(
                        locale,
                        size: 13.8,
                        color: p.text,
                        weight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  )
                : Text(
                    value,
                    style: MusnadTypography.body(
                      locale,
                      size: 13.8,
                      color: p.text,
                      weight: FontWeight.w600,
                      height: 1.45,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Open-surface list row separated by a crisp hairline.
class MusnadListRow extends StatelessWidget {
  const MusnadListRow({
    super.key,
    required this.title,
    required this.locale,
    this.subtitle,
    this.kicker,
    this.leading,
    this.trailing,
    this.onTap,
    this.showDivider = true,
    this.verticalPadding = 13,
  });

  final String title;
  final String locale;
  final String? subtitle;
  final String? kicker;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final isEn = locale == 'en';
    final content = Container(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(bottom: BorderSide(color: p.hairline))
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (kicker != null && kicker!.isNotEmpty) ...[
                  Text(
                    kicker!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MusnadTypography.caption(
                      locale,
                      size: 11.4,
                      color: p.accent,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: MusnadTypography.heading(
                    locale,
                    size: 15,
                    color: p.text,
                    height: 1.32,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MusnadTypography.caption(
                      locale,
                      size: 12.2,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing ??
              Icon(
                isEn ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
                size: 20,
                color: p.textMuted,
              ),
        ],
      ),
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(MusnadRadius.sm),
      child: content,
    );
  }
}

/// Sleek single-line pill search field tailored for mobile headers.
class MusnadSearchField extends StatelessWidget {
  const MusnadSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.onClear,
    this.onSubmitted,
    this.autofocus = false,
    this.trailing,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    return Container(
      constraints: const BoxConstraints(minHeight: MusnadSpace.minTouch),
      padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(MusnadRadius.pill),
        border: Border.all(color: p.hairline),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            size: 20,
            color: p.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: autofocus,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              style: TextStyle(color: p.text, fontSize: 14.5),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: TextStyle(color: p.textMuted, fontSize: 14),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          if (controller.text.isNotEmpty && onClear != null)
            IconButton(
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded, size: 18),
              color: p.textMuted,
              visualDensity: VisualDensity.compact,
            ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Compact native filter trigger displaying an active filter count dot/number.
class MusnadFilterButton extends StatelessWidget {
  const MusnadFilterButton({
    super.key,
    required this.activeCount,
    required this.onPressed,
    required this.tooltip,
  });

  final int activeCount;
  final VoidCallback onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final active = activeCount > 0;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: active ? p.text : p.surface,
        foregroundColor: active ? p.background : p.text,
        minimumSize: const Size(MusnadSpace.minTouch, MusnadSpace.minTouch),
        side: BorderSide(color: active ? p.text : p.hairline),
        shape: const CircleBorder(),
      ),
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.tune_rounded, size: 20),
          if (active)
            PositionedDirectional(
              top: -6,
              end: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
                decoration: BoxDecoration(
                  color: MusnadColors.sabaeanRed,
                  borderRadius: BorderRadius.circular(MusnadRadius.pill),
                ),
                child: Text(
                  '$activeCount',
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: MusnadColors.ivory,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Quiet editorial notice line without heavy nested card chrome.
class MusnadInlineNotice extends StatelessWidget {
  const MusnadInlineNotice({
    super.key,
    required this.text,
    required this.locale,
    this.isWarning = false,
    this.icon,
  });

  final String text;
  final String locale;
  final bool isWarning;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final accent = isWarning ? p.accent : p.gold;
    return Container(
      decoration: BoxDecoration(
        color: isWarning
            ? p.accent.withValues(alpha: p.isDark ? 0.14 : 0.06)
            : p.surfaceSoft,
        borderRadius: BorderRadius.circular(MusnadRadius.md),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      icon ??
                          (isWarning
                              ? Icons.policy_outlined
                              : Icons.info_outline_rounded),
                      size: 16.5,
                      color: isWarning ? p.accent : p.textSecondary,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        text,
                        style: MusnadTypography.caption(
                          locale,
                          size: 12,
                          color: p.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows a native bottom sheet wrapper for filter options or compact actions.
Future<void> showMusnadBottomSheet({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final p = context.musnad;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(MusnadRadius.xl)),
    ),
    builder: builder,
  );
}
