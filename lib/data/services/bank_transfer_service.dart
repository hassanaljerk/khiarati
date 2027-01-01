import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../domain/entities/ai_question_type.dart';
import '../../domain/entities/curriculum.dart';
import '../../domain/entities/question.dart';
import '../../domain/entities/question_bank.dart';
import '../../domain/entities/question_difficulty.dart';
import '../../domain/entities/question_type.dart';
import '../../domain/entities/term.dart';
import '../../domain/services/import_models.dart';
import '../../domain/services/import_validation.dart';
import '../repositories/bank_repository.dart';
import '../repositories/curriculum_repository.dart';
import '../repositories/question_repository.dart';
import '../repositories/term_repository.dart';

/// A validated question-bank export document (`KHIARATI_BANK_V1`).
class BankExportDocument {
  const BankExportDocument({
    required this.title,
    required this.description,
    required this.language,
    required this.chapters,
    required this.lectures,
    required this.questions,
    required this.terms,
    required this.invalidEntries,
    this.questionType = AiQuestionType.multipleChoice,
    this.resourceKind = 'questions',
    this.targetCount = 0,
  });

  final String title;
  final String description;
  final String language;
  final AiQuestionType questionType;
  final String resourceKind;
  final int targetCount;
  final List<ExportedChapter> chapters;
  final List<ExportedLecture> lectures;
  final List<ExportedQuestion> questions;
  final List<ExportedTerm> terms;
  final int invalidEntries;
}

class ExportedChapter {
  const ExportedChapter({
    required this.key,
    required this.title,
    required this.description,
    required this.position,
  });

  final String key;
  final String title;
  final String description;
  final int position;
}

class ExportedLecture {
  const ExportedLecture({
    required this.key,
    required this.chapterKey,
    required this.title,
    required this.description,
    required this.position,
  });

  final String key;
  final String chapterKey;
  final String title;
  final String description;
  final int position;
}

class ExportedQuestion {
  const ExportedQuestion({
    required this.question,
    required this.type,
    required this.lectureKey,
    this.answerText = '',
    this.acceptedAnswers = const <String>[],
    this.learningObjective = '',
    this.sourceLanguage = '',
    this.targetLanguage = '',
    this.dedupeKey = '',
  });

  final ParsedQuestion question;
  final QuestionType type;
  final String? lectureKey;
  final String answerText;
  final List<String> acceptedAnswers;
  final String learningObjective;
  final String sourceLanguage;
  final String targetLanguage;
  final String dedupeKey;
}

class ExportedTerm {
  const ExportedTerm({
    required this.termAr,
    required this.termEn,
    required this.note,
    required this.lectureKey,
  });

  final String termAr;
  final String termEn;
  final String note;
  final String? lectureKey;
}

/// Preview of merging a bank export into the library. Never writes data.
class BankImportPreview {
  const BankImportPreview({
    required this.document,
    required this.existingBankId,
    required this.newQuestions,
    required this.existingQuestions,
    required this.conflictQuestions,
    required this.invalidQuestions,
    required this.newChapters,
    required this.newLectures,
    required this.newTerms,
    this.errorCode,
  });

  final BankExportDocument? document;
  final int? existingBankId;
  final int newQuestions;
  final int existingQuestions;
  final int conflictQuestions;
  final int invalidQuestions;
  final int newChapters;
  final int newLectures;
  final int newTerms;

  /// syntax | format | bank
  final String? errorCode;

  bool get isValid => errorCode == null && document != null;

  bool get hasNewContent =>
      newQuestions > 0 || newChapters > 0 || newLectures > 0 || newTerms > 0;

  bool get canImport => isValid && hasNewContent;
}

class BankImportReport {
  const BankImportReport({
    required this.bankId,
    required this.bankTitle,
    required this.addedQuestions,
    required this.skippedQuestions,
    required this.conflictQuestions,
    required this.invalidQuestions,
    required this.addedChapters,
    required this.addedLectures,
    required this.addedTerms,
    required this.createdBank,
  });

  final int bankId;
  final String bankTitle;
  final int addedQuestions;
  final int skippedQuestions;
  final int conflictQuestions;
  final int invalidQuestions;
  final int addedChapters;
  final int addedLectures;
  final int addedTerms;
  final bool createdBank;
}

