import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/dialogs.dart';
import '../../domain/services/import_examples.dart';
import '../../domain/services/question_prompt.dart';
import '../../l10n/app_localizations.dart';

/// Shows the complete KQ2 question-generation prompt in the approved design.
class PromptScreen extends StatelessWidget {
  const PromptScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);

    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.promptTitle),
        const SizedBox(height: 12),
        Text(
          l10n.promptIntro,
          style: TextStyle(color: palette.sub, fontSize: 14, height: 1.5),
        ),
        const SizedBox(height: 16),
        AppButton(l10n.promptCopy, onPressed: () => _copy(context)),
        const SizedBox(height: 12),
        Text(
          l10n.promptNote,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        AppSectionTitle(l10n.promptFormatTitle),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l10n.promptFormatIntro,
                style: TextStyle(color: palette.sub, fontSize: 13),
              ),
              const SizedBox(height: 12),
              _FieldRow(keyLabel: 'f', description: l10n.promptFieldF),
              _FieldRow(keyLabel: 'n', description: l10n.promptFieldN),
              _FieldRow(keyLabel: 'l', description: l10n.promptFieldL),
              _FieldRow(keyLabel: 'q', description: l10n.promptFieldQ),
              _FieldRow(keyLabel: 'i', description: l10n.promptFieldI),
              _FieldRow(keyLabel: 't', description: l10n.promptFieldT),
              _FieldRow(keyLabel: 'o', description: l10n.promptFieldO),
              _FieldRow(keyLabel: 'a', description: l10n.promptFieldA),
              _FieldRow(keyLabel: 'e', description: l10n.promptFieldE),
              const SizedBox(height: 14),
              Text(
                l10n.promptExampleTitle,
                style: TextStyle(
                  color: palette.sub,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              _CodeBlock(text: kq2ImportExample.trim()),
            ],
          ),
        ),
        AppSectionTitle(l10n.promptFullPromptTitle),
        const AppCard(
          child: _CodeBlock(text: QuestionPrompt.text),
        ),
      ],
    );
  }

  Future<void> _copy(BuildContext context) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    await Clipboard.setData(const ClipboardData(text: QuestionPrompt.text));
    if (!context.mounted) return;
    showAppSnack(context, l10n.promptCopied);
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.keyLabel, required this.description});

  final String keyLabel;
  final String description;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            padding: const EdgeInsets.symmetric(vertical: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.tint(palette.primary),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                keyLabel,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                  color: palette.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                description,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A monospace block for JSON and the English machine prompt. Its content is
/// forced LTR even in the Arabic RTL interface.
class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.soft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SelectableText(
          text,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 12.5,
            height: 1.55,
            color: palette.text,
          ),
        ),
      ),
    );
  }
}
