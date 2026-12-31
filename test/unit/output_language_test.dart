import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/output_language.dart';

void main() {
  test('recognizes supported output language choices', () {
    expect(OutputLanguage.isSupported('ar'), isTrue);
    expect(OutputLanguage.isSupported('en'), isTrue);
    expect(OutputLanguage.isSupported('source'), isTrue);
    expect(OutputLanguage.isSupported('fr'), isFalse);
    expect(OutputLanguage.isSupported(''), isFalse);
  });

  test('normalizes bank metadata language for same-as-source generation', () {
    expect(
      OutputLanguage.bankLanguageFor(
        outputLanguage: 'ar',
        sourceText: 'The cell is the basic unit of life.',
      ),
      'ar',
    );
    expect(
      OutputLanguage.bankLanguageFor(
        outputLanguage: 'en',
        sourceText: 'الخلية وحدة بناء الكائن الحي.',
      ),
      'en',
    );
    expect(
      OutputLanguage.bankLanguageFor(
        outputLanguage: 'source',
        sourceText: 'الخلية وحدة بناء الكائن الحي.',
      ),
      'ar',
    );
    expect(
      OutputLanguage.bankLanguageFor(
        outputLanguage: 'source',
        sourceText: 'The cell is the basic unit of life.',
      ),
      'en',
    );
    expect(
      OutputLanguage.bankLanguageFor(
        outputLanguage: 'source',
        sourceText: 'تستخدم الخلية Cell Membrane في تنظيم الدخول.',
      ),
      'mixed',
    );
    // Native PDFs have no locally extracted text; metadata must stay unknown
    // (never coerced to English) while the prompt follows the source language.
    expect(
      OutputLanguage.bankLanguageFor(
        outputLanguage: 'source',
        sourceText: '',
      ),
      OutputLanguage.unknown,
    );
    expect(
      OutputLanguage.bankLanguageFor(
        outputLanguage: 'source',
        sourceText: '12345 — !!!',
      ),
      OutputLanguage.unknown,
    );
  });
}
