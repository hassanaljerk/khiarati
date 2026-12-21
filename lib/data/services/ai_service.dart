import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../domain/entities/ai_config.dart';

/// A safe, coded AI failure. The API key is never included in [toString].
class AiException implements Exception {
  const AiException(this.code, {this.detail});

  /// One of: missingKey, invalidKey, quota, network, server, request, empty.
  final String code;
  final String? detail;

  @override
  String toString() => 'AiException($code)';
}

/// A fully built provider request, separated from transport so it can be
/// unit-tested without any network access.
class AiRequestSpec {
  const AiRequestSpec({
    required this.uri,
    required this.headers,
    required this.body,
  });

  final Uri uri;
  final Map<String, String> headers;
  final Map<String, Object?> body;
}

/// HTTP client for the student's own Gemini API key. Gemini is the only
/// implemented provider; PDF files are sent as inline data. Keys are sent only
/// in request headers and never logged.
class AiService {
  AiService({http.Client? client}) : _client = client;

  final http.Client? _client;

  static const Duration _timeout = Duration(seconds: 90);

  static AiRequestSpec buildRequest({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    Uint8List? pdfBytes,
    String? pdfFilename,
    bool jsonResponse = true,
  }) {
    final String base = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final List<Map<String, Object?>> parts = <Map<String, Object?>>[
      <String, Object?>{'text': prompt},
      if (pdfBytes != null)
        <String, Object?>{
          'inline_data': <String, Object?>{
            'mime_type': 'application/pdf',
            'data': base64Encode(pdfBytes),
          },
        },
    ];
    return AiRequestSpec(
      uri: Uri.parse(
        '$base/models/${Uri.encodeComponent(config.model.trim())}:generateContent',
      ),
      headers: <String, String>{
        'Content-Type': 'application/json',
        'x-goog-api-key': apiKey,
      },
      body: <String, Object?>{
        'contents': <Object?>[
          <String, Object?>{
            'role': 'user',
            'parts': parts,
          },
        ],
        'generationConfig': <String, Object?>{
          'temperature': 0.2,
          if (jsonResponse) 'responseMimeType': 'application/json',
        },
      },
    );
  }

  /// Extracts the assistant text from a Gemini generateContent response.
  static String extractText(AiProviderKind provider, Object? json) {
    if (json is! Map) return '';
    final Object? candidates = json['candidates'];
    if (candidates is! List) return '';
    final StringBuffer buffer = StringBuffer();
    for (final Object? candidate in candidates) {
      if (candidate is! Map) continue;
      final Object? content = candidate['content'];
      if (content is! Map) continue;
      final Object? parts = content['parts'];
      if (parts is! List) continue;
      for (final Object? part in parts) {
        if (part is Map && part['text'] is String) {
          buffer.write(part['text'] as String);
        }
      }
    }
    return buffer.toString();
  }

  Future<String> generateQuestions({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    Uint8List? pdfBytes,
    String? pdfFilename,
  }) async {
    return _send(
      config: config,
      apiKey: apiKey,
      prompt: prompt,
      pdfBytes: pdfBytes,
      pdfFilename: pdfFilename,
    );
  }

  /// Plain-text educational generation (for example an answer explanation).
  Future<String> generateText({
    required AiConfig config,
    required String apiKey,
    required String prompt,
  }) async {
    return _send(
      config: config,
      apiKey: apiKey,
      prompt: prompt,
      jsonResponse: false,
    );
  }

  /// Sends a tiny probe request; throws [AiException] when the key, endpoint
  /// or network cannot complete the call.
  Future<void> testConnection({
    required AiConfig config,
    required String apiKey,
  }) async {
    await _send(
      config: config,
      apiKey: apiKey,
      prompt: 'Reply with OK.',
    );
  }

  Future<String> _send({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    Uint8List? pdfBytes,
    String? pdfFilename,
    bool jsonResponse = true,
  }) async {
    final String key = apiKey.trim();
    if (key.isEmpty) {
      throw const AiException('missingKey');
    }
    final AiRequestSpec spec = buildRequest(
      config: config,
      apiKey: key,
      prompt: prompt,
      pdfBytes: pdfBytes,
      pdfFilename: pdfFilename,
      jsonResponse: jsonResponse,
    );
    final http.Client client = _client ?? http.Client();
    try {
      final http.Response response = await client
          .post(
            spec.uri,
            headers: spec.headers,
            body: jsonEncode(spec.body),
          )
          .timeout(_timeout);
      final String responseText = response.body;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final String detail = _sanitize(
          _errorMessage(responseText),
          key,
        );
        if (response.statusCode == 401 || response.statusCode == 403) {
          throw AiException('invalidKey', detail: detail);
        }
        if (response.statusCode == 429) {
          throw AiException('quota', detail: detail);
        }
        if (response.statusCode >= 500) {
          throw AiException('server', detail: detail);
        }
        throw AiException('request', detail: detail);
      }
      Object? decoded;
      try {
        decoded = jsonDecode(responseText);
      } on FormatException {
        throw const AiException('request');
      }
      final String text = extractText(config.provider, decoded).trim();
      if (text.isEmpty) {
        throw const AiException('empty');
      }
      return text;
    } on AiException {
      rethrow;
    } on TimeoutException {
      throw const AiException('network');
    } on SocketException {
      throw const AiException('network');
    } on http.ClientException {
      throw const AiException('network');
    } on HandshakeException {
      throw const AiException('network');
    } on FormatException {
      throw const AiException('request');
    } finally {
      if (_client == null) client.close();
    }
  }

  String _errorMessage(String body) {
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is Map) {
        final Object? message = (decoded['error'] as Map)['message'];
        if (message is String) return message;
      }
    } on FormatException {
      // Fall through to a short plain-text excerpt.
    }
    final String trimmed = body.trim();
    return trimmed.length > 240 ? trimmed.substring(0, 240) : trimmed;
  }

  String _sanitize(String detail, String apiKey) {
    String value = detail.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (apiKey.isNotEmpty) value = value.replaceAll(apiKey, '***');
    return value.length > 240 ? value.substring(0, 240) : value;
  }
}
