import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/services/persisted_page_store.dart';
import 'package:khiarati/domain/services/page_processing.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('khiarati_pages');
  });

  tearDown(() async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  });

  PersistedPageStore store({String? version}) => PersistedPageStore(
        directory: p.join(dir.path, 'pages'),
        extractionVersion: version ?? SourcePageExtractor.extractionVersion,
      );

  test('new extraction is saved and unchanged source reuses persisted pages',
      () async {
    const SourcePageExtractor extractor = SourcePageExtractor();
    final PersistedPageStore pages = store();
    final PageExtractionResult extraction =
        extractor.extractText('Alpha page.\fBeta page.', sourceTitle: 'Notes');
    await pages.save(
      extraction: extraction,
      pages: extraction.pages,
      sourceKind: 'text',
      sourceTitle: 'Notes',
      ownerId: 1,
    );

    final PersistedPageDocument? loaded = await pages.load(
      fingerprint: extraction.sourceFingerprint,
      ownerId: 1,
    );
    expect(loaded, isNotNull);
    expect(loaded!.pageCount, 2);
    expect(loaded.extractionVersion, SourcePageExtractor.extractionVersion);
    expect(loaded.pages.length, 2);
    expect(loaded.pages[0].pageNumber, 1);
    expect(loaded.pages[0].text, 'Alpha page.');
    expect(loaded.pages[1].pageNumber, 2);
    expect(loaded.pages[1].text, 'Beta page.');
    expect(loaded.updatedAt.millisecondsSinceEpoch, greaterThan(0));

    final DateTime firstUpdated = loaded.updatedAt;
    final PersistedPageDocument? second = await pages.load(
      fingerprint: extraction.sourceFingerprint,
      ownerId: 1,
    );
    expect(second!.updatedAt, firstUpdated);
    expect(
      second.pages.map((SourcePage page) => page.text).toList(),
      <String>['Alpha page.', 'Beta page.'],
    );
  });

  test('changed source gets a new fingerprint and does not overwrite old pages',
      () async {
    const SourcePageExtractor extractor = SourcePageExtractor();
    final PersistedPageStore pages = store();
    final PageExtractionResult first =
        extractor.extractText('Original source.');
    final PageExtractionResult changed =
        extractor.extractText('Changed source content.');
    expect(first.sourceFingerprint, isNot(changed.sourceFingerprint));
    await pages.save(
      extraction: first,
      pages: first.pages,
      sourceKind: 'text',
      sourceTitle: 'Notes',
      ownerId: 1,
    );
    await pages.save(
      extraction: changed,
      pages: changed.pages,
      sourceKind: 'text',
      sourceTitle: 'Notes',
      ownerId: 1,
    );
    final PersistedPageDocument? oldDoc = await pages.load(
      fingerprint: first.sourceFingerprint,
      ownerId: 1,
    );
    final PersistedPageDocument? newDoc = await pages.load(
      fingerprint: changed.sourceFingerprint,
      ownerId: 1,
    );
    expect(oldDoc!.pages.single.text, 'Original source.');
    expect(newDoc!.pages.single.text, 'Changed source content.');
  });

  test('changed extraction version forces safe reprocessing', () async {
    const SourcePageExtractor extractor = SourcePageExtractor();
    final PageExtractionResult extraction = extractor.extractText('Page text.');
    final PersistedPageStore oldStore = store(version: 'old-extractor-v0');
    await oldStore.save(
      extraction: extraction,
      pages: extraction.pages,
      sourceKind: 'text',
      sourceTitle: 'Notes',
      ownerId: 1,
    );
    expect(
      await store().load(
        fingerprint: extraction.sourceFingerprint,
        ownerId: 1,
      ),
      isNull,
    );
    final PersistedPageStore current = store();
    await current.save(
      extraction: extraction,
      pages: extraction.pages,
      sourceKind: 'text',
      sourceTitle: 'Notes',
      ownerId: 1,
    );
    final PersistedPageDocument? loaded = await current.load(
      fingerprint: extraction.sourceFingerprint,
      ownerId: 1,
    );
    expect(loaded, isNotNull);
    expect(loaded!.extractionVersion, SourcePageExtractor.extractionVersion);
  });

  test('owner isolation and duplicate-job guard are preserved', () async {
    const SourcePageExtractor extractor = SourcePageExtractor();
    final PersistedPageStore pages = store();
    final PageExtractionResult extraction =
        extractor.extractText('Owned page.');
    await pages.save(
      extraction: extraction,
      pages: extraction.pages,
      sourceKind: 'text',
      sourceTitle: 'Notes',
      ownerId: 7,
    );
    expect(
      await pages.load(
        fingerprint: extraction.sourceFingerprint,
        ownerId: 7,
      ),
      isNotNull,
    );
    expect(
      await pages.load(
        fingerprint: extraction.sourceFingerprint,
        ownerId: 8,
      ),
      isNull,
    );

    expect(pages.beginJob(extraction.sourceFingerprint, ownerId: 7), isTrue);
    expect(pages.beginJob(extraction.sourceFingerprint, ownerId: 7), isFalse);
    expect(pages.beginJob(extraction.sourceFingerprint, ownerId: 8), isTrue);
    pages.endJob(extraction.sourceFingerprint, ownerId: 7);
    expect(pages.beginJob(extraction.sourceFingerprint, ownerId: 7), isTrue);
    pages.endJob(extraction.sourceFingerprint, ownerId: 7);
    pages.endJob(extraction.sourceFingerprint, ownerId: 8);
  });

  test('per-page failure, skip and completion states survive reload', () async {
    const SourcePageExtractor extractor = SourcePageExtractor();
    final PersistedPageStore pages = store();
    final PageExtractionResult extraction =
        extractor.extractText('One.\f\fThree.');
    final List<SourcePage> states = <SourcePage>[
      extraction.pages[0].copyWith(status: SourcePageStatus.completed),
      extraction.pages[1].copyWith(
        status: SourcePageStatus.skipped,
        skipReason: 'Blank or irrelevant page.',
      ),
      extraction.pages[2].copyWith(
        status: SourcePageStatus.failed,
        error: 'temporary failure',
      ),
    ];
    await pages.save(
      extraction: extraction,
      pages: states,
      sourceKind: 'text',
      sourceTitle: 'Notes',
      ownerId: 3,
    );
    final PersistedPageDocument? loaded = await pages.load(
      fingerprint: extraction.sourceFingerprint,
      ownerId: 3,
    );
    expect(loaded!.pages.map((SourcePage page) => page.pageNumber),
        <int>[1, 2, 3]);
    expect(loaded.pages[0].status, SourcePageStatus.completed);
    expect(loaded.pages[1].status, SourcePageStatus.skipped);
    expect(loaded.pages[1].skipReason, contains('Blank'));
    expect(loaded.pages[2].status, SourcePageStatus.failed);
    expect(loaded.pages[2].error, 'temporary failure');

    final List<SourcePage> resumed = <SourcePage>[
      loaded.pages[0],
      loaded.pages[1],
      loaded.pages[2].copyWith(
        status: SourcePageStatus.completed,
        error: '',
      ),
    ];
    await pages.save(
      extraction: extraction,
      pages: resumed,
      sourceKind: 'text',
      sourceTitle: 'Notes',
      ownerId: 3,
    );
    final PersistedPageDocument? afterResume = await pages.load(
      fingerprint: extraction.sourceFingerprint,
      ownerId: 3,
    );
    expect(afterResume!.pages[2].status, SourcePageStatus.completed);
    expect(afterResume.pages[2].error, isEmpty);
  });

  test('corrupted page store file fails closed as cache miss', () async {
    const SourcePageExtractor extractor = SourcePageExtractor();
    final PersistedPageStore pages = store();
    final PageExtractionResult extraction = extractor.extractText('Page.');
    await pages.save(
      extraction: extraction,
      pages: extraction.pages,
      sourceKind: 'text',
      sourceTitle: 'Notes',
      ownerId: 1,
    );
    final List<File> files = Directory(p.join(dir.path, 'pages'))
        .listSync()
        .whereType<File>()
        .toList();
    expect(files, hasLength(1));
    await files.single.writeAsString('{not valid json');
    expect(
      await pages.load(
        fingerprint: extraction.sourceFingerprint,
        ownerId: 1,
      ),
      isNull,
    );
  });
}
