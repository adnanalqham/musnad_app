import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/page_transitions.dart';
import '../../domain/entities/civilization.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../presentation/widgets/media_plate.dart';
import '../../presentation/widgets/section_header.dart';
import 'civilization_detail_screen.dart';

/// Calm editorial list of ancient kingdoms (no search bar wall, no count clutter).
class CivilizationsScreen extends StatelessWidget {
  const CivilizationsScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final s = AppStrings(locale);
    final repo = context.read<HeritageRepository>();

    final content = FutureBuilder<List<Civilization>>(
      future: repo.getCivilizations(locale: locale),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(child: CircularProgressIndicator(color: p.accent));
        }
        final list = snapshot.data!;
        if (list.isEmpty) {
          return EmptyStateView(
            locale: locale,
            icon: Icons.account_balance_outlined,
            title: s.noResults,
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(
            MusnadSpace.screenX,
            MusnadSpace.sm,
            MusnadSpace.screenX,
            MusnadSpace.xl,
          ),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 24),
          itemBuilder: (context, idx) {
            final civ = list[idx];
            final tr = civ.translation(locale);
            return InkWell(
              borderRadius: BorderRadius.circular(MusnadRadius.lg),
              onTap: () => Navigator.of(context).push(
                musnadPageRoute(CivilizationDetailScreen(civilizationId: civ.id)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MediaPlate(
                    media: civ.heroMedia,
                    locale: locale,
                    aspectRatio: 16 / 10,
                    borderRadius: MusnadRadius.lg,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    civ.localizedPeriod(locale),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MusnadTypography.caption(
                      locale,
                      size: 12,
                      color: p.accent,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr?.name ?? civ.slug,
                    style: MusnadTypography.display(
                      locale,
                      size: 21,
                      color: p.text,
                    ),
                  ),
                  if (tr?.summary != null && tr!.summary!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      tr.summary!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: MusnadTypography.body(
                        locale,
                        size: 13.8,
                        color: p.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );

    if (embedded) return content;
    return Scaffold(
      appBar: AppBar(title: Text(s.civilizations)),
      body: content,
    );
  }
}
