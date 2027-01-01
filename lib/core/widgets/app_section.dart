import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../navigation/home_navigation.dart';
import '../theme/app_palette.dart';
import 'app_card.dart';

/// Section heading with the approved spacing and bold typography. An optional
/// trailing action is kept for existing features such as "See all".
class AppSectionTitle extends StatelessWidget {
  const AppSectionTitle(this.title, {super.key, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: palette.text,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                height: 1.5,
              ),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

/// A tappable card row: icon, title and subtitle, matching the approved design.
class AppActionRow extends StatelessWidget {
  const AppActionRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.iconColor,
    this.titleColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: iconColor ?? palette.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: titleColor ?? palette.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.sub,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The screen header from the approved design: optional back button and a
/// large bold title.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    this.actions = const <Widget>[],
    this.showBack,
    this.showHome,
    this.leading,
  });

  final String title;
  final List<Widget> actions;
  final bool? showBack;

  /// Shows the shared Home action. Defaults to true on pushed routes.
  final bool? showHome;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final bool canPop = showBack ?? Navigator.canPop(context);
    final bool homeVisible = showHome ?? canPop;
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return Row(
      children: <Widget>[
        if (leading != null) ...<Widget>[
          leading!,
          const SizedBox(width: 10),
        ],
        if (homeVisible) const AppHomeButton(),
        if (canPop)
          IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(
              rtl ? LucideIcons.arrowRight : LucideIcons.arrowLeft,
              color: palette.text,
            ),
          ),
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.text,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              height: 1.5,
            ),
          ),
        ),
        ...actions,
      ],
    );
  }
}
