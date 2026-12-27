/// Pure SQLite schema-SQL helpers used by the v9 compatibility preflight.
///
/// This file intentionally has no Flutter/sqflite imports so its normalization
/// and fail-closed parsing can be tested deterministically on every
/// environment, independent of the host SQLite version.
///
/// Older SQLite compatibility policy (Option B): explicit indexes use a
/// conservative CREATE INDEX parser when index_xinfo is unavailable; canonical
/// table-constraint autoindexes may use PRAGMA index_info only when
/// index_xinfo is genuinely absent/empty and the complete stored table DDL
/// proves the absence of DESC/COLLATE tokens. Any ambiguous, expression,
/// descending, collated or incomplete metadata fails closed.
library;

class _SchemaSqlToken {
  const _SchemaSqlToken(this.kind, this.value, this.depth);

  final String kind; // word, ident, string, symbol
  final String value;
  final int depth;
}

bool _isSchemaSqlWordChar(String ch) {
  if (ch.isEmpty) return false;
  final int c = ch.codeUnitAt(0);
  return (c >= 48 && c <= 57) ||
      (c >= 65 && c <= 90) ||
      (c >= 97 && c <= 122) ||
      c == 95 ||
      c == 36;
}

List<_SchemaSqlToken> _lexSchemaSql(String sql) {
  final List<_SchemaSqlToken> tokens = <_SchemaSqlToken>[];
  int depth = 0;
  int i = 0;
  while (i < sql.length) {
    final String ch = sql[i];
    if (ch.trim().isEmpty) {
      i++;
      continue;
    }
    if (ch == '-' && i + 1 < sql.length && sql[i + 1] == '-') {
      i += 2;
      while (i < sql.length && sql[i] != '\n' && sql[i] != '\r') {
        i++;
      }
      continue;
    }
    if (ch == '/' && i + 1 < sql.length && sql[i + 1] == '*') {
      i += 2;
      bool closed = false;
      while (i + 1 < sql.length) {
        if (sql[i] == '*' && sql[i + 1] == '/') {
          i += 2;
          closed = true;
          break;
        }
        i++;
      }
      if (!closed) {
        throw StateError(
          'Unterminated SQL block comment in stored schema SQL. '
          'Refusing to modify the database.',
        );
      }
      continue;
    }
    if (ch == "'" || ch == '"' || ch == '`' || ch == '[') {
      final String close = ch == '[' ? ']' : ch;
      final String kind = ch == "'" ? 'string' : 'ident';
      i++;
      final StringBuffer value = StringBuffer();
      bool closed = false;
      while (i < sql.length) {
        final String current = sql[i];
        if (current == close) {
          if (ch != '[' && i + 1 < sql.length && sql[i + 1] == close) {
            value.write(close);
            i += 2;
            continue;
          }
          i++;
          closed = true;
          break;
        }
        value.write(current);
        i++;
      }
      if (!closed) {
        throw StateError(
          'Unterminated quoted SQL token in stored schema SQL. '
          'Refusing to modify the database.',
        );
      }
      tokens.add(_SchemaSqlToken(kind, value.toString(), depth));
      continue;
    }
    if (ch == '(') {
      tokens.add(_SchemaSqlToken('symbol', '(', depth));
      depth++;
      i++;
      continue;
    }
    if (ch == ')') {
      if (depth > 0) depth--;
      tokens.add(_SchemaSqlToken('symbol', ')', depth));
      i++;
      continue;
    }
    if (_isSchemaSqlWordChar(ch)) {
      final int start = i;
      i++;
      while (i < sql.length && _isSchemaSqlWordChar(sql[i])) {
        i++;
      }
      tokens.add(
        _SchemaSqlToken('word', sql.substring(start, i).toUpperCase(), depth),
      );
      continue;
    }
    tokens.add(_SchemaSqlToken('symbol', ch, depth));
    i++;
  }
  return tokens;
}

/// Returns unquoted SQL words (outside string literals, quoted identifiers and
/// comments), uppercased in source order.
List<String> schemaSqlWords(String sql) {
  return <String>[
    for (final _SchemaSqlToken token in _lexSchemaSql(sql))
      if (token.kind == 'word') token.value,
  ];
}

/// Returns true when stored CREATE TABLE SQL declares a virtual table.
bool isVirtualTableSql(String? sql) {
  if (sql == null) return false;
  final List<String> words = schemaSqlWords(sql);
  return words.length >= 3 &&
      words[0] == 'CREATE' &&
      words[1] == 'VIRTUAL' &&
      words[2] == 'TABLE';
}

