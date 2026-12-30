import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/musnad_colors.dart';
import '../../core/theme/musnad_design.dart';
import '../../core/theme/musnad_typography.dart';
import '../../core/utils/page_transitions.dart';
import '../../localization/app_locale_controller.dart';
import '../../localization/app_strings.dart';
import '../../presentation/widgets/section_header.dart';
import '../ai_assistant/presentation/musnad_ai_controller.dart';
import '../ai_assistant/presentation/widgets/musnad_ai_icons.dart';
import '../ai_assistant/screens/musnad_ai_chat_screen.dart';
import '../home/home_screen.dart';
import '../saved/saved_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';
import 'explore_hub_screen.dart';

/// Calm consumer mobile shell — 5 simple bottom tabs, zero Drawer, zero clutter.
/// 0: Home | 1: Explore | 2: Assistant (direct chat) | 3: Saved | 4: Account
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  final Set<int> _visited = {0};

  void _setIndex(int next) {
    if (next == _index) return;
    setState(() {
      _index = next;
      _visited.add(next);
    });
  }

  Widget _buildTab(int idx) {
    if (!_visited.contains(idx)) return const SizedBox.shrink();
    return switch (idx) {
      0 => HomeScreen(onJumpTab: _setIndex),
      1 => const ExploreHubScreen(),
      2 => const MusnadAiChatScreen(embedded: true),
      3 => const SavedScreen(),
      _ => const SettingsScreen(embedded: true),
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final s = AppStrings(locale);
    final aiMessages = _index == 2
        ? context.watch<MusnadAiController>().messages
        : const [];

    final isHome = _index == 0;
    final isAssistant = _index == 2;
    final isExplore = _index == 1;

    final tabTitle = switch (_index) {
      1 => s.navExplore,
      2 => s.navAssistant,
      3 => s.navSaved,
      4 => s.navAccount,
      _ => s.appName,
    };

    return Scaffold(
      appBar: AppBar(
        backgroundColor: p.background,
        foregroundColor: p.text,
        iconTheme: IconThemeData(color: p.text),
        titleSpacing: MusnadSpace.screenX,
        title: isHome
            ? Row(
                children: [
                  const BrandLogoMark(size: 26),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      s.appName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MusnadTypography.display(
                        locale,
                        size: 21,
                        color: p.text,
                      ),
                    ),
                  ),
                ],
              )
            : Text(
                tabTitle,
                style: MusnadTypography.display(
                  locale,
                  size: 21,
                  color: p.text,
                ),
              ),
        actions: [
          if (isHome || isExplore)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: IconButton(
                onPressed: () => Navigator.of(context).push(
                  musnadPageRoute(const SearchScreen()),
                ),
                icon: Icon(Icons.search_rounded, size: 22, color: p.text),
                tooltip: s.search,
              ),
            ),
          if (isAssistant && aiMessages.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: IconButton(
                onPressed: () => context.read<MusnadAiController>().clearChat(),
                icon: Icon(Icons.edit_square, size: 20, color: p.text),
                tooltip: locale == 'en' ? 'New chat' : 'محادثة جديدة',
              ),
            ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: List<Widget>.generate(5, _buildTab),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.hairline)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _setIndex,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: s.navHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.explore_outlined),
              selectedIcon: const Icon(Icons.explore_rounded),
              label: s.navExplore,
            ),
            NavigationDestination(
              icon: MusnadAiEmblemIcon(size: 22, color: p.textMuted),
              selectedIcon: MusnadAiEmblemIcon(size: 22, color: p.accent),
              label: s.navAssistant,
            ),
            NavigationDestination(
              icon: const Icon(Icons.bookmark_border_rounded),
              selectedIcon: const Icon(Icons.bookmark_rounded),
              label: s.navSaved,
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: s.navAccount,
            ),
          ],
        ),
      ),
    );
  }
}
