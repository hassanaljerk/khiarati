// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/core/constants/app_constants.dart';
import 'package:khiarati/data/services/source_text_extraction_service.dart';
import 'package:khiarati/domain/services/content_fingerprint.dart';

const List<int> _legacyK = <int>[
  0x428a2f98,
  0x71374491,
  0xb5c0fbcf,
  0xe9b5dba5,
  0x3956c25b,
  0x59f111f1,
  0x923f82a4,
  0xab1c5ed5,
  0xd807aa98,
  0x12835b01,
  0x243185be,
  0x550c7dc3,
  0x72be5d74,
  0x80deb1fe,
  0x9bdc06a7,
  0xc19bf174,
  0xe49b69c1,
  0xefbe4786,
  0x0fc19dc6,
  0x240ca1cc,
  0x2de92c6f,
  0x4a7484aa,
  0x5cb0a9dc,
  0x76f988da,
  0x983e5152,
  0xa831c66d,
  0xb00327c8,
  0xbf597fc7,
  0xc6e00bf3,
  0xd5a79147,
  0x06ca6351,
  0x14292967,
  0x27b70a85,
  0x2e1b2138,
  0x4d2c6dfc,
  0x53380d13,
  0x650a7354,
  0x766a0abb,
  0x81c2c92e,
  0x92722c85,
  0xa2bfe8a1,
  0xa81a664b,
  0xc24b8b70,
  0xc76c51a3,
  0xd192e819,
  0xd6990624,
  0xf40e3585,
  0x106aa070,
  0x19a4c116,
  0x1e376c08,
  0x2748774c,
  0x34b0bcb5,
  0x391c0cb3,
  0x4ed8aa4a,
  0x5b9cca4f,
  0x682e6ff3,
  0x748f82ee,
  0x78a5636f,
  0x84c87814,
  0x8cc70208,
  0x90befffa,
  0xa4506ceb,
  0xbef9a3f7,
  0xc67178f2,
];

const List<int> _legacyInitial = <int>[
  0x6a09e667,
  0xbb67ae85,
  0x3c6ef372,
  0xa54ff53a,
  0x510e527f,
  0x9b05688c,
  0x1f83d9ab,
  0x5be0cd19,
];

int _rotr(int value, int bits) {
  final int v = value & 0xffffffff;
  return ((v >> bits) | ((v << (32 - bits)) & 0xffffffff)) & 0xffffffff;
}

/// Baseline handwritten SHA-256 from commit 62f7bd4, kept only as the
/// before-benchmark reference.
String _legacySha256Hex(List<int> bytes) {
  final int bitLength = bytes.length * 8;
  final int paddedLength = ((bytes.length + 9 + 63) ~/ 64) * 64;
  final List<int> data = List<int>.filled(paddedLength, 0);
  for (int i = 0; i < bytes.length; i++) {
    data[i] = bytes[i] & 0xff;
  }
  data[bytes.length] = 0x80;
  final int lengthOffset = paddedLength - 8;
  final int highBits = bytes.length >> 29;
  final int lowBits = bitLength & 0xffffffff;
  data[lengthOffset] = (highBits >> 24) & 0xff;
  data[lengthOffset + 1] = (highBits >> 16) & 0xff;
  data[lengthOffset + 2] = (highBits >> 8) & 0xff;
  data[lengthOffset + 3] = highBits & 0xff;
  data[lengthOffset + 4] = (lowBits >> 24) & 0xff;
  data[lengthOffset + 5] = (lowBits >> 16) & 0xff;
  data[lengthOffset + 6] = (lowBits >> 8) & 0xff;
  data[lengthOffset + 7] = lowBits & 0xff;
  final List<int> hash = List<int>.of(_legacyInitial);
  final List<int> words = List<int>.filled(64, 0);
  for (int offset = 0; offset < paddedLength; offset += 64) {
    for (int i = 0; i < 16; i++) {
      final int index = offset + i * 4;
      words[i] = ((data[index] << 24) |
              (data[index + 1] << 16) |
              (data[index + 2] << 8) |
              data[index + 3]) &
          0xffffffff;
    }
    for (int i = 16; i < 64; i++) {
      final int s0 = _rotr(words[i - 15], 7) ^
          _rotr(words[i - 15], 18) ^
          (words[i - 15] >> 3);
      final int s1 = _rotr(words[i - 2], 17) ^
          _rotr(words[i - 2], 19) ^
          (words[i - 2] >> 10);
      words[i] = (words[i - 16] + s0 + words[i - 7] + s1) & 0xffffffff;
    }
    int a = hash[0];
    int b = hash[1];
    int c = hash[2];
    int d = hash[3];
    int e = hash[4];
    int f = hash[5];
    int g = hash[6];
    int h = hash[7];
    for (int i = 0; i < 64; i++) {
      final int s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
      final int ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final int temp1 = (h + s1 + ch + _legacyK[i] + words[i]) & 0xffffffff;
      final int s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
      final int maj = (a & b) ^ (a & c) ^ (b & c);
      final int temp2 = (s0 + maj) & 0xffffffff;
      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }
    hash[0] = (hash[0] + a) & 0xffffffff;
    hash[1] = (hash[1] + b) & 0xffffffff;
    hash[2] = (hash[2] + c) & 0xffffffff;
    hash[3] = (hash[3] + d) & 0xffffffff;
    hash[4] = (hash[4] + e) & 0xffffffff;
    hash[5] = (hash[5] + f) & 0xffffffff;
    hash[6] = (hash[6] + g) & 0xffffffff;
    hash[7] = (hash[7] + h) & 0xffffffff;
  }
  final StringBuffer out = StringBuffer();
  for (final int word in hash) {
    out.write(word.toRadixString(16).padLeft(8, '0'));
  }
  return out.toString();
}

