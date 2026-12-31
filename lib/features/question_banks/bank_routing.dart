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
  if (bank.resourceKind == 'flashcards') {
    return FlashcardsScreen(
      bankId: bank.bankId,
      bankTitle: bank.title,
    );
  }
  if (isAnswerBasedBank(bank)) {
    return AnswerBankScreen(
      bankId: bank.bankId,
      bankTitle: bank.title,
      initialType: bank.questionType,
    );
  }
  return BankStudyScreen(
    bankId: bank.bankId,
    bankTitle: bank.title,
  );
}
