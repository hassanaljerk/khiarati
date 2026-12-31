import 'package:sqflite/sqflite.dart';

import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/curriculum.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/study_group.dart';
import '../../domain/services/import_models.dart';
import '../../domain/services/import_validation.dart';
import '../../domain/services/option_history_mapper.dart';
import '../database/app_database.dart';
import '../repositories/bank_repository.dart';
import '../repositories/curriculum_repository.dart';
import '../repositories/question_repository.dart';
import '../repositories/study_group_repository.dart';

/// Commits a validated [ImportPreview] to the database.
///
/// Duplicate identity is the pair (bank, `externalId`). Policy, chosen to
/// protect the student's history:
///  * A new `externalId` is inserted.
///  * An existing `externalId` with identical content is skipped.
///  * An existing `externalId` whose content changed is updated **in place**;
///    its row id (and therefore all learning history) is preserved. If the
///    question text or the correct answer changed, mastery is revoked but the
///    counts and attempts remain, so the student must earn mastery again.
///  * Questions with the same text but a different `externalId` are kept as
///    distinct questions (the app never guesses that they are duplicates).
///  * Existing questions absent from the new payload are left untouched.
///
/// An import may target a study group. The group is organizational only: the
/// questions are still written once into the bank and the same transaction adds
/// the `group_questions` membership rows. No question or progress is copied.
class ImportService {
  ImportService(
    this._appDatabase,
    this._banks,
    this._questions,
    this._groups, {
    CurriculumRepository? curriculum,
  }) : _curriculum = curriculum;

  final AppDatabase _appDatabase;
  final BankRepository _banks;
  final QuestionRepository _questions;
  final StudyGroupRepository _groups;
  final CurriculumRepository? _curriculum;

  static const OptionHistoryMapper _optionMapper = OptionHistoryMapper();

  /// Projects what [commit] would do for the chosen destination without
  /// writing anything. Used by the preview to show real counts.
  Future<ImportResolution> resolve(
    ImportPreview preview, {
    int? existingBankId,
    int? groupId,
    String? newBankTitle,
  }) async {
    final QuestionBank? existingBank =
        existingBankId == null ? null : await _banks.getById(existingBankId);
    if (existingBankId != null && existingBank == null) {
      throw ArgumentError('Unknown question bank $existingBankId');
    }
    final StudyGroup? group = await _loadGroup(
      groupId,
      existingBankId: existingBankId,
    );
    final int? bankId = existingBankId ?? group?.bankId;
    final QuestionBank? targetBank = bankId == null
        ? null
        : (bankId == existingBankId
            ? existingBank
            : await _banks.getById(bankId));
    if (bankId != null && targetBank == null) {
      throw ArgumentError('Unknown question bank $bankId');
    }
    if (targetBank != null &&
        (targetBank.resourceKind != 'questions' ||
            targetBank.questionType != AiQuestionType.multipleChoice)) {
      throw ArgumentError(
        'The KQ2/legacy import format only supports multiple-choice '
        'question banks',
      );
    }
    final Map<String, Question> existing = await _existingByExternalId(bankId);
    final String bankTitle =
        targetBank?.title ?? _approvedTitle(preview, newBankTitle);
    final Set<int> inGroup = group == null
        ? const <int>{}
        : (await _groups.questionIds(group.id!, includeDeleted: true)).toSet();

    int newQuestions = 0;
    int existingQuestions = 0;
    int alreadyInGroup = 0;
    for (final ParsedQuestion parsed in preview.validQuestions) {
      final Question? match = existing[parsed.externalId.trim()];
      if (match == null) {
        newQuestions++;
        continue;
      }
      existingQuestions++;
      final int? id = match.id;
      if (id != null && inGroup.contains(id)) alreadyInGroup++;
    }

    return ImportResolution(
      bankId: bankId,
      bankTitle: bankTitle,
      groupId: group?.id,
      groupName: group?.name,
      totalQuestions: preview.totalQuestions,
      validQuestions: preview.validCount,
      newQuestions: newQuestions,
      existingQuestions: existingQuestions,
      toLink: group == null ? 0 : preview.validCount - alreadyInGroup,
      alreadyInGroup: alreadyInGroup,
      invalidQuestions: preview.invalidCount,
      duplicateIds: preview.duplicateCount,
    );
  }

