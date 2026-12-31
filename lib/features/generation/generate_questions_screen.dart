import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_section.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';
import '../subjects/choose_subject_screen.dart';
import 'manual_json_screen.dart';

/// Single primary entry for creating questions.
///
/// It deliberately presents exactly two paths: AI generation and manual JSON
/// generation. Contextual shortcuts elsewhere in the app route into the same
/// underlying flows with their subject/type context preserved.
class GenerateQuestionsScreen extends ConsumerWidget {
  const GenerateQuestionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    return AppPage(
      children: <Widget>[
        AppHeader(title: l10n.generateQuestionsTitle),
        Text(
          l10n.generateQuestionsIntro,
          style: TextStyle(color: palette.sub, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 16),
        Reveal(
          order: 0,
          child: _GenerationPathCard(
            key: const ValueKey<String>('generate-ai'),
            icon: LucideIcons.sparkles,
            title: l10n.generateAiTitle,
            subtitle: l10n.generateAiSubtitle,
            color: const Color(0xFF7C3AED),
            onTap: () => Navigator.of(context).push<void>(
              AppPageRoute<void>(
                builder: (_) => const ChooseSubjectScreen(
                  generationFlow: true,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Reveal(
          order: 1,
          child: _GenerationPathCard(
            key: const ValueKey<String>('generate-manual'),
            icon: LucideIcons.fileJson,
            title: l10n.generateManualTitle,
            subtitle: l10n.generateManualSubtitle,
            color: const Color(0xFF0F766E),
            onTap: () => Navigator.of(context).push<void>(
              AppPageRoute<void>(
                builder: (_) => const ManualJsonTypeScreen(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _GenerationPathCard extends StatelessWidget {
  const _GenerationPathCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.tint(color),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.sub,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight,
            color: palette.sub,
            size: 20,
          ),
        ],
      ),
    );
  }
}
