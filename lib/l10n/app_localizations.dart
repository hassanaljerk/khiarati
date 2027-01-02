// GENERATED FILE — do not edit by hand.
// Source of truth: lib/l10n/app_en.arb and lib/l10n/app_ar.arb.
// Regenerate with: node tool/gen_l10n.mjs
import 'package:flutter/widgets.dart';

/// Localized interface strings.
///
/// Question content keeps its own language and is never translated by this
/// class; only the shell, labels and feedback are localized.
class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  static AppLocalizations of(BuildContext context) {
    final AppLocalizations? instance =
        Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(instance != null, 'No AppLocalizations found in the widget tree.');
    return instance!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ar'),
  ];

  Map<String, String> get _strings =>
      locale.languageCode == 'ar' ? _ar : _en;

  String get appName => _strings['appName']!;
  String get appTagline => _strings['appTagline']!;
  String get onboardingSkip => _strings['onboardingSkip']!;
  String get onboardingNext => _strings['onboardingNext']!;
  String get onboardingStart => _strings['onboardingStart']!;
  String get onboardingTitle1 => _strings['onboardingTitle1']!;
  String get onboardingBody1 => _strings['onboardingBody1']!;
  String get onboardingTitle2 => _strings['onboardingTitle2']!;
  String get onboardingBody2 => _strings['onboardingBody2']!;
  String get onboardingTitle3 => _strings['onboardingTitle3']!;
  String get onboardingBody3 => _strings['onboardingBody3']!;
  String onboardingBuiltBy(Object name) => _strings['onboardingBuiltBy']!.replaceAll('{name}', name.toString());
  String get commonOk => _strings['commonOk']!;
  String get commonCancel => _strings['commonCancel']!;
  String get commonDelete => _strings['commonDelete']!;
  String get commonSave => _strings['commonSave']!;
  String get commonClose => _strings['commonClose']!;
  String get commonDone => _strings['commonDone']!;
  String get commonRetry => _strings['commonRetry']!;
  String get commonSearch => _strings['commonSearch']!;
  String get commonBack => _strings['commonBack']!;
  String get commonConfirm => _strings['commonConfirm']!;
  String get commonLoading => _strings['commonLoading']!;
  String get commonError => _strings['commonError']!;
  String commonPercent(Object value) => _strings['commonPercent']!.replaceAll('{value}', value.toString());
  String commonAvailable(Object count) => _strings['commonAvailable']!.replaceAll('{count}', count.toString());
  String get navHome => _strings['navHome']!;
  String get navBanks => _strings['navBanks']!;
  String get navStatistics => _strings['navStatistics']!;
  String get navSettings => _strings['navSettings']!;
  String get homeWelcomeBack => _strings['homeWelcomeBack']!;
  String get homeGreeting => _strings['homeGreeting']!;
  String get homeTotalQuestions => _strings['homeTotalQuestions']!;
  String get homeTotalBanks => _strings['homeTotalBanks']!;
  String get homeMastered => _strings['homeMastered']!;
  String get homeRemaining => _strings['homeRemaining']!;
  String get homeOverallProgress => _strings['homeOverallProgress']!;
  String get homeRecentBanks => _strings['homeRecentBanks']!;
  String get homeQuickStudy => _strings['homeQuickStudy']!;
  String get homeImportQuestions => _strings['homeImportQuestions']!;
  String get homeViewStatistics => _strings['homeViewStatistics']!;
  String get homeEmptyTitle => _strings['homeEmptyTitle']!;
  String get homeEmptyBody => _strings['homeEmptyBody']!;
  String get homeNoRecent => _strings['homeNoRecent']!;
  String get homeSeeAll => _strings['homeSeeAll']!;
  String get homeContinue => _strings['homeContinue']!;
  String get homeWelcomeSubtitle => _strings['homeWelcomeSubtitle']!;
  String get homeContinueStudy => _strings['homeContinueStudy']!;
  String get homeTodaySection => _strings['homeTodaySection']!;
  String get homeDailyReview => _strings['homeDailyReview']!;
  String homeDueCount(Object count) => _strings['homeDueCount']!.replaceAll('{count}', count.toString());
  String get homeErrorNotebookSubtitle => _strings['homeErrorNotebookSubtitle']!;
  String get homeAiGenerateSubtitle => _strings['homeAiGenerateSubtitle']!;
  String get homeImportSubtitle => _strings['homeImportSubtitle']!;
  String get homeMySubjectsSection => _strings['homeMySubjectsSection']!;
  String get homeRecentBanksSection => _strings['homeRecentBanksSection']!;
  String get modeTitle => _strings['modeTitle']!;
  String get modeSmartRetry => _strings['modeSmartRetry']!;
  String get modeSmartRetryDesc => _strings['modeSmartRetryDesc']!;
  String get modeFullReview => _strings['modeFullReview']!;
  String get modeFullReviewDesc => _strings['modeFullReviewDesc']!;
  String get modeWrongOnly => _strings['modeWrongOnly']!;
  String get modeWrongOnlyDesc => _strings['modeWrongOnlyDesc']!;
  String get modeAllQuestions => _strings['modeAllQuestions']!;
  String get modeAllQuestionsDesc => _strings['modeAllQuestionsDesc']!;
  String get modeMastered => _strings['modeMastered']!;
  String get modeMasteredDesc => _strings['modeMasteredDesc']!;
  String get modeNeedsPractice => _strings['modeNeedsPractice']!;
  String get modeNeedsPracticeDesc => _strings['modeNeedsPracticeDesc']!;
  String get modeEmpty => _strings['modeEmpty']!;
  String get modeEmptyHint => _strings['modeEmptyHint']!;
  String get banksTitle => _strings['banksTitle']!;
  String get banksSearchHint => _strings['banksSearchHint']!;
  String get banksSort => _strings['banksSort']!;
  String get banksSortRecent => _strings['banksSortRecent']!;
  String get banksSortName => _strings['banksSortName']!;
  String get banksSortProgress => _strings['banksSortProgress']!;
  String get banksCreate => _strings['banksCreate']!;
  String get banksCreateTitle => _strings['banksCreateTitle']!;
  String get banksNameLabel => _strings['banksNameLabel']!;
  String get banksDescriptionLabel => _strings['banksDescriptionLabel']!;
  String get banksNameRequired => _strings['banksNameRequired']!;
  String get banksDeleteTitle => _strings['banksDeleteTitle']!;
  String banksDeleteBody(Object name) => _strings['banksDeleteBody']!.replaceAll('{name}', name.toString());
  String get banksDeleted => _strings['banksDeleted']!;
  String get banksRenameTitle => _strings['banksRenameTitle']!;
  String get banksRenamed => _strings['banksRenamed']!;
  String get banksEmptyTitle => _strings['banksEmptyTitle']!;
  String get banksEmptyBody => _strings['banksEmptyBody']!;
  String banksStatsLine(Object mastered, Object total) => _strings['banksStatsLine']!.replaceAll('{mastered}', mastered.toString()).replaceAll('{total}', total.toString());
  String banksQuestionCount(Object count) => _strings['banksQuestionCount']!.replaceAll('{count}', count.toString());
  String get banksRename => _strings['banksRename']!;
  String get banksDelete => _strings['banksDelete']!;
  String get banksNoResults => _strings['banksNoResults']!;
  String get banksCreated => _strings['banksCreated']!;
  String quizQuestionOf(Object current, Object total) => _strings['quizQuestionOf']!.replaceAll('{current}', current.toString()).replaceAll('{total}', total.toString());
  String get quizSubmit => _strings['quizSubmit']!;
  String get quizNext => _strings['quizNext']!;
  String get quizFinish => _strings['quizFinish']!;
  String get quizCorrect => _strings['quizCorrect']!;
  String get quizIncorrect => _strings['quizIncorrect']!;
  String quizCorrectAnswer(Object answer) => _strings['quizCorrectAnswer']!.replaceAll('{answer}', answer.toString());
  String get quizExplanation => _strings['quizExplanation']!;
  String get quizExitTitle => _strings['quizExitTitle']!;
  String get quizExitBody => _strings['quizExitBody']!;
  String get quizExit => _strings['quizExit']!;
  String get quizContinue => _strings['quizContinue']!;
  String get quizSelectAnswer => _strings['quizSelectAnswer']!;
  String get quizResultsTitle => _strings['quizResultsTitle']!;
  String quizScore(Object correct, Object total) => _strings['quizScore']!.replaceAll('{correct}', correct.toString()).replaceAll('{total}', total.toString());
  String get quizAccuracy => _strings['quizAccuracy']!;
  String get quizMasteredNow => _strings['quizMasteredNow']!;
  String get quizStillLearning => _strings['quizStillLearning']!;
  String get quizRetryWrong => _strings['quizRetryWrong']!;
  String get quizDone => _strings['quizDone']!;
  String quizAnswered(Object answered) => _strings['quizAnswered']!.replaceAll('{answered}', answered.toString());
  String get importTitle => _strings['importTitle']!;
  String get importIntro => _strings['importIntro']!;
  String get promptTitle => _strings['promptTitle']!;
  String get promptIntro => _strings['promptIntro']!;
  String get promptTypeEnglishTerminology => _strings['promptTypeEnglishTerminology']!;
  String get promptJsonOutputTitle => _strings['promptJsonOutputTitle']!;
  String get promptJsonOutputIntro => _strings['promptJsonOutputIntro']!;
  String get promptCopy => _strings['promptCopy']!;
  String get promptCopied => _strings['promptCopied']!;
  String get promptOpenDesc => _strings['promptOpenDesc']!;
  String get promptNote => _strings['promptNote']!;
  String get importHint => _strings['importHint']!;
  String get importPaste => _strings['importPaste']!;
  String get importClear => _strings['importClear']!;
  String get importValidate => _strings['importValidate']!;
  String get importImport => _strings['importImport']!;
  String get importPreviewTitle => _strings['importPreviewTitle']!;
  String get importValidating => _strings['importValidating']!;
  String get importImporting => _strings['importImporting']!;
  String get importPasteEmpty => _strings['importPasteEmpty']!;
  String get importSuccessTitle => _strings['importSuccessTitle']!;
  String importSuccessBody(Object title, Object inserted, Object updated, Object skipped) => _strings['importSuccessBody']!.replaceAll('{title}', title.toString()).replaceAll('{inserted}', inserted.toString()).replaceAll('{updated}', updated.toString()).replaceAll('{skipped}', skipped.toString());
  String get importErrorTitle => _strings['importErrorTitle']!;
  String importSummary(Object valid, Object invalid, Object duplicates) => _strings['importSummary']!.replaceAll('{valid}', valid.toString()).replaceAll('{invalid}', invalid.toString()).replaceAll('{duplicates}', duplicates.toString());
  String get importOverviewTitle => _strings['importOverviewTitle']!;
  String get importBankTitle => _strings['importBankTitle']!;
  String get importLanguage => _strings['importLanguage']!;
  String get importQuestionsDetected => _strings['importQuestionsDetected']!;
  String get importValidQuestions => _strings['importValidQuestions']!;
  String get importInvalidQuestions => _strings['importInvalidQuestions']!;
  String get importDuplicateQuestions => _strings['importDuplicateQuestions']!;
  String get importTopics => _strings['importTopics']!;
  String get importNoTopics => _strings['importNoTopics']!;
  String get importIssuePayload => _strings['importIssuePayload']!;
  String importIssueQuestion(Object index) => _strings['importIssueQuestion']!.replaceAll('{index}', index.toString());
  String get importIssueEmptyInput => _strings['importIssueEmptyInput']!;
  String get importIssueSyntax => _strings['importIssueSyntax']!;
  String get importIssueNotAnObject => _strings['importIssueNotAnObject']!;
  String importIssueFormatId(Object detail) => _strings['importIssueFormatId']!.replaceAll('{detail}', detail.toString());
  String importIssueUnsupportedLanguage(Object language) => _strings['importIssueUnsupportedLanguage']!.replaceAll('{language}', language.toString());
  String importIssueInvalidField(Object field) => _strings['importIssueInvalidField']!.replaceAll('{field}', field.toString());
  String get importIssueMissingTitle => _strings['importIssueMissingTitle']!;
  String get importIssueNoQuestions => _strings['importIssueNoQuestions']!;
  String get importIssueQuestionNotObject => _strings['importIssueQuestionNotObject']!;
  String get importIssueMissingQuestionId => _strings['importIssueMissingQuestionId']!;
  String get importIssueMissingQuestionText => _strings['importIssueMissingQuestionText']!;
  String get importIssueTooFewOptions => _strings['importIssueTooFewOptions']!;
  String get importIssueEmptyOption => _strings['importIssueEmptyOption']!;
  String get importIssueBadCorrectIndex => _strings['importIssueBadCorrectIndex']!;
  String importIssueBadDifficulty(Object detail) => _strings['importIssueBadDifficulty']!.replaceAll('{detail}', detail.toString());
  String importIssueDuplicateId(Object detail) => _strings['importIssueDuplicateId']!.replaceAll('{detail}', detail.toString());
  String importIssueLimitExceeded(Object detail) => _strings['importIssueLimitExceeded']!.replaceAll('{detail}', detail.toString());
  String get importCannotImport => _strings['importCannotImport']!;
  String get importWarningTitle => _strings['importWarningTitle']!;
  String get importDestinationTitle => _strings['importDestinationTitle']!;
  String get importDestinationBank => _strings['importDestinationBank']!;
  String get importDestinationNewBank => _strings['importDestinationNewBank']!;
  String get importDestinationGroup => _strings['importDestinationGroup']!;
  String get importDestinationBankHint => _strings['importDestinationBankHint']!;
  String get importDestinationNewBankHint => _strings['importDestinationNewBankHint']!;
  String get importDestinationGroupHint => _strings['importDestinationGroupHint']!;
  String get importChooseGroup => _strings['importChooseGroup']!;
  String get importNoGroups => _strings['importNoGroups']!;
  String get importGroupRequired => _strings['importGroupRequired']!;
  String importGroupOption(Object bank, Object group) => _strings['importGroupOption']!.replaceAll('{bank}', bank.toString()).replaceAll('{group}', group.toString());
  String get importPreviewGroup => _strings['importPreviewGroup']!;
  String get importPreviewNewQuestions => _strings['importPreviewNewQuestions']!;
  String get importPreviewExistingQuestions => _strings['importPreviewExistingQuestions']!;
  String get importPreviewToLink => _strings['importPreviewToLink']!;
  String get importPreviewExistingToLink => _strings['importPreviewExistingToLink']!;
  String get importPreviewAlreadyInGroup => _strings['importPreviewAlreadyInGroup']!;
  String get importPreviewChooseGroup => _strings['importPreviewChooseGroup']!;
  String importSuccessGroupBody(Object title, Object group, Object inserted, Object updated, Object skipped) => _strings['importSuccessGroupBody']!.replaceAll('{title}', title.toString()).replaceAll('{group}', group.toString()).replaceAll('{inserted}', inserted.toString()).replaceAll('{updated}', updated.toString()).replaceAll('{skipped}', skipped.toString());
  String get importReportProcessed => _strings['importReportProcessed']!;
  String get importReportNew => _strings['importReportNew']!;
  String get importReportUpdated => _strings['importReportUpdated']!;
  String get importReportUnchanged => _strings['importReportUnchanged']!;
  String get importReportLinked => _strings['importReportLinked']!;
  String get importReportExistingLinked => _strings['importReportExistingLinked']!;
  String get importReportAlreadyInGroup => _strings['importReportAlreadyInGroup']!;
  String get importReportInvalid => _strings['importReportInvalid']!;
  String get importReportFailed => _strings['importReportFailed']!;
  String get importOpenGroup => _strings['importOpenGroup']!;
  String get importFailedBody => _strings['importFailedBody']!;
  String get statsTitle => _strings['statsTitle']!;
  String get statsTotalQuestions => _strings['statsTotalQuestions']!;
  String get statsMastered => _strings['statsMastered']!;
  String get statsUnmastered => _strings['statsUnmastered']!;
  String get statsUnanswered => _strings['statsUnanswered']!;
  String get statsRemaining => _strings['statsRemaining']!;
  String get statsTotalAttempts => _strings['statsTotalAttempts']!;
  String get statsCorrect => _strings['statsCorrect']!;
  String get statsIncorrect => _strings['statsIncorrect']!;
  String get statsAccuracy => _strings['statsAccuracy']!;
  String get statsMasteryRate => _strings['statsMasteryRate']!;
  String get statsPerBank => _strings['statsPerBank']!;
  String get statsRecentActivity => _strings['statsRecentActivity']!;
  String get statsMostWrong => _strings['statsMostWrong']!;
  String statsWeakLine(Object incorrect, Object total) => _strings['statsWeakLine']!.replaceAll('{incorrect}', incorrect.toString()).replaceAll('{total}', total.toString());
  String get statsEmptyTitle => _strings['statsEmptyTitle']!;
  String get statsEmptyBody => _strings['statsEmptyBody']!;
  String get statsNoWeak => _strings['statsNoWeak']!;
  String get statsEmptyBankHint => _strings['statsEmptyBankHint']!;
  String statsAttemptsShort(Object count) => _strings['statsAttemptsShort']!.replaceAll('{count}', count.toString());
  String statsBankLine(Object mastered, Object total) => _strings['statsBankLine']!.replaceAll('{mastered}', mastered.toString()).replaceAll('{total}', total.toString());
  String get statsToday => _strings['statsToday']!;
  String statsDayLine(Object correct, Object attempts) => _strings['statsDayLine']!.replaceAll('{correct}', correct.toString()).replaceAll('{attempts}', attempts.toString());
  String get settingsTitle => _strings['settingsTitle']!;
  String get settingsAppearance => _strings['settingsAppearance']!;
  String get settingsLanguage => _strings['settingsLanguage']!;
  String get settingsLanguageSystem => _strings['settingsLanguageSystem']!;
  String get settingsLanguageArabic => _strings['settingsLanguageArabic']!;
  String get settingsLanguageEnglish => _strings['settingsLanguageEnglish']!;
  String get settingsTheme => _strings['settingsTheme']!;
  String get settingsThemeSystem => _strings['settingsThemeSystem']!;
  String get settingsThemeLight => _strings['settingsThemeLight']!;
  String get settingsThemeDark => _strings['settingsThemeDark']!;
  String get settingsLearning => _strings['settingsLearning']!;
  String get settingsMasteryThreshold => _strings['settingsMasteryThreshold']!;
  String get settingsMasteryThresholdDesc => _strings['settingsMasteryThresholdDesc']!;
  String settingsThresholdValue(Object count) => _strings['settingsThresholdValue']!.replaceAll('{count}', count.toString());
  String get settingsDefaultMode => _strings['settingsDefaultMode']!;
  String get settingsOrder => _strings['settingsOrder']!;
  String get settingsOrderSequential => _strings['settingsOrderSequential']!;
  String get settingsOrderRandom => _strings['settingsOrderRandom']!;
  String get settingsTools => _strings['settingsTools']!;
  String get settingsData => _strings['settingsData']!;
  String get settingsBackup => _strings['settingsBackup']!;
  String get settingsBackupDesc => _strings['settingsBackupDesc']!;
  String get settingsBackupCopied => _strings['settingsBackupCopied']!;
  String get settingsRestore => _strings['settingsRestore']!;
  String get settingsRestoreDesc => _strings['settingsRestoreDesc']!;
  String get settingsRestoreTitle => _strings['settingsRestoreTitle']!;
  String get settingsRestoreHint => _strings['settingsRestoreHint']!;
  String get settingsRestoreApply => _strings['settingsRestoreApply']!;
  String get settingsRestoreWarn => _strings['settingsRestoreWarn']!;
  String get settingsRestoreSuccess => _strings['settingsRestoreSuccess']!;
  String settingsRestoreFailed(Object reason) => _strings['settingsRestoreFailed']!.replaceAll('{reason}', reason.toString());
  String get settingsReset => _strings['settingsReset']!;
  String get settingsResetTitle => _strings['settingsResetTitle']!;
  String get settingsResetBody => _strings['settingsResetBody']!;
  String get settingsResetConfirm => _strings['settingsResetConfirm']!;
  String get settingsResetDone => _strings['settingsResetDone']!;
  String get settingsAbout => _strings['settingsAbout']!;
  String get settingsDeveloper => _strings['settingsDeveloper']!;
  String get settingsIntro => _strings['settingsIntro']!;
  String get settingsIntroDesc => _strings['settingsIntroDesc']!;
  String get settingsVersion => _strings['settingsVersion']!;
  String get settingsProtocol => _strings['settingsProtocol']!;
  String get settingsDangerZone => _strings['settingsDangerZone']!;
  String get settingsGeneral => _strings['settingsGeneral']!;
  String get browseTitle => _strings['browseTitle']!;
  String get browseEntry => _strings['browseEntry']!;
  String get browseSearchHint => _strings['browseSearchHint']!;
  String get browseNoResults => _strings['browseNoResults']!;
  String get browseCorrect => _strings['browseCorrect']!;
  String get browseYourAnswer => _strings['browseYourAnswer']!;
  String get browseNotAttempted => _strings['browseNotAttempted']!;
  String browseAttempts(Object count) => _strings['browseAttempts']!.replaceAll('{count}', count.toString());
  String get browseStatusMastered => _strings['browseStatusMastered']!;
  String get browseStatusLearning => _strings['browseStatusLearning']!;
  String browseQuestionNumber(Object index) => _strings['browseQuestionNumber']!.replaceAll('{index}', index.toString());
  String get quizReviewAnswers => _strings['quizReviewAnswers']!;
  String get quizYourAnswer => _strings['quizYourAnswer']!;
  String get importInsertExample => _strings['importInsertExample']!;
  String get groupSectionTitle => _strings['groupSectionTitle']!;
  String get groupSectionSubtitle => _strings['groupSectionSubtitle']!;
  String get groupRemoveNote => _strings['groupRemoveNote']!;
  String get groupNew => _strings['groupNew']!;
  String get groupCreateTitle => _strings['groupCreateTitle']!;
  String get groupEditTitle => _strings['groupEditTitle']!;
  String get groupNameLabel => _strings['groupNameLabel']!;
  String get groupNameRequired => _strings['groupNameRequired']!;
  String get groupDescriptionLabel => _strings['groupDescriptionLabel']!;
  String get groupColorLabel => _strings['groupColorLabel']!;
  String get groupIconLabel => _strings['groupIconLabel']!;
  String get groupSave => _strings['groupSave']!;
  String get groupCreated => _strings['groupCreated']!;
  String get groupSaved => _strings['groupSaved']!;
  String get groupDeleteTitle => _strings['groupDeleteTitle']!;
  String groupDeleteBody(Object name) => _strings['groupDeleteBody']!.replaceAll('{name}', name.toString());
  String get groupDeleted => _strings['groupDeleted']!;
  String get groupEdit => _strings['groupEdit']!;
  String get groupDelete => _strings['groupDelete']!;
  String get groupMoveUp => _strings['groupMoveUp']!;
  String get groupMoveDown => _strings['groupMoveDown']!;
  String get groupEmptyTitle => _strings['groupEmptyTitle']!;
  String get groupEmptyBody => _strings['groupEmptyBody']!;
  String get groupStart => _strings['groupStart']!;
  String get groupBrowseGroup => _strings['groupBrowseGroup']!;
  String groupQuestions(Object count) => _strings['groupQuestions']!.replaceAll('{count}', count.toString());
  String groupAttemptedShort(Object count) => _strings['groupAttemptedShort']!.replaceAll('{count}', count.toString());
  String groupMasteredShort(Object count) => _strings['groupMasteredShort']!.replaceAll('{count}', count.toString());
  String get groupMastery => _strings['groupMastery']!;
  String groupLastStudied(Object when) => _strings['groupLastStudied']!.replaceAll('{when}', when.toString());
  String get groupNotStudied => _strings['groupNotStudied']!;
  String groupSessions(Object count) => _strings['groupSessions']!.replaceAll('{count}', count.toString());
  String get groupStatsTitle => _strings['groupStatsTitle']!;
  String get groupStatUnattempted => _strings['groupStatUnattempted']!;
  String get groupStatInProgress => _strings['groupStatInProgress']!;
  String get groupStatMastered => _strings['groupStatMastered']!;
  String get groupQuestionsTitle => _strings['groupQuestionsTitle']!;
  String get groupQuestionsEmpty => _strings['groupQuestionsEmpty']!;
  String get groupAddQuestions => _strings['groupAddQuestions']!;
  String get groupRemoveQuestion => _strings['groupRemoveQuestion']!;
  String get groupQuestionRemoved => _strings['groupQuestionRemoved']!;
  String get groupQuestionsAdded => _strings['groupQuestionsAdded']!;
  String get groupMoveTo => _strings['groupMoveTo']!;
  String get groupMoveNoOther => _strings['groupMoveNoOther']!;
  String get groupMoved => _strings['groupMoved']!;
  String get pickerAddTitle => _strings['pickerAddTitle']!;
  String get pickerAlreadyIn => _strings['pickerAlreadyIn']!;
  String pickerSelected(Object count) => _strings['pickerSelected']!.replaceAll('{count}', count.toString());
  String get pickerAdd => _strings['pickerAdd']!;
  String get pickerSkip => _strings['pickerSkip']!;
  String get pickerSelectAll => _strings['pickerSelectAll']!;
  String get pickerClearSelection => _strings['pickerClearSelection']!;
  String get pickerNoQuestions => _strings['pickerNoQuestions']!;
  String get timeJustNow => _strings['timeJustNow']!;
  String timeMinutesAgo(Object count) => _strings['timeMinutesAgo']!.replaceAll('{count}', count.toString());
  String timeHoursAgo(Object count) => _strings['timeHoursAgo']!.replaceAll('{count}', count.toString());
  String timeDaysAgo(Object count) => _strings['timeDaysAgo']!.replaceAll('{count}', count.toString());
  String get difficultyEasy => _strings['difficultyEasy']!;
  String get difficultyMedium => _strings['difficultyMedium']!;
  String get difficultyHard => _strings['difficultyHard']!;
  String get errorDatabase => _strings['errorDatabase']!;
  String get errorUnexpected => _strings['errorUnexpected']!;
  String get splashLoading => _strings['splashLoading']!;
  String get progressCompletedMastery => _strings['progressCompletedMastery']!;
  String get progressInitialMastery => _strings['progressInitialMastery']!;
  String get settingsProtocolDesc => _strings['settingsProtocolDesc']!;
  String get promptFullPromptTitle => _strings['promptFullPromptTitle']!;
  String get promptFormatTitle => _strings['promptFormatTitle']!;
  String get promptFormatIntro => _strings['promptFormatIntro']!;
  String get promptFieldF => _strings['promptFieldF']!;
  String get promptFieldN => _strings['promptFieldN']!;
  String get promptFieldL => _strings['promptFieldL']!;
  String get promptFieldQ => _strings['promptFieldQ']!;
  String get promptFieldI => _strings['promptFieldI']!;
  String get promptFieldT => _strings['promptFieldT']!;
  String get promptFieldO => _strings['promptFieldO']!;
  String get promptFieldA => _strings['promptFieldA']!;
  String get promptFieldE => _strings['promptFieldE']!;
  String get promptExampleTitle => _strings['promptExampleTitle']!;
  String get importBankNameLabel => _strings['importBankNameLabel']!;
  String get importBankNameRequired => _strings['importBankNameRequired']!;
  String importDuplicateBankWarning(Object name) => _strings['importDuplicateBankWarning']!.replaceAll('{name}', name.toString());
  String get importDuplicateBankTitle => _strings['importDuplicateBankTitle']!;
  String importDuplicateBankBody(Object name) => _strings['importDuplicateBankBody']!.replaceAll('{name}', name.toString());
  String get importDuplicateBankUseExisting => _strings['importDuplicateBankUseExisting']!;
  String get importDuplicateBankCreateAnyway => _strings['importDuplicateBankCreateAnyway']!;
  String get importQuestionsPreview => _strings['importQuestionsPreview']!;
  String get importIssueBadCorrectAnswer => _strings['importIssueBadCorrectAnswer']!;
  String get importIssueMissingExplanation => _strings['importIssueMissingExplanation']!;
  String importIssueDuplicateOption(Object detail) => _strings['importIssueDuplicateOption']!.replaceAll('{detail}', detail.toString());
  String subjectsCount(Object count) => _strings['subjectsCount']!.replaceAll('{count}', count.toString());
  String subjectChaptersLectures(Object chapters, Object lectures) => _strings['subjectChaptersLectures']!.replaceAll('{chapters}', chapters.toString()).replaceAll('{lectures}', lectures.toString());
  String subjectChaptersCount(Object count) => _strings['subjectChaptersCount']!.replaceAll('{count}', count.toString());
  String get chaptersTitle => _strings['chaptersTitle']!;
  String get chapterAdd => _strings['chapterAdd']!;
  String get chapterNewTitle => _strings['chapterNewTitle']!;
  String get chapterEditTitle => _strings['chapterEditTitle']!;
  String get chapterTitleLabel => _strings['chapterTitleLabel']!;
  String get chapterTitleRequired => _strings['chapterTitleRequired']!;
  String get chapterEdit => _strings['chapterEdit']!;
  String get chapterDelete => _strings['chapterDelete']!;
  String get chapterDeleteTitle => _strings['chapterDeleteTitle']!;
  String chapterDeleteBody(Object name) => _strings['chapterDeleteBody']!.replaceAll('{name}', name.toString());
  String get chapterDeleted => _strings['chapterDeleted']!;
  String get chapterSaved => _strings['chapterSaved']!;
  String get chapterDefault => _strings['chapterDefault']!;
  String get chapterNoChapters => _strings['chapterNoChapters']!;
  String get lectureAdd => _strings['lectureAdd']!;
  String get lectureNewTitle => _strings['lectureNewTitle']!;
  String get lectureEditTitle => _strings['lectureEditTitle']!;
  String get lectureTitleLabel => _strings['lectureTitleLabel']!;
  String get lectureTitleRequired => _strings['lectureTitleRequired']!;
  String get lectureEdit => _strings['lectureEdit']!;
  String get lectureDelete => _strings['lectureDelete']!;
  String get lectureDeleteTitle => _strings['lectureDeleteTitle']!;
  String lectureDeleteBody(Object name) => _strings['lectureDeleteBody']!.replaceAll('{name}', name.toString());
  String get lectureDeleted => _strings['lectureDeleted']!;
  String get lectureSaved => _strings['lectureSaved']!;
  String lectureMeta(Object questions, Object terms) => _strings['lectureMeta']!.replaceAll('{questions}', questions.toString()).replaceAll('{terms}', terms.toString());
  String lectureMetaQuestions(Object questions) => _strings['lectureMetaQuestions']!.replaceAll('{questions}', questions.toString());
  String get lectureNoLectures => _strings['lectureNoLectures']!;
  String get lectureManageQuestions => _strings['lectureManageQuestions']!;
  String get lectureQuestionsTitle => _strings['lectureQuestionsTitle']!;
  String get lectureQuestionsEmpty => _strings['lectureQuestionsEmpty']!;
  String get lectureAddQuestions => _strings['lectureAddQuestions']!;
  String get lectureQuestionsAssigned => _strings['lectureQuestionsAssigned']!;
  String get lectureQuestionsRemoved => _strings['lectureQuestionsRemoved']!;
  String lectureUnassignedCount(Object count) => _strings['lectureUnassignedCount']!.replaceAll('{count}', count.toString());
  String get lectureAddFromPdf => _strings['lectureAddFromPdf']!;
  String get lectureStudyEmpty => _strings['lectureStudyEmpty']!;
  String get toolFlashcards => _strings['toolFlashcards']!;
  String get toolErrors => _strings['toolErrors']!;
  String get toolNotes => _strings['toolNotes']!;
  String get toolTrueFalse => _strings['toolTrueFalse']!;
  String get toolTerms => _strings['toolTerms']!;
  String get toolExam => _strings['toolExam']!;
  String get toolBookmarks => _strings['toolBookmarks']!;
  String get flashcardsTitle => _strings['flashcardsTitle']!;
  String flashcardsOf(Object current, Object total) => _strings['flashcardsOf']!.replaceAll('{current}', current.toString()).replaceAll('{total}', total.toString());
  String get flashcardsFlip => _strings['flashcardsFlip']!;
  String get flashcardsShowFront => _strings['flashcardsShowFront']!;
  String get flashcardsAnswer => _strings['flashcardsAnswer']!;
  String get flashcardsRemembered => _strings['flashcardsRemembered']!;
  String get flashcardsForgot => _strings['flashcardsForgot']!;
  String get flashcardsDoneTitle => _strings['flashcardsDoneTitle']!;
  String flashcardsDoneBody(Object known, Object unknown) => _strings['flashcardsDoneBody']!.replaceAll('{known}', known.toString()).replaceAll('{unknown}', unknown.toString());
  String get flashcardsRestart => _strings['flashcardsRestart']!;
  String get flashcardsEmpty => _strings['flashcardsEmpty']!;
  String get errorsTitle => _strings['errorsTitle']!;
  String errorsSubtitle(Object count) => _strings['errorsSubtitle']!.replaceAll('{count}', count.toString());
  String errorsMissedTimes(Object count) => _strings['errorsMissedTimes']!.replaceAll('{count}', count.toString());
  String get errorsReviewAll => _strings['errorsReviewAll']!;
  String get errorsEmptyTitle => _strings['errorsEmptyTitle']!;
  String get errorsEmptyBody => _strings['errorsEmptyBody']!;
  String get notesTitle => _strings['notesTitle']!;
  String get notesNew => _strings['notesNew']!;
  String get notesNewTitle => _strings['notesNewTitle']!;
  String get notesEditTitle => _strings['notesEditTitle']!;
  String get notesTitleLabel => _strings['notesTitleLabel']!;
  String get notesBodyLabel => _strings['notesBodyLabel']!;
  String get notesTitleRequired => _strings['notesTitleRequired']!;
  String get notesSaved => _strings['notesSaved']!;
  String get notesDeleted => _strings['notesDeleted']!;
  String get notesDeleteTitle => _strings['notesDeleteTitle']!;
  String notesDeleteBody(Object name) => _strings['notesDeleteBody']!.replaceAll('{name}', name.toString());
  String get notesEmptyTitle => _strings['notesEmptyTitle']!;
  String get notesEmptyBody => _strings['notesEmptyBody']!;
  String get bookmarksTitle => _strings['bookmarksTitle']!;
  String bookmarksSubtitle(Object count) => _strings['bookmarksSubtitle']!.replaceAll('{count}', count.toString());
  String get bookmarksEmptyTitle => _strings['bookmarksEmptyTitle']!;
  String get bookmarksEmptyBody => _strings['bookmarksEmptyBody']!;
  String get bookmarksStudy => _strings['bookmarksStudy']!;
  String get bookmarkAdd => _strings['bookmarkAdd']!;
  String get bookmarkRemove => _strings['bookmarkRemove']!;
  String get bookmarkSaved => _strings['bookmarkSaved']!;
  String get bookmarkRemoved => _strings['bookmarkRemoved']!;
  String get tfTitle => _strings['tfTitle']!;
  String tfOf(Object current, Object total) => _strings['tfOf']!.replaceAll('{current}', current.toString()).replaceAll('{total}', total.toString());
  String get tfTrue => _strings['tfTrue']!;
  String get tfFalse => _strings['tfFalse']!;
  String tfProposedAnswer(Object answer) => _strings['tfProposedAnswer']!.replaceAll('{answer}', answer.toString());
  String get tfCorrectFeedback => _strings['tfCorrectFeedback']!;
  String get tfIncorrectFeedback => _strings['tfIncorrectFeedback']!;
  String get tfNext => _strings['tfNext']!;
  String get tfFinish => _strings['tfFinish']!;
  String get tfDoneTitle => _strings['tfDoneTitle']!;
  String tfScore(Object correct, Object total) => _strings['tfScore']!.replaceAll('{correct}', correct.toString()).replaceAll('{total}', total.toString());
  String get tfEmpty => _strings['tfEmpty']!;
  String get tfRestart => _strings['tfRestart']!;
  String get examTitle => _strings['examTitle']!;
  String examQuestionOf(Object current, Object total) => _strings['examQuestionOf']!.replaceAll('{current}', current.toString()).replaceAll('{total}', total.toString());
  String get examTimeRemaining => _strings['examTimeRemaining']!;
  String get examNext => _strings['examNext']!;
  String get examPrevious => _strings['examPrevious']!;
  String get examFinish => _strings['examFinish']!;
  String examSubmitRemaining(Object count) => _strings['examSubmitRemaining']!.replaceAll('{count}', count.toString());
  String get examFinishTitle => _strings['examFinishTitle']!;
  String examFinishBody(Object answered, Object total) => _strings['examFinishBody']!.replaceAll('{answered}', answered.toString()).replaceAll('{total}', total.toString());
  String get examFinishConfirm => _strings['examFinishConfirm']!;
  String get examSetupTitle => _strings['examSetupTitle']!;
  String get examSetupQuestions => _strings['examSetupQuestions']!;
  String get examSetupDuration => _strings['examSetupDuration']!;
  String get examSetupAll => _strings['examSetupAll']!;
  String examMinutes(Object count) => _strings['examMinutes']!.replaceAll('{count}', count.toString());
  String get examStart => _strings['examStart']!;
  String get examNoQuestions => _strings['examNoQuestions']!;
  String get examResultsTitle => _strings['examResultsTitle']!;
  String examResultsSubtitle(Object correct, Object total) => _strings['examResultsSubtitle']!.replaceAll('{correct}', correct.toString()).replaceAll('{total}', total.toString());
  String get examByTopic => _strings['examByTopic']!;
  String get examReviewWrong => _strings['examReviewWrong']!;
  String get examStrong => _strings['examStrong']!;
  String get examGood => _strings['examGood']!;
  String get examNeedsReview => _strings['examNeedsReview']!;
  String get examDone => _strings['examDone']!;
  String examUnanswered(Object count) => _strings['examUnanswered']!.replaceAll('{count}', count.toString());
  String get termsTitle => _strings['termsTitle']!;
  String get termsPractice => _strings['termsPractice']!;
  String get termNew => _strings['termNew']!;
  String get termNewTitle => _strings['termNewTitle']!;
  String get termEditTitle => _strings['termEditTitle']!;
  String get termArLabel => _strings['termArLabel']!;
  String get termEnLabel => _strings['termEnLabel']!;
  String get termNoteLabel => _strings['termNoteLabel']!;
  String get termRequired => _strings['termRequired']!;
  String get termSaved => _strings['termSaved']!;
  String get termDeleted => _strings['termDeleted']!;
  String get termDeleteTitle => _strings['termDeleteTitle']!;
  String termDeleteBody(Object name) => _strings['termDeleteBody']!.replaceAll('{name}', name.toString());
  String get termsEmptyTitle => _strings['termsEmptyTitle']!;
  String get termsEmptyBody => _strings['termsEmptyBody']!;
  String termsCount(Object count) => _strings['termsCount']!.replaceAll('{count}', count.toString());
  String get termsPracticeTitle => _strings['termsPracticeTitle']!;
  String termsPracticeSubtitle(Object language, Object current, Object total) => _strings['termsPracticeSubtitle']!.replaceAll('{language}', language.toString()).replaceAll('{current}', current.toString()).replaceAll('{total}', total.toString());
  String get termsLanguageEnglish => _strings['termsLanguageEnglish']!;
  String get termsLanguageArabic => _strings['termsLanguageArabic']!;
  String get termsYourAnswer => _strings['termsYourAnswer']!;
  String get termsCheck => _strings['termsCheck']!;
  String get termsCorrectSpelling => _strings['termsCorrectSpelling']!;
  String termsWrongPositions(Object letters) => _strings['termsWrongPositions']!.replaceAll('{letters}', letters.toString());
  String get termsCorrect => _strings['termsCorrect']!;
  String get termsNextTerm => _strings['termsNextTerm']!;
  String get termsFinish => _strings['termsFinish']!;
  String get termsCompleteTitle => _strings['termsCompleteTitle']!;
  String termsScore(Object correct, Object total) => _strings['termsScore']!.replaceAll('{correct}', correct.toString()).replaceAll('{total}', total.toString());
  String get termsRestart => _strings['termsRestart']!;
  String get termsEmptyPractice => _strings['termsEmptyPractice']!;
  String get termsSwitchDirection => _strings['termsSwitchDirection']!;
  String homeReadinessLabel(Object percent) => _strings['homeReadinessLabel']!.replaceAll('{percent}', percent.toString());
  String get homeTodayReview => _strings['homeTodayReview']!;
  String homeDueQuestions(Object count) => _strings['homeDueQuestions']!.replaceAll('{count}', count.toString());
  String homeDueWrong(Object count) => _strings['homeDueWrong']!.replaceAll('{count}', count.toString());
  String get homeStartReview => _strings['homeStartReview']!;
  String get homeNoDueTitle => _strings['homeNoDueTitle']!;
  String get homeNoDueBody => _strings['homeNoDueBody']!;
  String get homeReadinessTitle => _strings['homeReadinessTitle']!;
  String get homeAllSubjects => _strings['homeAllSubjects']!;
  String get homeWeakTopics => _strings['homeWeakTopics']!;
  String get progressTitle => _strings['progressTitle']!;
  String get progressLast7 => _strings['progressLast7']!;
  String get progressMasteryTitle => _strings['progressMasteryTitle']!;
  String get progressMasterySubtitle => _strings['progressMasterySubtitle']!;
  String get progressWeakTopicsEmpty => _strings['progressWeakTopicsEmpty']!;
  String progressWeakTopicMeta(Object wrong) => _strings['progressWeakTopicMeta']!.replaceAll('{wrong}', wrong.toString());
  String get progressMoreStats => _strings['progressMoreStats']!;
  String get progressReviewTopic => _strings['progressReviewTopic']!;
  String get aiSection => _strings['aiSection']!;
  String get aiProvider => _strings['aiProvider']!;
  String get aiProviderGemini => _strings['aiProviderGemini']!;
  String get aiProviderDesc => _strings['aiProviderDesc']!;
  String get aiApiKey => _strings['aiApiKey']!;
  String get aiApiKeyNotSet => _strings['aiApiKeyNotSet']!;
  String get aiApiKeyDesc => _strings['aiApiKeyDesc']!;
  String get aiApiKeyHint => _strings['aiApiKeyHint']!;
  String get aiApiKeyRequired => _strings['aiApiKeyRequired']!;
  String get aiApiKeySaved => _strings['aiApiKeySaved']!;
  String get aiApiKeyRemoved => _strings['aiApiKeyRemoved']!;
  String get aiChangeKey => _strings['aiChangeKey']!;
  String get aiRemoveKey => _strings['aiRemoveKey']!;
  String get aiProviderSettingsTitle => _strings['aiProviderSettingsTitle']!;
  String get aiModelLabel => _strings['aiModelLabel']!;
  String get aiModelRequired => _strings['aiModelRequired']!;
  String get aiProviderSaved => _strings['aiProviderSaved']!;
  String get aiTestConnection => _strings['aiTestConnection']!;
  String get aiTesting => _strings['aiTesting']!;
  String get aiTestSuccess => _strings['aiTestSuccess']!;
  String aiTestFailed(Object reason) => _strings['aiTestFailed']!.replaceAll('{reason}', reason.toString());
  String get aiErrorMissingKey => _strings['aiErrorMissingKey']!;
  String get aiErrorInvalidKey => _strings['aiErrorInvalidKey']!;
  String get aiErrorQuota => _strings['aiErrorQuota']!;
  String get aiErrorNetwork => _strings['aiErrorNetwork']!;
  String get aiErrorServer => _strings['aiErrorServer']!;
  String get aiErrorEmpty => _strings['aiErrorEmpty']!;
  String get aiErrorRequest => _strings['aiErrorRequest']!;
  String get aiErrorInvalidJson => _strings['aiErrorInvalidJson']!;
  String get uploadTitle => _strings['uploadTitle']!;
  String get uploadSubtitle => _strings['uploadSubtitle']!;
  String get uploadPickPdf => _strings['uploadPickPdf']!;
  String get uploadChangePdf => _strings['uploadChangePdf']!;
  String get uploadNoPdf => _strings['uploadNoPdf']!;
  String get uploadQuestionCount => _strings['uploadQuestionCount']!;
  String get uploadDifficulty => _strings['uploadDifficulty']!;
  String get uploadLectureTitle => _strings['uploadLectureTitle']!;
  String get uploadLectureTitleRequired => _strings['uploadLectureTitleRequired']!;
  String get uploadChapter => _strings['uploadChapter']!;
  String get uploadChapterDefault => _strings['uploadChapterDefault']!;
  String get uploadGenerate => _strings['uploadGenerate']!;
  String get uploadGenerating => _strings['uploadGenerating']!;
  String get uploadReadingPdf => _strings['uploadReadingPdf']!;
  String get uploadNeedsKeyTitle => _strings['uploadNeedsKeyTitle']!;
  String get uploadNeedsKeyBody => _strings['uploadNeedsKeyBody']!;
  String get uploadOpenSettings => _strings['uploadOpenSettings']!;
  String get uploadPdfMissing => _strings['uploadPdfMissing']!;
  String get uploadPickFailed => _strings['uploadPickFailed']!;
  String get uploadPdfTooLarge => _strings['uploadPdfTooLarge']!;
  String uploadGenerationFailed(Object reason) => _strings['uploadGenerationFailed']!.replaceAll('{reason}', reason.toString());
  String get reviewTitle => _strings['reviewTitle']!;
  String reviewLectureSubtitle(Object name) => _strings['reviewLectureSubtitle']!.replaceAll('{name}', name.toString());
  String reviewProviderLine(Object provider, Object count, Object difficulty) => _strings['reviewProviderLine']!.replaceAll('{provider}', provider.toString()).replaceAll('{count}', count.toString()).replaceAll('{difficulty}', difficulty.toString());
  String reviewQuestionOf(Object current, Object total) => _strings['reviewQuestionOf']!.replaceAll('{current}', current.toString()).replaceAll('{total}', total.toString());
  String get reviewAccept => _strings['reviewAccept']!;
  String get reviewSave => _strings['reviewSave']!;
  String get reviewEdit => _strings['reviewEdit']!;
  String get reviewDelete => _strings['reviewDelete']!;
  String get reviewEditTitle => _strings['reviewEditTitle']!;
  String get reviewQuestionTextLabel => _strings['reviewQuestionTextLabel']!;
  String reviewOptionLabel(Object index) => _strings['reviewOptionLabel']!.replaceAll('{index}', index.toString());
  String get reviewCorrectLabel => _strings['reviewCorrectLabel']!;
  String get reviewExplanationLabel => _strings['reviewExplanationLabel']!;
  String get reviewTextRequired => _strings['reviewTextRequired']!;
  String get reviewOptionsRequired => _strings['reviewOptionsRequired']!;
  String get reviewExplanationRequired => _strings['reviewExplanationRequired']!;
  String get reviewNoQuestionsTitle => _strings['reviewNoQuestionsTitle']!;
  String get reviewNoQuestionsBody => _strings['reviewNoQuestionsBody']!;
  String reviewSaved(Object count) => _strings['reviewSaved']!.replaceAll('{count}', count.toString());
  String get reviewSaveFailed => _strings['reviewSaveFailed']!;
  String get reviewCorrectTag => _strings['reviewCorrectTag']!;
  String get tfManagerTitle => _strings['tfManagerTitle']!;
  String get tfNew => _strings['tfNew']!;
  String get tfEditTitle => _strings['tfEditTitle']!;
  String get tfStatementLabel => _strings['tfStatementLabel']!;
  String get tfStatementRequired => _strings['tfStatementRequired']!;
  String get tfCorrectAnswerLabel => _strings['tfCorrectAnswerLabel']!;
  String get tfSaved => _strings['tfSaved']!;
  String get tfDeleted => _strings['tfDeleted']!;
  String get tfDeleteTitle => _strings['tfDeleteTitle']!;
  String get tfDeleteBody => _strings['tfDeleteBody']!;
  String get tfEmptyTitle => _strings['tfEmptyTitle']!;
  String get tfEmptyBody => _strings['tfEmptyBody']!;
  String get tfStart => _strings['tfStart']!;
  String get tfManage => _strings['tfManage']!;
  String get tfAdd => _strings['tfAdd']!;
  String get tfSourceSubject => _strings['tfSourceSubject']!;
  String get toolsTitle => _strings['toolsTitle']!;
  String get subjectPickerTitle => _strings['subjectPickerTitle']!;
  String get subjectPickerAll => _strings['subjectPickerAll']!;
  String get subjectPickerAllDesc => _strings['subjectPickerAllDesc']!;
  String get homeToolsTitle => _strings['homeToolsTitle']!;
  String get toolSmartReview => _strings['toolSmartReview']!;
  String get flashcardsManage => _strings['flashcardsManage']!;
  String get flashcardsCustomTitle => _strings['flashcardsCustomTitle']!;
  String get flashcardsCustomEmpty => _strings['flashcardsCustomEmpty']!;
  String get flashcardsCustomEmptyBody => _strings['flashcardsCustomEmptyBody']!;
  String get flashcardAdd => _strings['flashcardAdd']!;
  String get flashcardEditTitle => _strings['flashcardEditTitle']!;
  String get flashcardFrontLabel => _strings['flashcardFrontLabel']!;
  String get flashcardBackLabel => _strings['flashcardBackLabel']!;
  String get flashcardExplanationLabel => _strings['flashcardExplanationLabel']!;
  String get flashcardFrontRequired => _strings['flashcardFrontRequired']!;
  String get flashcardBackRequired => _strings['flashcardBackRequired']!;
  String get flashcardSaved => _strings['flashcardSaved']!;
  String get flashcardDeleted => _strings['flashcardDeleted']!;
  String get flashcardDeleteTitle => _strings['flashcardDeleteTitle']!;
  String get flashcardDeleteBody => _strings['flashcardDeleteBody']!;
  String get flashcardSourceSubject => _strings['flashcardSourceSubject']!;
  String flashcardStatsLine(Object known, Object unknown) => _strings['flashcardStatsLine']!.replaceAll('{known}', known.toString()).replaceAll('{unknown}', unknown.toString());
  String get flashcardAutoSection => _strings['flashcardAutoSection']!;
  String get settingsJsonTools => _strings['settingsJsonTools']!;
  String get settingsJsonToolsDesc => _strings['settingsJsonToolsDesc']!;
  String get jsonToolsTitle => _strings['jsonToolsTitle']!;
  String get jsonSectionInput => _strings['jsonSectionInput']!;
  String get jsonSectionOutput => _strings['jsonSectionOutput']!;
  String get jsonSectionMaintenance => _strings['jsonSectionMaintenance']!;
  String get jsonHubPasteTitle => _strings['jsonHubPasteTitle']!;
  String get jsonHubPasteSubtitle => _strings['jsonHubPasteSubtitle']!;
  String get jsonHubImportFileTitle => _strings['jsonHubImportFileTitle']!;
  String get jsonHubImportFileSubtitle => _strings['jsonHubImportFileSubtitle']!;
  String get jsonHubCopyTemplateTitle => _strings['jsonHubCopyTemplateTitle']!;
  String get jsonHubCopyTemplateSubtitle => _strings['jsonHubCopyTemplateSubtitle']!;
  String get jsonHubBankContentTitle => _strings['jsonHubBankContentTitle']!;
  String get jsonHubBankContentSubtitle => _strings['jsonHubBankContentSubtitle']!;
  String get jsonHubExportFileTitle => _strings['jsonHubExportFileTitle']!;
  String get jsonHubExportFileSubtitle => _strings['jsonHubExportFileSubtitle']!;
  String get jsonHubDeleteCodesTitle => _strings['jsonHubDeleteCodesTitle']!;
  String get jsonHubDeleteCodesSubtitle => _strings['jsonHubDeleteCodesSubtitle']!;
  String get jsonHubTemplateCopied => _strings['jsonHubTemplateCopied']!;
  String get jsonHubExportFileSaved => _strings['jsonHubExportFileSaved']!;
  String get jsonHubImportFileUnreadable => _strings['jsonHubImportFileUnreadable']!;
  String get jsonHubChooseBank => _strings['jsonHubChooseBank']!;
  String get jsonDeleteTitle => _strings['jsonDeleteTitle']!;
  String get jsonDeleteDesc => _strings['jsonDeleteDesc']!;
  String get jsonDeleteHint => _strings['jsonDeleteHint']!;
  String get jsonDeleteValidate => _strings['jsonDeleteValidate']!;
  String get jsonDeleteConfirm => _strings['jsonDeleteConfirm']!;
  String get jsonDeletePreviewTitle => _strings['jsonDeletePreviewTitle']!;
  String jsonDeleteFound(Object count) => _strings['jsonDeleteFound']!.replaceAll('{count}', count.toString());
  String jsonDeleteUnknown(Object count) => _strings['jsonDeleteUnknown']!.replaceAll('{count}', count.toString());
  String jsonDeleteInvalid(Object count) => _strings['jsonDeleteInvalid']!.replaceAll('{count}', count.toString());
  String jsonDeleteWrong(Object count) => _strings['jsonDeleteWrong']!.replaceAll('{count}', count.toString());
  String get jsonDeleteEmpty => _strings['jsonDeleteEmpty']!;
  String jsonDeleteDone(Object count) => _strings['jsonDeleteDone']!.replaceAll('{count}', count.toString());
  String jsonDeleteConfirmTitle(Object count) => _strings['jsonDeleteConfirmTitle']!.replaceAll('{count}', count.toString());
  String get jsonDeleteConfirmBody => _strings['jsonDeleteConfirmBody']!;
  String get jsonInvalidFormat => _strings['jsonInvalidFormat']!;
  String get jsonDeleteFormatError => _strings['jsonDeleteFormatError']!;
  String get jsonDeleteChooseBank => _strings['jsonDeleteChooseBank']!;
  String get jsonExportTitle => _strings['jsonExportTitle']!;
  String get jsonExportDesc => _strings['jsonExportDesc']!;
  String get jsonExportAction => _strings['jsonExportAction']!;
  String get jsonExportCopied => _strings['jsonExportCopied']!;
  String get jsonImportTitle => _strings['jsonImportTitle']!;
  String get jsonImportDesc => _strings['jsonImportDesc']!;
  String get jsonImportValidate => _strings['jsonImportValidate']!;
  String get jsonImportCommit => _strings['jsonImportCommit']!;
  String get jsonImportPreviewTitle => _strings['jsonImportPreviewTitle']!;
  String jsonImportNewQuestions(Object count) => _strings['jsonImportNewQuestions']!.replaceAll('{count}', count.toString());
  String jsonImportExisting(Object count) => _strings['jsonImportExisting']!.replaceAll('{count}', count.toString());
  String jsonImportConflicts(Object count) => _strings['jsonImportConflicts']!.replaceAll('{count}', count.toString());
  String jsonImportInvalid(Object count) => _strings['jsonImportInvalid']!.replaceAll('{count}', count.toString());
  String jsonImportDone(Object added, Object skipped, Object conflicts) => _strings['jsonImportDone']!.replaceAll('{added}', added.toString()).replaceAll('{skipped}', skipped.toString()).replaceAll('{conflicts}', conflicts.toString());
  String get jsonImportNothing => _strings['jsonImportNothing']!;
  String get settingsRestorePreviewTitle => _strings['settingsRestorePreviewTitle']!;
  String get settingsRestoreMerge => _strings['settingsRestoreMerge']!;
  String settingsRestoreNewRows(Object count) => _strings['settingsRestoreNewRows']!.replaceAll('{count}', count.toString());
  String settingsRestoreExisting(Object count) => _strings['settingsRestoreExisting']!.replaceAll('{count}', count.toString());
  String settingsRestoreConflicts(Object count) => _strings['settingsRestoreConflicts']!.replaceAll('{count}', count.toString());
  String settingsRestoreReport(Object added, Object existing, Object conflicts) => _strings['settingsRestoreReport']!.replaceAll('{added}', added.toString()).replaceAll('{existing}', existing.toString()).replaceAll('{conflicts}', conflicts.toString());
  String settingsRestoreInvalid(Object reason) => _strings['settingsRestoreInvalid']!.replaceAll('{reason}', reason.toString());
  String get settingsRestorePickFile => _strings['settingsRestorePickFile']!;
  String get settingsRestoreFileUnreadable => _strings['settingsRestoreFileUnreadable']!;
  String get examRecentTitle => _strings['examRecentTitle']!;
  String get examNoHistory => _strings['examNoHistory']!;
  String get settingsBackupFileSaved => _strings['settingsBackupFileSaved']!;
  String get aiExplain => _strings['aiExplain']!;
  String get aiGeneratedNotice => _strings['aiGeneratedNotice']!;
  String get aiErrorModelNotFound => _strings['aiErrorModelNotFound']!;
  String get aiErrorPermissionDenied => _strings['aiErrorPermissionDenied']!;
  String get aiErrorUnsupportedModel => _strings['aiErrorUnsupportedModel']!;
  String get aiErrorMalformed => _strings['aiErrorMalformed']!;
  String get aiErrorBlocked => _strings['aiErrorBlocked']!;
  String get aiErrorIncomplete => _strings['aiErrorIncomplete']!;
  String aiErrorInvalidJsonSummary(Object valid, Object invalid) => _strings['aiErrorInvalidJsonSummary']!.replaceAll('{valid}', valid.toString()).replaceAll('{invalid}', invalid.toString());
  String get aiValidateKey => _strings['aiValidateKey']!;
  String get aiTestModel => _strings['aiTestModel']!;
  String get aiKeyValidSuccess => _strings['aiKeyValidSuccess']!;
  String aiKeyValidationFailed(Object reason) => _strings['aiKeyValidationFailed']!.replaceAll('{reason}', reason.toString());
  String get aiModelGenerationSuccess => _strings['aiModelGenerationSuccess']!;
  String aiModelGenerationFailed(Object reason) => _strings['aiModelGenerationFailed']!.replaceAll('{reason}', reason.toString());
  String get aiModelUnsupportedStored => _strings['aiModelUnsupportedStored']!;
  String get aiGenerationTitle => _strings['aiGenerationTitle']!;
  String get aiGenerationIntro => _strings['aiGenerationIntro']!;
  String get aiMaterial => _strings['aiMaterial']!;
  String get aiSelectMaterial => _strings['aiSelectMaterial']!;
  String get aiNewMaterial => _strings['aiNewMaterial']!;
  String get aiNewMaterialHint => _strings['aiNewMaterialHint']!;
  String get aiMaterialTitleRequired => _strings['aiMaterialTitleRequired']!;
  String get aiQuestionType => _strings['aiQuestionType']!;
  String get aiTypeMultipleChoice => _strings['aiTypeMultipleChoice']!;
  String get aiTypeTrueFalse => _strings['aiTypeTrueFalse']!;
  String get aiTypeFillBlank => _strings['aiTypeFillBlank']!;
  String get aiTypeQuestionAnswer => _strings['aiTypeQuestionAnswer']!;
  String get aiTypeTranslation => _strings['aiTypeTranslation']!;
  String get aiTypeDefinitions => _strings['aiTypeDefinitions']!;
  String get aiTypeUnderstanding => _strings['aiTypeUnderstanding']!;
  String get aiQuestionCount => _strings['aiQuestionCount']!;
  String aiCountHint(Object min, Object max) => _strings['aiCountHint']!.replaceAll('{min}', min.toString()).replaceAll('{max}', max.toString());
  String get aiCountInvalid => _strings['aiCountInvalid']!;
  String get aiDifficulty => _strings['aiDifficulty']!;
  String get aiOutputLanguage => _strings['aiOutputLanguage']!;
  String get aiStudySource => _strings['aiStudySource']!;
  String get aiSourcePdf => _strings['aiSourcePdf']!;
  String get aiSourceText => _strings['aiSourceText']!;
  String get aiPickPdf => _strings['aiPickPdf']!;
  String aiPdfLimit(Object mb) => _strings['aiPdfLimit']!.replaceAll('{mb}', mb.toString());
  String get aiPasteContent => _strings['aiPasteContent']!;
  String get aiSourceMissing => _strings['aiSourceMissing']!;
  String get aiSourceTooLarge => _strings['aiSourceTooLarge']!;
  String get aiLectureTitle => _strings['aiLectureTitle']!;
  String get aiLectureTitleHint => _strings['aiLectureTitleHint']!;
  String get aiLectureTitleRequired => _strings['aiLectureTitleRequired']!;
  String get aiTranslationDirection => _strings['aiTranslationDirection']!;
  String get aiSourceLanguage => _strings['aiSourceLanguage']!;
  String get aiTargetLanguage => _strings['aiTargetLanguage']!;
  String get aiSettingsSummary => _strings['aiSettingsSummary']!;
  String get aiStartGeneration => _strings['aiStartGeneration']!;
  String get aiGenerating => _strings['aiGenerating']!;
  String get aiGenerationAlreadyRunning => _strings['aiGenerationAlreadyRunning']!;
  String get aiGenerationResumeTitle => _strings['aiGenerationResumeTitle']!;
  String aiResumeProgress(Object generated, Object requested) => _strings['aiResumeProgress']!.replaceAll('{generated}', generated.toString()).replaceAll('{requested}', requested.toString());
  String get aiResumeButton => _strings['aiResumeButton']!;
  String get aiGenerationMissingKey => _strings['aiGenerationMissingKey']!;
  String get aiGenerationProgressTitle => _strings['aiGenerationProgressTitle']!;
  String get aiGenerationElapsed => _strings['aiGenerationElapsed']!;
  String get aiGenerationRequested => _strings['aiGenerationRequested']!;
  String get aiGenerationGenerated => _strings['aiGenerationGenerated']!;
  String get aiGenerationBatches => _strings['aiGenerationBatches']!;
  String get aiGenerationPages => _strings['aiGenerationPages']!;
  String get aiGenerationPagesCompleted => _strings['aiGenerationPagesCompleted']!;
  String get aiGenerationPagesSkipped => _strings['aiGenerationPagesSkipped']!;
  String get aiGenerationPagesFailed => _strings['aiGenerationPagesFailed']!;
  String get aiGenerationMetricsTitle => _strings['aiGenerationMetricsTitle']!;
  String get aiGenerationTimeToFirstQuestion => _strings['aiGenerationTimeToFirstQuestion']!;
  String get aiGenerationTotalTime => _strings['aiGenerationTotalTime']!;
  String get aiGenerationRequests => _strings['aiGenerationRequests']!;
  String get aiGenerationInputTokens => _strings['aiGenerationInputTokens']!;
  String get aiGenerationOutputTokens => _strings['aiGenerationOutputTokens']!;
  String get aiGenerationThinkingTokens => _strings['aiGenerationThinkingTokens']!;
  String get aiGenerationCachedTokens => _strings['aiGenerationCachedTokens']!;
  String get aiGenerationRejectedReasons => _strings['aiGenerationRejectedReasons']!;
  String get aiGenerationNone => _strings['aiGenerationNone']!;
  String get aiGenerationReasonDuplicate => _strings['aiGenerationReasonDuplicate']!;
  String get aiGenerationReasonInvalid => _strings['aiGenerationReasonInvalid']!;
  String get aiGenerationReasonInsufficient => _strings['aiGenerationReasonInsufficient']!;
  String get aiGenerationReasonMismatch => _strings['aiGenerationReasonMismatch']!;
  String get aiGenerationReasonAmbiguous => _strings['aiGenerationReasonAmbiguous']!;
  String get aiGenerationReasonUnsupported => _strings['aiGenerationReasonUnsupported']!;
  String get aiGenerationReasonVerifierFailure => _strings['aiGenerationReasonVerifierFailure']!;
  String aiGenerationDraftsChecking(Object count) => _strings['aiGenerationDraftsChecking']!.replaceAll('{count}', count.toString());
  String get aiPipelineMode => _strings['aiPipelineMode']!;
  String get aiPipelineAccurate => _strings['aiPipelineAccurate']!;
  String get aiPipelineAccurateDesc => _strings['aiPipelineAccurateDesc']!;
  String get aiPipelineFast => _strings['aiPipelineFast']!;
  String get aiPipelineFastDesc => _strings['aiPipelineFastDesc']!;
  String get aiPipelineBatch => _strings['aiPipelineBatch']!;
  String get aiPipelineBatchDesc => _strings['aiPipelineBatchDesc']!;
  String aiGenerationPipelineMode(Object mode) => _strings['aiGenerationPipelineMode']!.replaceAll('{mode}', mode.toString());
  String get aiGenerationRejectedCount => _strings['aiGenerationRejectedCount']!;
  String get aiExportReviewSample => _strings['aiExportReviewSample']!;
  String get aiExportReviewSampleCopied => _strings['aiExportReviewSampleCopied']!;
  String get aiExportReviewSampleSaved => _strings['aiExportReviewSampleSaved']!;
  String get aiExportReviewSampleFailed => _strings['aiExportReviewSampleFailed']!;
  String aiGenerationModel(Object model) => _strings['aiGenerationModel']!.replaceAll('{model}', model.toString());
  String get aiGenerationDoNotClose => _strings['aiGenerationDoNotClose']!;
  String get aiGenerationFailed => _strings['aiGenerationFailed']!;
  String get aiGenerationRetry => _strings['aiGenerationRetry']!;
  String get aiGenerationCompletedTitle => _strings['aiGenerationCompletedTitle']!;
  String aiGenerationCompletedBody(Object count, Object bank) => _strings['aiGenerationCompletedBody']!.replaceAll('{count}', count.toString()).replaceAll('{bank}', bank.toString());
  String aiGenerationPartialBody(Object generated, Object requested) => _strings['aiGenerationPartialBody']!.replaceAll('{generated}', generated.toString()).replaceAll('{requested}', requested.toString());
  String get aiGenerationOpenBank => _strings['aiGenerationOpenBank']!;
  String aiGenerationDuplicatesRejected(Object count) => _strings['aiGenerationDuplicatesRejected']!.replaceAll('{count}', count.toString());
  String get aiGenerationInvalidResponse => _strings['aiGenerationInvalidResponse']!;
  String get aiGenerationDuplicatesOnly => _strings['aiGenerationDuplicatesOnly']!;
  String get aiGenerationMissingSource => _strings['aiGenerationMissingSource']!;
  String get aiErrorKnowledgeMap => _strings['aiErrorKnowledgeMap']!;
  String get aiGenerationSourceTooLarge => _strings['aiGenerationSourceTooLarge']!;
  String get aiGenerationInterrupted => _strings['aiGenerationInterrupted']!;
  String get aiGenerationMissingTitle => _strings['aiGenerationMissingTitle']!;
  String get aiGenerationMissingBody => _strings['aiGenerationMissingBody']!;
  String get aiStageReceiving => _strings['aiStageReceiving']!;
  String get aiStagePreparing => _strings['aiStagePreparing']!;
  String get aiStageAnalyzing => _strings['aiStageAnalyzing']!;
  String get aiStageIdentifying => _strings['aiStageIdentifying']!;
  String get aiStageGenerating => _strings['aiStageGenerating']!;
  String get aiStageValidating => _strings['aiStageValidating']!;
  String get aiStageSaving => _strings['aiStageSaving']!;
  String get materialsTitle => _strings['materialsTitle']!;
  String materialsCount(Object count) => _strings['materialsCount']!.replaceAll('{count}', count.toString());
  String get materialsSearchHint => _strings['materialsSearchHint']!;
  String get materialsEmptyTitle => _strings['materialsEmptyTitle']!;
  String get materialsEmptyBody => _strings['materialsEmptyBody']!;
  String get materialsCreated => _strings['materialsCreated']!;
  String get materialsRenameTitle => _strings['materialsRenameTitle']!;
  String materialsBankCount(Object count) => _strings['materialsBankCount']!.replaceAll('{count}', count.toString());
  String materialsTypeSummary(Object count) => _strings['materialsTypeSummary']!.replaceAll('{count}', count.toString());
  String get materialsBanksTitle => _strings['materialsBanksTitle']!;
  String get materialsNoBanksTitle => _strings['materialsNoBanksTitle']!;
  String get materialsNoBanksBody => _strings['materialsNoBanksBody']!;
  String get materialsTypeBankExists => _strings['materialsTypeBankExists']!;
  String get aiTypeFlashcards => _strings['aiTypeFlashcards']!;
  String get workspaceSourceTitle => _strings['workspaceSourceTitle']!;
  String get workspaceSourceText => _strings['workspaceSourceText']!;
  String get workspaceAddPdf => _strings['workspaceAddPdf']!;
  String get workspaceAddText => _strings['workspaceAddText']!;
  String get workspaceNoSource => _strings['workspaceNoSource']!;
  String get workspaceSourceSaved => _strings['workspaceSourceSaved']!;
  String get workspaceAssistantTitle => _strings['workspaceAssistantTitle']!;
  String get workspaceAssistantBody => _strings['workspaceAssistantBody']!;
  String get workspaceQuestionBanks => _strings['workspaceQuestionBanks']!;
  String get workspaceFlashcardCollections => _strings['workspaceFlashcardCollections']!;
  String get workspaceNoFlashcards => _strings['workspaceNoFlashcards']!;
  String get workspaceNewCollection => _strings['workspaceNewCollection']!;
  String get workspaceReviewTools => _strings['workspaceReviewTools']!;
  String get workspaceReviewBody => _strings['workspaceReviewBody']!;
  String get workspaceOpenBanks => _strings['workspaceOpenBanks']!;
  String get workspaceExport => _strings['workspaceExport']!;
  String get workspaceExportCopied => _strings['workspaceExportCopied']!;
  String get workspaceTabOverview => _strings['workspaceTabOverview']!;
  String get workspaceTabSources => _strings['workspaceTabSources']!;
  String get workspaceTabTools => _strings['workspaceTabTools']!;
  String get workspaceTabGroups => _strings['workspaceTabGroups']!;
  String get workspaceTabAssistant => _strings['workspaceTabAssistant']!;
  String get workspaceTabProgress => _strings['workspaceTabProgress']!;
  String get workspaceToolSubtitle => _strings['workspaceToolSubtitle']!;
  String workspaceContextLine(Object material, Object source) => _strings['workspaceContextLine']!.replaceAll('{material}', material.toString()).replaceAll('{source}', source.toString());
  String get workspaceSourceTextType => _strings['workspaceSourceTextType']!;
  String get workspaceSourcePdfType => _strings['workspaceSourcePdfType']!;
  String get workspaceAssistantWhat => _strings['workspaceAssistantWhat']!;
  String get workspaceAssistantGenerateQuestions => _strings['workspaceAssistantGenerateQuestions']!;
  String get workspaceAssistantGenerateFlashcards => _strings['workspaceAssistantGenerateFlashcards']!;
  String get answerPracticeTitle => _strings['answerPracticeTitle']!;
  String get answerAddQuestion => _strings['answerAddQuestion']!;
  String get answerEditQuestion => _strings['answerEditQuestion']!;
  String get answerEmptyTitle => _strings['answerEmptyTitle']!;
  String get answerEmptyBody => _strings['answerEmptyBody']!;
  String get answerDeleteTitle => _strings['answerDeleteTitle']!;
  String get answerDeleteBody => _strings['answerDeleteBody']!;
  String get answerQuestionLabel => _strings['answerQuestionLabel']!;
  String get answerCorrectLabel => _strings['answerCorrectLabel']!;
  String get answerAcceptedLabel => _strings['answerAcceptedLabel']!;
  String get answerExplanationLabel => _strings['answerExplanationLabel']!;
  String get answerRequiredError => _strings['answerRequiredError']!;
  String get answerTypeHint => _strings['answerTypeHint']!;
  String get answerCheck => _strings['answerCheck']!;
  String get answerShow => _strings['answerShow']!;
  String answerAcceptedPrefix(Object answers) => _strings['answerAcceptedPrefix']!.replaceAll('{answers}', answers.toString());
  String answerSessionDone(Object correct, Object total) => _strings['answerSessionDone']!.replaceAll('{correct}', correct.toString()).replaceAll('{total}', total.toString());
  String get keySetupTitle => _strings['keySetupTitle']!;
  String get keySetupHint => _strings['keySetupHint']!;
  String get keySetupStepsTitle => _strings['keySetupStepsTitle']!;
  String get keySetupStepsBody => _strings['keySetupStepsBody']!;
  String get keySetupOpenStudio => _strings['keySetupOpenStudio']!;
  String get keySetupKeyLabel => _strings['keySetupKeyLabel']!;
  String get keySetupPaste => _strings['keySetupPaste']!;
  String get keySetupSave => _strings['keySetupSave']!;
  String get keySetupRequired => _strings['keySetupRequired']!;
  String get keySetupUrlError => _strings['keySetupUrlError']!;
  String get v2GenerateQuestions => _strings['v2GenerateQuestions']!;
  String get v2HomeStartTitle => _strings['v2HomeStartTitle']!;
  String get v2HomeStartBody => _strings['v2HomeStartBody']!;
  String get v2HomeLastWorked => _strings['v2HomeLastWorked']!;
  String get v2HomeIncomplete => _strings['v2HomeIncomplete']!;
  String v2BankIncomplete(Object made, Object target) => _strings['v2BankIncomplete']!.replaceAll('{made}', made.toString()).replaceAll('{target}', target.toString());
  String v2BankUntested(Object count) => _strings['v2BankUntested']!.replaceAll('{count}', count.toString());
  String v2BankMastery(Object percent) => _strings['v2BankMastery']!.replaceAll('{percent}', percent.toString());
  String v2SubjectsCount(Object count) => _strings['v2SubjectsCount']!.replaceAll('{count}', count.toString());
  String v2BanksStored(Object count) => _strings['v2BanksStored']!.replaceAll('{count}', count.toString());
  String v2SubjectTileInfo(Object banks, Object sources) => _strings['v2SubjectTileInfo']!.replaceAll('{banks}', banks.toString()).replaceAll('{sources}', sources.toString());
  String v2SubjectInfoSource(Object sources) => _strings['v2SubjectInfoSource']!.replaceAll('{sources}', sources.toString());
  String get v2NewSubject => _strings['v2NewSubject']!;
  String get v2NewSubjectTitle => _strings['v2NewSubjectTitle']!;
  String v2StepOf(Object step, Object total) => _strings['v2StepOf']!.replaceAll('{step}', step.toString()).replaceAll('{total}', total.toString());
  String get v2SubjectNameHint => _strings['v2SubjectNameHint']!;
  String get v2Next => _strings['v2Next']!;
  String get v2SourcesTitle => _strings['v2SourcesTitle']!;
  String get v2SourcesHint => _strings['v2SourcesHint']!;
  String get v2ImportSource => _strings['v2ImportSource']!;
  String get v2ImportSourceSubtitle => _strings['v2ImportSourceSubtitle']!;
  String get v2AddSource => _strings['v2AddSource']!;
  String get v2NoSources => _strings['v2NoSources']!;
  String get v2SourceTextTitle => _strings['v2SourceTextTitle']!;
  String get v2SourceTitleLabel => _strings['v2SourceTitleLabel']!;
  String get v2SourceTextLabel => _strings['v2SourceTextLabel']!;
  String get v2SourceTextHint => _strings['v2SourceTextHint']!;
  String get v2SourceContentRequired => _strings['v2SourceContentRequired']!;
  String get v2SourcePdfOnlyOne => _strings['v2SourcePdfOnlyOne']!;
  String get v2SourceFileMissing => _strings['v2SourceFileMissing']!;
  String get v2WhatGenerate => _strings['v2WhatGenerate']!;
  String get v2GenerateAction => _strings['v2GenerateAction']!;
  String get v2ChooseSubject => _strings['v2ChooseSubject']!;
  String get v2BankName => _strings['v2BankName']!;
  String get v2BankNameRequired => _strings['v2BankNameRequired']!;
  String get v2Count => _strings['v2Count']!;
  String get v2Difficulty => _strings['v2Difficulty']!;
  String get v2Easy => _strings['v2Easy']!;
  String get v2Medium => _strings['v2Medium']!;
  String get v2Hard => _strings['v2Hard']!;
  String get v2StartGeneration => _strings['v2StartGeneration']!;
  String v2SelectedSources(Object count) => _strings['v2SelectedSources']!.replaceAll('{count}', count.toString());
  String get v2SubjectQuestions => _strings['v2SubjectQuestions']!;
  String v2KindBankCount(Object count) => _strings['v2KindBankCount']!.replaceAll('{count}', count.toString());
  String get v2OtherOptions => _strings['v2OtherOptions']!;
  String get v2SubjectStats => _strings['v2SubjectStats']!;
  String get v2OpenWorkspace => _strings['v2OpenWorkspace']!;
  String get v2NoBankYet => _strings['v2NoBankYet']!;
  String get v2CreateFirstBank => _strings['v2CreateFirstBank']!;
  String get v2CreateNew => _strings['v2CreateNew']!;
  String get v2StatsSubjectAccuracy => _strings['v2StatsSubjectAccuracy']!;
  String get v2StatsCorrect => _strings['v2StatsCorrect']!;
  String get v2StatsWrong => _strings['v2StatsWrong']!;
  String get v2StatsSaved => _strings['v2StatsSaved']!;
  String get v2GenerationTitle => _strings['v2GenerationTitle']!;
  String get v2GenerationCompleteTitle => _strings['v2GenerationCompleteTitle']!;
  String get v2Stop => _strings['v2Stop']!;
  String get v2Resume => _strings['v2Resume']!;
  String get v2Done => _strings['v2Done']!;
  String v2GenerationBatchLog(Object count, Object generated, Object requested) => _strings['v2GenerationBatchLog']!.replaceAll('{count}', count.toString()).replaceAll('{generated}', generated.toString()).replaceAll('{requested}', requested.toString());
  String v2GenerationProgressOf(Object generated, Object target) => _strings['v2GenerationProgressOf']!.replaceAll('{generated}', generated.toString()).replaceAll('{target}', target.toString());
  String get aiGenerationStop => _strings['aiGenerationStop']!;
  String get aiGenerationStoppedTitle => _strings['aiGenerationStoppedTitle']!;
  String get aiGenerationStoppedBody => _strings['aiGenerationStoppedBody']!;
  String get aiGenerationStopping => _strings['aiGenerationStopping']!;
  String get aiGenerationPausedStatus => _strings['aiGenerationPausedStatus']!;
  String get keySetupKeyHint => _strings['keySetupKeyHint']!;
  String get keySetupSaved => _strings['keySetupSaved']!;
  String get homeContinueLearning => _strings['homeContinueLearning']!;
  String get homeNoBankTitle => _strings['homeNoBankTitle']!;
  String get homeNoBankBody => _strings['homeNoBankBody']!;
  String get homeUnfinishedTitle => _strings['homeUnfinishedTitle']!;
  String homeUnfinishedBody(Object generated, Object requested) => _strings['homeUnfinishedBody']!.replaceAll('{generated}', generated.toString()).replaceAll('{requested}', requested.toString());
  String get homeResume => _strings['homeResume']!;
  String get homeNewMaterial => _strings['homeNewMaterial']!;
  String get homeManageMaterials => _strings['homeManageMaterials']!;
  String get homeLibrarySummary => _strings['homeLibrarySummary']!;
  String materialLastActivity(Object time) => _strings['materialLastActivity']!.replaceAll('{time}', time.toString());
  String get materialEmptyHint => _strings['materialEmptyHint']!;
  String get materialEmptyAction => _strings['materialEmptyAction']!;
  String get materialDeleteTitle => _strings['materialDeleteTitle']!;
  String materialDeleteBody(Object name) => _strings['materialDeleteBody']!.replaceAll('{name}', name.toString());
  String get materialDeleted => _strings['materialDeleted']!;
  String get materialMenu => _strings['materialMenu']!;
  String get materialActivityTitle => _strings['materialActivityTitle']!;
  String materialActivityLine(Object sources, Object banks, Object questions) => _strings['materialActivityLine']!.replaceAll('{sources}', sources.toString()).replaceAll('{banks}', banks.toString()).replaceAll('{questions}', questions.toString());
  String get v2TypeMultipleChoiceDesc => _strings['v2TypeMultipleChoiceDesc']!;
  String get v2TypeTrueFalseDesc => _strings['v2TypeTrueFalseDesc']!;
  String get v2TypeFillBlankDesc => _strings['v2TypeFillBlankDesc']!;
  String get v2TypeQuestionAnswerDesc => _strings['v2TypeQuestionAnswerDesc']!;
  String get v2TypeTranslationDesc => _strings['v2TypeTranslationDesc']!;
  String get v2TypeDefinitionsDesc => _strings['v2TypeDefinitionsDesc']!;
  String get v2TypeUnderstandingDesc => _strings['v2TypeUnderstandingDesc']!;
  String v2TypeBankSummary(Object banks, Object questions) => _strings['v2TypeBankSummary']!.replaceAll('{banks}', banks.toString()).replaceAll('{questions}', questions.toString());
  String get v2OtherLearningTools => _strings['v2OtherLearningTools']!;
  String get v2FlashcardsDesc => _strings['v2FlashcardsDesc']!;
  String get v2WeakTopicsGood => _strings['v2WeakTopicsGood']!;
  String get v2PracticeWeakTopic => _strings['v2PracticeWeakTopic']!;
  String get sourceRenameTitle => _strings['sourceRenameTitle']!;
  String get sourceNameLabel => _strings['sourceNameLabel']!;
  String get sourceUpdated => _strings['sourceUpdated']!;
  String get sourceReplace => _strings['sourceReplace']!;
  String get sourceReplaceTitle => _strings['sourceReplaceTitle']!;
  String sourceReplaceBody(Object name) => _strings['sourceReplaceBody']!.replaceAll('{name}', name.toString());
  String get sourceDeleteTitle => _strings['sourceDeleteTitle']!;
  String sourceDeleteBody(Object name) => _strings['sourceDeleteBody']!.replaceAll('{name}', name.toString());
  String get sourceDeleted => _strings['sourceDeleted']!;
  String get sourcePreview => _strings['sourcePreview']!;
  String get sourceReady => _strings['sourceReady']!;
  String get sourceMissing => _strings['sourceMissing']!;
  String get sourceTextReady => _strings['sourceTextReady']!;
  String sourceChars(Object count) => _strings['sourceChars']!.replaceAll('{count}', count.toString());
  String sourceSizeKb(Object kb) => _strings['sourceSizeKb']!.replaceAll('{kb}', kb.toString());
  String sourceUpdatedAt(Object time) => _strings['sourceUpdatedAt']!.replaceAll('{time}', time.toString());
  String get sourceSelect => _strings['sourceSelect']!;
  String get sourceChange => _strings['sourceChange']!;
  String get sourcePdfDirect => _strings['sourcePdfDirect']!;
  String get sourceOptions => _strings['sourceOptions']!;
  String get sourcePreviewEmpty => _strings['sourcePreviewEmpty']!;
  String get sourceReplaceTextTitle => _strings['sourceReplaceTextTitle']!;
  String setupReuseExisting(Object name) => _strings['setupReuseExisting']!.replaceAll('{name}', name.toString());
  String get setupSourceSection => _strings['setupSourceSection']!;
  String progressCurrentStage(Object stage) => _strings['progressCurrentStage']!.replaceAll('{stage}', stage.toString());
  String progressCurrentSource(Object source) => _strings['progressCurrentSource']!.replaceAll('{source}', source.toString());
  String progressSourceSection(Object current, Object total) => _strings['progressSourceSection']!.replaceAll('{current}', current.toString()).replaceAll('{total}', total.toString());
  String get progressCancel => _strings['progressCancel']!;
  String get progressCancelTitle => _strings['progressCancelTitle']!;
  String get progressCancelBody => _strings['progressCancelBody']!;
  String get progressCancelKeep => _strings['progressCancelKeep']!;
  String get progressSaved => _strings['progressSaved']!;
  String get progressDuplicates => _strings['progressDuplicates']!;
  String get statsOverallSummary => _strings['statsOverallSummary']!;
  String get statsCompletedQuestions => _strings['statsCompletedQuestions']!;
  String get statsPerformanceBySubject => _strings['statsPerformanceBySubject']!;
  String get statsPerformanceByType => _strings['statsPerformanceByType']!;
  String get statsTrends => _strings['statsTrends']!;
  String get statsStudyHistory => _strings['statsStudyHistory']!;
  String get statsNoHistory => _strings['statsNoHistory']!;
  String get statsNoPerformanceData => _strings['statsNoPerformanceData']!;
  String statsAttemptsLine(Object correct, Object wrong) => _strings['statsAttemptsLine']!.replaceAll('{correct}', correct.toString()).replaceAll('{wrong}', wrong.toString());
  String statsQuestionsAnswered(Object answered, Object total) => _strings['statsQuestionsAnswered']!.replaceAll('{answered}', answered.toString()).replaceAll('{total}', total.toString());
  String get statsTrendImproving => _strings['statsTrendImproving']!;
  String get statsTrendStable => _strings['statsTrendStable']!;
  String get statsTrendNeedsWork => _strings['statsTrendNeedsWork']!;
  String statsRecentAttempts(Object attempts, Object accuracy) => _strings['statsRecentAttempts']!.replaceAll('{attempts}', attempts.toString()).replaceAll('{accuracy}', accuracy.toString());
  String statsExamMeta(Object total, Object duration) => _strings['statsExamMeta']!.replaceAll('{total}', total.toString()).replaceAll('{duration}', duration.toString());
  String statsMinutes(Object minutes) => _strings['statsMinutes']!.replaceAll('{minutes}', minutes.toString());
  String get statsScopeAllMaterials => _strings['statsScopeAllMaterials']!;
  String get statsScopeLabel => _strings['statsScopeLabel']!;
  String get bankNeedsAttention => _strings['bankNeedsAttention']!;
  String get commonCreate => _strings['commonCreate']!;
  String get homeStudyToolsSubtitle => _strings['homeStudyToolsSubtitle']!;
  String get homeUnfinishedBanks => _strings['homeUnfinishedBanks']!;
  String get homeLastActivity => _strings['homeLastActivity']!;
  String get toolFlashcardsDesc => _strings['toolFlashcardsDesc']!;
  String get toolErrorsDesc => _strings['toolErrorsDesc']!;
  String get toolNotesDesc => _strings['toolNotesDesc']!;
  String get toolBookmarksDesc => _strings['toolBookmarksDesc']!;
  String get toolTrueFalseDesc => _strings['toolTrueFalseDesc']!;
  String get toolTermsDesc => _strings['toolTermsDesc']!;
  String get toolExamDesc => _strings['toolExamDesc']!;
  String get toolSmartReviewDesc => _strings['toolSmartReviewDesc']!;
  String get aiShowKey => _strings['aiShowKey']!;
  String get aiHideKey => _strings['aiHideKey']!;
  String get homeStudyToolsEntry => _strings['homeStudyToolsEntry']!;
  String get homeMistakesEntry => _strings['homeMistakesEntry']!;
  String get homeDailyReviewEntry => _strings['homeDailyReviewEntry']!;
  String get homeDailyReviewSubtitle => _strings['homeDailyReviewSubtitle']!;
  String get homeMistakesSubtitle => _strings['homeMistakesSubtitle']!;
  String get homeProgressSubtitle => _strings['homeProgressSubtitle']!;
  String get generateQuestionsTitle => _strings['generateQuestionsTitle']!;
  String get generateQuestionsIntro => _strings['generateQuestionsIntro']!;
  String get generateAiTitle => _strings['generateAiTitle']!;
  String get generateAiSubtitle => _strings['generateAiSubtitle']!;
  String get generateManualTitle => _strings['generateManualTitle']!;
  String get generateManualSubtitle => _strings['generateManualSubtitle']!;
  String get manualJsonTitle => _strings['manualJsonTitle']!;
  String get manualJsonTypeTitle => _strings['manualJsonTypeTitle']!;
  String get manualJsonTypeIntro => _strings['manualJsonTypeIntro']!;
  String get manualJsonPromptTitle => _strings['manualJsonPromptTitle']!;
  String get manualJsonJsonTitle => _strings['manualJsonJsonTitle']!;
  String get manualJsonSelectSubject => _strings['manualJsonSelectSubject']!;
  String get manualJsonSubjectRequired => _strings['manualJsonSubjectRequired']!;
  String get manualJsonNoSubjects => _strings['manualJsonNoSubjects']!;
  String get manualJsonOpenBank => _strings['manualJsonOpenBank']!;
  String get v2CreateQuestions => _strings['v2CreateQuestions']!;
  String get kindBanksAddTooltip => _strings['kindBanksAddTooltip']!;
  String get subjectQuestionTypesTitle => _strings['subjectQuestionTypesTitle']!;
  String get setupOutputSameSource => _strings['setupOutputSameSource']!;
  String get setupOutputSameSourceHint => _strings['setupOutputSameSourceHint']!;
  String get mistakesNotebookTitle => _strings['mistakesNotebookTitle']!;
  String get mistakesNotebookIntro => _strings['mistakesNotebookIntro']!;
  String get mistakesEmptyTitle => _strings['mistakesEmptyTitle']!;
  String get mistakesEmptyBody => _strings['mistakesEmptyBody']!;
  String mistakesSubjectSummary(Object banks, Object mistakes) => _strings['mistakesSubjectSummary']!.replaceAll('{banks}', banks.toString()).replaceAll('{mistakes}', mistakes.toString());
  String get mistakesSubjectBanksTitle => _strings['mistakesSubjectBanksTitle']!;
  String mistakesMistakePercent(Object percent) => _strings['mistakesMistakePercent']!.replaceAll('{percent}', percent.toString());
  String mistakesUnreviewedCount(Object count) => _strings['mistakesUnreviewedCount']!.replaceAll('{count}', count.toString());
  String get mistakesReviewAction => _strings['mistakesReviewAction']!;
  String get mistakesBankEmpty => _strings['mistakesBankEmpty']!;
  String get dailyReviewTitle => _strings['dailyReviewTitle']!;
  String get dailyReviewIntro => _strings['dailyReviewIntro']!;
  String dailyReviewSummary(Object count) => _strings['dailyReviewSummary']!.replaceAll('{count}', count.toString());
  String dailyReviewWrongCount(Object count) => _strings['dailyReviewWrongCount']!.replaceAll('{count}', count.toString());
  String get bankSectionStudy => _strings['bankSectionStudy']!;
  String get bankSectionReview => _strings['bankSectionReview']!;
  String get bankSectionContent => _strings['bankSectionContent']!;
  String get bankSectionManage => _strings['bankSectionManage']!;
  String get statsQuestionsAnsweredToday => _strings['statsQuestionsAnsweredToday']!;
  String get statsTodayCorrect => _strings['statsTodayCorrect']!;
  String get statsTodayIncorrect => _strings['statsTodayIncorrect']!;
  String get statsStudyTimeNotTracked => _strings['statsStudyTimeNotTracked']!;
  String get statsCompletedExams => _strings['statsCompletedExams']!;
  String workspaceSourceCount(Object count) => _strings['workspaceSourceCount']!.replaceAll('{count}', count.toString());
  String get homeUnfinishedWorkTitle => _strings['homeUnfinishedWorkTitle']!;
  String homeUnfinishedWorkSummary(Object banks, Object operations) => _strings['homeUnfinishedWorkSummary']!.replaceAll('{banks}', banks.toString()).replaceAll('{operations}', operations.toString());
  String get unfinishedWorkTitle => _strings['unfinishedWorkTitle']!;
  String get unfinishedWorkGenerations => _strings['unfinishedWorkGenerations']!;
  String get unfinishedWorkBanks => _strings['unfinishedWorkBanks']!;
  String get unfinishedWorkEmptyTitle => _strings['unfinishedWorkEmptyTitle']!;
  String get unfinishedWorkEmptyBody => _strings['unfinishedWorkEmptyBody']!;
  String get manualJsonOnlyMultipleChoice => _strings['manualJsonOnlyMultipleChoice']!;
  String get manualJsonDestinationTypeMismatch => _strings['manualJsonDestinationTypeMismatch']!;
  String get promptLibraryTitle => _strings['promptLibraryTitle']!;
  String get promptLibraryHint => _strings['promptLibraryHint']!;
  String promptCopiedType(Object type) => _strings['promptCopiedType']!.replaceAll('{type}', type.toString());
  String get aiGenerationContinue => _strings['aiGenerationContinue']!;
  String get aiGenerationCancel => _strings['aiGenerationCancel']!;
  String get aiGenerationCancelling => _strings['aiGenerationCancelling']!;
  String get aiGenerationCancelledTitle => _strings['aiGenerationCancelledTitle']!;
  String get aiGenerationCancelledBody => _strings['aiGenerationCancelledBody']!;
  String get aiGenerationCancelledStatus => _strings['aiGenerationCancelledStatus']!;
  String aiGenerationResumeBank(Object generated) => _strings['aiGenerationResumeBank']!.replaceAll('{generated}', generated.toString());
  String get aiGenerationResumeBankBody => _strings['aiGenerationResumeBankBody']!;
  String get bankSectionStudyTools => _strings['bankSectionStudyTools']!;
  String get workspaceImportQuestions => _strings['workspaceImportQuestions']!;
  String get workspaceImportQuestionsSubtitle => _strings['workspaceImportQuestionsSubtitle']!;
  String get workspaceExportSaved => _strings['workspaceExportSaved']!;
  String get workspaceExportCopiedFallback => _strings['workspaceExportCopiedFallback']!;
  String get workspaceExportFailed => _strings['workspaceExportFailed']!;
  String get workspaceExportCancelled => _strings['workspaceExportCancelled']!;
  String get materialImportTitle => _strings['materialImportTitle']!;
  String get materialImportIntro => _strings['materialImportIntro']!;
  String get materialImportChooseMaterial => _strings['materialImportChooseMaterial']!;
  String get materialImportNoMaterials => _strings['materialImportNoMaterials']!;
  String get materialImportAiTitle => _strings['materialImportAiTitle']!;
  String get materialImportAiSubtitle => _strings['materialImportAiSubtitle']!;
  String get materialImportManualTitle => _strings['materialImportManualTitle']!;
  String get materialImportManualSubtitle => _strings['materialImportManualSubtitle']!;
  String get materialImportOpenWorkspace => _strings['materialImportOpenWorkspace']!;
  String get materialImportAddSource => _strings['materialImportAddSource']!;
  String get materialAiTitle => _strings['materialAiTitle']!;
  String get materialAiSourceLabel => _strings['materialAiSourceLabel']!;
  String get materialAiNoSource => _strings['materialAiNoSource']!;
  String get materialAiQuestionType => _strings['materialAiQuestionType']!;
  String get materialAiStart => _strings['materialAiStart']!;
  String materialAiRunning(Object current, Object total) => _strings['materialAiRunning']!.replaceAll('{current}', current.toString()).replaceAll('{total}', total.toString());
  String get materialAiPagesTitle => _strings['materialAiPagesTitle']!;
  String materialAiPageCompleted(Object page, Object count) => _strings['materialAiPageCompleted']!.replaceAll('{page}', page.toString()).replaceAll('{count}', count.toString());
  String materialAiPageSkipped(Object page, Object reason) => _strings['materialAiPageSkipped']!.replaceAll('{page}', page.toString()).replaceAll('{reason}', reason.toString());
  String materialAiPageFailed(Object page, Object reason) => _strings['materialAiPageFailed']!.replaceAll('{page}', page.toString()).replaceAll('{reason}', reason.toString());
  String get materialAiQuestionsTitle => _strings['materialAiQuestionsTitle']!;
  String get materialAiUncertain => _strings['materialAiUncertain']!;
  String materialAiSourceQuote(Object quote) => _strings['materialAiSourceQuote']!.replaceAll('{quote}', quote.toString());
  String materialAiSourcePage(Object page) => _strings['materialAiSourcePage']!.replaceAll('{page}', page.toString());
  String materialAiReviewNote(Object reason) => _strings['materialAiReviewNote']!.replaceAll('{reason}', reason.toString());
  String get materialAiUncertainDefault => _strings['materialAiUncertainDefault']!;
  String get materialAiSaveTitle => _strings['materialAiSaveTitle']!;
  String get materialAiBankName => _strings['materialAiBankName']!;
  String get materialAiBankNameRequired => _strings['materialAiBankNameRequired']!;
  String get materialAiDestination => _strings['materialAiDestination']!;
  String get materialAiCreateBank => _strings['materialAiCreateBank']!;
  String get materialAiSave => _strings['materialAiSave']!;
  String materialAiSaved(Object count) => _strings['materialAiSaved']!.replaceAll('{count}', count.toString());
  String get materialAiNoQuestions => _strings['materialAiNoQuestions']!;
  String get materialAiFailed => _strings['materialAiFailed']!;
  String get materialAiMissingKey => _strings['materialAiMissingKey']!;
  String materialAiExtractionIssue(Object issue) => _strings['materialAiExtractionIssue']!.replaceAll('{issue}', issue.toString());
  String materialAiIncompleteWarning(Object failed) => _strings['materialAiIncompleteWarning']!.replaceAll('{failed}', failed.toString());
  String get questionsExport => _strings['questionsExport']!;
  String get questionsExportSaved => _strings['questionsExportSaved']!;
  String get questionsExportCopied => _strings['questionsExportCopied']!;
  String get questionsExportFailed => _strings['questionsExportFailed']!;
  String get questionsExportCancelled => _strings['questionsExportCancelled']!;
  String get sourceViewText => _strings['sourceViewText']!;
  String get sourceExtractText => _strings['sourceExtractText']!;
  String sourceExtractionRunning(Object done, Object total) => _strings['sourceExtractionRunning']!.replaceAll('{done}', done.toString()).replaceAll('{total}', total.toString());
  String get sourceExtractionPending => _strings['sourceExtractionPending']!;
  String sourceExtractionFailed(Object code) => _strings['sourceExtractionFailed']!.replaceAll('{code}', code.toString());
  String get sourceExtractionReady => _strings['sourceExtractionReady']!;
  String get sourcePdfFallback => _strings['sourcePdfFallback']!;
  String get aiThinkingLevel => _strings['aiThinkingLevel']!;
  String get aiThinkingLevelDesc => _strings['aiThinkingLevelDesc']!;
  String get aiThinkingLevelAuto => _strings['aiThinkingLevelAuto']!;
  String get aiThinkingLevelMinimal => _strings['aiThinkingLevelMinimal']!;
  String get aiThinkingLevelLow => _strings['aiThinkingLevelLow']!;
  String get aiThinkingLevelMedium => _strings['aiThinkingLevelMedium']!;
  String get aiThinkingLevelHigh => _strings['aiThinkingLevelHigh']!;
  String get aiErrorDailyQuota => _strings['aiErrorDailyQuota']!;
  String get aiErrorMinuteQuota => _strings['aiErrorMinuteQuota']!;
  String get materialAiStop => _strings['materialAiStop']!;
  String get materialAiStopped => _strings['materialAiStopped']!;
  String get materialAiTypeLocked => _strings['materialAiTypeLocked']!;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.supportedLocales
          .any((Locale l) => l.languageCode == locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

const Map<String, String> _en = <String, String>{
  'appName': 'Khiarati',
  'appTagline': 'Smart review, offline.',
  'onboardingSkip': 'Skip',
  'onboardingNext': 'Next',
  'onboardingStart': 'Get started',
  'onboardingTitle1': 'Welcome to Khiarati',
  'onboardingBody1': 'Turn AI-generated questions into question banks and smart review sessions that work entirely offline.',
  'onboardingTitle2': 'Study smarter',
  'onboardingBody2': 'Khiarati tracks every answer, hides what you have mastered, and brings your mistakes back first.',
  'onboardingTitle3': 'Organize and progress',
  'onboardingBody3': 'Question banks, study groups and clear statistics, with your data kept on your device.',
  'onboardingBuiltBy': 'Built by {name}',
  'commonOk': 'OK',
  'commonCancel': 'Cancel',
  'commonDelete': 'Delete',
  'commonSave': 'Save',
  'commonClose': 'Close',
  'commonDone': 'Done',
  'commonRetry': 'Retry',
  'commonSearch': 'Search',
  'commonBack': 'Back',
  'commonConfirm': 'Confirm',
  'commonLoading': 'Loading…',
  'commonError': 'Something went wrong',
  'commonPercent': '{value}%',
  'commonAvailable': 'Available: {count}',
  'navHome': 'Home',
  'navBanks': 'Subjects',
  'navStatistics': 'Statistics',
  'navSettings': 'Settings',
  'homeWelcomeBack': 'Welcome back',
  'homeGreeting': 'Keep your learning streak going.',
  'homeTotalQuestions': 'Questions',
  'homeTotalBanks': 'Subjects',
  'homeMastered': 'Mastered',
  'homeRemaining': 'Remaining',
  'homeOverallProgress': 'Overall progress',
  'homeRecentBanks': 'Your subjects',
  'homeQuickStudy': 'Start studying',
  'homeImportQuestions': 'Import questions',
  'homeViewStatistics': 'View statistics',
  'homeEmptyTitle': 'Your library is empty',
  'homeEmptyBody': 'Import a Khiarati JSON payload to add your first question bank.',
  'homeNoRecent': 'No recent activity yet',
  'homeSeeAll': 'See all',
  'homeContinue': 'Continue',
  'homeWelcomeSubtitle': 'Welcome back, let\'s pick up where you left off',
  'homeContinueStudy': 'Continue studying',
  'homeTodaySection': 'Today',
  'homeDailyReview': 'Daily review',
  'homeDueCount': '{count} questions due',
  'homeErrorNotebookSubtitle': 'Review your past mistakes',
  'homeAiGenerateSubtitle': 'Create questions from your sources',
  'homeImportSubtitle': 'Paste JSON or import from a file',
  'homeMySubjectsSection': 'My subjects',
  'homeRecentBanksSection': 'Your recent banks',
  'modeTitle': 'Choose a study mode',
  'modeSmartRetry': 'Smart Retry',
  'modeSmartRetryDesc': 'Mistakes first, then new, then not yet mastered',
  'modeFullReview': 'Full Review',
  'modeFullReviewDesc': 'Every question, including mastered ones',
  'modeWrongOnly': 'Wrong Answers Only',
  'modeWrongOnlyDesc': 'Questions you have missed at least once',
  'modeAllQuestions': 'All Questions',
  'modeAllQuestionsDesc': 'Every question, sequential or random',
  'modeMastered': 'Mastered',
  'modeMasteredDesc': 'Only questions you have mastered',
  'modeNeedsPractice': 'Needs practice',
  'modeNeedsPracticeDesc': 'Missed or never attempted; questions you always answer correctly are hidden',
  'modeEmpty': 'No questions match this mode yet',
  'modeEmptyHint': 'Try another mode or import more questions.',
  'banksTitle': 'Subjects',
  'banksSearchHint': 'Search subjects',
  'banksSort': 'Sort',
  'banksSortRecent': 'Recent',
  'banksSortName': 'Name',
  'banksSortProgress': 'Progress',
  'banksCreate': 'New subject',
  'banksCreateTitle': 'New subject',
  'banksNameLabel': 'Subject name',
  'banksDescriptionLabel': 'Description (optional)',
  'banksNameRequired': 'Enter a subject name',
  'banksDeleteTitle': 'Delete subject?',
  'banksDeleteBody': '“{name}” and all of its chapters, lectures, questions and learning history will be permanently deleted. Other subjects are not affected.',
  'banksDeleted': 'Subject deleted',
  'banksRenameTitle': 'Rename subject',
  'banksRenamed': 'Subject renamed',
  'banksEmptyTitle': 'No subjects yet',
  'banksEmptyBody': 'Import questions or create an empty subject to get started.',
  'banksStatsLine': '{mastered} of {total} mastered',
  'banksQuestionCount': '{count} questions',
  'banksRename': 'Rename',
  'banksDelete': 'Delete',
  'banksNoResults': 'No subjects match your search',
  'banksCreated': 'Subject created',
  'quizQuestionOf': 'Question {current} of {total}',
  'quizSubmit': 'Check answer',
  'quizNext': 'Next question',
  'quizFinish': 'Finish',
  'quizCorrect': 'Correct',
  'quizIncorrect': 'Not quite',
  'quizCorrectAnswer': 'Correct answer: {answer}',
  'quizExplanation': 'Explanation',
  'quizExitTitle': 'Leave this session?',
  'quizExitBody': 'Your answers so far are saved. You can continue this bank later.',
  'quizExit': 'Leave',
  'quizContinue': 'Keep studying',
  'quizSelectAnswer': 'Select an answer',
  'quizResultsTitle': 'Session complete',
  'quizScore': '{correct} of {total} correct',
  'quizAccuracy': 'Accuracy',
  'quizMasteredNow': 'Mastered now',
  'quizStillLearning': 'Still learning',
  'quizRetryWrong': 'Retry missed questions',
  'quizDone': 'Done',
  'quizAnswered': '{answered} answered',
  'importTitle': 'Import questions',
  'importIntro': 'Paste the JSON your AI tool produced. KQ2 is the default format; legacy KHIARATI_MCQ_V1 payloads are still accepted.',
  'promptTitle': 'AI prompt library',
  'promptIntro': 'Choose the question type you want, then copy its complete prompt into any AI assistant along with your study material. KQ2 is the manual-import format for multiple-choice questions.',
  'promptTypeEnglishTerminology': 'English Terminology Extraction',
  'promptJsonOutputTitle': 'JSON output contract',
  'promptJsonOutputIntro': 'The selected content type uses this JSON structure:',
  'promptCopy': 'Copy prompt',
  'promptCopied': 'Prompt copied to clipboard',
  'promptOpenDesc': 'The complete specialized prompt to paste into any AI assistant.',
  'promptNote': 'The prompt works with any AI assistant that can read your material and return JSON. The imported JSON uses the compact KQ2 format.',
  'importHint': 'Paste JSON here',
  'importPaste': 'Paste from clipboard',
  'importClear': 'Clear',
  'importValidate': 'Validate',
  'importImport': 'Import',
  'importPreviewTitle': 'Preview',
  'importValidating': 'Validating…',
  'importImporting': 'Importing…',
  'importPasteEmpty': 'Paste some JSON first',
  'importSuccessTitle': 'Import complete',
  'importSuccessBody': 'Imported into “{title}”: {inserted} added, {updated} updated, {skipped} unchanged.',
  'importErrorTitle': 'Import report',
  'importSummary': '{valid} valid · {invalid} invalid · {duplicates} duplicates',
  'importOverviewTitle': 'Overview',
  'importBankTitle': 'Bank',
  'importLanguage': 'Language',
  'importQuestionsDetected': 'Questions detected',
  'importValidQuestions': 'Valid questions',
  'importInvalidQuestions': 'Invalid questions',
  'importDuplicateQuestions': 'Duplicate ids',
  'importTopics': 'Topics',
  'importNoTopics': 'No topics',
  'importIssuePayload': 'Payload',
  'importIssueQuestion': 'Question {index}',
  'importIssueEmptyInput': 'Nothing to import.',
  'importIssueSyntax': 'The JSON is not valid.',
  'importIssueNotAnObject': 'The JSON must be an object.',
  'importIssueFormatId': 'The format must be KQ2 (or legacy KHIARATI_MCQ_V1); found “{detail}”.',
  'importIssueUnsupportedLanguage': 'Unsupported language “{language}”. Use ar, en, or mixed.',
  'importIssueInvalidField': 'Field “{field}” has an invalid type.',
  'importIssueMissingTitle': 'A bank title is required.',
  'importIssueNoQuestions': 'At least one question is required.',
  'importIssueQuestionNotObject': 'This question is not an object.',
  'importIssueMissingQuestionId': 'A stable question id is required.',
  'importIssueMissingQuestionText': 'The question text is empty.',
  'importIssueTooFewOptions': 'At least two answer choices are required.',
  'importIssueEmptyOption': 'An answer choice is empty.',
  'importIssueBadCorrectIndex': 'The correct answer index is missing or out of range.',
  'importIssueBadDifficulty': 'Unknown difficulty “{detail}”; imported as unspecified.',
  'importIssueDuplicateId': 'Duplicate question id “{detail}”.',
  'importIssueLimitExceeded': 'Import limit exceeded: {detail}.',
  'importCannotImport': 'Fix the errors above before importing.',
  'importWarningTitle': 'Warnings',
  'importDestinationTitle': 'Import destination',
  'importDestinationBank': 'Question bank only',
  'importDestinationNewBank': 'New question bank',
  'importDestinationGroup': 'Study group',
  'importDestinationBankHint': 'The questions are added to the bank. Nothing is assigned to a group.',
  'importDestinationNewBankHint': 'A new bank is created with the name below; edit it before importing.',
  'importDestinationGroupHint': 'Imported questions are linked to the group automatically.',
  'importChooseGroup': 'Choose a study group',
  'importNoGroups': 'No study groups yet. Create one inside a bank first, then import into it.',
  'importGroupRequired': 'Choose a study group before importing.',
  'importGroupOption': '{bank} — {group}',
  'importPreviewGroup': 'Study group',
  'importPreviewNewQuestions': 'New questions',
  'importPreviewExistingQuestions': 'Existing questions',
  'importPreviewToLink': 'To add to the group',
  'importPreviewExistingToLink': 'Existing questions to add to the group',
  'importPreviewAlreadyInGroup': 'Already in the group',
  'importPreviewChooseGroup': 'Choose a group to see how many questions will be linked.',
  'importSuccessGroupBody': 'Imported into “{title}” and linked to the group “{group}”: {inserted} new, {updated} updated, {skipped} unchanged.',
  'importReportProcessed': 'Questions processed',
  'importReportNew': 'New questions added',
  'importReportUpdated': 'Existing questions updated',
  'importReportUnchanged': 'Existing questions unchanged',
  'importReportLinked': 'Linked to the group',
  'importReportExistingLinked': 'Existing questions linked',
  'importReportAlreadyInGroup': 'Already in the group',
  'importReportInvalid': 'Rejected (invalid)',
  'importReportFailed': 'Failed operations',
  'importOpenGroup': 'Open the group',
  'importFailedBody': 'Nothing was imported. Your questions and progress are unchanged.',
  'statsTitle': 'Statistics',
  'statsTotalQuestions': 'Questions',
  'statsMastered': 'Mastered',
  'statsUnmastered': 'Unmastered',
  'statsUnanswered': 'Unanswered',
  'statsRemaining': 'Remaining',
  'statsTotalAttempts': 'Attempts',
  'statsCorrect': 'Correct',
  'statsIncorrect': 'Incorrect',
  'statsAccuracy': 'Accuracy',
  'statsMasteryRate': 'Mastery',
  'statsPerBank': 'Progress by subject',
  'statsRecentActivity': 'Last 7 days',
  'statsMostWrong': 'Need more practice',
  'statsWeakLine': '{incorrect} wrong · {total} attempts',
  'statsEmptyTitle': 'No statistics yet',
  'statsEmptyBody': 'Study a bank and your progress will appear here.',
  'statsNoWeak': 'No weak questions yet — nice work.',
  'statsEmptyBankHint': 'Import questions to get started.',
  'statsAttemptsShort': '{count} attempts',
  'statsBankLine': '{mastered}/{total} mastered',
  'statsToday': 'Today',
  'statsDayLine': '{correct}/{attempts} correct',
  'settingsTitle': 'Settings',
  'settingsAppearance': 'Appearance',
  'settingsLanguage': 'Language',
  'settingsLanguageSystem': 'System',
  'settingsLanguageArabic': 'العربية',
  'settingsLanguageEnglish': 'English',
  'settingsTheme': 'Theme',
  'settingsThemeSystem': 'System',
  'settingsThemeLight': 'Light',
  'settingsThemeDark': 'Dark',
  'settingsLearning': 'Learning',
  'settingsMasteryThreshold': 'Mastery threshold',
  'settingsMasteryThresholdDesc': 'Consecutive correct answers needed to master a question.',
  'settingsThresholdValue': '{count} in a row',
  'settingsDefaultMode': 'Default study mode',
  'settingsOrder': 'Question order',
  'settingsOrderSequential': 'Sequential',
  'settingsOrderRandom': 'Random',
  'settingsTools': 'Tools',
  'settingsData': 'Data',
  'settingsBackup': 'Back up data',
  'settingsBackupDesc': 'Saves a full JSON backup file (clipboard fallback if saving is unavailable).',
  'settingsBackupCopied': 'Backup copied to clipboard',
  'settingsRestore': 'Restore data',
  'settingsRestoreDesc': 'Restore from a backup file or pasted JSON. Existing data is merged safely without overwriting conflicts.',
  'settingsRestoreTitle': 'Restore backup',
  'settingsRestoreHint': 'Paste backup JSON here or choose a backup file above',
  'settingsRestoreApply': 'Restore',
  'settingsRestoreWarn': 'Restore is additive and safe: identical records are skipped and conflicting records are never overwritten.',
  'settingsRestoreSuccess': 'Backup restored',
  'settingsRestoreFailed': 'Could not restore: {reason}',
  'settingsReset': 'Reset all data',
  'settingsResetTitle': 'Delete everything?',
  'settingsResetBody': 'All banks, questions, learning history and settings will be deleted. This cannot be undone.',
  'settingsResetConfirm': 'Delete everything',
  'settingsResetDone': 'All data deleted',
  'settingsAbout': 'About',
  'settingsDeveloper': 'Developer',
  'settingsIntro': 'App introduction',
  'settingsIntroDesc': 'Watch the welcome tour again.',
  'settingsVersion': 'Version',
  'settingsProtocol': 'Import protocol',
  'settingsDangerZone': 'Danger zone',
  'settingsGeneral': 'General',
  'browseTitle': 'Browse questions',
  'browseEntry': 'Browse all questions',
  'browseSearchHint': 'Search questions',
  'browseNoResults': 'No questions match your search',
  'browseCorrect': 'Correct answer',
  'browseYourAnswer': 'Your last answer',
  'browseNotAttempted': 'Not attempted',
  'browseAttempts': '{count} attempts',
  'browseStatusMastered': 'Mastered',
  'browseStatusLearning': 'In progress',
  'browseQuestionNumber': 'Question {index}',
  'quizReviewAnswers': 'Review your answers',
  'quizYourAnswer': 'Your answer',
  'importInsertExample': 'Insert example',
  'groupSectionTitle': 'Study Groups',
  'groupSectionSubtitle': 'Focus on part of this bank.',
  'groupRemoveNote': 'Removing a question from a group does not delete it from the bank.',
  'groupNew': 'New group',
  'groupCreateTitle': 'Create study group',
  'groupEditTitle': 'Edit study group',
  'groupNameLabel': 'Group name',
  'groupNameRequired': 'Enter a group name',
  'groupDescriptionLabel': 'Description (optional)',
  'groupColorLabel': 'Color',
  'groupIconLabel': 'Icon',
  'groupSave': 'Save',
  'groupCreated': 'Group created',
  'groupSaved': 'Group updated',
  'groupDeleteTitle': 'Delete group?',
  'groupDeleteBody': '“{name}” will be deleted. Its questions stay in the bank and in any other group.',
  'groupDeleted': 'Group deleted',
  'groupEdit': 'Edit',
  'groupDelete': 'Delete',
  'groupMoveUp': 'Move up',
  'groupMoveDown': 'Move down',
  'groupEmptyTitle': 'No study groups yet',
  'groupEmptyBody': 'Create a group to study part of this bank on its own.',
  'groupStart': 'Study group',
  'groupBrowseGroup': 'Browse this group',
  'groupQuestions': '{count} questions',
  'groupAttemptedShort': '{count} attempted',
  'groupMasteredShort': '{count} mastered',
  'groupMastery': 'Mastery',
  'groupLastStudied': 'Last studied {when}',
  'groupNotStudied': 'Not studied yet',
  'groupSessions': '{count} sessions',
  'groupStatsTitle': 'Group progress',
  'groupStatUnattempted': 'Unattempted',
  'groupStatInProgress': 'In progress',
  'groupStatMastered': 'Mastered',
  'groupQuestionsTitle': 'Questions in this group',
  'groupQuestionsEmpty': 'No questions in this group yet.',
  'groupAddQuestions': 'Add questions',
  'groupRemoveQuestion': 'Remove from group',
  'groupQuestionRemoved': 'Question removed from group',
  'groupQuestionsAdded': 'Questions added',
  'groupMoveTo': 'Move to another group',
  'groupMoveNoOther': 'There is no other group to move to.',
  'groupMoved': 'Question moved',
  'pickerAddTitle': 'Add questions',
  'pickerAlreadyIn': 'Already in group',
  'pickerSelected': '{count} selected',
  'pickerAdd': 'Add',
  'pickerSkip': 'Skip',
  'pickerSelectAll': 'Select all',
  'pickerClearSelection': 'Clear',
  'pickerNoQuestions': 'No questions to add',
  'timeJustNow': 'Just now',
  'timeMinutesAgo': '{count} min ago',
  'timeHoursAgo': '{count} h ago',
  'timeDaysAgo': '{count} d ago',
  'difficultyEasy': 'Easy',
  'difficultyMedium': 'Medium',
  'difficultyHard': 'Hard',
  'errorDatabase': 'Could not open the local database.',
  'errorUnexpected': 'Something went wrong. Please try again.',
  'splashLoading': 'Loading your library…',
  'progressCompletedMastery': 'Completed mastery',
  'progressInitialMastery': 'Initial mastery',
  'settingsProtocolDesc': 'KQ2 (legacy KHIARATI_MCQ_V1 is still supported)',
  'promptFullPromptTitle': 'Complete prompt',
  'promptFormatTitle': 'KQ2 JSON format',
  'promptFormatIntro': 'Every generated bank uses these abbreviated keys:',
  'promptFieldF': 'Format identifier: KQ2',
  'promptFieldN': 'Question bank name',
  'promptFieldL': 'Language: ar or en',
  'promptFieldQ': 'Questions array',
  'promptFieldI': 'Unique question ID',
  'promptFieldT': 'Question text',
  'promptFieldO': 'Answer options',
  'promptFieldA': 'Exact correct answer',
  'promptFieldE': 'Educational explanation',
  'promptExampleTitle': 'Small valid example',
  'importBankNameLabel': 'Bank name',
  'importBankNameRequired': 'Enter a bank name',
  'importDuplicateBankWarning': 'A bank named “{name}” already exists.',
  'importDuplicateBankTitle': 'Bank already exists',
  'importDuplicateBankBody': 'A bank named “{name}” already exists. Import into it to avoid creating a duplicate?',
  'importDuplicateBankUseExisting': 'Import into existing',
  'importDuplicateBankCreateAnyway': 'Create new anyway',
  'importQuestionsPreview': 'Questions to import',
  'importIssueBadCorrectAnswer': 'The correct answer must exactly match one of the answer choices.',
  'importIssueMissingExplanation': 'Every question must include an explanation.',
  'importIssueDuplicateOption': 'Duplicate answer choice “{detail}”.',
  'subjectsCount': '{count} subjects',
  'subjectChaptersLectures': '{chapters} chapters, {lectures} lectures',
  'subjectChaptersCount': '{count} chapters',
  'chaptersTitle': 'Chapters',
  'chapterAdd': 'Add chapter',
  'chapterNewTitle': 'New chapter',
  'chapterEditTitle': 'Edit chapter',
  'chapterTitleLabel': 'Chapter title',
  'chapterTitleRequired': 'Enter a chapter title',
  'chapterEdit': 'Rename chapter',
  'chapterDelete': 'Delete chapter',
  'chapterDeleteTitle': 'Delete chapter?',
  'chapterDeleteBody': '“{name}” and its lectures will be deleted. Questions stay in the subject and keep their progress.',
  'chapterDeleted': 'Chapter deleted',
  'chapterSaved': 'Chapter saved',
  'chapterDefault': 'General',
  'chapterNoChapters': 'No chapters yet. Add a chapter to organize this subject into lectures.',
  'lectureAdd': 'Add lecture',
  'lectureNewTitle': 'New lecture',
  'lectureEditTitle': 'Edit lecture',
  'lectureTitleLabel': 'Lecture title',
  'lectureTitleRequired': 'Enter a lecture title',
  'lectureEdit': 'Rename lecture',
  'lectureDelete': 'Delete lecture',
  'lectureDeleteTitle': 'Delete lecture?',
  'lectureDeleteBody': '“{name}” will be deleted. Its questions stay in the subject and keep their progress.',
  'lectureDeleted': 'Lecture deleted',
  'lectureSaved': 'Lecture saved',
  'lectureMeta': '{questions} questions, {terms} terms',
  'lectureMetaQuestions': '{questions} questions',
  'lectureNoLectures': 'No lectures in this chapter yet.',
  'lectureManageQuestions': 'Manage questions',
  'lectureQuestionsTitle': 'Questions in this lecture',
  'lectureQuestionsEmpty': 'No questions assigned to this lecture yet.',
  'lectureAddQuestions': 'Add questions',
  'lectureQuestionsAssigned': 'Questions assigned',
  'lectureQuestionsRemoved': 'Question removed from lecture',
  'lectureUnassignedCount': '{count} questions not in a lecture',
  'lectureAddFromPdf': 'Add lecture from PDF',
  'lectureStudyEmpty': 'This lecture has no questions yet.',
  'toolFlashcards': 'Flashcards',
  'toolErrors': 'Error notebook',
  'toolNotes': 'My notes',
  'toolTrueFalse': 'True / False',
  'toolTerms': 'Terminology',
  'toolExam': 'Timed exam',
  'toolBookmarks': 'Bookmarks',
  'flashcardsTitle': 'Flashcards',
  'flashcardsOf': 'Card {current} of {total}',
  'flashcardsFlip': 'Flip card',
  'flashcardsShowFront': 'Show front',
  'flashcardsAnswer': 'Answer',
  'flashcardsRemembered': 'I knew it',
  'flashcardsForgot': 'I didn\'t know',
  'flashcardsDoneTitle': 'Cards complete',
  'flashcardsDoneBody': '{known} known, {unknown} to review',
  'flashcardsRestart': 'Practice again',
  'flashcardsEmpty': 'No questions to practice.',
  'errorsTitle': 'Error notebook',
  'errorsSubtitle': '{count} questions need review',
  'errorsMissedTimes': 'Missed {count} times',
  'errorsReviewAll': 'Review my mistakes',
  'errorsEmptyTitle': 'No mistakes yet',
  'errorsEmptyBody': 'Questions you answer incorrectly will appear here.',
  'notesTitle': 'My notes',
  'notesNew': 'New note',
  'notesNewTitle': 'New note',
  'notesEditTitle': 'Edit note',
  'notesTitleLabel': 'Title',
  'notesBodyLabel': 'Note',
  'notesTitleRequired': 'Enter a note title',
  'notesSaved': 'Note saved',
  'notesDeleted': 'Note deleted',
  'notesDeleteTitle': 'Delete note?',
  'notesDeleteBody': '“{name}” will be deleted.',
  'notesEmptyTitle': 'No notes yet',
  'notesEmptyBody': 'Write a note to remember important rules and ideas.',
  'bookmarksTitle': 'Bookmarks',
  'bookmarksSubtitle': '{count} saved questions',
  'bookmarksEmptyTitle': 'No bookmarks yet',
  'bookmarksEmptyBody': 'Tap the bookmark on any question to keep it here.',
  'bookmarksStudy': 'Study bookmarks',
  'bookmarkAdd': 'Bookmark question',
  'bookmarkRemove': 'Remove bookmark',
  'bookmarkSaved': 'Bookmark added',
  'bookmarkRemoved': 'Bookmark removed',
  'tfTitle': 'True / False',
  'tfOf': 'Question {current} of {total}',
  'tfTrue': 'True',
  'tfFalse': 'False',
  'tfProposedAnswer': 'Proposed answer: {answer}',
  'tfCorrectFeedback': 'Correct judgment',
  'tfIncorrectFeedback': 'Wrong judgment',
  'tfNext': 'Next',
  'tfFinish': 'Finish',
  'tfDoneTitle': 'True / False complete',
  'tfScore': '{correct} of {total} correct judgments',
  'tfEmpty': 'No questions to practice.',
  'tfRestart': 'Practice again',
  'examTitle': 'Timed exam',
  'examQuestionOf': 'Question {current} of {total}',
  'examTimeRemaining': 'Time remaining',
  'examNext': 'Next',
  'examPrevious': 'Previous',
  'examFinish': 'Finish exam',
  'examSubmitRemaining': 'Submit — {count} unanswered',
  'examFinishTitle': 'Finish exam?',
  'examFinishBody': 'You answered {answered} of {total} questions. Unanswered questions count as wrong.',
  'examFinishConfirm': 'Finish',
  'examSetupTitle': 'Timed exam',
  'examSetupQuestions': 'Number of questions',
  'examSetupDuration': 'Duration',
  'examSetupAll': 'All',
  'examMinutes': '{count} min',
  'examStart': 'Start exam',
  'examNoQuestions': 'No questions available for an exam.',
  'examResultsTitle': 'Your result',
  'examResultsSubtitle': '{correct} of {total} correct answers',
  'examByTopic': 'By topic',
  'examReviewWrong': 'Review wrong answers',
  'examStrong': 'Strong',
  'examGood': 'Good',
  'examNeedsReview': 'Needs review',
  'examDone': 'Done',
  'examUnanswered': '{count} unanswered',
  'termsTitle': 'Terminology',
  'termsPractice': 'Practice terminology',
  'termNew': 'New term',
  'termNewTitle': 'New term',
  'termEditTitle': 'Edit term',
  'termArLabel': 'Arabic term',
  'termEnLabel': 'English term',
  'termNoteLabel': 'Note (optional)',
  'termRequired': 'Enter the term in both languages',
  'termSaved': 'Term saved',
  'termDeleted': 'Term deleted',
  'termDeleteTitle': 'Delete term?',
  'termDeleteBody': '“{name}” will be deleted.',
  'termsEmptyTitle': 'No terminology yet',
  'termsEmptyBody': 'Add English/Arabic terms to practise writing them.',
  'termsCount': '{count} terms',
  'termsPracticeTitle': 'Terminology writing',
  'termsPracticeSubtitle': 'Write in {language} — {current} of {total}',
  'termsLanguageEnglish': 'English',
  'termsLanguageArabic': 'Arabic',
  'termsYourAnswer': 'Your answer',
  'termsCheck': 'Check spelling',
  'termsCorrectSpelling': 'Correct spelling',
  'termsWrongPositions': 'Check the letters: {letters}',
  'termsCorrect': 'Correct spelling!',
  'termsNextTerm': 'Next term',
  'termsFinish': 'Finish',
  'termsCompleteTitle': 'Terminology practice complete',
  'termsScore': '{correct} of {total} correct',
  'termsRestart': 'Practice again',
  'termsEmptyPractice': 'No terms to practise.',
  'termsSwitchDirection': 'Switch writing language',
  'homeReadinessLabel': 'Exam readiness {percent}',
  'homeTodayReview': 'Today\'s review',
  'homeDueQuestions': '{count} questions waiting for you',
  'homeDueWrong': '{count} of them you missed before',
  'homeStartReview': 'Start review',
  'homeNoDueTitle': 'Nothing due right now',
  'homeNoDueBody': 'All caught up! Review any subject or add new questions.',
  'homeReadinessTitle': 'Exam readiness',
  'homeAllSubjects': 'All subjects',
  'homeWeakTopics': 'Weak topics',
  'progressTitle': 'Your progress',
  'progressLast7': 'Last 7 days',
  'progressMasteryTitle': 'Mastery',
  'progressMasterySubtitle': 'Mastered questions',
  'progressWeakTopicsEmpty': 'No weak topics yet — keep going.',
  'progressWeakTopicMeta': '{wrong} wrong attempts',
  'progressMoreStats': 'More statistics',
  'progressReviewTopic': 'Practice this topic',
  'aiSection': 'AI assistant',
  'aiProvider': 'AI provider',
  'aiProviderGemini': 'Gemini',
  'aiProviderDesc': 'Used to generate questions from PDF lectures.',
  'aiApiKey': 'API key',
  'aiApiKeyNotSet': 'Not set',
  'aiApiKeyDesc': 'Stored securely on this device only.',
  'aiApiKeyHint': 'Paste your API key',
  'aiApiKeyRequired': 'Enter an API key',
  'aiApiKeySaved': 'API key saved securely',
  'aiApiKeyRemoved': 'API key removed',
  'aiChangeKey': 'Change key',
  'aiRemoveKey': 'Remove key',
  'aiProviderSettingsTitle': 'Provider settings',
  'aiModelLabel': 'Model',
  'aiModelRequired': 'Enter a model name',
  'aiProviderSaved': 'Provider updated',
  'aiTestConnection': 'Test connection',
  'aiTesting': 'Testing…',
  'aiTestSuccess': 'Connection succeeded',
  'aiTestFailed': 'Connection failed: {reason}',
  'aiErrorMissingKey': 'Add an API key first.',
  'aiErrorInvalidKey': 'The API key was rejected.',
  'aiErrorQuota': 'The provider quota or rate limit was reached.',
  'aiErrorNetwork': 'Could not reach the provider. Check your connection.',
  'aiErrorServer': 'The provider returned a server error.',
  'aiErrorEmpty': 'The provider returned an empty response.',
  'aiErrorRequest': 'The provider rejected the request.',
  'aiErrorInvalidJson': 'The response was not a valid KQ2 question bank.',
  'uploadTitle': 'New lecture',
  'uploadSubtitle': 'Generate questions from a PDF file',
  'uploadPickPdf': 'Choose the lecture PDF',
  'uploadChangePdf': 'Change PDF',
  'uploadNoPdf': 'No file selected',
  'uploadQuestionCount': 'Number of questions',
  'uploadDifficulty': 'Difficulty',
  'uploadLectureTitle': 'Lecture title',
  'uploadLectureTitleRequired': 'Enter a lecture title',
  'uploadChapter': 'Chapter',
  'uploadChapterDefault': 'General',
  'uploadGenerate': 'Generate questions',
  'uploadGenerating': 'Generating questions…',
  'uploadReadingPdf': 'Reading PDF…',
  'uploadNeedsKeyTitle': 'AI key required',
  'uploadNeedsKeyBody': 'Add your Gemini API key in Settings first.',
  'uploadOpenSettings': 'Open settings',
  'uploadPdfMissing': 'Choose a PDF file first.',
  'uploadPickFailed': 'Could not read the selected file.',
  'uploadPdfTooLarge': 'The PDF is too large (maximum 10 MB).',
  'uploadGenerationFailed': 'Question generation failed: {reason}',
  'reviewTitle': 'Review before saving',
  'reviewLectureSubtitle': 'From lecture: {name}',
  'reviewProviderLine': '{provider} · {count} questions, {difficulty} difficulty',
  'reviewQuestionOf': 'Question {current} of {total}',
  'reviewAccept': 'Accept question',
  'reviewSave': 'Save questions',
  'reviewEdit': 'Edit',
  'reviewDelete': 'Delete',
  'reviewEditTitle': 'Edit question',
  'reviewQuestionTextLabel': 'Question text',
  'reviewOptionLabel': 'Option {index}',
  'reviewCorrectLabel': 'Correct answer',
  'reviewExplanationLabel': 'Explanation',
  'reviewTextRequired': 'Enter the question text',
  'reviewOptionsRequired': 'All options must be filled',
  'reviewExplanationRequired': 'Enter an explanation',
  'reviewNoQuestionsTitle': 'No questions left',
  'reviewNoQuestionsBody': 'Go back and generate questions again.',
  'reviewSaved': 'Lecture saved with {count} questions',
  'reviewSaveFailed': 'Could not save the lecture.',
  'reviewCorrectTag': 'Correct answer',
  'tfManagerTitle': 'True / False questions',
  'tfNew': 'New True / False question',
  'tfEditTitle': 'Edit True / False question',
  'tfStatementLabel': 'Statement',
  'tfStatementRequired': 'Enter the statement',
  'tfCorrectAnswerLabel': 'Correct answer',
  'tfSaved': 'Question saved',
  'tfDeleted': 'Question deleted',
  'tfDeleteTitle': 'Delete question?',
  'tfDeleteBody': 'The question will be hidden from practice; its history is kept.',
  'tfEmptyTitle': 'No True / False questions yet',
  'tfEmptyBody': 'Create a statement with a true or false answer and an explanation.',
  'tfStart': 'Start practice',
  'tfManage': 'Manage questions',
  'tfAdd': 'Add question',
  'tfSourceSubject': 'Choose subject',
  'toolsTitle': 'Study tools',
  'subjectPickerTitle': 'Choose a subject',
  'subjectPickerAll': 'All subjects',
  'subjectPickerAllDesc': 'Combine content from every subject; each item keeps its source subject.',
  'homeToolsTitle': 'Study tools',
  'toolSmartReview': 'Smart review',
  'flashcardsManage': 'Manage cards',
  'flashcardsCustomTitle': 'My flashcards',
  'flashcardsCustomEmpty': 'No custom flashcards yet.',
  'flashcardsCustomEmptyBody': 'Create your own front/back cards; they appear in practice with your progress.',
  'flashcardAdd': 'New flashcard',
  'flashcardEditTitle': 'Edit flashcard',
  'flashcardFrontLabel': 'Front (question/prompt)',
  'flashcardBackLabel': 'Back (answer)',
  'flashcardExplanationLabel': 'Explanation (optional)',
  'flashcardFrontRequired': 'Enter the front side',
  'flashcardBackRequired': 'Enter the back side',
  'flashcardSaved': 'Flashcard saved',
  'flashcardDeleted': 'Flashcard deleted',
  'flashcardDeleteTitle': 'Delete flashcard?',
  'flashcardDeleteBody': 'The card and its review progress will be deleted.',
  'flashcardSourceSubject': 'Choose subject',
  'flashcardStatsLine': '{known} known · {unknown} to review',
  'flashcardAutoSection': 'From your questions',
  'settingsJsonTools': 'JSON & data management',
  'settingsJsonToolsDesc': 'Delete questions by JSON, export/import a subject, and restore backups.',
  'jsonToolsTitle': 'Data & JSON',
  'jsonSectionInput': 'Content input',
  'jsonSectionOutput': 'Content output',
  'jsonSectionMaintenance': 'Maintenance',
  'jsonHubPasteTitle': 'Paste JSON',
  'jsonHubPasteSubtitle': 'Validate and preview before saving',
  'jsonHubImportFileTitle': 'Import file',
  'jsonHubImportFileSubtitle': 'Add without replacing existing content',
  'jsonHubCopyTemplateTitle': 'Copy empty template',
  'jsonHubCopyTemplateSubtitle': 'Fields and structure only',
  'jsonHubBankContentTitle': 'Copy all bank content',
  'jsonHubBankContentSubtitle': 'All questions as JSON',
  'jsonHubExportFileTitle': 'Export file',
  'jsonHubExportFileSubtitle': 'Save the bank as a JSON file',
  'jsonHubDeleteCodesTitle': 'Delete by codes',
  'jsonHubDeleteCodesSubtitle': 'Preview then confirm',
  'jsonHubTemplateCopied': 'Template copied to clipboard',
  'jsonHubExportFileSaved': 'File saved',
  'jsonHubImportFileUnreadable': 'Could not read the selected file.',
  'jsonHubChooseBank': 'Choose a subject',
  'jsonDeleteTitle': 'Delete questions by JSON',
  'jsonDeleteDesc': 'Paste an exact identifier list for one subject. Questions are hidden without deleting their history.',
  'jsonDeleteHint': '{"format":"KHIARATI_DELETE_V1","questionIds":["1","2"]}',
  'jsonDeleteValidate': 'Preview deletion',
  'jsonDeleteConfirm': 'Delete selected questions',
  'jsonDeletePreviewTitle': 'Deletion preview',
  'jsonDeleteFound': 'Matched questions: {count}',
  'jsonDeleteUnknown': 'Unknown identifiers: {count}',
  'jsonDeleteInvalid': 'Invalid entries: {count}',
  'jsonDeleteWrong': 'Identifiers outside the selected subject: {count}',
  'jsonDeleteEmpty': 'No valid questions to delete.',
  'jsonDeleteDone': 'Deleted {count} questions (history preserved)',
  'jsonDeleteConfirmTitle': 'Delete {count} questions?',
  'jsonDeleteConfirmBody': 'The questions will be hidden from study and lists. Attempts, statistics and history are preserved.',
  'jsonInvalidFormat': 'The JSON format is not valid.',
  'jsonDeleteFormatError': 'Format must be KHIARATI_DELETE_V1 with a questionIds list.',
  'jsonDeleteChooseBank': 'Choose a subject first.',
  'jsonExportTitle': 'Export a subject as JSON',
  'jsonExportDesc': 'Creates a portable KHIARATI_BANK_V1 document that can be re-imported.',
  'jsonExportAction': 'Export subject',
  'jsonExportCopied': 'Subject JSON copied to clipboard',
  'jsonImportTitle': 'Import a subject JSON',
  'jsonImportDesc': 'Paste a KHIARATI_BANK_V1 export to preview and merge it safely.',
  'jsonImportValidate': 'Preview import',
  'jsonImportCommit': 'Merge imported subject',
  'jsonImportPreviewTitle': 'Import preview',
  'jsonImportNewQuestions': 'New questions: {count}',
  'jsonImportExisting': 'Identical existing questions: {count}',
  'jsonImportConflicts': 'Conflicting identifiers (skipped): {count}',
  'jsonImportInvalid': 'Invalid entries: {count}',
  'jsonImportDone': 'Imported: {added} added, {skipped} skipped, {conflicts} conflicts',
  'jsonImportNothing': 'Nothing new to import.',
  'settingsRestorePreviewTitle': 'Restore preview',
  'settingsRestoreMerge': 'Restore (merge safely)',
  'settingsRestoreNewRows': 'New records: {count}',
  'settingsRestoreExisting': 'Existing identical records: {count}',
  'settingsRestoreConflicts': 'Conflicting records (skipped): {count}',
  'settingsRestoreReport': 'Restored {added} new records; skipped {existing} identical and {conflicts} conflicts.',
  'settingsRestoreInvalid': 'The backup is not valid: {reason}',
  'settingsRestorePickFile': 'Choose backup file',
  'settingsRestoreFileUnreadable': 'Could not read the selected file.',
  'examRecentTitle': 'Recent exams',
  'examNoHistory': 'No previous exams yet.',
  'settingsBackupFileSaved': 'Backup file saved',
  'aiExplain': 'Explain with AI',
  'aiGeneratedNotice': 'Generated by AI — verify against your source material.',
  'aiErrorModelNotFound': 'The selected model is not available for this API key or project.',
  'aiErrorPermissionDenied': 'Permission denied: the Generative Language API may not be enabled for this project, or the key is restricted.',
  'aiErrorUnsupportedModel': 'The selected model is not supported by this app. Choose a verified model in Settings.',
  'aiErrorMalformed': 'The provider returned a malformed response.',
  'aiErrorBlocked': 'The request or response was blocked by the provider safety filters.',
  'aiErrorIncomplete': 'The model response was cut off before completion.',
  'aiErrorInvalidJsonSummary': 'The response was not a valid KQ2 question bank ({valid} valid, {invalid} invalid).',
  'aiValidateKey': 'Validate API key',
  'aiTestModel': 'Test model generation',
  'aiKeyValidSuccess': 'API key is valid.',
  'aiKeyValidationFailed': 'API key validation failed: {reason}',
  'aiModelGenerationSuccess': 'The selected model generated a valid response.',
  'aiModelGenerationFailed': 'Model generation test failed: {reason}',
  'aiModelUnsupportedStored': 'The stored model is not supported. Choose a verified model.',
  'aiGenerationTitle': 'AI question generation',
  'aiGenerationIntro': 'Choose a material, one question type, a custom count, difficulty and output language. The app creates or reuses the single-type bank under the material automatically.',
  'aiMaterial': 'Study material',
  'aiSelectMaterial': 'Select a material',
  'aiNewMaterial': 'New material',
  'aiNewMaterialHint': 'Create a material to get started',
  'aiMaterialTitleRequired': 'Enter a material name',
  'aiQuestionType': 'Question type',
  'aiTypeMultipleChoice': 'Multiple Choice',
  'aiTypeTrueFalse': 'True or False',
  'aiTypeFillBlank': 'Fill in the Blanks',
  'aiTypeQuestionAnswer': 'Question and Answer',
  'aiTypeTranslation': 'English Terminology Extraction',
  'aiTypeDefinitions': 'Definitions and Terminology',
  'aiTypeUnderstanding': 'Understanding and Analysis',
  'aiQuestionCount': 'Question count',
  'aiCountHint': 'Enter any number from {min} to {max}; large requests are generated in batches.',
  'aiCountInvalid': 'Enter a valid question count',
  'aiDifficulty': 'Difficulty',
  'aiOutputLanguage': 'Output language',
  'aiStudySource': 'Study content',
  'aiSourcePdf': 'PDF file',
  'aiSourceText': 'Paste text',
  'aiPickPdf': 'Choose a PDF file',
  'aiPdfLimit': 'Maximum {mb} MB',
  'aiPasteContent': 'Paste the study material here',
  'aiSourceMissing': 'Provide study content first',
  'aiSourceTooLarge': 'The selected file is too large',
  'aiLectureTitle': 'Lecture / exercise title',
  'aiLectureTitleHint': 'For example: Biology Lecture 1',
  'aiLectureTitleRequired': 'Enter a lecture or exercise title',
  'aiTranslationDirection': 'Translation direction',
  'aiSourceLanguage': 'Source language',
  'aiTargetLanguage': 'Target language',
  'aiSettingsSummary': 'Generation settings summary',
  'aiStartGeneration': 'Start generation',
  'aiGenerating': 'Preparing…',
  'aiGenerationAlreadyRunning': 'A generation operation is already running for this material and type. Resume it from the list above.',
  'aiGenerationResumeTitle': 'Unfinished operations',
  'aiResumeProgress': '{generated} of {requested} saved',
  'aiResumeButton': 'Resume',
  'aiGenerationMissingKey': 'Add your Gemini API key in Settings first.',
  'aiGenerationProgressTitle': 'Generating questions',
  'aiGenerationElapsed': 'Elapsed',
  'aiGenerationRequested': 'Requested',
  'aiGenerationGenerated': 'Generated',
  'aiGenerationBatches': 'Completed batches',
  'aiGenerationPages': 'Pages',
  'aiGenerationPagesCompleted': 'Completed pages',
  'aiGenerationPagesSkipped': 'Skipped pages',
  'aiGenerationPagesFailed': 'Failed pages',
  'aiGenerationMetricsTitle': 'Generation metrics (testing)',
  'aiGenerationTimeToFirstQuestion': 'Time to first question',
  'aiGenerationTotalTime': 'Total time',
  'aiGenerationRequests': 'Requests',
  'aiGenerationInputTokens': 'Input tokens',
  'aiGenerationOutputTokens': 'Output tokens',
  'aiGenerationThinkingTokens': 'Thinking tokens',
  'aiGenerationCachedTokens': 'Cached tokens',
  'aiGenerationRejectedReasons': 'Rejected reasons',
  'aiGenerationNone': 'None',
  'aiGenerationReasonDuplicate': 'Duplicate',
  'aiGenerationReasonInvalid': 'Invalid',
  'aiGenerationReasonInsufficient': 'Insufficient content',
  'aiGenerationReasonMismatch': 'Verification mismatch',
  'aiGenerationReasonAmbiguous': 'Ambiguous answer',
  'aiGenerationReasonUnsupported': 'Unsupported by source',
  'aiGenerationReasonVerifierFailure': 'Verifier failure',
  'aiGenerationDraftsChecking': '{count} drafts checking',
  'aiPipelineMode': 'Generation mode',
  'aiPipelineAccurate': 'Accurate (recommended)',
  'aiPipelineAccurateDesc': 'Local checks plus an independent model answer verification.',
  'aiPipelineFast': 'Fast',
  'aiPipelineFastDesc': 'Local checks only, no model verification.',
  'aiPipelineBatch': 'Legacy batch (comparison)',
  'aiPipelineBatchDesc': 'Previous batch generation path kept for side-by-side comparison.',
  'aiGenerationPipelineMode': 'Mode: {mode}',
  'aiGenerationRejectedCount': 'Rejected',
  'aiExportReviewSample': 'Export 30-question sample',
  'aiExportReviewSampleCopied': 'Review sample copied to clipboard.',
  'aiExportReviewSampleSaved': 'Review sample saved.',
  'aiExportReviewSampleFailed': 'Could not export the review sample.',
  'aiGenerationModel': 'Model: {model}',
  'aiGenerationDoNotClose': 'Generation is running. Keep this screen open; saved batches are kept if it fails.',
  'aiGenerationFailed': 'Generation stopped',
  'aiGenerationRetry': 'Resume',
  'aiGenerationCompletedTitle': 'Generation complete',
  'aiGenerationCompletedBody': 'Saved {count} new questions into “{bank}”.',
  'aiGenerationPartialBody': 'Saved {generated} of {requested} requested questions. The source did not support more unique questions.',
  'aiGenerationOpenBank': 'Open the bank',
  'aiGenerationDuplicatesRejected': '{count} duplicate candidates were rejected and not counted.',
  'aiGenerationInvalidResponse': 'The model response failed validation.',
  'aiGenerationDuplicatesOnly': 'No new non-duplicate questions could be generated from this source.',
  'aiGenerationMissingSource': 'The study source is missing.',
  'aiErrorKnowledgeMap': 'Could not read the source pages into a knowledge map.',
  'aiGenerationSourceTooLarge': 'The study source is too large.',
  'aiGenerationInterrupted': 'The operation was interrupted before completion.',
  'aiGenerationMissingTitle': 'Operation not found',
  'aiGenerationMissingBody': 'This generation operation is no longer available.',
  'aiStageReceiving': 'Receiving study content',
  'aiStagePreparing': 'Extracting and preparing text',
  'aiStageAnalyzing': 'Analyzing educational content',
  'aiStageIdentifying': 'Identifying important information',
  'aiStageGenerating': 'Generating questions',
  'aiStageValidating': 'Validating questions and answers',
  'aiStageSaving': 'Saving the question bank',
  'materialsTitle': 'Materials',
  'materialsCount': '{count} materials',
  'materialsSearchHint': 'Search materials',
  'materialsEmptyTitle': 'No materials yet',
  'materialsEmptyBody': 'Create a material or import questions to get started.',
  'materialsCreated': 'Material created',
  'materialsRenameTitle': 'Rename material',
  'materialsBankCount': '{count} banks',
  'materialsTypeSummary': '{count} question types',
  'materialsBanksTitle': 'Question banks',
  'materialsNoBanksTitle': 'No banks in this material yet',
  'materialsNoBanksBody': 'Create a single-type bank or generate one with AI.',
  'materialsTypeBankExists': 'This material already has a bank for this question type.',
  'aiTypeFlashcards': 'Flashcards',
  'workspaceSourceTitle': 'Study source',
  'workspaceSourceText': 'Paste study text',
  'workspaceAddPdf': 'Add / replace PDF',
  'workspaceAddText': 'Add / edit text',
  'workspaceNoSource': 'No study source yet. Add a PDF or paste text to start generating resources.',
  'workspaceSourceSaved': 'Study source saved',
  'workspaceAssistantTitle': 'AI assistant',
  'workspaceAssistantBody': 'Generate learning resources directly from this workspace source.',
  'workspaceQuestionBanks': 'Question banks',
  'workspaceFlashcardCollections': 'Flashcard collections',
  'workspaceNoFlashcards': 'No flashcard collections yet. Create one or generate cards with AI.',
  'workspaceNewCollection': 'New collection',
  'workspaceReviewTools': 'Study and review',
  'workspaceReviewBody': 'Open your banks and collections to study, review mistakes and track mastery.',
  'workspaceOpenBanks': 'Manage banks',
  'workspaceExport': 'Export workspace',
  'workspaceExportCopied': 'Workspace JSON copied to clipboard',
  'workspaceTabOverview': 'Overview',
  'workspaceTabSources': 'Sources',
  'workspaceTabTools': 'Tools',
  'workspaceTabGroups': 'Groups',
  'workspaceTabAssistant': 'Assistant',
  'workspaceTabProgress': 'Progress',
  'workspaceToolSubtitle': 'Generate with AI',
  'workspaceContextLine': 'Material: {material}. Context: {source}.',
  'workspaceSourceTextType': 'Written text',
  'workspaceSourcePdfType': 'PDF file',
  'workspaceAssistantWhat': 'What do you want to do?',
  'workspaceAssistantGenerateQuestions': 'Generate questions',
  'workspaceAssistantGenerateFlashcards': 'Generate flashcards',
  'answerPracticeTitle': 'Practice answers',
  'answerAddQuestion': 'Add question',
  'answerEditQuestion': 'Edit question',
  'answerEmptyTitle': 'No questions yet',
  'answerEmptyBody': 'Add a question manually or generate questions from this workspace source with AI.',
  'answerDeleteTitle': 'Delete question?',
  'answerDeleteBody': 'The question will be hidden and will keep its history for backup and statistics integrity.',
  'answerQuestionLabel': 'Question / prompt',
  'answerCorrectLabel': 'Correct answer',
  'answerAcceptedLabel': 'Accepted alternatives (comma separated)',
  'answerExplanationLabel': 'Explanation (optional)',
  'answerRequiredError': 'Enter the question and the correct answer',
  'answerTypeHint': 'Type your answer or show the answer',
  'answerCheck': 'Check answer',
  'answerShow': 'Show answer',
  'answerAcceptedPrefix': 'Also accepted: {answers}',
  'answerSessionDone': '{correct} of {total} correct',
  'keySetupTitle': 'Gemini Setup',
  'keySetupHint': 'A Gemini API key is required to generate questions with AI.',
  'keySetupStepsTitle': 'Three steps',
  'keySetupStepsBody': 'Open the official page, create a key and copy it, then return and paste it here.',
  'keySetupOpenStudio': 'Create Gemini Key',
  'keySetupKeyLabel': 'Gemini API key',
  'keySetupPaste': 'Paste from clipboard',
  'keySetupSave': 'Save Key',
  'keySetupRequired': 'Enter the Gemini key first',
  'keySetupUrlError': 'Could not open the link: aistudio.google.com/apikey',
  'v2GenerateQuestions': 'Generate questions',
  'v2HomeStartTitle': 'Start your first bank',
  'v2HomeStartBody': 'Name the subject, add a source, choose the type',
  'v2HomeLastWorked': 'Last worked on',
  'v2HomeIncomplete': 'Incomplete',
  'v2BankIncomplete': 'Incomplete: {made} of {target}',
  'v2BankUntested': '{count} items, not tested yet',
  'v2BankMastery': 'Mastery {percent}%',
  'v2SubjectsCount': '{count} subjects',
  'v2BanksStored': '{count} saved banks',
  'v2SubjectTileInfo': '{banks} banks, {sources} sources',
  'v2SubjectInfoSource': '{sources} sources',
  'v2NewSubject': 'New subject',
  'v2NewSubjectTitle': 'Subject name',
  'v2StepOf': 'Step {step} of {total}',
  'v2SubjectNameHint': 'For example: General Chemistry',
  'v2Next': 'Next',
  'v2SourcesTitle': 'Sources',
  'v2SourcesHint': 'Choose one or more sources',
  'v2ImportSource': 'Import source',
  'v2ImportSourceSubtitle': 'PDF or text',
  'v2AddSource': 'Add source',
  'v2NoSources': 'No sources yet',
  'v2SourceTextTitle': 'Add text source',
  'v2SourceTitleLabel': 'Source title',
  'v2SourceTextLabel': 'Source text',
  'v2SourceTextHint': 'Paste the study content here',
  'v2SourceContentRequired': 'Enter source text',
  'v2SourcePdfOnlyOne': 'Choose only one PDF source for this operation',
  'v2SourceFileMissing': 'Could not read the selected PDF file',
  'v2WhatGenerate': 'What do you want to generate?',
  'v2GenerateAction': 'Generate',
  'v2ChooseSubject': 'For which subject?',
  'v2BankName': 'Bank name',
  'v2BankNameRequired': 'Enter a bank name',
  'v2Count': 'Count',
  'v2Difficulty': 'Difficulty',
  'v2Easy': 'Easy',
  'v2Medium': 'Medium',
  'v2Hard': 'Hard',
  'v2StartGeneration': 'Start generation',
  'v2SelectedSources': 'Selected sources: {count}',
  'v2SubjectQuestions': 'Questions',
  'v2KindBankCount': '{count} banks',
  'v2OtherOptions': 'More options',
  'v2SubjectStats': 'Subject statistics',
  'v2OpenWorkspace': 'Subject tools and management',
  'v2NoBankYet': 'No bank yet',
  'v2CreateFirstBank': 'Create the first bank from your sources',
  'v2CreateNew': 'Create new',
  'v2StatsSubjectAccuracy': 'Accuracy',
  'v2StatsCorrect': 'Correct answers',
  'v2StatsWrong': 'Wrong answers',
  'v2StatsSaved': 'Saved questions',
  'v2GenerationTitle': 'Generating',
  'v2GenerationCompleteTitle': 'Bank complete',
  'v2Stop': 'Pause',
  'v2Resume': 'Resume',
  'v2Done': 'Done',
  'v2GenerationBatchLog': 'Generated and saved {count} ({generated} of {requested})',
  'v2GenerationProgressOf': '{generated} of {target}',
  'aiGenerationStop': 'Pause generation',
  'aiGenerationStoppedTitle': 'Generation paused',
  'aiGenerationStoppedBody': 'Saved batches are kept. Tap Resume to continue where you left off, or Cancel and save to end while keeping saved questions.',
  'aiGenerationStopping': 'Pausing…',
  'aiGenerationPausedStatus': 'Paused',
  'keySetupKeyHint': 'Paste your Gemini key here',
  'keySetupSaved': 'Key saved successfully',
  'homeContinueLearning': 'Continue Learning',
  'homeNoBankTitle': 'No bank to continue yet',
  'homeNoBankBody': 'Create a material, add a source, and generate your first questions.',
  'homeUnfinishedTitle': 'Unfinished generation',
  'homeUnfinishedBody': 'Saved {generated} of {requested}',
  'homeResume': 'Resume',
  'homeNewMaterial': 'Create New Material',
  'homeManageMaterials': 'Manage materials',
  'homeLibrarySummary': 'Library summary',
  'materialLastActivity': 'Last activity: {time}',
  'materialEmptyHint': 'No sources or banks yet — add a source to start generating.',
  'materialEmptyAction': 'Add a source',
  'materialDeleteTitle': 'Delete material?',
  'materialDeleteBody': '“{name}” and its sources, banks, questions and learning history will be permanently deleted.',
  'materialDeleted': 'Material deleted',
  'materialMenu': 'Material options',
  'materialActivityTitle': 'Material activity',
  'materialActivityLine': '{sources} sources · {banks} banks · {questions} questions',
  'v2TypeMultipleChoiceDesc': 'Four-option questions with one correct answer',
  'v2TypeTrueFalseDesc': 'Statements you judge true or false',
  'v2TypeFillBlankDesc': 'Incomplete sentences you complete with the right answer',
  'v2TypeQuestionAnswerDesc': 'Open questions with model answers',
  'v2TypeTranslationDesc': 'Extract exact English terminology present in Arabic sources',
  'v2TypeDefinitionsDesc': 'Scientific terms and definitions',
  'v2TypeUnderstandingDesc': 'Understanding, analysis and comparison of ideas',
  'v2TypeBankSummary': '{banks} banks · {questions} questions',
  'v2OtherLearningTools': 'Other learning tools',
  'v2FlashcardsDesc': 'Cards for quick review',
  'v2WeakTopicsGood': 'No weak topics in this material.',
  'v2PracticeWeakTopic': 'Practice topic',
  'sourceRenameTitle': 'Rename source',
  'sourceNameLabel': 'Source name',
  'sourceUpdated': 'Source updated',
  'sourceReplace': 'Replace source',
  'sourceReplaceTitle': 'Replace source content?',
  'sourceReplaceBody': 'Only “{name}” will be replaced; other sources stay unchanged.',
  'sourceDeleteTitle': 'Delete source?',
  'sourceDeleteBody': '“{name}” will be removed from this material.',
  'sourceDeleted': 'Source deleted',
  'sourcePreview': 'Preview source',
  'sourceReady': 'Ready',
  'sourceMissing': 'File unavailable',
  'sourceTextReady': 'Text ready',
  'sourceChars': '{count} characters',
  'sourceSizeKb': '{kb} KB',
  'sourceUpdatedAt': 'Updated: {time}',
  'sourceSelect': 'Select generation sources',
  'sourceChange': 'Change sources',
  'sourcePdfDirect': 'PDF is sent directly to Gemini when extracted text is not ready.',
  'sourceOptions': 'Source options',
  'sourcePreviewEmpty': 'No text to preview.',
  'sourceReplaceTextTitle': 'Replace text',
  'setupReuseExisting': 'This will add to the existing bank for this type: {name}',
  'setupSourceSection': 'Generation source',
  'progressCurrentStage': 'Current stage: {stage}',
  'progressCurrentSource': 'Current source: {source}',
  'progressSourceSection': 'Section {current} of {total}',
  'progressCancel': 'Cancel operation',
  'progressCancelTitle': 'Cancel generation?',
  'progressCancelBody': 'Generation will stop and saved questions remain. You can resume later.',
  'progressCancelKeep': 'Keep generating',
  'progressSaved': 'Saved',
  'progressDuplicates': 'Duplicates rejected',
  'statsOverallSummary': 'Overall performance summary',
  'statsCompletedQuestions': 'Completed questions',
  'statsPerformanceBySubject': 'Performance by subject',
  'statsPerformanceByType': 'Performance by question type',
  'statsTrends': 'Performance trends',
  'statsStudyHistory': 'Study sessions and history',
  'statsNoHistory': 'No study sessions recorded yet.',
  'statsNoPerformanceData': 'Not enough performance data yet.',
  'statsAttemptsLine': '{correct} correct · {wrong} wrong',
  'statsQuestionsAnswered': '{answered} of {total} questions',
  'statsTrendImproving': 'Performance is improving compared with earlier days.',
  'statsTrendStable': 'Performance is stable recently.',
  'statsTrendNeedsWork': 'Performance needs more review.',
  'statsRecentAttempts': '{attempts} attempts · {accuracy} accuracy',
  'statsExamMeta': '{total} questions · {duration}',
  'statsMinutes': '{minutes} min',
  'statsScopeAllMaterials': 'All materials',
  'statsScopeLabel': 'Statistics scope',
  'bankNeedsAttention': 'Needs review',
  'commonCreate': 'Create',
  'homeStudyToolsSubtitle': 'All study tools in one place',
  'homeUnfinishedBanks': 'Unfinished banks',
  'homeLastActivity': 'Last Activity',
  'toolFlashcardsDesc': 'Review with quick question cards',
  'toolErrorsDesc': 'Review questions you answered wrong',
  'toolNotesDesc': 'Write and review your study notes',
  'toolBookmarksDesc': 'Open your bookmarked questions',
  'toolTrueFalseDesc': 'Practice true or false statements',
  'toolTermsDesc': 'Practice bilingual terminology',
  'toolExamDesc': 'Take a timed exam and review results',
  'toolSmartReviewDesc': 'Smart review that brings mistakes first',
  'aiShowKey': 'Show key',
  'aiHideKey': 'Hide key',
  'homeStudyToolsEntry': 'Study Tools',
  'homeMistakesEntry': 'Mistakes Notebook',
  'homeDailyReviewEntry': 'Daily Due Review',
  'homeDailyReviewSubtitle': 'Review what is due today',
  'homeMistakesSubtitle': 'Review mistakes that still need attention',
  'homeProgressSubtitle': 'Your progress across all subjects',
  'generateQuestionsTitle': 'Generate Questions',
  'generateQuestionsIntro': 'Choose how you want to create your questions.',
  'generateAiTitle': 'AI Question Generation',
  'generateAiSubtitle': 'Choose a subject, type and sources, then generate.',
  'generateManualTitle': 'Manual JSON Generation',
  'generateManualSubtitle': 'Copy a prompt, generate JSON externally and import it.',
  'manualJsonTitle': 'Manual JSON Generation',
  'manualJsonTypeTitle': 'Select a question type',
  'manualJsonTypeIntro': 'Choose the type of prompt you want to use.',
  'manualJsonPromptTitle': 'Prompt',
  'manualJsonJsonTitle': 'Generated JSON',
  'manualJsonSelectSubject': 'Select a subject',
  'manualJsonSubjectRequired': 'Select a subject before importing.',
  'manualJsonNoSubjects': 'Create a subject first.',
  'manualJsonOpenBank': 'Open the bank',
  'v2CreateQuestions': 'Create Questions',
  'kindBanksAddTooltip': 'Add questions for this type',
  'subjectQuestionTypesTitle': 'Question types',
  'setupOutputSameSource': 'Same as Source',
  'setupOutputSameSourceHint': 'Preserve the source language without automatic translation.',
  'mistakesNotebookTitle': 'Mistakes Notebook',
  'mistakesNotebookIntro': 'Review the mistakes that still need attention.',
  'mistakesEmptyTitle': 'No unreviewed mistakes',
  'mistakesEmptyBody': 'When you answer a question incorrectly, it appears here until you review it correctly.',
  'mistakesSubjectSummary': '{banks} banks · {mistakes} unreviewed mistakes',
  'mistakesSubjectBanksTitle': 'Banks with unreviewed mistakes',
  'mistakesMistakePercent': '{percent}% mistakes',
  'mistakesUnreviewedCount': '{count} unreviewed mistakes',
  'mistakesReviewAction': 'Review mistakes',
  'mistakesBankEmpty': 'No banks with unreviewed mistakes in this subject.',
  'dailyReviewTitle': 'Daily Due Review',
  'dailyReviewIntro': 'Questions that are due for review according to your study schedule.',
  'dailyReviewSummary': '{count} questions are due today',
  'dailyReviewWrongCount': '{count} of these were answered incorrectly before',
  'bankSectionStudy': 'Study',
  'bankSectionReview': 'Review & learning support',
  'bankSectionContent': 'Content & organization',
  'bankSectionManage': 'Import & content management',
  'statsQuestionsAnsweredToday': 'Questions answered today',
  'statsTodayCorrect': 'Correct today',
  'statsTodayIncorrect': 'Incorrect today',
  'statsStudyTimeNotTracked': 'Study time is recorded for timed exams only.',
  'statsCompletedExams': 'Completed exams',
  'workspaceSourceCount': '{count} sources',
  'homeUnfinishedWorkTitle': 'Unfinished work',
  'homeUnfinishedWorkSummary': 'Unfinished banks: {banks} · Unfinished generations: {operations}',
  'unfinishedWorkTitle': 'Unfinished work',
  'unfinishedWorkGenerations': 'Unfinished generations',
  'unfinishedWorkBanks': 'Unfinished banks',
  'unfinishedWorkEmptyTitle': 'No unfinished work',
  'unfinishedWorkEmptyBody': 'Everything you started is complete.',
  'manualJsonOnlyMultipleChoice': 'Manual JSON import currently supports the KQ2 and legacy multiple-choice format only. Use AI generation for other question types.',
  'manualJsonDestinationTypeMismatch': 'The selected destination bank has a different question type. Choose a multiple-choice bank.',
  'promptLibraryTitle': 'Prompt types',
  'promptLibraryHint': 'Copy the complete prompt for the question type you want.',
  'promptCopiedType': '{type} prompt copied',
  'aiGenerationContinue': 'Resume',
  'aiGenerationCancel': 'Cancel and save',
  'aiGenerationCancelling': 'Cancelling…',
  'aiGenerationCancelledTitle': 'Generation cancelled and saved',
  'aiGenerationCancelledBody': 'All saved questions were kept. You can start a new generation whenever you want.',
  'aiGenerationCancelledStatus': 'Cancelled',
  'aiGenerationResumeBank': 'Resume generation ({generated} saved)',
  'aiGenerationResumeBankBody': 'This bank still has an unfinished generation.',
  'bankSectionStudyTools': 'Study tools',
  'workspaceImportQuestions': 'Import questions from material',
  'workspaceImportQuestionsSubtitle': 'Use AI-assisted import or manual JSON',
  'workspaceExportSaved': 'Export file saved',
  'workspaceExportCopiedFallback': 'Could not save a file; JSON copied to clipboard',
  'workspaceExportFailed': 'Could not export material',
  'workspaceExportCancelled': 'Export cancelled',
  'materialImportTitle': 'Import questions from material',
  'materialImportIntro': 'Choose a material, then import questions using AI or paste JSON manually.',
  'materialImportChooseMaterial': 'Material',
  'materialImportNoMaterials': 'No materials yet. Create one first.',
  'materialImportAiTitle': 'Import using AI',
  'materialImportAiSubtitle': 'Process the material source page by page, validate questions and flag uncertain answers.',
  'materialImportManualTitle': 'Import JSON manually',
  'materialImportManualSubtitle': 'Paste KQ2 or KHIARATI_MCQ_V1 JSON.',
  'materialImportOpenWorkspace': 'Open material',
  'materialImportAddSource': 'Add a source to this material first.',
  'materialAiTitle': 'AI material import',
  'materialAiSourceLabel': 'Source',
  'materialAiNoSource': 'This material has no text or PDF source yet.',
  'materialAiQuestionType': 'Question type',
  'materialAiStart': 'Generate questions with AI',
  'materialAiRunning': 'Processing page {current} of {total}…',
  'materialAiPagesTitle': 'Page results',
  'materialAiPageCompleted': 'Page {page}: {count} questions',
  'materialAiPageSkipped': 'Page {page}: skipped ({reason})',
  'materialAiPageFailed': 'Page {page}: failed ({reason})',
  'materialAiQuestionsTitle': 'Extracted questions',
  'materialAiUncertain': 'Needs review',
  'materialAiSourceQuote': 'Source: {quote}',
  'materialAiSourcePage': 'Page {page}',
  'materialAiReviewNote': 'Needs review: {reason}',
  'materialAiUncertainDefault': 'Answer could not be fully verified from the source.',
  'materialAiSaveTitle': 'Save to bank',
  'materialAiBankName': 'Bank name',
  'materialAiBankNameRequired': 'Enter a bank name',
  'materialAiDestination': 'Destination bank',
  'materialAiCreateBank': 'Create a new bank',
  'materialAiSave': 'Save questions',
  'materialAiSaved': 'Saved {count} questions',
  'materialAiNoQuestions': 'No valid questions were extracted.',
  'materialAiFailed': 'AI import failed',
  'materialAiMissingKey': 'Add your Gemini API key in Settings first.',
  'materialAiExtractionIssue': 'Rejected: {issue}',
  'materialAiIncompleteWarning': '{failed} page(s) failed; saved questions only come from successful pages.',
  'questionsExport': 'Export questions JSON',
  'questionsExportSaved': 'Questions file saved',
  'questionsExportCopied': 'Questions JSON copied to clipboard',
  'questionsExportFailed': 'Could not export questions',
  'questionsExportCancelled': 'Export cancelled',
  'sourceViewText': 'View text',
  'sourceExtractText': 'Extract text',
  'sourceExtractionRunning': 'Extracting text… {done}/{total} pages',
  'sourceExtractionPending': 'Text has not been extracted yet. Extraction runs in the background and can be resumed.',
  'sourceExtractionFailed': 'Text extraction failed ({code}). You can retry.',
  'sourceExtractionReady': 'Text is ready and tied to this PDF.',
  'sourcePdfFallback': 'PDF is used directly until extracted text is ready.',
  'aiThinkingLevel': 'Thinking level',
  'aiThinkingLevelDesc': 'Auto uses the lowest level for Fast mode and the standard task mapping for other modes. Unsupported levels fall back to the nearest supported level for the selected model.',
  'aiThinkingLevelAuto': 'Auto',
  'aiThinkingLevelMinimal': 'Minimal',
  'aiThinkingLevelLow': 'Low',
  'aiThinkingLevelMedium': 'Medium',
  'aiThinkingLevelHigh': 'High',
  'aiErrorDailyQuota': 'The provider\'s daily quota was reached. Already saved questions were kept; try again tomorrow or use another key.',
  'aiErrorMinuteQuota': 'The provider\'s per-minute quota was reached. Wait for the requested delay and resume.',
  'materialAiStop': 'Stop',
  'materialAiStopped': 'Generation stopped. The questions already generated were kept.',
  'materialAiTypeLocked': 'Question type is locked after generation starts.',
};

const Map<String, String> _ar = <String, String>{
  'appName': 'خياراتي',
  'appTagline': 'مراجعة ذكية، دون اتصال.',
  'onboardingSkip': 'تخطّي',
  'onboardingNext': 'التالي',
  'onboardingStart': 'ابدأ الآن',
  'onboardingTitle1': 'مرحبًا بك في خياراتي',
  'onboardingBody1': 'حوّل أسئلة أدوات الذكاء الاصطناعي إلى بنوك أسئلة وجلسات مراجعة ذكية تعمل بالكامل دون إنترنت.',
  'onboardingTitle2': 'ذاكر بذكاء',
  'onboardingBody2': 'يتابع التطبيق كل إجابة، ويخفي ما أتقنته، ويعيد إليك ما أخطأت فيه أولًا.',
  'onboardingTitle3': 'نظّم وتقدّم',
  'onboardingBody3': 'بنوك ومجموعات دراسية وإحصاءات واضحة، مع بيانات تبقى على جهازك وحدك.',
  'onboardingBuiltBy': 'من تطوير {name}',
  'commonOk': 'حسنًا',
  'commonCancel': 'إلغاء',
  'commonDelete': 'حذف',
  'commonSave': 'حفظ',
  'commonClose': 'إغلاق',
  'commonDone': 'تم',
  'commonRetry': 'إعادة المحاولة',
  'commonSearch': 'بحث',
  'commonBack': 'رجوع',
  'commonConfirm': 'تأكيد',
  'commonLoading': 'جارٍ التحميل…',
  'commonError': 'حدث خطأ ما',
  'commonPercent': '{value}%',
  'commonAvailable': 'المتاح: {count}',
  'navHome': 'الرئيسية',
  'navBanks': 'المواد الدراسية',
  'navStatistics': 'الإحصاءات',
  'navSettings': 'الإعدادات',
  'homeWelcomeBack': 'أهلًا بعودتك',
  'homeGreeting': 'واصل تقدّمك في التعلّم.',
  'homeTotalQuestions': 'الأسئلة',
  'homeTotalBanks': 'المواد',
  'homeMastered': 'المتقنة',
  'homeRemaining': 'المتبقية',
  'homeOverallProgress': 'التقدّم الإجمالي',
  'homeRecentBanks': 'موادك',
  'homeQuickStudy': 'ابدأ الدراسة',
  'homeImportQuestions': 'استيراد أسئلة',
  'homeViewStatistics': 'عرض الإحصاءات',
  'homeEmptyTitle': 'مكتبتك فارغة',
  'homeEmptyBody': 'استورد ملف JSON من خياراتي لإضافة أول بنك أسئلة.',
  'homeNoRecent': 'لا يوجد نشاط حديث بعد',
  'homeSeeAll': 'عرض الكل',
  'homeContinue': 'متابعة',
  'homeWelcomeSubtitle': 'أهلًا بك، لنكمل من حيث توقفت',
  'homeContinueStudy': 'متابعة الدراسة',
  'homeTodaySection': 'اليوم',
  'homeDailyReview': 'المراجعة اليومية',
  'homeDueCount': '{count} أسئلة مستحقة',
  'homeErrorNotebookSubtitle': 'راجع أخطاءك السابقة',
  'homeAiGenerateSubtitle': 'أنشئ أسئلة من مصادرك',
  'homeImportSubtitle': 'الصق JSON أو استورد من ملف',
  'homeMySubjectsSection': 'موادي',
  'homeRecentBanksSection': 'بنوكك الأخيرة',
  'modeTitle': 'اختر نمط الدراسة',
  'modeSmartRetry': 'المراجعة الذكية',
  'modeSmartRetryDesc': 'الأخطاء أولًا، ثم الجديدة، ثم غير المتقنة',
  'modeFullReview': 'مراجعة كاملة',
  'modeFullReviewDesc': 'كل الأسئلة، بما فيها المتقنة',
  'modeWrongOnly': 'الأخطاء فقط',
  'modeWrongOnlyDesc': 'الأسئلة التي أخطأت فيها مرة واحدة على الأقل',
  'modeAllQuestions': 'كل الأسئلة',
  'modeAllQuestionsDesc': 'كل الأسئلة، بالترتيب أو عشوائيًا',
  'modeMastered': 'المتقنة',
  'modeMasteredDesc': 'الأسئلة التي أتقنتها فقط',
  'modeNeedsPractice': 'يحتاج تدريبًا',
  'modeNeedsPracticeDesc': 'الأسئلة التي أخطأت فيها أو التي لم تُجرَّب؛ تُخفى الأسئلة التي تجيب عنها إجابة صحيحة دائمًا',
  'modeEmpty': 'لا توجد أسئلة مطابقة لهذا النمط بعد',
  'modeEmptyHint': 'جرّب نمطًا آخر أو استورد أسئلة إضافية.',
  'banksTitle': 'المواد',
  'banksSearchHint': 'ابحث في المواد',
  'banksSort': 'ترتيب',
  'banksSortRecent': 'الأحدث',
  'banksSortName': 'الاسم',
  'banksSortProgress': 'التقدّم',
  'banksCreate': 'مادة جديدة',
  'banksCreateTitle': 'مادة جديدة',
  'banksNameLabel': 'اسم المادة',
  'banksDescriptionLabel': 'الوصف (اختياري)',
  'banksNameRequired': 'أدخل اسم المادة',
  'banksDeleteTitle': 'حذف المادة؟',
  'banksDeleteBody': 'ستُحذف «{name}» وجميع فصولها ومحاضراتها وأسئلتها وسجلّها التعليمي نهائيًا. لن تتأثر المواد الأخرى.',
  'banksDeleted': 'تم حذف المادة',
  'banksRenameTitle': 'إعادة تسمية المادة',
  'banksRenamed': 'تمت إعادة تسمية المادة',
  'banksEmptyTitle': 'لا توجد مواد بعد',
  'banksEmptyBody': 'استورد أسئلة أو أنشئ مادة فارغة للبدء.',
  'banksStatsLine': 'أُتقن {mastered} من {total}',
  'banksQuestionCount': '{count} سؤالًا',
  'banksRename': 'إعادة تسمية',
  'banksDelete': 'حذف',
  'banksNoResults': 'لا توجد مواد مطابقة لبحثك',
  'banksCreated': 'تم إنشاء المادة',
  'quizQuestionOf': 'السؤال {current} من {total}',
  'quizSubmit': 'تحقّق من الإجابة',
  'quizNext': 'السؤال التالي',
  'quizFinish': 'إنهاء',
  'quizCorrect': 'إجابة صحيحة',
  'quizIncorrect': 'ليست صحيحة',
  'quizCorrectAnswer': 'الإجابة الصحيحة: {answer}',
  'quizExplanation': 'الشرح',
  'quizExitTitle': 'مغادرة الجلسة؟',
  'quizExitBody': 'تم حفظ إجاباتك حتى الآن. يمكنك متابعة هذا البنك لاحقًا.',
  'quizExit': 'مغادرة',
  'quizContinue': 'متابعة الدراسة',
  'quizSelectAnswer': 'اختر إجابة',
  'quizResultsTitle': 'اكتملت الجلسة',
  'quizScore': '{correct} من {total} صحيحة',
  'quizAccuracy': 'الدقة',
  'quizMasteredNow': 'أُتقن الآن',
  'quizStillLearning': 'قيد التعلّم',
  'quizRetryWrong': 'إعادة الأسئلة المخطوءة',
  'quizDone': 'تم',
  'quizAnswered': 'أُجيب عن {answered}',
  'importTitle': 'استيراد أسئلة',
  'importIntro': 'الصق ملف JSON الذي أنتجته أداة الذكاء الاصطناعي. صيغة KQ2 هي الافتراضية، ولا تزال ملفات KHIARATI_MCQ_V1 القديمة مدعومة.',
  'promptTitle': 'مكتبة برومتات الذكاء الاصطناعي',
  'promptIntro': 'اختر نوع الأسئلة الذي تريده ثم انسخ برومته الكامل إلى أي مساعد ذكاء اصطناعي مع مادة الدراسة. صيغة KQ2 هي صيغة الاستيراد اليدوي لأسئلة الاختيار من متعدد.',
  'promptTypeEnglishTerminology': 'استخراج المصطلحات الإنجليزية',
  'promptJsonOutputTitle': 'عقد إخراج JSON',
  'promptJsonOutputIntro': 'يستخدم نوع المحتوى المحدد بنية JSON التالية:',
  'promptCopy': 'نسخ البرومت',
  'promptCopied': 'تم نسخ البرومت إلى الحافظة',
  'promptOpenDesc': 'البرومت المتخصص الكامل للصقه في أي أداة ذكاء اصطناعي.',
  'promptNote': 'يعمل البرومت مع أي أداة ذكاء اصطناعي تقرأ موادك وتعيد JSON. الملف المستورد يستخدم صيغة KQ2 المختصرة.',
  'importHint': 'الصق JSON هنا',
  'importPaste': 'لصق من الحافظة',
  'importClear': 'مسح',
  'importValidate': 'تحقّق',
  'importImport': 'استيراد',
  'importPreviewTitle': 'معاينة',
  'importValidating': 'جارٍ التحقّق…',
  'importImporting': 'جارٍ الاستيراد…',
  'importPasteEmpty': 'الصق بعض JSON أولًا',
  'importSuccessTitle': 'اكتمل الاستيراد',
  'importSuccessBody': 'استُوردت إلى «{title}»: أُضيف {inserted}، وحُدّث {updated}، وبقي {skipped} دون تغيير.',
  'importErrorTitle': 'تقرير الاستيراد',
  'importSummary': '{valid} صالحة · {invalid} غير صالحة · {duplicates} مكرّرة',
  'importOverviewTitle': 'نظرة عامة',
  'importBankTitle': 'البنك',
  'importLanguage': 'اللغة',
  'importQuestionsDetected': 'الأسئلة المكتشفة',
  'importValidQuestions': 'الأسئلة الصالحة',
  'importInvalidQuestions': 'الأسئلة غير الصالحة',
  'importDuplicateQuestions': 'المعرّفات المكرّرة',
  'importTopics': 'الموضوعات',
  'importNoTopics': 'لا توجد موضوعات',
  'importIssuePayload': 'الملف',
  'importIssueQuestion': 'السؤال {index}',
  'importIssueEmptyInput': 'لا يوجد ما يُستورد.',
  'importIssueSyntax': 'ملف JSON غير صالح.',
  'importIssueNotAnObject': 'يجب أن يكون JSON كائنًا.',
  'importIssueFormatId': 'يجب أن تكون الصيغة KQ2 (أو KHIARATI_MCQ_V1 القديمة)؛ وُجدت «{detail}».',
  'importIssueUnsupportedLanguage': 'اللغة «{language}» غير مدعومة. استخدم ar أو en أو mixed.',
  'importIssueInvalidField': 'الحقل «{field}» يحتوي على نوع غير صالح.',
  'importIssueMissingTitle': 'اسم بنك مطلوب.',
  'importIssueNoQuestions': 'مطلوب سؤال واحد على الأقل.',
  'importIssueQuestionNotObject': 'هذا السؤال ليس كائنًا.',
  'importIssueMissingQuestionId': 'معرّف ثابت للسؤال مطلوب.',
  'importIssueMissingQuestionText': 'نص السؤال فارغ.',
  'importIssueTooFewOptions': 'مطلوب خياران على الأقل.',
  'importIssueEmptyOption': 'أحد الخيارات فارغ.',
  'importIssueBadCorrectIndex': 'فهرس الإجابة الصحيحة مفقود أو خارج النطاق.',
  'importIssueBadDifficulty': 'مستوى صعوبة غير معروف «{detail}»؛ سيُستورد كغير محدّد.',
  'importIssueDuplicateId': 'معرّف سؤال مكرّر «{detail}».',
  'importIssueLimitExceeded': 'تم تجاوز حد الاستيراد: {detail}.',
  'importCannotImport': 'أصلح الأخطاء أعلاه قبل الاستيراد.',
  'importWarningTitle': 'تحذيرات',
  'importDestinationTitle': 'وجهة الاستيراد',
  'importDestinationBank': 'بنك الأسئلة فقط',
  'importDestinationNewBank': 'بنك أسئلة جديد',
  'importDestinationGroup': 'مجموعة دراسية',
  'importDestinationBankHint': 'تُضاف الأسئلة إلى البنك، دون إسنادها إلى أي مجموعة.',
  'importDestinationNewBankHint': 'يُنشأ بنك جديد بالاسم أدناه؛ يمكنك تعديله قبل الاستيراد.',
  'importDestinationGroupHint': 'تُربط الأسئلة المستوردة بالمجموعة تلقائيًا.',
  'importChooseGroup': 'اختر مجموعة دراسية',
  'importNoGroups': 'لا توجد مجموعات دراسية بعد. أنشئ مجموعة داخل بنك أولًا ثم استورد إليها.',
  'importGroupRequired': 'اختر مجموعة دراسية قبل الاستيراد.',
  'importGroupOption': '{bank} — {group}',
  'importPreviewGroup': 'المجموعة الدراسية',
  'importPreviewNewQuestions': 'أسئلة جديدة',
  'importPreviewExistingQuestions': 'أسئلة موجودة',
  'importPreviewToLink': 'ستُضاف إلى المجموعة',
  'importPreviewExistingToLink': 'أسئلة موجودة ستُضاف إلى المجموعة',
  'importPreviewAlreadyInGroup': 'موجودة مسبقًا في المجموعة',
  'importPreviewChooseGroup': 'اختر مجموعة لمعرفة عدد الأسئلة التي ستُربط.',
  'importSuccessGroupBody': 'استُوردت إلى «{title}» ورُبطت بالمجموعة «{group}»: جديد {inserted}، محدّث {updated}، دون تغيير {skipped}.',
  'importReportProcessed': 'الأسئلة المعالجة',
  'importReportNew': 'أسئلة جديدة أُضيفت',
  'importReportUpdated': 'أسئلة موجودة حُدّثت',
  'importReportUnchanged': 'أسئلة موجودة دون تغيير',
  'importReportLinked': 'رُبطت بالمجموعة',
  'importReportExistingLinked': 'أسئلة موجودة رُبطت',
  'importReportAlreadyInGroup': 'موجودة مسبقًا في المجموعة',
  'importReportInvalid': 'مرفوضة (غير صالحة)',
  'importReportFailed': 'عمليات فاشلة',
  'importOpenGroup': 'فتح المجموعة',
  'importFailedBody': 'لم يُستورد شيء. أسئلتك وتقدّمك دون تغيير.',
  'statsTitle': 'الإحصاءات',
  'statsTotalQuestions': 'الأسئلة',
  'statsMastered': 'المتقنة',
  'statsUnmastered': 'غير المتقنة',
  'statsUnanswered': 'غير المُجابة',
  'statsRemaining': 'المتبقية',
  'statsTotalAttempts': 'المحاولات',
  'statsCorrect': 'صحيحة',
  'statsIncorrect': 'خاطئة',
  'statsAccuracy': 'الدقة',
  'statsMasteryRate': 'الإتقان',
  'statsPerBank': 'التقدم حسب المادة',
  'statsRecentActivity': 'آخر ٧ أيام',
  'statsMostWrong': 'تحتاج مزيدًا من التدريب',
  'statsWeakLine': '{incorrect} خاطئة · {total} محاولة',
  'statsEmptyTitle': 'لا توجد إحصاءات بعد',
  'statsEmptyBody': 'ادرس بنكًا وسيظهر تقدّمك هنا.',
  'statsNoWeak': 'لا توجد أسئلة ضعيفة بعد — أحسنت.',
  'statsEmptyBankHint': 'استورد أسئلة للبدء.',
  'statsAttemptsShort': '{count} محاولة',
  'statsBankLine': 'أُتقن {mastered}/{total}',
  'statsToday': 'اليوم',
  'statsDayLine': '{correct}/{attempts} صحيحة',
  'settingsTitle': 'الإعدادات',
  'settingsAppearance': 'المظهر',
  'settingsLanguage': 'اللغة',
  'settingsLanguageSystem': 'النظام',
  'settingsLanguageArabic': 'العربية',
  'settingsLanguageEnglish': 'English',
  'settingsTheme': 'السمة',
  'settingsThemeSystem': 'النظام',
  'settingsThemeLight': 'فاتحة',
  'settingsThemeDark': 'داكنة',
  'settingsLearning': 'التعلّم',
  'settingsMasteryThreshold': 'حدّ الإتقان',
  'settingsMasteryThresholdDesc': 'عدد الإجابات الصحيحة المتتالية اللازمة لإتقان السؤال.',
  'settingsThresholdValue': '{count} متتالية',
  'settingsDefaultMode': 'نمط الدراسة الافتراضي',
  'settingsOrder': 'ترتيب الأسئلة',
  'settingsOrderSequential': 'متسلسل',
  'settingsOrderRandom': 'عشوائي',
  'settingsTools': 'أدوات',
  'settingsData': 'البيانات',
  'settingsBackup': 'نسخ احتياطي',
  'settingsBackupDesc': 'يحفظ ملف نسخة احتياطية JSON كاملًا (مع النسخ إلى الحافظة إذا تعذر الحفظ).',
  'settingsBackupCopied': 'نُسخ الاحتياطي إلى الحافظة',
  'settingsRestore': 'استعادة البيانات',
  'settingsRestoreDesc': 'استعد من ملف نسخة احتياطية أو JSON ملصق. تُدمج البيانات الحالية بأمان دون استبدال التعارضات.',
  'settingsRestoreTitle': 'استعادة نسخة احتياطية',
  'settingsRestoreHint': 'الصق JSON النسخة الاحتياطية هنا أو اختر ملف نسخة احتياطية أعلاه',
  'settingsRestoreApply': 'استعادة',
  'settingsRestoreWarn': 'الاستعادة إضافية وآمنة: تُتخطى السجلات المتطابقة ولا تُستبدل السجلات المتعارضة.',
  'settingsRestoreSuccess': 'تمت استعادة النسخة الاحتياطية',
  'settingsRestoreFailed': 'تعذّرت الاستعادة: {reason}',
  'settingsReset': 'حذف كل البيانات',
  'settingsResetTitle': 'حذف كل شيء؟',
  'settingsResetBody': 'ستُحذف كل البنوك والأسئلة وسجلّ التعلّم والإعدادات. لا يمكن التراجع عن ذلك.',
  'settingsResetConfirm': 'حذف كل شيء',
  'settingsResetDone': 'حُذفت كل البيانات',
  'settingsAbout': 'حول التطبيق',
  'settingsDeveloper': 'المطوّر',
  'settingsIntro': 'التعريف بالتطبيق',
  'settingsIntroDesc': 'أعد مشاهدة الجولة التعريفية.',
  'settingsVersion': 'الإصدار',
  'settingsProtocol': 'صيغة الاستيراد',
  'settingsDangerZone': 'منطقة الخطر',
  'settingsGeneral': 'عام',
  'browseTitle': 'تصفّح الأسئلة',
  'browseEntry': 'تصفّح كل الأسئلة',
  'browseSearchHint': 'ابحث في الأسئلة',
  'browseNoResults': 'لا توجد أسئلة مطابقة لبحثك',
  'browseCorrect': 'الإجابة الصحيحة',
  'browseYourAnswer': 'إجابتك السابقة',
  'browseNotAttempted': 'لم تُجرَّب',
  'browseAttempts': '{count} محاولة',
  'browseStatusMastered': 'متقن',
  'browseStatusLearning': 'قيد التعلّم',
  'browseQuestionNumber': 'السؤال {index}',
  'quizReviewAnswers': 'راجع إجاباتك',
  'quizYourAnswer': 'إجابتك',
  'importInsertExample': 'إدراج مثال',
  'groupSectionTitle': 'مجموعات الدراسة',
  'groupSectionSubtitle': 'ركّز على جزء من هذا البنك.',
  'groupRemoveNote': 'إزالة سؤال من مجموعة لا تحذفه من البنك.',
  'groupNew': 'مجموعة جديدة',
  'groupCreateTitle': 'إنشاء مجموعة دراسة',
  'groupEditTitle': 'تعديل مجموعة الدراسة',
  'groupNameLabel': 'اسم المجموعة',
  'groupNameRequired': 'أدخل اسمًا للمجموعة',
  'groupDescriptionLabel': 'الوصف (اختياري)',
  'groupColorLabel': 'اللون',
  'groupIconLabel': 'الأيقونة',
  'groupSave': 'حفظ',
  'groupCreated': 'تم إنشاء المجموعة',
  'groupSaved': 'تم تحديث المجموعة',
  'groupDeleteTitle': 'حذف المجموعة؟',
  'groupDeleteBody': 'سيُحذف «{name}». ستبقى أسئلته في البنك وفي أي مجموعة أخرى.',
  'groupDeleted': 'تم حذف المجموعة',
  'groupEdit': 'تعديل',
  'groupDelete': 'حذف',
  'groupMoveUp': 'تحريك للأعلى',
  'groupMoveDown': 'تحريك للأسفل',
  'groupEmptyTitle': 'لا توجد مجموعات بعد',
  'groupEmptyBody': 'أنشئ مجموعة لدراسة جزء من هذا البنك بمفرده.',
  'groupStart': 'دراسة المجموعة',
  'groupBrowseGroup': 'تصفّح هذه المجموعة',
  'groupQuestions': '{count} سؤالًا',
  'groupAttemptedShort': 'جُرّب {count}',
  'groupMasteredShort': 'أُتقن {count}',
  'groupMastery': 'الإتقان',
  'groupLastStudied': 'آخر دراسة {when}',
  'groupNotStudied': 'لم تُدرس بعد',
  'groupSessions': '{count} جلسة',
  'groupStatsTitle': 'تقدّم المجموعة',
  'groupStatUnattempted': 'لم تُجرَّب',
  'groupStatInProgress': 'قيد التعلّم',
  'groupStatMastered': 'متقنة',
  'groupQuestionsTitle': 'أسئلة هذه المجموعة',
  'groupQuestionsEmpty': 'لا توجد أسئلة في هذه المجموعة بعد.',
  'groupAddQuestions': 'إضافة أسئلة',
  'groupRemoveQuestion': 'إزالة من المجموعة',
  'groupQuestionRemoved': 'أُزيل السؤال من المجموعة',
  'groupQuestionsAdded': 'أُضيفت الأسئلة',
  'groupMoveTo': 'نقل إلى مجموعة أخرى',
  'groupMoveNoOther': 'لا توجد مجموعة أخرى للنقل إليها.',
  'groupMoved': 'نُقل السؤال',
  'pickerAddTitle': 'إضافة أسئلة',
  'pickerAlreadyIn': 'موجود في المجموعة',
  'pickerSelected': 'حُدّد {count}',
  'pickerAdd': 'إضافة',
  'pickerSkip': 'تخطّي',
  'pickerSelectAll': 'تحديد الكل',
  'pickerClearSelection': 'مسح',
  'pickerNoQuestions': 'لا توجد أسئلة للإضافة',
  'timeJustNow': 'الآن',
  'timeMinutesAgo': 'قبل {count} دقيقة',
  'timeHoursAgo': 'قبل {count} ساعة',
  'timeDaysAgo': 'قبل {count} يوم',
  'difficultyEasy': 'سهل',
  'difficultyMedium': 'متوسط',
  'difficultyHard': 'صعب',
  'errorDatabase': 'تعذّر فتح قاعدة البيانات المحلية.',
  'errorUnexpected': 'حدث خطأ ما. حاول مرة أخرى.',
  'splashLoading': 'جارٍ تحميل مكتبتك…',
  'progressCompletedMastery': 'الإتقان المكتمل',
  'progressInitialMastery': 'الإتقان المبدئي',
  'settingsProtocolDesc': 'KQ2 (مع دعم KHIARATI_MCQ_V1 القديمة)',
  'promptFullPromptTitle': 'البرومت الكامل',
  'promptFormatTitle': 'صيغة JSON المختصرة KQ2',
  'promptFormatIntro': 'يستخدم كل بنك مُولَّد هذه المفاتيح المختصرة:',
  'promptFieldF': 'معرّف الصيغة: KQ2',
  'promptFieldN': 'اسم بنك الأسئلة',
  'promptFieldL': 'اللغة: ar أو en',
  'promptFieldQ': 'مصفوفة الأسئلة',
  'promptFieldI': 'معرّف فريد لكل سؤال',
  'promptFieldT': 'نص السؤال',
  'promptFieldO': 'خيارات الإجابة',
  'promptFieldA': 'نص الإجابة الصحيحة المطابق تمامًا',
  'promptFieldE': 'الشرح التعليمي',
  'promptExampleTitle': 'مثال صغير صالح',
  'importBankNameLabel': 'اسم البنك',
  'importBankNameRequired': 'أدخل اسمًا للبنك',
  'importDuplicateBankWarning': 'يوجد بنك بالاسم «{name}» بالفعل.',
  'importDuplicateBankTitle': 'البنك موجود مسبقًا',
  'importDuplicateBankBody': 'يوجد بنك بالاسم «{name}» بالفعل. هل تريد الاستيراد إليه لتجنّب إنشاء نسخة مكررة؟',
  'importDuplicateBankUseExisting': 'الاستيراد إلى الموجود',
  'importDuplicateBankCreateAnyway': 'إنشاء بنك جديد رغم ذلك',
  'importQuestionsPreview': 'الأسئلة التي ستُستورد',
  'importIssueBadCorrectAnswer': 'يجب أن تطابق الإجابة الصحيحة أحد الخيارات نصًّا تمامًا.',
  'importIssueMissingExplanation': 'يجب أن يتضمّن كل سؤال شرحًا.',
  'importIssueDuplicateOption': 'خيار إجابة مكرر «{detail}».',
  'subjectsCount': '{count} مواد',
  'subjectChaptersLectures': '{chapters} فصول، {lectures} محاضرات',
  'subjectChaptersCount': '{count} فصول',
  'chaptersTitle': 'الفصول',
  'chapterAdd': 'إضافة فصل',
  'chapterNewTitle': 'فصل جديد',
  'chapterEditTitle': 'تعديل الفصل',
  'chapterTitleLabel': 'عنوان الفصل',
  'chapterTitleRequired': 'أدخل عنوان الفصل',
  'chapterEdit': 'إعادة تسمية الفصل',
  'chapterDelete': 'حذف الفصل',
  'chapterDeleteTitle': 'حذف الفصل؟',
  'chapterDeleteBody': 'سيُحذف «{name}» ومحاضراته. ستبقى الأسئلة في المادة مع الحفاظ على تقدمك.',
  'chapterDeleted': 'تم حذف الفصل',
  'chapterSaved': 'تم حفظ الفصل',
  'chapterDefault': 'عام',
  'chapterNoChapters': 'لا توجد فصول بعد. أضف فصلًا لتنظيم هذه المادة إلى محاضرات.',
  'lectureAdd': 'إضافة محاضرة',
  'lectureNewTitle': 'محاضرة جديدة',
  'lectureEditTitle': 'تعديل المحاضرة',
  'lectureTitleLabel': 'عنوان المحاضرة',
  'lectureTitleRequired': 'أدخل عنوان المحاضرة',
  'lectureEdit': 'إعادة تسمية المحاضرة',
  'lectureDelete': 'حذف المحاضرة',
  'lectureDeleteTitle': 'حذف المحاضرة؟',
  'lectureDeleteBody': 'ستُحذف «{name}». ستبقى أسئلتها في المادة مع الحفاظ على تقدمك.',
  'lectureDeleted': 'تم حذف المحاضرة',
  'lectureSaved': 'تم حفظ المحاضرة',
  'lectureMeta': '{questions} سؤالًا، {terms} مصطلحًا',
  'lectureMetaQuestions': '{questions} سؤالًا',
  'lectureNoLectures': 'لا توجد محاضرات في هذا الفصل بعد.',
  'lectureManageQuestions': 'إدارة الأسئلة',
  'lectureQuestionsTitle': 'أسئلة هذه المحاضرة',
  'lectureQuestionsEmpty': 'لا توجد أسئلة مضافة إلى هذه المحاضرة بعد.',
  'lectureAddQuestions': 'إضافة أسئلة',
  'lectureQuestionsAssigned': 'تمت إضافة الأسئلة',
  'lectureQuestionsRemoved': 'تمت إزالة السؤال من المحاضرة',
  'lectureUnassignedCount': '{count} سؤالًا خارج المحاضرات',
  'lectureAddFromPdf': 'أضف محاضرة من ملف PDF',
  'lectureStudyEmpty': 'لا توجد أسئلة في هذه المحاضرة بعد.',
  'toolFlashcards': 'البطاقات',
  'toolErrors': 'دفتر الأخطاء',
  'toolNotes': 'ملاحظاتي',
  'toolTrueFalse': 'صح أو خطأ',
  'toolTerms': 'المصطلحات',
  'toolExam': 'امتحان مؤقت',
  'toolBookmarks': 'المحفوظات',
  'flashcardsTitle': 'البطاقات',
  'flashcardsOf': 'البطاقة {current} من {total}',
  'flashcardsFlip': 'اقلب البطاقة',
  'flashcardsShowFront': 'عرض الوجه',
  'flashcardsAnswer': 'الإجابة',
  'flashcardsRemembered': 'حفظتها',
  'flashcardsForgot': 'لم أحفظها',
  'flashcardsDoneTitle': 'اكتملت البطاقات',
  'flashcardsDoneBody': '{known} محفوظة، {unknown} تحتاج مراجعة',
  'flashcardsRestart': 'تدرّب مرة أخرى',
  'flashcardsEmpty': 'لا توجد أسئلة للتدرّب.',
  'errorsTitle': 'دفتر الأخطاء',
  'errorsSubtitle': '{count} أسئلة تحتاج مراجعة',
  'errorsMissedTimes': 'أخطأت {count} مرات',
  'errorsReviewAll': 'راجع أخطائي',
  'errorsEmptyTitle': 'لا توجد أخطاء بعد',
  'errorsEmptyBody': 'الأسئلة التي تخطئ فيها ستظهر هنا.',
  'notesTitle': 'ملاحظاتي',
  'notesNew': 'ملاحظة جديدة',
  'notesNewTitle': 'ملاحظة جديدة',
  'notesEditTitle': 'تعديل الملاحظة',
  'notesTitleLabel': 'العنوان',
  'notesBodyLabel': 'الملاحظة',
  'notesTitleRequired': 'أدخل عنوان الملاحظة',
  'notesSaved': 'تم حفظ الملاحظة',
  'notesDeleted': 'تم حذف الملاحظة',
  'notesDeleteTitle': 'حذف الملاحظة؟',
  'notesDeleteBody': 'ستُحذف «{name}».',
  'notesEmptyTitle': 'لا توجد ملاحظات بعد',
  'notesEmptyBody': 'اكتب ملاحظة لتتذكر القواعد والأفكار المهمة.',
  'bookmarksTitle': 'المحفوظات',
  'bookmarksSubtitle': '{count} سؤالًا محفوظًا',
  'bookmarksEmptyTitle': 'لا توجد محفوظات بعد',
  'bookmarksEmptyBody': 'اضغط على علامة الحفظ في أي سؤال ليظهر هنا.',
  'bookmarksStudy': 'ذاكر المحفوظات',
  'bookmarkAdd': 'حفظ السؤال',
  'bookmarkRemove': 'إزالة الحفظ',
  'bookmarkSaved': 'تم حفظ السؤال',
  'bookmarkRemoved': 'تمت إزالة الحفظ',
  'tfTitle': 'صح أو خطأ',
  'tfOf': 'السؤال {current} من {total}',
  'tfTrue': 'صح',
  'tfFalse': 'خطأ',
  'tfProposedAnswer': 'الإجابة المقترحة: {answer}',
  'tfCorrectFeedback': 'حكم صحيح',
  'tfIncorrectFeedback': 'حكم خاطئ',
  'tfNext': 'التالي',
  'tfFinish': 'إنهاء',
  'tfDoneTitle': 'اكتمل تدريب صح أو خطأ',
  'tfScore': '{correct} من {total} أحكام صحيحة',
  'tfEmpty': 'لا توجد أسئلة للتدرّب.',
  'tfRestart': 'تدرّب مرة أخرى',
  'examTitle': 'امتحان مؤقت',
  'examQuestionOf': 'السؤال {current} من {total}',
  'examTimeRemaining': 'الوقت المتبقي',
  'examNext': 'التالي',
  'examPrevious': 'السابق',
  'examFinish': 'إنهاء الامتحان',
  'examSubmitRemaining': 'تسليم، بقي {count} دون إجابة',
  'examFinishTitle': 'إنهاء الامتحان؟',
  'examFinishBody': 'أجبت عن {answered} من {total} سؤالًا. ستُحسب الأسئلة غير المجابة خاطئة.',
  'examFinishConfirm': 'إنهاء',
  'examSetupTitle': 'امتحان مؤقت',
  'examSetupQuestions': 'عدد الأسئلة',
  'examSetupDuration': 'المدة',
  'examSetupAll': 'الكل',
  'examMinutes': '{count} دقيقة',
  'examStart': 'ابدأ الامتحان',
  'examNoQuestions': 'لا توجد أسئلة متاحة للامتحان.',
  'examResultsTitle': 'نتيجتك',
  'examResultsSubtitle': '{correct} من {total} إجابة صحيحة',
  'examByTopic': 'حسب الموضوع',
  'examReviewWrong': 'راجع الإجابات الخاطئة',
  'examStrong': 'قوي',
  'examGood': 'جيد',
  'examNeedsReview': 'يحتاج مراجعة',
  'examDone': 'تم',
  'examUnanswered': '{count} بدون إجابة',
  'termsTitle': 'المصطلحات',
  'termsPractice': 'تدرّب على المصطلحات',
  'termNew': 'مصطلح جديد',
  'termNewTitle': 'مصطلح جديد',
  'termEditTitle': 'تعديل المصطلح',
  'termArLabel': 'المصطلح بالعربية',
  'termEnLabel': 'المصطلح بالإنجليزية',
  'termNoteLabel': 'ملاحظة (اختياري)',
  'termRequired': 'أدخل المصطلح باللغتين',
  'termSaved': 'تم حفظ المصطلح',
  'termDeleted': 'تم حذف المصطلح',
  'termDeleteTitle': 'حذف المصطلح؟',
  'termDeleteBody': 'سيُحذف «{name}».',
  'termsEmptyTitle': 'لا توجد مصطلحات بعد',
  'termsEmptyBody': 'أضف مصطلحات إنجليزية/عربية لتتدرّب على كتابتها.',
  'termsCount': '{count} مصطلحًا',
  'termsPracticeTitle': 'كتابة المصطلحات',
  'termsPracticeSubtitle': 'اكتب بـ{language} — {current} من {total}',
  'termsLanguageEnglish': 'الإنجليزية',
  'termsLanguageArabic': 'العربية',
  'termsYourAnswer': 'إجابتك',
  'termsCheck': 'تحقّق من التهجئة',
  'termsCorrectSpelling': 'التهجئة الصحيحة',
  'termsWrongPositions': 'راجع الحروف: {letters}',
  'termsCorrect': 'تهجئة صحيحة!',
  'termsNextTerm': 'المصطلح التالي',
  'termsFinish': 'إنهاء',
  'termsCompleteTitle': 'اكتمل تدريب المصطلحات',
  'termsScore': '{correct} من {total} صحيحة',
  'termsRestart': 'تدرّب مرة أخرى',
  'termsEmptyPractice': 'لا توجد مصطلحات للتدرّب.',
  'termsSwitchDirection': 'تبديل لغة الكتابة',
  'homeReadinessLabel': 'جاهزيتك للامتحان {percent}',
  'homeTodayReview': 'مراجعة اليوم',
  'homeDueQuestions': '{count} سؤالًا تنتظرك',
  'homeDueWrong': '{count} منها أخطأت فيها سابقًا',
  'homeStartReview': 'ابدأ المراجعة',
  'homeNoDueTitle': 'لا شيء للمراجعة الآن',
  'homeNoDueBody': 'أنجزت كل شيء! راجع أي مادة أو أضف أسئلة جديدة.',
  'homeReadinessTitle': 'الجاهزية للامتحان',
  'homeAllSubjects': 'كل المواد',
  'homeWeakTopics': 'الموضوعات الضعيفة',
  'progressTitle': 'تقدمك',
  'progressLast7': 'آخر 7 أيام',
  'progressMasteryTitle': 'الإتقان',
  'progressMasterySubtitle': 'الأسئلة المتقنة',
  'progressWeakTopicsEmpty': 'لا توجد موضوعات ضعيفة بعد — واصل التقدم.',
  'progressWeakTopicMeta': '{wrong} محاولات خاطئة',
  'progressMoreStats': 'مزيد من الإحصاءات',
  'progressReviewTopic': 'تدرّب على هذا الموضوع',
  'aiSection': 'الذكاء الاصطناعي',
  'aiProvider': 'مزود الذكاء الاصطناعي',
  'aiProviderGemini': 'Gemini',
  'aiProviderDesc': 'يُستخدم لتوليد الأسئلة من محاضرات PDF.',
  'aiApiKey': 'مفتاح API',
  'aiApiKeyNotSet': 'غير محدد',
  'aiApiKeyDesc': 'يُحفظ بأمان على هذا الجهاز فقط.',
  'aiApiKeyHint': 'الصق مفتاح API',
  'aiApiKeyRequired': 'أدخل مفتاح API',
  'aiApiKeySaved': 'تم حفظ مفتاح API بأمان',
  'aiApiKeyRemoved': 'تم حذف مفتاح API',
  'aiChangeKey': 'تغيير المفتاح',
  'aiRemoveKey': 'إزالة المفتاح',
  'aiProviderSettingsTitle': 'إعدادات المزود',
  'aiModelLabel': 'النموذج',
  'aiModelRequired': 'أدخل اسم النموذج',
  'aiProviderSaved': 'تم تحديث المزود',
  'aiTestConnection': 'اختبر الاتصال',
  'aiTesting': 'جارٍ الاختبار…',
  'aiTestSuccess': 'نجح الاتصال',
  'aiTestFailed': 'فشل الاتصال: {reason}',
  'aiErrorMissingKey': 'أضف مفتاح API أولًا.',
  'aiErrorInvalidKey': 'تم رفض مفتاح API.',
  'aiErrorQuota': 'تم بلوغ حد الاستخدام لدى المزود.',
  'aiErrorNetwork': 'تعذر الوصول إلى المزود. تحقق من الاتصال.',
  'aiErrorServer': 'حدث خطأ في خادم المزود.',
  'aiErrorEmpty': 'أعاد المزود استجابة فارغة.',
  'aiErrorRequest': 'رفض المزود الطلب.',
  'aiErrorInvalidJson': 'الاستجابة ليست بنك أسئلة KQ2 صالحًا.',
  'uploadTitle': 'محاضرة جديدة',
  'uploadSubtitle': 'ولّد أسئلة من ملف PDF',
  'uploadPickPdf': 'اختر ملف المحاضرة',
  'uploadChangePdf': 'تغيير الملف',
  'uploadNoPdf': 'لم يُختر ملف',
  'uploadQuestionCount': 'عدد الأسئلة',
  'uploadDifficulty': 'الصعوبة',
  'uploadLectureTitle': 'عنوان المحاضرة',
  'uploadLectureTitleRequired': 'أدخل عنوان المحاضرة',
  'uploadChapter': 'الفصل',
  'uploadChapterDefault': 'عام',
  'uploadGenerate': 'ولّد الأسئلة',
  'uploadGenerating': 'جارٍ توليد الأسئلة…',
  'uploadReadingPdf': 'جارٍ قراءة ملف PDF…',
  'uploadNeedsKeyTitle': 'مطلوب مفتاح الذكاء الاصطناعي',
  'uploadNeedsKeyBody': 'أضف مفتاح Gemini API في الإعدادات أولًا.',
  'uploadOpenSettings': 'فتح الإعدادات',
  'uploadPdfMissing': 'اختر ملف PDF أولًا.',
  'uploadPickFailed': 'تعذرت قراءة الملف المحدد.',
  'uploadPdfTooLarge': 'ملف PDF كبير جدًا (الحد الأقصى 10 ميجابايت).',
  'uploadGenerationFailed': 'فشل توليد الأسئلة: {reason}',
  'reviewTitle': 'راجع قبل الحفظ',
  'reviewLectureSubtitle': 'من محاضرة: {name}',
  'reviewProviderLine': '{provider} · {count} سؤالًا، صعوبة {difficulty}',
  'reviewQuestionOf': 'السؤال {current} من {total}',
  'reviewAccept': 'اعتمد السؤال',
  'reviewSave': 'احفظ الأسئلة',
  'reviewEdit': 'تعديل',
  'reviewDelete': 'حذف',
  'reviewEditTitle': 'تعديل السؤال',
  'reviewQuestionTextLabel': 'نص السؤال',
  'reviewOptionLabel': 'الخيار {index}',
  'reviewCorrectLabel': 'الإجابة الصحيحة',
  'reviewExplanationLabel': 'الشرح',
  'reviewTextRequired': 'أدخل نص السؤال',
  'reviewOptionsRequired': 'يجب ملء جميع الخيارات',
  'reviewExplanationRequired': 'أدخل الشرح',
  'reviewNoQuestionsTitle': 'لم تبق أسئلة',
  'reviewNoQuestionsBody': 'ارجع وولّد الأسئلة مرة أخرى.',
  'reviewSaved': 'تم حفظ المحاضرة مع {count} سؤالًا',
  'reviewSaveFailed': 'تعذر حفظ المحاضرة.',
  'reviewCorrectTag': 'الإجابة الصحيحة',
  'tfManagerTitle': 'أسئلة صح أو خطأ',
  'tfNew': 'سؤال صح أو خطأ جديد',
  'tfEditTitle': 'تعديل سؤال صح أو خطأ',
  'tfStatementLabel': 'العبارة',
  'tfStatementRequired': 'أدخل العبارة',
  'tfCorrectAnswerLabel': 'الإجابة الصحيحة',
  'tfSaved': 'تم حفظ السؤال',
  'tfDeleted': 'تم حذف السؤال',
  'tfDeleteTitle': 'حذف السؤال؟',
  'tfDeleteBody': 'سيُخفى السؤال من التدريب مع الاحتفاظ بسجله.',
  'tfEmptyTitle': 'لا توجد أسئلة صح أو خطأ بعد',
  'tfEmptyBody': 'أنشئ عبارة بإجابة صح أو خطأ مع الشرح.',
  'tfStart': 'ابدأ التدريب',
  'tfManage': 'إدارة الأسئلة',
  'tfAdd': 'إضافة سؤال',
  'tfSourceSubject': 'اختر المادة',
  'toolsTitle': 'أدوات الدراسة',
  'subjectPickerTitle': 'اختر المادة',
  'subjectPickerAll': 'كل المواد',
  'subjectPickerAllDesc': 'اجمع المحتوى من كل المواد؛ يحتفظ كل عنصر بمادته الأصلية.',
  'homeToolsTitle': 'أدوات الدراسة',
  'toolSmartReview': 'المراجعة الذكية',
  'flashcardsManage': 'إدارة البطاقات',
  'flashcardsCustomTitle': 'بطاقاتي',
  'flashcardsCustomEmpty': 'لا توجد بطاقات مخصصة بعد.',
  'flashcardsCustomEmptyBody': 'أنشئ بطاقاتك الخاصة بالوجه والظهر؛ ستظهر في التدريب مع حفظ تقدمك.',
  'flashcardAdd': 'بطاقة جديدة',
  'flashcardEditTitle': 'تعديل البطاقة',
  'flashcardFrontLabel': 'الوجه (سؤال/مقدمة)',
  'flashcardBackLabel': 'الظهر (الإجابة)',
  'flashcardExplanationLabel': 'الشرح (اختياري)',
  'flashcardFrontRequired': 'أدخل وجه البطاقة',
  'flashcardBackRequired': 'أدخل ظهر البطاقة',
  'flashcardSaved': 'تم حفظ البطاقة',
  'flashcardDeleted': 'تم حذف البطاقة',
  'flashcardDeleteTitle': 'حذف البطاقة؟',
  'flashcardDeleteBody': 'ستُحذف البطاقة وسجل مراجعتها.',
  'flashcardSourceSubject': 'اختر المادة',
  'flashcardStatsLine': '{known} محفوظة · {unknown} للمراجعة',
  'flashcardAutoSection': 'من أسئلتك',
  'settingsJsonTools': 'إدارة JSON والبيانات',
  'settingsJsonToolsDesc': 'حذف أسئلة عبر JSON، وتصدير/استيراد مادة، واستعادة النسخ الاحتياطية.',
  'jsonToolsTitle': 'البيانات وJSON',
  'jsonSectionInput': 'إدخال المحتوى',
  'jsonSectionOutput': 'إخراج المحتوى',
  'jsonSectionMaintenance': 'الصيانة',
  'jsonHubPasteTitle': 'لصق JSON',
  'jsonHubPasteSubtitle': 'تحقق ومعاينة قبل الحفظ',
  'jsonHubImportFileTitle': 'استيراد ملف',
  'jsonHubImportFileSubtitle': 'إضافة دون حذف الموجود',
  'jsonHubCopyTemplateTitle': 'نسخ القالب الفارغ',
  'jsonHubCopyTemplateSubtitle': 'الحقول والبنية فقط',
  'jsonHubBankContentTitle': 'نسخ كل محتوى البنك',
  'jsonHubBankContentSubtitle': 'جميع الأسئلة بصيغة JSON',
  'jsonHubExportFileTitle': 'تصدير ملف',
  'jsonHubExportFileSubtitle': 'حفظ البنك كملف JSON',
  'jsonHubDeleteCodesTitle': 'حذف بالرموز',
  'jsonHubDeleteCodesSubtitle': 'معاينة ثم تأكيد',
  'jsonHubTemplateCopied': 'نُسخ القالب إلى الحافظة',
  'jsonHubExportFileSaved': 'حُفظ الملف',
  'jsonHubImportFileUnreadable': 'تعذرت قراءة الملف المختار.',
  'jsonHubChooseBank': 'اختر المادة',
  'jsonDeleteTitle': 'حذف أسئلة عبر JSON',
  'jsonDeleteDesc': 'الصق قائمة معرّفات دقيقة لمادة واحدة. ستُخفى الأسئلة مع الحفاظ على سجلها.',
  'jsonDeleteHint': '{"format":"KHIARATI_DELETE_V1","questionIds":["1","2"]}',
  'jsonDeleteValidate': 'معاينة الحذف',
  'jsonDeleteConfirm': 'حذف الأسئلة المحددة',
  'jsonDeletePreviewTitle': 'معاينة الحذف',
  'jsonDeleteFound': 'الأسئلة المطابقة: {count}',
  'jsonDeleteUnknown': 'معرّفات غير معروفة: {count}',
  'jsonDeleteInvalid': 'مدخلات غير صالحة: {count}',
  'jsonDeleteWrong': 'معرّفات خارج المادة المحددة: {count}',
  'jsonDeleteEmpty': 'لا توجد أسئلة صالحة للحذف.',
  'jsonDeleteDone': 'تم حذف {count} سؤالًا (مع الحفاظ على السجل)',
  'jsonDeleteConfirmTitle': 'حذف {count} سؤالًا؟',
  'jsonDeleteConfirmBody': 'ستُخفى الأسئلة من الدراسة والقوائم. تُحفظ المحاولات والإحصاءات والسجل.',
  'jsonInvalidFormat': 'صيغة JSON غير صالحة.',
  'jsonDeleteFormatError': 'يجب أن تكون الصيغة KHIARATI_DELETE_V1 مع قائمة questionIds.',
  'jsonDeleteChooseBank': 'اختر مادة أولًا.',
  'jsonExportTitle': 'تصدير مادة كـ JSON',
  'jsonExportDesc': 'ينشئ مستند KHIARATI_BANK_V1 قابلًا للنقل وإعادة الاستيراد.',
  'jsonExportAction': 'تصدير المادة',
  'jsonExportCopied': 'تم نسخ JSON المادة إلى الحافظة',
  'jsonImportTitle': 'استيراد JSON مادة',
  'jsonImportDesc': 'الصق تصدير KHIARATI_BANK_V1 لمعاينته ودمجه بأمان.',
  'jsonImportValidate': 'معاينة الاستيراد',
  'jsonImportCommit': 'دمج المادة المستوردة',
  'jsonImportPreviewTitle': 'معاينة الاستيراد',
  'jsonImportNewQuestions': 'أسئلة جديدة: {count}',
  'jsonImportExisting': 'أسئلة موجودة مطابقة: {count}',
  'jsonImportConflicts': 'معرّفات متعارضة (سيتم تجاوزها): {count}',
  'jsonImportInvalid': 'مدخلات غير صالحة: {count}',
  'jsonImportDone': 'تم الاستيراد: {added} مضاف، {skipped} متجاوز، {conflicts} متعارض',
  'jsonImportNothing': 'لا يوجد جديد للاستيراد.',
  'settingsRestorePreviewTitle': 'معاينة الاستعادة',
  'settingsRestoreMerge': 'استعادة (دمج آمن)',
  'settingsRestoreNewRows': 'سجلات جديدة: {count}',
  'settingsRestoreExisting': 'سجلات موجودة مطابقة: {count}',
  'settingsRestoreConflicts': 'سجلات متعارضة (سيتم تجاوزها): {count}',
  'settingsRestoreReport': 'تمت استعادة {added} سجلًا جديدًا؛ تم تجاوز {existing} مطابق و{conflicts} متعارض.',
  'settingsRestoreInvalid': 'النسخة الاحتياطية غير صالحة: {reason}',
  'settingsRestorePickFile': 'اختر ملف النسخة الاحتياطية',
  'settingsRestoreFileUnreadable': 'تعذرت قراءة الملف المحدد.',
  'examRecentTitle': 'الامتحانات الأخيرة',
  'examNoHistory': 'لا توجد امتحانات سابقة بعد.',
  'settingsBackupFileSaved': 'تم حفظ ملف النسخة الاحتياطية',
  'aiExplain': 'اشرح بالذكاء الاصطناعي',
  'aiGeneratedNotice': 'تم التوليد بواسطة الذكاء الاصطناعي — تحقق من المادة المصدر.',
  'aiErrorModelNotFound': 'النموذج المحدد غير متاح لمفتاح API أو المشروع الحالي.',
  'aiErrorPermissionDenied': 'تم رفض الإذن: قد لا تكون واجهة Generative Language API مفعّلة لهذا المشروع أو أن المفتاح مقيّد.',
  'aiErrorUnsupportedModel': 'النموذج المحدد غير مدعوم في هذا التطبيق. اختر نموذجًا موثّقًا من الإعدادات.',
  'aiErrorMalformed': 'أعاد المزود استجابة غير صالحة.',
  'aiErrorBlocked': 'تم حظر الطلب أو الاستجابة بواسطة عوامل الأمان لدى المزود.',
  'aiErrorIncomplete': 'توقفت استجابة النموذج قبل اكتمالها.',
  'aiErrorInvalidJsonSummary': 'الاستجابة ليست بنك أسئلة KQ2 صالحًا ({valid} صالح، {invalid} غير صالح).',
  'aiValidateKey': 'التحقق من مفتاح API',
  'aiTestModel': 'اختبار توليد النموذج المحدد',
  'aiKeyValidSuccess': 'مفتاح API صالح.',
  'aiKeyValidationFailed': 'فشل التحقق من مفتاح API: {reason}',
  'aiModelGenerationSuccess': 'ولّد النموذج المحدد استجابة صالحة.',
  'aiModelGenerationFailed': 'فشل اختبار توليد النموذج: {reason}',
  'aiModelUnsupportedStored': 'النموذج المحفوظ غير مدعوم. اختر نموذجًا موثّقًا.',
  'aiGenerationTitle': 'توليد الأسئلة بالذكاء الاصطناعي',
  'aiGenerationIntro': 'اختر مادة ونوع سؤال واحدًا وعددًا مخصصًا ومستوى صعوبة ولغة الإخراج. ينشئ التطبيق بنكًا خاصًا بهذا النوع داخل المادة تلقائيًا أو يعيد استخدامه.',
  'aiMaterial': 'المادة الدراسية',
  'aiSelectMaterial': 'اختر مادة',
  'aiNewMaterial': 'مادة جديدة',
  'aiNewMaterialHint': 'أنشئ مادة للبدء',
  'aiMaterialTitleRequired': 'أدخل اسم المادة',
  'aiQuestionType': 'نوع السؤال',
  'aiTypeMultipleChoice': 'اختيار من متعدد',
  'aiTypeTrueFalse': 'صح أو خطأ',
  'aiTypeFillBlank': 'أكمل الفراغ',
  'aiTypeQuestionAnswer': 'سؤال وجواب',
  'aiTypeTranslation': 'استخراج المصطلحات الإنجليزية',
  'aiTypeDefinitions': 'التعريفات والمصطلحات',
  'aiTypeUnderstanding': 'الفهم والتحليل',
  'aiQuestionCount': 'عدد الأسئلة',
  'aiCountHint': 'أدخل أي عدد من {min} إلى {max}؛ تُولَّد الطلبات الكبيرة على دفعات.',
  'aiCountInvalid': 'أدخل عددًا صالحًا للأسئلة',
  'aiDifficulty': 'مستوى الصعوبة',
  'aiOutputLanguage': 'لغة الإخراج',
  'aiStudySource': 'محتوى الدراسة',
  'aiSourcePdf': 'ملف PDF',
  'aiSourceText': 'لصق نص',
  'aiPickPdf': 'اختر ملف PDF',
  'aiPdfLimit': 'الحد الأقصى {mb} ميغابايت',
  'aiPasteContent': 'الصق المادة الدراسية هنا',
  'aiSourceMissing': 'قدّم محتوى الدراسة أولًا',
  'aiSourceTooLarge': 'الملف المحدد كبير جدًا',
  'aiLectureTitle': 'عنوان المحاضرة / التمرين',
  'aiLectureTitleHint': 'مثال: محاضرة الأحياء ١',
  'aiLectureTitleRequired': 'أدخل عنوان المحاضرة أو التمرين',
  'aiTranslationDirection': 'اتجاه الترجمة',
  'aiSourceLanguage': 'لغة المصدر',
  'aiTargetLanguage': 'اللغة الهدف',
  'aiSettingsSummary': 'ملخص إعدادات التوليد',
  'aiStartGeneration': 'ابدأ التوليد',
  'aiGenerating': 'جارٍ التحضير…',
  'aiGenerationAlreadyRunning': 'توجد عملية توليد قيد التنفيذ لهذه المادة وهذا النوع. تابعها من القائمة أعلاه.',
  'aiGenerationResumeTitle': 'عمليات غير مكتملة',
  'aiResumeProgress': 'حُفظ {generated} من {requested}',
  'aiResumeButton': 'متابعة',
  'aiGenerationMissingKey': 'أضف مفتاح Gemini API في الإعدادات أولًا.',
  'aiGenerationProgressTitle': 'جارٍ توليد الأسئلة',
  'aiGenerationElapsed': 'الوقت المنقضي',
  'aiGenerationRequested': 'المطلوب',
  'aiGenerationGenerated': 'المُولَّد',
  'aiGenerationBatches': 'الدفعات المكتملة',
  'aiGenerationPages': 'الصفحات',
  'aiGenerationPagesCompleted': 'الصفحات المكتملة',
  'aiGenerationPagesSkipped': 'الصفحات المتخطاة',
  'aiGenerationPagesFailed': 'الصفحات الفاشلة',
  'aiGenerationMetricsTitle': 'مقاييس التوليد (للاختبار)',
  'aiGenerationTimeToFirstQuestion': 'الوقت حتى أول سؤال',
  'aiGenerationTotalTime': 'الوقت الكلي',
  'aiGenerationRequests': 'الطلبات',
  'aiGenerationInputTokens': 'توكنات الإدخال',
  'aiGenerationOutputTokens': 'توكنات الإخراج',
  'aiGenerationThinkingTokens': 'توكنات التفكير',
  'aiGenerationCachedTokens': 'التوكنات المخزنة مؤقتًا',
  'aiGenerationRejectedReasons': 'أسباب الرفض',
  'aiGenerationNone': 'لا شيء',
  'aiGenerationReasonDuplicate': 'مكرر',
  'aiGenerationReasonInvalid': 'غير صالح',
  'aiGenerationReasonInsufficient': 'محتوى غير كافٍ',
  'aiGenerationReasonMismatch': 'عدم تطابق في التحقق',
  'aiGenerationReasonAmbiguous': 'إجابة غامضة',
  'aiGenerationReasonUnsupported': 'غير مدعومة من المصدر',
  'aiGenerationReasonVerifierFailure': 'فشل التحقق',
  'aiGenerationDraftsChecking': '{count} مسودات قيد التحقق',
  'aiPipelineMode': 'نمط التوليد',
  'aiPipelineAccurate': 'دقيق (موصى به)',
  'aiPipelineAccurateDesc': 'فحوص محلية مع تحقق مستقل من الإجابة بواسطة النموذج.',
  'aiPipelineFast': 'سريع',
  'aiPipelineFastDesc': 'فحوص محلية فقط دون تحقق من النموذج.',
  'aiPipelineBatch': 'الدفعات القديم (للمقارنة)',
  'aiPipelineBatchDesc': 'مسار التوليد بالدفعات السابق للسماح بالمقارنة جنبًا إلى جنب.',
  'aiGenerationPipelineMode': 'النمط: {mode}',
  'aiGenerationRejectedCount': 'المرفوضة',
  'aiExportReviewSample': 'تصدير عينة من 30 سؤالًا',
  'aiExportReviewSampleCopied': 'نُسخت عينة المراجعة إلى الحافظة.',
  'aiExportReviewSampleSaved': 'حُفظت عينة المراجعة.',
  'aiExportReviewSampleFailed': 'تعذّر تصدير عينة المراجعة.',
  'aiGenerationModel': 'النموذج: {model}',
  'aiGenerationDoNotClose': 'التوليد قيد التنفيذ. أبقِ هذه الشاشة مفتوحة؛ تُحفظ الدفعات الناجحة إذا فشلت العملية.',
  'aiGenerationFailed': 'توقف التوليد',
  'aiGenerationRetry': 'متابعة',
  'aiGenerationCompletedTitle': 'اكتمل التوليد',
  'aiGenerationCompletedBody': 'حُفظ {count} سؤالًا جديدًا في «{bank}».',
  'aiGenerationPartialBody': 'حُفظ {generated} من {requested} سؤالًا مطلوبًا. لم يدعم المصدر المزيد من الأسئلة الفريدة.',
  'aiGenerationOpenBank': 'افتح البنك',
  'aiGenerationDuplicatesRejected': 'رُفض {count} مرشحًا مكررًا ولم يُحتسب.',
  'aiGenerationInvalidResponse': 'فشل التحقق من استجابة النموذج.',
  'aiGenerationDuplicatesOnly': 'لم يمكن توليد أسئلة جديدة غير مكررة من هذا المصدر.',
  'aiGenerationMissingSource': 'مصدر الدراسة مفقود.',
  'aiErrorKnowledgeMap': 'تعذّر قراءة صفحات المصدر وبناء خريطة المعرفة.',
  'aiGenerationSourceTooLarge': 'مصدر الدراسة كبير جدًا.',
  'aiGenerationInterrupted': 'قوطعت العملية قبل اكتمالها.',
  'aiGenerationMissingTitle': 'العملية غير موجودة',
  'aiGenerationMissingBody': 'عملية التوليد هذه لم تعد متاحة.',
  'aiStageReceiving': 'استلام محتوى الدراسة',
  'aiStagePreparing': 'استخراج النص وإعداده',
  'aiStageAnalyzing': 'تحليل المحتوى التعليمي',
  'aiStageIdentifying': 'تحديد المعلومات المهمة',
  'aiStageGenerating': 'توليد الأسئلة',
  'aiStageValidating': 'التحقق من الأسئلة والإجابات',
  'aiStageSaving': 'حفظ بنك الأسئلة',
  'materialsTitle': 'المواد',
  'materialsCount': '{count} مادة',
  'materialsSearchHint': 'ابحث في المواد',
  'materialsEmptyTitle': 'لا توجد مواد بعد',
  'materialsEmptyBody': 'أنشئ مادة أو استورد أسئلة للبدء.',
  'materialsCreated': 'تم إنشاء المادة',
  'materialsRenameTitle': 'إعادة تسمية المادة',
  'materialsBankCount': '{count} بنك',
  'materialsTypeSummary': '{count} أنواع أسئلة',
  'materialsBanksTitle': 'بنوك الأسئلة',
  'materialsNoBanksTitle': 'لا توجد بنوك في هذه المادة بعد',
  'materialsNoBanksBody': 'أنشئ بنكًا لنوع واحد أو ولّد بنكًا بالذكاء الاصطناعي.',
  'materialsTypeBankExists': 'هذه المادة لديها بنك لهذا النوع من الأسئلة بالفعل.',
  'aiTypeFlashcards': 'بطاقات تعليمية',
  'workspaceSourceTitle': 'مصدر الدراسة',
  'workspaceSourceText': 'الصق نص الدراسة',
  'workspaceAddPdf': 'إضافة / استبدال PDF',
  'workspaceAddText': 'إضافة / تعديل النص',
  'workspaceNoSource': 'لا يوجد مصدر دراسة بعد. أضف ملف PDF أو الصق نصًا لبدء توليد الموارد.',
  'workspaceSourceSaved': 'تم حفظ مصدر الدراسة',
  'workspaceAssistantTitle': 'مساعد الذكاء الاصطناعي',
  'workspaceAssistantBody': 'ولّد موارد تعليمية مباشرة من مصدر مساحة العمل هذه.',
  'workspaceQuestionBanks': 'بنوك الأسئلة',
  'workspaceFlashcardCollections': 'مجموعات البطاقات التعليمية',
  'workspaceNoFlashcards': 'لا توجد مجموعات بطاقات بعد. أنشئ مجموعة أو ولّد بطاقات بالذكاء الاصطناعي.',
  'workspaceNewCollection': 'مجموعة جديدة',
  'workspaceReviewTools': 'الدراسة والمراجعة',
  'workspaceReviewBody': 'افتح بنوكك ومجموعاتك للدراسة ومراجعة الأخطاء ومتابعة الإتقان.',
  'workspaceOpenBanks': 'إدارة البنوك',
  'workspaceExport': 'تصدير مساحة العمل',
  'workspaceExportCopied': 'نُسخ JSON الخاص بمساحة العمل إلى الحافظة',
  'workspaceTabOverview': 'نظرة عامة',
  'workspaceTabSources': 'المصادر',
  'workspaceTabTools': 'الأدوات',
  'workspaceTabGroups': 'المجموعات',
  'workspaceTabAssistant': 'المساعد',
  'workspaceTabProgress': 'التقدم',
  'workspaceToolSubtitle': 'توليد بالذكاء الاصطناعي',
  'workspaceContextLine': 'المادة: {material}. السياق: {source}.',
  'workspaceSourceTextType': 'نص مكتوب',
  'workspaceSourcePdfType': 'ملف PDF',
  'workspaceAssistantWhat': 'ماذا تريد؟',
  'workspaceAssistantGenerateQuestions': 'ولّد أسئلة',
  'workspaceAssistantGenerateFlashcards': 'أنشئ بطاقات',
  'answerPracticeTitle': 'تدريب الإجابات',
  'answerAddQuestion': 'إضافة سؤال',
  'answerEditQuestion': 'تعديل السؤال',
  'answerEmptyTitle': 'لا توجد أسئلة بعد',
  'answerEmptyBody': 'أضف سؤالًا يدويًا أو ولّد أسئلة من مصدر مساحة العمل بالذكاء الاصطناعي.',
  'answerDeleteTitle': 'حذف السؤال؟',
  'answerDeleteBody': 'سيُخفى السؤال مع الاحتفاظ بسجله لسلامة النسخ الاحتياطي والإحصاءات.',
  'answerQuestionLabel': 'السؤال / العبارة',
  'answerCorrectLabel': 'الإجابة الصحيحة',
  'answerAcceptedLabel': 'إجابات بديلة مقبولة (مفصولة بفاصلة)',
  'answerExplanationLabel': 'الشرح (اختياري)',
  'answerRequiredError': 'أدخل السؤال والإجابة الصحيحة',
  'answerTypeHint': 'اكتب إجابتك أو اعرض الإجابة',
  'answerCheck': 'تحقق من الإجابة',
  'answerShow': 'اعرض الإجابة',
  'answerAcceptedPrefix': 'تُقبل أيضًا: {answers}',
  'answerSessionDone': '{correct} من {total} صحيحة',
  'keySetupTitle': 'إعداد Gemini',
  'keySetupHint': 'مفتاح Gemini API مطلوب لتوليد الأسئلة بالذكاء الاصطناعي.',
  'keySetupStepsTitle': 'ثلاث خطوات',
  'keySetupStepsBody': 'افتح الصفحة الرسمية، أنشئ مفتاحًا وانسخه، ثم ارجع وألصقه هنا.',
  'keySetupOpenStudio': 'إنشاء مفتاح Gemini',
  'keySetupKeyLabel': 'مفتاح Gemini API',
  'keySetupPaste': 'لصق من الحافظة',
  'keySetupSave': 'حفظ المفتاح',
  'keySetupRequired': 'أدخل مفتاح Gemini أولًا',
  'keySetupUrlError': 'تعذر فتح الرابط: aistudio.google.com/apikey',
  'v2GenerateQuestions': 'توليد أسئلة',
  'v2HomeStartTitle': 'ابدأ أول بنك',
  'v2HomeStartBody': 'سمِّ المادة، أضف مصدراً، اختر النوع',
  'v2HomeLastWorked': 'آخر ما عملت عليه',
  'v2HomeIncomplete': 'غير المكتملة',
  'v2BankIncomplete': 'غير مكتمل: {made} من {target}',
  'v2BankUntested': '{count} عنصر، لم يُختبر',
  'v2BankMastery': 'الإتقان {percent}%',
  'v2SubjectsCount': '{count} مادة',
  'v2BanksStored': '{count} بنك محفوظ',
  'v2SubjectTileInfo': '{banks} بنك، {sources} مصدر',
  'v2SubjectInfoSource': '{sources} مصدر',
  'v2NewSubject': 'مادة جديدة',
  'v2NewSubjectTitle': 'اسم المادة',
  'v2StepOf': 'الخطوة {step} من {total}',
  'v2SubjectNameHint': 'مثلاً: الكيمياء العامة',
  'v2Next': 'التالي',
  'v2SourcesTitle': 'المصادر',
  'v2SourcesHint': 'اختر مصدراً أو أكثر',
  'v2ImportSource': 'استيراد مصدر',
  'v2ImportSourceSubtitle': 'PDF أو نص',
  'v2AddSource': 'إضافة مصدر',
  'v2NoSources': 'لا توجد مصادر بعد',
  'v2SourceTextTitle': 'إضافة مصدر نصي',
  'v2SourceTitleLabel': 'عنوان المصدر',
  'v2SourceTextLabel': 'نص المصدر',
  'v2SourceTextHint': 'الصق محتوى المادة هنا',
  'v2SourceContentRequired': 'أدخل نص المصدر',
  'v2SourcePdfOnlyOne': 'اختر مصدر PDF واحدًا فقط لهذه العملية',
  'v2SourceFileMissing': 'تعذر قراءة ملف PDF المحدد',
  'v2WhatGenerate': 'ماذا تريد أن تولّد؟',
  'v2GenerateAction': 'توليد',
  'v2ChooseSubject': 'لأي مادة؟',
  'v2BankName': 'اسم البنك',
  'v2BankNameRequired': 'أدخل اسم البنك',
  'v2Count': 'العدد',
  'v2Difficulty': 'الصعوبة',
  'v2Easy': 'سهل',
  'v2Medium': 'متوسط',
  'v2Hard': 'صعب',
  'v2StartGeneration': 'ابدأ التوليد',
  'v2SelectedSources': 'المصادر المختارة: {count}',
  'v2SubjectQuestions': 'الأسئلة',
  'v2KindBankCount': '{count} بنك',
  'v2OtherOptions': 'خيارات أخرى',
  'v2SubjectStats': 'إحصاءات المادة',
  'v2OpenWorkspace': 'أدوات المادة وإدارتها',
  'v2NoBankYet': 'لا يوجد بنك بعد',
  'v2CreateFirstBank': 'أنشئ أول بنك من مصادرك',
  'v2CreateNew': 'إنشاء جديد',
  'v2StatsSubjectAccuracy': 'الدقة',
  'v2StatsCorrect': 'إجابات صحيحة',
  'v2StatsWrong': 'إجابات خاطئة',
  'v2StatsSaved': 'أسئلة محفوظة',
  'v2GenerationTitle': 'التوليد',
  'v2GenerationCompleteTitle': 'اكتمل البنك',
  'v2Stop': 'إيقاف مؤقت',
  'v2Resume': 'متابعة',
  'v2Done': 'تم',
  'v2GenerationBatchLog': 'ولّدت {count} وحفظتها ({generated} من {requested})',
  'v2GenerationProgressOf': '{generated} من {target}',
  'aiGenerationStop': 'إيقاف مؤقت',
  'aiGenerationStoppedTitle': 'تم الإيقاف المؤقت',
  'aiGenerationStoppedBody': 'حُفظت الدفعات السابقة. اضغط «متابعة» لمتابعة التوليد من حيث توقف، أو «إلغاء وحفظ» لإنهاء العملية مع الاحتفاظ بالمحفوظ.',
  'aiGenerationStopping': 'جارٍ الإيقاف المؤقت…',
  'aiGenerationPausedStatus': 'متوقف مؤقتًا',
  'keySetupKeyHint': 'ألصق مفتاح Gemini هنا',
  'keySetupSaved': 'تم حفظ المفتاح بنجاح',
  'homeContinueLearning': 'متابعة التعلم',
  'homeNoBankTitle': 'لا يوجد بنك لمتابعته بعد',
  'homeNoBankBody': 'أنشئ مادة، أضف مصدرًا، وولّد أسئلتك الأولى.',
  'homeUnfinishedTitle': 'عملية توليد غير مكتملة',
  'homeUnfinishedBody': 'حُفظ {generated} من {requested}',
  'homeResume': 'متابعة',
  'homeNewMaterial': 'إنشاء مادة جديدة',
  'homeManageMaterials': 'إدارة المواد',
  'homeLibrarySummary': 'ملخص المكتبة',
  'materialLastActivity': 'آخر نشاط: {time}',
  'materialEmptyHint': 'لا توجد مصادر أو بنوك بعد — أضف مصدرًا لبدء التوليد.',
  'materialEmptyAction': 'أضف مصدرًا',
  'materialDeleteTitle': 'حذف المادة؟',
  'materialDeleteBody': 'سيتم حذف المادة «{name}» ومصادرها وبنوكها وأسئلتها وتاريخ تعلمها نهائيًا.',
  'materialDeleted': 'تم حذف المادة',
  'materialMenu': 'خيارات المادة',
  'materialActivityTitle': 'نشاط المادة',
  'materialActivityLine': '{sources} مصدر · {banks} بنك · {questions} سؤال',
  'v2TypeMultipleChoiceDesc': 'أسئلة بأربعة خيارات وإجابة واحدة صحيحة',
  'v2TypeTrueFalseDesc': 'عبارات تقيّمها بالصح أو الخطأ',
  'v2TypeFillBlankDesc': 'جمل ناقصة تكملها بالإجابة الصحيحة',
  'v2TypeQuestionAnswerDesc': 'أسئلة مفتوحة بإجابات نموذجية',
  'v2TypeTranslationDesc': 'استخراج المصطلحات الإنجليزية الحرفية الموجودة في المصادر العربية',
  'v2TypeDefinitionsDesc': 'مصطلحات وتعريفات علمية',
  'v2TypeUnderstandingDesc': 'فهم وتحليل ومقارنة الأفكار',
  'v2TypeBankSummary': '{banks} بنك · {questions} سؤال',
  'v2OtherLearningTools': 'أدوات تعلم أخرى',
  'v2FlashcardsDesc': 'بطاقات للمراجعة السريعة',
  'v2WeakTopicsGood': 'لا توجد موضوعات ضعيفة في هذه المادة.',
  'v2PracticeWeakTopic': 'تدرب على الموضوع',
  'sourceRenameTitle': 'إعادة تسمية المصدر',
  'sourceNameLabel': 'اسم المصدر',
  'sourceUpdated': 'تم تحديث المصدر',
  'sourceReplace': 'استبدال المصدر',
  'sourceReplaceTitle': 'استبدال محتوى المصدر؟',
  'sourceReplaceBody': 'سيُستبدل محتوى «{name}» فقط، وتبقى بقية المصادر كما هي.',
  'sourceDeleteTitle': 'حذف المصدر؟',
  'sourceDeleteBody': 'سيتم حذف المصدر «{name}» من هذه المادة.',
  'sourceDeleted': 'تم حذف المصدر',
  'sourcePreview': 'معاينة المصدر',
  'sourceReady': 'جاهز',
  'sourceMissing': 'الملف غير متوفر',
  'sourceTextReady': 'نص جاهز',
  'sourceChars': '{count} حرف',
  'sourceSizeKb': '{kb} كيلوبايت',
  'sourceUpdatedAt': 'آخر تحديث: {time}',
  'sourceSelect': 'اختر مصادر التوليد',
  'sourceChange': 'تغيير المصادر',
  'sourcePdfDirect': 'ملف PDF يُرسل مباشرة إلى Gemini عندما لا يكون النص المستخرج جاهزًا.',
  'sourceOptions': 'خيارات المصدر',
  'sourcePreviewEmpty': 'لا يوجد نص لعرضه.',
  'sourceReplaceTextTitle': 'استبدال النص',
  'setupReuseExisting': 'سيُضاف إلى البنك الموجود لهذا النوع: {name}',
  'setupSourceSection': 'مصدر التوليد',
  'progressCurrentStage': 'المرحلة الحالية: {stage}',
  'progressCurrentSource': 'المصدر الحالي: {source}',
  'progressSourceSection': 'القسم {current} من {total}',
  'progressCancel': 'إلغاء العملية',
  'progressCancelTitle': 'إلغاء التوليد؟',
  'progressCancelBody': 'سيتم إيقاف العملية مع الاحتفاظ بالأسئلة المحفوظة. يمكنك متابعتها لاحقًا.',
  'progressCancelKeep': 'مواصلة التوليد',
  'progressSaved': 'المحفوظ',
  'progressDuplicates': 'المكرر المرفوض',
  'statsOverallSummary': 'ملخص الأداء العام',
  'statsCompletedQuestions': 'الأسئلة المكتملة',
  'statsPerformanceBySubject': 'الأداء حسب المادة',
  'statsPerformanceByType': 'الأداء حسب نوع السؤال',
  'statsTrends': 'اتجاهات الأداء',
  'statsStudyHistory': 'سجل الجلسات والامتحانات',
  'statsNoHistory': 'لا توجد جلسات مسجلة بعد.',
  'statsNoPerformanceData': 'لا توجد بيانات أداء كافية بعد.',
  'statsAttemptsLine': '{correct} صحيحة · {wrong} خاطئة',
  'statsQuestionsAnswered': '{answered} من {total} سؤالًا',
  'statsTrendImproving': 'الأداء يتحسن مقارنة بالأيام السابقة.',
  'statsTrendStable': 'الأداء مستقر خلال الفترة الأخيرة.',
  'statsTrendNeedsWork': 'الأداء يحتاج إلى مزيد من المراجعة.',
  'statsRecentAttempts': '{attempts} محاولة · الدقة {accuracy}',
  'statsExamMeta': '{total} سؤالًا · {duration}',
  'statsMinutes': '{minutes} دقيقة',
  'statsScopeAllMaterials': 'كل المواد',
  'statsScopeLabel': 'نطاق الإحصاءات',
  'bankNeedsAttention': 'يحتاج إلى مراجعة',
  'commonCreate': 'إنشاء',
  'homeStudyToolsSubtitle': 'كل أدوات الدراسة في مكان واحد',
  'homeUnfinishedBanks': 'بنوك غير مكتملة',
  'homeLastActivity': 'آخر نشاط',
  'toolFlashcardsDesc': 'راجع ببطاقات سريعة',
  'toolErrorsDesc': 'راجع الأسئلة التي أخطأت فيها',
  'toolNotesDesc': 'اكتب ملاحظاتك وراجعها',
  'toolBookmarksDesc': 'افتح أسئلتك المحفوظة',
  'toolTrueFalseDesc': 'تدرب على عبارات الصح والخطأ',
  'toolTermsDesc': 'تدرب على المصطلحات بلغتين',
  'toolExamDesc': 'اختبر نفسك بوقت محدد',
  'toolSmartReviewDesc': 'مراجعة ذكية تبدأ بالأخطاء',
  'aiShowKey': 'إظهار المفتاح',
  'aiHideKey': 'إخفاء المفتاح',
  'homeStudyToolsEntry': 'أدوات الدراسة',
  'homeMistakesEntry': 'دفتر الأخطاء',
  'homeDailyReviewEntry': 'المراجعة اليومية المستحقة',
  'homeDailyReviewSubtitle': 'راجع ما يستحق اليوم',
  'homeMistakesSubtitle': 'راجع الأخطاء التي ما زالت تحتاج إلى تصحيح',
  'homeProgressSubtitle': 'تقدمك في جميع المواد',
  'generateQuestionsTitle': 'توليد الأسئلة',
  'generateQuestionsIntro': 'اختر طريقة إنشاء الأسئلة.',
  'generateAiTitle': 'توليد الأسئلة بالذكاء الاصطناعي',
  'generateAiSubtitle': 'اختر المادة والنوع والمصادر ثم ابدأ التوليد.',
  'generateManualTitle': 'توليد JSON يدوياً',
  'generateManualSubtitle': 'انسخ المطالبة، ولّد JSON خارجياً ثم استورده.',
  'manualJsonTitle': 'توليد JSON يدوياً',
  'manualJsonTypeTitle': 'اختر نوع الأسئلة',
  'manualJsonTypeIntro': 'اختر نوع المطالبة التي تريد استخدامها.',
  'manualJsonPromptTitle': 'المطالبة',
  'manualJsonJsonTitle': 'JSON المولّد',
  'manualJsonSelectSubject': 'اختر المادة',
  'manualJsonSubjectRequired': 'اختر مادة قبل الاستيراد.',
  'manualJsonNoSubjects': 'أنشئ مادة أولاً.',
  'manualJsonOpenBank': 'افتح البنك',
  'v2CreateQuestions': 'إنشاء أسئلة',
  'kindBanksAddTooltip': 'أضف أسئلة لهذا النوع',
  'subjectQuestionTypesTitle': 'أنواع الأسئلة',
  'setupOutputSameSource': 'نفس لغة المصدر',
  'setupOutputSameSourceHint': 'احتفظ بلغة المصدر دون ترجمة تلقائية.',
  'mistakesNotebookTitle': 'دفتر الأخطاء',
  'mistakesNotebookIntro': 'راجع الأخطاء التي ما زالت تحتاج إلى تصحيح.',
  'mistakesEmptyTitle': 'لا توجد أخطاء غير مراجعة',
  'mistakesEmptyBody': 'عند الإجابة عن سؤال بشكل خاطئ سيظهر هنا حتى تراجعه بشكل صحيح.',
  'mistakesSubjectSummary': '{banks} بنك · {mistakes} خطأ غير مراجع',
  'mistakesSubjectBanksTitle': 'البنوك التي تحتوي أخطاء غير مراجعة',
  'mistakesMistakePercent': '{percent}% أخطاء',
  'mistakesUnreviewedCount': '{count} خطأ غير مراجع',
  'mistakesReviewAction': 'راجع الأخطاء',
  'mistakesBankEmpty': 'لا توجد بنوك بها أخطاء غير مراجعة في هذه المادة.',
  'dailyReviewTitle': 'المراجعة اليومية المستحقة',
  'dailyReviewIntro': 'الأسئلة المستحقة للمراجعة وفق جدول الدراسة الحالي.',
  'dailyReviewSummary': '{count} سؤالًا مستحقًا اليوم',
  'dailyReviewWrongCount': '{count} منها سبق أن أجبت عنها بشكل خاطئ',
  'bankSectionStudy': 'الدراسة',
  'bankSectionReview': 'المراجعة والدعم التعليمي',
  'bankSectionContent': 'المحتوى والتنظيم',
  'bankSectionManage': 'الاستيراد وإدارة المحتوى',
  'statsQuestionsAnsweredToday': 'الأسئلة المجابة اليوم',
  'statsTodayCorrect': 'صحيحة اليوم',
  'statsTodayIncorrect': 'خاطئة اليوم',
  'statsStudyTimeNotTracked': 'يُسجّل وقت الدراسة للامتحانات المؤقتة فقط.',
  'statsCompletedExams': 'الامتحانات المكتملة',
  'workspaceSourceCount': '{count} مصادر',
  'homeUnfinishedWorkTitle': 'عمل غير مكتمل',
  'homeUnfinishedWorkSummary': 'البنوك غير المكتملة: {banks} · عمليات التوليد غير المكتملة: {operations}',
  'unfinishedWorkTitle': 'العمل غير المكتمل',
  'unfinishedWorkGenerations': 'عمليات التوليد غير المكتملة',
  'unfinishedWorkBanks': 'البنوك غير المكتملة',
  'unfinishedWorkEmptyTitle': 'لا يوجد عمل غير مكتمل',
  'unfinishedWorkEmptyBody': 'كل ما بدأته مكتمل.',
  'manualJsonOnlyMultipleChoice': 'استيراد JSON اليدوي يدعم حاليًا صيغة KQ2 والصيغة القديمة لأسئلة الاختيار من متعدد فقط. استخدم التوليد بالذكاء الاصطناعي لأنواع الأسئلة الأخرى.',
  'manualJsonDestinationTypeMismatch': 'البنك المحدد كوجهة له نوع أسئلة مختلف. اختر بنك اختيار من متعدد.',
  'promptLibraryTitle': 'أنواع البرومتات',
  'promptLibraryHint': 'انسخ البرومت الكامل لنوع الأسئلة الذي تريده.',
  'promptCopiedType': 'تم نسخ برومبت {type}',
  'aiGenerationContinue': 'متابعة',
  'aiGenerationCancel': 'إلغاء وحفظ',
  'aiGenerationCancelling': 'جارٍ الإلغاء…',
  'aiGenerationCancelledTitle': 'تم الإلغاء والحفظ',
  'aiGenerationCancelledBody': 'تم الاحتفاظ بجميع الأسئلة المحفوظة. يمكنك بدء توليد جديد متى شئت.',
  'aiGenerationCancelledStatus': 'ملغى',
  'aiGenerationResumeBank': 'متابعة التوليد ({generated} محفوظ)',
  'aiGenerationResumeBankBody': 'لا يزال لدى هذا البنك عملية توليد غير مكتملة.',
  'bankSectionStudyTools': 'أدوات الدراسة',
  'workspaceImportQuestions': 'استيراد أسئلة من المادة',
  'workspaceImportQuestionsSubtitle': 'استخدم الاستيراد بالذكاء الاصطناعي أو JSON اليدوي',
  'workspaceExportSaved': 'تم حفظ ملف التصدير',
  'workspaceExportCopiedFallback': 'تعذر حفظ الملف؛ تم نسخ JSON إلى الحافظة',
  'workspaceExportFailed': 'تعذر تصدير المادة',
  'workspaceExportCancelled': 'تم إلغاء التصدير',
  'materialImportTitle': 'استيراد أسئلة من المادة',
  'materialImportIntro': 'اختر مادة ثم استورد الأسئلة باستخدام الذكاء الاصطناعي أو الصق JSON يدويًا.',
  'materialImportChooseMaterial': 'المادة',
  'materialImportNoMaterials': 'لا توجد مواد بعد. أنشئ مادة أولًا.',
  'materialImportAiTitle': 'الاستيراد باستخدام الذكاء الاصطناعي',
  'materialImportAiSubtitle': 'معالجة مصدر المادة صفحة بصفحة والتحقق من الأسئلة وتمييز الإجابات غير المؤكدة.',
  'materialImportManualTitle': 'استيراد JSON يدويًا',
  'materialImportManualSubtitle': 'الصق JSON بصيغة KQ2 أو KHIARATI_MCQ_V1.',
  'materialImportOpenWorkspace': 'فتح المادة',
  'materialImportAddSource': 'أضف مصدرًا لهذه المادة أولًا.',
  'materialAiTitle': 'الاستيراد الذكي للمادة',
  'materialAiSourceLabel': 'المصدر',
  'materialAiNoSource': 'لا تحتوي هذه المادة على مصدر نصي أو PDF بعد.',
  'materialAiQuestionType': 'نوع الأسئلة',
  'materialAiStart': 'توليد الأسئلة بالذكاء الاصطناعي',
  'materialAiRunning': 'معالجة الصفحة {current} من {total}…',
  'materialAiPagesTitle': 'نتائج الصفحات',
  'materialAiPageCompleted': 'الصفحة {page}: {count} سؤال',
  'materialAiPageSkipped': 'الصفحة {page}: تم التخطي ({reason})',
  'materialAiPageFailed': 'الصفحة {page}: فشلت ({reason})',
  'materialAiQuestionsTitle': 'الأسئلة المستخرجة',
  'materialAiUncertain': 'يحتاج مراجعة',
  'materialAiSourceQuote': 'المصدر: {quote}',
  'materialAiSourcePage': 'الصفحة {page}',
  'materialAiReviewNote': 'يحتاج مراجعة: {reason}',
  'materialAiUncertainDefault': 'تعذر التحقق الكامل من الإجابة من المصدر.',
  'materialAiSaveTitle': 'الحفظ في بنك',
  'materialAiBankName': 'اسم البنك',
  'materialAiBankNameRequired': 'أدخل اسم البنك',
  'materialAiDestination': 'بنك الوجهة',
  'materialAiCreateBank': 'إنشاء بنك جديد',
  'materialAiSave': 'حفظ الأسئلة',
  'materialAiSaved': 'تم حفظ {count} سؤال',
  'materialAiNoQuestions': 'لم يتم استخراج أسئلة صالحة.',
  'materialAiFailed': 'فشل الاستيراد بالذكاء الاصطناعي',
  'materialAiMissingKey': 'أضف مفتاح Gemini API من الإعدادات أولًا.',
  'materialAiExtractionIssue': 'مرفوض: {issue}',
  'materialAiIncompleteWarning': 'فشل {failed} صفحة/صفحات؛ الأسئلة المحفوظة من الصفحات الناجحة فقط.',
  'questionsExport': 'تصدير الأسئلة JSON',
  'questionsExportSaved': 'تم حفظ ملف الأسئلة',
  'questionsExportCopied': 'تم نسخ JSON للأسئلة إلى الحافظة',
  'questionsExportFailed': 'تعذر تصدير الأسئلة',
  'questionsExportCancelled': 'تم إلغاء التصدير',
  'sourceViewText': 'عرض النص',
  'sourceExtractText': 'استخراج النص',
  'sourceExtractionRunning': 'جارٍ استخراج النص… {done}/{total} صفحة',
  'sourceExtractionPending': 'لم يُستخرج النص بعد. يجري الاستخراج في الخلفية ويمكن استئنافه.',
  'sourceExtractionFailed': 'فشل استخراج النص ({code}). يمكنك إعادة المحاولة.',
  'sourceExtractionReady': 'النص جاهز ومرتبط بهذا الملف.',
  'sourcePdfFallback': 'يُستخدم ملف PDF مباشرةً حتى يصبح النص المستخرج جاهزًا.',
  'aiThinkingLevel': 'مستوى التفكير',
  'aiThinkingLevelDesc': 'تلقائي يستخدم أقل مستوى في الوضع السريع والتوزيع المعتاد حسب النوع في الأوضاع الأخرى. المستويات غير المدعومة تُستبدل بأقرب مستوى يدعمه النموذج المحدد.',
  'aiThinkingLevelAuto': 'تلقائي',
  'aiThinkingLevelMinimal': 'أدنى',
  'aiThinkingLevelLow': 'منخفض',
  'aiThinkingLevelMedium': 'متوسط',
  'aiThinkingLevelHigh': 'مرتفع',
  'aiErrorDailyQuota': 'تم بلوغ حد الاستخدام اليومي لدى المزود. تم الاحتفاظ بالأسئلة المحفوظة؛ حاول غداً أو استخدم مفتاحاً آخر.',
  'aiErrorMinuteQuota': 'تم بلوغ حد الاستخدام في الدقيقة لدى المزود. انتظر المدة المطلوبة ثم تابع.',
  'materialAiStop': 'إيقاف',
  'materialAiStopped': 'تم إيقاف التوليد. تم الاحتفاظ بالأسئلة التي أُنشئت.',
  'materialAiTypeLocked': 'نوع الأسئلة مقفل بعد بدء التوليد.',
};
