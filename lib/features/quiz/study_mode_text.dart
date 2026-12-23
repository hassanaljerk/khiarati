import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../domain/entities/question_difficulty.dart';
import '../../../domain/entities/study_mode.dart';
import '../../../l10n/app_localizations.dart';

/// The localized title of a study mode.
String studyModeTitle(AppLocalizations l10n, StudyMode mode) {
  switch (mode) {
    case StudyMode.smartRetry:
      return l10n.modeSmartRetry;
    case StudyMode.fullReview:
      return l10n.modeFullReview;
    case StudyMode.wrongOnly:
      return l10n.modeWrongOnly;
    case StudyMode.allQuestions:
      return l10n.modeAllQuestions;
    case StudyMode.masteredOnly:
      return l10n.modeMastered;
    case StudyMode.needsPractice:
      return l10n.modeNeedsPractice;
  }
}

/// The localized one-line description of a study mode.
String studyModeDescription(AppLocalizations l10n, StudyMode mode) {
  switch (mode) {
    case StudyMode.smartRetry:
      return l10n.modeSmartRetryDesc;
    case StudyMode.fullReview:
      return l10n.modeFullReviewDesc;
    case StudyMode.wrongOnly:
      return l10n.modeWrongOnlyDesc;
    case StudyMode.allQuestions:
      return l10n.modeAllQuestionsDesc;
    case StudyMode.masteredOnly:
      return l10n.modeMasteredDesc;
    case StudyMode.needsPractice:
      return l10n.modeNeedsPracticeDesc;
  }
}

/// A distinct icon per mode, for quick scanning.
IconData studyModeIcon(StudyMode mode) {
  switch (mode) {
    case StudyMode.smartRetry:
      return LucideIcons.sparkles;
    case StudyMode.fullReview:
      return LucideIcons.bookOpen;
    case StudyMode.wrongOnly:
      return LucideIcons.x;
    case StudyMode.allQuestions:
      return LucideIcons.listChecks;
    case StudyMode.masteredOnly:
      return LucideIcons.badgeCheck;
    case StudyMode.needsPractice:
      return LucideIcons.target;
  }
}

/// The localized label for a question's difficulty (empty when unspecified).
String difficultyLabel(AppLocalizations l10n, QuestionDifficulty difficulty) {
  switch (difficulty) {
    case QuestionDifficulty.easy:
      return l10n.difficultyEasy;
    case QuestionDifficulty.medium:
      return l10n.difficultyMedium;
    case QuestionDifficulty.hard:
      return l10n.difficultyHard;
    case QuestionDifficulty.unspecified:
      return '';
  }
}