/// Detects semantic table-DDL features that the canonical v9 schema contract
/// does not include and that cannot be normalized safely without a full DDL
/// parser. Their presence fails the schema closed as unsupported.
List<String> findUnsupportedTableFeatures(String? sql) {
  if (sql == null) return const <String>[];
  final Set<String> features = <String>{};
  for (final _SchemaSqlToken token in _lexSchemaSql(sql)) {
    if (token.kind != 'word') continue;
    switch (token.value) {
      case 'CHECK':
        features.add('CHECK');
        break;
      case 'COLLATE':
        features.add('COLLATE');
        break;
      case 'CONFLICT':
        features.add('ON CONFLICT');
        break;
      case 'DEFERRABLE':
      case 'INITIALLY':
        features.add('DEFERRABLE/INITIALLY');
        break;
    }
  }
  final List<String> result = features.toList()..sort();
  return result;
}

/// Parses foreign-key MATCH clauses from stored CREATE TABLE SQL.
///
/// Every unquoted MATCH token must belong to a REFERENCES clause and must be
/// followed by one word/identifier/string argument. Quoted and unquoted
/// equivalents normalize to the same uppercase value. Ambiguous or unsupported
/// placements fail closed instead of being silently ignored.
List<String> parseForeignKeyMatchClauses(String? sql) {
  if (sql == null) return const <String>[];
  final List<_SchemaSqlToken> tokens = _lexSchemaSql(sql);
  final List<String> clauses = <String>[];
  int i = 0;
  while (i < tokens.length) {
    final _SchemaSqlToken token = tokens[i];
    if (token.kind == 'word' && token.value == 'MATCH') {
      if (!_isForeignKeyMatchPosition(tokens, i)) {
        throw StateError(
          'Ambiguous or unsupported MATCH token in table schema SQL; '
          'cannot verify foreign-key MATCH clauses safely. '
          'Refusing to modify the database.',
        );
      }
      if (i + 1 >= tokens.length) {
        throw StateError(
          'Foreign-key MATCH clause is missing its argument. '
          'Refusing to modify the database.',
        );
      }
      final _SchemaSqlToken argument = tokens[i + 1];
      if (argument.kind != 'word' &&
          argument.kind != 'ident' &&
          argument.kind != 'string') {
        throw StateError(
          'Foreign-key MATCH clause has an unsupported argument. '
          'Refusing to modify the database.',
        );
      }
      final String normalized = argument.value.trim().toUpperCase();
      if (normalized.isEmpty) {
        throw StateError(
          'Foreign-key MATCH clause has an empty argument. '
          'Refusing to modify the database.',
        );
      }
      clauses.add(normalized);
      i += 2;
      continue;
    }
    i++;
  }
  clauses.sort();
  return clauses;
}

bool _isForeignKeyMatchPosition(List<_SchemaSqlToken> tokens, int index) {
  final int depth = tokens[index].depth;
  int j = index - 1;
  while (j >= 0) {
    final _SchemaSqlToken token = tokens[j];
    if (token.depth < depth) return false;
    if (token.depth == depth) {
      if (token.kind == 'symbol' && token.value == ',') return false;
      if (token.kind == 'symbol' && token.value == '(') return false;
      if (token.kind == 'word' && token.value == 'REFERENCES') return true;
      if (token.kind == 'symbol' && token.value == ')') {
        j--;
        while (j >= 0) {
          final _SchemaSqlToken inner = tokens[j];
          if (inner.depth < depth) return false;
          if (inner.depth == depth &&
              inner.kind == 'symbol' &&
              inner.value == '(') {
            break;
          }
          j--;
        }
        if (j < 0) return false;
        j--;
        continue;
      }
    }
    j--;
  }
  return false;
}

