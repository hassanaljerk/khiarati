import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/bidi_text.dart';
import '../../data/services/ai_service.dart';
import '../../domain/entities/ai_config.dart';
import '../../domain/entities/flashcard.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/term.dart';
import '../../domain/services/ai_educational_prompts.dart';
import '../../l10n/app_localizations.dart';
import '../settings/ai_settings_section.dart';

/// Optional "Explain with AI" action for questions, flashcards and terminology
/// entries. Uses the student's own Gemini key. The generated explanation is
/// shown in a sheet and never silently saved over the stored data.
class AiExplainButton extends ConsumerWidget {
  const AiExplainButton({
    super.key,
    this.question,
    this.flashcard,
    this.term,
    this.selectedIndex,
  }) : assert(
          question != null || flashcard != null || term != null,
          'Provide a question, flashcard or term.',
        );

  final Question? question;
  final Flashcard? flashcard;
  final Term? term;
  final int? selectedIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _AiExplainSheet(
            question: question,
            flashcard: flashcard,
            term: term,
            selectedIndex: selectedIndex,
          ),
        ),
        icon: const Icon(LucideIcons.sparkles, size: 18),
        label: Text(l10n.aiExplain),
      ),
    );
  }
}

class _AiExplainSheet extends ConsumerStatefulWidget {
  const _AiExplainSheet({
    this.question,
    this.flashcard,
    this.term,
    this.selectedIndex,
  });

  final Question? question;
  final Flashcard? flashcard;
  final Term? term;
  final int? selectedIndex;

  @override
  ConsumerState<_AiExplainSheet> createState() => _AiExplainSheetState();
}

class _AiExplainSheetState extends ConsumerState<_AiExplainSheet> {
  bool _loading = true;
  String? _text;
  String? _errorCode;
  String? _detail;
  bool _needsKey = false;

  String _buildPrompt() {
    if (widget.question != null) {
      return AiEducationalPrompts.explainQuestion(
        question: widget.question!,
        selectedIndex: widget.selectedIndex,
      );
    }
    if (widget.flashcard != null) {
      return AiEducationalPrompts.explainFlashcard(widget.flashcard!);
    }
    return AiEducationalPrompts.explainTerm(widget.term!);
  }

  @override
  void initState() {
    super.initState();
    _generate();
  }

  Future<void> _generate() async {
    setState(() {
      _loading = true;
      _errorCode = null;
      _detail = null;
      _needsKey = false;
      _text = null;
    });
    try {
      final AiConfig config = await ref.read(aiConfigProvider.future);
      final String? key = await ref
          .read(aiSettingsRepositoryProvider)
          .readApiKey(config.provider);
      if (key == null || key.trim().isEmpty) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _needsKey = true;
          _errorCode = 'missingKey';
        });
        return;
      }
      final String text = await ref.read(aiServiceProvider).generateText(
            config: config,
            apiKey: key,
            prompt: _buildPrompt(),
          );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _text = text;
      });
    } on AiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorCode = error.code;
        _detail = error.detail;
        _needsKey = error.code == 'missingKey';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorCode = 'request';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(LucideIcons.sparkles, color: palette.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.aiExplain,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_loading)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: palette.primary,
                      ),
                    ),
                  )
                else if (_text != null) ...<Widget>[
                  SelectableText(
                    _text!,
                    textDirection: detectTextDirection(_text!),
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.6,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.aiGeneratedNotice,
                    style: TextStyle(fontSize: 12, color: palette.sub),
                  ),
                ] else ...<Widget>[
                  Text(
                    l10n.uploadGenerationFailed(
                      aiFailureText(
                        l10n,
                        AiException(_errorCode ?? 'request', detail: _detail),
                      ),
                    ),
                    style: TextStyle(color: palette.danger),
                  ),
                  if (_needsKey) ...<Widget>[
                    const SizedBox(height: 10),
                    AppButton(
                      l10n.uploadOpenSettings,
                      color: palette.soft,
                      foregroundColor: palette.primary,
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push<void>('/settings');
                      },
                    ),
                  ],
                ],
                const SizedBox(height: 14),
                AppButton(
                  l10n.commonClose,
                  color: palette.soft,
                  foregroundColor: palette.text,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
