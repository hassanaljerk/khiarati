#!/usr/bin/env node
/**
 * Validates release metadata before any release artifact is built.
 *
 * Usage: node tool/verify_release.mjs [projectRoot]
 *
 * Checks:
 * - one valid MAJOR.MINOR.PATCH+BUILD version in pubspec.yaml;
 * - AppConstants.appVersion matches the pubspec version;
 * - CHANGELOG.md contains a section for the current version;
 * - release-notes template uses the {{VERSION}} / {{MIN_ANDROID}} placeholders
 *   and a version-neutral "What's new" heading;
 * - tag builds only run for the matching v<version> tag.
 */
import { existsSync, readFileSync } from 'node:fs';
import path from 'node:path';
import process from 'node:process';

const root = path.resolve(process.argv[2] ?? process.cwd());

function fail(message) {
  console.error(`error: ${message}`);
  process.exit(1);
}

function read(relativePath) {
  const filePath = path.join(root, relativePath);
  if (!existsSync(filePath)) fail(`missing ${relativePath}`);
  return readFileSync(filePath, 'utf8');
}

function escapeRegExp(value) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

const pubspec = read('pubspec.yaml');
const versionLines = [...pubspec.matchAll(/^version:\s*(\S+)\s*$/gm)];
if (versionLines.length !== 1) {
  fail('pubspec.yaml must contain exactly one version line');
}
const rawVersion = versionLines[0][1];
const versionMatch = /^(\d+\.\d+\.\d+)\+([1-9]\d*)$/.exec(rawVersion);
if (!versionMatch) {
  fail(
    `invalid pubspec version "${rawVersion}"; expected MAJOR.MINOR.PATCH+BUILD`,
  );
}
const version = versionMatch[1];
const buildNumber = versionMatch[2];

const constants = read('lib/core/constants/app_constants.dart');
const appVersionMatch = /static const String appVersion = '([^']+)'/.exec(
  constants,
);
if (!appVersionMatch) fail('AppConstants.appVersion was not found');
if (appVersionMatch[1] !== version) {
  fail(
    `AppConstants.appVersion ("${appVersionMatch[1]}") does not match pubspec version ("${version}")`,
  );
}

const changelog = read('CHANGELOG.md');
const changelogHeading = new RegExp(
  `^## \\[${escapeRegExp(version)}\\]`,
  'm',
);
if (!changelogHeading.test(changelog)) {
  fail(`CHANGELOG.md is missing a ## [${version}] section`);
}

const releaseNotes = read('.github/release-notes.md');
if (!releaseNotes.includes('{{VERSION}}')) {
  fail('release-notes.md must contain the {{VERSION}} placeholder');
}
if (!releaseNotes.includes('{{MIN_ANDROID}}')) {
  fail('release-notes.md must contain the {{MIN_ANDROID}} placeholder');
}
const whatsNew = /^## What's new in (.+)$/m.exec(releaseNotes);
if (!whatsNew || whatsNew[1].trim() !== 'v{{VERSION}}') {
  fail(
    'release-notes.md must use "## What\'s new in v{{VERSION}}" rather than a hardcoded version',
  );
}

if (
  process.env.GITHUB_REF_TYPE === 'tag' &&
  process.env.GITHUB_REF_NAME !== `v${version}`
) {
  fail(
    `tag ${process.env.GITHUB_REF_NAME} does not match pubspec version v${version}`,
  );
}

console.log(`Version ${version} (versionCode ${buildNumber}) consistent.`);
