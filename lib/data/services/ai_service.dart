import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../domain/entities/ai_config.dart';

/// A safe, coded Gemini failure. The API key is never included in [detail] or
/// [toString].
class AiException implements Exception {
  const AiException(this.code, {this.detail});

  /// One of: missingKey, invalidKey, permissionDenied, modelNotFound,
  /// unsupportedModel, quota, network, server, request, empty, malformed,
  /// blocked, incomplete.
  final String code;
  final String? detail;

  /// Transient failures may be retried safely.
  bool get isTransient => code == 'network' || code == 'server';

  @override
  String toString() => 'AiException($code)';
}

/// A fully built Gemini HTTP request, separated from transport so it can be
/// unit-tested without network access.
class AiRequestSpec {
  const AiRequestSpec({
    required this.uri,
    required this.headers,
    required this.body,
    this.method = 'POST',
  });

  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final Map<String, Object?> body;
}

/// Parsed information from a Gemini generateContent response.
class AiResponseInfo {
  const AiResponseInfo({
    required this.text,
    this.finishReason,
    this.blockReason,
  });

  final String text;
  final String? finishReason;
  final String? blockReason;
}

/// JSON Schema for the KQ2 question-bank response, used with Gemini structured
/// output (responseMimeType + responseJsonSchema) so a successful model call
/// returns a parseable KQ2 document instead of arbitrary JSON/text.
const Map<String, Object?> kKq2ResponseJsonSchema = <String, Object?>{
  'type': 'object',
  'properties': <String, Object?>{
    'f': <String, Object?>{
      'type': 'string',
      'enum': <String>['KQ2'],
    },
    'n': <String, Object?>{'type': 'string'},
    'l': <String, Object?>{
      'type': 'string',
      'enum': <String>['ar', 'en'],
    },
    'q': <String, Object?>{
      'type': 'array',
      'items': <String, Object?>{
        'type': 'object',
        'properties': <String, Object?>{
          'i': <String, Object?>{'type': 'string'},
          't': <String, Object?>{'type': 'string'},
          'o': <String, Object?>{
            'type': 'array',
            'items': <String, Object?>{'type': 'string'},
          },
          'a': <String, Object?>{'type': 'string'},
          'e': <String, Object?>{'type': 'string'},
        },
        'required': <String>['i', 't', 'o', 'a', 'e'],
        'additionalProperties': false,
      },
    },
  },
  'required': <String>['f', 'n', 'l', 'q'],
  'additionalProperties': false,
};

/// Direct mobile-to-Gemini HTTP client using the student's own API key.
///
/// There is **no intermediate server/proxy**: every request goes straight from
/// the device to `generativelanguage.googleapis.com` over HTTPS. The key is
/// sent only in the `x-goog-api-key` header, never in the URL, and is removed
/// from any error detail before it reaches the UI or logs.
class AiService {
  AiService({
    http.Client? client,
    Duration retryDelay = const Duration(milliseconds: 500),
  })  : _client = client,
        _retryDelay = retryDelay;

  final http.Client? _client;
  final Duration _retryDelay;

  static const Duration _timeout = Duration(seconds: 120);

  static const String _contentType = 'application/json; charset=utf-8';

  static AiRequestSpec buildValidationRequest({
    required AiConfig config,
    required String apiKey,
  }) {
    final String base = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return AiRequestSpec(
      method: 'GET',
      uri: Uri.parse('$base/models'),
      headers: <String, String>{'x-goog-api-key': apiKey.trim()},
      body: const <String, Object?>{},
    );
  }

