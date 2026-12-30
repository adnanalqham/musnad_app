import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../localization/app_locale_controller.dart';
import '../civilizations/civilizations_screen.dart';
import '../gallery/artifact_gallery_screen.dart';
import '../sites/sites_screen.dart';

/// Simplified Explore tab — 3 calm sections: Civilizations, Sites, Artifacts.
class ExploreHubScreen extends StatefulWidget {
  const ExploreHubScreen({super.key, this.initialIndex = 0});
  final int initialIndex;

  @override
  State<ExploreHubScreen> createState() => _ExploreHubScreenState();
}

class _ExploreHubScreenState extends State<ExploreHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl = TabController(
    length: 3,
    vsync: this,
    initialIndex: widget.initialIndex,
  );

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';

    return Column(
      children: [
        Container(
          color: p.background,
          width: double.infinity,
          child: TabBar(
            controller: _tabCtrl,
            padding: const EdgeInsets.symmetric(horizontal: MusnadSpace.screenX),
            tabs: [
              Tab(text: isEn ? 'Kingdoms' : 'الحضارات'),
              Tab(text: isEn ? 'Sites' : 'المواقع'),
              Tab(text: isEn ? 'Artifacts' : 'الآثار'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: const [
              CivilizationsScreen(embedded: true),
              SitesScreen(embedded: true),
              ArtifactGalleryScreen(embedded: true),
            ],
          ),
        ),
      ],
    );
  }
}