/// Exports/imports one selected subject as portable JSON while preserving
/// question identity (`externalId`), chapter/lecture relationships and types.
/// Re-import merges: new rows are inserted, identical rows skipped and
/// conflicting identifiers are reported and never overwritten.
class BankTransferService {
  BankTransferService({
    required BankRepository banks,
    required QuestionRepository questions,
    required CurriculumRepository curriculum,
    required TermRepository terms,
  })  : _banks = banks,
        _questions = questions,
        _curriculum = curriculum,
        _terms = terms;

  final BankRepository _banks;
  final QuestionRepository _questions;
  final CurriculumRepository _curriculum;
  final TermRepository _terms;

  static const String formatId = 'KHIARATI_BANK_V1';
  static const int formatVersion = 1;

  Future<String> exportBank(int bankId) async {
    final QuestionBank? bank = await _banks.getById(bankId);
    if (bank == null) {
      throw ArgumentError('Unknown subject $bankId');
    }
    final List<Chapter> chapters = await _curriculum.chaptersForBank(bankId);
    final List<Lecture> lectures = await _curriculum.lecturesForBank(bankId);
    final List<Question> questions = await _questions.getByBank(bankId);
    final List<Term> terms = await _terms.termsForBank(bankId);

    final Map<int, String> chapterKeys = <int, String>{
      for (int i = 0; i < chapters.length; i++)
        if (chapters[i].id != null) chapters[i].id!: 'c${i + 1}',
    };
    final Map<int, String> lectureKeys = <int, String>{
      for (int i = 0; i < lectures.length; i++)
        if (lectures[i].id != null) lectures[i].id!: 'l${i + 1}',
    };

    final Map<String, Object?> payload = <String, Object?>{
      'format': formatId,
      'version': formatVersion,
      'exportedAt': DateTime.now().millisecondsSinceEpoch,
      'bank': <String, Object?>{
        'title': bank.title,
        'description': bank.description,
        'language': bank.language,
        'questionType': bank.questionType.name,
        'resourceKind': bank.resourceKind,
        'targetCount': bank.targetCount,
      },
      'chapters': <Object?>[
        for (final Chapter c in chapters)
          <String, Object?>{
            'key': chapterKeys[c.id],
            'title': c.title,
            'description': c.description,
            'position': c.position,
          },
      ],
      'lectures': <Object?>[
        for (final Lecture l in lectures)
          <String, Object?>{
            'key': lectureKeys[l.id],
            'chapterKey': chapterKeys[l.chapterId],
            'title': l.title,
            'description': l.description,
            'position': l.position,
          },
      ],
      'questions': <Object?>[
        for (final Question q in questions)
          <String, Object?>{
            'externalId': q.externalId,
            'type': q.type.name,
            'text': q.text,
            'options': <String>[
              for (final QuestionOption o in q.options) o.text
            ],
            'correctAnswerIndex': q.correctAnswerIndex,
            'correctAnswerText': q.correctAnswerText,
            'answerText': q.answerText,
            'acceptedAnswers': q.acceptedAnswers,
            'learningObjective': q.learningObjective,
            'sourceLanguage': q.sourceLanguage,
            'targetLanguage': q.targetLanguage,
            'dedupeKey': q.dedupeKey,
            'explanation': q.explanation,
            'topic': q.topic,
            'difficulty': q.difficulty.name,
            'lectureKey': q.lectureId == null ? null : lectureKeys[q.lectureId],
          },
      ],
      'terms': <Object?>[
        for (final Term t in terms)
          <String, Object?>{
            'termAr': t.termAr,
            'termEn': t.termEn,
            'note': t.note,
            'lectureKey': t.lectureId == null ? null : lectureKeys[t.lectureId],
          },
      ],
    };
    final String encoded = const JsonEncoder.withIndent('  ').convert(payload);
    jsonDecode(encoded);
    return encoded;
  }

