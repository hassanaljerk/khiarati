/// Gemini is the only implemented AI provider for now. The enum and config
/// keep the integration modular for a future provider without exposing a
/// multi-provider interface today.
enum AiProviderKind {
  gemini;

  static AiProviderKind fromName(String? value) {
    for (final AiProviderKind kind in AiProviderKind.values) {
      if (kind.name == value) return kind;
    }
    return AiProviderKind.gemini;
  }
}

/// Documented Gemini models available for selection (see docs/ai-integration.md).
/// The default is Gemini 3.8 Flash: a stable multimodal model that accepts PDF
/// documents and balances Arabic/question quality with latency and cost.
const String kDefaultGeminiModel = 'gemini-3.8-flash';
const List<String> kSupportedGeminiModels = <String>[
  'gemini-3.8-flash',
  'gemini-3.5-flash-lite',
  'gemini-3.6-flash',
  'gemini-4-carbon',
  'gemini-4-neon',
  'gemini-helium',
];

/// Non-secret Gemini configuration. The API key is never stored here: it lives
/// in flutter_secure_storage, keyed per provider and per device user.
class AiConfig {
  const AiConfig({
    required this.provider,
    required this.model,
    required this.baseUrl,
  });

  const AiConfig.gemini({String model = kDefaultGeminiModel})
      : provider = AiProviderKind.gemini,
        model = model,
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

  AiConfig copyWith({
    AiProviderKind? provider,
    String? model,
    String? baseUrl,
  }) {
    return AiConfig(
      provider: provider ?? this.provider,
      model: model ?? this.model,
      baseUrl: baseUrl ?? this.baseUrl,
    );
  }
}
