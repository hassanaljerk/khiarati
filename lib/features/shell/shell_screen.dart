import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/navigation/home_navigation.dart';
import '../../core/widgets/floating_nav_bar.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion_tokens.dart';
import '../home/home_screen.dart';
import '../materials/materials_screen.dart';
import '../settings/settings_screen.dart';
import '../statistics/statistics_screen.dart';

/// The four top-level destinations. Tapping the bottom bar or swiping
/// horizontally on the content area switches sections with coordinated
/// slide/fade motion while keeping every page alive (scroll positions and
/// selections are preserved). Directionality is respected in RTL and LTR.
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _index = 0;
  late final VoidCallback _homeCallback;

  @override
  void initState() {
    super.initState();
    _homeCallback = () {
      if (mounted) setState(() => _index = 0);
    };
    HomeNavigation.register(_homeCallback);
  }

  @override
  void dispose() {
    HomeNavigation.unregister(_homeCallback);
    super.dispose();
  }

  static const List<Widget> _pages = <Widget>[
    HomeScreen(),
    MaterialsScreen(),
    StatisticsScreen(),
    SettingsScreen(),
  ];

  void _goTo(int index) {
    if (index < 0 || index >= _pages.length || index == _index) return;
    setState(() => _index = index);
  }

  void _onSwipe(DragEndDetails details) {
    final double velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 260) return;
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final bool next = rtl ? velocity > 0 : velocity < 0;
    _goTo(next ? _index + 1 : _index - 1);
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool animate = motionEnabled(context);
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: _onSwipe,
        child: Stack(
          children: <Widget>[
            for (int i = 0; i < _pages.length; i++)
              AnimatedSlide(
                duration: animate ? MotionDurations.medium : Duration.zero,
                curve: MotionCurves.entry,
                offset: i == _index
                    ? Offset.zero
                    : Offset(i < _index ? -0.06 : 0.06, 0),
                child: AnimatedOpacity(
                  duration: animate ? MotionDurations.medium : Duration.zero,
                  opacity: i == _index ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: i != _index,
                    child: ExcludeSemantics(
                      excluding: i != _index,
                      child: TickerMode(
                        enabled: i == _index,
                        child: _pages[i],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: FloatingNavBar(
        selectedIndex: _index,
        onSelected: _goTo,
        items: <(IconData, String)>[
          (LucideIcons.house, l10n.navHome),
          (LucideIcons.bookOpen, l10n.navBanks),
          (LucideIcons.chartColumn, l10n.navStatistics),
          (LucideIcons.settings, l10n.navSettings),
        ],
      ),
    );
  }
}
