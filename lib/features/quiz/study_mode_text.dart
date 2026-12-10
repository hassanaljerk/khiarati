import 'package:flutter/material.dart';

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
  }
}

/// A distinct icon per mode, for quick scanning.
IconData studyModeIcon(StudyMode mode) {
  switch (mode) {
    case StudyMode.smartRetry:
      return Icons.auto_awesome_outlined;
    case StudyMode.fullReview:
      return Icons.menu_book_outlined;
    case StudyMode.wrongOnly:
      return Icons.close_rounded;
    case StudyMode.allQuestions:
      return Icons.list_alt_outlined;
    case StudyMode.masteredOnly:
      return Icons.verified_outlined;
  }
}
