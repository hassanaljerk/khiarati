import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// The shared page shell from the approved design: a ground-coloured page, a
/// centered max-width column, a padded scrolling body and an optional bottom
/// action area.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.children,
    this.bottom,
    this.onRefresh,
    this.padding = const EdgeInsets.all(20),
    this.bottomSafe = true,
    this.floatingActionButton,
  });

  final List<Widget> children;
  final Widget? bottom;
  final RefreshCallback? onRefresh;
  final EdgeInsetsGeometry padding;
  final Widget? floatingActionButton;

  /// Whether the bottom system inset is applied to the page itself. Screens
  /// inside the shell pass `false` because the floating navigation bar already
  /// handles the bottom safe area.
  final bool bottomSafe;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final EdgeInsetsGeometry effectivePadding = floatingActionButton == null
        ? padding
        : padding.add(const EdgeInsets.only(bottom: 88));
    Widget list = SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: effectivePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    if (onRefresh != null) {
      list = RefreshIndicator(
        onRefresh: onRefresh!,
        color: palette.primary,
        backgroundColor: palette.surface,
        child: list,
      );
    }
    return Scaffold(
      backgroundColor: palette.ground,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButton == null
          ? null
          : FloatingActionButtonLocation.endFloat,
      body: SafeArea(
        bottom: bottomSafe,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: <Widget>[
                Expanded(child: list),
                if (bottom != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: bottom,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
