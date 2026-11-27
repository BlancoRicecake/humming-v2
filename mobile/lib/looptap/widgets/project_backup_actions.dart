import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/generated/app_localizations.dart';
import '../models/loop_models.dart';
import '../music/song_util.dart';
import '../state/loop_prefs.dart';
import '../state/loop_storage.dart';
import '../state/loop_store.dart';
import '../state/project_backup.dart';
import '../screens/songs_screen.dart' show atFreeQuota;
import 'sheets/desktop_export_drawer.dart' show ExportHost;
import 'sheets/export_library_screen.dart';
import 'sheets/paywall_sheet.dart';

// Storage audit 2026-10-30: the song list's "back up" (song menu) and "open
// backup" actions for `.humtrack` project files. A backup lands in the in-app
// "Exported files" list first (app storage); from there the user saves it
// to a folder they choose or shares it — the message says so, with a button.

void _snack(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        action: action,
        duration: const Duration(seconds: 6),
      ),
    );
}

/// Make a `.humtrack` of [song] and tell the user where it went.
/// [desktop] (ui-012 E): a save window first, the file is written right
/// there, and the notice offers "Open folder" (no in-app "exported files").
Future<void> backupSong(BuildContext context, Song song, {bool desktop = false}) async {
  if (desktop) return _backupSongTo(context, song);
  final l = L10n.of(context);
  try {
    final res = await createProjectBackup(song);
    if (!context.mounted) return;
    final name = res.file.uri.pathSegments.last;
    final text = [
      l.ltBackupMade(name),
      if (res.missing > 0) l.ltBackupMissingTakes(res.missing),
    ].join('\n');
    _snack(
      context,
      text,
      action: SnackBarAction(
        label: l.ltBackupShowFiles,
        onPressed: () => showExportLibrary(context),
      ),
    );
  } catch (e) {
    debugPrint('[backup] create failed: ${e.runtimeType}');
    if (context.mounted) _snack(context, l.ltBackupFailed);
  }
}

/// ui-012 E (desktop): one backup, saved where the save window says.
/// Cancelled there = nothing made, nothing said.
Future<void> _backupSongTo(BuildContext context, Song song) async {
  final l = L10n.of(context);
  final target = await ExportHost.pickFile(
    suggestedName: exportFileName(song.title, fallback: song.id),
    typeLabel: l.backupType,
    extension: kBackupExtension,
    initialDirectory: LoopPrefs.instance.exportFolder,
  );
  if (target == null || !context.mounted) return;
  unawaited(LoopPrefs.instance.setExportChoice(folder: File(target).parent.path));
  final part = File('$target.part');
  try {
    final built = await buildProjectBackup(song);
    // whole or not at all: a file that was there stays until this one is done
    await part.writeAsBytes(built.bytes, flush: true);
    await part.rename(target);
    if (!context.mounted) return;
    _snack(
      context,
      [
        l.backupMadeAt(target.substring(target.lastIndexOf(RegExp(r'[\\/]')) + 1)),
        if (built.missing > 0) l.ltBackupMissingTakes(built.missing),
      ].join('\n'),
      action: SnackBarAction(
        label: l.exportOpenFolder,
        onPressed: () => ExportHost.reveal(target, isFolder: false),
      ),
    );
  } catch (e) {
    debugPrint('[backup] create failed: ${e.runtimeType}');
    try {
      if (await part.exists()) await part.delete();
    } catch (_) {}
    if (context.mounted) _snack(context, l.ltBackupFailed);
  }
}

/// ui-012 E (desktop): a backup of each of [songs] into the folder the
/// folder window says (never over a file that is there). Returns how many
/// were made; cancelled there = 0, nothing said.
Future<int> _backupSongsTo(BuildContext context, List<Song> songs) async {
  final l = L10n.of(context);
  final target = await ExportHost.pickFolder(initialDirectory: LoopPrefs.instance.exportFolder);
  if (target == null || !context.mounted) return 0;
  unawaited(LoopPrefs.instance.setExportChoice(folder: target));
  final folder = Directory(target);
  var made = 0;
  var missing = 0;
  for (final song in songs) {
    try {
      final built = await buildProjectBackup(song);
      final file = await uniqueExportFile(
        folder,
        exportFileName(song.title, fallback: song.id),
        kBackupExtension,
      );
      await writeExportFile(file, built.bytes);
      made++;
      missing += built.missing;
    } catch (e) {
      debugPrint('[backup] create failed: ${e.runtimeType}');
    }
  }
  if (!context.mounted) return made;
  if (made == 0) {
    _snack(context, l.ltBackupFailed);
    return 0;
  }
  _snack(
    context,
    [
      l.backupMadeCount(made),
      if (made < songs.length) l.ltBackupFailed,
      if (missing > 0) l.ltBackupMissingTakes(missing),
    ].join('\n'),
    action: SnackBarAction(
      label: l.exportOpenFolder,
      onPressed: () => ExportHost.reveal(target, isFolder: true),
    ),
  );
  return made;
}

