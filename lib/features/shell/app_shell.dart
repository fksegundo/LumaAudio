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

class AppShell extends ConsumerStatefulWidget {
  static const double desktopBreakpoint = 840;

  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final List<int> _branchHistory = [];
  StatefulNavigationShell get navigationShell => widget.navigationShell;

  void _onTap(int index) {
    final current = navigationShell.currentIndex;
    if (index != current) _branchHistory.add(current);
    navigationShell.goBranch(index, initialLocation: index == current);
  }

  void _goBack() {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
      return;
    }
    while (_branchHistory.isNotEmpty) {
      final previous = _branchHistory.removeLast();
      if (previous != navigationShell.currentIndex) {
        navigationShell.goBranch(previous);
        return;
      }
    }
    if (navigationShell.currentIndex != 0) navigationShell.goBranch(0);
  }

  bool _isTextInputFocused() {
    final primary = FocusManager.instance.primaryFocus;
    final ctx = primary?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<String?>>(playerErrorProvider, (prev, next) {
      final err = next.value;
      if (err != null && err.isNotEmpty && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err)));
      }
    });

    final l10n = AppLocalizations.of(context);
    ref.listen(appUpdateInfoProvider, (_, next) {
      final update = next.asData?.value;
      if (update == null || !update.isUpdateAvailable || !context.mounted)
        return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.settingsUpdateAvailableTitle(update.latestVersion),
          ),
          action: SnackBarAction(
            label: l10n.settingsTitle,
            onPressed: () {
              if (context.mounted) context.push('/settings');
            },
          ),
        ),
      );
    });
    final handler = ref.read(audioHandlerProvider);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktopLayout =
            constraints.maxWidth >= AppShell.desktopBreakpoint;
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
        final bindings = <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.space): () {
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
          const SingleActivator(LogicalKeyboardKey.keyM): () =>
              handler.setVolume(handler.volume > 0 ? 0.0 : 1.0),
          const SingleActivator(
            LogicalKeyboardKey.arrowUp,
            control: true,
          ): () =>
              handler.setVolume(handler.volume + 0.1),
          const SingleActivator(
            LogicalKeyboardKey.arrowDown,
            control: true,
          ): () =>
              handler.setVolume(handler.volume - 0.1),
        };
        const searchShortcut = SingleActivator(
          LogicalKeyboardKey.keyK,
          control: true,
        );
        return Focus(
          autofocus: true,
          onKeyEvent: (_, event) {
            final keyboard = HardwareKeyboard.instance;
            if (searchShortcut.accepts(event, keyboard)) {
              _onTap(1);
              ref.read(searchFocusTickProvider.notifier).requestFocus();
              return KeyEventResult.handled;
            }
            // Let text fields receive spaces, letters and editing shortcuts.
            if (_isTextInputFocused()) return KeyEventResult.ignored;
            for (final entry in bindings.entries) {
              if (entry.key.accepts(event, keyboard)) {
                entry.value();
                return KeyEventResult.handled;
              }
            }
            return KeyEventResult.ignored;
          },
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
                              currentIndex: navigationShell.currentIndex,
                              onOpenSearch: () => _onTap(1),
                              onBack:
                                  GoRouter.of(context).canPop() ||
                                      _branchHistory.isNotEmpty ||
                                      navigationShell.currentIndex != 0
                                  ? _goBack
                                  : null,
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
        );
      },
    );
  }
}

class _DesktopTopBar extends ConsumerStatefulWidget {
  final int currentIndex;
  final VoidCallback onOpenSearch;
  final VoidCallback? onBack;

  const _DesktopTopBar({
    required this.currentIndex,
    required this.onOpenSearch,
    required this.onBack,
  });

  @override
  ConsumerState<_DesktopTopBar> createState() => _DesktopTopBarState();
}

class _DesktopTopBarState extends ConsumerState<_DesktopTopBar> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(searchQueryProvider));
    _focusNode.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    ref.read(searchQueryProvider.notifier).setQuery(value);
    if (widget.currentIndex != 1) {
      widget.onOpenSearch();
    }
    setState(() {});
  }

  void _onSubmitted(String value) {
    ref.read(searchQueryProvider.notifier).setQuery(value.trim());
    if (widget.currentIndex != 1) {
      widget.onOpenSearch();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canPop = widget.onBack != null;

    ref.listen<int>(searchFocusTickProvider, (_, _) {
      if (mounted) {
        _focusNode.requestFocus();
        _controller.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _controller.text.length,
        );
      }
    });

    ref.listen<String>(searchQueryProvider, (_, next) {
      if (_controller.text != next) {
        _controller.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
        setState(() {});
      }
    });

    return Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: LumaColors.background,
        border: Border(
          bottom: BorderSide(color: LumaColors.divider, width: 0.5),
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (DesktopWindowChannel.isSupported)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => DesktopWindowChannel.startDrag(),
                onDoubleTap: DesktopWindowChannel.toggleMaximize,
              ),
            ),
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.chevron_left_rounded,
                  color: canPop ? LumaColors.textPrimary : LumaColors.textMuted,
                ),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: widget.onBack,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.only(left: 14, right: 8),
                      decoration: BoxDecoration(
                        color: LumaColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _focusNode.hasFocus
                              ? LumaColors.accent.withValues(alpha: 0.7)
                              : LumaColors.divider,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            size: 17,
                            color: _focusNode.hasFocus
                                ? LumaColors.accent
                                : LumaColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              focusNode: _focusNode,
                              onChanged: _onChanged,
                              onSubmitted: _onSubmitted,
                              onTap: () {
                                if (widget.currentIndex != 1) {
                                  widget.onOpenSearch();
                                }
                              },
                              textInputAction: TextInputAction.search,
                              style: const TextStyle(
                                color: LumaColors.textPrimary,
                                fontSize: 13.5,
                              ),
                              decoration: InputDecoration(
                                hintText: l10n.searchHint,
                                hintStyle: const TextStyle(
                                  color: LumaColors.textSecondary,
                                  fontSize: 13.5,
                                ),
                                isDense: true,
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          if (_controller.text.isNotEmpty)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 26,
                                minHeight: 26,
                              ),
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: LumaColors.textSecondary,
                              ),
                              onPressed: () {
                                _controller.clear();
                                _onChanged('');
                                _focusNode.requestFocus();
                              },
                            )
                          else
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
        ],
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
