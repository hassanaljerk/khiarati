import '../../core/constants/app_constants.dart';

/// A small, valid payload the import screen can drop into the editor so a
/// student sees the shape before pasting their own. It mixes an English and an
/// Arabic question on purpose, and the protocol id is interpolated from
/// [AppConstants] so it can never drift from the parser.
const String khiaratiImportExample = '''
{
  "format": "${AppConstants.importProtocolId}",
  "title": "Example bank",
  "language": "en",
  "questions": [
    {
      "id": "example-1",
      "question": "Which organ pumps blood throughout the body?",
      "options": ["Liver", "Heart", "Kidney", "Lung"],
      "correctAnswerIndex": 1,
      "explanation": "The heart pumps blood through the circulatory system.",
      "difficulty": "easy",
      "topic": "Cardiovascular System"
    },
    {
      "id": "example-2",
      "question": "ما عاصمة مصر؟",
      "options": ["القاهرة", "الإسكندرية", "الجيزة"],
      "correctAnswerIndex": 0,
      "topic": "الجغرافيا"
    }
  ]
}
''';
