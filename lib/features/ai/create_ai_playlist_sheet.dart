import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';

Future<void> showCreateAiPlaylistSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (_) => const CreateAiPlaylistSheet(),
  );
}

class CreateAiPlaylistSheet extends ConsumerStatefulWidget {
  const CreateAiPlaylistSheet({super.key});

  @override
  ConsumerState<CreateAiPlaylistSheet> createState() =>
      _CreateAiPlaylistSheetState();
}

class _CreateAiPlaylistSheetState extends ConsumerState<CreateAiPlaylistSheet> {
  static const List<String> _presets = [
    'Treino pesado',
    'Foco & Estudo',
    'Road Trip',
    'Chill noturno',
    'Descobertas indie',
    'Sextou',
  ];

  final TextEditingController _promptController = TextEditingController();
  bool _generating = false;
  String? _error;

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _generate([String? preset]) async {
    final prompt = (preset ?? _promptController.text).trim();
    if (prompt.isEmpty) {
      setState(() => _error = 'Descreva o clima ou estilo da playlist.');
      return;
    }

    if (preset != null) {
      _promptController.text = preset;
    }

    setState(() {
      _generating = true;
      _error = null;
    });

    try {
      final playlist = await ref
          .read(aiRecommendationServiceProvider)
          .createCustomAiPlaylist(prompt: prompt);
      if (!mounted) return;
      final id = playlist.id;
      Navigator.of(context).pop();
      context.go('/library/playlist/$id');
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Não foi possível criar a playlist: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _generating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
            const Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: LumaColors.accent),
                SizedBox(width: 8),
                Text(
                  'Criar Playlist com IA',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Cria uma playlist sob medida a partir do seu gosto e histórico.',
              style: TextStyle(color: LumaColors.textSecondary, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _presets
                  .map(
                    (preset) => ActionChip(
                      label: Text(preset),
                      onPressed: _generating ? null : () => _generate(preset),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _promptController,
              enabled: !_generating,
              maxLines: 2,
              minLines: 1,
              decoration: const InputDecoration(
                hintText: 'Ex.: Rock nacional anos 90 para dirigir à noite...',
                prefixIcon: Icon(Icons.edit_outlined),
              ),
              onSubmitted: (_) => _generate(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(color: LumaColors.error, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _generating ? null : () => _generate(),
              icon: _generating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.black,
                      ),
                    )
                  : const Icon(Icons.auto_awesome_rounded),
              label: Text(
                _generating ? 'Criando com IA...' : 'Gerar Playlist',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
