import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/api_key_mask.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_section.dart';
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
    case 'permissionDenied':
      return l10n.aiErrorPermissionDenied;
    case 'modelNotFound':
      return l10n.aiErrorModelNotFound;
    case 'unsupportedModel':
      return l10n.aiErrorUnsupportedModel;
    case 'quota':
      return l10n.aiErrorQuota;
    case 'dailyQuota':
      return l10n.aiErrorDailyQuota;
    case 'perMinuteQuota':
      return l10n.aiErrorMinuteQuota;
    case 'network':
      return l10n.aiErrorNetwork;
    case 'server':
      return l10n.aiErrorServer;
    case 'empty':
      return l10n.aiErrorEmpty;
    case 'malformed':
      return l10n.aiErrorMalformed;
    case 'blocked':
      return l10n.aiErrorBlocked;
    case 'incomplete':
      return l10n.aiErrorIncomplete;
    case 'invalidJson':
      return l10n.aiErrorInvalidJson;
    default:
      return l10n.aiErrorRequest;
  }
}

/// Localized failure reason plus the sanitized provider detail (for example
/// the actual authentication error message) when one is available.
String aiFailureText(AppLocalizations l10n, AiException error) {
  final String reason = aiErrorReason(
    l10n,
    error.code == 'quota'
        ? (error.dailyQuota
            ? 'dailyQuota'
            : error.perMinuteQuota
                ? 'perMinuteQuota'
                : error.code)
        : error.code,
  );
  final String detail = (error.detail ?? '').trim();
  if (detail.isEmpty) return reason;
  return '$reason ($detail)';
}

String aiProviderLabel(AppLocalizations l10n, AiProviderKind provider) {
  switch (provider) {
    case AiProviderKind.gemini:
      return l10n.aiProviderGemini;
  }
}

/// Settings block for the per-student AI provider and secure API key.
class AiSettingsSection extends ConsumerStatefulWidget {
  const AiSettingsSection({super.key});

  @override
  ConsumerState<AiSettingsSection> createState() => _AiSettingsSectionState();
}

class _AiSettingsSectionState extends ConsumerState<AiSettingsSection> {
  bool _validatingKey = false;
  bool _testingModel = false;
  String? _keyMessage;
  bool _keyOk = false;
  String? _modelMessage;
  bool _modelOk = false;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<AiConfig> configAsync = ref.watch(aiConfigProvider);

