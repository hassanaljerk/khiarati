import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../core/widgets/app_text_field.dart';
import '../../domain/entities/material.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import 'source_pick_screen.dart';
import 'subject_style.dart';

/// Step 1 of the v2 generation flow: name the subject and pick an icon.
class NewSubjectScreen extends ConsumerStatefulWidget {
  const NewSubjectScreen({super.key});

  @override
  ConsumerState<NewSubjectScreen> createState() => _NewSubjectScreenState();
}

class _NewSubjectScreenState extends ConsumerState<NewSubjectScreen> {
  final TextEditingController _name = TextEditingController();
  String _iconKey = kSubjectIcons.first.key;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String title = _name.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final int id = await ref.read(bankRepositoryProvider).createMaterial(
            StudyMaterial(title: title, icon: _iconKey),
          );
      ref.invalidate(materialsProvider);
      if (!mounted) return;
      setState(() => _saving = false);
      final StudyMaterial material = StudyMaterial(
        id: id,
        title: title,
        icon: _iconKey,
      );
      await Navigator.of(context).pushReplacement<void, void>(
        AppPageRoute<void>(
          builder: (_) => SourcePickScreen(material: material),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.errorUnexpected)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppPage(
      bottom: AppButton(
        l10n.v2Next,
        key: const ValueKey<String>('new-subject-next'),
        onPressed: _name.text.trim().isEmpty || _saving ? null : _next,
      ),
      children: <Widget>[
        AppHeader(title: l10n.v2NewSubjectTitle),
        Text(
          l10n.v2StepOf(1, 4),
          style: TextStyle(color: palette.sub, fontSize: 14),
        ),
        const SizedBox(height: 16),
        AppTextField(
          l10n.v2SubjectNameHint,
          key: const ValueKey<String>('new-subject-name'),
          controller: _name,
          autofocus: true,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final SubjectIconChoice choice in kSubjectIcons)
              Semantics(
                button: true,
                selected: choice.key == _iconKey,
                label: choice.key,
                child: GestureDetector(
                  onTap: () => setState(() => _iconKey = choice.key),
                  child: Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: choice.key == _iconKey
                          ? palette.tint(palette.primary)
                          : palette.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      choice.icon,
                      color: choice.key == _iconKey
                          ? palette.primary
                          : palette.sub,
                      size: choice.key == _iconKey ? 30 : 24,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
