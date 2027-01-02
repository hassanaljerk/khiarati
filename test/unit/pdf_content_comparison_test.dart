import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/services/source_text_extraction_service.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_pdf_compare');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  Future<File> writeFile(String name, List<int> bytes) async {
    final File file = File(p.join(dir.path, name));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  test('different file length returns false without reading chunks', () async {
    final File file =
        await writeFile('different-length.pdf', <int>[1, 2, 3, 4]);
    final List<int> chunkReads = <int>[];
    final bool equal = await SourceTextExtractionService.hasIdenticalContent(
      file.path,
      Uint8List.fromList(<int>[1, 2, 3]),
      chunkSize: 2,
      onChunkRead: (int chunk, int _) => chunkReads.add(chunk),
    );
    expect(equal, isFalse);
    expect(chunkReads, isEmpty);
  });

  test('identical file returns true after all bounded chunks match', () async {
    final List<int> bytes = List<int>.generate(10, (int i) => i);
    final File file = await writeFile('identical.pdf', bytes);
    final List<int> chunkReads = <int>[];
    final List<int> chunkLengths = <int>[];
    final bool equal = await SourceTextExtractionService.hasIdenticalContent(
      file.path,
      Uint8List.fromList(bytes),
      chunkSize: 4,
      onChunkRead: (int chunk, int length) {
        chunkReads.add(chunk);
        chunkLengths.add(length);
      },
    );
    expect(equal, isTrue);
    expect(chunkReads, <int>[0, 1, 2]);
    expect(chunkLengths, <int>[4, 4, 2]);
  });

  test('same-length different bytes returns false', () async {
    final File file = await writeFile(
      'same-length-different.pdf',
      <int>[1, 2, 3, 4, 5, 6, 7, 8],
    );
    final List<int> chunkReads = <int>[];
    final bool equal = await SourceTextExtractionService.hasIdenticalContent(
      file.path,
      Uint8List.fromList(<int>[1, 2, 3, 4, 5, 6, 7, 9]),
      chunkSize: 4,
      onChunkRead: (int chunk, int _) => chunkReads.add(chunk),
    );
    expect(equal, isFalse);
    expect(chunkReads, <int>[0, 1]);
  });

  test('comparison stops at the first differing chunk', () async {
    final File file = await writeFile(
      'early-stop.pdf',
      <int>[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
    );
    final List<int> chunkReads = <int>[];
    final bool equal = await SourceTextExtractionService.hasIdenticalContent(
      file.path,
      Uint8List.fromList(<int>[0, 9, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]),
      chunkSize: 4,
      onChunkRead: (int chunk, int _) => chunkReads.add(chunk),
    );
    expect(equal, isFalse);
    // The differing byte is in the first chunk; later chunks are never read.
    expect(chunkReads, <int>[0]);
  });
}
