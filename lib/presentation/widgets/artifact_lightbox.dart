import 'package:flutter/material.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/external_link_helper.dart';
import '../../domain/entities/media_asset.dart';

/// Full-screen pinch-to-zoom museum lightbox displaying the full-resolution
/// local WebP plate alongside complete provenance, creator, and license metadata.
class ArtifactLightbox extends StatelessWidget {
  const ArtifactLightbox({
    super.key,
    required this.media,
    required this.locale,
    this.titleOverride,
    this.dateNote,
  });

  final MediaAsset media;
  final String locale;
  final String? titleOverride;
  final String? dateNote;

  static Future<void> show(
    BuildContext context, {
    required MediaAsset media,
    required String locale,
    String? titleOverride,
    String? dateNote,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black.withValues(alpha: 0.92),
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (ctx, anim, sec) => FadeTransition(
          opacity: anim,
          child: ArtifactLightbox(
            media: media,
            locale: locale,
            titleOverride: titleOverride,
            dateNote: dateNote,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAr = locale == 'ar';
    final title = titleOverride ?? media.localizedTitle(locale);
    final caption = media.localizedCaption(locale);

    return Scaffold(
      backgroundColor: MusnadColors.obsidian.withValues(alpha: 0.96),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: MusnadColors.ivory,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close_rounded),
          tooltip: isAr ? 'إغلاق' : 'Close',
        ),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: MusnadTypography.heading(
            locale,
            size: 15.5,
            color: MusnadColors.ivory,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              minScale: 0.85,
              maxScale: 4.5,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Image.asset(
                    media.assetPath,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              16 + MediaQuery.of(context).padding.bottom,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF141612),
              border: Border(
                top: BorderSide(color: MusnadColors.borderDarkHairline),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (caption != null && caption.isNotEmpty) ...[
                  Text(
                    caption,
                    style: MusnadTypography.body(
                      locale,
                      size: 13.5,
                      color: MusnadColors.ivory,
                      height: 1.55,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                ],
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (media.creator != null && media.creator!.isNotEmpty)
                      _MetaPill(
                        icon: Icons.photo_camera_outlined,
                        label: media.creator!,
                      ),
                    if (media.sourceInstitution != null &&
                        media.sourceInstitution!.isNotEmpty)
                      _MetaPill(
                        icon: Icons.museum_outlined,
                        label: media.sourceInstitution!,
                      ),
                    if (media.licenseName != null &&
                        media.licenseName!.isNotEmpty)
                      _MetaPill(
                        icon: Icons.verified_user_outlined,
                        label: media.licenseName!,
                        accent: true,
                      ),
                    if (media.width != null && media.height != null)
                      _MetaPill(
                        icon: Icons.aspect_ratio_rounded,
                        label: '${media.width}×${media.height}',
                      ),
                  ],
                ),
                if (dateNote != null && dateNote!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    dateNote!,
                    style: MusnadTypography.caption(
                      locale,
                      size: 12,
                      color: MusnadColors.textOnDarkMuted,
                    ),
                  ),
                ],
                if (media.sourceUrl != null && media.sourceUrl!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => showExternalReferenceSheet(
                      context,
                      locale: locale,
                      title: isAr ? 'المصدر الأصلي للصورة' : 'Original Image Source',
                      url: media.sourceUrl!,
                      note: media.attributionText,
                    ),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.link_rounded,
                            size: 15,
                            color: MusnadColors.antiqueGoldSoft,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isAr ? 'بيانات المصدر الأصلي' : 'View original source link',
                            style: MusnadTypography.caption(
                              locale,
                              size: 12.5,
                              color: MusnadColors.antiqueGoldSoft,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 13.5,
          color: accent ? MusnadColors.antiqueGold : MusnadColors.textOnDarkMuted,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: accent ? MusnadColors.antiqueGoldSoft : MusnadColors.textOnDarkMuted,
            fontWeight: accent ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