    return configAsync.when(
      loading: () => const SizedBox(height: 12),
      error: (Object error, StackTrace stack) => AppActionRow(
        icon: LucideIcons.circleAlert,
        title: l10n.commonError,
        subtitle: l10n.errorUnexpected,
        onTap: () => ref.invalidate(aiConfigProvider),
      ),
      data: (AiConfig config) {
        final AsyncValue<String?> keyAsync =
            ref.watch(aiApiKeyProvider(config.provider));
        final String? key = keyAsync.value;
        final String masked = maskApiKey(key);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppActionRow(
              icon: LucideIcons.bot,
              title: l10n.aiProvider,
              subtitle:
                  '${aiProviderLabel(l10n, config.provider)} · ${config.model}',
              onTap: _editProvider,
            ),
            AppActionRow(
              icon: LucideIcons.keyRound,
              title: l10n.aiApiKey,
              subtitle: masked.isEmpty ? l10n.aiApiKeyNotSet : masked,
              onTap: () => _editKey(config.provider, key),
            ),
            const SizedBox(height: 4),
            AppButton(
              _validatingKey ? l10n.aiTesting : l10n.aiValidateKey,
              key: const ValueKey<String>('ai-validate-key'),
              color: palette.soft,
              foregroundColor: palette.primary,
              onPressed: (_validatingKey || _testingModel)
                  ? null
                  : () => _validateKey(config, key),
            ),
            if (_keyMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _keyMessage!,
                style: TextStyle(
                  color: _keyOk ? palette.success : palette.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 10),
            AppButton(
              _testingModel ? l10n.aiTesting : l10n.aiTestModel,
              key: const ValueKey<String>('ai-test-connection'),
              onPressed: (_validatingKey || _testingModel)
                  ? null
                  : () => _testModel(config, key),
            ),
            if (_modelMessage != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _modelMessage!,
                style: TextStyle(
                  color: _modelOk ? palette.success : palette.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _editProvider() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AiConfig config = await ref.read(aiConfigProvider.future);
    if (!mounted) return;
    final AiConfig? updated = await showDialog<AiConfig>(
      context: context,
      builder: (_) => _ModelDialog(config: config),
    );
    if (updated == null) return;
    await ref.read(aiSettingsRepositoryProvider).saveConfig(updated);
    ref.invalidate(aiConfigProvider);
    if (!mounted) return;
    setState(() {
      _keyMessage = null;
      _modelMessage = null;
    });
    showAppSnack(context, l10n.aiProviderSaved);
  }

  Future<void> _editKey(AiProviderKind provider, String? currentKey) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final _KeyAction? action = await showDialog<_KeyAction>(
      context: context,
      builder: (_) => _ApiKeyDialog(
        hasKey: currentKey != null,
        currentKey: currentKey,
      ),
    );
    if (action == null) return;
    final AiSettingsRepository repo = ref.read(aiSettingsRepositoryProvider);
    if (action.remove) {
      await repo.deleteApiKey(provider);
      ref.invalidate(aiApiKeyProvider(provider));
      if (!mounted) return;
      setState(() {
        _keyMessage = null;
        _modelMessage = null;
      });
      showAppSnack(context, l10n.aiApiKeyRemoved);
      return;
    }
    await repo.saveApiKey(provider, action.key);
    await repo.markKeySetupDone();
    ref.invalidate(aiApiKeyProvider(provider));
    if (!mounted) return;
    setState(() {
      _keyMessage = null;
      _modelMessage = null;
    });
    showAppSnack(context, l10n.aiApiKeySaved);
  }

  Future<void> _validateKey(AiConfig config, String? key) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() {
      _validatingKey = true;
      _keyMessage = null;
    });
    try {
      await ref.read(aiServiceProvider).validateApiKey(
            config: config,
            apiKey: key ?? '',
          );
      if (!mounted) return;
      setState(() {
        _validatingKey = false;
        _keyOk = true;
        _keyMessage = l10n.aiKeyValidSuccess;
      });
    } on AiException catch (error) {
      if (!mounted) return;
      setState(() {
        _validatingKey = false;
        _keyOk = false;
        _keyMessage = l10n.aiKeyValidationFailed(
          aiFailureText(l10n, error),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _validatingKey = false;
        _keyOk = false;
        _keyMessage = l10n.aiKeyValidationFailed(l10n.aiErrorRequest);
      });
    }
  }

  Future<void> _testModel(AiConfig config, String? key) async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    setState(() {
      _testingModel = true;
      _modelMessage = null;
    });
    try {
      await ref.read(aiServiceProvider).testModelGeneration(
            config: config,
            apiKey: key ?? '',
          );
      if (!mounted) return;
      setState(() {
        _testingModel = false;
        _modelOk = true;
        _modelMessage = l10n.aiModelGenerationSuccess;
      });
    } on AiException catch (error) {
      if (!mounted) return;
      setState(() {
        _testingModel = false;
        _modelOk = false;
        _modelMessage = l10n.aiModelGenerationFailed(
          aiFailureText(l10n, error),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _testingModel = false;
        _modelOk = false;
        _modelMessage = l10n.aiModelGenerationFailed(l10n.aiErrorRequest);
      });
    }
  }
}

class _ModelDialog extends StatefulWidget {
  const _ModelDialog({required this.config});

  final AiConfig config;

  @override
  State<_ModelDialog> createState() => _ModelDialogState();
}

class _ModelDialogState extends State<_ModelDialog> {
  late String _model = kSupportedGeminiModels.contains(widget.config.model)
      ? widget.config.model
      : kDefaultGeminiModel;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    const List<String> models = kSupportedGeminiModels;
    return AlertDialog(
      title: Text(l10n.aiProviderSettingsTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.aiProviderDesc,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (!kSupportedGeminiModels
                .contains(widget.config.model)) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                l10n.aiModelUnsupportedStored,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              l10n.aiModelLabel,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final String model in models)
                  ChoiceChip(
                    label: Text(model, textDirection: TextDirection.ltr),
                    selected: _model == model,
                    onSelected: (_) => setState(() => _model = model),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            AiConfig.gemini(model: _model),
          ),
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
  const _ApiKeyDialog({required this.hasKey, this.currentKey});

  final bool hasKey;
  final String? currentKey;

  @override
  State<_ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<_ApiKeyDialog> {
  final TextEditingController _key = TextEditingController();
  bool _obscure = true;
  bool _showCurrent = false;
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
          if (widget.hasKey) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _showCurrent
                        ? (widget.currentKey ?? '')
                        : maskApiKey(widget.currentKey),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                IconButton(
                  tooltip: _showCurrent ? l10n.aiHideKey : l10n.aiShowKey,
                  onPressed: () => setState(() => _showCurrent = !_showCurrent),
                  icon: Icon(
                    _showCurrent ? LucideIcons.eyeOff : LucideIcons.eye,
                    size: 18,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey<String>('ai-api-key-field'),
            controller: _key,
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
