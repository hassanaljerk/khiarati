import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../l10n/app_localizations.dart';
import '../theme/app_palette.dart';

/// Bridges pushed detail routes back to the Home tab of [ShellScreen].
///
/// The shell registers its callback while mounted. Pushed pages always close
/// back to the root route first, then ask the shell to select Home. In isolated
/// routes (tests or deep links without the shell) this still returns to the
/// root route instead of leaving the student stranded.
class HomeNavigation {
  const HomeNavigation._();

  static VoidCallback? _selectHome;

  static void register(VoidCallback selectHome) {
    _selectHome = selectHome;
  }

  static void unregister(VoidCallback selectHome) {
    if (_selectHome == selectHome) _selectHome = null;
  }

  static void goHome(BuildContext context) {
    Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
    _selectHome?.call();
  }
}

/// Shared Home icon used by pushed-screen headers.
class AppHomeButton extends StatelessWidget {
  const AppHomeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return IconButton(
      key: const ValueKey<String>('app-home-button'),
      tooltip: l10n.navHome,
      onPressed: () => HomeNavigation.goHome(context),
      icon: Icon(
        LucideIcons.house,
        color: AppPalette.of(context).text,
      ),
    );
  }
}
