import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/bidi_text.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/explanation_card.dart';
import '../../core/widgets/progress_ring.dart';
import '../../domain/entities/term.dart';
import '../../domain/services/term_spelling.dart';
import '../../l10n/app_localizations.dart';
import '../ai/ai_explain_button.dart';

/// Terminology writing practice in the approved design.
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
    final AppPalette palette = AppPalette.of(context);
    if (widget.terms.isEmpty) {
      return AppPage(
        children: <Widget>[
          AppHeader(title: l10n.termsPracticeTitle),
          EmptyState(
            icon: LucideIcons.languages,
            title: l10n.termsEmptyPractice,
            body: l10n.termsEmptyBody,
          ),
        ],
      );
    }
    if (_finished) return _buildSummary(context, l10n, palette);
    return _buildPractice(context, l10n, palette);
  }

  Widget _buildPractice(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    final Term term = widget.terms[_index];
    final String language =
        _writeEnglish ? l10n.termsLanguageEnglish : l10n.termsLanguageArabic;
    final String expected = _expected(term);
    final TermSpellingResult? result = _result;
    return AppPage(
      bottom: AppButton(
        _checked
            ? (_index >= widget.terms.length - 1
                ? l10n.termsFinish
                : l10n.termsNextTerm)
            : l10n.termsCheck,
        key: ValueKey<String>(_checked ? 'term-next' : 'term-check'),
        onPressed:
            _checked ? _next : (_answer.text.trim().isEmpty ? null : _check),
      ),
      children: <Widget>[
        AppHeader(
          title: l10n.termsPracticeTitle,
          actions: <Widget>[
            IconButton(
              tooltip: l10n.termsSwitchDirection,
              onPressed: _toggleDirection,
              icon: Icon(LucideIcons.languages, color: palette.text),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          l10n.termsPracticeSubtitle(
            language,
            _index + 1,
            widget.terms.length,
          ),
          style: TextStyle(color: palette.sub, fontSize: 13),
        ),
        const SizedBox(height: 16),
        Container(
          constraints: const BoxConstraints(minHeight: 160),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: palette.qBox,
            borderRadius: BorderRadius.circular(8),
          ),
          child: BidiText(
            _prompt(term),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.termsYourAnswer,
          style: TextStyle(color: palette.sub, fontSize: 13),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey<String>('term-answer-field'),
          controller: _answer,
          enabled: !_checked,
          textInputAction: TextInputAction.done,
          textDirection: _writeEnglish ? TextDirection.ltr : TextDirection.rtl,
          textAlign: TextAlign.center,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _check(),
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: palette.text,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: palette.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (_checked && result != null) ...<Widget>[
          const SizedBox(height: 18),
          _LetterBoxes(result: result, arabic: !_writeEnglish),
          const SizedBox(height: 18),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  l10n.termsCorrectSpelling,
                  style: TextStyle(fontSize: 13, color: palette.sub),
                ),
                const SizedBox(height: 6),
                BidiText(
                  expected,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: palette.success,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            color: palette.tint(
              result.isCorrect ? palette.success : palette.danger,
            ),
            child: Text(
              result.isCorrect
                  ? l10n.termsCorrect
                  : l10n.termsWrongPositions(
                      result.wrongLetters.join(_writeEnglish ? ', ' : '، '),
                    ),
              style: TextStyle(
                color: result.isCorrect ? palette.success : palette.danger,
                fontWeight: FontWeight.w700,
                height: 1.5,
              ),
            ),
          ),
          if (term.note.isNotEmpty)
            ExplanationCard(
              text: term.note,
              margin: const EdgeInsets.only(top: 12),
            ),
          AiExplainButton(term: term),
        ],
      ],
    );
  }

  Widget _buildSummary(
    BuildContext context,
    AppLocalizations l10n,
    AppPalette palette,
  ) {
    final double rate =
        widget.terms.isEmpty ? 0 : _correct / widget.terms.length;
    return AppPage(
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppButton(l10n.termsRestart, onPressed: _restart),
          const SizedBox(height: 8),
          AppButton(
            l10n.commonDone,
            color: palette.soft,
            foregroundColor: palette.text,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      children: <Widget>[
        AppHeader(title: l10n.termsPracticeTitle),
        const SizedBox(height: 24),
        Center(
          child: ProgressRing(
            value: rate,
            color: palette.primary,
            size: 140,
            textColor: palette.primary,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          l10n.termsCompleteTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: palette.text,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.termsScore(_correct, widget.terms.length),
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.sub, fontSize: 15),
        ),
      ],
    );
  }
}

class _LetterBoxes extends StatelessWidget {
  const _LetterBoxes({required this.result, required this.arabic});

  final TermSpellingResult result;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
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
                color: mark.correct ? palette.success : palette.danger,
                borderRadius: BorderRadius.zero,
              ),
              child: Text(
                mark.typed.isNotEmpty ? mark.typed : mark.expected,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
