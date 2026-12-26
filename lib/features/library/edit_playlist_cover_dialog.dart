import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../data/models/playlist.dart';
import '../../data/models/playlist_cover.dart';
import '../../l10n/generated/app_localizations.dart';
import '../shared/playlist_cover_widget.dart';

/// Opens the playlist cover editor as a sleek 2-column dialog on Desktop
/// or a full-width scrollable modal sheet on Mobile.
Future<void> showEditPlaylistCoverModal(
  BuildContext context, {
  required PlaylistModel playlist,
  List<String> mosaicTrackUrls = const [],
}) {
  final isWide = MediaQuery.of(context).size.width >= 720;
  if (isWide) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (_) => Dialog(
        backgroundColor: LumaColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: LumaColors.divider),
        ),
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: EditPlaylistCoverContent(
            playlist: playlist,
            mosaicTrackUrls: mosaicTrackUrls,
            isWide: true,
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: LumaColors.surface,
    isScrollControlled: true,
    useRootNavigator: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        child: EditPlaylistCoverContent(
          playlist: playlist,
          mosaicTrackUrls: mosaicTrackUrls,
          isWide: false,
        ),
      ),
    ),
  );
}

class EditPlaylistCoverContent extends ConsumerStatefulWidget {
  final PlaylistModel playlist;
  final List<String> mosaicTrackUrls;
  final bool isWide;

  const EditPlaylistCoverContent({
    super.key,
    required this.playlist,
    required this.mosaicTrackUrls,
    required this.isWide,
  });

  @override
  ConsumerState<EditPlaylistCoverContent> createState() =>
      _EditPlaylistCoverContentState();
}

