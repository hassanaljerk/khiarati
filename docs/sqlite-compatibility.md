# SQLite Compatibility & Schema Hardening

This document records the verified SQLite facts and conservative compatibility
policy used by the database preflight in `lib/data/database/`.

It separates verified engine facts and code-enforced behavior from physical
Android device compatibility, which has **not** been verified.

## Scope

The canonical Khiarati schema is database version 9. The preflight exists to:

- run genuine historical migrations for a matching historical schema (Case A);
- repair only NULL-material banks when a complete v9 schema has a lowered
  `user_version` (Case B);
- reject partial, unknown, inconsistent, unsupported or otherwise unverifiable
  schemas before any write (Case C).

## Verified SQLite facts

These facts are based on SQLite documentation/release notes inspected during
development and on deterministic pure-Dart/in-memory checks:

- Partial indexes were introduced in SQLite **3.8.0** (2013-08-26). Canonical v9
  contains the partial index `idx_questions_dedupe ... WHERE dedupe_key <> ''`.
  A database that genuinely contains canonical v9 therefore could only have been
  created by SQLite 3.8.0 or newer.
- `PRAGMA index_xinfo` was added in SQLite **3.9.0** and reports key columns plus
  `desc` and `coll` metadata for each key column.
- `PRAGMA table_xinfo` was added in SQLite **3.26.0** and exposes hidden and
  generated columns. Older engines can only have canonical ordinary columns;
  generated columns (3.31.0+) cannot exist on engines where `table_xinfo` is
  absent.
- `PRAGMA index_info` returns key columns and their order, but **does not**
  return DESC or collation metadata.
- `PRAGMA index_list` reports `origin` (`c`, `u`, `pk`) and `partial` columns on
  modern SQLite. The repository explicitly requires those columns and fails
  closed with a diagnostic if an engine does not expose them.
- Canonical v1–v9 autoindexes are limited to these table constraints, none of
  which declares `DESC` or `COLLATE`:
  - `options UNIQUE(question_id, position)`
  - `questions UNIQUE(bank_id, external_id)`
  - `group_questions PRIMARY KEY(group_id, question_id)`
  - `bookmarks UNIQUE(question_id)`
  - `ai_generation_operations PRIMARY KEY(id)` (TEXT primary key)

## Production policy (Option B — conservative older-SQLite fallback)

Index metadata resolution in `lib/data/database/schema_sql.dart` follows this
order:

1. **Complete `PRAGMA index_xinfo` metadata** is preferred.
2. If `index_xinfo` is unavailable/incomplete for an **explicit** index, its
   stored `CREATE INDEX` SQL is parsed with a conservative grammar and
   cross-checked against `PRAGMA index_info`. Expression indexes and unsupported
   syntax fail closed.
3. If `index_xinfo` is genuinely null/empty for a **table-constraint autoindex**
   (`indexSql == null`, origin `u`/`pk`), `PRAGMA index_info` column names/order
   are accepted only when:
   - all columns are named (no expression/rowid columns),
   - the complete stored `CREATE TABLE` SQL contains no unquoted `DESC` or
     `COLLATE` token outside comments/string literals/quoted identifiers.
   SQLite's documented defaults then establish ascending BINARY ordering. This
   is never inferred from `index_info` alone.
4. Any missing, incomplete, ambiguous, descending, collated, expression or
   inconsistent metadata throws a compatibility `StateError` before writes.

Additional fail-closed checks:

- All user-defined triggers are rejected in `onConfigure` and again before
  historical migrations, because triggers can run arbitrary DML during repair.
- Virtual tables (`CREATE VIRTUAL TABLE`) are rejected in `onConfigure` and
  before migrations; their hidden metadata cannot be verified reliably on older
  engines.
- Unsupported table-DDL features (`CHECK`, column/constraint `COLLATE`,
  `ON CONFLICT`, `DEFERRABLE`/`INITIALLY`) are rejected as unknown rather than
  normalized with a fragile parser.
- Unexpected views are rejected by the schema fingerprint.
- A database with `user_version` greater than 9 is rejected by `onDowngrade`
  without changing version, schema or rows.

## Android compatibility status

- `android/` is **not committed**. CI generates it from the Flutter stable
  template (`flutter create --platforms=android`).
- `tool/configure_android.mjs` does **not** set `minSdk`.
- The release workflow reads the generated APK's actual `minSdk` for release
  notes and maps known values (21, 23, 24, 26), but the repository does not
  declare a fixed minimum Android API support policy.
- No physical Android device verification has been performed. Compatibility
  with specific old Android/OEM SQLite builds is therefore **unverified**.
- This change does not raise or modify `minSdk` or any Android build
  configuration.

For older devices, the practical engine requirement is the ability to expose
the partial-index/`index_list.origin`/`partial` metadata needed for canonical
v9, plus either `index_xinfo` or the conservative fallback conditions above.
If an engine cannot satisfy them, opening fails closed with a diagnostic rather
than accepting unverifiable metadata.

## Test coverage boundaries

- Deterministic pure-Dart unit tests simulate complete/missing/incomplete
  `index_xinfo`, explicit SQL fallback, autoindex fallback, DESC/COLLATE
  rejection, MATCH quoting, unsupported features and virtual-table detection.
- Integration tests exercise schema rejection/rollback using
  `sqflite_common_ffi`; strict/generated-column tests require a modern SQLite
  host library.
- Tests requiring Flutter/Android tooling must be executed in CI or another
  Flutter-capable environment; static review or pure-Dart harnesses are not a
  substitute for physical-device compatibility verification.
