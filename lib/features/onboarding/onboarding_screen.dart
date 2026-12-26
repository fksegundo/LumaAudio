import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/widgets/luma_brand.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  static const _slides = <_SlideData>[
    _SlideData(
      icon: Icons.graphic_eq_rounded,
      color: LumaColors.accent,
      title: 'Seu som, sem limites',
      subtitle:
          'Descubra músicas, álbuns e artistas com reprodução em segundo plano, Bluetooth e letras sincronizadas no estilo karaokê.',
    ),
    _SlideData(
      icon: Icons.sync_rounded,
      color: LumaColors.indigo,
      title: 'Traga suas playlists do Spotify',
      subtitle:
          'Cole um link público ou importe CSV do Exportify / Soundiiz. Re-importar atualiza sem duplicar.',
    ),
    _SlideData(
      icon: Icons.auto_awesome_rounded,
      color: LumaColors.cyan,
      title: 'Offline e playlists sob medida',
      subtitle:
          'Baixe faixas e playlists com acompanhamento em porcentagem e receba mixes inteligentes baseados no seu gosto.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref.read(libraryRepositoryProvider).setOnboardingCompleted(true);
    ref.invalidate(onboardingCompletedProvider);
    if (mounted) {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _slides.length - 1;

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
                      child: const Text(
                        'Pular',
                        style: TextStyle(color: LumaColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _slides.length,
                  onPageChanged: (index) => setState(() => _page = index),
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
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
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _slides.length,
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
                    child: Text(isLast ? 'Começar' : 'Próximo'),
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

  const _SlideData({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
  });
}
