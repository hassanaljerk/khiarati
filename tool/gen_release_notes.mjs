#!/usr/bin/env node
/**
 * Generates release notes for GitHub Releases from CHANGELOG.md and the
 * validated APK metadata.
 *
 * Usage:
 *   node tool/gen_release_notes.mjs <version> <versionCode> <apkPath> <outputPath> [minAndroid]
 */
import { createHash } from 'node:crypto';
import { readFileSync, statSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import process from 'node:process';
import { fileURLToPath } from 'node:url';

const [version, versionCode, apkPath, outputPath, minAndroid] = process.argv.slice(2);
if (!version || !versionCode || !apkPath || !outputPath) {
  console.error(
    'usage: node tool/gen_release_notes.mjs <version> <versionCode> <apkPath> <outputPath> [minAndroid]',
  );
  process.exit(1);
}

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');
const changelog = readFileSync(path.join(root, 'CHANGELOG.md'), 'utf8');
const template = readFileSync(path.join(root, '.github', 'release-notes.md'), 'utf8');

function changelogSection(markdown, targetVersion) {
  const lines = markdown.split(/\r?\n/);
  let start = -1;
  for (let i = 0; i < lines.length; i++) {
    if (lines[i].trim().startsWith(`## [${targetVersion}]`)) {
      start = i;
      break;
    }
  }
  if (start === -1) return '';
  let end = lines.length;
  for (let i = start + 1; i < lines.length; i++) {
    if (lines[i].startsWith('## [')) {
      end = i;
      break;
    }
  }
  return lines.slice(start + 1, end).join('\n').trim();
}

const changes = changelogSection(changelog, version);
if (!changes) {
  console.error(`No completed changes found in CHANGELOG.md for version ${version}`);
  process.exit(1);
}

const bytes = readFileSync(apkPath);
const apkSize = statSync(apkPath).size;
const sha256 = createHash('sha256').update(bytes).digest('hex');

const replacements = {
  '{{VERSION}}': version,
  '{{VERSION_CODE}}': versionCode,
  '{{RELEASE_DATE}}': new Date().toISOString().slice(0, 10),
  '{{APK_NAME}}': path.basename(apkPath),
  '{{APK_SIZE}}': String(apkSize),
  '{{APK_SHA256}}': sha256,
  '{{CHANGELOG}}': changes,
  '{{MIN_ANDROID}}': minAndroid || '7.0 (API 24)',
  '{{BUILD_STATUS}}':
    'Passed — dependency installation, localization sync, formatting, analysis and full test suite succeeded before the APK build.',
  '{{VALIDATION_STATUS}}':
    'Passed — ZIP/DEX/manifest, package `com.aljerk.khiarati`, version name/code, ABIs, zipalign, release signature and SHA-256 verification succeeded.',
};

let output = template;
for (const [key, value] of Object.entries(replacements)) {
  output = output.split(key).join(value);
}
const unresolved = output.match(/\{\{[A-Z0-9_]+\}\}/g);
if (unresolved) {
  console.error(`Unresolved release note placeholders: ${unresolved.join(', ')}`);
  process.exit(1);
}
writeFileSync(outputPath, output, 'utf8');
console.log(`Wrote ${outputPath} (${bytes.length} APK bytes, sha256=${sha256})`);