  Future<ImportReport> commit(
    ImportPreview preview, {
    int? existingBankId,
    int? groupId,
    String? newBankTitle,
    int? materialId,
    AiQuestionType? questionType,
    String resourceKind = 'questions',
    DateTime? now,
  }) async {
    if (!preview.canImport) {
      throw ArgumentError('Cannot import a preview with no valid questions');
    }
    final Set<String> normalizedIds = <String>{};
    for (int i = 0; i < preview.validQuestions.length; i++) {
      final ParsedQuestion parsed = preview.validQuestions[i];
      ParsedQuestionValidator.requireValid(
        parsed,
        index: i,
        requireExplanation: false,
      );
      final String normalizedId = parsed.externalId.trim();
      if (!normalizedIds.add(normalizedId)) {
        throw ArgumentError('Duplicate question id "$normalizedId"');
      }
    }
    final DateTime stamp = now ?? DateTime.now();

    final QuestionBank? existingBank =
        existingBankId == null ? null : await _banks.getById(existingBankId);
    if (existingBankId != null && existingBank == null) {
      throw ArgumentError('Unknown question bank $existingBankId');
    }
    final StudyGroup? group = await _loadGroup(
      groupId,
      existingBankId: existingBankId,
    );
    final int? targetBankId = existingBankId ?? group?.bankId;
    final QuestionBank? targetBank = targetBankId == null
        ? null
        : (targetBankId == existingBankId
            ? existingBank
            : await _banks.getById(targetBankId));
    if (targetBankId != null && targetBank == null) {
      throw ArgumentError('Unknown question bank $targetBankId');
    }
    if (resourceKind != 'questions' && resourceKind != 'flashcards') {
      throw ArgumentError('Unsupported bank resource kind "$resourceKind"');
    }
    final AiQuestionType resolvedQuestionType =
        questionType ?? AiQuestionType.multipleChoice;
    if (targetBankId == null) {
      if (materialId != null && questionType == null) {
        throw ArgumentError(
          'questionType is required when importing into an existing material',
        );
      }
      if (resolvedQuestionType != AiQuestionType.multipleChoice ||
          resourceKind != 'questions') {
        throw ArgumentError(
          'The KQ2/legacy import format only supports multiple-choice '
          'question banks',
        );
      }
    } else {
      if (targetBank!.resourceKind != 'questions' ||
          targetBank.questionType != AiQuestionType.multipleChoice) {
        throw ArgumentError(
          'The KQ2/legacy import format only supports multiple-choice '
          'question banks',
        );
      }
      if (questionType != null && questionType != targetBank.questionType) {
        throw ArgumentError(
          'Destination bank question type does not match the import',
        );
      }
      if (resourceKind != 'questions') {
        throw ArgumentError(
          'Destination bank resource kind does not match the import',
        );
      }
      if (materialId != null &&
          targetBank.materialId != null &&
          materialId != targetBank.materialId) {
        throw ArgumentError(
          'Destination material does not match the destination bank',
        );
      }
    }
    final String approvedTitle = targetBankId == null
        ? _approvedTitle(preview, newBankTitle)
        : targetBank!.title;

    return _appDatabase.db.transaction<ImportReport>((Transaction txn) async {
      final int bankId = targetBankId ??
          await _banks.create(
            QuestionBank(
              title: approvedTitle,
              description: preview.description,
              language: preview.language,
              materialId: materialId,
              questionType: resolvedQuestionType,
              resourceKind: resourceKind,
            ),
            now: stamp,
            executor: txn,
          );
      if (targetBankId != null) {
        await _banks.touch(targetBankId, now: stamp, executor: txn);
      }

      final Map<String, Question> existing = targetBankId == null
          ? const <String, Question>{}
          : await _existingByExternalId(targetBankId, executor: txn);
      final List<int> toLink = <int>[];
      final List<int> processedQuestionIds = <int>[];

      int inserted = 0;
      int updated = 0;
      int skipped = 0;
      int linked = 0;
      int alreadyInGroup = 0;

      for (final ParsedQuestion parsed in preview.validQuestions) {
        final String externalId = parsed.externalId.trim();
        final Question incoming = Question(
          bankId: bankId,
          externalId: externalId,
          text: parsed.text,
          options: <QuestionOption>[
            for (int i = 0; i < parsed.options.length; i++)
              QuestionOption(position: i, text: parsed.options[i]),
          ],
          correctAnswerIndex: parsed.correctAnswerIndex,
          explanation: parsed.explanation,
          topic: parsed.topic,
          difficulty: parsed.difficulty,
        );

        final Question? match = existing[externalId];
        final int questionId;
        if (match == null) {
          questionId = await _questions.insert(
            incoming,
            executor: txn,
            now: stamp,
          );
          inserted++;
        } else {
          questionId = match.id!;
          if (match.isDeleted) {
            // Re-importing a soft-deleted id revives it, keeping history.
            final OptionHistoryMapping mapping = _mapOptions(match, incoming);
            final bool significant =
                _significantChange(match, incoming, mapping);
            await _questions.updateContent(
              incoming.copyWith(id: match.id, isDeleted: false),
              executor: txn,
              now: stamp,
              optionHistoryMapping: mapping,
              revokeMastery: significant,
            );
            updated++;
          } else if (_sameContent(match, incoming)) {
            skipped++;
          } else {
            final OptionHistoryMapping mapping = _mapOptions(match, incoming);
            final bool significant =
                _significantChange(match, incoming, mapping);
            await _questions.updateContent(
              incoming.copyWith(id: match.id),
              executor: txn,
              now: stamp,
              optionHistoryMapping: mapping,
              revokeMastery: significant,
            );
            updated++;
          }
        }

        processedQuestionIds.add(questionId);
      }

      // Group membership joins the same transaction as the questions: either
      // everything is stored, or a failure rolls the whole import back.
      if (group != null) {
        final Set<int> alreadyLinked = (await _groups.questionIds(
          group.id!,
          executor: txn,
        ))
            .toSet();
        for (final int questionId in processedQuestionIds) {
          if (alreadyLinked.contains(questionId)) {
            alreadyInGroup++;
          } else {
            alreadyLinked.add(questionId);
            toLink.add(questionId);
            linked++;
          }
        }
        if (toLink.isNotEmpty) {
          await _groups.addQuestions(group.id!, toLink, executor: txn);
        }
      }

      return ImportReport(
        bankId: bankId,
        bankTitle: targetBank?.title ?? approvedTitle,
        inserted: inserted,
        updated: updated,
        skipped: skipped,
        groupId: group?.id,
        groupName: group?.name,
        linked: linked,
        alreadyInGroup: alreadyInGroup,
        invalid: preview.invalidCount,
        totalProcessed: preview.totalQuestions,
      );
    });
  }

