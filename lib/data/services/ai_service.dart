import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../domain/entities/ai_config.dart';
import '../../domain/entities/ai_question_type.dart';

/// A safe, coded Gemini failure. The API key is never included in [detail] or
/// [toString].
class AiException implements Exception {
  const AiException(
    this.code, {
    this.detail,
    this.retryAfter,
    this.dailyQuota = false,
    this.perMinuteQuota = false,
  });

  /// One of: missingKey, invalidKey, permissionDenied, modelNotFound,
  /// unsupportedModel, quota, network, server, request, empty, malformed,
  /// blocked, incomplete.
  final String code;
  final String? detail;

  /// Optional server-requested delay (Retry-After) for 429/503 responses.
  final Duration? retryAfter;

  /// True when the provider's quotaId/violation identifies a per-day quota.
  /// Daily quota failures must not be retried; already saved questions stay.
  final bool dailyQuota;

  /// True when the provider identifies a per-minute quota. These wait for the
  /// server delay (or a short default) and can be resumed.
  final bool perMinuteQuota;

  /// Transient failures may be retried safely.
  bool get isTransient => code == 'network' || code == 'server';

  /// Rate limit is handled separately from temporary server errors.
  bool get isRateLimited => code == 'quota';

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

/// Result of a direct Gemini generation call with the model actually used
/// (which may be the verified fallback model).
class AiGenerationOutput {
  const AiGenerationOutput({
    required this.text,
    required this.model,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.thinkingTokens = 0,
    this.cachedTokens = 0,
    this.requestCount = 1,
  });

  final String text;
  final String model;
  final int inputTokens;
  final int outputTokens;
  final int thinkingTokens;
  final int cachedTokens;
  final int requestCount;
}

/// Parsed information from a Gemini generateContent response.
/// Result of one streamed Gemini call after its text deltas were delivered to
/// the caller's incremental parser.
class AiStreamOutput {
  const AiStreamOutput({
    required this.model,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.thinkingTokens = 0,
    this.cachedTokens = 0,
    this.requestCount = 1,
    this.cancelled = false,
    this.finishReason,
  });

  final String model;
  final int inputTokens;
  final int outputTokens;
  final int thinkingTokens;
  final int cachedTokens;
  final int requestCount;
  final bool cancelled;
  final String? finishReason;
}

class AiResponseInfo {
  const AiResponseInfo({
    required this.text,
    this.finishReason,
    this.blockReason,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.thinkingTokens = 0,
    this.cachedTokens = 0,
  });

