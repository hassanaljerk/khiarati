import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/progress_bar.dart';
import '../../domain/entities/term.dart';
import '../../domain/services/term_spelling.dart';
import '../../l10n/app_localizations.dart';

/// Terminology writing practice: the student writes the English term for an
/// Arabic prompt (or vice versa), then sees per-letter green/red boxes by
/// position followed by the correct spelling.
class TermsPracticeScreen extends StatefulWidget {
  const TermsPracticeScreen({
    super.key,
    required this.terms,
    required this.bankTitle,
  });

  final List<Term> terms;
  final String bankTitle;

  @override
  State<TermsPracticeScreen> createState() => _TermsPracticeScreenState();
}

class _TermsPracticeScreenState extends State<TermsPracticeScreen> {
  final TextEditingController _answer = TextEditingController();
  int _index = 0;
  bool _writeEnglish = true;
  bool _checked = false;
  bool _finished = false;
  int _correct = 0;
  TermSpellingResult? _result;

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  String _prompt(Term term) => _writeEnglish ? term.termAr : term.termEn;
  String _expected(Term term) => _writeEnglish ? term.termEn : term.termAr;

  void _toggleDirection() {
    setState(() {
      _writeEnglish = !_writeEnglish;
      _index = 0;
      _correct = 0;
      _finished = false;
      _checked = false;
      _result = null;
      _answer.clear();
    });
  }

  void _restart() {
    setState(() {
      _index = 0;
      _correct = 0;
      _finished = false;
      _checked = false;
      _result = null;
      _answer.clear();
    });
  }

  void _check() {
    if (_checked || widget.terms.isEmpty) return;
    final Term term = widget.terms[_index];
    final TermSpellingResult result = const TermSpelling().compare(
      expected: _expected(term),
      typed: _answer.text,
      arabic: !_writeEnglish,
    );
    setState(() {
      _result = result;
      _checked = true;
      if (result.isCorrect) _correct++;
    });
  }

  void _next() {
    if (_index >= widget.terms.length - 1) {
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _index++;
      _checked = false;
      _result = null;
      _answer.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (widget.terms.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.termsPracticeTitle)),
        body: EmptyState(
          icon: LucideIcons.languages,
          title: l10n.termsEmptyPractice,
          body: l10n.termsEmptyBody,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.termsPracticeTitle),
        actions: <Widget>[
          IconButton(
            tooltip: l10n.termsSwitchDirection,
            onPressed: _toggleDirection,
            icon: const Icon(LucideIcons.languages),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _finished
          ? _buildSummary(context, l10n)
          : _buildPractice(context, l10n),
    );
  }

  Widget _buildPractice(BuildContext context, AppLocalizations l10n) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Term term = widget.terms[_index];
    final String language =
        _writeEnglish ? l10n.termsLanguageEnglish : l10n.termsLanguageArabic;
    final String expected = _expected(term);
    final TermSpellingResult? result = _result;
    return Column(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              8,
              AppTheme.pagePadding,
              16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  l10n.termsPracticeSubtitle(
                    language,
                    _index + 1,
                    widget.terms.length,
                  ),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 30,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: BidiText(
                    _prompt(term),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.termsYourAnswer,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey<String>('term-answer-field'),
                  controller: _answer,
                  enabled: !_checked,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  textDirection:
                      _writeEnglish ? TextDirection.ltr : TextDirection.rtl,
                  textAlign:
                      _writeEnglish ? TextAlign.center : TextAlign.center,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _check(),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    fontFamily: AppTheme.fontFamily,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: scheme.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                if (_checked && result != null) ...<Widget>[
                  const SizedBox(height: 18),
                  _LetterBoxes(result: result, arabic: !_writeEnglish),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          l10n.termsCorrectSpelling,
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        BidiText(
                          expected,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (result.isCorrect)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        l10n.termsCorrect,
                        style: const TextStyle(
                          color: AppTheme.success,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.danger.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        l10n.termsWrongPositions(
                          result.wrongLetters.join(
                            _writeEnglish ? ', ' : '، ',
                          ),
                        ),
                        style: const TextStyle(
                          color: AppTheme.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.pagePadding,
              8,
              AppTheme.pagePadding,
              16,
            ),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: ValueKey<String>(_checked ? 'term-next' : 'term-check'),
                onPressed: _checked
                    ? _next
                    : (_answer.text.trim().isEmpty ? null : _check),
                child: Text(
                  _checked
                      ? (_index >= widget.terms.length - 1
                          ? l10n.termsFinish
                          : l10n.termsNextTerm)
                      : l10n.termsCheck,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummary(BuildContext context, AppLocalizations l10n) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double rate =
        widget.terms.isEmpty ? 0 : _correct / widget.terms.length;
    return Padding(
      padding: const EdgeInsets.all(AppTheme.pagePadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 20),
          Text(
            l10n.termsCompleteTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: <Widget>[
                Text(
                  '${(rate * 100).round()}%',
                  style: TextStyle(
                    fontSize: 46,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(height: 10),
                AppProgressBar(value: rate, height: 6),
                const SizedBox(height: 14),
                Text(
                  l10n.termsScore(_correct, widget.terms.length),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const Spacer(),
          FilledButton(
            onPressed: _restart,
            child: Text(l10n.termsRestart),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.commonDone),
          ),
        ],
      ),
    );
  }
}

class _LetterBoxes extends StatelessWidget {
  const _LetterBoxes({required this.result, required this.arabic});

  final TermSpellingResult result;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 5,
        runSpacing: 5,
        children: <Widget>[
          for (final TermLetterMark mark in result.marks)
            Container(
              width: 36,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: mark.correct ? AppTheme.success : AppTheme.danger,
                borderRadius: BorderRadius.zero,
              ),
              child: Text(
                mark.typed.isNotEmpty ? mark.typed : mark.expected,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  fontFamily: AppTheme.fontFamily,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
