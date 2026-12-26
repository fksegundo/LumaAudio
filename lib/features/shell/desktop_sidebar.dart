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

    final sidebarWidth = (MediaQuery.sizeOf(context).width / 1280 * 236)
        .clamp(236.0, 360.0)
        .toDouble();
    final sidebarScale = sidebarWidth / 236;

    return Container(
      width: sidebarWidth,
      color: const Color(0xFF0A0E16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              18 * sidebarScale,
              20 * sidebarScale,
              18 * sidebarScale,
              18 * sidebarScale,
            ),
            child: LumaAudioWordmark(
              iconSize: 28 * sidebarScale,
              fontSize: 19 * sidebarScale,
            ),
          ),
          _SidebarItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: l10n.navHome,
            selected: currentIndex == 0,
            onTap: () => onSelectBranch(0),
            scale: sidebarScale,
          ),
          _SidebarItem(
            icon: Icons.library_music_outlined,
            activeIcon: Icons.library_music_rounded,
            label: l10n.navLibrary,
            selected: currentIndex == 2,
            onTap: () => onSelectBranch(2),
            scale: sidebarScale,
          ),
          _SidebarItem(
            icon: Icons.bar_chart_outlined,
            activeIcon: Icons.bar_chart_rounded,
            label: l10n.navStats,
            selected: currentIndex == 3,
            onTap: () => onSelectBranch(3),
            scale: sidebarScale,
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 16 * sidebarScale,
              vertical: 12 * sidebarScale,
            ),
            child: const Divider(height: 1),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              18 * sidebarScale,
              0,
              10 * sidebarScale,
              6 * sidebarScale,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.libraryFilterPlaylists.toUpperCase(),
                    style: TextStyle(
                      fontSize: 11 * sidebarScale,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: LumaColors.textMuted,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: BoxConstraints(
                    minWidth: 28 * sidebarScale,
                    minHeight: 28 * sidebarScale,
                  ),
                  tooltip: l10n.tooltipNewPlaylist,
                  icon: Icon(
                    Icons.add_rounded,
                    size: 19 * sidebarScale,
                    color: LumaColors.textSecondary,
                  ),
                  onPressed: () => showPlaylistActionSheet(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.symmetric(
                horizontal: 8 * sidebarScale,
                vertical: 2 * sidebarScale,
              ),
              itemCount: playlists.length,
              itemBuilder: (context, i) {
                final pl = playlists[i];
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 10 * sidebarScale,
                    vertical: 2 * sidebarScale,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  leading: PlaylistCoverWidget(
                    coverUrl: pl.coverUrl,
                    playlistName: pl.name,
                    mosaicTrackUrls: mosaicMap[pl.id] ?? const [],
                    size: 34 * sidebarScale,
                    radius: 6 * sidebarScale,
                  ),
                  title: Text(
                    pl.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5 * sidebarScale,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onTap: () => context.go('/library/playlist/${pl.id}'),
                );
              },
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 16 * sidebarScale,
              vertical: 6 * sidebarScale,
            ),
            child: const Divider(height: 1),
          ),
          _SidebarItem(
            icon: Icons.settings_outlined,
            activeIcon: Icons.settings_rounded,
            label: l10n.settingsTitle,
            selected: false,
            onTap: () => context.push('/settings'),
            scale: sidebarScale,
          ),
          _SidebarItem(
            icon: Icons.sync_rounded,
            activeIcon: Icons.sync_rounded,
            label: l10n.importTitle,
            selected: false,
            onTap: () => showPlaylistActionSheet(context, initialTab: 1),
            scale: sidebarScale,
          ),
          SizedBox(height: 10 * sidebarScale),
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
  final double scale;

  const _SidebarItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 10 * scale, vertical: 2 * scale),
      child: Material(
        color: selected
            ? LumaColors.accent.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10 * scale),
        child: InkWell(
          borderRadius: BorderRadius.circular(10 * scale),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12 * scale,
              vertical: 10 * scale,
            ),
            child: Row(
              children: [
                Icon(
                  selected ? activeIcon : icon,
                  size: 20 * scale,
                  color: selected ? LumaColors.accent : LumaColors.textSecondary,
                ),
                SizedBox(width: 12 * scale),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.8 * scale,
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
