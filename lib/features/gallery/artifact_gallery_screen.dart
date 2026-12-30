import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../presentation/widgets/artifact_lightbox.dart';
import '../../presentation/widgets/favorite_bookmark_bar.dart';
import '../../presentation/widgets/media_plate.dart';
import '../../presentation/widgets/section_header.dart';

/// Clean visual museum gallery — uncropped plates, zero institution-chip clutter.
class ArtifactGalleryScreen extends StatelessWidget {
  const ArtifactGalleryScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final s = AppStrings(locale);
    final repo = context.read<MediaRepository>();

    final content = FutureBuilder<List<MediaAsset>>(
      future: repo.getDocumentaryAssets(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(child: CircularProgressIndicator(color: p.accent));
        }
        final assets = snapshot.data!;
        if (assets.isEmpty) {
          return EmptyStateView(
            locale: locale,
            icon: Icons.collections_outlined,
            title: s.noResults,
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(
            MusnadSpace.screenX,
            MusnadSpace.sm,
            MusnadSpace.screenX,
            MusnadSpace.xl,
          ),
          itemCount: assets.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 18,
            crossAxisSpacing: 14,
            childAspectRatio: 0.68,
          ),
          itemBuilder: (context, idx) {
            final m = assets[idx];
            return InkWell(
              borderRadius: BorderRadius.circular(MusnadRadius.md),
              onTap: () => ArtifactLightbox.show(
                context,
                media: m,
                locale: locale,
                dateNote: m.locationNote,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MediaPlate(
                    media: m,
                    locale: locale,
                    aspectRatio: 1.0,
                    useThumbnail: true,
                    forceContain: true,
                    borderRadius: MusnadRadius.md,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          m.localizedTitle(locale),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: MusnadTypography.heading(
                            locale,
                            size: 13,
                            color: p.text,
                            height: 1.28,
                          ),
                        ),
                      ),
                      FavoriteBookmarkBar(
                        entityType: AppConstants.entityArtifact,
                        entityId: m.id,
                        locale: locale,
                        compact: true,
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (embedded) return content;
    return Scaffold(
      appBar: AppBar(title: Text(s.gallery)),
      body: content,
    );
  }
}
