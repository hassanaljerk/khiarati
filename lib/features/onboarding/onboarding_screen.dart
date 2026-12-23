import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/bidi_text.dart';
import '../../l10n/app_localizations.dart';
import '../../ui/motion/motion.dart';

/// The first-launch welcome tour.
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String developer = AppConstants.developerName(
      Localizations.localeOf(context).languageCode,
    );
    final List<_OnboardingPage> pages = <_OnboardingPage>[
      _OnboardingPage(
        title: l10n.onboardingTitle1,
        body: l10n.onboardingBody1,
        showLogo: true,
      ),
      _OnboardingPage(
        title: l10n.onboardingTitle2,
        body: l10n.onboardingBody2,
        icon: Icons.psychology_alt_outlined,
      ),
      _OnboardingPage(
        title: l10n.onboardingTitle3,
        body: l10n.onboardingBody3,
        icon: Icons.insights_outlined,
      ),
    ];
    final bool isLast = _page == pages.length - 1;
    final bool isRtl = Directionality.of(context) == TextDirection.rtl;

    return Scaffold(
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    scheme.primaryContainer.withValues(alpha: 0.45),
                    scheme.surface,
                    scheme.surface,
                  ],
                  stops: const <double>[0, 0.42, 1],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: -90,
            end: -70,
            child: _Glow(color: scheme.primary, size: 240),
          ),
          PositionedDirectional(
            bottom: 80,
            start: -80,
            child: _Glow(color: scheme.tertiary, size: 200),
          ),
          SafeArea(
            child: Column(
              children: <Widget>[
                SizedBox(
                  height: 52,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 10),
                      child: isLast && !widget.replay
                          ? const SizedBox.shrink()
                          : TextButton(
                              onPressed: widget.onDone,
                              child: Text(
                                widget.replay
                                    ? l10n.commonClose
                                    : l10n.onboardingSkip,
                              ),
                            ),
                    ),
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
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 18),
                  child: Column(
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          for (int i = 0; i < pages.length; i++)
                            _PageDot(active: i == _page),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton(
                          onPressed: _next,
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                isLast
                                    ? (widget.replay
                                        ? l10n.commonDone
                                        : l10n.onboardingStart)
                                    : l10n.onboardingNext,
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                isLast
                                    ? Icons.check_rounded
                                    : (isRtl
                                        ? Icons.arrow_back_rounded
                                        : Icons.arrow_forward_rounded),
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      BidiText(
                        l10n.onboardingBuiltBy(developer),
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingPage {
  const _OnboardingPage({
    required this.title,
    required this.body,
    this.icon = Icons.school_outlined,
    this.showLogo = false,
  });

  final String title;
  final String body;
  final IconData icon;
  final bool showLogo;
}

class _OnboardingSlide extends StatelessWidget {
  const _OnboardingSlide({required this.page});

  final _OnboardingPage page;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double heroSize = constraints.maxHeight < 480 ? 168 : 216;
        return SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(28, 4, 28, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                _OnboardingHero(page: page, size: heroSize),
                const SizedBox(height: 34),
                Text(
                  page.title,
                  textAlign: TextAlign.center,
                  style: text.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 14),
                BidiText(
                  page.body,
                  textAlign: TextAlign.center,
                  style: text.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _OnboardingHero extends StatelessWidget {
  const _OnboardingHero({required this.page, required this.size});

  final _OnboardingPage page;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Widget mark;
    if (page.showLogo) {
      mark = Container(
        width: size * 0.62,
        height: size * 0.62,
        decoration: BoxDecoration(
          color: scheme.surface,
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.16),
              blurRadius: 28,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Center(
          child: AppLogo(size: size * 0.4, showWordmark: false),
        ),
      );
    } else {
      mark = Container(
        width: size * 0.68,
        height: size * 0.68,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[scheme.primary, scheme.tertiary],
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: scheme.primary.withValues(alpha: 0.3),
              blurRadius: 30,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: Icon(
          page.icon,
          size: size * 0.32,
          color: scheme.onPrimary,
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.primary.withValues(alpha: 0.09),
            ),
          ),
          mark,
          PositionedDirectional(
            top: size * 0.08,
            end: size * 0.12,
            child: Container(
              width: size * 0.085,
              height: size * 0.085,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.tertiary,
              ),
            ),
          ),
          PositionedDirectional(
            bottom: size * 0.12,
            start: size * 0.1,
            child: Container(
              width: size * 0.05,
              height: size * 0.05,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary.withValues(alpha: 0.35),
              ),
            ),
          ),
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      width: active ? 26 : 8,
      height: 8,
      decoration: BoxDecoration(
        color: active ? scheme.primary : scheme.primary.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.10),
        ),
      ),
    );
  }
}
