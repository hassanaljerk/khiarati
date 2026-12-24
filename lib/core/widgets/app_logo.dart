import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';

/// The Khiarati brand mark with an optional wordmark.
///
/// The mark is the generated PNG logo; the wordmark is the localized app name
/// set in the bundled font, so it reads correctly in Arabic and English and no
/// bitmap text is ever shipped.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.size = 44,
    this.showWordmark = true,
    this.wordmarkSize,
  });

  final double size;
  final bool showWordmark;
  final double? wordmarkSize;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final Widget mark = ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
      child: Image.asset(
        'assets/branding/logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
      ),
    );

    if (!showWordmark) return mark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        mark,
        const SizedBox(width: 12),
        Text(
          l10n.appName,
          style: TextStyle(
            fontSize: wordmarkSize ?? size * 0.52,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}
