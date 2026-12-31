import 'dart:convert';

/// Prompt/schema definitions for the single knowledge-map extraction step.
class KnowledgeMapPrompt {
  const KnowledgeMapPrompt._();

  static const String version = 'knowledge-map-v1';

  static const Map<String, Object?> responseSchema = <String, Object?>{
    'type': 'object',
    'properties': <String, Object?>{
      'totalPages': <String, Object?>{'type': 'integer'},
      'pages': <String, Object?>{
        'type': 'array',
        'items': <String, Object?>{
          'type': 'object',
          'properties': <String, Object?>{
            'page': <String, Object?>{'type': 'integer'},
            'status': <String, Object?>{
              'type': 'string',
              'enum': <String>['ok', 'blank', 'unreadable', 'failed'],
            },
            'reason': <String, Object?>{'type': 'string'},
            'items': <String, Object?>{
              'type': 'array',
              'items': <String, Object?>{
                'type': 'object',
                'properties': <String, Object?>{
                  'id': <String, Object?>{'type': 'string'},
                  'kind': <String, Object?>{
                    'type': 'string',
                    'enum': <String>[
                      'concept',
                      'term',
                      'definition',
                      'law',
                      'formula',
                      'example',
                    ],
                  },
                  'statement': <String, Object?>{'type': 'string'},
                  'quote': <String, Object?>{'type': 'string'},
                  'importance': <String, Object?>{'type': 'integer'},
                },
                'required': <String>[
                  'id',
                  'kind',
                  'statement',
                  'quote',
                  'importance',
                ],
                'additionalProperties': false,
              },
            },
          },
          'required': <String>['page', 'status', 'reason', 'items'],
          'additionalProperties': false,
        },
      },
    },
    'required': <String>['totalPages', 'pages'],
    'additionalProperties': false,
  };

  /// Builds one page-range extraction prompt. PDFs are attached as the file
  /// itself by the caller; text sources include only the requested page text.
  static String build({
    required String sourceKind,
    required int startPage,
    required int endPage,
    String sourceText = '',
    String sourceTitle = '',
    int? totalPagesHint,
  }) {
    final StringBuffer buffer = StringBuffer();
    buffer.writeln(
      'KNOWLEDGE MAP EXTRACTION (${KnowledgeMapPrompt.version})',
    );
    buffer.writeln(
      'Read the supplied study source once and return a structured JSON '
      'knowledge map. This is an extraction/indexing step, not question '
      'writing.',
    );
    buffer.writeln();
    buffer.writeln('REQUESTED PAGE RANGE');
    buffer.writeln('- Start page: $startPage');
    buffer.writeln('- End page: $endPage');
    if (totalPagesHint != null) {
      buffer.writeln('- Total pages: $totalPagesHint');
    }
    buffer.writeln(
      '- Return every page from $startPage through the last existing page in '
      'the range (at most $endPage), plus totalPages for the whole document.',
    );
    if (sourceKind == 'pdf') {
      buffer.writeln(
        '- The attached PDF is the exclusive source. Read the PDF itself '
        '(including tables, equations and informative images). Never use '
        'invented or pre-extracted text.',
      );
    } else {
      buffer.writeln(
        '- The source text below is the exclusive source. Pages are separated '
        'by form-feed characters; read tables, equations and informative '
        'content in the requested range.',
      );
      buffer.writeln('- Source title: ${sourceTitle.trim()}');
      final List<String> segments = sourceText.split('\f');
      for (int page = startPage; page <= endPage; page++) {
        if (page > segments.length) break;
        buffer.writeln('--- PAGE $page ---');
        buffer.writeln(segments[page - 1].trim());
      }
    }
    buffer.writeln();
    buffer.writeln('STRICT RULES');
    buffer.writeln(
      '1. List EVERY page in the requested range, including blank or '
      'unreadable pages. For blank/unreadable/failed pages set status to '
      '"blank", "unreadable" or "failed", provide a short reason, and return '
      'an empty items array. Never invent content for a page you could not '
      'read.',
    );
    buffer.writeln(
      '2. For a readable page set status "ok", reason "", and return only '
      'items actually supported by that page.',
    );
    buffer.writeln(
      '3. Each item must have a unique id (for example p1-i1), kind one of '
      'concept|term|definition|law|formula|example, a clear statement, a '
      'short verbatim quote copied from the original source language, and '
      'importance 1..5 (5 most important).',
    );
    buffer.writeln(
      '4. The quote must be a short exact excerpt from the page (not a '
      'translation, paraphrase or invented fact). Keep it in the original '
      'language.',
    );
    buffer.writeln(
      '5. Do not write questions or answers here. Do not include Markdown '
      'fences or commentary outside the JSON object.',
    );
    buffer.writeln();
    buffer.writeln('OUTPUT CONTRACT');
    buffer.writeln(
      jsonEncode(<String, Object?>{
        'totalPages': 12,
        'pages': <Object?>[
          <String, Object?>{
            'page': 1,
            'status': 'ok',
            'reason': '',
            'items': <Object?>[
              <String, Object?>{
                'id': 'p1-i1',
                'kind': 'definition',
                'statement': 'A concise factual statement.',
                'quote': 'Short verbatim source excerpt.',
                'importance': 4,
              },
            ],
          },
          <String, Object?>{
            'page': 2,
            'status': 'blank',
            'reason': 'Page is blank.',
            'items': <Object?>[],
          },
        ],
      }),
    );
    buffer.writeln();
    buffer.writeln('Return ONLY valid JSON matching this contract.');
    return buffer.toString();
  }
}