/// Song list select mode → "Export as backups" (2026-11-02): one backup
/// file per song, then one message for all. Returns how many were made.
/// [desktop] (ui-012 E): into a folder the user picks.
Future<int> backupSongs(BuildContext context, List<Song> songs, {bool desktop = false}) async {
  if (desktop) return _backupSongsTo(context, songs);
  final l = L10n.of(context);
  var made = 0;
  var missing = 0;
  for (final song in songs) {
    try {
      final res = await createProjectBackup(song);
      made++;
      missing += res.missing;
    } catch (e) {
      debugPrint('[backup] create failed: ${e.runtimeType}');
    }
  }
  if (!context.mounted) return made;
  if (made == 0) {
    _snack(context, l.ltBackupFailed);
    return 0;
  }
  _snack(
    context,
    [
      l.ltSongsExportedPicked(made),
      if (made < songs.length) l.ltBackupFailed,
      if (missing > 0) l.ltBackupMissingTakes(missing),
    ].join('\n'),
    action: SnackBarAction(
      label: l.ltBackupShowFiles,
      onPressed: () => showExportLibrary(context),
    ),
  );
  return made;
}

enum BackupPickerPlatform { android, ios, desktop }

BackupPickerPlatform get _pickerPlatform =>
    !kIsWeb && Platform.isAndroid
        ? BackupPickerPlatform.android
        : !kIsWeb && Platform.isIOS
        ? BackupPickerPlatform.ios
        : BackupPickerPlatform.desktop;

/// The picker filter for `.humtrack` per platform (Codex review B5). Mobile
/// systems don't know the extension, so they offer any file and the content
/// decides (decodeProjectBackup): Android needs a MIME filter (`*/*`; a
/// UTI-only group is rejected by file_selector_android before the picker
/// opens), iOS a UTI (`public.data`). Desktop pickers filter by extension.
@visibleForTesting
List<XTypeGroup> backupTypeGroups(BackupPickerPlatform platform) =>
    switch (platform) {
      BackupPickerPlatform.android => const [
        XTypeGroup(label: 'HumTrack', mimeTypes: ['*/*']),
      ],
      BackupPickerPlatform.ios => const [
        XTypeGroup(label: 'HumTrack', uniformTypeIdentifiers: ['public.data']),
      ],
      BackupPickerPlatform.desktop => const [
        XTypeGroup(label: 'HumTrack', extensions: [kBackupExtension]),
      ],
    };

/// Pick a `.humtrack` file; null when cancelled.
Future<({String name, Uint8List bytes})?> _pickBackup() async {
  final file = await openFile(
    acceptedTypeGroups: backupTypeGroups(_pickerPlatform),
  );
  if (file == null) return null;
  if (await file.length() > kBackupMaxBytes) {
    throw const ProjectBackupException(BackupProblem.tooLarge);
  }
  return (name: file.name, bytes: await file.readAsBytes());
}

/// "Open backup" (song list header, Settings): a backup becomes a new song,
/// so it passes the same free-quota gate as "New song" first.
Future<Song?> openBackupAsNewSong(BuildContext context) async {
  final store = context.read<LoopStore>();
  if (atFreeQuota(store)) {
    await showPaywallSheet(context, trigger: PaywallTrigger.songQuota);
    if (!context.mounted || !store.proActive) return null;
  }
  return importBackup(context);
}

/// Open a `.humtrack` and add it as a new song. Returns it, or null when
/// cancelled / refused (the reason is shown; the library is untouched).
Future<Song?> importBackup(BuildContext context) async {
  final l = L10n.of(context);
  final store = context.read<LoopStore>();
  try {
    final picked = await _pickBackup();
    if (picked == null || !context.mounted) return null;
    final res = await importProjectBackup(store, picked.bytes);
    if (context.mounted) {
      _snack(
        context,
        [
          l.ltBackupImported(res.song.title),
          // takes already gone on the source device stay silent here (B1)
          if (res.missing > 0) l.ltBackupImportedMissing(res.missing),
        ].join('\n'),
      );
    }
    return res.song;
  } on ProjectBackupException catch (e) {
    debugPrint('[backup] import refused: $e');
    if (context.mounted) {
      _snack(context, switch (e.problem) {
        BackupProblem.notBackup => l.ltBackupNotBackup,
        BackupProblem.newerVersion => l.ltBackupNewer,
        BackupProblem.unsafeEntry => l.ltBackupUnsafe,
        BackupProblem.tooLarge => l.ltBackupTooLarge,
        BackupProblem.missingAudio => l.ltBackupMissingAudio,
        BackupProblem.damaged => l.ltBackupDamaged,
      });
    }
  } on NewerSongsSchemaException {
    if (context.mounted) _snack(context, l.ltLibraryNewer);
  } catch (e) {
    debugPrint('[backup] import failed: ${e.runtimeType}');
    if (context.mounted) _snack(context, l.ltBackupImportFailed);
  }
  return null;
}
