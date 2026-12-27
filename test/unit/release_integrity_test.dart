import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  final String repoRoot = Directory.current.path;
  final String verifyScript = p.join(repoRoot, 'tool', 'verify_release.mjs');
  final String configureScript =
      p.join(repoRoot, 'tool', 'configure_android.mjs');

  Map<String, String> baseFiles() {
    return <String, String>{
      'pubspec.yaml': File(p.join(repoRoot, 'pubspec.yaml')).readAsStringSync(),
      'lib/core/constants/app_constants.dart': File(
        p.join(repoRoot, 'lib', 'core', 'constants', 'app_constants.dart'),
      ).readAsStringSync(),
      'CHANGELOG.md': File(p.join(repoRoot, 'CHANGELOG.md')).readAsStringSync(),
      '.github/release-notes.md':
          File(p.join(repoRoot, '.github', 'release-notes.md'))
              .readAsStringSync(),
    };
  }

  Future<ProcessResult> runReleaseValidator({
    Map<String, String>? files,
    Map<String, String> environment = const <String, String>{},
  }) async {
    final Directory root =
        await Directory.systemTemp.createTemp('khiarati_release_verify');
    try {
      final Map<String, String> contents = files ?? baseFiles();
      for (final MapEntry<String, String> entry in contents.entries) {
        final File file = File(p.join(root.path, entry.key));
        file.parent.createSync(recursive: true);
        file.writeAsStringSync(entry.value);
      }
      return await Process.run(
        'node',
        <String>[verifyScript, root.path],
        workingDirectory: repoRoot,
        environment: <String, String>{
          ...Platform.environment,
          'GITHUB_REF_TYPE': 'branch',
          'GITHUB_REF_NAME': 'verification',
          ...environment,
        },
      );
    } finally {
      await root.delete(recursive: true);
    }
  }

  void createAndroidScaffold(Directory root) {
    final File manifest = File(
      p.join(root.path, 'android', 'app', 'src', 'main', 'AndroidManifest.xml'),
    );
    manifest.parent.createSync(recursive: true);
    manifest.writeAsStringSync(
      '<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
      '<application android:label="Khiarati"></application></manifest>',
    );
    Directory(
      p.join(root.path, 'android', 'app', 'src', 'main', 'res', 'values'),
    ).createSync(recursive: true);
    final File icon = File(
      p.join(root.path, 'android_assets', 'mipmap-mdpi', 'ic_launcher.png'),
    );
    icon.parent.createSync(recursive: true);
    icon.writeAsBytesSync(<int>[1, 2, 3, 4]);
    final File gradle = File(
      p.join(root.path, 'android', 'app', 'build.gradle.kts'),
    );
    gradle.parent.createSync(recursive: true);
    gradle.writeAsStringSync('''
plugins {
    id("com.android.application")
}
android {
    namespace = "com.aljerk.khiarati"
    defaultConfig {
        applicationId = "com.aljerk.khiarati"
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}
''');
  }

  Future<ProcessResult> runConfigure({
    required Directory root,
    required Map<String, String> signingEnvironment,
  }) {
    return Process.run(
      'node',
      <String>[configureScript, root.path],
      workingDirectory: repoRoot,
      environment: <String, String>{
        ...Platform.environment,
        'ANDROID_KEYSTORE_BASE64': '',
        'ANDROID_KEYSTORE_PASSWORD': '',
        'ANDROID_KEY_ALIAS': '',
        'ANDROID_KEY_PASSWORD': '',
        'ANDROID_KEYSTORE_TYPE': 'PKCS12',
        ...signingEnvironment,
      },
    );
  }

  test('current release metadata is internally consistent', () async {
    final String pubspec =
        File(p.join(repoRoot, 'pubspec.yaml')).readAsStringSync();
    final List<RegExpMatch> versionMatches =
        RegExp(r'^version:\s*(\S+)\s*$', multiLine: true)
            .allMatches(pubspec)
            .toList();
    expect(versionMatches, hasLength(1));
    final RegExpMatch versionMatch = RegExp(r'^(\d+\.\d+\.\d+)\+([1-9]\d*)$')
        .firstMatch(versionMatches.single.group(1)!)!;
    final String version = versionMatch.group(1)!;
    final String build = versionMatch.group(2)!;

    final String constants = File(
      p.join(repoRoot, 'lib', 'core', 'constants', 'app_constants.dart'),
    ).readAsStringSync();
    expect(constants, contains("static const String appVersion = '$version';"));

    final String changelog =
        File(p.join(repoRoot, 'CHANGELOG.md')).readAsStringSync();
    expect(changelog, contains('## [$version]'));

    final String notes = File(
      p.join(repoRoot, '.github', 'release-notes.md'),
    ).readAsStringSync();
    expect(notes, contains('# Khiarati (خياراتي) v{{VERSION}}'));
    expect(notes, contains("## What's new in v{{VERSION}}"));
    expect(notes, contains('{{MIN_ANDROID}}'));

    final ProcessResult result = await runReleaseValidator(files: baseFiles());
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, contains('Version $version (versionCode $build)'));
  });

  test('release metadata validator rejects invalid metadata and tags',
      () async {
    final Map<String, String> base = baseFiles();
    final String basePubspec = base['pubspec.yaml']!;
    final String rawVersion = RegExp(
      r'^version:\s*(\S+)\s*$',
      multiLine: true,
    ).firstMatch(basePubspec)!.group(1)!;
    final RegExpMatch versionMatch =
        RegExp(r'^(\d+\.\d+\.\d+)\+([1-9]\d*)$').firstMatch(rawVersion)!;
    final String version = versionMatch.group(1)!;
    final String build = versionMatch.group(2)!;
    final String shortVersion = version.substring(0, version.lastIndexOf('.'));

    Map<String, String> modified(
      String file,
      String Function(String) transform,
    ) {
      final Map<String, String> copy = Map<String, String>.of(base);
      copy[file] = transform(copy[file]!);
      return copy;
    }

    final List<Map<String, String>> invalidCases = <Map<String, String>>[
      modified(
        'pubspec.yaml',
        (String value) => value.replaceFirst(
          'version: $rawVersion',
          'version: $shortVersion+$build',
        ),
      ),
      modified(
        'pubspec.yaml',
        (String value) => value.replaceFirst(
          'version: $rawVersion',
          'version: $version+abc',
        ),
      ),
      modified(
        'pubspec.yaml',
        (String value) => '$value\nversion: 9.9.9+9999\n',
      ),
      modified(
        'lib/core/constants/app_constants.dart',
        (String value) => value.replaceFirst(
          "appVersion = '$version'",
          "appVersion = '9.9.9'",
        ),
      ),
      modified(
        'CHANGELOG.md',
        (String value) => value.replaceFirst('## [$version]', '## [0.0.0]'),
      ),
      modified(
        '.github/release-notes.md',
        (String value) => value.replaceFirst(
          "## What's new in v{{VERSION}}",
          "## What's new in v$version",
        ),
      ),
    ];

    for (final Map<String, String> files in invalidCases) {
      final ProcessResult result = await runReleaseValidator(files: files);
      expect(result.exitCode, isNot(0), reason: result.stdout);
    }

    final ProcessResult badTag = await runReleaseValidator(
      files: base,
      environment: <String, String>{
        'GITHUB_REF_TYPE': 'tag',
        'GITHUB_REF_NAME': 'v9.9.9',
      },
    );
    expect(badTag.exitCode, isNot(0));
    expect(badTag.stderr, contains('does not match pubspec version'));
  });

  test('release workflow contains artifact and publication safeguards', () {
    final String workflow = File(
      p.join(repoRoot, '.github', 'workflows', 'android-release.yml'),
    ).readAsStringSync();
    expect(workflow, contains('node tool/verify_release.mjs'));
    expect(workflow, contains('ANDROID_KEYSTORE_TYPE:'));
    expect(workflow, contains('CN=Android Debug'));
    expect(workflow, contains('release signing secrets are required'));
    expect(workflow, isNot(contains('APK is debug-signed.')));
    expect(workflow, contains(r'sha256sum "$APK" > SHA256SUMS.txt'));
    expect(workflow, contains('sha256sum -c SHA256SUMS.txt'));
    expect(workflow, contains(r'cmp "$SRC" "$DST"'));
    expect(workflow,
        contains("for abi in ('arm64-v8a', 'armeabi-v7a', 'x86_64')"));
    expect(workflow, contains('missing ABI'));
    expect(workflow, contains('20_000_000'));
    expect(workflow, contains('200_000_000'));
    expect(
      workflow,
      contains(
        r'dist/khiarati-v${{ steps.version.outputs.value }}.apk',
      ),
    );
    expect(workflow, contains("grep -q '{{' dist/release-notes.md"));
    expect(workflow, contains("if: startsWith(github.ref, 'refs/tags/v')"));
    expect(workflow, isNot(contains('continue-on-error: true')));

    final int buildIndex = workflow.indexOf('Build release APK');
    final int validateIndex = workflow.indexOf('Validate APK ZIP');
    final int signatureIndex = workflow.indexOf('Verify APK signatures');
    final int checksumIndex = workflow.indexOf('Write checksums');
    final int uploadIndex = workflow.indexOf('Upload workflow artifact');
    final int publishIndex = workflow.indexOf('Publish GitHub Release');
    expect(buildIndex, greaterThanOrEqualTo(0));
    expect(validateIndex, greaterThan(buildIndex));
    expect(checksumIndex, greaterThan(validateIndex));
    expect(signatureIndex, greaterThan(checksumIndex));
    expect(uploadIndex, greaterThan(signatureIndex));
    expect(publishIndex, greaterThan(uploadIndex));
  });

  test('release checksum manifest detects a corrupted artifact', () async {
    final String pubspec =
        File(p.join(repoRoot, 'pubspec.yaml')).readAsStringSync();
    final String version =
        RegExp(r'^version:\s*(\d+\.\d+\.\d+)\+', multiLine: true)
            .firstMatch(pubspec)!
            .group(1)!;
    final Directory dir =
        await Directory.systemTemp.createTemp('khiarati_checksum');
    addTearDown(() => dir.delete(recursive: true));
    final String apkName = 'khiarati-v$version.apk';
    final File apk = File(p.join(dir.path, apkName));
    await apk.writeAsString('verified release artifact bytes');

    final ProcessResult generated = await Process.run(
      'sha256sum',
      <String>[apkName],
      workingDirectory: dir.path,
    );
    expect(generated.exitCode, 0);
    await File(p.join(dir.path, 'SHA256SUMS.txt'))
        .writeAsString(generated.stdout as String);
    final ProcessResult valid = await Process.run(
      'sha256sum',
      <String>['-c', 'SHA256SUMS.txt'],
      workingDirectory: dir.path,
    );
    expect(valid.exitCode, 0, reason: '${valid.stdout}\n${valid.stderr}');

    await apk.writeAsString('corrupted release artifact bytes');
    final ProcessResult invalid = await Process.run(
      'sha256sum',
      <String>['-c', 'SHA256SUMS.txt'],
      workingDirectory: dir.path,
    );
    expect(invalid.exitCode, isNot(0));
  });

  test('release signing configuration fails closed and rejects debug fallback',
      () async {
    final Directory root =
        await Directory.systemTemp.createTemp('khiarati_android_signing');
    addTearDown(() => root.delete(recursive: true));
    createAndroidScaffold(root);

    final ProcessResult missingSecrets =
        await runConfigure(root: root, signingEnvironment: const {});
    expect(missingSecrets.exitCode, isNot(0));
    expect(missingSecrets.stderr, contains('ANDROID_KEYSTORE_BASE64'));
    expect(
      File(p.join(root.path, 'android', 'key.properties')).existsSync(),
      isFalse,
    );

    final String validBase64 = base64Encode(List<int>.filled(160, 1));
    final ProcessResult missingPassword = await runConfigure(
      root: root,
      signingEnvironment: <String, String>{
        'ANDROID_KEYSTORE_BASE64': validBase64,
      },
    );
    expect(missingPassword.exitCode, isNot(0));
    expect(missingPassword.stderr, contains('ANDROID_KEYSTORE_PASSWORD'));

    final ProcessResult shortKeystore = await runConfigure(
      root: root,
      signingEnvironment: <String, String>{
        'ANDROID_KEYSTORE_BASE64': 'abc',
        'ANDROID_KEYSTORE_PASSWORD': 'dummy-store-password',
        'ANDROID_KEY_ALIAS': 'dummy',
      },
    );
    expect(shortKeystore.exitCode, isNot(0));
    expect(shortKeystore.stderr, contains('does not decode'));

    final ProcessResult valid = await runConfigure(
      root: root,
      signingEnvironment: <String, String>{
        'ANDROID_KEYSTORE_BASE64': validBase64,
        'ANDROID_KEYSTORE_PASSWORD': 'dummy-store-password',
        'ANDROID_KEY_ALIAS': 'dummy',
        'ANDROID_KEY_PASSWORD': 'dummy-key-password',
      },
    );
    expect(valid.exitCode, 0, reason: '${valid.stdout}\n${valid.stderr}');
    expect(valid.stdout, isNot(contains('dummy-store-password')));
    expect(valid.stderr, isNot(contains('dummy-store-password')));
    expect(
      File(p.join(root.path, 'android', 'key.properties')).existsSync(),
      isTrue,
    );
    final String gradle = File(
      p.join(root.path, 'android', 'app', 'build.gradle.kts'),
    ).readAsStringSync();
    expect(gradle, contains('signingConfigs.getByName("release")'));
    expect(gradle, isNot(contains('signingConfigs.getByName("debug")')));
  });
}