  final String text;
  final String? finishReason;
  final String? blockReason;
  final int inputTokens;
  final int outputTokens;
  final int thinkingTokens;
  final int cachedTokens;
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
    int maxAttempts = 4,
    Random? random,
    Duration Function(Duration requested)? delayOverride,
  })  : _client = client,
        _retryDelay = retryDelay,
        _maxAttempts = maxAttempts < 1 ? 1 : maxAttempts,
        _random = random ?? Random(),
        _delayOverride = delayOverride;

  final http.Client? _client;
  final Duration _retryDelay;
  final int _maxAttempts;
  final Random _random;
  final Duration Function(Duration requested)? _delayOverride;

  /// Maximum single backoff wait (also caps honored Retry-After values).
  static const Duration maxBackoff = Duration(seconds: 30);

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

  /// Maps a generation task to its thinking level. Recall, terminology,
  /// definitions, true/false and flashcards use low; open-ended and
  /// understanding/analysis tasks use medium.
  static String thinkingLevelForTask(
    AiQuestionType type, {
    bool flashcards = false,
  }) {
    if (flashcards) return 'low';
    switch (type) {
      case AiQuestionType.multipleChoice:
      case AiQuestionType.trueFalse:
      case AiQuestionType.fillBlank:
      case AiQuestionType.translationWriting:
      case AiQuestionType.definitions:
        return 'low';
      case AiQuestionType.questionAnswer:
      case AiQuestionType.understandingAnalysis:
        return 'medium';
    }
  }

  /// Resolves a requested thinking level to the nearest level actually
  /// supported by [model]. Unsupported explicit choices are never silently
  /// dropped; they map to the closest supported level (ties prefer the lower
  /// level). Returns null only for an unknown/invalid requested value or an
  /// unknown model.
  static String? resolveNearestThinkingLevelForModel(
    String model,
    String? requestedLevel,
  ) {
    final String requested = (requestedLevel ?? '').trim().toLowerCase();
    const Map<String, int> order = <String, int>{
      'minimal': 0,
      'low': 1,
      'medium': 2,
      'high': 3,
      'xhigh': 4,
    };
    final int? wantedRank = order[requested];
    if (wantedRank == null) return null;
    final GeminiModelSpec? spec = geminiModelSpec(model);
    if (spec == null || spec.thinkingLevels.isEmpty) return null;
    if (spec.thinkingLevels.contains(requested)) return requested;
    String? best;
    int bestDistance = 999;
    int bestRank = 999;
    for (final String candidate in spec.thinkingLevels) {
      final int? rank = order[candidate];
      if (rank == null) continue;
      final int distance = (rank - wantedRank).abs();
      if (distance < bestDistance ||
          (distance == bestDistance && rank < bestRank)) {
        best = candidate;
        bestDistance = distance;
        bestRank = rank;
      }
    }
    return best;
  }

  /// Resolves the persisted thinking-level setting for one request.
  ///
  /// `auto` uses the lowest level in Fast mode and the existing task mapping
  /// elsewhere. Explicit levels are resolved to the nearest level supported by
  /// the selected model so an unsupported value is never sent to the API.
  static String? resolveConfiguredThinkingLevel({
    required AiConfig config,
    required AiQuestionType type,
    bool flashcards = false,
    bool fast = false,
  }) {
    final String configured = normalizeThinkingLevel(config.thinkingLevel);
    final String requested = configured == 'auto'
        ? (fast
            ? 'minimal'
            : thinkingLevelForTask(type, flashcards: flashcards))
        : configured;
    return resolveNearestThinkingLevelForModel(config.model, requested);
  }

  /// Resolves a requested thinking level for a specific model. Returns null
  /// when the model does not support that level so unsupported values are
  /// never sent (including on fallback requests).
  static String? resolveThinkingLevelForModel(
    String model,
    String? requestedLevel,
  ) {
    final String requested = (requestedLevel ?? '').trim().toLowerCase();
    if (requested.isEmpty) return null;
    const Set<String> known = <String>{
      'minimal',
      'low',
      'medium',
      'high',
      'xhigh',
    };
    if (!known.contains(requested)) return null;
    final GeminiModelSpec? spec = geminiModelSpec(model);
    if (spec == null || !spec.supportsThinkingLevel(requested)) return null;
    return requested;
  }

  static AiRequestSpec buildRequest({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    Uint8List? pdfBytes,
    String? pdfFilename,
    bool jsonResponse = true,
    Map<String, Object?>? responseJsonSchema,
    String? fileUri,
    String? fileMimeType,
    String? thinkingLevel,
    bool stream = false,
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
    // File/media parts precede the instruction text so Gemini can apply
    // implicit caching to the stable file prefix.
    final List<Map<String, Object?>> parts = <Map<String, Object?>>[
      if (fileUri != null && fileUri.trim().isNotEmpty)
        <String, Object?>{
          'fileData': <String, Object?>{
            'mimeType': (fileMimeType ?? 'application/pdf').trim(),
            'fileUri': fileUri.trim(),
          },
        },
      if (pdfBytes != null)
        <String, Object?>{
          'inlineData': <String, Object?>{
            'mimeType': 'application/pdf',
            'data': base64Encode(pdfBytes),
            if (filename != null && filename.isNotEmpty)
              'displayName': filename,
          },
        },
      <String, Object?>{'text': prompt},
    ];

    final Map<String, Object?> generationConfig = <String, Object?>{};
    if (jsonResponse) {
      generationConfig['responseMimeType'] = 'application/json';
      if (modelSpec.supportsStructuredOutput) {
        generationConfig['responseJsonSchema'] =
            responseJsonSchema ?? kKq2ResponseJsonSchema;
      }
    }
    final String? resolvedThinkingLevel =
        resolveThinkingLevelForModel(model, thinkingLevel);
    if (resolvedThinkingLevel != null) {
      generationConfig['thinkingConfig'] = <String, Object?>{
        'thinkingLevel': resolvedThinkingLevel.toUpperCase(),
      };
    }

    final String endpoint =
        stream ? 'streamGenerateContent' : 'generateContent';
    Uri uri = Uri.parse(
      '$base/models/${Uri.encodeComponent(model)}:$endpoint',
    );
    if (stream) {
      uri = uri.replace(queryParameters: <String, String>{'alt': 'sse'});
    }
    return AiRequestSpec(
      uri: uri,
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
    int inputTokens = 0;
    int outputTokens = 0;
    int thinkingTokens = 0;
    int cachedTokens = 0;
    final Object? usage = json['usageMetadata'];
    if (usage is Map) {
      int tokenInt(String key) {
        final Object? value = usage[key];
        return value is int ? value : (value is num ? value.toInt() : 0);
      }

      inputTokens = tokenInt('promptTokenCount');
      outputTokens = tokenInt('candidatesTokenCount');
      thinkingTokens = tokenInt('thoughtsTokenCount');
      cachedTokens = tokenInt('cachedContentTokenCount');
    }
    final Object? candidates = json['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      return AiResponseInfo(
        text: '',
        blockReason: blockReason,
        inputTokens: inputTokens,
        outputTokens: outputTokens,
        thinkingTokens: thinkingTokens,
        cachedTokens: cachedTokens,
      );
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
      inputTokens: inputTokens,
      outputTokens: outputTokens,
      thinkingTokens: thinkingTokens,
      cachedTokens: cachedTokens,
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
    String? fileUri,
    String? fileMimeType,
    String? thinkingLevel,
  }) async {
    final AiGenerationOutput output = await generateQuestionsDetailed(
      config: config,
      apiKey: apiKey,
      prompt: prompt,
      pdfBytes: pdfBytes,
      pdfFilename: pdfFilename,
      responseJsonSchema: responseJsonSchema,
      fileUri: fileUri,
      fileMimeType: fileMimeType,
      thinkingLevel: thinkingLevel,
    );
    return output.text;
  }

  /// Generates questions with the primary model and, only after transient
  /// server/availability failures, tries the configured fallback model if it
  /// is a verified selectable model AND appears in the key's GET /models list.
  Future<AiGenerationOutput> generateQuestionsDetailed({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    Uint8List? pdfBytes,
    String? pdfFilename,
    Map<String, Object?>? responseJsonSchema,
    String? fileUri,
    String? fileMimeType,
    String? thinkingLevel,
  }) async {
    final String primary = config.model.trim();
    try {
      final AiGenerationOutput output = await _sendDetailed(
        config: config,
        apiKey: apiKey,
        prompt: prompt,
        pdfBytes: pdfBytes,
        pdfFilename: pdfFilename,
        jsonResponse: true,
        responseJsonSchema: responseJsonSchema,
        fileUri: fileUri,
        fileMimeType: fileMimeType,
        thinkingLevel: thinkingLevel,
      );
      return output;
    } on AiException catch (error) {
      final String fallback = config.fallbackModel.trim();
      final bool eligible = fallback.isNotEmpty &&
          fallback != primary &&
          geminiModelSpec(fallback) != null &&
          (error.code == 'server' || error.code == 'modelNotFound');
      if (!eligible) rethrow;
      final bool available = await _isModelAvailable(
          config: config, apiKey: apiKey, model: fallback);
      if (!available) rethrow;
      final String? fallbackThinking = thinkingLevel == null
          ? null
          : resolveNearestThinkingLevelForModel(fallback, thinkingLevel);
      final AiGenerationOutput output = await _sendDetailed(
        config: config.copyWith(model: fallback),
        apiKey: apiKey,
        prompt: prompt,
        pdfBytes: pdfBytes,
        pdfFilename: pdfFilename,
        jsonResponse: true,
        responseJsonSchema: responseJsonSchema,
        fileUri: fileUri,
        fileMimeType: fileMimeType,
        thinkingLevel: fallbackThinking,
      );
      return AiGenerationOutput(
        text: output.text,
        model: fallback,
        inputTokens: output.inputTokens,
        outputTokens: output.outputTokens,
        thinkingTokens: output.thinkingTokens,
        cachedTokens: output.cachedTokens,
        requestCount: output.requestCount + 1,
      );
    }
  }

  /// Streams a JSON generation response using `:streamGenerateContent?alt=sse`.
  ///
  /// Text deltas are delivered to [onText] as soon as each SSE event arrives,
  /// allowing the caller to parse and save complete objects incrementally.
  /// HTTP 429 is surfaced as `AiException('quota', retryAfter: ...)` without
  /// hidden retries so the orchestrator can reduce concurrency and honor
  /// Retry-After itself. Truncated streams (`MAX_TOKENS`/`CONTINUATION`) throw
  /// `incomplete` after already-delivered text was emitted; callers keep the
  /// complete items parsed from that text.
  ///
  /// Server/model availability failures retry once on the configured verified
  /// fallback model, mirroring the non-streaming path. Quota failures never
  /// fall back silently.
  Future<AiStreamOutput> generateQuestionsStreaming({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    required FutureOr<void> Function(String textDelta) onText,
    Uint8List? pdfBytes,
    String? pdfFilename,
    Map<String, Object?>? responseJsonSchema,
    String? fileUri,
    String? fileMimeType,
    String? thinkingLevel,
    bool Function()? isCancelled,
  }) async {
    final String primary = config.model.trim();
    bool deliveredText = false;
    FutureOr<void> trackedText(String delta) {
      if (delta.isNotEmpty) deliveredText = true;
      return onText(delta);
    }

    try {
      return await _generateQuestionsStreamingOnce(
        config: config,
        apiKey: apiKey,
        prompt: prompt,
        onText: trackedText,
        pdfBytes: pdfBytes,
        pdfFilename: pdfFilename,
        responseJsonSchema: responseJsonSchema,
        fileUri: fileUri,
        fileMimeType: fileMimeType,
        thinkingLevel: thinkingLevel,
        isCancelled: isCancelled,
      );
    } on AiException catch (error) {
      if (isCancelled?.call() == true || deliveredText) rethrow;
      final String fallback = config.fallbackModel.trim();
      final bool eligible = fallback.isNotEmpty &&
          fallback != primary &&
          geminiModelSpec(fallback) != null &&
          (error.code == 'server' || error.code == 'modelNotFound');
      if (!eligible) rethrow;
      final bool available = await _isModelAvailable(
        config: config,
        apiKey: apiKey,
        model: fallback,
      );
      if (!available || isCancelled?.call() == true) rethrow;
      final String? fallbackThinking = thinkingLevel == null
          ? null
          : resolveNearestThinkingLevelForModel(fallback, thinkingLevel);
      final AiStreamOutput output = await _generateQuestionsStreamingOnce(
        config: config.copyWith(model: fallback),
        apiKey: apiKey,
        prompt: prompt,
        onText: onText,
        pdfBytes: pdfBytes,
        pdfFilename: pdfFilename,
        responseJsonSchema: responseJsonSchema,
        fileUri: fileUri,
        fileMimeType: fileMimeType,
        thinkingLevel: fallbackThinking,
        isCancelled: isCancelled,
      );
      return AiStreamOutput(
        model: fallback,
        inputTokens: output.inputTokens,
        outputTokens: output.outputTokens,
        thinkingTokens: output.thinkingTokens,
        cachedTokens: output.cachedTokens,
        requestCount: output.requestCount + 1,
        cancelled: output.cancelled,
        finishReason: output.finishReason,
      );
    }
  }

  Future<AiStreamOutput> _generateQuestionsStreamingOnce({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    required FutureOr<void> Function(String textDelta) onText,
    Uint8List? pdfBytes,
    String? pdfFilename,
    Map<String, Object?>? responseJsonSchema,
    String? fileUri,
    String? fileMimeType,
    String? thinkingLevel,
    bool Function()? isCancelled,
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
      jsonResponse: true,
      responseJsonSchema: responseJsonSchema,
      fileUri: fileUri,
      fileMimeType: fileMimeType,
      thinkingLevel: thinkingLevel,
      stream: true,
    );
    final http.Client client = _client ?? http.Client();
    try {
      final http.Request request = http.Request(spec.method, spec.uri);
      request.headers.addAll(spec.headers);
      request.bodyBytes = utf8.encode(jsonEncode(spec.body));
      final http.StreamedResponse response =
          await client.send(request).timeout(_timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final String body =
            await response.stream.bytesToString().timeout(_timeout);
        final _ProviderError error = _parseProviderError(body);
        final String code = _classifyHttpError(response.statusCode, error);
        throw AiException(
          code,
          detail: _sanitize(
            error.detail.isEmpty ? body.trim() : error.detail,
            key,
          ),
          retryAfter: _parseRetryAfter(response.headers['retry-after']),
          dailyQuota: code == 'quota' && _isDailyQuotaError(error),
          perMinuteQuota: code == 'quota' && _isPerMinuteQuotaError(error),
        );
      }
      final String contentType =
          (response.headers['content-type'] ?? '').toLowerCase();
      int inputTokens = 0;
      int outputTokens = 0;
      int thinkingTokens = 0;
      int cachedTokens = 0;
      String? finishReason;
      bool cancelled = false;

      Future<void> applyInfo(AiResponseInfo info) async {
        if (cancelled || isCancelled?.call() == true) {
          cancelled = true;
          return;
        }
        if (info.blockReason != null) {
          throw AiException('blocked', detail: info.blockReason);
        }
        if (info.text.isNotEmpty) await onText(info.text);
        if (info.inputTokens > 0) inputTokens = info.inputTokens;
        if (info.outputTokens > 0) outputTokens = info.outputTokens;
        if (info.thinkingTokens > 0) thinkingTokens = info.thinkingTokens;
        if (info.cachedTokens > 0) cachedTokens = info.cachedTokens;
        if (info.finishReason != null && info.finishReason!.isNotEmpty) {
          finishReason = info.finishReason;
        }
      }

      if (!contentType.contains('text/event-stream')) {
        // Fallback for clients/proxies returning one JSON response even when
        // streaming was requested.
        final String body =
            await response.stream.bytesToString().timeout(_timeout);
        final Object? decoded;
        try {
          decoded = jsonDecode(body);
        } on FormatException {
          throw const AiException(
            'malformed',
            detail: 'Response was not valid JSON',
          );
        }
        await applyInfo(parseResponse(decoded));
      } else {
        final StringBuffer lineBuffer = StringBuffer();
        final StringBuffer eventData = StringBuffer();
        Future<void> handleEvent() async {
          if (cancelled || isCancelled?.call() == true) {
            cancelled = true;
            return;
          }
          final String raw = eventData.toString().trim();
          eventData.clear();
          if (raw.isEmpty || raw == '[DONE]') return;
          final Object? decoded;
          try {
            decoded = jsonDecode(raw);
          } on FormatException {
            throw const AiException(
              'malformed',
              detail: 'Stream event was not valid JSON',
            );
          }
          await applyInfo(parseResponse(decoded));
        }

        Future<void> processChunk(String chunk) async {
          if (cancelled) return;
          lineBuffer.write(chunk);
          while (true) {
            final String buffered = lineBuffer.toString();
            final int newline = buffered.indexOf('\n');
            if (newline < 0) break;
            final String line =
                buffered.substring(0, newline).replaceAll('\r', '');
            lineBuffer
              ..clear()
              ..write(buffered.substring(newline + 1));
            if (line.startsWith('data:')) {
              final String payload = line.substring(5).trimLeft();
              if (eventData.isNotEmpty) eventData.write('\n');
              eventData.write(payload);
            } else if (line.trim().isEmpty) {
              await handleEvent();
            }
          }
        }

        final Completer<void> consumed = Completer<void>();
        Future<void> chain = Future<void>.value();
        bool failed = false;
        Object? streamFailure;
        StackTrace? streamTrace;
        late StreamSubscription<String> subscription;

        void failStream(Object error, StackTrace stack) {
          if (failed || cancelled) return;
          failed = true;
          streamFailure = error;
          streamTrace = stack;
          unawaited(subscription.cancel());
          if (!consumed.isCompleted) consumed.complete();
        }

        void enqueue(Future<void> Function() action) {
          chain = chain.then((_) async {
            if (cancelled || failed) return;
            try {
              await action();
            } catch (error, stack) {
              failStream(error, stack);
            }
          });
        }

        void cancelNow() {
          if (cancelled) return;
          cancelled = true;
          unawaited(subscription.cancel());
          if (!consumed.isCompleted) consumed.complete();
        }

        subscription =
            response.stream.timeout(_timeout).transform(utf8.decoder).listen(
          (String chunk) {
            if (cancelled || failed) return;
            if (isCancelled?.call() == true) {
              cancelNow();
              return;
            }
            enqueue(() => processChunk(chunk));
          },
          onError: (Object error, StackTrace stack) {
            failStream(error, stack);
          },
          onDone: () {
            enqueue(() async {
              if (cancelled || failed) return;
              if (lineBuffer.isNotEmpty) {
                final String remaining = lineBuffer.toString().trim();
                if (remaining.startsWith('data:')) {
                  if (eventData.isNotEmpty) eventData.write('\n');
                  eventData.write(remaining.substring(5).trimLeft());
                }
              }
              await handleEvent();
            });
            chain.whenComplete(() {
              if (!consumed.isCompleted) consumed.complete();
            });
          },
          cancelOnError: true,
        );
        Timer? cancelPoll;
        if (isCancelled != null) {
          cancelPoll = Timer.periodic(const Duration(milliseconds: 25), (_) {
            if (!cancelled && !failed && isCancelled() == true) {
              cancelNow();
            }
          });
        }
        await consumed.future;
        cancelPoll?.cancel();
        if (failed) {
          await subscription.cancel();
          Error.throwWithStackTrace(streamFailure!, streamTrace!);
        }
        if (!cancelled) {
          await chain;
        }
        await subscription.cancel();
      }

      if (cancelled) {
        return AiStreamOutput(
          model: model,
          inputTokens: inputTokens,
          outputTokens: outputTokens,
          thinkingTokens: thinkingTokens,
          cachedTokens: cachedTokens,
          cancelled: true,
          finishReason: finishReason,
        );
      }
      final String? finish = finishReason;
      if (finish == 'MAX_TOKENS' || finish == 'CONTINUATION') {
        throw AiException('incomplete', detail: finish);
      }
      if (finish != null && _blockedFinishReasons.contains(finish)) {
        throw AiException('blocked', detail: finish);
      }
      return AiStreamOutput(
        model: model,
        inputTokens: inputTokens,
        outputTokens: outputTokens,
        thinkingTokens: thinkingTokens,
        cachedTokens: cachedTokens,
        finishReason: finishReason,
      );
    } on AiException {
      rethrow;
    } on TimeoutException {
      throw const AiException('network', detail: 'Request timed out');
    } on SocketException catch (error) {
      throw AiException('network', detail: _sanitize(error.message, key));
    } on HandshakeException catch (error) {
      throw AiException('network', detail: _sanitize(error.message, key));
    } on http.ClientException catch (error) {
      throw AiException('network', detail: _sanitize(error.message, key));
    } catch (error) {
      // A broken SSE stream can surface as a generic stream error; keep it
      // coded/network-safe so already-saved complete questions are preserved.
      throw AiException('network', detail: _sanitize('$error', key));
    } finally {
      if (_client == null) client.close();
    }
  }

  Future<bool> _isModelAvailable({
    required AiConfig config,
    required String apiKey,
    required String model,
  }) async {
    try {
      final Map<String, Object?> response = await _requestJson(
        buildValidationRequest(config: config, apiKey: apiKey),
        apiKey: apiKey,
      );
      final Object? models = response['models'];
      if (models is! List) return false;
      for (final Object? item in models) {
        if (item is Map && item['name'] is String) {
          final String name = (item['name'] as String).trim();
          if (name == 'models/$model' || name == model) return true;
        }
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Uploads a PDF directly to the Gemini Files API (no proxy) for documents
  /// that exceed the inlineData request limit, then waits until the file is
  /// ACTIVE and returns its fileUri.
  Future<String> uploadPdfFile({
    required AiConfig config,
    required String apiKey,
    required Uint8List bytes,
    String mimeType = 'application/pdf',
    String displayName = 'study.pdf',
    Duration pollInterval = const Duration(seconds: 2),
    Duration maxWait = const Duration(minutes: 5),
  }) async {
    final String key = apiKey.trim();
    if (key.isEmpty) throw const AiException('missingKey');
    if (bytes.isEmpty) throw const AiException('request', detail: 'Empty file');
    final http.Client client = _client ?? http.Client();
    try {
      final Uri base = Uri.parse(config.baseUrl.trim());
      final String version =
          base.pathSegments.where((String seg) => seg.isNotEmpty).first;
      final Uri uploadUri = base.replace(path: '/upload/$version/files');
      final http.MultipartRequest request =
          http.MultipartRequest('POST', uploadUri);
      request.headers['x-goog-api-key'] = key;
      request.fields['metadata'] = jsonEncode(<String, Object?>{
        'file': <String, Object?>{'displayName': displayName},
      });
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: displayName,
          contentType: _mediaType(mimeType),
        ),
      );
      final http.StreamedResponse streamed =
          await client.send(request).timeout(_timeout);
      final String body =
          await streamed.stream.bytesToString().timeout(_timeout);
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        final _ProviderError error = _parseProviderError(body);
        final String code = _classifyHttpError(streamed.statusCode, error);
        throw AiException(
          code,
          detail: _sanitize(
            error.detail.isEmpty ? body.trim() : error.detail,
            key,
          ),
        );
      }
      final Object? decoded = jsonDecode(body);
      if (decoded is! Map) {
        throw const AiException('malformed', detail: 'Upload response');
      }
      Map<String, Object?> file =
          (decoded['file'] as Map?)?.cast<String, Object?>() ??
              decoded.cast<String, Object?>();
      String uri = (file['uri'] as String?) ?? '';
      String state = (file['state'] as String?) ?? 'ACTIVE';
      final String name = (file['name'] as String?) ?? '';
      final DateTime deadline = DateTime.now().add(maxWait);
      while (state == 'PROCESSING' && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(pollInterval);
        final Uri pollUri = base.replace(path: '/$version/$name');
        final http.Response polled = await client.get(pollUri,
            headers: <String, String>{'x-goog-api-key': key}).timeout(_timeout);
        final Object? pollJson = jsonDecode(polled.body);
        if (pollJson is Map) {
          file = pollJson.cast<String, Object?>();
          uri = (file['uri'] as String?) ?? uri;
          state = (file['state'] as String?) ?? state;
        }
      }
      if (state != 'ACTIVE' || uri.isEmpty) {
        throw AiException(
          state == 'FAILED' ? 'request' : 'incomplete',
          detail: 'Uploaded file state: $state',
        );
      }
      return uri;
    } on TimeoutException {
      throw const AiException('network', detail: 'Upload timed out');
    } on SocketException catch (error) {
      throw AiException('network', detail: _sanitize(error.message, key));
    } on http.ClientException catch (error) {
      throw AiException('network', detail: _sanitize(error.message, key));
    } finally {
      if (_client == null) client.close();
    }
  }

  static MediaType _mediaType(String value) {
    return MediaType.parse(value);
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
    String? fileUri,
    String? fileMimeType,
  }) async {
    final AiGenerationOutput output = await _sendDetailed(
      config: config,
      apiKey: apiKey,
      prompt: prompt,
      pdfBytes: pdfBytes,
      pdfFilename: pdfFilename,
      jsonResponse: jsonResponse,
      responseJsonSchema: responseJsonSchema,
      fileUri: fileUri,
      fileMimeType: fileMimeType,
    );
    return output.text;
  }

  Future<AiGenerationOutput> _sendDetailed({
    required AiConfig config,
    required String apiKey,
    required String prompt,
    Uint8List? pdfBytes,
    String? pdfFilename,
    required bool jsonResponse,
    Map<String, Object?>? responseJsonSchema,
    String? fileUri,
    String? fileMimeType,
    String? thinkingLevel,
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
      fileUri: fileUri,
      fileMimeType: fileMimeType,
      thinkingLevel: thinkingLevel,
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
    return AiGenerationOutput(
      text: text,
      model: model,
      inputTokens: info.inputTokens,
      outputTokens: info.outputTokens,
      thinkingTokens: info.thinkingTokens,
      cachedTokens: info.cachedTokens,
    );
  }

  Future<Map<String, Object?>> _requestJson(
    AiRequestSpec spec, {
    required String apiKey,
  }) async {
    final http.Client client = _client ?? http.Client();
    try {
      for (int attempt = 1; attempt <= _maxAttempts; attempt++) {
        try {
          return await _requestOnce(client, spec, apiKey);
        } on AiException catch (error) {
          // Daily quota failures are never retried. Per-minute quota waits
          // for the server delay (or a short default) before a bounded retry.
          final Duration? rateDelay = error.isRateLimited && !error.dailyQuota
              ? (error.retryAfter ??
                  (error.perMinuteQuota ? const Duration(seconds: 5) : null))
              : null;
          final bool retryable = error.isTransient ||
              (error.isRateLimited &&
                  rateDelay != null &&
                  rateDelay <= maxBackoff);
          if (!retryable || attempt >= _maxAttempts) rethrow;
          Duration wait;
          if (error.isRateLimited && rateDelay != null) {
            wait = rateDelay;
          } else {
            final int baseMs =
                _retryDelay.inMilliseconds * (1 << (attempt - 1));
            final int jitterMs = _retryDelay.inMilliseconds == 0
                ? 0
                : _random.nextInt(
                    (_retryDelay.inMilliseconds ~/ 2).clamp(1, 500) + 1,
                  );
            wait = Duration(milliseconds: baseMs + jitterMs);
            if (error.retryAfter != null && error.retryAfter! > wait) {
              wait = error.retryAfter!;
            }
          }
          if (wait > maxBackoff) wait = maxBackoff;
          if (wait > Duration.zero) {
            final Duration Function(Duration)? override = _delayOverride;
            await Future<void>.delayed(
              override == null ? wait : override(wait),
            );
          }
        }
      }
      throw const AiException('network', detail: 'Retry attempts exhausted');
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
        retryAfter: _parseRetryAfter(response.headers['retry-after']),
        dailyQuota: code == 'quota' && _isDailyQuotaError(error),
        perMinuteQuota: code == 'quota' && _isPerMinuteQuotaError(error),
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

  Duration? _parseRetryAfter(String? raw) {
    if (raw == null) return null;
    final String value = raw.trim();
    if (value.isEmpty) return null;
    final int? seconds = int.tryParse(value);
    if (seconds != null) {
      if (seconds < 0) return null;
      return Duration(seconds: seconds);
    }
    try {
      final DateTime at = HttpDate.parse(value);
      final Duration diff = at.difference(DateTime.now());
      return diff.isNegative ? Duration.zero : diff;
    } catch (_) {
      return null;
    }
  }

  _ProviderError _parseProviderError(String body) {
    String message = '';
    String status = '';
    final List<String> reasons = <String>[];
    final List<String> quotaIds = <String>[];
    void collectQuotaIds(Object? value) {
      if (value is Map) {
        for (final MapEntry<Object?, Object?> entry in value.entries) {
          final String key = '${entry.key}'.toLowerCase();
          final Object? child = entry.value;
          if (child is String &&
              (key.contains('quotaid') ||
                  key == 'quota_id' ||
                  key == 'quotametric')) {
            quotaIds.add(child.trim());
          }
          collectQuotaIds(child);
        }
      } else if (value is List) {
        for (final Object? item in value) {
          collectQuotaIds(item);
        }
      }
    }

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
        collectQuotaIds(error);
      }
    } on FormatException {
      // Fall through to plain text body.
    }
    final List<String> parts = <String>[
      if (message.isNotEmpty) message,
      if (status.isNotEmpty) status,
      ...reasons.where((String r) => r.isNotEmpty),
    ];
    return _ProviderError(
      status: status,
      detail: parts.join(' · '),
      quotaIds: quotaIds,
    );
  }

  bool _isDailyQuotaError(_ProviderError error) {
    final String lower = error.detail.toLowerCase();
    return error.quotaIds.any(
          (String id) => id.toLowerCase().contains('perday'),
        ) ||
        lower.contains('perday');
  }

  bool _isPerMinuteQuotaError(_ProviderError error) {
    final String lower = error.detail.toLowerCase();
    return error.quotaIds.any(
          (String id) => id.toLowerCase().contains('perminute'),
        ) ||
        lower.contains('perminute');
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
  const _ProviderError({
    required this.status,
    required this.detail,
    this.quotaIds = const <String>[],
  });

  final String status;
  final String detail;
  final List<String> quotaIds;
}
