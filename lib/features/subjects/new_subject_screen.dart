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
import 'subject_style.dart';
import 'subject_view_screen.dart';
import 'type_grid_screen.dart';

/// Where the newly created subject should continue.
enum NewSubjectDestination {
  /// Normal subject management: open the subject detail screen.
  subject,

  /// AI generation flow: continue to question-type selection.
  typeSelection,
}

/// Create a subject, then continue according to [NewSubjectDestination].
class NewSubjectScreen extends ConsumerStatefulWidget {
  const NewSubjectScreen({
    super.key,
    this.destination = NewSubjectDestination.subject,
  });

  final NewSubjectDestination destination;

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

  Future<void> _create() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String title = _name.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _name.text = title;
    });
    try {
      final int id = await ref.read(bankRepositoryProvider).createMaterial(
            StudyMaterial(title: title, icon: _iconKey),
          );
      ref.invalidate(materialsProvider);
      ref.invalidate(banksControllerProvider);
      if (!mounted) return;
      final StudyMaterial created = StudyMaterial(
        id: id,
        title: title,
        icon: _iconKey,
      );
      await Navigator.of(context).pushReplacement<void, void>(
        AppPageRoute<void>(
          builder: (_) =>
              widget.destination == NewSubjectDestination.typeSelection
                  ? TypeGridScreen(material: created)
                  : SubjectViewScreen(
                      materialId: id,
                      initialTitle: title,
                    ),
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
      children: <Widget>[
        AppHeader(title: l10n.v2NewSubjectTitle),
        Text(
          l10n.materialsEmptyBody,
          style: TextStyle(color: palette.sub, fontSize: 14, height: 1.5),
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
                  child: AnimatedContainer(
                    duration: motionEnabled(context)
                        ? MotionDurations.fast
                        : Duration.zero,
                    width: 54,
                    height: 54,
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
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: AppButton(
            l10n.commonCreate,
            key: const ValueKey<String>('new-subject-create'),
            onPressed: _name.text.trim().isEmpty || _saving ? null : _create,
          ),
        ),
      ],
    );
  }
}
