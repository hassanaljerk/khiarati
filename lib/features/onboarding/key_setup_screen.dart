import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_tile.dart';
import '../../domain/entities/ai_config.dart';
import '../../l10n/app_localizations.dart';

/// One-time first-launch Gemini API key setup. The key is stored only in
/// flutter_secure_storage; after saving, the main application opens directly.
class KeySetupScreen extends ConsumerStatefulWidget {
  const KeySetupScreen({super.key});

  @override
  ConsumerState<KeySetupScreen> createState() => _KeySetupScreenState();
}

class _KeySetupScreenState extends ConsumerState<KeySetupScreen> {
  final TextEditingController _input = TextEditingController();
  String? _error;
  bool _saving = false;
  bool _obscure = true;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _openStudio() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    bool opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('https://aistudio.google.com/apikey'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    if (!opened) {
      setState(() => _error = l10n.keySetupUrlError);
    }
  }

  Future<void> _paste() async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    setState(() {
      _input.text = data?.text?.trim() ?? '';
      _error = null;
    });
  }

  Future<void> _save() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String key = _input.text.trim();
    if (key.isEmpty || _saving) {
      setState(() => _error = l10n.keySetupRequired);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(aiSettingsRepositoryProvider)
          .saveApiKey(AiProviderKind.gemini, key);
      ref.invalidate(aiApiKeyProvider(AiProviderKind.gemini));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.keySetupSaved)));
      await ref.read(keySetupRequiredProvider.notifier).complete();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = l10n.errorUnexpected;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.keySetupTitle),
        Text(
          l10n.keySetupHint,
          style: TextStyle(color: palette.sub, fontSize: 14, height: 1.5),
        ),
        const SizedBox(height: 16),
        AppTile(
          icon: LucideIcons.keyRound,
          title: l10n.keySetupStepsTitle,
          info: l10n.keySetupStepsBody,
          color: const Color(0xFF4F46E5),
        ),
        SizedBox(
          width: double.infinity,
          child: AppButton(
            l10n.keySetupOpenStudio,
            key: const ValueKey<String>('key-setup-open-studio'),
            onPressed: _openStudio,
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Text(
            'aistudio.google.com/apikey',
            textDirection: TextDirection.ltr,
            style: TextStyle(color: palette.sub, fontSize: 12),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey<String>('key-setup-key'),
          controller: _input,
          obscureText: _obscure,
          textDirection: TextDirection.ltr,
          minLines: 1,
          onChanged: (_) => setState(() => _error = null),
          style: TextStyle(color: palette.text, fontSize: 16, height: 1.4),
          decoration: InputDecoration(
            labelText: l10n.keySetupKeyLabel,
            hintText: l10n.keySetupKeyHint,
            hintStyle: TextStyle(color: palette.sub, fontSize: 15),
            filled: true,
            fillColor: palette.surface,
            contentPadding: const EdgeInsets.all(18),
            suffixIcon: IconButton(
              key: const ValueKey<String>('key-setup-visibility'),
              tooltip: _obscure ? l10n.aiShowKey : l10n.aiHideKey,
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(
                _obscure ? LucideIcons.eye : LucideIcons.eyeOff,
                size: 20,
                color: palette.sub,
              ),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: _paste,
            child: Text(l10n.keySetupPaste),
          ),
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 4),
          AppCard(
            color: palette.tint(palette.danger),
            padding: const EdgeInsets.all(12),
            child: Text(
              _error!,
              style: TextStyle(
                color: palette.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: AppButton(
            l10n.keySetupSave,
            key: const ValueKey<String>('key-setup-save'),
            onPressed: _input.text.trim().isEmpty || _saving ? null : _save,
          ),
        ),
      ],
    );
  }
}
