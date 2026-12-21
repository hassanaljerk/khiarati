/// Supported AI provider protocols. Gemini accepts PDF files directly as
/// inline data; the OpenAI-compatible option lets a student point the app at
/// another provider/endpoint and model.
enum AiProviderKind {
  gemini,
  openAiCompatible;

  static AiProviderKind fromName(String? value) {
    for (final AiProviderKind kind in AiProviderKind.values) {
      if (kind.name == value) return kind;
    }
    return AiProviderKind.gemini;
  }
}

/// Non-secret AI configuration. The API key is never stored here: it lives in
/// `flutter_secure_storage`, keyed per provider and per device user.
class AiConfig {
  const AiConfig({
    required this.provider,
    required this.model,
    required this.baseUrl,
  });

  const AiConfig.gemini()
      : provider = AiProviderKind.gemini,
        model = 'gemini-2.5-flash',
        baseUrl = 'https://generativelanguage.googleapis.com/v1beta';

  const AiConfig.openAiCompatible()
      : provider = AiProviderKind.openAiCompatible,
        model = 'gpt-4o-mini',
        baseUrl = 'https://api.openai.com/v1';

  factory AiConfig.defaultsFor(AiProviderKind provider) {
    switch (provider) {
      case AiProviderKind.gemini:
        return const AiConfig.gemini();
      case AiProviderKind.openAiCompatible:
        return const AiConfig.openAiCompatible();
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