class _EditPlaylistCoverContentState
    extends ConsumerState<EditPlaylistCoverContent> {
  late PlaylistCoverSpec _spec;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _spec = PlaylistCoverSpec.parse(
      widget.playlist.coverUrl,
      playlistName: widget.playlist.name,
      hasTrackArtwork: widget.mosaicTrackUrls.isNotEmpty,
    );
  }

  String _textureLabel(AppLocalizations l10n, PlaylistCoverTexture texture) {
    return switch (texture) {
      PlaylistCoverTexture.grain => l10n.coverTextureGrain,
      PlaylistCoverTexture.radial => l10n.coverTextureRadial,
      PlaylistCoverTexture.waves => l10n.coverTextureWaves,
      PlaylistCoverTexture.smooth => l10n.coverTextureSmooth,
    };
  }

  Future<void> _pickImageFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.image,
    );
    if (files.isEmpty) return;
    final srcPath = files.first.path;
    if (srcPath == null || srcPath.isEmpty) return;

    final docs = await getApplicationDocumentsDirectory();
    final coversDir = Directory(p.join(docs.path, 'playlist_covers'));
    if (!await coversDir.exists()) {
      await coversDir.create(recursive: true);
    }
    final ext = p.extension(srcPath).isNotEmpty ? p.extension(srcPath) : '.jpg';
    final destPath = p.join(
      coversDir.path,
      '${widget.playlist.id}_${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(srcPath).copy(destPath);

    if (mounted) {
      setState(() {
        _spec = _spec.copyWith(
          mode: PlaylistCoverMode.image,
          imagePathOrUrl: destPath,
        );
      });
    }
  }

  void _restoreDefault() {
    setState(() {
      if (widget.mosaicTrackUrls.isNotEmpty) {
        _spec = PlaylistCoverSpec.fromNameSeed(widget.playlist.name)
            .copyWith(mode: PlaylistCoverMode.mosaic);
      } else {
        _spec = PlaylistCoverSpec.fromNameSeed(widget.playlist.name);
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(libraryRepositoryProvider)
          .updatePlaylistCover(widget.playlist.id, _spec.toStorageUri());
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final previewSize = widget.isWide ? 248.0 : 184.0;

    final previewColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          widget.isWide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        PlaylistCoverWidget(
          coverUrl: null,
          playlistName: widget.playlist.name,
          mosaicTrackUrls: widget.mosaicTrackUrls,
          specOverride: _spec,
          size: previewSize,
          radius: 16,
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlaylistCoverWidget(
              coverUrl: null,
              playlistName: widget.playlist.name,
              mosaicTrackUrls: widget.mosaicTrackUrls,
              specOverride: _spec,
              size: 32,
              radius: 6,
            ),
            const SizedBox(width: 10),
            Text(
              l10n.coverSidebarPreview,
              style: const TextStyle(
                color: LumaColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ],
    );

    final controlsColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<PlaylistCoverMode>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: PlaylistCoverMode.image,
              icon: const Icon(Icons.image_outlined, size: 17),
              label: Text(l10n.coverModeImage),
            ),
            ButtonSegment(
              value: PlaylistCoverMode.icon,
              icon: const Icon(Icons.bolt_rounded, size: 17),
              label: Text(l10n.coverModeIcon),
            ),
            ButtonSegment(
              value: PlaylistCoverMode.mosaic,
              icon: const Icon(Icons.grid_view_rounded, size: 17),
              label: Text(l10n.coverModeMosaic),
            ),
          ],
          selected: {_spec.mode},
          onSelectionChanged: (sel) =>
              setState(() => _spec = _spec.copyWith(mode: sel.first)),
        ),
        const SizedBox(height: 18),
        if (_spec.mode == PlaylistCoverMode.icon) ...[
          Text(
            l10n.coverPickIcon,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: PlaylistCoverSpec.icons.map((opt) {
              final selected = _spec.iconId == opt.id;
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () =>
                    setState(() => _spec = _spec.copyWith(iconId: opt.id)),
                child: Container(
                  width: 48,
                  height: 44,
                  decoration: BoxDecoration(
                    color: selected
                        ? LumaColors.accent.withValues(alpha: 0.16)
                        : LumaColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? LumaColors.accent : LumaColors.divider,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Icon(
                    opt.icon,
                    size: 22,
                    color: selected ? LumaColors.accent : LumaColors.textPrimary,
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          Text(
            l10n.coverBackgroundColor,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: PlaylistCoverSpec.palettes.map((pal) {
              final selected =
                  _spec.colorHex.toUpperCase() == pal.hex.toUpperCase();
              return GestureDetector(
                onTap: () =>
                    setState(() => _spec = _spec.copyWith(colorHex: pal.hex)),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [pal.primary, pal.secondary],
                    ),
                    border: Border.all(
                      color: selected ? Colors.white : Colors.white24,
                      width: selected ? 2.4 : 1,
                    ),
                  ),
                  child: selected
                      ? const Icon(Icons.check_rounded,
                          size: 18, color: Colors.white)
                      : null,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          Text(
            l10n.coverTexture,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: LumaColors.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: LumaColors.divider),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<PlaylistCoverTexture>(
                value: _spec.texture,
                isExpanded: true,
                dropdownColor: LumaColors.surfaceElevated,
                items: PlaylistCoverTexture.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(_textureLabel(l10n, t)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _spec = _spec.copyWith(texture: v));
                  }
                },
              ),
            ),
          ),
        ] else if (_spec.mode == PlaylistCoverMode.image) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickImageFile,
            icon: const Icon(Icons.upload_rounded),
            label: Text(l10n.coverChooseImage),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            l10n.coverImageHint,
            style: const TextStyle(
              color: LumaColors.textSecondary,
              fontSize: 12.5,
            ),
          ),
        ] else ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: LumaColors.surfaceElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LumaColors.divider),
            ),
            child: Text(
              widget.mosaicTrackUrls.isNotEmpty
                  ? l10n.coverMosaicReady(widget.mosaicTrackUrls.length)
                  : l10n.coverMosaicEmpty,
              style: const TextStyle(
                color: LumaColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.coverEditorTitle,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: LumaColors.textSecondary,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (widget.isWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                previewColumn,
                const SizedBox(width: 28),
                Expanded(child: controlsColumn),
              ],
            )
          else ...[
            Center(child: previewColumn),
            const SizedBox(height: 20),
            controlsColumn,
          ],
          const SizedBox(height: 24),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Row(
            children: [
              TextButton.icon(
                onPressed: _restoreDefault,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(l10n.coverRestoreDefault),
                style: TextButton.styleFrom(
                  foregroundColor: LumaColors.textSecondary,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.commonCancel),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                child: Text(l10n.coverSaveButton),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
