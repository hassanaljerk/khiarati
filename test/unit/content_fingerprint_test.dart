import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/domain/services/content_fingerprint.dart';

void main() {
  test('SHA-256 matches standard test vectors', () {
    expect(
      ContentFingerprint.sha256Hex(const <int>[]),
      'e3b0c44298fc1c149afbf4c8996fb924'
      '27ae41e4649b934ca495991b7852b855',
    );
    expect(
      ContentFingerprint.sha256Hex(utf8.encode('abc')),
      'ba7816bf8f01cfea414140de5dae2223'
      'b00361a396177a9cb410ff61f20015ad',
    );
    expect(
      ContentFingerprint.sha256Hex(List<int>.filled(1000, 97)),
      '41edece42d63e8d9bf515a9ba6932e1c'
      '20cbc9f5a5d134645adb5db1b9737ea3',
    );
  });

  test('PDF fingerprint is deterministic and distinguishes same-length content',
      () {
    final List<int> first = utf8.encode('%PDF-1.4 same length A');
    final List<int> second = utf8.encode('%PDF-1.4 same length B');
    expect(first.length, second.length);
    final String fpFirst = ContentFingerprint.forPdfBytes(first);
    expect(fpFirst, ContentFingerprint.forPdfBytes(first));
    expect(fpFirst, startsWith('pdf:${first.length}:'));
    expect(fpFirst.length, 'pdf:'.length + '${first.length}:'.length + 64);
    expect(fpFirst, isNot(ContentFingerprint.forPdfBytes(second)));
    expect(
      ContentFingerprint.forPdfBytes(const <int>[]),
      startsWith('pdf:0:'),
    );
  });

  test('text fingerprint hashes actual UTF-8 bytes and cache hash is SHA-256',
      () {
    expect(
      ContentFingerprint.forText('الخلية'),
      startsWith('text:12:'),
    );
    expect(
      ContentFingerprint.forText('الخلية'),
      isNot(ContentFingerprint.forText('خلية')),
    );
    expect(ContentFingerprint.cacheKeyHash('key'), hasLength(64));
    expect(
      ContentFingerprint.cacheKeyHash('key'),
      ContentFingerprint.cacheKeyHash('key'),
    );
  });
}