  /// Exports reusable question JSON for a generated bank. MCQ banks whose
  /// questions satisfy the complete KQ2 contract use KQ2; other types and
  /// incomplete MCQ banks use the expanded portable `KHIARATI_BANK_V1` format
  /// so every question field round-trips without inventing data.
  Future<String> exportReusableJson(int bankId) async {
    final QuestionBank? bank = await _banks.getById(bankId);
    if (bank == null) {
      throw ArgumentError('Unknown bank $bankId');
    }
    final List<Question> questions = await _questions.getByBank(bankId);
    if (bank.resourceKind != 'flashcards' &&
        bank.questionType == AiQuestionType.multipleChoice &&
        questions.isNotEmpty &&
        questions.every(_canExportKq2)) {
      final String language =
          const <String>{'ar', 'en', 'mixed'}.contains(bank.language)
              ? bank.language
              : 'mixed';
      final Map<String, Object?> payload = <String, Object?>{
        'f': 'KQ2',
        'n': bank.title,
        'l': language,
        'q': <Object?>[
          for (final Question q in questions)
            <String, Object?>{
              'i': q.externalId,
              't': q.text,
              'o': <String>[
                for (final QuestionOption option in q.options) option.text,
              ],
              'a': q.correctAnswerText,
              'e': q.explanation,
            },
        ],
      };
      final String encoded =
          const JsonEncoder.withIndent('  ').convert(payload);
      jsonDecode(encoded);
      return encoded;
    }
    return exportBank(bankId);
  }

  bool _canExportKq2(Question q) {
    if (q.type != QuestionType.mcq || q.text.trim().isEmpty) return false;
    if (q.options.length < 2 || q.explanation.trim().isEmpty) return false;
    final Set<String> seen = <String>{};
    for (final QuestionOption option in q.options) {
      final String text = option.text.trim();
      if (text.isEmpty || !seen.add(text)) return false;
    }
    if (q.correctAnswerIndex < 0 || q.correctAnswerIndex >= q.options.length) {
      return false;
    }
    final String? answer = q.correctAnswerText;
    if (answer == null || answer.trim().isEmpty) return false;
    if (q.externalId.trim().isEmpty) return false;
    return true;
  }

  Future<BankImportPreview> previewImport(String raw) async {
    final _ParseResult parsed = _parse(raw);
    if (parsed.errorCode != null || parsed.document == null) {
      return BankImportPreview(
        document: null,
        existingBankId: null,
        newQuestions: 0,
        existingQuestions: 0,
        conflictQuestions: 0,
        invalidQuestions: 0,
        newChapters: 0,
        newLectures: 0,
        newTerms: 0,
        errorCode: parsed.errorCode ?? 'format',
      );
    }
    final BankExportDocument doc = parsed.document!;
    final QuestionBank? existingBank = await _banks.findByTitle(doc.title);
    final int? bankId = existingBank?.id;

    final Map<String, Question> existingQuestions = <String, Question>{};
    final Set<String> existingChapterTitles = <String>{};
    final Set<String> existingLectureTitles = <String>{};
    final Set<String> existingTerms = <String>{};
    if (bankId != null) {
      for (final Question q
          in await _questions.getByBank(bankId, includeDeleted: true)) {
        existingQuestions[q.externalId] = q;
      }
      final List<Chapter> chapters = await _curriculum.chaptersForBank(bankId);
      existingChapterTitles.addAll(
        chapters.map((Chapter c) => c.title.trim().toLowerCase()),
      );
      final List<Lecture> lectures = await _curriculum.lecturesForBank(bankId);
      existingLectureTitles.addAll(
        lectures.map((Lecture l) => l.title.trim().toLowerCase()),
      );
      for (final Term t in await _terms.termsForBank(bankId)) {
        existingTerms.add(_termKey(t.termAr, t.termEn));
      }
    }

    int newQuestions = 0;
    int existingQ = 0;
    int conflicts = 0;
    for (final ExportedQuestion eq in doc.questions) {
      final Question? match = existingQuestions[eq.question.externalId];
      if (match == null) {
        newQuestions++;
      } else if (!match.isDeleted && _sameExportQuestion(match, eq)) {
        existingQ++;
      } else {
        conflicts++;
      }
    }

    int newChapters = 0;
    for (final ExportedChapter c in doc.chapters) {
      if (!existingChapterTitles.contains(c.title.trim().toLowerCase())) {
        newChapters++;
      }
    }
    int newLectures = 0;
    for (final ExportedLecture l in doc.lectures) {
      if (!existingLectureTitles.contains(l.title.trim().toLowerCase())) {
        newLectures++;
      }
    }
    int newTerms = 0;
    for (final ExportedTerm t in doc.terms) {
      if (!existingTerms.contains(_termKey(t.termAr, t.termEn))) newTerms++;
    }

    return BankImportPreview(
      document: doc,
      existingBankId: bankId,
      newQuestions: newQuestions,
      existingQuestions: existingQ,
      conflictQuestions: conflicts,
      invalidQuestions: doc.invalidEntries,
      newChapters: newChapters,
      newLectures: newLectures,
      newTerms: newTerms,
    );
  }

