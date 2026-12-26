import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../services/import/spotify_import_service.dart';

Future<void> showImportSpotifySheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (_) => const ImportSpotifySheet(),
  );
}

class ImportSpotifySheet extends ConsumerStatefulWidget {
  const ImportSpotifySheet({super.key});

  @override
  ConsumerState<ImportSpotifySheet> createState() => _ImportSpotifySheetState();
}

class _ImportSpotifySheetState extends ConsumerState<ImportSpotifySheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _csvNameController = TextEditingController();

  bool _importing = false;
  ImportProgress? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _urlController.dispose();
    _csvNameController.dispose();
    super.dispose();
  }

  Future<void> _consumeImportStream(Stream<ImportProgress> stream) async {
    setState(() {
      _importing = true;
      _error = null;
      _progress = null;
    });

    try {
      await for (final update in stream) {
        if (!mounted) return;
        setState(() => _progress = update);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _importing = false);
      }
    }
  }

  Future<void> _startUrlImport() async {
    final input = _urlController.text.trim();
    if (input.isEmpty) {
      setState(() => _error = 'Cole o link de uma playlist pública do Spotify.');
      return;
    }
    final stream = ref
        .read(spotifyImportServiceProvider)
        .importFromSpotifyUrl(input);
    await _consumeImportStream(stream);
  }

  Future<void> _startCsvImport() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv'],
      );
      if (files.isEmpty) return;

      final picked = files.first;
      final path = picked.path;
      if (path == null) {
        setState(() => _error = 'Não foi possível ler o arquivo selecionado.');
        return;
      }

      final content = await File(path).readAsString();
      final defaultName = picked.name.replaceAll(RegExp(r'\.csv$', caseSensitive: false), '');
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
        setState(() => _error = 'Erro ao ler CSV: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final progress = _progress;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Importar do Spotify',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Re-importar o mesmo link atualiza a playlist sem duplicar.',
            style: TextStyle(color: LumaColors.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          TabBar(
            controller: _tabController,
            indicatorColor: LumaColors.accent,
            labelColor: LumaColors.accent,
            unselectedLabelColor: LumaColors.textSecondary,
            tabs: const [
              Tab(text: 'Link Público'),
              Tab(text: 'Arquivo CSV'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 130,
            child: TabBarView(
              controller: _tabController,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _urlController,
                      enabled: !_importing,
                      decoration: const InputDecoration(
                        hintText: 'https://open.spotify.com/playlist/...',
                        prefixIcon: Icon(Icons.link_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _importing ? null : _startUrlImport,
                      icon: const Icon(Icons.sync_rounded),
                      label: const Text('Importar Playlist'),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _csvNameController,
                      enabled: !_importing,
                      decoration: const InputDecoration(
                        hintText: 'Nome da playlist (opcional)',
                        prefixIcon: Icon(Icons.edit_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _importing ? null : _startCsvImport,
                      icon: const Icon(Icons.upload_file_rounded),
                      label: const Text('Escolher CSV (Exportify / Soundiiz)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(color: LumaColors.error, fontSize: 13),
            ),
          ],
          if (progress != null) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: progress.fraction,
              color: LumaColors.accent,
              backgroundColor: Colors.white12,
            ),
            const SizedBox(height: 8),
            if (!progress.isDone)
              Text(
                '${progress.completed}/${progress.total} • ${progress.currentTrackTitle}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: LumaColors.textSecondary,
                  fontSize: 12.5,
                ),
              )
            else ...[
              Text(
                'Concluído! +${progress.addedCount} adicionadas, '
                '${progress.reusedCount} reaproveitadas'
                '${progress.lowConfidenceCount > 0 ? ', ${progress.lowConfidenceCount} para revisar' : ''}.',
                style: const TextStyle(
                  color: LumaColors.accent,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              if (progress.playlist != null) ...[
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: () {
                    final id = progress.playlist!.id;
                    Navigator.of(context).pop();
                    context.go('/library/playlist/$id');
                  },
                  child: Text('Abrir "${progress.playlist!.name}"'),
                ),
              ],
            ],
          ],
        ],
      ),
      ),
    );
  }
}