/// Resolves normalized index column metadata, failing closed when DESC/COLLATE
/// metadata cannot be established reliably.
///
/// Priority:
/// 1. Complete, usable PRAGMA index_xinfo metadata.
/// 2. Conservative parsing of stored CREATE INDEX SQL cross-checked against
///    PRAGMA index_info, only for the canonical simple-column index grammar.
/// 3. For a table-constraint autoindex only, when PRAGMA index_xinfo is
///    genuinely unavailable/empty, accept PRAGMA index_info column order only
///    if the complete stored CREATE TABLE SQL contains no unquoted DESC or
///    COLLATE tokens. SQLite's canonical defaults then prove ASC/BINARY.
/// 4. Otherwise throws [StateError] with a compatibility diagnostic.
List<List<Object?>> resolveIndexColumnMetadata({
  required String indexName,
  required String? indexSql,
  required String? tableSql,
  required List<Map<String, Object?>>? xinfoRows,
  required List<Map<String, Object?>>? indexInfoRows,
  bool isAutoIndex = false,
}) {
  final List<List<Object?>>? fromXInfo = _completeXInfoColumns(xinfoRows);
  if (fromXInfo != null) return fromXInfo;

  List<List<Object?>>? parsed;
  try {
    parsed = _parseIndexSqlColumns(indexSql, tableSql);
  } on StateError {
    parsed = null;
  }
  final bool xinfoUnavailable = xinfoRows == null || xinfoRows.isEmpty;
  if (parsed == null && isAutoIndex && indexSql == null && xinfoUnavailable) {
    try {
      parsed = _autoIndexColumnsFallback(indexInfoRows, tableSql);
    } on StateError {
      parsed = null;
    }
  }
  if (parsed == null) {
    final String detail = isAutoIndex && indexSql == null
        ? 'PRAGMA index_xinfo is unavailable or incomplete and autoindex '
            'metadata could not be verified safely from PRAGMA index_info '
            'and table SQL'
        : 'PRAGMA index_xinfo is unavailable or incomplete and the stored '
            'index SQL could not be safely parsed';
    throw StateError(
      'Unable to verify SQLite index metadata for index "$indexName": '
      '$detail. Refusing to modify the database.',
    );
  }

  final List<String?>? infoNames = _indexInfoColumnNames(indexInfoRows);
  if (infoNames == null) {
    throw StateError(
      'Unable to verify SQLite index metadata for index "$indexName": '
      'PRAGMA index_info is unavailable or incomplete while PRAGMA '
      'index_xinfo is unavailable. Refusing to modify the database.',
    );
  }
  if (infoNames.length != parsed.length) {
    throw StateError(
      'Unable to verify SQLite index metadata for index "$indexName": '
      'PRAGMA index_info column count does not match the parsed index '
      'definition. Refusing to modify the database.',
    );
  }
  final List<List<Object?>> resolved = <List<Object?>>[];
  for (int i = 0; i < parsed.length; i++) {
    final String? sqlName = parsed[i][0] as String?;
    final String? infoName = infoNames[i];
    if (sqlName == null ||
        infoName == null ||
        sqlName.toLowerCase() != infoName.toLowerCase()) {
      throw StateError(
        'Unable to verify SQLite index metadata for index "$indexName": '
        'PRAGMA index_info columns do not match the stored index SQL. '
        'Refusing to modify the database.',
      );
    }
    resolved.add(<Object?>[
      infoName,
      parsed[i][1],
      parsed[i][2],
    ]);
  }
  return resolved;
}

List<List<Object?>>? _completeXInfoColumns(
  List<Map<String, Object?>>? rows,
) {
  if (rows == null || rows.isEmpty) return null;
  final List<Map<String, Object?>> keyRows = <Map<String, Object?>>[];
  for (final Map<String, Object?> row in rows) {
    if (!row.containsKey('key') || row['key'] is! int) return null;
    final int key = row['key']! as int;
    if (key == 0) continue;
    if (key != 1) return null;
    if (!row.containsKey('seqno') || row['seqno'] is! int) return null;
    if (!row.containsKey('name')) return null;
    final Object? name = row['name'];
    if (name != null && name is! String) return null;
    if (!row.containsKey('desc') || row['desc'] is! int) return null;
    final int desc = row['desc']! as int;
    if (desc != 0 && desc != 1) return null;
    if (!row.containsKey('coll') || row['coll'] is! String) return null;
    final String coll = (row['coll']! as String).trim();
    if (coll.isEmpty) return null;
    keyRows.add(row);
  }
  if (keyRows.isEmpty) return null;
  keyRows.sort(
    (Map<String, Object?> a, Map<String, Object?> b) =>
        (a['seqno']! as int).compareTo(b['seqno']! as int),
  );
  final List<List<Object?>> columns = <List<Object?>>[];
  for (int i = 0; i < keyRows.length; i++) {
    final Map<String, Object?> row = keyRows[i];
    if ((row['seqno']! as int) != i) return null;
    final Object? name = row['name'];
    columns.add(<Object?>[
      name == null ? null : name as String,
      row['desc']! as int,
      (row['coll']! as String).trim().toUpperCase(),
    ]);
  }
  return columns;
}

List<List<Object?>>? _autoIndexColumnsFallback(
  List<Map<String, Object?>>? infoRows,
  String? tableSql,
) {
  if (tableSql == null) return null;
  final List<String?>? nullableNames = _indexInfoColumnNames(infoRows);
  if (nullableNames == null || nullableNames.isEmpty) return null;
  final List<String> names = <String>[];
  for (final String? name in nullableNames) {
    if (name == null) return null;
    names.add(name);
  }
  for (final _SchemaSqlToken token in _lexSchemaSql(tableSql)) {
    if (token.kind == 'word' &&
        (token.value == 'DESC' || token.value == 'COLLATE')) {
      return null;
    }
  }
  return <List<Object?>>[
    for (final String name in names) <Object?>[name, 0, 'BINARY'],
  ];
}