  /// Saves a reviewed, AI-generated lecture: creates the lecture under
  /// [chapterId] (or a new chapter named [defaultChapterTitle]), inserts every
  /// approved question into the subject linked to that lecture, and touches
  /// the subject all in one transaction. Generated questions are new rows;
  /// existing questions and all learning history are untouched.
  Future<int> saveGeneratedLecture({
    required int bankId,
    required int? chapterId,
    required String defaultChapterTitle,
    required String lectureTitle,
    required List<ParsedQuestion> questions,
    DateTime? now,
  }) async {
    final CurriculumRepository? curriculum = _curriculum;
    if (curriculum == null) {
      throw StateError('ImportService requires a CurriculumRepository');
    }
    if (questions.isEmpty) {
      throw ArgumentError('Cannot save an empty lecture');
    }
    final String title = lectureTitle.trim();
    if (title.isEmpty) {
      throw ArgumentError('A lecture title is required');
    }
    if (title.length > ImportLimits.maxTitleLength) {
      throw ArgumentError('Lecture title is too long');
    }
    for (int i = 0; i < questions.length; i++) {
      ParsedQuestionValidator.requireValid(
        questions[i],
        index: i,
        requireExplanation: true,
      );
    }
    final QuestionBank? bank = await _banks.getById(bankId);
    if (bank == null) {
      throw ArgumentError('Unknown question bank $bankId');
    }
    if (chapterId != null) {
      final Chapter? chapter = await curriculum.chapterById(chapterId);
      if (chapter == null || chapter.bankId != bankId) {
        throw ArgumentError('Unknown chapter $chapterId for bank $bankId');
      }
    }
    final DateTime stamp = now ?? DateTime.now();
    return _appDatabase.db.transaction<int>((Transaction txn) async {
      final int resolvedChapterId = chapterId ??
          await curriculum.createChapter(
            bankId,
            defaultChapterTitle.trim().isEmpty
                ? title
                : defaultChapterTitle.trim(),
            now: stamp,
            executor: txn,
          );
      final int lectureId = await curriculum.createLecture(
        resolvedChapterId,
        title,
        now: stamp,
        executor: txn,
      );
      int index = 0;
      for (final ParsedQuestion parsed in questions) {
        index++;
        final Question incoming = Question(
          bankId: bankId,
          externalId: 'gen-${stamp.millisecondsSinceEpoch}-$index',
          text: parsed.text,
          options: <QuestionOption>[
            for (int i = 0; i < parsed.options.length; i++)
              QuestionOption(position: i, text: parsed.options[i]),
          ],
          correctAnswerIndex: parsed.correctAnswerIndex,
          explanation: parsed.explanation,
          topic: parsed.topic,
          difficulty: parsed.difficulty,
          lectureId: lectureId,
        );
        await _questions.insert(incoming, executor: txn, now: stamp);
      }
      await _banks.touch(bankId, now: stamp, executor: txn);
      return lectureId;
    });
  }

