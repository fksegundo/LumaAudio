import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/import/spotify_import_service.dart';
import '../shared/playlist_cover_widget.dart';

/// Unified modal for creating a new playlist (with live name-seeded cover preview)
/// OR importing an existing playlist from Spotify, YouTube / YouTube Music, or CSV.
Future<void> showPlaylistActionSheet(
  BuildContext context, {
  int initialTab = 0,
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
          constraints: const BoxConstraints(maxWidth: 520),
          child: PlaylistActionSheet(initialTab: initialTab),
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
    builder: (_) => PlaylistActionSheet(initialTab: initialTab),
  );
}

class PlaylistActionSheet extends ConsumerStatefulWidget {
  final int initialTab;

  const PlaylistActionSheet({super.key, this.initialTab = 0});

  @override
  ConsumerState<PlaylistActionSheet> createState() =>
      _PlaylistActionSheetState();
}

class _PlaylistActionSheetState extends ConsumerState<PlaylistActionSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _csvNameController = TextEditingController();

  bool _busy = false;
  PlaylistImportMode _importMode = PlaylistImportMode.sync;
  ImportProgress? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    _nameController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _urlController.dispose();
    _csvNameController.dispose();
    super.dispose();
  }

  Future<void> _createNewPlaylist() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final created = await ref
          .read(libraryRepositoryProvider)
          .createLocalPlaylist(name: name);
      if (mounted) {
        Navigator.of(context).pop();
        context.go('/library/playlist/${created.id}');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _consumeImportStream(Stream<ImportProgress> stream) async {
    setState(() {
      _busy = true;
      _error = null;
      _progress = null;
    });
    try {
      await for (final update in stream) {
        if (!mounted) return;
        setState(() => _progress = update);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startUrlImport() async {
    final l10n = AppLocalizations.of(context);
    final input = _urlController.text.trim();
    if (input.isEmpty) {
      setState(() => _error = l10n.importAnyUrlError);
      return;
    }
    final stream = ref
        .read(spotifyImportServiceProvider)
        .importFromUrl(input, mode: _importMode);
    await _consumeImportStream(stream);
  }

  Future<void> _startCsvImport() async {
    final l10n = AppLocalizations.of(context);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv'],
      );
      if (files.isEmpty) return;
      final picked = files.first;
      final path = picked.path;
      if (path == null) {
        setState(() => _error = l10n.importFileReadError);
        return;
      }
      final content = await File(path).readAsString();
      final defaultName =
          picked.name.replaceAll(RegExp(r'\.csv$', caseSensitive: false), '');
      final name = _csvNameController.text.trim().isNotEmpty
          ? _csvNameController.text.trim()
          : defaultName;

      final stream = ref.read(spotifyImportServiceProvider).importFromCsv(
            csvContent: content,
            playlistName: name,
          );
      await _consumeImportStream(stream);
    } catch (e) {
      if (mounted) {
        setState(() => _error = l10n.importCsvReadError(e.toString()));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final previewName = _nameController.text.trim().isEmpty
        ? l10n.libraryNewPlaylist
        : _nameController.text.trim();
    final progress = _progress;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(22, 18, 22, 22 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.playlistMenuTitle,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TabBar(
              controller: _tabController,
              indicatorColor: LumaColors.accent,
              labelColor: LumaColors.accent,
              unselectedLabelColor: LumaColors.textSecondary,
              tabs: [
                Tab(text: l10n.libraryNewPlaylist),
                Tab(text: l10n.playlistMenuImportTab),
              ],
            ),
            const SizedBox(height: 18),
            AnimatedBuilder(
              animation: _tabController,
              builder: (context, _) {
                if (_tabController.index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          PlaylistCoverWidget(
                            coverUrl: null,
                            playlistName: previewName,
                            size: 72,
                            radius: 12,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: TextField(
                              controller: _nameController,
                              enabled: !_busy,
                              autofocus: true,
                              decoration: InputDecoration(
                                hintText: l10n.libraryPlaylistNameHint,
                                labelText: l10n.libraryNewPlaylist,
                              ),
                              onSubmitted: (_) => _createNewPlaylist(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l10n.playlistSeedCoverHint,
                        style: const TextStyle(
                          color: LumaColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed:
                            _busy || _nameController.text.trim().isEmpty
                                ? null
                                : _createNewPlaylist,
                        icon: const Icon(Icons.add_rounded),
                        label: Text(l10n.create),
                      ),
                    ],
                  );
                }

                // Import tab: Spotify / YouTube / YouTube Music URL + CSV
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.importAnyUrlSubtitle,
                      style: const TextStyle(
                        color: LumaColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _urlController,
                      enabled: !_busy,
                      decoration: InputDecoration(
                        hintText: l10n.importAnyUrlHint,
                        prefixIcon: const Icon(Icons.link_rounded),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SegmentedButton<PlaylistImportMode>(
                      segments: [
                        ButtonSegment<PlaylistImportMode>(
                          value: PlaylistImportMode.sync,
                          icon: const Icon(Icons.sync_rounded, size: 16),
                          label: Text(l10n.importModeSync),
                        ),
                        ButtonSegment<PlaylistImportMode>(
                          value: PlaylistImportMode.copy,
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: Text(l10n.importModeCopy),
                        ),
                      ],
                      selected: {_importMode},
                      onSelectionChanged: _busy
                          ? null
                          : (sel) => setState(() => _importMode = sel.first),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _busy ? null : _startUrlImport,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(l10n.importButton),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(height: 1),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _startCsvImport,
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: Text(l10n.importChooseCsv),
                    ),
                  ],
                );
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: LumaColors.error, fontSize: 13),
              ),
            ],
            if (progress != null) ...[
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: progress.total > 0 ? progress.fraction : null,
                color: LumaColors.accent,
                backgroundColor: LumaColors.surfaceElevated,
              ),
              const SizedBox(height: 8),
              Text(
                progress.isDone
                    ? l10n.importDone(progress.addedCount, progress.reusedCount)
                    : '${progress.completed}/${progress.total} • ${progress.currentTrackTitle}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: LumaColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
              if (progress.isDone && progress.playlist != null) ...[
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () {
                    final id = progress.playlist!.id;
                    Navigator.of(context).pop();
                    context.go('/library/playlist/$id');
                  },
                  child: Text(l10n.importOpenPlaylist(progress.playlist!.name)),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
