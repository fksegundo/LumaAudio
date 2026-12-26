import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/widgets/luma_brand.dart';
import '../../l10n/generated/app_localizations.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;
  bool _enableAi = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final repo = ref.read(libraryRepositoryProvider);
    await repo.setAiRecommendationsEnabled(_enableAi);
    await repo.setOnboardingCompleted(true);
    ref.invalidate(onboardingCompletedProvider);
    ref.invalidate(aiHomeFeedProvider);
    if (mounted) {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final slides = <_SlideData>[
      _SlideData(
        icon: Icons.graphic_eq_rounded,
        color: LumaColors.accent,
        title: l10n.onboardingSlide1Title,
        subtitle: l10n.onboardingSlide1Subtitle,
      ),
      _SlideData(
        icon: Icons.sync_rounded,
        color: LumaColors.indigo,
        title: l10n.onboardingSlide2Title,
        subtitle: l10n.onboardingSlide2Subtitle,
      ),
      _SlideData(
        icon: Icons.auto_awesome_rounded,
        color: LumaColors.cyan,
        title: l10n.onboardingSlide3Title,
        subtitle: l10n.onboardingSlide3Subtitle,
      ),
      _SlideData(
        icon: Icons.shield_outlined,
        color: LumaColors.accent,
        title: l10n.onboardingSlide4Title,
        subtitle: l10n.onboardingSlide4Subtitle,
        showAiChoice: true,
      ),
    ];
    final isLast = _page == slides.length - 1;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0E172A),
              LumaColors.background,
              LumaColors.background,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const LumaAudioWordmark(iconSize: 28, fontSize: 19),
                    TextButton(
                      onPressed: _finish,
                      child: Text(
                        l10n.onboardingSkip,
                        style: const TextStyle(color: LumaColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: slides.length,
                  onPageChanged: (index) => setState(() => _page = index),
                  itemBuilder: (context, index) {
                    final slide = slides[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (index == 0)
                            const LumaAudioLogoMark(size: 132)
                          else
                            Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: slide.color.withValues(alpha: 0.14),
                                border: Border.all(
                                  color: slide.color.withValues(alpha: 0.45),
                                  width: 2,
                                ),
                              ),
                              child: Icon(
                                slide.icon,
                                size: 54,
                                color: slide.color,
                              ),
                            ),
                          const SizedBox(height: 40),
                          Text(
                            slide.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: LumaColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            slide.subtitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 15,
                              height: 1.45,
                              color: LumaColors.textSecondary,
                            ),
                          ),
                          if (slide.showAiChoice) ...[
                            const SizedBox(height: 24),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: LumaColors.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: _enableAi
                                        ? LumaColors.accent.withValues(alpha: 0.5)
                                        : LumaColors.divider,
                                  ),
                                ),
                                child: SwitchListTile(
                                  value: _enableAi,
                                  activeThumbColor: LumaColors.accent,
                                  title: Text(
                                    l10n.onboardingAiToggleTitle,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    l10n.onboardingAiToggleSubtitle,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: LumaColors.textSecondary,
                                    ),
                                  ),
                                  onChanged: (v) =>
                                      setState(() => _enableAi = v),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  slides.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page
                          ? LumaColors.accent
                          : LumaColors.surfaceHighlight,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      if (isLast) {
                        _finish();
                      } else {
                        _controller.nextPage(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                    child: Text(
                      isLast ? l10n.onboardingStart : l10n.onboardingNext,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlideData {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool showAiChoice;

  const _SlideData({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.showAiChoice = false,
  });
}
