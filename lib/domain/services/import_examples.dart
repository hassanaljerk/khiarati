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
