import 'package:flutter/foundation.dart';

import '../../data/repositories/learning_repository.dart';
import '../../domain/entities/question.dart';

/// One answer given during a session, kept for the results screen.
class QuizAnswerRecord {
  const QuizAnswerRecord({
    required this.questionId,
    required this.selectedIndex,
    required this.correct,
  });

  final int questionId;
  final int selectedIndex;
  final bool correct;
}

/// Holds the state of a single study session.
///
/// The controller is deliberately UI-free: it owns the index, the selection and
/// the reveal state, and it writes answers through [LearningRepository], which
/// applies the learning rules transactionally. Widgets only render this state
/// and call [select], [submit] and [next].
class QuizController extends ChangeNotifier {
  QuizController({
    required this.bankTitle,
    required List<Question> questions,
    required LearningRepository learningRepository,
    required this.masteryThreshold,
    this.updateHistory = true,
    Map<int, List<int>> canonicalOptionIndexes = const <int, List<int>>{},
    DateTime Function()? clock,
    void Function()? onHistoryChanged,
  })  : _questions = questions,
        _learning = learningRepository,
        _canonicalOptionIndexes = canonicalOptionIndexes,
        _clock = clock ?? DateTime.now,
        _onHistoryChanged = onHistoryChanged;

  final String bankTitle;
  final int masteryThreshold;
  final bool updateHistory;
  final LearningRepository _learning;
  final DateTime Function() _clock;
  final void Function()? _onHistoryChanged;
  final List<Question> _questions;

  /// For each question id, `canonicalOptionIndexes[id][displayIndex]` is the
  /// option's index in the stored order. The results screen uses display
  /// indexes, but history is always written in canonical order, so it stays
  /// meaningful when the options are shuffled differently next session.
  final Map<int, List<int>> _canonicalOptionIndexes;

  int _index = 0;
  int? _selectedIndex;
  bool _revealed = false;
  bool _submitting = false;
  bool _finished = false;
  int _correct = 0;
  final List<QuizAnswerRecord> _records = <QuizAnswerRecord>[];
  final Set<int> _masteredNow = <int>{};

  List<Question> get questions => List<Question>.unmodifiable(_questions);

  /// The answers given so far, in session order.
  List<QuizAnswerRecord> get records =>
      List<QuizAnswerRecord>.unmodifiable(_records);
  int get length => _questions.length;
  int get index => _index;
  Question get current => _questions[_index];
  int? get selectedIndex => _selectedIndex;
  bool get revealed => _revealed;
  bool get submitting => _submitting;
  bool get finished => _finished;
  bool get isLast => _index >= _questions.length - 1;
  int get correctCount => _correct;
  int get answeredCount => _records.length;
  int get masteredNowCount => _masteredNow.length;
  int get stillLearningCount =>
      (answeredCount - _masteredNow.length).clamp(0, answeredCount);
  double get progress =>
      _questions.isEmpty ? 0 : (_index + 1) / _questions.length;
  bool get canSelect => !_revealed && !_submitting;

  /// Questions answered incorrectly in this session, in session order.
  List<Question> get missedQuestions {
    final Set<int> ids = _records
        .where((QuizAnswerRecord record) => !record.correct)
        .map((QuizAnswerRecord record) => record.questionId)
        .toSet();
    return _questions
        .where(
          (Question question) =>
              question.id != null && ids.contains(question.id),
        )
        .toList(growable: false);
  }

  void select(int optionIndex) {
    if (!canSelect) return;
    if (optionIndex < 0 || optionIndex >= current.options.length) return;
    if (_selectedIndex == optionIndex) return;
    _selectedIndex = optionIndex;
    notifyListeners();
  }

  /// Persists the chosen answer, then reveals the feedback.
  Future<void> submit() async {
    if (_revealed || _submitting || _selectedIndex == null) return;
    final Question question = current;
    final int? questionId = question.id;
    if (questionId == null) return;

    _submitting = true;
    notifyListeners();

    try {
      final int selected = _selectedIndex!;
      final bool correct = selected == question.correctAnswerIndex;
      final List<int>? mapping = _canonicalOptionIndexes[questionId];
      final int storedIndex =
          (mapping != null && selected >= 0 && selected < mapping.length)
              ? mapping[selected]
              : selected;

      if (updateHistory) {
        final stats = await _learning.recordAnswer(
          questionId: questionId,
          selectedIndex: storedIndex,
          correct: correct,
          now: _clock(),
          masteryThreshold: masteryThreshold,
        );
        if (stats.isMastered) _masteredNow.add(questionId);
        _onHistoryChanged?.call();
      }

      if (correct) _correct++;
      _records.add(
        QuizAnswerRecord(
          questionId: questionId,
          selectedIndex: selected,
          correct: correct,
        ),
      );
      _revealed = true;
    } finally {
      _submitting = false;
      notifyListeners();
    }
  }

  void next() {
    if (!_revealed) return;
    if (isLast) {
      _finished = true;
      notifyListeners();
      return;
    }
    _index++;
    _selectedIndex = null;
    _revealed = false;
    notifyListeners();
  }
}
