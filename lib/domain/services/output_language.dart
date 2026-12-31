/// Supported output-language choices and persistence helpers.
class OutputLanguage {
  const OutputLanguage._();

  static const String arabic = 'ar';
  static const String english = 'en';
  static const String mixed = 'mixed';
  static const String unknown = 'unknown';
  static const String sameAsSource = 'source';

  static bool isSupported(String value) =>
      value == arabic || value == english || value == sameAsSource;

  /// Bank metadata languages accepted by export/import. `unknown` is used when
  /// there is no reliable local evidence (for example, a native PDF with no
  /// extracted text); it must never be coerced to English.
  static const Set<String> supportedBankLanguages = <String>{
    arabic,
    english,
    mixed,
    unknown,
  };

  /// Resolves the stored bank language for a new bank.
  ///
  /// The generation prompt keeps the explicit `source` choice so it can
  /// preserve source wording. Bank metadata only records evidence actually
  /// observed locally. When there is no reliable script evidence (for example,
  /// a native PDF with no extracted text), the metadata is `unknown` and the
  /// prompt instructs the model to follow the language of the attached source.
  static String bankLanguageFor({
    required String outputLanguage,
    required String sourceText,
  }) {
    if (outputLanguage == arabic || outputLanguage == english) {
      return outputLanguage;
    }
    final bool hasArabic = RegExp(r'[\u0600-\u06FF]').hasMatch(sourceText);
    final bool hasLatin = RegExp(r'[A-Za-z]').hasMatch(sourceText);
    if (hasArabic && hasLatin) return mixed;
    if (hasArabic) return arabic;
    if (hasLatin) return english;
    return unknown;
  }
}
