import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/api_key_mask.dart';
import '../../core/widgets/dialogs.dart';
import '../../data/repositories/ai_settings_repository.dart';
import '../../data/services/ai_service.dart';
import '../../domain/entities/ai_config.dart';
import '../../l10n/app_localizations.dart';

/// Maps a coded AI failure to a localized, human-readable reason.
String aiErrorReason(AppLocalizations l10n, String code) {
  switch (code) {
    case 'missingKey':
      return l10n.aiErrorMissingKey;
    case 'invalidKey':
      return l10n.aiErrorInvalidKey;
    case 'quota':
      return l10n.aiErrorQuota;
    case 'network':
      return l10n.aiErrorNetwork;
    case 'server':
      return l10n.aiErrorServer;
    case 'empty':
      return l10n.aiErrorEmpty;
    case 'invalidJson':
      return l10n.aiErrorInvalidJson;
    default:
      return l10n.aiErrorRequest;
  }
}

String aiProviderLabel(AppLocalizations l10n, AiProviderKind provider) {
  switch (provider) {
    case AiProviderKind.gemini:
      return l10n.aiProviderGemini;
    case AiProviderKind.openAiCompatible:
      return l10n.aiProviderOpenAi;
  }
}

/// Settings block for the per-student AI provider and secure API key.
class AiSettingsSection extends ConsumerStatefulWidget {
  const AiSettingsSection({super.key});

  @override
  ConsumerState<AiSettingsSection> createState() => _AiSettingsSectionState();
}

class _AiSettingsSectionState extends ConsumerState<AiSettingsSection> {
  bool _testing = false;
  String? _testMessage;
  bool _testOk = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AsyncValue<AiConfig> configAsync = ref.watch(aiConfigProvider);

    return configAsync.when(
      loading: () => const SizedBox(height: 8),
      error: (Object error, StackTrace stack) => _Surface(
        child: ListTile(
          leading: const Icon(LucideIcons.circleAlert),
          title: Text(l10n.commonError),
          subtitle: Text(l10n.errorUnexpected),
          onTap: () => ref.invalidate(aiConfigProvider),
        ),
      ),
      data: (AiConfig config) {
        final AsyncValue<String?> keyAsync =
            ref.watch(aiApiKeyProvider(config.provider));
        final String? key = keyAsync.value;
        final String masked = maskApiKey(key);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _Surface(
              child: Column(
                children: <Widget>[
                  ListTile(
                    leading: const Icon(LucideIcons.bot),
                    title: Text(l10n.aiProvider),
                    subtitle: Text(aiProviderLabel(l10n, config.provider)),
                    trailing: Icon(
                      _chevron(context),
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                    onTap: _editProvider,
                  ),
                  Divider(
                    height: 1,
                    color: scheme.onSurface.withValues(alpha: 0.08),
                  ),
                  ListTile(
                    leading: const Icon(LucideIcons.keyRound),
                    title: Text(l10n.aiApiKey),
                    subtitle: Text(
                      masked.isEmpty ? l10n.aiApiKeyNotSet : masked,
                    ),
                    trailing: Icon(
                      _chevron(context),
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                    onTap: () => _editKey(config.provider, key),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey<String>('ai-test-connection'),
                onPressed: _testing ? null : () => _test(config, key),
                child: _testing
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 10),
                          Text(l10n.aiTesting),
                        ],
                      )
                    : Text(l10n.aiTestConnection),
              ),
            ),
            if (_testMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _testMessage!,
                style: TextStyle(
                  color: _testOk ? AppTheme.success : scheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  IconData _chevron(BuildContext context) =>
      Directionality.of(context) == TextDirection.rtl
          ? LucideIcons.chevronLeft
          : LucideIcons.chevronRight;

  Future<void> _editProvider() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AiConfig config = await ref.read(aiConfigProvider.future);
    if (!mounted) return;
    final AiConfig? updated = await showDialog<AiConfig>(
      context: context,
      builder: (_) => _ProviderDialog(config: config),
    );
    if (updated == null) return;
    await ref.read(aiSettingsRepositoryProvider).saveConfig(updated);
    ref.invalidate(aiConfigProvider);
    if (!mounted) return;
    setState(() {
      _testMessage = null;
    });
    showAppSnack(context, l10n.aiProviderSaved);
  }

  Future<void> _editKey(AiProviderKind provider, String? currentKey) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _KeyAction? action = await showDialog<_KeyAction>(
      context: context,
      builder: (_) => _ApiKeyDialog(hasKey: currentKey != null),
    );
    if (action == null) return;
    final AiSettingsRepository repo = ref.read(aiSettingsRepositoryProvider);
    if (action.remove) {
      await repo.deleteApiKey(provider);
      ref.invalidate(aiApiKeyProvider(provider));
      if (!mounted) return;
      setState(() => _testMessage = null);
      showAppSnack(context, l10n.aiApiKeyRemoved);
      return;
    }
    await repo.saveApiKey(provider, action.key);
    ref.invalidate(aiApiKeyProvider(provider));
    if (!mounted) return;
    setState(() => _testMessage = null);
    showAppSnack(context, l10n.aiApiKeySaved);
  }

  Future<void> _test(AiConfig config, String? key) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() {
      _testing = true;
      _testMessage = null;
    });
    try {
      await ref.read(aiServiceProvider).testConnection(
            config: config,
            apiKey: key ?? '',
          );
      if (!mounted) return;
      setState(() {
        _testing = false;
        _testOk = true;
        _testMessage = l10n.aiTestSuccess;
      });
    } on AiException catch (error) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _testOk = false;
        _testMessage = l10n.aiTestFailed(aiErrorReason(l10n, error.code));
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _testOk = false;
        _testMessage = l10n.aiTestFailed(l10n.aiErrorRequest);
      });
    }
  }
}

