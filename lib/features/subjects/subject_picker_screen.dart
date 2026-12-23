import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/empty_state.dart';
import '../../domain/entities/bank_overview.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// The chosen scope for a study tool. [bankId] is null for All Subjects.
class SubjectChoice {
  const SubjectChoice({required this.bankId, required this.title});

  final int? bankId;
  final String title;

  bool get isAll => bankId == null;
}

/// Subject-selection screen from the approved design: search field, then a
/// row per subject, with All Subjects as the first choice.
class SubjectPickerScreen extends ConsumerStatefulWidget {
  const SubjectPickerScreen({super.key, required this.featureTitle});

  final String featureTitle;

  @override
  ConsumerState<SubjectPickerScreen> createState() =>
      _SubjectPickerScreenState();
}

class _SubjectPickerScreenState extends ConsumerState<SubjectPickerScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<List<BankOverview>> banks =
        ref.watch(banksControllerProvider);

    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.subjectPickerTitle),
        const SizedBox(height: 12),
        AppTextField(
          l10n.commonSearch,
          onChanged: (String value) => setState(() => _query = value),
        ),
        const SizedBox(height: 12),
        ...banks.when(
          loading: () => <Widget>[
            const AppSkeleton(height: 72),
            const SizedBox(height: 12),
            const AppSkeleton(height: 72),
          ],
          error: (Object error, StackTrace stack) => <Widget>[
            EmptyState(
              icon: LucideIcons.circleAlert,
              title: l10n.commonError,
              body: l10n.errorUnexpected,
              action: AppButton(
                l10n.commonRetry,
                onPressed: () => ref.invalidate(banksControllerProvider),
              ),
            ),
          ],
          data: (List<BankOverview> all) {
            final String q = _query.trim().toLowerCase();
            final bool showAll =
                q.isEmpty || l10n.subjectPickerAll.toLowerCase().contains(q);
            final List<BankOverview> visible = q.isEmpty
                ? all
                : all
                    .where(
                      (BankOverview bank) =>
                          bank.title.toLowerCase().contains(q),
                    )
                    .toList();
            if (!showAll && visible.isEmpty) {
              return <Widget>[
                const SizedBox(height: 24),
                Text(
                  l10n.banksEmptyBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.sub),
                ),
              ];
            }
            return <Widget>[
              if (showAll)
                AppActionRow(
                  icon: LucideIcons.layers,
                  title: l10n.subjectPickerAll,
                  subtitle: l10n.subjectPickerAllDesc,
                  onTap: () => Navigator.of(context).pop(
                    SubjectChoice(
                      bankId: null,
                      title: l10n.subjectPickerAll,
                    ),
                  ),
                ),
              for (final BankOverview bank in visible)
                AppActionRow(
                  icon: LucideIcons.bookOpen,
                  title: bank.title,
                  subtitle:
                      '${l10n.subjectChaptersLectures(bank.chapterCount, bank.lectureCount)} · '
                      '${l10n.banksQuestionCount(bank.totalQuestions)}',
                  onTap: () => Navigator.of(context).pop(
                    SubjectChoice(bankId: bank.bankId, title: bank.title),
                  ),
                ),
              if (all.isEmpty && showAll) ...<Widget>[
                const SizedBox(height: 20),
                Text(
                  l10n.banksEmptyBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.sub),
                ),
              ],
            ];
          },
        ),
      ],
    );
  }
}

/// Opens the subject picker and returns the chosen scope, or null if cancelled.
Future<SubjectChoice?> showSubjectPicker(
  BuildContext context, {
  required String featureTitle,
}) {
  return Navigator.of(context).push<SubjectChoice>(
    AppPageRoute<SubjectChoice>(
      builder: (_) => SubjectPickerScreen(featureTitle: featureTitle),
    ),
  );
}
