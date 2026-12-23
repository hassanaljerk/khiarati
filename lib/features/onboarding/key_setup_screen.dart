import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_tile.dart';
import '../../domain/entities/ai_config.dart';
import '../../l10n/app_localizations.dart';

/// One-time first-launch Gemini key screen from the v2 design.
///
/// The key is stored only via [AiSettingsRepository] in
/// flutter_secure_storage. Saving marks the one-time setup as complete, so the
/// screen never appears again; Settings keeps the key editable.
class KeySetupScreen extends ConsumerStatefulWidget {
  const KeySetupScreen({super.key});

  @override
  ConsumerState<KeySetupScreen> createState() => _KeySetupScreenState();
}

class _KeySetupScreenState extends ConsumerState<KeySetupScreen> {
  final TextEditingController _input = TextEditingController();
  String? _error;
  bool _saving = false;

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
      bottom: AppButton(
        l10n.keySetupSave,
        key: const ValueKey<String>('key-setup-save'),
        onPressed: _input.text.trim().isEmpty || _saving ? null : _save,
      ),
      children: <Widget>[
        AppHeader(title: l10n.keySetupTitle),
        Text(
          l10n.keySetupHint,
          style: TextStyle(color: palette.sub, fontSize: 14),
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
            color: palette.soft,
            foregroundColor: palette.primary,
            onPressed: _openStudio,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey<String>('key-setup-key'),
          controller: _input,
          obscureText: true,
          textDirection: TextDirection.ltr,
          onChanged: (_) => setState(() => _error = null),
          style: TextStyle(color: palette.text, fontSize: 15),
          decoration: InputDecoration(
            labelText: l10n.keySetupKeyLabel,
            filled: true,
            fillColor: palette.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: _paste,
            child: Text(l10n.keySetupPaste),
          ),
        ),
        if (_error != null)
          Text(
            _error!,
            style:
                TextStyle(color: palette.danger, fontWeight: FontWeight.w600),
          ),
      ],
    );
  }
}
