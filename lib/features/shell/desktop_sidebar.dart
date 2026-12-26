import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/luma_theme.dart';
import '../../core/widgets/luma_brand.dart';
import '../../l10n/generated/app_localizations.dart';
import '../library/playlist_action_sheet.dart';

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
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: LumaAudioWordmark(
                iconSize: 28 * sidebarScale,
                fontSize: 19 * sidebarScale,
              ),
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
          const Spacer(),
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
      padding: EdgeInsets.symmetric(
        horizontal: 10 * scale,
        vertical: 2 * scale,
      ),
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
                  color: selected
                      ? LumaColors.accent
                      : LumaColors.textSecondary,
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
                      color: selected
                          ? LumaColors.accent
                          : LumaColors.textPrimary,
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
