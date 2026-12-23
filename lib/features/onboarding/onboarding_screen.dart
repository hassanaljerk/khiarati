import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/app_button.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion_tokens.dart';

/// The first-launch welcome tour in the approved design.
///
/// Shown as the app's home until the student finishes or skips it; the choice
/// is persisted by the settings controller. The same screen can be pushed again
/// from Settings with [replay] set, in which case [onDone] closes the route.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onDone,
    this.replay = false,
  });

  final VoidCallback onDone;

  /// Replay mode: the final action reads "Done" and [onDone] is expected to pop
  /// the route instead of replacing the app's home.
  final bool replay;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const int _pageCount = 3;

  final PageController _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page >= _pageCount - 1) {
      widget.onDone();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AppPalette palette = AppPalette.of(context);
    final String developer = AppConstants.developerName(
      Localizations.localeOf(context).languageCode,
    );
    final List<_OnboardingPage> pages = <_OnboardingPage>[
      _OnboardingPage(
        title: l10n.onboardingTitle1,
        body: l10n.onboardingBody1,
        icon: LucideIcons.bookOpen,
      ),
      _OnboardingPage(
        title: l10n.onboardingTitle2,
        body: l10n.onboardingBody2,
        icon: LucideIcons.layers,
      ),
      _OnboardingPage(
        title: l10n.onboardingTitle3,
        body: l10n.onboardingBody3,
        icon: LucideIcons.rotateCcw,
      ),
    ];
    final bool isLast = _page == pages.length - 1;
    final bool showSkip = !(isLast && !widget.replay);

    return Scaffold(
      backgroundColor: palette.ground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: <Widget>[
                SizedBox(
                  height: 48,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: showSkip
                        ? Padding(
                            padding: const EdgeInsetsDirectional.only(end: 12),
                            child: TextButton(
                              onPressed: widget.onDone,
                              child: Text(
                                widget.replay
                                    ? l10n.commonClose
                                    : l10n.onboardingSkip,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: pages.length,
                    onPageChanged: (int page) => setState(() => _page = page),
                    itemBuilder: (BuildContext context, int index) =>
                        _OnboardingSlide(page: pages[index]),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    for (int i = 0; i < pages.length; i++)
                      _PageDot(active: i == _page),
                  ],
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      isLast
                          ? (widget.replay
                              ? l10n.commonDone
                              : l10n.onboardingStart)
                          : l10n.onboardingNext,
                      onPressed: _next,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  l10n.onboardingBuiltBy(developer),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.sub, fontSize: 12),
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingPage {
  const _OnboardingPage({
    required this.title,
    required this.body,
    required this.icon,
  });

  final String title;
  final String body;
  final IconData icon;
}

class _OnboardingSlide extends StatelessWidget {
  const _OnboardingSlide({required this.page});

  final _OnboardingPage page;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const SizedBox(height: 24),
          Icon(page.icon, size: 120, color: palette.primary),
          const SizedBox(height: 32),
          Text(
            page.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.text,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            page.body,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.sub,
              fontSize: 15,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _PageDot extends StatelessWidget {
  const _PageDot({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return AnimatedContainer(
      duration: motionEnabled(context) ? MotionDurations.medium : Duration.zero,
      margin: const EdgeInsets.all(3),
      width: active ? 24 : 8,
      height: 8,
      decoration: BoxDecoration(
        color: active ? palette.primary : palette.soft,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}
