import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'widgets/onboarding_illustrations.dart';

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.title,
    required this.subtitle,
    required this.illustrationBuilder,
  });

  final String title;
  final String subtitle;
  final Widget Function(double size) illustrationBuilder;
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  late final List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      title: 'Walk every day, build your streak',
      subtitle:
          'Hit your daily step goal to keep your flame roaring and unlock milestone rewards.',
      illustrationBuilder: (size) => StreakFlameIllustration(size: size),
    ),
    _OnboardingSlide(
      title: 'Compete in weekly leagues',
      subtitle:
          'Climb from Bronze to Diamond each week against walkers moving at your pace.',
      illustrationBuilder: (size) => LeaguesPodiumIllustration(size: size),
    ),
    _OnboardingSlide(
      title: 'Cheer on friends and share your wins',
      subtitle:
          'Send high-fives, celebrate streak milestones, and stay accountable together.',
      illustrationBuilder: (size) => FriendsCheerIllustration(size: size),
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToAuth() {
    HapticFeedback.lightImpact();
    context.go(AppRoutes.auth);
  }

  void _handleNext() {
    if (_currentPage == _slides.length - 1) {
      context.go(AppRoutes.auth);
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final isLastPage = _currentPage == _slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final illustrationSize = (constraints.maxHeight * 0.34).clamp(
              160.0,
              250.0,
            );

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _PressableTextAction(
                        label: 'Skip',
                        color: colors.textMuted,
                        onPressed: _goToAuth,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _slides.length,
                    onPageChanged: (index) {
                      HapticFeedback.selectionClick();
                      setState(() => _currentPage = index);
                    },
                    itemBuilder: (context, index) {
                      final slide = _slides[index];
                      return Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.md,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Keyed per active slide so returning to a page replays the bounce-in.
                                KeyedSubtree(
                                  key: ValueKey('slide-art-$index-$_currentPage'),
                                  child: slide
                                      .illustrationBuilder(illustrationSize)
                                      .animate()
                                      .slideY(
                                        begin: 0.16,
                                        end: 0,
                                        duration: 480.ms,
                                        curve: Curves.easeOutBack,
                                      )
                                      .scale(
                                        begin: const Offset(0.9, 0.9),
                                        end: const Offset(1, 1),
                                        duration: 480.ms,
                                        curve: Curves.easeOutBack,
                                      )
                                      .fadeIn(duration: 280.ms),
                                ),
                                const SizedBox(height: AppSpacing.xl),
                                Text(
                                  slide.title,
                                  textAlign: TextAlign.center,
                                  style: textTheme.headlineLarge,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  slide.subtitle,
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      children: [
                        PageIndicator(
                          count: _slides.length,
                          currentIndex: _currentPage,
                          onDotTapped: (index) {
                            _pageController.animateToPage(
                              index,
                              duration: const Duration(milliseconds: 340),
                              curve: Curves.easeOutCubic,
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        PrimaryButton(
                          label: isLastPage ? 'Get Started' : 'Next',
                          onPressed: _handleNext,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PressableTextAction extends StatefulWidget {
  const _PressableTextAction({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  State<_PressableTextAction> createState() => _PressableTextActionState();
}

class _PressableTextActionState extends State<_PressableTextAction> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _pressed ? 0.93 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Text(
                  widget.label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: widget.color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
