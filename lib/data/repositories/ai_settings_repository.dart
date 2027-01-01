import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../domain/entities/ai_config.dart';

/// Stores non-secret AI provider settings in shared preferences and each
/// provider's API key in [FlutterSecureStorage]. Keys are never logged,
/// committed or written to the question database. Each device user has their
/// own key entry.
class AiSettingsRepository {
  AiSettingsRepository({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const String _keyPrefix = 'khiarati.ai.api_key.';

  String _keyName(AiProviderKind provider) => '$_keyPrefix${provider.name}';

  Future<AiConfig> loadConfig() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final AiProviderKind provider = AiProviderKind.fromName(
      prefs.getString(AppConstants.prefAiProvider),
    );
    final AiConfig defaults = AiConfig.defaultsFor(provider);
    final String model =
        (prefs.getString(AppConstants.prefAiModel) ?? '').trim();
    // Preserve an explicitly stored model even if it is no longer in the
    // verified list; the service reports unsupportedModel instead of silently
    // substituting another model at request time.
    final String resolvedModel = model.isEmpty ? defaults.model : model;
    final String storedFallback =
        (prefs.getString(AppConstants.prefAiFallbackModel) ?? '').trim();
    final String fallback = storedFallback.isEmpty
        ? defaults.fallbackModel
        : storedFallback == 'none'
            ? ''
            : storedFallback;
    final String thinkingLevel = normalizeThinkingLevel(
      prefs.getString(AppConstants.prefAiThinkingLevel),
    );
    return AiConfig(
      provider: provider,
      model: resolvedModel,
      baseUrl: defaults.baseUrl,
      fallbackModel: fallback,
      thinkingLevel: thinkingLevel,
    );
  }

  Future<void> saveConfig(AiConfig config) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefAiProvider, config.provider.name);
    await prefs.setString(AppConstants.prefAiModel, config.model.trim());
    await prefs.setString(
      AppConstants.prefAiFallbackModel,
      config.fallbackModel.trim().isEmpty
          ? 'none'
          : config.fallbackModel.trim(),
    );
    await prefs.setString(
      AppConstants.prefAiThinkingLevel,
      normalizeThinkingLevel(config.thinkingLevel),
    );
  }

  Future<String?> readApiKey(AiProviderKind provider) async {
    try {
      final String? value = await _storage.read(key: _keyName(provider));
      final String trimmed = (value ?? '').trim();
      return trimmed.isEmpty ? null : trimmed;
    } catch (_) {
      // A missing secure-storage plugin (e.g. in a plain widget test) must
      // never crash the settings screen; treat it as "no key yet".
      return null;
    }
  }

  Future<void> saveApiKey(AiProviderKind provider, String apiKey) async {
    final String trimmed = apiKey.trim();
    if (trimmed.isEmpty) return;
    await _storage.write(key: _keyName(provider), value: trimmed);
  }

  Future<void> deleteApiKey(AiProviderKind provider) async {
    await _storage.delete(key: _keyName(provider));
  }

  /// Whether the one-time first-launch key screen has already been completed.
  /// Stored outside the secure key value so the screen never returns after the
  /// student saves (or later removes) their key in Settings.
  Future<bool> isKeySetupDone() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return prefs.getBool(AppConstants.prefGeminiKeySetupDone) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> markKeySetupDone() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.prefGeminiKeySetupDone, true);
  }
}