class _Surface extends StatelessWidget {
  const _Surface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _ProviderDialog extends StatefulWidget {
  const _ProviderDialog({required this.config});

  final AiConfig config;

  @override
  State<_ProviderDialog> createState() => _ProviderDialogState();
}

class _ProviderDialogState extends State<_ProviderDialog> {
  late AiProviderKind _provider = widget.config.provider;
  late final TextEditingController _model =
      TextEditingController(text: widget.config.model);
  late final TextEditingController _baseUrl =
      TextEditingController(text: widget.config.baseUrl);
  String? _error;

  @override
  void dispose() {
    _model.dispose();
    _baseUrl.dispose();
    super.dispose();
  }

  void _select(AiProviderKind provider) {
    if (provider == _provider) return;
    final AiConfig defaults = AiConfig.defaultsFor(provider);
    setState(() {
      _provider = provider;
      _model.text = defaults.model;
      _baseUrl.text = defaults.baseUrl;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.aiProviderSettingsTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final AiProviderKind provider in AiProviderKind.values)
                  ChoiceChip(
                    label: Text(aiProviderLabel(l10n, provider)),
                    selected: _provider == provider,
                    onSelected: (_) => _select(provider),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _model,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(labelText: l10n.aiModelLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _baseUrl,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(labelText: l10n.aiBaseUrlLabel),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final String model = _model.text.trim();
            final String baseUrl = _baseUrl.text.trim();
            if (model.isEmpty) {
              setState(() => _error = l10n.aiModelRequired);
              return;
            }
            if (baseUrl.isEmpty) {
              setState(() => _error = l10n.aiBaseUrlRequired);
              return;
            }
            Navigator.of(context).pop(
              AiConfig(provider: _provider, model: model, baseUrl: baseUrl),
            );
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}

class _KeyAction {
  const _KeyAction.save(this.key) : remove = false;

  const _KeyAction.remove()
      : key = '',
        remove = true;

  final String key;
  final bool remove;
}

class _ApiKeyDialog extends StatefulWidget {
  const _ApiKeyDialog({required this.hasKey});

  final bool hasKey;

  @override
  State<_ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<_ApiKeyDialog> {
  final TextEditingController _key = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.aiApiKey),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.aiApiKeyDesc,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey<String>('ai-api-key-field'),
            controller: _key,
            autofocus: true,
            obscureText: _obscure,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              hintText: l10n.aiApiKeyHint,
              errorText: _error,
              suffixIcon: IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: <Widget>[
        if (widget.hasKey)
          TextButton(
            onPressed: () =>
                Navigator.of(context).pop(const _KeyAction.remove()),
            child: Text(
              l10n.aiRemoveKey,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () {
            final String key = _key.text.trim();
            if (key.isEmpty) {
              setState(() => _error = l10n.aiApiKeyRequired);
              return;
            }
            Navigator.of(context).pop(_KeyAction.save(key));
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
