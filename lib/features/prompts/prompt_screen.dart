import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../core/widgets/section_header.dart';
import '../../domain/services/import_examples.dart';
import '../../domain/services/question_prompt.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// Shows the complete KQ2 question-generation prompt.
///
/// The prompt is displayed verbatim from [QuestionPrompt.text], which is the
/// one prompt used by the app, and can be copied in full. Below the copy
/// button, dedicated cards explain every abbreviated KQ2 key and show a small
/// valid JSON example.
class PromptScreen extends StatelessWidget {
  const PromptScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.promptTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.pagePadding,
          12,
          AppTheme.pagePadding,
          40,
        ),
        children: <Widget>[
          Text(
            l10n.promptIntro,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _copy(context),
              icon: const Icon(Icons.copy_all_outlined),
              label: Text(l10n.promptCopy),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            l10n.promptNote,
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppTheme.sectionGap),
          _SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SectionHeader(title: l10n.promptFormatTitle),
                const SizedBox(height: 8),
                Text(
                  l10n.promptFormatIntro,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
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
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                _CodeBlock(text: kq2ImportExample.trim()),
              ],
            ),
          ),
          const SizedBox(height: AppTheme.sectionGap),
          _SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SectionHeader(title: l10n.promptFullPromptTitle),
                const SizedBox(height: 12),
                const _CodeBlock(text: QuestionPrompt.text),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _copy(BuildContext context) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    await Clipboard.setData(const ClipboardData(text: QuestionPrompt.text));
    if (!context.mounted) return;
    showAppSnack(context, l10n.promptCopied);
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: child,
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.keyLabel, required this.description});

  final String keyLabel;
  final String description;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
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
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                keyLabel,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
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
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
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
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          scheme.primary.withValues(
            alpha: scheme.brightness == Brightness.dark ? 0.14 : 0.05,
          ),
          scheme.surface,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SelectableText(
          text,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          style: theme.textTheme.bodySmall?.copyWith(
            fontFamily: 'monospace',
            fontSize: 12.5,
            height: 1.55,
            color: scheme.onSurface,
          ),
        ),
      ),
    );
  }
}