  Future<BankImportReport> commitImport(
    BankImportPreview preview, {
    DateTime? now,
  }) async {
    final BankExportDocument? doc = preview.document;
    if (!preview.isValid || doc == null) {
      throw ArgumentError('Cannot import an invalid bank document');
    }
    if (!const <String>{'ar', 'en', 'mixed', 'unknown'}
        .contains(doc.language)) {
      throw ArgumentError('Unsupported bank language "${doc.language}"');
    }
    for (int i = 0; i < doc.questions.length; i++) {
      final ExportedQuestion eq = doc.questions[i];
      if (_isOptionType(eq.type)) {
        ParsedQuestionValidator.requireValid(
          eq.question,
          index: i,
          requireExplanation: false,
        );
      } else if (!_isValidAnswerQuestion(eq)) {
        throw ArgumentError('Invalid question ${i + 1}: answer text');
      }
    }
    final DateTime stamp = now ?? DateTime.now();

    QuestionBank? existingBank = await _banks.findByTitle(doc.title);
    final int? existingBankId = existingBank?.id;
    final Map<String, Question> existingQuestions = <String, Question>{};
    final Map<String, int> chapterIdByTitle = <String, int>{};
    final Map<String, int> lectureIdByTitleAndChapter = <String, int>{};
    final Set<String> existingTerms = <String>{};
    if (existingBankId != null) {
      for (final Question q in await _questions.getByBank(
        existingBankId,
        includeDeleted: true,
      )) {
        existingQuestions[q.externalId] = q;
      }
      for (final Chapter c
          in await _curriculum.chaptersForBank(existingBankId)) {
        if (c.id != null) {
          chapterIdByTitle.putIfAbsent(
              c.title.trim().toLowerCase(), () => c.id!);
        }
      }
      for (final Lecture l
          in await _curriculum.lecturesForBank(existingBankId)) {
        if (l.id != null) {
          lectureIdByTitleAndChapter.putIfAbsent(
            '${l.chapterId}|${l.title.trim().toLowerCase()}',
            () => l.id!,
          );
        }
      }
      for (final Term t in await _terms.termsForBank(existingBankId)) {
        existingTerms.add(_termKey(t.termAr, t.termEn));
      }
    }

    return _banksDatabaseTransaction(
      stamp: stamp,
      doc: doc,
      existingBank: existingBank,
      existingBankId: existingBankId,
      existingQuestions: existingQuestions,
      chapterIdByTitle: chapterIdByTitle,
      lectureIdByTitleAndChapter: lectureIdByTitleAndChapter,
      existingTerms: existingTerms,
    );
  }

