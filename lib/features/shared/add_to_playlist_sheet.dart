import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../data/models/playlist.dart';
import '../../data/models/track.dart';
import '../../l10n/generated/app_localizations.dart';
import 'playlist_cover_widget.dart';

/// Offers to add [track] to an existing playlist. When no playlist exists yet,
/// goes straight to creating one (asking only for its name).
Future<void> showAddToPlaylistSheet(
  BuildContext context,
  WidgetRef ref,
  TrackModel track,
) async {
  final repo = ref.read(libraryRepositoryProvider);
  final playlists = await repo.getPlaylistsSnapshot();
  if (!context.mounted) return;

  if (playlists.isEmpty) {
    await _createPlaylistWithTrack(context, ref, track);
    return;
  }

  final mosaicMap = ref.read(playlistMosaicCoversProvider).value ?? const {};
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final choice = await showModalBottomSheet<Object>(
    context: context,
    backgroundColor: LumaColors.surface,
    isScrollControlled: true,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
          maxWidth: 560,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.tooltipAddToPlaylist,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            ListTile(
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: LumaColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.add_rounded, color: LumaColors.accent),
              ),
              title: Text(l10n.libraryNewPlaylist),
              onTap: () => Navigator.pop(sheetContext, 'new'),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: playlists.length,
                itemBuilder: (_, i) {
                  final p = playlists[i];
                  return ListTile(
                    leading: PlaylistCoverWidget(
                      coverUrl: p.coverUrl,
                      playlistName: p.name,
                      mosaicTrackUrls: mosaicMap[p.id] ?? const [],
                      size: 44,
                      radius: 8,
                    ),
                    title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      l10n.homeTrackCount(p.trackCount),
                      style: const TextStyle(
                        color: LumaColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () => Navigator.pop(sheetContext, p),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );

  if (choice == 'new') {
    if (context.mounted) await _createPlaylistWithTrack(context, ref, track);
  } else if (choice is PlaylistModel) {
    await repo.addTrackToPlaylist(choice.id, track);
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.addedToPlaylistNamed(choice.name))),
    );
  }
}

Future<void> _createPlaylistWithTrack(
  BuildContext context,
  WidgetRef ref,
  TrackModel track,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final name = await showDialog<String>(
    context: context,
    builder: (_) => const _NamePlaylistDialog(),
  );
  if (name == null || name.isEmpty) return;

  final repo = ref.read(libraryRepositoryProvider);
  final playlist = await repo.createLocalPlaylist(
    name: name,
    coverUrl: track.thumbnailUrl,
  );
  await repo.addTrackToPlaylist(playlist.id, track, position: 0);
  messenger.showSnackBar(
    SnackBar(content: Text(l10n.addedToPlaylistNamed(playlist.name))),
  );
}

class _NamePlaylistDialog extends StatefulWidget {
  const _NamePlaylistDialog();

  @override
  State<_NamePlaylistDialog> createState() => _NamePlaylistDialogState();
}

class _NamePlaylistDialogState extends State<_NamePlaylistDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      backgroundColor: LumaColors.surface,
      title: Text(l10n.libraryNewPlaylist),
      content: TextField(
        controller: _controller,
        autofocus: true,
        inputFormatters: [LengthLimitingTextInputFormatter(60)],
        decoration: InputDecoration(hintText: l10n.libraryPlaylistNameHint),
        onSubmitted: (v) => Navigator.pop(context, v.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(l10n.create),
        ),
      ],
    );
  }
}
