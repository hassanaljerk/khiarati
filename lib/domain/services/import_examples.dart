import '../../core/constants/app_constants.dart';

/// The small, valid KQ2 payload shown in the prompt screen and inserted by the
/// import screen's "Insert example" action. The protocol id is interpolated
/// from [AppConstants] so it can never drift from the parser.
const String kq2ImportExample = '''
{
  "f": "${AppConstants.importProtocolIdKq2}",
  "n": "Human Anatomy",
  "l": "en",
  "q": [
    {
      "i": "1",
      "t": "Which organ pumps blood throughout the body?",
      "o": ["Liver", "Heart", "Lung", "Kidney"],
      "a": "Heart",
      "e": "The heart pumps blood throughout the body through the circulatory system."
    },
    {
      "i": "2",
      "t": "ما عاصمة مصر؟",
      "o": ["القاهرة", "الإسكندرية", "الجيزة", "أسوان"],
      "a": "القاهرة",
      "e": "القاهرة هي عاصمة مصر."
    }
  ]
}
''';

/// Backward-compatible name used by the import screen and documentation.
const String khiaratiImportExample = kq2ImportExample;

/// A minimal KQ2 skeleton copied by the JSON hub's "copy empty template"
/// action. The student fills in the values before validating it in import.
const String kq2EmptyTemplate = '''
{
  "f": "${AppConstants.importProtocolIdKq2}",
  "n": "Question bank name",
  "l": "en",
  "q": [
    {
      "i": "1",
      "t": "Question text",
      "o": ["Option A", "Option B", "Option C", "Option D"],
      "a": "Option A",
      "e": "Explanation of the correct answer."
    }
  ]
}
''';
