import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/dialogs.dart';
import '../../domain/services/question_prompt.dart';
import '../../l10n/app_localizations.dart';

/// Shows the ChatGPT prompt that generates Khiarati-ready question banks.
///
/// The student can switch between the compact variant (empty explanations) and
/// the full variant (a short, source-supported explanation for every answer),
/// then copy the whole prompt to the clipboard.
class PromptScreen extends StatefulWidget {
  const PromptScreen({super.key});

  @override
  State<PromptScreen> createState() => _PromptScreenState();
}

class _PromptScreenState extends State<PromptScreen> {
  bool _withExplanations = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String prompt = QuestionPrompt.build(
      withExplanations: _withExplanations,
    );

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
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 16),
          Center(
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: <ButtonSegment<bool>>[
                ButtonSegment<bool>(
                  value: false,
                  label: Text(l10n.promptWithoutExplanations),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text(l10n.promptWithExplanations),
                ),
              ],
              selected: <bool>{_withExplanations},
              onSelectionChanged: (Set<bool> value) =>
                  setState(() => _withExplanations = value.first),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            _withExplanations
                ? l10n.promptWithExplanationsDesc
                : l10n.promptWithoutExplanationsDesc,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SelectableText(
                prompt,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  height: 1.55,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.promptNote,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => _copy(context, prompt),
            icon: const Icon(Icons.copy_all_outlined),
            label: Text(l10n.promptCopy),
          ),
        ],
      ),
    );
  }

  Future<void> _copy(BuildContext context, String prompt) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    await Clipboard.setData(ClipboardData(text: prompt));
    if (!context.mounted) return;
    showAppSnack(context, l10n.promptCopied);
  }
}