  Future<BankImportReport> _banksDatabaseTransaction({
    required DateTime stamp,
    required BankExportDocument doc,
    required QuestionBank? existingBank,
    required int? existingBankId,
    required Map<String, Question> existingQuestions,
    required Map<String, int> chapterIdByTitle,
    required Map<String, int> lectureIdByTitleAndChapter,
    required Set<String> existingTerms,
  }) async {
    // Every row write participates in one atomic transaction.
    return _banks.database.transaction<BankImportReport>(
      (Transaction txn) async {
        int bankId;
        bool createdBank = false;
        if (existingBankId != null) {
          bankId = existingBankId;
        } else {
          bankId = await _banks.create(
            QuestionBank(
              title: doc.title,
              description: doc.description,
              language: doc.language,
              questionType: doc.questionType,
              resourceKind: doc.resourceKind,
              targetCount: doc.targetCount,
            ),
            now: stamp,
            executor: txn,
          );
          createdBank = true;
        }

        int addedChapters = 0;
        final Map<String, int> chapterIds = <String, int>{};
        for (final ExportedChapter c in doc.chapters) {
          final String titleKey = c.title.trim().toLowerCase();
          int? id = chapterIdByTitle[titleKey];
          if (id == null) {
            id = await _curriculum.createChapter(
              bankId,
              c.title,
              description: c.description,
              now: stamp,
              executor: txn,
            );
            chapterIdByTitle[titleKey] = id;
            addedChapters++;
          }
          chapterIds[c.key] = id;
        }

        int addedLectures = 0;
        final Map<String, int> lectureIds = <String, int>{};
        for (final ExportedLecture l in doc.lectures) {
          final int? chapterId = chapterIds[l.chapterKey];
          if (chapterId == null) continue;
          final String titleKey = '$chapterId|${l.title.trim().toLowerCase()}';
          int? id = lectureIdByTitleAndChapter[titleKey];
          if (id == null) {
            id = await _curriculum.createLecture(
              chapterId,
              l.title,
              description: l.description,
              now: stamp,
              executor: txn,
            );
            lectureIdByTitleAndChapter[titleKey] = id;
            addedLectures++;
          }
          lectureIds[l.key] = id;
        }

        int addedQuestions = 0;
        int skippedQuestions = 0;
        int conflictQuestions = 0;
        for (final ExportedQuestion eq in doc.questions) {
          final ParsedQuestion p = eq.question;
          final Question? match = existingQuestions[p.externalId];
          if (match != null) {
            if (!match.isDeleted && _sameExportQuestion(match, eq)) {
              skippedQuestions++;
            } else {
              conflictQuestions++;
            }
            continue;
          }
          final int? lectureId =
              eq.lectureKey == null ? null : lectureIds[eq.lectureKey];
          await _questions.insert(
            Question(
              bankId: bankId,
              externalId: p.externalId,
              text: p.text,
              options: <QuestionOption>[
                for (int i = 0; i < p.options.length; i++)
                  QuestionOption(position: i, text: p.options[i]),
              ],
              correctAnswerIndex: p.correctAnswerIndex,
              explanation: p.explanation,
              answerText: eq.answerText,
              acceptedAnswers: eq.acceptedAnswers,
              learningObjective: eq.learningObjective,
              sourceLanguage: eq.sourceLanguage,
              targetLanguage: eq.targetLanguage,
              dedupeKey: eq.dedupeKey,
              topic: p.topic,
              difficulty: p.difficulty,
              type: eq.type,
              lectureId: lectureId,
            ),
            executor: txn,
            now: stamp,
          );
          addedQuestions++;
        }

        int addedTerms = 0;
        for (final ExportedTerm t in doc.terms) {
          final String key = _termKey(t.termAr, t.termEn);
          if (existingTerms.contains(key)) continue;
          final int? lectureId =
              t.lectureKey == null ? null : lectureIds[t.lectureKey];
          await _terms.createTerm(
            Term(
              bankId: bankId,
              lectureId: lectureId,
              termAr: t.termAr,
              termEn: t.termEn,
              note: t.note,
            ),
            now: stamp,
            executor: txn,
          );
          existingTerms.add(key);
          addedTerms++;
        }

        if (existingBank != null) {
          await _banks.touch(bankId, now: stamp, executor: txn);
        }
        return BankImportReport(
          bankId: bankId,
          bankTitle: doc.title,
          addedQuestions: addedQuestions,
          skippedQuestions: skippedQuestions,
          conflictQuestions: conflictQuestions,
          invalidQuestions: doc.invalidEntries,
          addedChapters: addedChapters,
          addedLectures: addedLectures,
          addedTerms: addedTerms,
          createdBank: createdBank,
        );
      },
    );
  }

