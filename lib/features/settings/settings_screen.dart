import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/luma_theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../services/update/update_checker_service.dart';
import '../player/equalizer_sheet.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _checkingUpdate = false;
  bool _busyBackup = false;

  Future<void> _editApiKeyDialog(String? currentKey) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: currentKey ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LumaColors.surface,
        title: Text(l10n.settingsAiKeyTitle),
        content: TextField(
          controller: controller,
          obscureText: true,
          decoration: InputDecoration(
            hintText: 'sk-or-v1-...',
            helperText: l10n.settingsAiKeyHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.commonCancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.commonSave),
          ),
        ],
      ),
    );
    if (!mounted || saved != true) {
      controller.dispose();
      return;
    }
    try {
      await ref
          .read(libraryRepositoryProvider)
          .setOpenRouterApiKey(controller.text);
      if (!mounted) return;
      ref.invalidate(openRouterApiKeyProvider);
      ref.invalidate(aiHomeFeedProvider);
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.settingsAiKeyNotSet)));
      }
    } finally {
      controller.dispose();
    }
  }

  Future<void> _exportBackup() async {
    if (_busyBackup) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busyBackup = true);
    try {
      final jsonStr = await ref
          .read(libraryBackupServiceProvider)
          .exportLibraryJsonString();
      final timestamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final fileName = 'luma_audio_backup_$timestamp.json';

      final saved = await FilePicker.saveFile(
        fileName: fileName,
        bytes: utf8.encode(jsonStr),
        mimeType: 'application/json',
      );
      if (saved == null) return;
      final outPath = saved.scheme == 'file' ? saved.toFilePath() : fileName;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.settingsBackupExportSuccess(outPath))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.settingsBackupError(e.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _importBackup() async {
    if (_busyBackup) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busyBackup = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (files.isEmpty) return;
      final filePath = files.first.path;
      if (filePath == null) return;

      final raw = await File(filePath).readAsString();
      final result = await ref
          .read(libraryBackupServiceProvider)
          .importLibraryJsonString(raw);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.settingsBackupImportSuccess(
                result.tracksImported,
                result.playlistsImported,
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.settingsBackupError(e.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _checkUpdates() async {
    if (_checkingUpdate) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _checkingUpdate = true);
    try {
      final info = await ref
          .read(updateCheckerServiceProvider)
          .checkForUpdate(force: true);
      if (!mounted) return;
      if (info == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.settingsUpdateCheckFailed)));
      } else if (info.isUpdateAvailable) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: LumaColors.surface,
            title: Text(l10n.settingsUpdateAvailableTitle(info.latestVersion)),
            content: SingleChildScrollView(
              child: Text(
                info.releaseNotes.isNotEmpty
                    ? info.releaseNotes
                    : info.releaseUrl,
                style: const TextStyle(color: LumaColors.textSecondary),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(text: info.downloadUrl ?? info.releaseUrl),
                  );
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.settingsUpdateLinkCopied)),
                  );
                },
                child: Text(l10n.settingsUpdateCopyLink),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.commonClose),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.settingsUpdateUpToDate(
                UpdateCheckerService.currentAppVersion,
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wifiOnly = ref.watch(wifiOnlyDownloadsProvider).value ?? true;
    final includeVideos = ref.watch(searchIncludeVideosProvider).value ?? false;
    final aiEnabled =
        ref.watch(aiRecommendationsEnabledProvider).value ?? false;
    final autoUpdateEnabled =
        ref.watch(autoUpdateCheckEnabledProvider).value ?? false;
    final apiKey = ref.watch(openRouterApiKeyProvider).asData?.value;
    final localeOverride =
        ref.watch(appLocaleOverrideProvider).value ?? 'system';
    final repo = ref.read(libraryRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _SectionLabel(l10n.settingsSectionSearch),
          SwitchListTile(
            value: includeVideos,
            activeThumbColor: LumaColors.accent,
            title: Text(l10n.settingsSearchIncludeVideos),
            subtitle: Text(
              l10n.settingsSearchIncludeVideosDescription,
              style: const TextStyle(color: LumaColors.textSecondary),
            ),
            onChanged: (value) => repo.setSearchIncludeVideos(value),
          ),
          const Divider(height: 24),
          _SectionLabel(l10n.settingsSectionDownloads),
          ListTile(
            leading: const Icon(Icons.equalizer_rounded),
            title: Text(l10n.eqTitle),
            subtitle: Text(
              Platform.isAndroid ? l10n.eqSubtitle : l10n.eqCrossfade,
              style: const TextStyle(color: LumaColors.textSecondary),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => showEqualizerSheet(context),
          ),
          SwitchListTile(
            value: wifiOnly,
            activeThumbColor: LumaColors.accent,
            title: Text(l10n.libraryWifiOnly),
            onChanged: (v) => repo.setWifiOnlyDownloads(v),
          ),
          const Divider(height: 24),
          _SectionLabel(l10n.settingsSectionLanguage),
          ListTile(
            leading: const Icon(Icons.language_rounded),
            title: Text(l10n.settingsLanguageLabel),
            trailing: DropdownButton<String>(
              value: const {'system', 'en', 'pt', 'es'}.contains(localeOverride)
                  ? localeOverride
                  : 'system',
              underline: const SizedBox.shrink(),
              dropdownColor: LumaColors.surfaceElevated,
              items: [
                DropdownMenuItem(
                  value: 'system',
                  child: Text(l10n.settingsLanguageSystem),
                ),
                const DropdownMenuItem(value: 'pt', child: Text('Português')),
                const DropdownMenuItem(value: 'en', child: Text('English')),
                const DropdownMenuItem(value: 'es', child: Text('Español')),
              ],
              onChanged: (val) => repo.setAppLocaleOverride(val),
            ),
          ),
          const Divider(height: 24),
          _SectionLabel(l10n.settingsSectionPrivacyAi),
          SwitchListTile(
            value: aiEnabled,
            activeThumbColor: LumaColors.accent,
            title: Text(l10n.settingsAiOptInTitle),
            subtitle: Text(
              l10n.settingsAiOptInSubtitle,
              style: const TextStyle(
                color: LumaColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
            onChanged: (v) async {
              await repo.setAiRecommendationsEnabled(v);
              ref.invalidate(aiHomeFeedProvider);
            },
          ),
          ListTile(
            leading: const Icon(Icons.key_rounded),
            title: Text(l10n.settingsAiKeyTitle),
            subtitle: Text(
              (apiKey != null && apiKey.isNotEmpty)
                  ? l10n.settingsAiKeyConfigured
                  : l10n.settingsAiKeyNotSet,
              style: const TextStyle(color: LumaColors.textSecondary),
            ),
            trailing: const Icon(Icons.edit_outlined, size: 20),
            onTap: () => _editApiKeyDialog(apiKey),
          ),
          const Divider(height: 24),
          _SectionLabel(l10n.settingsSectionBackup),
          ListTile(
            leading: const Icon(Icons.upload_file_rounded),
            title: Text(l10n.settingsBackupExport),
            subtitle: Text(
              l10n.settingsBackupExportSubtitle,
              style: const TextStyle(color: LumaColors.textSecondary),
            ),
            enabled: !_busyBackup,
            onTap: _exportBackup,
          ),
          ListTile(
            leading: const Icon(Icons.download_rounded),
            title: Text(l10n.settingsBackupImport),
            subtitle: Text(
              l10n.settingsBackupImportSubtitle,
              style: const TextStyle(color: LumaColors.textSecondary),
            ),
            enabled: !_busyBackup,
            onTap: _importBackup,
          ),
          const Divider(height: 24),
          _SectionLabel(l10n.settingsSectionAbout),
          if (UpdateCheckerService.isDisabledByBuild)
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('LumaAudio'),
              subtitle: Text(
                'v${UpdateCheckerService.currentAppVersion}',
                style: const TextStyle(color: LumaColors.textSecondary),
              ),
            )
          else ...[
            SwitchListTile(
              value: autoUpdateEnabled,
              activeThumbColor: LumaColors.accent,
              title: Text(l10n.settingsAutoUpdateCheckTitle),
              subtitle: Text(
                l10n.settingsAutoUpdateCheckSubtitle,
                style: const TextStyle(
                  color: LumaColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
              onChanged: (v) async {
                await repo.setAutoUpdateCheckEnabled(v);
                ref.invalidate(appUpdateInfoProvider);
              },
            ),
            ListTile(
              leading: const Icon(Icons.system_update_rounded),
              title: Text(l10n.settingsCheckUpdates),
              subtitle: Text(
                'LumaAudio v${UpdateCheckerService.currentAppVersion}',
                style: const TextStyle(color: LumaColors.textSecondary),
              ),
              trailing: _checkingUpdate
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.chevron_right_rounded),
              onTap: _checkUpdates,
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: LumaColors.accent,
        ),
      ),
    );
  }
}
