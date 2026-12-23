import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/widgets/floating_nav_bar.dart';
import '../../l10n/app_localizations.dart';
import '../home/home_screen.dart';
import '../materials/materials_screen.dart';
import '../settings/settings_screen.dart';
import '../statistics/statistics_screen.dart';
import '../../ui/motion/motion.dart';

/// The four top-level destinations. Detail screens (quiz, import, bank study
/// picker) are pushed on top of this shell.
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _index = 0;

  static const List<Widget> _pages = <Widget>[
    HomeScreen(),
    MaterialsScreen(),
    StatisticsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: FloatingNavBar(
        selectedIndex: _index,
        onSelected: (int index) => setState(() => _index = index),
        items: <(IconData, String)>[
          (LucideIcons.house, l10n.navHome),
          (LucideIcons.library, l10n.navBanks),
          (LucideIcons.chartLine, l10n.navStatistics),
          (LucideIcons.settings, l10n.navSettings),
        ],
      ),
    );
  }
}