List<String?>? _indexInfoColumnNames(List<Map<String, Object?>>? rows) {
  if (rows == null || rows.isEmpty) return null;
  final List<Map<String, Object?>> sorted = List<Map<String, Object?>>.of(rows);
  for (final Map<String, Object?> row in sorted) {
    if (!row.containsKey('seqno') || row['seqno'] is! int) return null;
    if (!row.containsKey('name')) return null;
    final Object? name = row['name'];
    if (name != null && name is! String) return null;
  }
  sorted.sort(
    (Map<String, Object?> a, Map<String, Object?> b) =>
        (a['seqno']! as int).compareTo(b['seqno']! as int),
  );
  final List<String?> names = <String?>[];
  for (int i = 0; i < sorted.length; i++) {
    if ((sorted[i]['seqno']! as int) != i) return null;
    final Object? name = sorted[i]['name'];
    names.add(name == null ? null : name as String);
  }
  return names;
}

List<List<Object?>>? _parseIndexSqlColumns(
  String? sql,
  String? tableSql,
) {
  if (sql == null) return null;
  final List<_SchemaSqlToken> allTokens = _lexSchemaSql(sql);
  int end = allTokens.length;
  for (int i = 0; i < allTokens.length; i++) {
    final _SchemaSqlToken token = allTokens[i];
    if (token.depth == 0 && token.kind == 'word' && token.value == 'WHERE') {
      end = i;
      break;
    }
  }
  final List<_SchemaSqlToken> tokens = allTokens.sublist(0, end);
  int pos = 0;

  bool peekWord(String word) {
    return pos < tokens.length &&
        tokens[pos].kind == 'word' &&
        tokens[pos].value == word;
  }

  bool takeWord(String word) {
    if (!peekWord(word)) return false;
    pos++;
    return true;
  }

  bool peekSymbol(String symbol) {
    return pos < tokens.length &&
        tokens[pos].kind == 'symbol' &&
        tokens[pos].value == symbol;
  }

  bool takeSymbol(String symbol) {
    if (!peekSymbol(symbol)) return false;
    pos++;
    return true;
  }

  String? takeIdentifier() {
    if (pos >= tokens.length) return null;
    final _SchemaSqlToken token = tokens[pos];
    if (token.kind != 'word' && token.kind != 'ident') return null;
    pos++;
    return token.value;
  }

  if (!takeWord('CREATE')) return null;
  if (peekWord('UNIQUE')) pos++;
  if (!takeWord('INDEX')) return null;
  if (peekWord('IF')) {
    if (!takeWord('IF')) return null;
    if (!takeWord('NOT')) return null;
    if (!takeWord('EXISTS')) return null;
  }
  if (takeIdentifier() == null) return null;
  if (!takeWord('ON')) return null;
  if (takeIdentifier() == null) return null;
  if (!takeSymbol('(')) return null;

  final List<List<Object?>> columns = <List<Object?>>[];
  bool needsTableDefaultCollation = false;
  while (true) {
    final String? name = takeIdentifier();
    if (name == null || name.trim().isEmpty) return null;
    int desc = 0;
    String collation = 'BINARY';
    bool explicitCollation = false;
    if (peekWord('COLLATE')) {
      pos++;
      final String? collationName = takeIdentifier();
      if (collationName == null || collationName.trim().isEmpty) return null;
      collation = collationName.trim().toUpperCase();
      explicitCollation = true;
    }
    if (peekWord('ASC') || peekWord('DESC')) {
      if (peekWord('DESC')) {
        pos++;
        desc = 1;
      } else if (peekWord('ASC')) {
        pos++;
      } else {
        return null;
      }
    }
    if (peekWord('COLLATE') || peekWord('ASC') || peekWord('DESC')) return null;
    if (!explicitCollation) needsTableDefaultCollation = true;
    columns.add(<Object?>[name, desc, collation]);
    if (takeSymbol(',')) {
      if (peekSymbol(')')) return null;
      continue;
    }
    if (takeSymbol(')')) break;
    return null;
  }
  if (pos != tokens.length) return null;

  if (needsTableDefaultCollation) {
    if (tableSql == null) return null;
    for (final _SchemaSqlToken token in _lexSchemaSql(tableSql)) {
      if (token.kind == 'word' && token.value == 'COLLATE') return null;
    }
  }
  return columns;
}
