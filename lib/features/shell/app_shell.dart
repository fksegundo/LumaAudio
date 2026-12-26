import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/utils/desktop_window_channel.dart';
import '../../l10n/generated/app_localizations.dart';
import '../player/mini_player.dart';
import 'desktop_player_bar.dart';
import 'desktop_sidebar.dart';

class AppShell extends ConsumerWidget {
  static const double desktopBreakpoint = 840;

  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  bool _isTextInputFocused() {
    final primary = FocusManager.instance.primaryFocus;
    final ctx = primary?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<String?>>(playerErrorProvider, (prev, next) {
      final err = next.value;
      if (err != null && err.isNotEmpty && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    });

    final l10n = AppLocalizations.of(context);
    ref.listen(appUpdateInfoProvider, (_, next) {
      final update = next.asData?.value;
      if (update == null || !update.isUpdateAvailable || !context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(l10n.settingsUpdateAvailableTitle(update.latestVersion)),
        action: SnackBarAction(label: l10n.settingsTitle, onPressed: () {
          if (context.mounted) context.push('/settings');
        }),
      ));
    });
    final handler = ref.read(audioHandlerProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktopLayout = constraints.maxWidth >= desktopBreakpoint;
        if (!isDesktopLayout) {
          return Scaffold(
            body: Column(
              children: [
                Expanded(child: navigationShell),
                const MiniPlayer(),
              ],
            ),
            bottomNavigationBar: Container(
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: LumaColors.divider, width: 0.5),
                ),
              ),
              child: BottomNavigationBar(
                currentIndex: navigationShell.currentIndex,
                onTap: _onTap,
                items: [
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.home_outlined),
                    activeIcon: const Icon(Icons.home_rounded),
                    label: l10n.navHome,
                  ),
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.search_rounded),
                    activeIcon: const Icon(Icons.search_rounded),
                    label: l10n.navSearch,
                  ),
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.library_music_outlined),
                    activeIcon: const Icon(Icons.library_music_rounded),
                    label: l10n.navLibrary,
                  ),
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.bar_chart_outlined),
                    activeIcon: const Icon(Icons.bar_chart_rounded),
                    label: l10n.navStats,
                  ),
                ],
              ),
            ),
          );
        }

        // Desktop responsive layout with sidebar, bottom player bar, and shortcuts.
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.space): () {
              if (_isTextInputFocused()) return;
              final playing = ref.read(isPlayingProvider).value ?? false;
              if (playing) {
                handler.pause();
              } else {
                handler.play();
              }
            },
            const SingleActivator(LogicalKeyboardKey.arrowRight, control: true):
                handler.skipToNext,
            const SingleActivator(LogicalKeyboardKey.arrowLeft, control: true):
                handler.skipToPrevious,
            const SingleActivator(LogicalKeyboardKey.keyM): () {
              if (_isTextInputFocused()) return;
              handler.setVolume(handler.volume > 0 ? 0.0 : 1.0);
            },
            const SingleActivator(LogicalKeyboardKey.arrowUp, control: true):
                () => handler.setVolume(handler.volume + 0.1),
            const SingleActivator(LogicalKeyboardKey.arrowDown, control: true):
                () => handler.setVolume(handler.volume - 0.1),
            const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
                _onTap(1),
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        DesktopSidebar(
                          currentIndex: navigationShell.currentIndex,
                          onSelectBranch: _onTap,
                        ),
                        const VerticalDivider(
                          width: 1,
                          thickness: 0.7,
                          color: LumaColors.divider,
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              _DesktopTopBar(
                                onOpenSearch: () => _onTap(1),
                              ),
                              Expanded(child: navigationShell),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const DesktopPlayerBar(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DesktopTopBar extends StatelessWidget {
  final VoidCallback onOpenSearch;

  const _DesktopTopBar({required this.onOpenSearch});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canPop = context.canPop();

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => DesktopWindowChannel.startDrag(),
      onDoubleTap: DesktopWindowChannel.toggleMaximize,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: const BoxDecoration(
          color: LumaColors.background,
          border: Border(bottom: BorderSide(color: LumaColors.divider, width: 0.5)),
        ),
        child: Row(
          children: [
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.chevron_left_rounded,
                color: canPop ? LumaColors.textPrimary : LumaColors.textMuted,
              ),
              onPressed: canPop ? () => context.pop() : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: onOpenSearch,
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: LumaColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: LumaColors.divider),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            size: 17,
                            color: LumaColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.searchHint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: LumaColors.textSecondary,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'Ctrl+K',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: LumaColors.textMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (DesktopWindowChannel.isSupported) ...[
              const SizedBox(width: 12),
              _WindowControlButton(
                icon: Icons.remove_rounded,
                onTap: DesktopWindowChannel.minimize,
              ),
              _WindowControlButton(
                icon: Icons.crop_square_rounded,
                iconSize: 15,
                onTap: DesktopWindowChannel.toggleMaximize,
              ),
              _WindowControlButton(
                icon: Icons.close_rounded,
                isClose: true,
                onTap: DesktopWindowChannel.close,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WindowControlButton extends StatefulWidget {
  final IconData icon;
  final double iconSize;
  final bool isClose;
  final VoidCallback onTap;

  const _WindowControlButton({
    required this.icon,
    this.iconSize = 17,
    this.isClose = false,
    required this.onTap,
  });

  @override
  State<_WindowControlButton> createState() => _WindowControlButtonState();
}

class _WindowControlButtonState extends State<_WindowControlButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 34,
          height: 30,
          margin: const EdgeInsets.only(left: 2),
          decoration: BoxDecoration(
            color: _hovered
                ? (widget.isClose
                    ? const Color(0xFFE11D48)
                    : Colors.white.withValues(alpha: 0.1))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Icon(
            widget.icon,
            size: widget.iconSize,
            color: _hovered ? Colors.white : LumaColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
