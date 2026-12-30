import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/page_transitions.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../features/civilizations/civilization_detail_screen.dart';
import '../../features/journal/article_detail_screen.dart';
import '../../features/library/book_detail_screen.dart';
import '../../features/musnad/inscription_detail_screen.dart';
import '../../features/sites/site_detail_screen.dart';
import 'widgets/artifact_lightbox.dart';

/// Shared navigation dispatcher from search results, favorites, bookmarks,
/// and cross-references to the corresponding offline detail dossier.
Future<void> openEntityDossier(
  BuildContext context, {
  required String entityType,
  required int entityId,
  required String locale,
}) async {
  switch (entityType) {
    case AppConstants.entityCivilization:
      await Navigator.of(context).push(
        musnadPageRoute(CivilizationDetailScreen(civilizationId: entityId)),
      );
    case AppConstants.entitySite:
      await Navigator.of(context).push(
        musnadPageRoute(SiteDetailScreen(siteId: entityId)),
      );
    case AppConstants.entityArticle:
      await Navigator.of(context).push(
        musnadPageRoute(ArticleDetailScreen(articleId: entityId)),
      );
    case AppConstants.entityBook:
      await Navigator.of(context).push(
        musnadPageRoute(BookDetailScreen(bookId: entityId)),
      );
    case AppConstants.entityInscription:
      await Navigator.of(context).push(
        musnadPageRoute(InscriptionDetailScreen(inscriptionId: entityId)),
      );
    case AppConstants.entityArtifact:
      final mediaRepo = context.read<MediaRepository>();
      final asset = await mediaRepo.getAssetById(entityId);
      if (asset != null && context.mounted) {
        await ArtifactLightbox.show(
          context,
          media: asset,
          locale: locale,
          dateNote: asset.locationNote,
        );
      }
    case AppConstants.entityFigure:
      final heritageRepo = context.read<HeritageRepository>();
      final figures = await heritageRepo.getAllFigures();
      final match = figures.where((f) => f.id == entityId).firstOrNull;
      if (match?.civilizationId != null && context.mounted) {
        await Navigator.of(context).push(
          musnadPageRoute(
            CivilizationDetailScreen(civilizationId: match!.civilizationId!),
          ),
        );
      }
  }
}
