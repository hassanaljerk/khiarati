import 'package:flutter_test/flutter_test.dart';
import 'package:khiarati/data/database/schema_sql.dart';

Map<String, Object?> _xinfoRow({
  required int seqno,
  required String? name,
  int desc = 0,
  String coll = 'BINARY',
  int key = 1,
}) {
  return <String, Object?>{
    'seqno': seqno,
    'cid': seqno,
    'name': name,
    'desc': desc,
    'coll': coll,
    'key': key,
  };
}

Map<String, Object?> _infoRow(int seqno, String? name) {
  return <String, Object?>{'seqno': seqno, 'cid': seqno, 'name': name};
}

void main() {
  group('resolveIndexColumnMetadata', () {
    test('accepts complete index_xinfo metadata for canonical columns', () {
      final List<List<Object?>> columns = resolveIndexColumnMetadata(
        indexName: 'idx_questions_bank',
        indexSql: 'CREATE INDEX idx_questions_bank ON questions(bank_id)',
        tableSql: 'CREATE TABLE questions (bank_id INTEGER)',
        xinfoRows: <Map<String, Object?>>[
          _xinfoRow(seqno: 0, name: 'bank_id'),
          _xinfoRow(seqno: 1, name: null, key: 0),
        ],
        indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'bank_id')],
      );
      expect(
        columns,
        <List<Object?>>[
          <Object?>['bank_id', 0, 'BINARY'],
        ],
      );
    });

    test('accepts complete index_xinfo DESC and COLLATE metadata', () {
      final List<List<Object?>> columns = resolveIndexColumnMetadata(
        indexName: 'idx_desc_collate',
        indexSql: 'CREATE INDEX idx_desc_collate ON t(a COLLATE NOCASE DESC)',
        tableSql: 'CREATE TABLE t (a TEXT)',
        xinfoRows: <Map<String, Object?>>[
          _xinfoRow(
            seqno: 0,
            name: 'a',
            desc: 1,
            coll: 'NOCASE',
          ),
        ],
        indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'a')],
      );
      expect(
        columns,
        <List<Object?>>[
          <Object?>['a', 1, 'NOCASE'],
        ],
      );
    });

    test('keeps expression index name null from complete index_xinfo', () {
      final List<List<Object?>> columns = resolveIndexColumnMetadata(
        indexName: 'idx_expr',
        indexSql: 'CREATE INDEX idx_expr ON t(lower(a))',
        tableSql: 'CREATE TABLE t (a TEXT)',
        xinfoRows: <Map<String, Object?>>[
          _xinfoRow(seqno: 0, name: null),
        ],
        indexInfoRows: <Map<String, Object?>>[_infoRow(0, null)],
      );
      expect(
        columns,
        <List<Object?>>[
          <Object?>[null, 0, 'BINARY'],
        ],
      );
    });

    test('uses conservative SQL fallback when index_xinfo is missing', () {
      final List<List<Object?>> columns = resolveIndexColumnMetadata(
        indexName: 'idx_questions_bank',
        indexSql: 'CREATE INDEX idx_questions_bank ON questions(bank_id)',
        tableSql: 'CREATE TABLE questions (bank_id INTEGER)',
        xinfoRows: null,
        indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'bank_id')],
      );
      expect(
        columns,
        <List<Object?>>[
          <Object?>['bank_id', 0, 'BINARY'],
        ],
      );
    });

    test('uses SQL fallback for incomplete index_xinfo when SQL is reliable',
        () {
      final List<List<Object?>> columns = resolveIndexColumnMetadata(
        indexName: 'idx_questions_bank',
        indexSql: 'CREATE INDEX idx_questions_bank ON questions(bank_id)',
        tableSql: 'CREATE TABLE questions (bank_id INTEGER)',
        xinfoRows: <Map<String, Object?>>[
          <String, Object?>{
            'seqno': 0,
            'name': 'bank_id',
            'key': 1,
            // Missing desc and coll makes xinfo incomplete.
          },
        ],
        indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'bank_id')],
      );
      expect(
        columns,
        <List<Object?>>[
          <Object?>['bank_id', 0, 'BINARY'],
        ],
      );
    });

    test('supports canonical autoindexes when index_xinfo is unavailable', () {
      final List<List<Object?>> columns = resolveIndexColumnMetadata(
        indexName: 'sqlite_autoindex_options_1',
        indexSql: null,
        tableSql: 'CREATE TABLE options (a INTEGER, b INTEGER, UNIQUE(a, b))',
        xinfoRows: null,
        indexInfoRows: <Map<String, Object?>>[
          _infoRow(0, 'a'),
          _infoRow(1, 'b'),
        ],
        isAutoIndex: true,
      );
      expect(
        columns,
        <List<Object?>>[
          <Object?>['a', 0, 'BINARY'],
          <Object?>['b', 0, 'BINARY'],
        ],
      );
    });

    test(
        'autoindex fallback ignores DESC/COLLATE in comments, strings and '
        'quoted identifiers', () {
      final List<List<Object?>> columns = resolveIndexColumnMetadata(
        indexName: 'sqlite_autoindex_options_1',
        indexSql: null,
        tableSql: '''
          CREATE TABLE options (
            a INTEGER,
            b INTEGER,
            "DESC" TEXT,
            note TEXT DEFAULT 'COLLATE',
            -- DESC COLLATE
            UNIQUE(a, b)
          ) /* DESC COLLATE */
        ''',
        xinfoRows: const <Map<String, Object?>>[],
        indexInfoRows: <Map<String, Object?>>[
          _infoRow(0, 'a'),
          _infoRow(1, 'b'),
        ],
        isAutoIndex: true,
      );
      expect(
        columns,
        <List<Object?>>[
          <Object?>['a', 0, 'BINARY'],
          <Object?>['b', 0, 'BINARY'],
        ],
      );
    });

    test('autoindex fallback fails closed on DESC or COLLATE table DDL', () {
      for (final String tableSql in <String>[
        'CREATE TABLE options (a INTEGER, b INTEGER, UNIQUE(a DESC, b))',
        'CREATE TABLE options (a INTEGER PRIMARY KEY DESC, b INTEGER)',
        'CREATE TABLE options (a INTEGER, b INTEGER, UNIQUE(a COLLATE NOCASE, b))',
      ]) {
        expect(
          () => resolveIndexColumnMetadata(
            indexName: 'sqlite_autoindex_options_1',
            indexSql: null,
            tableSql: tableSql,
            xinfoRows: null,
            indexInfoRows: <Map<String, Object?>>[
              _infoRow(0, 'a'),
              _infoRow(1, 'b'),
            ],
            isAutoIndex: true,
          ),
          throwsA(isA<StateError>()),
          reason: tableSql,
        );
      }
    });

    test(
        'autoindex fallback fails closed on incomplete or contradictory '
        'metadata', () {
      // Explicit indexes with missing SQL remain unsupported.
      expect(
        () => resolveIndexColumnMetadata(
          indexName: 'idx_explicit_missing_sql',
          indexSql: null,
          tableSql: 'CREATE TABLE options (a INTEGER, b INTEGER)',
          xinfoRows: null,
          indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'a')],
        ),
        throwsA(isA<StateError>()),
      );
      // Incomplete non-empty index_xinfo is never silently replaced by
      // autoindex defaults.
      expect(
        () => resolveIndexColumnMetadata(
          indexName: 'sqlite_autoindex_options_1',
          indexSql: null,
          tableSql: 'CREATE TABLE options (a INTEGER, b INTEGER)',
          xinfoRows: <Map<String, Object?>>[
            <String, Object?>{
              'seqno': 0,
              'name': 'a',
              'key': 1,
              'desc': 0,
            },
          ],
          indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'a')],
          isAutoIndex: true,
        ),
        throwsA(isA<StateError>()),
      );
      // Missing index_info, missing table SQL, or expression columns fail.
      for (final List<Map<String, Object?>>? infoRows
          in <List<Map<String, Object?>>?>[
        null,
        const <Map<String, Object?>>[],
        <Map<String, Object?>>[_infoRow(0, null)],
      ]) {
        expect(
          () => resolveIndexColumnMetadata(
            indexName: 'sqlite_autoindex_options_1',
            indexSql: null,
            tableSql: 'CREATE TABLE options (a INTEGER, UNIQUE(a))',
            xinfoRows: null,
            indexInfoRows: infoRows,
            isAutoIndex: true,
          ),
          throwsA(isA<StateError>()),
        );
      }
      expect(
        () => resolveIndexColumnMetadata(
          indexName: 'sqlite_autoindex_options_1',
          indexSql: null,
          tableSql: null,
          xinfoRows: null,
          indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'a')],
          isAutoIndex: true,
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('fails closed on incomplete index_xinfo without reliable SQL', () {
      for (final List<Map<String, Object?>> incompleteRows
          in <List<Map<String, Object?>>>[
        <Map<String, Object?>>[
          <String, Object?>{
            'seqno': 0,
            'name': 'bank_id',
            'key': 1,
            'coll': 'BINARY',
          },
        ],
        <Map<String, Object?>>[
          <String, Object?>{
            'seqno': 0,
            'name': 'bank_id',
            'key': 1,
            'desc': 0,
          },
        ],
        <Map<String, Object?>>[
          <String, Object?>{
            'seqno': 0,
            'name': 'bank_id',
            'desc': 0,
            'coll': 'BINARY',
          },
        ],
        <Map<String, Object?>>[
          _xinfoRow(seqno: 0, name: null, key: 0),
        ],
      ]) {
        expect(
          () => resolveIndexColumnMetadata(
            indexName: 'sqlite_autoindex_questions_1',
            indexSql: null,
            tableSql: 'CREATE TABLE questions (bank_id INTEGER)',
            xinfoRows: incompleteRows,
            indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'bank_id')],
            isAutoIndex: true,
          ),
          throwsA(isA<StateError>()),
        );
      }
    });

    test('SQL fallback verifies DESC and COLLATE incompatibilities', () {
      final List<List<Object?>> descColumns = resolveIndexColumnMetadata(
        indexName: 'idx_desc',
        indexSql: 'CREATE INDEX idx_desc ON questions(bank_id DESC)',
        tableSql: 'CREATE TABLE questions (bank_id INTEGER)',
        xinfoRows: const <Map<String, Object?>>[],
        indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'bank_id')],
      );
      expect(
        descColumns,
        <List<Object?>>[
          <Object?>['bank_id', 1, 'BINARY'],
        ],
      );

      final List<List<Object?>> collateColumns = resolveIndexColumnMetadata(
        indexName: 'idx_collate',
        indexSql:
            'CREATE INDEX idx_collate ON questions(bank_id COLLATE NOCASE)',
        tableSql: 'CREATE TABLE questions (bank_id INTEGER)',
        xinfoRows: const <Map<String, Object?>>[],
        indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'bank_id')],
      );
      expect(
        collateColumns,
        <List<Object?>>[
          <Object?>['bank_id', 0, 'NOCASE'],
        ],
      );
    });

    test('SQL fallback rejects unknown default collation and expressions', () {
      expect(
        () => resolveIndexColumnMetadata(
          indexName: 'idx_questions_bank',
          indexSql: 'CREATE INDEX idx_questions_bank ON questions(bank_id)',
          tableSql: 'CREATE TABLE questions (bank_id TEXT COLLATE NOCASE)',
          xinfoRows: null,
          indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'bank_id')],
        ),
        throwsA(isA<StateError>()),
      );

      expect(
        () => resolveIndexColumnMetadata(
          indexName: 'idx_expr',
          indexSql: 'CREATE INDEX idx_expr ON questions(lower(bank_id))',
          tableSql: 'CREATE TABLE questions (bank_id TEXT)',
          xinfoRows: null,
          indexInfoRows: <Map<String, Object?>>[_infoRow(0, null)],
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('SQL fallback rejects missing or mismatched index_info metadata', () {
      expect(
        () => resolveIndexColumnMetadata(
          indexName: 'idx_questions_bank',
          indexSql: 'CREATE INDEX idx_questions_bank ON questions(bank_id)',
          tableSql: 'CREATE TABLE questions (bank_id INTEGER)',
          xinfoRows: null,
          indexInfoRows: null,
        ),
        throwsA(isA<StateError>()),
      );

      expect(
        () => resolveIndexColumnMetadata(
          indexName: 'idx_questions_bank',
          indexSql: 'CREATE INDEX idx_questions_bank ON questions(bank_id)',
          tableSql: 'CREATE TABLE questions (bank_id INTEGER)',
          xinfoRows: null,
          indexInfoRows: <Map<String, Object?>>[_infoRow(0, 'other_column')],
        ),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('parseForeignKeyMatchClauses', () {
    const String basePrefix =
        'CREATE TABLE t (x INTEGER REFERENCES p(id) ON DELETE CASCADE ';
    const String baseSuffix = ')';

    test('canonical table SQL without MATCH returns no clauses', () {
      expect(
        parseForeignKeyMatchClauses(
          'CREATE TABLE t (x INTEGER REFERENCES p(id) ON DELETE CASCADE)',
        ),
        isEmpty,
      );
    });

    test('normalizes unquoted and quoted MATCH forms consistently', () {
      for (final String clause in <String>[
        'MATCH FULL',
        'MATCH "FULL"',
        "MATCH 'FULL'",
        'MATCH [FULL]',
        'MATCH `FULL`',
        'match\n  full',
        '/* comment */ MATCH\t"full"',
      ]) {
        expect(
          parseForeignKeyMatchClauses('$basePrefix$clause$baseSuffix'),
          <String>['FULL'],
          reason: clause,
        );
      }
      expect(
        parseForeignKeyMatchClauses('${basePrefix}MATCH SIMPLE$baseSuffix'),
        <String>['SIMPLE'],
      );
    });

    test('sorts multiple MATCH clauses deterministically', () {
      expect(
        parseForeignKeyMatchClauses(
          'CREATE TABLE t ('
          'a INTEGER REFERENCES p(id) MATCH SIMPLE, '
          'b INTEGER REFERENCES p(id) MATCH FULL)',
        ),
        <String>['FULL', 'SIMPLE'],
      );
    });

    test('rejects unrelated MATCH tokens fail-closed', () {
      expect(
        () => parseForeignKeyMatchClauses(
          'CREATE TABLE t (x TEXT CHECK (x MATCH \'pattern\'))',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('ignores quoted identifiers and string literals named MATCH', () {
      expect(
        parseForeignKeyMatchClauses(
          'CREATE TABLE t ("MATCH" TEXT DEFAULT \'MATCH FULL\')',
        ),
        isEmpty,
      );
    });
  });

  group('isVirtualTableSql', () {
    test('recognizes CREATE VIRTUAL TABLE declarations', () {
      expect(
        isVirtualTableSql('CREATE VIRTUAL TABLE f USING fts5(content)'),
        isTrue,
      );
      expect(
        isVirtualTableSql(
          '/* comment */ create virtual table if not exists main.f '
          'using fts5(content)',
        ),
        isTrue,
      );
    });

    test('does not confuse ordinary tables, quoted text or string literals',
        () {
      expect(
        isVirtualTableSql('CREATE TABLE t (virtual TEXT, table_name TEXT)'),
        isFalse,
      );
      expect(
        isVirtualTableSql('CREATE TABLE "VIRTUAL" (content TEXT)'),
        isFalse,
      );
      expect(
        isVirtualTableSql(
          "CREATE TABLE t (content TEXT DEFAULT 'CREATE VIRTUAL TABLE')",
        ),
        isFalse,
      );
      expect(isVirtualTableSql(null), isFalse);
    });
  });

  group('findUnsupportedTableFeatures', () {
    test('canonical table DDL has no unsupported features', () {
      expect(
        findUnsupportedTableFeatures(
          'CREATE TABLE t (id INTEGER PRIMARY KEY, a TEXT NOT NULL DEFAULT \'\')',
        ),
        isEmpty,
      );
    });

    test('reports CHECK, COLLATE, ON CONFLICT and DEFERRABLE features', () {
      expect(
        findUnsupportedTableFeatures(
          'CREATE TABLE t (a INTEGER CHECK(a > 0))',
        ),
        <String>['CHECK'],
      );
      expect(
        findUnsupportedTableFeatures(
          'CREATE TABLE t (a TEXT COLLATE NOCASE)',
        ),
        <String>['COLLATE'],
      );
      expect(
        findUnsupportedTableFeatures(
          'CREATE TABLE t (a INTEGER UNIQUE ON CONFLICT REPLACE)',
        ),
        <String>['ON CONFLICT'],
      );
      expect(
        findUnsupportedTableFeatures(
          'CREATE TABLE t (a INTEGER REFERENCES p(id) DEFERRABLE INITIALLY DEFERRED)',
        ),
        <String>['DEFERRABLE/INITIALLY'],
      );
    });
  });
}