String _legacyFingerprint(List<int> bytes) =>
    'pdf:${bytes.length}:${_legacySha256Hex(bytes)}';

double _measureSync(void Function() action, int runs) {
  final Stopwatch watch = Stopwatch()..start();
  for (int i = 0; i < runs; i++) {
    action();
  }
  watch.stop();
  return watch.elapsedMicroseconds / 1000 / runs;
}

Future<double> _measureAsync(Future<void> Function() action, int runs) async {
  final Stopwatch watch = Stopwatch()..start();
  for (int i = 0; i < runs; i++) {
    await action();
  }
  watch.stop();
  return watch.elapsedMicroseconds / 1000 / runs;
}

Future<({Uint8List bytes, File file})> _fixture(
  Directory dir,
  int size,
) async {
  final Uint8List bytes = Uint8List(size);
  for (int i = 0; i < bytes.length; i++) {
    bytes[i] = i & 0xff;
  }
  final File file = File('${dir.path}/bench_$size.pdf');
  await file.writeAsBytes(bytes, flush: true);
  return (bytes: bytes, file: file);
}

void main() {
  final List<({String label, int size, int runs})> sizes =
      <({String label, int size, int runs})>[
    (label: 'small_128KiB', size: 128 * 1024, runs: 5),
    (label: 'medium_2MiB', size: 2 * 1024 * 1024, runs: 2),
    (label: 'large_16MiB', size: 16 * 1024 * 1024, runs: 1),
    (
      label: 'max_aiMaxPdfBytes',
      size: AppConstants.aiMaxPdfBytes,
      runs: 1,
    ),
  ];

  test('benchmark baseline legacy hash matches package SHA-256', () {
    final Uint8List sample =
        Uint8List.fromList(<int>[0, 1, 2, 3, 250, 251, 252, 253]);
    expect(_legacySha256Hex(sample), ContentFingerprint.sha256Hex(sample));
  });

  for (final ({String label, int size, int runs}) entry in sizes) {
    test('hash benchmark ${entry.label}', () async {
      final Directory dir =
          await Directory.systemTemp.createTemp('khiarati_bench_hash');
      try {
        final ({Uint8List bytes, File file}) input =
            await _fixture(dir, entry.size);
        final double hashBefore = _measureSync(
          () => _legacySha256Hex(input.bytes),
          entry.runs,
        );
        final double hashAfter = _measureSync(
          () => ContentFingerprint.sha256Hex(input.bytes),
          entry.runs,
        );
        final double fileHashBefore = await _measureAsync(() async {
          final Uint8List saved = await input.file.readAsBytes();
          _legacyFingerprint(saved);
        }, entry.runs);
        final double fileHashAfter = await _measureAsync(() async {
          await ContentFingerprint.forPdfFile(input.file.path);
        }, entry.runs);
        print(
          'BENCHMARK_HASH label=${entry.label} bytes=${entry.size} '
          'runs=${entry.runs} hash_before_ms=${hashBefore.toStringAsFixed(3)} '
          'hash_after_ms=${hashAfter.toStringAsFixed(3)} '
          'file_hash_before_ms=${fileHashBefore.toStringAsFixed(3)} '
          'file_hash_after_ms=${fileHashAfter.toStringAsFixed(3)}',
        );
      } finally {
        if (dir.existsSync()) await dir.delete(recursive: true);
      }
    });

    test('comparison benchmark ${entry.label}', () async {
      final Directory dir =
          await Directory.systemTemp.createTemp('khiarati_bench_cmp');
      try {
        final ({Uint8List bytes, File file}) input =
            await _fixture(dir, entry.size);
        expect(
          await SourceTextExtractionService.hasIdenticalContent(
            input.file.path,
            input.bytes,
          ),
          isTrue,
        );
        final double compareBefore = await _measureAsync(() async {
          final Uint8List saved = await input.file.readAsBytes();
          if (_legacyFingerprint(saved) != _legacyFingerprint(input.bytes)) {
            throw StateError('legacy comparison mismatch');
          }
        }, entry.runs);
        final double compareAfter = await _measureAsync(() async {
          await SourceTextExtractionService.hasIdenticalContent(
            input.file.path,
            input.bytes,
          );
        }, entry.runs);
        final Uint8List shorter = Uint8List.view(
          input.bytes.buffer,
          input.bytes.offsetInBytes,
          input.bytes.length - 1,
        );
        final double differentLengthBefore = await _measureAsync(() async {
          final Uint8List saved = await input.file.readAsBytes();
          if (_legacyFingerprint(saved) == _legacyFingerprint(shorter)) {
            throw StateError('legacy different-length mismatch');
          }
        }, 1);
        final double differentLengthAfter = await _measureAsync(() async {
          if (await SourceTextExtractionService.hasIdenticalContent(
            input.file.path,
            shorter,
          )) {
            throw StateError('different-length comparison mismatch');
          }
        }, entry.runs);
        print(
          'BENCHMARK_COMPARE label=${entry.label} bytes=${entry.size} '
          'runs=${entry.runs} compare_before_ms=${compareBefore.toStringAsFixed(3)} '
          'compare_after_ms=${compareAfter.toStringAsFixed(3)} '
          'diff_len_before_ms=${differentLengthBefore.toStringAsFixed(3)} '
          'diff_len_after_ms=${differentLengthAfter.toStringAsFixed(3)}',
        );
      } finally {
        if (dir.existsSync()) await dir.delete(recursive: true);
      }
    });
  }
}