  static AiRequestSpec buildRequest({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    Uint8List? pdfBytes,
    String? pdfFilename,
    bool jsonResponse = true,
    Map<String, Object?>? responseJsonSchema,
  }) {
    final String model = config.model.trim();
    final GeminiModelSpec? modelSpec = geminiModelSpec(model);
    if (modelSpec == null) {
      throw AiException(
        'unsupportedModel',
        detail: 'Unsupported model identifier: $model',
      );
    }
    if (pdfBytes != null && !modelSpec.supportsPdf) {
      throw AiException(
        'request',
        detail: 'Model $model does not support PDF input',
      );
    }
    final String base = config.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final String? filename = pdfFilename?.trim();
    final List<Map<String, Object?>> parts = <Map<String, Object?>>[
      <String, Object?>{'text': prompt},
      if (pdfBytes != null)
        <String, Object?>{
          'inlineData': <String, Object?>{
            'mimeType': 'application/pdf',
            'data': base64Encode(pdfBytes),
            if (filename != null && filename.isNotEmpty)
              'displayName': filename,
          },
        },
    ];

    final Map<String, Object?> generationConfig = <String, Object?>{};
    if (jsonResponse) {
      generationConfig['responseMimeType'] = 'application/json';
      if (modelSpec.supportsStructuredOutput) {
        generationConfig['responseJsonSchema'] =
            responseJsonSchema ?? kKq2ResponseJsonSchema;
      }
    }

    return AiRequestSpec(
      uri: Uri.parse(
        '$base/models/${Uri.encodeComponent(model)}:generateContent',
      ),
      headers: <String, String>{
        'Content-Type': _contentType,
        'x-goog-api-key': apiKey.trim(),
      },
      body: <String, Object?>{
        'contents': <Object?>[
          <String, Object?>{
            'role': 'user',
            'parts': parts,
          },
        ],
        if (generationConfig.isNotEmpty) 'generationConfig': generationConfig,
      },
    );
  }

  /// Parses a Gemini generateContent response. Thought parts (`thought: true`)
  /// are ignored; blocked prompts and candidates are reported explicitly.
  static AiResponseInfo parseResponse(Object? json) {
    if (json is! Map) {
      return const AiResponseInfo(text: '');
    }
    String? blockReason;
    final Object? feedback = json['promptFeedback'];
    if (feedback is Map && feedback['blockReason'] is String) {
      final String value = (feedback['blockReason'] as String).trim();
      if (value.isNotEmpty && value != 'BLOCK_REASON_UNSPECIFIED') {
        blockReason = value;
      }
    }
    final Object? candidates = json['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      return AiResponseInfo(text: '', blockReason: blockReason);
    }
    String? finishReason;
    final StringBuffer buffer = StringBuffer();
    for (final Object? candidate in candidates) {
      if (candidate is! Map) continue;
      if (finishReason == null && candidate['finishReason'] is String) {
        final String value = (candidate['finishReason'] as String).trim();
        if (value.isNotEmpty && value != 'FINISH_REASON_UNSPECIFIED') {
          finishReason = value;
        }
      }
      final Object? content = candidate['content'];
      if (content is! Map) continue;
      final Object? parts = content['parts'];
      if (parts is! List) continue;
      for (final Object? part in parts) {
        if (part is! Map) continue;
        // Thinking models can return internal thought parts; they are not the
        // final answer and must not be mixed into JSON/text output.
        if (part['thought'] == true) continue;
        if (part['text'] is String) {
          buffer.write(part['text'] as String);
        }
      }
    }
    return AiResponseInfo(
      text: buffer.toString(),
      finishReason: finishReason,
      blockReason: blockReason,
    );
  }

  /// Backwards-compatible text extraction helper (ignores thought parts).
  static String extractText(AiProviderKind provider, Object? json) =>
      parseResponse(json).text;

  /// Check A: validates that an API key authenticates a lightweight `GET
  /// /models` request. It does NOT depend on a particular model, because a
  /// Gemini API key authorizes the Google project, not a single model.
  Future<void> validateApiKey({
    required AiConfig config,
    required String apiKey,
  }) async {
    final String key = apiKey.trim();
    if (key.isEmpty) throw const AiException('missingKey');
    final AiRequestSpec spec = buildValidationRequest(
      config: config,
      apiKey: key,
    );
    final Map<String, Object?> response = await _requestJson(spec, apiKey: key);
    if (response['models'] is! List) {
      throw const AiException(
        'malformed',
        detail: 'Authentication response did not contain a models list',
      );
    }
  }

  /// Check B: sends a small real text-generation request to the exact selected
  /// model with the saved key and requires a non-empty usable response.
  Future<String> testModelGeneration({
    required AiConfig config,
    required String apiKey,
  }) async {
    final String text = await _send(
      config: config,
      apiKey: apiKey,
      prompt: 'Reply with exactly one word: OK',
      jsonResponse: false,
    );
    return text;
  }

