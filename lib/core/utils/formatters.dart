import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';

/// Locale-aware percentage, e.g. `72%` / `٧٢٪`.
String formatPercent(BuildContext context, double fraction) {
  final String locale = Localizations.localeOf(context).toLanguageTag();
  final NumberFormat format = NumberFormat.percentPattern(locale);
  return format.format(fraction.clamp(0, 1));
}

/// A short relative time such as "Just now", "3 h ago" or "2 d ago".
String formatRelativeTime(
  BuildContext context,
  AppLocalizations l10n,
  DateTime? time,
) {
  if (time == null) return l10n.homeNoRecent;
  final Duration diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return l10n.timeJustNow;
  if (diff.inHours < 1) return l10n.timeMinutesAgo(diff.inMinutes);
  if (diff.inDays < 1) return l10n.timeHoursAgo(diff.inHours);
  return l10n.timeDaysAgo(diff.inDays);
}

/// A compact date label for the recent-activity chart.
String formatShortDate(BuildContext context, DateTime date) {
  final String locale = Localizations.localeOf(context).toLanguageTag();
  return DateFormat.MMMd(locale).format(date);
}
