import 'package:flutter/widgets.dart';

import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/bank_overview.dart';
import '../study_tools/answer_bank_screen.dart';
import '../study_tools/flashcards_screen.dart';
import 'bank_study_screen.dart';

/// Whether a bank stores free-text/answer-based questions that are managed and
/// practiced through [AnswerBankScreen] rather than the MCQ/True-False quiz hub.
bool isAnswerBasedBank(BankOverview bank) =>
    bank.resourceKind != 'flashcards' &&
    bank.questionType != AiQuestionType.multipleChoice &&
    bank.questionType != AiQuestionType.trueFalse;

/// Selects the screen that actually supports the bank's question type and
/// operations. This keeps MCQ/True-False banks in the full Bank Study hub,
/// answer-based banks in their collection/practice manager, and flashcard
/// collections in the flashcard study surface.
Widget bankDestinationFor(BankOverview bank) {
  return bankDestinationForDetails(
    bankId: bank.bankId,
    title: bank.title,
    resourceKind: bank.resourceKind,
    questionType: bank.questionType,
  );
}

/// Same routing decision when only the bank row is available (for example
/// immediately after an import or generation commit).
Widget bankDestinationForDetails({
  required int bankId,
  required String title,
  String resourceKind = 'questions',
  AiQuestionType questionType = AiQuestionType.multipleChoice,
}) {
  if (resourceKind == 'flashcards') {
    return FlashcardsScreen(
      bankId: bankId,
      bankTitle: title,
    );
  }
  if (resourceKind != 'flashcards' &&
      questionType != AiQuestionType.multipleChoice &&
      questionType != AiQuestionType.trueFalse) {
    return AnswerBankScreen(
      bankId: bankId,
      bankTitle: title,
      initialType: questionType,
    );
  }
  return BankStudyScreen(
    bankId: bankId,
    bankTitle: title,
  );
}