  /// Alias kept for older callers; performs the real model generation check.
  Future<void> testConnection({
    required AiConfig config,
    required String apiKey,
  }) async {
    await testModelGeneration(config: config, apiKey: apiKey);
  }

  Future<String> generateQuestions({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    Uint8List? pdfBytes,
    String? pdfFilename,
    Map<String, Object?>? responseJsonSchema,
  }) async {
    return _send(
      config: config,
      apiKey: apiKey,
      prompt: prompt,
      pdfBytes: pdfBytes,
      pdfFilename: pdfFilename,
      jsonResponse: true,
      responseJsonSchema: responseJsonSchema,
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

  Future<String> _send({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    Uint8List? pdfBytes,
    String? pdfFilename,
    required bool jsonResponse,
    Map<String, Object?>? responseJsonSchema,
  }) async {
    final String key = apiKey.trim();
    if (key.isEmpty) throw const AiException('missingKey');
    final String model = config.model.trim();
    if (geminiModelSpec(model) == null) {
      throw AiException(
        'unsupportedModel',
        detail: 'Unsupported model identifier: $model',
      );
    }
    final AiRequestSpec spec = buildRequest(
      config: config,
      apiKey: key,
      prompt: prompt,
      pdfBytes: pdfBytes,
      pdfFilename: pdfFilename,
      jsonResponse: jsonResponse,
      responseJsonSchema: responseJsonSchema,
    );
    final Map<String, Object?> decoded = await _requestJson(spec, apiKey: key);
    final AiResponseInfo info = parseResponse(decoded);
    if (info.blockReason != null) {
      throw AiException('blocked', detail: info.blockReason);
    }
    final String? finish = info.finishReason;
    if (finish == 'MAX_TOKENS' || finish == 'CONTINUATION') {
      throw AiException('incomplete', detail: finish);
    }
    if (finish != null && _blockedFinishReasons.contains(finish)) {
      throw AiException('blocked', detail: finish);
    }
    final String text = info.text.trim();
    if (text.isEmpty) {
      throw AiException('empty', detail: finish);
    }
    return text;
  }

  Future<Map<String, Object?>> _requestJson(
    AiRequestSpec spec, {
    required String apiKey,
  }) async {
    final http.Client client = _client ?? http.Client();
    try {
      for (int attempt = 1;; attempt++) {
        try {
          return await _requestOnce(client, spec, apiKey);
        } on AiException catch (error) {
          if (!error.isTransient || attempt >= 2) rethrow;
          if (_retryDelay > Duration.zero) {
            await Future<void>.delayed(_retryDelay);
          }
        }
      }
    } finally {
      if (_client == null) client.close();
    }
  }

  Future<Map<String, Object?>> _requestOnce(
    http.Client client,
    AiRequestSpec spec,
    String apiKey,
  ) async {
    final http.Response response;
    try {
      response = await _perform(client, spec);
    } on TimeoutException {
      throw const AiException('network', detail: 'Request timed out');
    } on SocketException catch (error) {
      throw AiException('network', detail: _sanitize(error.message, apiKey));
    } on HandshakeException catch (error) {
      throw AiException('network', detail: _sanitize(error.message, apiKey));
    } on http.ClientException catch (error) {
      throw AiException('network', detail: _sanitize(error.message, apiKey));
    }
    final String bodyText =
        utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final _ProviderError error = _parseProviderError(bodyText);
      final String code = _classifyHttpError(response.statusCode, error);
      throw AiException(
        code,
        detail: _sanitize(
          error.detail.isEmpty ? bodyText.trim() : error.detail,
          apiKey,
        ),
      );
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(bodyText);
    } on FormatException {
      throw const AiException(
        'malformed',
        detail: 'Response was not valid JSON',
      );
    }
    if (decoded is! Map) {
      throw const AiException(
        'malformed',
        detail: 'Response JSON was not an object',
      );
    }
    return decoded.map(
      (Object? key, Object? value) => MapEntry<String, Object?>('$key', value),
    );
  }

  Future<http.Response> _perform(
    http.Client client,
    AiRequestSpec spec,
  ) {
    if (spec.method == 'GET') {
      return client.get(spec.uri, headers: spec.headers).timeout(_timeout);
    }
    final List<int> bytes = utf8.encode(jsonEncode(spec.body));
    return client
        .post(spec.uri, headers: spec.headers, body: bytes)
        .timeout(_timeout);
  }

  static const Set<String> _blockedFinishReasons = <String>{
    'SAFETY',
    'RECITATION',
    'LANGUAGE',
    'BLOCKLIST',
    'PROHIBITED_CONTENT',
    'SPII',
    'MALFORMED_FUNCTION_CALL',
    'IMAGE_SAFETY',
    'IMAGE_PROHIBITED_CONTENT',
    'IMAGE_OTHER',
    'NO_IMAGE',
    'IMAGE_RECITATION',
    'UNEXPECTED_TOOL_CALL',
    'TOO_MANY_TOOL_CALLS',
    'MISSING_THOUGHT_SIGNATURE',
    'MALFORMED_RESPONSE',
    'ESCALATION',
    'PUP_LIMITED_DISABLED',
  };

  _ProviderError _parseProviderError(String body) {
    String message = '';
    String status = '';
    final List<String> reasons = <String>[];
    try {
      final Object? decoded = jsonDecode(body);
      if (decoded is Map && decoded['error'] is Map) {
        final Map<Object?, Object?> error =
            (decoded['error'] as Map).cast<Object?, Object?>();
        if (error['message'] is String) {
          message = (error['message'] as String).trim();
        }
        if (error['status'] is String) {
          status = (error['status'] as String).trim();
        }
        final Object? details = error['details'];
        if (details is List) {
          for (final Object? detail in details) {
            if (detail is Map && detail['reason'] is String) {
              reasons.add((detail['reason'] as String).trim());
            }
          }
        }
      }
    } on FormatException {
      // Fall through to plain text body.
    }
    final List<String> parts = <String>[
      if (message.isNotEmpty) message,
      if (status.isNotEmpty) status,
      ...reasons.where((String r) => r.isNotEmpty),
    ];
    return _ProviderError(status: status, detail: parts.join(' · '));
  }

  String _classifyHttpError(int status, _ProviderError error) {
    final String lower = error.detail.toLowerCase();
    final String statusName = error.status.toUpperCase();
    if (status == 401 ||
        statusName == 'UNAUTHENTICATED' ||
        lower.contains('api_key_invalid') ||
        lower.contains('api key not valid') ||
        lower.contains('api key expired') ||
        lower.contains('invalid api key')) {
      return 'invalidKey';
    }
    if (status == 404 ||
        statusName == 'NOT_FOUND' ||
        lower.contains('is not found') ||
        lower.contains('not supported for generatecontent') ||
        (lower.contains('models/') && lower.contains('not found'))) {
      return 'modelNotFound';
    }
    if (status == 429 ||
        statusName == 'RESOURCE_EXHAUSTED' ||
        lower.contains('resource_exhausted') ||
        lower.contains('quota') ||
        lower.contains('rate limit')) {
      return 'quota';
    }
    if (status == 403 ||
        statusName == 'PERMISSION_DENIED' ||
        lower.contains('permission_denied') ||
        lower.contains('permission denied') ||
        lower.contains('service_disabled') ||
        lower.contains('has not been used in project') ||
        lower.contains('is disabled') ||
        lower.contains('access denied')) {
      return 'permissionDenied';
    }
    if (status >= 500 ||
        statusName == 'UNAVAILABLE' ||
        statusName == 'INTERNAL' ||
        lower.contains('unavailable')) {
      return 'server';
    }
    return 'request';
  }

  String _sanitize(String detail, String apiKey) {
    String value = detail.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (apiKey.isNotEmpty) value = value.replaceAll(apiKey, '***');
    if (value.length > 300) value = value.substring(0, 300);
    return value;
  }
}

class _ProviderError {
  const _ProviderError({required this.status, required this.detail});

  final String status;
  final String detail;
}
