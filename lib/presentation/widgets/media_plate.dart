import 'package:flutter/material.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/media_helpers.dart';
import '../../domain/entities/media_asset.dart';
import 'artifact_lightbox.dart';

/// Displays a bundled documentary WebP asset safely.
/// Automatically frames tall artifacts, plaques, and wide friezes in a museum
/// archival plinth using BoxFit.contain so artifacts are NEVER cropped.
class MediaPlate extends StatelessWidget {
  const MediaPlate({
    super.key,
    required this.media,
    required this.locale,
    this.aspectRatio = 4 / 3,
    this.useThumbnail = false,
    this.forceContain = false,
    this.showPlinthBrackets = false,
    this.showCredit = false,
    this.enableLightbox = false,
    this.borderRadius = 12,
    this.onDark = false,
    this.dateNoteOverride,
  });

  final MediaAsset? media;
  final String locale;
  final double aspectRatio;
  final bool useThumbnail;
  final bool forceContain;
  final bool showPlinthBrackets;
  final bool showCredit;
  final bool enableLightbox;
  final double borderRadius;
  final bool onDark;
  final String? dateNoteOverride;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final m = media;
    if (m == null) {
      return AspectRatio(
        aspectRatio: aspectRatio,
        child: Container(
          decoration: BoxDecoration(
            color: onDark ? MusnadColors.obsidianElevated : p.surfaceSoft,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: onDark ? MusnadColors.borderDarkHairline : p.hairline,
            ),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(16),
          child: Text(
            locale == 'en'
                ? 'Documentary photograph unavailable'
                : 'لا تتوفر صورة وثائقية لهذا السجل',
            textAlign: TextAlign.center,
            style: MusnadTypography.caption(
              locale,
              color: onDark ? MusnadColors.textOnDarkMuted : MusnadColors.textMuted,
            ),
          ),
        ),
      );
    }

    final contain = shouldUseMuseumContain(
      width: m.width,
      height: m.height,
      forceContain: forceContain,
      slotAspectRatio: aspectRatio,
    );
    final assetPath = useThumbnail ? m.thumbAssetPath : m.assetPath;

    Widget imageWidget = Image.asset(
      assetPath,
      fit: contain ? BoxFit.contain : BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: onDark ? MusnadColors.textOnDarkMuted : MusnadColors.textMuted,
        ),
      ),
    );

    if (contain) {
      imageWidget = Padding(
        padding: const EdgeInsets.all(12),
        child: imageWidget,
      );
    }

    Widget frame = AspectRatio(
      aspectRatio: aspectRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Container(
          decoration: BoxDecoration(
            color: onDark ? const Color(0xFF141612) : p.plinth,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: onDark
                  ? MusnadColors.antiqueGold.withValues(alpha: 0.25)
                  : p.hairline,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              imageWidget,
              if (showPlinthBrackets && contain)
                const _PlinthCornerBrackets(),
              if (enableLightbox)
                PositionedDirectional(
                  bottom: 10,
                  end: 10,
                  child: Material(
                    color: MusnadColors.obsidian.withValues(alpha: 0.78),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => ArtifactLightbox.show(
                        context,
                        media: m,
                        locale: locale,
                        dateNote: dateNoteOverride ?? m.locationNote,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.zoom_in_rounded,
                              size: 16,
                              color: MusnadColors.ivory,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              locale == 'en' ? 'Inspect' : 'معاينة',
                              style: TextStyle(
                                fontFamily: MusnadTypography.uiFamily(locale),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: MusnadColors.ivory,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (enableLightbox) {
      frame = GestureDetector(
        onTap: () => ArtifactLightbox.show(
          context,
          media: m,
          locale: locale,
          dateNote: dateNoteOverride ?? m.locationNote,
        ),
        child: frame,
      );
    }

    if (!showCredit) return frame;

    final caption = m.localizedCaption(locale);
    final credit = m.creditLine;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        frame,
        if ((caption != null && caption.isNotEmpty) || credit.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                if (caption != null && caption.isNotEmpty)
                  TextSpan(
                    text: caption,
                    style: TextStyle(
                      color: onDark ? MusnadColors.ivory : MusnadColors.charcoal,
                    ),
                  ),
                if (caption != null && caption.isNotEmpty && credit.isNotEmpty)
                  const TextSpan(text: '  ·  '),
                if (credit.isNotEmpty)
                  TextSpan(
                    text: credit,
                    style: TextStyle(
                      color: onDark
                          ? MusnadColors.textOnDarkMuted
                          : MusnadColors.textMuted,
                    ),
                  ),
              ],
            ),
            style: MusnadTypography.caption(
              locale,
              size: 12,
              color: onDark ? MusnadColors.textOnDarkMuted : MusnadColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }
}

class _PlinthCornerBrackets extends StatelessWidget {
  const _PlinthCornerBrackets();

  @override
  Widget build(BuildContext context) {
    final color = MusnadColors.sabaeanRed.withValues(alpha: 0.36);
    return IgnorePointer(
      child: Stack(
        children: [
          PositionedDirectional(
            top: 10,
            start: 10,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                border: BorderDirectional(
                  top: BorderSide(color: color, width: 1.5),
                  start: BorderSide(color: color, width: 1.5),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            bottom: 10,
            end: 10,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                border: BorderDirectional(
                  bottom: BorderSide(color: color, width: 1.5),
                  end: BorderSide(color: color, width: 1.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