  bool _sameExportQuestion(Question existing, ExportedQuestion eq) {
    final ParsedQuestion p = eq.question;
    if (existing.type != eq.type) return false;
    if (existing.text != p.text) return false;
    if (existing.explanation != p.explanation) return false;
    if (existing.topic != p.topic) return false;
    if (existing.difficulty != p.difficulty) return false;
    if (existing.options.length != p.options.length) return false;
    for (int i = 0; i < p.options.length; i++) {
      if (existing.options[i].text != p.options[i]) return false;
    }
    if (existing.correctAnswerIndex != p.correctAnswerIndex) return false;
    if (existing.answerText != eq.answerText) return false;
    if (existing.learningObjective != eq.learningObjective) return false;
    if (existing.sourceLanguage != eq.sourceLanguage) return false;
    if (existing.targetLanguage != eq.targetLanguage) return false;
    if (existing.dedupeKey != eq.dedupeKey) return false;
    if (existing.acceptedAnswers.length != eq.acceptedAnswers.length) {
      return false;
    }
    for (int i = 0; i < eq.acceptedAnswers.length; i++) {
      if (existing.acceptedAnswers[i] != eq.acceptedAnswers[i]) return false;
    }
    return true;
  }

  bool _isOptionType(QuestionType type) =>
      type == QuestionType.mcq || type == QuestionType.trueFalse;

  bool _isValidAnswerQuestion(ExportedQuestion eq) {
    final ParsedQuestion p = eq.question;
    if (p.externalId.trim().isEmpty ||
        p.externalId.trim().length > ImportLimits.maxExternalIdLength) {
      return false;
    }
    if (p.text.trim().isEmpty ||
        p.text.trim().length > ImportLimits.maxQuestionTextLength) {
      return false;
    }
    if (eq.answerText.trim().isEmpty ||
        eq.answerText.trim().length > ImportLimits.maxExplanationLength) {
      return false;
    }
    if (p.explanation.trim().length > ImportLimits.maxExplanationLength) {
      return false;
    }
    if (p.topic.trim().length > ImportLimits.maxTopicLength) return false;
    for (final String option in p.options) {
      if (option.trim().isEmpty ||
          option.trim().length > ImportLimits.maxOptionTextLength) {
        return false;
      }
    }
    for (final String accepted in eq.acceptedAnswers) {
      if (accepted.trim().isEmpty ||
          accepted.trim().length > ImportLimits.maxOptionTextLength) {
        return false;
      }
    }
    return true;
  }

  String _termKey(String ar, String en) =>
      '${ar.trim().toLowerCase()}|${en.trim().toLowerCase()}';

  _ParseResult _parse(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      return const _ParseResult.error('syntax');
    }
    if (decoded is! Map) return const _ParseResult.error('format');
    final Map<String, Object?> root = decoded.map(
      (Object? key, Object? value) => MapEntry<String, Object?>('$key', value),
    );
    if (root['format'] != formatId) return const _ParseResult.error('format');
    if (_int(root['version']) != formatVersion) {
      return const _ParseResult.error('format');
    }
    final Object? bankRaw = root['bank'];
    if (bankRaw is! Map) return const _ParseResult.error('bank');
    final Map<String, Object?> bank = bankRaw.map(
      (Object? key, Object? value) => MapEntry<String, Object?>('$key', value),
    );
    final String title =
        (bank['title'] is String) ? (bank['title'] as String).trim() : '';
    if (title.isEmpty) return const _ParseResult.error('bank');
    if (title.length > ImportLimits.maxTitleLength) {
      return const _ParseResult.error('bank');
    }
    if (bank['description'] != null && bank['description'] is! String) {
      return const _ParseResult.error('bank');
    }
    final String description =
        bank['description'] is String ? bank['description'] as String : '';
    if (description.length > ImportLimits.maxDescriptionLength) {
      return const _ParseResult.error('bank');
    }
    if (bank['language'] is! String) return const _ParseResult.error('bank');
    final String language = (bank['language'] as String).trim().toLowerCase();
    if (!const <String>{'ar', 'en', 'mixed', 'unknown'}.contains(language)) {
      return const _ParseResult.error('bank');
    }
    final AiQuestionType questionType = bank['questionType'] == null
        ? AiQuestionType.multipleChoice
        : (_aiQuestionTypeByName(_str(bank['questionType'])) ??
            AiQuestionType.multipleChoice);
    if (bank['questionType'] != null &&
        _aiQuestionTypeByName(_str(bank['questionType'])) == null) {
      return const _ParseResult.error('bank');
    }
    final String resourceKind =
        bank['resourceKind'] == null ? 'questions' : _str(bank['resourceKind']);
    if (!const <String>{'questions', 'flashcards'}.contains(resourceKind)) {
      return const _ParseResult.error('bank');
    }
    final int targetCount =
        bank['targetCount'] == null ? 0 : (_int(bank['targetCount']) ?? -1);
    if (targetCount < 0) return const _ParseResult.error('bank');

