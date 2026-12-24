#!/usr/bin/env node
/**
 * Generates lib/l10n/app_localizations.dart from the ARB files.
 *
 * Why this exists: the machine that edits this repository has no Flutter SDK,
 * so `flutter gen-l10n` cannot be used locally. Node is available. The ARB
 * files remain the single source of truth and the generated Dart is committed,
 * which also means CI does not depend on build-time code generation.
 *
 * Usage: node tool/gen_l10n.mjs
 */
import { readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import process from 'node:process';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const l10nDir = path.join(root, 'lib', 'l10n');
const template = JSON.parse(readFileSync(path.join(l10nDir, 'app_en.arb'), 'utf8'));
const arabic = JSON.parse(readFileSync(path.join(l10nDir, 'app_ar.arb'), 'utf8'));

const PLACEHOLDER = /\{(\w+)\}/g;

function messageKeys(arb) {
  return Object.keys(arb).filter((k) => !k.startsWith('@'));
}

function placeholdersOf(value) {
  const names = [];
  for (const match of value.matchAll(PLACEHOLDER)) {
    if (!names.includes(match[1])) names.push(match[1]);
  }
  return names;
}

function dartString(value) {
  return value
    .replace(/\\/g, '\\\\')
    .replace(/'/g, "\\'")
    .replace(/\$/g, '\\$');
}

const enKeys = messageKeys(template);
const arKeys = messageKeys(arabic);

const missingInAr = enKeys.filter((k) => !arKeys.includes(k));
const extraInAr = arKeys.filter((k) => !enKeys.includes(k));
if (missingInAr.length || extraInAr.length) {
  console.error('ARB key mismatch between app_en.arb and app_ar.arb');
  if (missingInAr.length) console.error('  missing in ar:', missingInAr.join(', '));
  if (extraInAr.length) console.error('  extra in ar:', extraInAr.join(', '));
  process.exit(1);
}

// Validate placeholder parity so a translation can never break interpolation.
for (const key of enKeys) {
  const en = placeholdersOf(template[key]).sort().join(',');
  const ar = placeholdersOf(arabic[key]).sort().join(',');
  if (en !== ar) {
    console.error(`placeholder mismatch for "${key}": en(${en}) vs ar(${ar})`);
    process.exit(1);
  }
}

const members = [];
for (const key of enKeys) {
  const names = placeholdersOf(template[key]);
  if (names.length === 0) {
    members.push(`  String get ${key} => _strings['${key}']!;`);
  } else {
    const params = names.map((n) => `Object ${n}`).join(', ');
    const chain = names
      .map((n) => `.replaceAll('{${n}}', ${n}.toString())`)
      .join('');
    members.push(
      `  String ${key}(${params}) => _strings['${key}']!${chain};`,
    );
  }
}

function mapLiteral(arb) {
  const entries = enKeys.map(
    (key) => `  '${key}': '${dartString(arb[key])}',`,
  );
  return `const Map<String, String> _LOCALE_MAP = <String, String>{\n${entries.join('\n')}\n};`;
}

const esMap = mapLiteral(template).replace('_LOCALE_MAP', '_en');
const arMap = mapLiteral(arabic).replace('_LOCALE_MAP', '_ar');

const output = `// GENERATED FILE — do not edit by hand.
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

${members.join('\n')}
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

${esMap}

${arMap}
`;

writeFileSync(path.join(l10nDir, 'app_localizations.dart'), output);
console.log(`Generated app_localizations.dart with ${enKeys.length} messages.`);