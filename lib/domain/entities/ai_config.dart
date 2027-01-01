/// Gemini is the only implemented AI provider. The enum keeps the mobile app
/// ready for a future provider without exposing a multi-provider interface.
enum AiProviderKind {
  gemini;

  static AiProviderKind fromName(String? value) {
    for (final AiProviderKind kind in AiProviderKind.values) {
      if (kind.name == value) return kind;
    }
    return AiProviderKind.gemini;
  }
}

/// A verified Gemini model supported by this app's direct generateContent
/// integration. Every entry below was checked against the official model pages
/// on 2026-12-22: stable version, text output, PDF input and structured output
/// support are all documented for these three Flash models.
///
/// Removed from the previous list because they are not part of this verified
/// generateContent profile: `gemini-4-carbon`, `gemini-4-neon`,
/// `gemini-helium` (paid/newer-generation options whose official structured
/// output examples use the Interactions API) and the deprecated
/// `gemini-2.5-flash`.
class GeminiModelSpec {
  const GeminiModelSpec({
    required this.id,
    required this.supportsPdf,
    required this.supportsStructuredOutput,
    required this.thinkingLevels,
  });

  final String id;
  final bool supportsPdf;
  final bool supportsStructuredOutput;

  /// Supported thinking levels from the official Gemini thinking-levels table
  /// (normalized lowercase). Unsupported values are never sent.
  final Set<String> thinkingLevels;

  bool supportsThinkingLevel(String level) =>
      thinkingLevels.contains(level.trim().toLowerCase());
}

const List<GeminiModelSpec> kGeminiModels = <GeminiModelSpec>[
  GeminiModelSpec(
    id: 'gemini-3.8-flash',
    supportsPdf: true,
    supportsStructuredOutput: true,
    thinkingLevels: <String>{'low', 'medium', 'high'},
  ),
  GeminiModelSpec(
    id: 'gemini-3.6-flash',
    supportsPdf: true,
    supportsStructuredOutput: true,
    thinkingLevels: <String>{'minimal', 'low', 'medium', 'high'},
  ),
  GeminiModelSpec(
    id: 'gemini-3.5-flash-lite',
    supportsPdf: true,
    supportsStructuredOutput: true,
    thinkingLevels: <String>{'minimal', 'low', 'medium', 'high'},
  ),
];

const String kDefaultGeminiModel = 'gemini-3.8-flash';
const String kDefaultFallbackGeminiModel = 'gemini-3.6-flash';

/// Persisted thinking-level choices shown in the UI. `auto` resolves to the
/// lowest supported level in Fast mode and to the task mapping elsewhere.
const List<String> kThinkingLevelChoices = <String>[
  'auto',
  'minimal',
  'low',
  'medium',
  'high',
];
const String kDefaultThinkingLevel = 'auto';

String normalizeThinkingLevel(String? value) {
  final String normalized = (value ?? '').trim().toLowerCase();
  return kThinkingLevelChoices.contains(normalized)
      ? normalized
      : kDefaultThinkingLevel;
}

const List<String> kSupportedGeminiModels = <String>[
  'gemini-3.8-flash',
  'gemini-3.6-flash',
  'gemini-3.5-flash-lite',
];

/// Returns the verified capability profile for [id], or null when [id] is not
/// one of the verified selectable models. No runtime request is ever silently
/// redirected to a different model.
GeminiModelSpec? geminiModelSpec(String id) {
  final String wanted = id.trim();
  for (final GeminiModelSpec spec in kGeminiModels) {
    if (spec.id == wanted) return spec;
  }
  return null;
}

/// Non-secret Gemini configuration. The API key is never stored here: it lives
/// in flutter_secure_storage, keyed per provider and per device user.
class AiConfig {
  const AiConfig({
    required this.provider,
    required this.model,
    required this.baseUrl,
    this.fallbackModel = '',
    this.thinkingLevel = kDefaultThinkingLevel,
  });

  /// Direct mobile-to-Gemini endpoint. There is no proxy or intermediate
  /// server in this request path.
  const AiConfig.gemini({
    this.model = kDefaultGeminiModel,
    this.fallbackModel = kDefaultFallbackGeminiModel,
    this.thinkingLevel = kDefaultThinkingLevel,
  })  : provider = AiProviderKind.gemini,
        baseUrl = 'https://generativelanguage.googleapis.com/v1beta';

  factory AiConfig.defaultsFor(AiProviderKind provider) {
    switch (provider) {
      case AiProviderKind.gemini:
        return const AiConfig.gemini();
    }
  }

  final AiProviderKind provider;
  final String model;
  final String baseUrl;

  /// Optional verified fallback model used only after transient/availability
  /// failures of the primary model, after checking GET /models.
  final String fallbackModel;

  /// Persisted thinking level choice (`auto`, `minimal`, `low`, `medium`,
  /// `high`). Unsupported choices are normalized and resolved per model.
  final String thinkingLevel;

  AiConfig copyWith({
    AiProviderKind? provider,
    String? model,
    String? baseUrl,
    String? fallbackModel,
    String? thinkingLevel,
  }) {
    return AiConfig(
      provider: provider ?? this.provider,
      model: model ?? this.model,
      baseUrl: baseUrl ?? this.baseUrl,
      fallbackModel: fallbackModel ?? this.fallbackModel,
      thinkingLevel: thinkingLevel ?? this.thinkingLevel,
    );
  }
}