    int invalid = 0;
    final List<ExportedChapter> chapters = <ExportedChapter>[];
    final Set<String> chapterKeys = <String>{};
    final Object? rawChapters = root['chapters'];
    if (rawChapters is! List) return const _ParseResult.error('format');
    int index = 0;
    for (final Object? item in rawChapters) {
      index++;
      if (item is! Map) {
        invalid++;
        continue;
      }
      final Map<String, Object?> m = item.map(
        (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
      );
      final String key = _str(m['key']);
      final String chapterTitle = _str(m['title']);
      if (key.isEmpty || chapterTitle.isEmpty || !chapterKeys.add(key)) {
        invalid++;
        continue;
      }
      chapters.add(
        ExportedChapter(
          key: key,
          title: chapterTitle,
          description: _str(m['description']),
          position: _int(m['position']) ?? index,
        ),
      );
    }

    final List<ExportedLecture> lectures = <ExportedLecture>[];
    final Set<String> lectureKeys = <String>{};
    final Object? rawLectures = root['lectures'];
    if (rawLectures is! List) return const _ParseResult.error('format');
    index = 0;
    for (final Object? item in rawLectures) {
      index++;
      if (item is! Map) {
        invalid++;
        continue;
      }
      final Map<String, Object?> m = item.map(
        (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
      );
      final String key = _str(m['key']);
      final String lectureTitle = _str(m['title']);
      final String chapterKey = _str(m['chapterKey']);
      if (key.isEmpty ||
          lectureTitle.isEmpty ||
          !lectureKeys.add(key) ||
          !chapterKeys.contains(chapterKey)) {
        invalid++;
        continue;
      }
      lectures.add(
        ExportedLecture(
          key: key,
          chapterKey: chapterKey,
          title: lectureTitle,
          description: _str(m['description']),
          position: _int(m['position']) ?? index,
        ),
      );
    }

    final List<ExportedQuestion> questions = <ExportedQuestion>[];
    final Set<String> externalIds = <String>{};
    final Object? rawQuestions = root['questions'];
    if (rawQuestions is! List) return const _ParseResult.error('format');
    index = 0;
    for (final Object? item in rawQuestions) {
      index++;
      final ExportedQuestion? parsed = _parseQuestion(
        item,
        index: index,
        lectureKeys: lectureKeys,
      );
      if (parsed == null || !externalIds.add(parsed.question.externalId)) {
        invalid++;
        continue;
      }
      questions.add(parsed);
    }

    final List<ExportedTerm> terms = <ExportedTerm>[];
    final Object? rawTerms = root['terms'];
    if (rawTerms is! List) return const _ParseResult.error('format');
    for (final Object? item in rawTerms) {
      if (item is! Map) {
        invalid++;
        continue;
      }
      final Map<String, Object?> m = item.map(
        (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
      );
      final String ar = _str(m['termAr']);
      final String en = _str(m['termEn']);
      final String? lectureKey =
          m['lectureKey'] is String ? m['lectureKey'] as String : null;
      if (ar.isEmpty ||
          en.isEmpty ||
          (lectureKey != null && !lectureKeys.contains(lectureKey))) {
        invalid++;
        continue;
      }
      terms.add(
        ExportedTerm(
          termAr: ar,
          termEn: en,
          note: _str(m['note']),
          lectureKey: lectureKey,
        ),
      );
    }

    return _ParseResult(
      document: BankExportDocument(
        title: title,
        description: description,
        language: language,
        chapters: chapters,
        lectures: lectures,
        questions: questions,
        terms: terms,
        invalidEntries: invalid,
        questionType: questionType,
        resourceKind: resourceKind,
        targetCount: targetCount,
      ),
    );
  }

  ExportedQuestion? _parseQuestion(
    Object? item, {
    required int index,
    required Set<String> lectureKeys,
  }) {
    if (item is! Map) return null;
    final Map<String, Object?> m = item.map(
      (Object? k, Object? v) => MapEntry<String, Object?>('$k', v),
    );
    final Object? rawId = m['externalId'] ?? m['i'];
    final String externalId =
        rawId is String ? rawId.trim() : (rawId is int ? '$rawId' : '');
    final String text = _str(m['text']);
    if (externalId.isEmpty || text.isEmpty) return null;
    final QuestionType? type = _questionTypeByName(_str(m['type']));
    if (type == null) return null;
    final String? lectureKey =
        m['lectureKey'] is String ? m['lectureKey'] as String : null;
    if (lectureKey != null && !lectureKeys.contains(lectureKey)) return null;

    final List<String> options = <String>[];
    final Object? rawOptions = m['options'];
    if (rawOptions != null) {
      if (rawOptions is! List) return null;
      for (final Object? option in rawOptions) {
        if (option is! String || option.trim().isEmpty) return null;
        options.add(option.trim());
      }
      if (options.toSet().length != options.length) return null;
    }

    final List<String> acceptedAnswers = <String>[];
    final Object? rawAccepted = m['acceptedAnswers'];
    if (rawAccepted != null) {
      if (rawAccepted is! List) return null;
      for (final Object? value in rawAccepted) {
        if (value is! String || value.trim().isEmpty) return null;
        acceptedAnswers.add(value.trim());
      }
    }

    int correctIndex = 0;
    String answerText = _str(m['answerText']);
    final String answer = _str(m['correctAnswerText']);
    if (_isOptionType(type)) {
      if (options.length < 2) return null;
      int? parsedIndex;
      final Object? rawIndex = m['correctAnswerIndex'];
      if (rawIndex != null) {
        parsedIndex = _int(rawIndex);
        if (parsedIndex == null ||
            parsedIndex < 0 ||
            parsedIndex >= options.length) {
          return null;
        }
      }
      if (parsedIndex != null) {
        if (answer.isNotEmpty && options[parsedIndex] != answer) return null;
        correctIndex = parsedIndex;
      } else {
        if (answer.isEmpty) return null;
        final int match = options.indexOf(answer);
        if (match == -1) return null;
        correctIndex = match;
      }
    } else {
      if (answerText.isEmpty) answerText = answer;
      if (answerText.isEmpty) return null;
      if (options.length == 1) return null;
    }

    final String difficultyName = _str(m['difficulty']);
    final QuestionDifficulty difficulty =
        QuestionDifficulty.isValidProtocolValue(difficultyName)
            ? QuestionDifficulty.fromName(difficultyName)
            : QuestionDifficulty.unspecified;
    final ParsedQuestion question = ParsedQuestion(
      externalId: externalId,
      text: text,
      options: options,
      correctAnswerIndex: correctIndex,
      explanation: _str(m['explanation']),
      topic: _str(m['topic']),
      difficulty: difficulty,
      sourceIndex: index,
    );
    if (_isOptionType(type) &&
        ParsedQuestionValidator.errors(question).isNotEmpty) {
      return null;
    }
    final ExportedQuestion exported = ExportedQuestion(
      question: question,
      type: type,
      lectureKey: lectureKey,
      answerText: answerText,
      acceptedAnswers: acceptedAnswers,
      learningObjective: _str(m['learningObjective']),
      sourceLanguage: _str(m['sourceLanguage']),
      targetLanguage: _str(m['targetLanguage']),
      dedupeKey: _str(m['dedupeKey']),
    );
    if (!_isOptionType(type) && !_isValidAnswerQuestion(exported)) return null;
    return exported;
  }

  QuestionType? _questionTypeByName(String value) {
    for (final QuestionType type in QuestionType.values) {
      if (type.name == value) return type;
    }
    return null;
  }

  AiQuestionType? _aiQuestionTypeByName(String value) {
    for (final AiQuestionType type in AiQuestionType.values) {
      if (type.name == value) return type;
    }
    return null;
  }

  String _str(Object? value) => value is String ? value.trim() : '';

  int? _int(Object? value) {
    if (value is int) return value;
    if (value is num && value == value.roundToDouble()) return value.toInt();
    return null;
  }
}

class _ParseResult {
  const _ParseResult({required this.document}) : errorCode = null;

  const _ParseResult.error(this.errorCode) : document = null;

  final BankExportDocument? document;
  final String? errorCode;
}