  /// The user-approved name for a brand-new bank, falling back to the title
  /// suggested by the payload when no override is supplied.
  String _approvedTitle(ImportPreview preview, String? newBankTitle) {
    final String override = newBankTitle?.trim() ?? '';
    final String title = override.isNotEmpty ? override : preview.title.trim();
    if (title.isEmpty) {
      throw ArgumentError('A non-empty bank name is required');
    }
    return title;
  }

  /// Loads and validates the destination group. A group that does not exist, or
  /// that belongs to a different bank than the one being imported into, is
  /// rejected before anything is written.
  Future<StudyGroup?> _loadGroup(
    int? groupId, {
    required int? existingBankId,
  }) async {
    if (groupId == null) return null;
    final StudyGroup? group = await _groups.byId(groupId);
    if (group == null) {
      throw ArgumentError('Unknown study group $groupId');
    }
    if (existingBankId != null && group.bankId != existingBankId) {
      throw ArgumentError(
        'Study group $groupId does not belong to bank $existingBankId',
      );
    }
    return group;
  }

  Future<Map<String, Question>> _existingByExternalId(
    int? bankId, {
    DatabaseExecutor? executor,
  }) async {
    final Map<String, Question> existing = <String, Question>{};
    if (bankId == null) return existing;
    for (final Question question in await _questions.getByBankUsing(
      bankId,
      includeDeleted: true,
      executor: executor,
    )) {
      existing[question.externalId] = question;
    }
    return existing;
  }

  bool _sameContent(Question a, Question b) {
    if (a.text != b.text) return false;
    if (a.explanation != b.explanation) return false;
    if (a.topic != b.topic) return false;
    if (a.difficulty != b.difficulty) return false;
    if (a.correctAnswerIndex != b.correctAnswerIndex) return false;
    if (a.options.length != b.options.length) return false;
    for (int i = 0; i < a.options.length; i++) {
      if (a.options[i].text != b.options[i].text) return false;
    }
    return true;
  }

  OptionHistoryMapping _mapOptions(Question previous, Question next) {
    return _optionMapper.map(
      previousOptions: <String>[
        for (final QuestionOption option in previous.options) option.text,
      ],
      nextOptions: <String>[
        for (final QuestionOption option in next.options) option.text,
      ],
    );
  }

  /// A change to the question wording, the correct answer text, or the option
  /// set (added, removed, or modified option text) can invalidate prior
  /// mastery. Pure option reordering with the same texts is not significant.
  bool _significantChange(
    Question a,
    Question b,
    OptionHistoryMapping mapping,
  ) {
    if (a.text != b.text) return true;
    if (a.correctAnswerText != b.correctAnswerText) return true;
    return mapping.optionsChanged;
  }
}
