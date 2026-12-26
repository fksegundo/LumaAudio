import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../core/widgets/luma_brand.dart';
import '../../l10n/generated/app_localizations.dart';
import '../library/playlist_action_sheet.dart';
import '../shared/playlist_cover_widget.dart';

class DesktopSidebar extends ConsumerWidget {
  final int currentIndex;
  final ValueChanged<int> onSelectBranch;

  const DesktopSidebar({
    super.key,
    required this.currentIndex,
    required this.onSelectBranch,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final playlists = ref.watch(playlistsProvider).value ?? const [];
    final mosaicMap = ref.watch(playlistMosaicCoversProvider).value ?? const {};

    return Container(
      width: 236,
      color: const Color(0xFF0A0E16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 20, 18, 18),
            child: LumaAudioWordmark(iconSize: 28, fontSize: 19),
          ),
          _SidebarItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: l10n.navHome,
            selected: currentIndex == 0,
            onTap: () => onSelectBranch(0),
          ),
          _SidebarItem(
            icon: Icons.library_music_outlined,
            activeIcon: Icons.library_music_rounded,
            label: l10n.navLibrary,
            selected: currentIndex == 2,
            onTap: () => onSelectBranch(2),
          ),
          _SidebarItem(
            icon: Icons.bar_chart_outlined,
            activeIcon: Icons.bar_chart_rounded,
            label: l10n.navStats,
            selected: currentIndex == 3,
            onTap: () => onSelectBranch(3),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Divider(height: 1),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 10, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.libraryFilterPlaylists.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: LumaColors.textMuted,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 28, minHeight: 28),
                  tooltip: l10n.tooltipNewPlaylist,
                  icon: const Icon(
                    Icons.add_rounded,
                    size: 19,
                    color: LumaColors.textSecondary,
                  ),
                  onPressed: () => showPlaylistActionSheet(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              itemCount: playlists.length,
              itemBuilder: (context, i) {
                final pl = playlists[i];
                return ListTile(
                  dense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  leading: PlaylistCoverWidget(
                    coverUrl: pl.coverUrl,
                    playlistName: pl.name,
                    mosaicTrackUrls: mosaicMap[pl.id] ?? const [],
                    size: 34,
                    radius: 6,
                  ),
                  title: Text(
                    pl.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onTap: () => context.go('/library/playlist/${pl.id}'),
                );
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Divider(height: 1),
          ),
          _SidebarItem(
            icon: Icons.settings_outlined,
            activeIcon: Icons.settings_rounded,
            label: l10n.settingsTitle,
            selected: false,
            onTap: () => context.push('/settings'),
          ),
          _SidebarItem(
            icon: Icons.sync_rounded,
            activeIcon: Icons.sync_rounded,
            label: l10n.importTitle,
            selected: false,
            onTap: () => showPlaylistActionSheet(context, initialTab: 1),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: selected
            ? LumaColors.accent.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  selected ? activeIcon : icon,
                  size: 20,
                  color: selected ? LumaColors.accent : LumaColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.8,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color:
                          selected ? LumaColors.accent : LumaColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
