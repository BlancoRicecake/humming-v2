// ui-012 (docs/specs/ui/ui-012-desktop-export.md): the desktop export panel.
// Pick the range and one of three formats, press "Export", choose where in
// the Windows save window; the file is made right there (no in-app "exported
// files", no share sheet). While it is made the button's place shows the
// progress and "Cancel". The phone's window is phone_export_sheet.dart
// (ui-025 B): the same making, the same free export, its own layout.
import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../services/free_export.dart';
import '../../../services/iap_types.dart' show usesWebCheckout;
import '../../../services/product_analytics.dart';
import '../../models/loop_models.dart';
import '../../music/export_job.dart';
import '../../music/groove.dart';
import '../../music/guitar_articulation.dart';
import '../../music/midi_export.dart';
import '../../music/mp3_encoder.dart';
import '../../music/my_sound_export.dart';
import '../../music/pad_sounds.dart';
import '../../music/song_util.dart';
import '../../music/theory.dart';
import '../../music/wav_export.dart';
import '../../state/loop_prefs.dart';
import '../../state/loop_store.dart';
import '../../state/my_sound_library.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import 'account_sheet.dart';
import 'paywall_sheet.dart';
import '../../../services/observability_service.dart';

enum ExportFormat { audio, midi, stems }

enum ExportAudioType { wav, mp3 }

/// The song as the editor has it right now (what [showExportDrawer] takes).
class ExportSong {
  const ExportSong({
    required this.title,
    required this.songId,
    required this.sections,
    required this.activeSection,
    required this.bpm,
    this.swing = 0,
    this.vol = const {},
    this.pan = const {},
    this.melodyProgram = 0,
    this.bassProgram = 33,
    this.melodyDecProgram = 48,
    this.drumProgram = 0,
    this.extras = const [],
    this.instruments = const {},
    this.trackNames = const {},
    this.songVocalPath,
    this.variationSeed,
    this.groove,
    this.articulations,
  });
  final String title;

  /// File-name fallback when the title sanitises to nothing.
  final String songId;
  final List<Section> sections;

  /// The section the editor shows: what "this section only" exports.
  final int activeSection;
  final int bpm;
  final double swing;
  final Map<String, double> vol, pan;
  final int melodyProgram, bassProgram, melodyDecProgram, drumProgram;
  final List<TrackRef> extras;
  final Map<String, int> instruments;

  /// Track id → the name on screen (the stems' file names).
  final Map<String, String> trackNames;
  final String? songVocalPath;
  final int? variationSeed;
  final GrooveContext? groove;
  final ArticulationPlan? articulations;
}

/// One export the user asked for.
class ExportRequest {
  const ExportRequest({
    required this.song,
    required this.sectionOnly,
    required this.format,
    required this.audioType,
    required this.target,
  });
  final ExportSong song;
  final bool sectionOnly;
  final ExportFormat format;
  final ExportAudioType audioType;

  /// The file to write (audio, MIDI) or the folder to write into (stems).
  final String target;

  List<Section> get sections =>
      sectionOnly ? [song.sections[song.activeSection]] : song.sections;

  /// The song title, plus the section's name for "this section only".
  String get title =>
      sectionOnly ? '${song.title} - ${song.sections[song.activeSection].name}' : song.title;
}

class ExportResult {
  const ExportResult({required this.files, this.skippedVocals = 0});
  final List<File> files;
  final int skippedVocals;
}

/// Nothing to write (stems of a song without a sounding track).
class ExportNothing implements Exception {
  const ExportNothing();
}

/// What the drawer hands back when an export finished.
class ExportOutcome {
  const ExportOutcome(this.request, this.result);
  final ExportRequest request;
  final ExportResult result;
}

/// The windows the export opens outside the app. Tests and the QA app put
/// their own in (no OS window is opened there).
class ExportHost {
  /// A save window for one file: the full path, or null when cancelled.
  static Future<String?> Function({
    required String suggestedName,
    required String typeLabel,
    required String extension,
    String? initialDirectory,
  })
  pickFile = _pickFile;

  /// A window that picks a folder: its path, or null when cancelled.
  static Future<String?> Function({String? initialDirectory}) pickFolder = _pickFolder;

  /// Show [path] in the file manager: the file selected, or the folder open.
  static Future<void> Function(String path, {required bool isFolder}) reveal = _reveal;

  @visibleForTesting
  static void reset() {
    pickFile = _pickFile;
    pickFolder = _pickFolder;
    reveal = _reveal;
  }

  static String? _existing(String? folder) =>
      folder != null && folder.isNotEmpty && Directory(folder).existsSync() ? folder : null;

  static Future<String?> _pickFile({
    required String suggestedName,
    required String typeLabel,
    required String extension,
    String? initialDirectory,
  }) async {
    final location = await getSaveLocation(
      acceptedTypeGroups: [
        XTypeGroup(label: typeLabel, extensions: [extension]),
      ],
      suggestedName: '$suggestedName.$extension',
      initialDirectory: _existing(initialDirectory),
    );
    if (location == null) return null;
    final path = location.path;
    return path.toLowerCase().endsWith('.$extension') ? path : '$path.$extension';
  }

  static Future<String?> _pickFolder({String? initialDirectory}) =>
      getDirectoryPath(initialDirectory: _existing(initialDirectory));

  static Future<void> _reveal(String path, {required bool isFolder}) async {
    try {
      if (!kIsWeb && Platform.isWindows) {
        final native = path.replaceAll('/', r'\');
        await Process.start('explorer.exe', isFolder ? [native] : ['/select,', native]);
        return;
      }
      await launchUrl(Uri.directory(isFolder ? path : File(path).parent.path));
    } catch (e) {
      debugPrint('[export] open folder failed: ${e.runtimeType}');
    }
  }
}

/// Make the files of [request]. [job] carries the progress, the step's name
/// and the cancel; whatever it wrote is in `job.written` until it is done.
typedef ExportMaker = Future<ExportResult> Function(ExportRequest request, ExportJob job);

/// The real one: the same render and MIDI as the phone export, written where
/// the user chose.
Future<ExportResult> makeExport(ExportRequest r, ExportJob job) async {
  final s = r.song;
  switch (r.format) {
    case ExportFormat.midi:
      job.step.value = 'midi';
      // ui-010 D-3: the recorded sounds the song hits go out as a kit .sf2
      // beside the .mid, and their hits on a channel of their own
      final padKinds = [
        for (final kind in mySoundKindsOf(r.sections))
          if (MySoundLibrary.instance.hasFile(mySoundIdOf(kind))) kind,
      ];
      final padKeys =
          companionPadChannel(s.extras) == null ? const <String, int>{} : exportPadKeys(padKinds);
      final kit =
          padKeys.isEmpty
              ? null
              : buildExportKit(padKeys, nameOf: (kind) => PadSoundNames.of(kind) ?? kind);
      final bytes = buildMidiSongBytes(
        r.sections,
        s.bpm,
        melodyProgram: s.melodyProgram,
        bassProgram: s.bassProgram,
        melodyDecProgram: s.melodyDecProgram,
        drumProgram: s.drumProgram,
        extras: s.extras,
        instruments: s.instruments,
        variationSeed: s.variationSeed,
        groove: s.groove,
        pan: s.pan,
        articulations: s.articulations,
        padKeys: kit == null ? const {} : padKeys,
      );
      job.report(.5);
      final midi = await _writeOver(r.target, bytes, job);
      if (kit == null) return ExportResult(files: [midi]);
      final sf2 = await _writeOver('${_withoutExtension(r.target)}.sf2', kit, job);
      return ExportResult(files: [midi, sf2]);
    case ExportFormat.audio:
      final mp3 = r.audioType == ExportAudioType.mp3;
      job.step.value = 'audio';
      job.span(0, mp3 ? .8 : .96);
      final res = await renderWavSong(
        r.sections,
        s.bpm,
        s.swing,
        s.vol,
        melodyProgram: s.melodyProgram,
        bassProgram: s.bassProgram,
        melodyDecProgram: s.melodyDecProgram,
        drumProgram: s.drumProgram,
        extras: s.extras,
        instruments: s.instruments,
        songVocalPath: s.songVocalPath,
        variationSeed: s.variationSeed,
        groove: s.groove,
        pan: s.pan,
        articulations: s.articulations,
        job: job,
      );
      job.check();
      if (!mp3) {
        job.span(0, 1);
        final file = await _writeOver(r.target, res.wav, job);
        return ExportResult(files: [file], skippedVocals: res.skippedVocals);
      }
      job.step.value = 'mp3';
      job.span(.8, 1);
      final temp = await Directory.systemTemp.createTemp('humtrack_export_');
      try {
        final wav = File('${temp.path}${Platform.pathSeparator}mix.wav');
        await wav.writeAsBytes(res.wav, flush: true);
        // the encoder's own file ends in .mp3 (the container is picked by it)
        final part = File('${_withoutExtension(r.target)}.part.mp3');
        job.written.add(part);
        await Mp3Encoder.encodeFile(wav.path, part.path, job: job);
        job.check();
        await _replace(part, r.target);
        job.written.remove(part);
        return ExportResult(files: [File(r.target)], skippedVocals: res.skippedVocals);
      } finally {
        try {
          await temp.delete(recursive: true);
        } catch (_) {}
      }
    case ExportFormat.stems:
      job.step.value = 'stems';
      var skipped = 0;
      final files = await exportStems(
        r.sections,
        s.bpm,
        s.swing,
        s.vol,
        r.title,
        melodyProgram: s.melodyProgram,
        bassProgram: s.bassProgram,
        melodyDecProgram: s.melodyDecProgram,
        drumProgram: s.drumProgram,
        extras: s.extras,
        instruments: s.instruments,
        songVocalPath: s.songVocalPath,
        fallbackName: s.songId,
        variationSeed: s.variationSeed,
        groove: s.groove,
        pan: s.pan,
        articulations: s.articulations,
        onVocalsSkipped: (n) => skipped = n,
        folder: Directory(r.target),
        labels: s.trackNames,
        exportJob: job,
      );
      if (files.isEmpty) throw const ExportNothing();
      job.written.clear();
      job.report(1);
      return ExportResult(files: files, skippedVocals: skipped);
  }
}

/// Write [bytes] next to [target] and move them over it only when complete:
/// a file that was there stays whole until then.
Future<File> _writeOver(String target, List<int> bytes, ExportJob job) async {
  final part = File('$target.part');
  job.written.add(part);
  await part.writeAsBytes(bytes, flush: true);
  job.check();
  await _replace(part, target);
  job.written.remove(part);
  job.report(1);
  return File(target);
}

/// The last part of [path] (either slash).
String _baseName(String path) => path.substring(path.lastIndexOf(RegExp(r'[\\/]')) + 1);

/// [path] without its `.ext` (only the file name's own dot counts).
String _withoutExtension(String path) {
  final name = _baseName(path);
  final dot = name.lastIndexOf('.');
  return dot <= 0 ? path : path.substring(0, path.length - (name.length - dot));
}

Future<void> _replace(File part, String target) async {
  // Windows may refuse the move for a moment while an indexer or antivirus
  // has the fresh file open: try again briefly
  for (var attempt = 0; ; attempt++) {
    try {
      await part.rename(target);
      return;
    } on FileSystemException {
      if (attempt >= 8) rethrow;
      await Future<void>.delayed(Duration(milliseconds: 40 * (attempt + 1)));
    }
  }
}

/// Open the panel. An export that finished closes it and shows "Exported ·
/// name" with "Open folder" at the bottom of the screen.
Future<void> showDesktopExportDrawer(BuildContext context, ExportSong song) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l = L10n.of(context);
  final outcome = await showGeneralDialog<ExportOutcome>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'export',
    barrierColor: Colors.black.withValues(alpha: 0.6),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder:
        (_, __, ___) => Align(alignment: Alignment.centerRight, child: DesktopExportDrawer(song: song)),
    transitionBuilder:
        (_, anim, __, child) => SlideTransition(
          position: Tween(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
          child: child,
        ),
  );
  if (outcome == null || messenger == null) return;
  final files = outcome.result.files;
  final stems = outcome.request.format == ExportFormat.stems;
  final text = [
    stems
        ? l.exportDoneStems(files.length)
        : l.exportDone([for (final f in files) _baseName(f.path)].join(', ')),
    if (outcome.result.skippedVocals > 0) l.ltExportVocalSkipped(outcome.result.skippedVocals),
  ].join('\n');
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const ValueKey('export-done'),
        content: Text(text),
        duration: const Duration(seconds: 8),
        action: SnackBarAction(
          label: l.exportOpenFolder,
          onPressed:
              () =>
                  stems
                      ? ExportHost.reveal(outcome.request.target, isFolder: true)
                      : ExportHost.reveal(files.first.path, isFolder: false),
        ),
      ),
    );
}

class DesktopExportDrawer extends StatefulWidget {
  const DesktopExportDrawer({super.key, required this.song});
  final ExportSong song;

  /// Tests / QA: what makes the files (the real one renders through the
  /// sound font).
  @visibleForTesting
  static ExportMaker? debugMaker;

  /// Tests / QA: what the button opens for a free user (the real one is the
  /// subscription window).
  @visibleForTesting
  static Future<void> Function(BuildContext context)? debugPaywall;

  /// Tests / QA: what "sign in to export once for free" opens (the real one
  /// is the account window's sign-in).
  @visibleForTesting
  static Future<void> Function(BuildContext context)? debugSignIn;

  @override
  State<DesktopExportDrawer> createState() => _DesktopExportDrawerState();
}

class _DesktopExportDrawerState extends State<DesktopExportDrawer> {
  late ExportFormat _format = switch (LoopPrefs.instance.exportFormat) {
    'midi' => ExportFormat.midi,
    'stems' => ExportFormat.stems,
    _ => ExportFormat.audio,
  };
  late ExportAudioType _audioType =
      LoopPrefs.instance.exportAudioType == 'mp3' && Mp3Encoder.supported
          ? ExportAudioType.mp3
          : ExportAudioType.wav;

  /// "This section only". Every time the panel opens it is the whole song.
  bool _sectionOnly = false;
  ExportJob? _job;
  String? _error;

  /// biz-001 C: the free account's one free export (Windows; null = not
  /// known yet, or does not apply). The server is asked when the panel
  /// opens and whenever the account signs in or out or becomes Pro.
  final bool _freeOn = usesWebCheckout(defaultTargetPlatform);
  FreeExportState? _free;
  LoopStore? _store;
  (bool, bool)? _accountSeen;

  ExportSong get _song => widget.song;
  bool get _busy => _job != null;

  @override
  void initState() {
    super.initState();
    if (!_freeOn) return;
    final store = _store = context.read<LoopStore>();
    _accountSeen = (store.isSignedIn, store.proActive);
    store.addListener(_accountChanged);
    if (!store.proActive) {
      _free = FreeExport.instance.known;
      unawaited(_checkFree());
    }
  }

  void _accountChanged() {
    final store = _store;
    if (store == null) return;
    final now = (store.isSignedIn, store.proActive);
    if (now == _accountSeen) return;
    _accountSeen = now;
    unawaited(_checkFree());
  }

  Future<void> _checkFree() async {
    final store = _store;
    if (store == null || !mounted) return;
    final state = store.proActive ? null : await FreeExport.instance.check();
    if (!mounted || state == _free) return;
    setState(() => _free = state);
  }

  Future<void> _signInForFree() async {
    if (_busy) return;
    final signIn = DesktopExportDrawer.debugSignIn;
    // signing in changes the store: [_accountChanged] asks the server then
    await (signIn != null ? signIn(context) : showAccountSheet(context, forFreeExport: true));
  }

  @override
  void dispose() {
    _store?.removeListener(_accountChanged);
    // closed some other way while making: stop and leave nothing behind
    final job = _job;
    if (job != null) {
      job.cancel();
      unawaited(job.discard());
    }
    super.dispose();
  }

  void _pickFormat(ExportFormat format) {
    if (_busy || format == _format) return;
    setState(() {
      _format = format;
      _error = null;
    });
    LoopPrefs.instance.setExportChoice(format: format.name);
  }

  void _pickAudioType(ExportAudioType type) {
    if (_busy || type == _audioType) return;
    setState(() {
      _audioType = type;
      _error = null;
    });
    LoopPrefs.instance.setExportChoice(audioType: type.name);
  }

  Future<void> _go() async {
    if (_busy) return;
    final l = L10n.of(context);
    final store = context.read<LoopStore>();
    // biz-001 C: a free account that still has its one free export goes on
    // without the subscription window
    final free = !store.proActive && _free == FreeExportState.available;
    if (!store.proActive && !free) {
      final paywall = DesktopExportDrawer.debugPaywall;
      await (paywall != null
          ? paywall(context)
          : showPaywallSheet(context, trigger: PaywallTrigger.export));
      // not subscribed: stay on the panel with everything as it was
      if (!mounted || !store.proActive) return;
    }
    setState(() => _error = null);
    final title =
        _sectionOnly
            ? '${_song.title} - ${_song.sections[_song.activeSection].name}'
            : _song.title;
    final folder = LoopPrefs.instance.exportFolder;
    final String? target;
    if (_format == ExportFormat.stems) {
      target = await ExportHost.pickFolder(initialDirectory: folder);
    } else {
      final (label, extension) = switch ((_format, _audioType)) {
        (ExportFormat.midi, _) => (l.exportMidiType, 'mid'),
        (_, ExportAudioType.mp3) => (l.exportMp3Type, 'mp3'),
        _ => (l.exportWavType, 'wav'),
      };
      target = await ExportHost.pickFile(
        suggestedName: exportFileName(title, fallback: _song.songId),
        typeLabel: label,
        extension: extension,
        initialDirectory: folder,
      );
    }
    // cancelled in the save window: back on the panel, nothing made
    if (target == null || !mounted) return;
    unawaited(
      LoopPrefs.instance.setExportChoice(
        folder: _format == ExportFormat.stems ? target : File(target).parent.path,
      ),
    );
    final request = ExportRequest(
      song: _song,
      sectionOnly: _sectionOnly,
      format: _format,
      audioType: _audioType,
      target: target,
    );
    final job = ExportJob();
    setState(() => _job = job);
    final type = switch ((_format, _audioType)) {
      (ExportFormat.midi, _) => 'midi',
      (ExportFormat.stems, _) => 'stems',
      (_, ExportAudioType.mp3) => 'mp3',
      _ => 'wav',
    };
    try {
      final result = await (DesktopExportDrawer.debugMaker ?? makeExport)(request, job);
      job.check();
      // the file is made: only now the free export counts as used (a
      // subscription that began meanwhile leaves it untouched)
      if (free && !store.proActive) FreeExport.instance.markUsed(type);
      ProductAnalytics.instance.track(
        switch (_format) {
          ExportFormat.midi => ProductEvent.exportMidi,
          ExportFormat.stems => ProductEvent.exportStems,
          ExportFormat.audio => ProductEvent.exportWav,
        },
        properties: {
          'feature': 'export',
          'export_type': type,
          'scope': _sectionOnly ? 'section' : 'song',
        },
      );
      if (!mounted) return;
      _job = null;
      job.dispose();
      Navigator.of(context).pop(ExportOutcome(request, result));
    } on ExportCancelled {
      await job.discard();
      if (mounted) setState(() => _job = null);
      job.dispose();
    } catch (e, st) {
      debugPrint('[export] $type failed: $e\n$st');
      // ops-001 ("nothing to export" is the song's state, not a failure)
      ObservabilityService.instance.report('export', e, st, hint: type, send: e is! ExportNothing);
      await job.discard();
      ProductAnalytics.instance.track(
        ProductEvent.exportFailed,
        properties: {'feature': 'export', 'export_type': type, 'error_code': 'render'},
      );
      if (mounted) {
        setState(() {
          _job = null;
          _error = switch (e) {
            ExportNothing() => l.exportFailedNothing,
            Mp3Exception(problem: Mp3Problem.failed) => l.ltExportFailed,
            Mp3Exception() => l.exportFailedMp3,
            FileSystemException() => l.exportFailedWrite,
            _ => l.ltExportFailed,
          };
        });
      }
      job.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final pro = context.watch<LoopStore>().proActive;
    final free = pro ? null : _free;
    final sections = _song.sections;
    final totalBars = sections.fold<int>(0, (a, s) => a + s.bars * s.repeats);
    final active = sections[_song.activeSection.clamp(0, sections.length - 1)];
    final artNote = _format == ExportFormat.midi && (_song.articulations?.hasArticulations ?? false);
    return PopScope(
      // while a file is being made the way out is "Cancel"
      canPop: !_busy,
      child: Material(
        color: Colors.transparent,
        child: Container(
          key: const ValueKey('export-drawer'),
          width: 430,
          height: double.infinity,
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          decoration: const BoxDecoration(
            color: LT.surface,
            border: Border(left: BorderSide(color: LT.border)),
          ),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.ltExportTitle(_song.title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LTType.inter(size: 19, weight: FontWeight.w800, color: LT.t1),
                      ),
                    ),
                    IconBtn(
                      key: const ValueKey('export-close'),
                      icon: LtIcons.close,
                      tooltip: l.close,
                      onTap: _busy ? null : () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  l.ltExportMeta(sections.length, totalBars, _song.bpm),
                  style: LTType.mono(size: 11, color: LT.t3),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (sections.length > 1) ...[
                          Row(
                            children: [
                              Text(
                                l.exportScope,
                                style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t1),
                              ),
                              const SizedBox(width: 14),
                              Flexible(
                                child: ExportSegments(
                                  keys: const ['export-scope-song', 'export-scope-section'],
                                  labels: [l.exportScopeSong, l.exportScopeSection(active.name)],
                                  index: _sectionOnly ? 1 : 0,
                                  onPick:
                                      _busy
                                          ? null
                                          : (i) => setState(() {
                                            _sectionOnly = i == 1;
                                            _error = null;
                                          }),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                        ],
                        ExportFormatCard(
                          id: 'audio',
                          icon: LtIcons.graphicEq,
                          title: l.exportAudio,
                          description: l.exportAudioDesc,
                          selected: _format == ExportFormat.audio,
                          onTap: _busy ? null : () => _pickFormat(ExportFormat.audio),
                          child:
                              _format != ExportFormat.audio || !Mp3Encoder.supported
                                  ? null
                                  : Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      ExportSegments(
                                        keys: const ['export-audio-wav', 'export-audio-mp3'],
                                        labels: const ['WAV', 'MP3'],
                                        mono: true,
                                        index: _audioType == ExportAudioType.mp3 ? 1 : 0,
                                        onPick:
                                            _busy
                                                ? null
                                                : (i) => _pickAudioType(
                                                  i == 1 ? ExportAudioType.mp3 : ExportAudioType.wav,
                                                ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        _audioType == ExportAudioType.mp3
                                            ? l.exportMp3Hint
                                            : l.exportWavHint,
                                        key: const ValueKey('export-audio-hint'),
                                        style: LTType.inter(size: 11.5, color: LT.t2),
                                      ),
                                    ],
                                  ),
                        ),
                        const SizedBox(height: 12),
                        ExportFormatCard(
                          id: 'midi',
                          icon: LtIcons.piano,
                          title: l.exportMidi,
                          description: l.exportMidiDesc,
                          selected: _format == ExportFormat.midi,
                          onTap: _busy ? null : () => _pickFormat(ExportFormat.midi),
                        ),
                        // gt-003: the .mid keeps sounding pitch and length only
                        if (artNote)
                          Padding(
                            key: const ValueKey('export-midi-articulation-note'),
                            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                            child: Text(
                              L10n.of(context).exportMidiTechniqueNote,
                              style: LTType.inter(size: 11, color: LT.t2),
                            ),
                          ),
                        const SizedBox(height: 12),
                        ExportFormatCard(
                          id: 'stems',
                          icon: LtIcons.layers,
                          title: l.exportStems,
                          description: l.exportStemsDesc,
                          selected: _format == ExportFormat.stems,
                          onTap: _busy ? null : () => _pickFormat(ExportFormat.stems),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
                if (_error != null && !_busy)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        key: const ValueKey('export-error'),
                        style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.danger),
                      ),
                    ),
                  ),
                if (_busy)
                  ExportProgress(job: _job!, onCancel: () => _job?.cancel())
                else ...[
                  ExportGoButton(
                    label: _error == null ? l.exportGo : l.exportRetry,
                    pro: !pro && free != FreeExportState.available,
                    onTap: _go,
                  ),
                  if (!pro)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: switch (free) {
                        FreeExportState.available => Text(
                          l.exportFreeOnce,
                          key: const ValueKey('export-free-note'),
                          textAlign: TextAlign.center,
                          style: LTType.inter(size: 11.5, weight: FontWeight.w700, color: LT.t1),
                        ),
                        FreeExportState.used => Text(
                          l.exportFreeUsed,
                          key: const ValueKey('export-free-used'),
                          textAlign: TextAlign.center,
                          style: LTType.inter(size: 11.5, color: LT.t2),
                        ),
                        FreeExportState.signedOut => Center(
                          child: Semantics(
                            button: true,
                            child: MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                key: const ValueKey('export-free-sign-in'),
                                behavior: HitTestBehavior.opaque,
                                onTap: _signInForFree,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  child: Text(
                                    l.exportFreeSignIn,
                                    textAlign: TextAlign.center,
                                    style: LTType.inter(
                                      size: 11.5,
                                      weight: FontWeight.w700,
                                      color: LT.t1,
                                    ).copyWith(
                                      decoration: TextDecoration.underline,
                                      decorationColor: LT.t3,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        _ => Text(
                          l.exportProOnly,
                          key: const ValueKey('export-pro-note'),
                          textAlign: TextAlign.center,
                          style: LTType.inter(size: 11.5, color: LT.t2),
                        ),
                      },
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A two-way switch in a pill: the picked side is lime.
class ExportSegments extends StatelessWidget {
  const ExportSegments({
    super.key,
    required this.keys,
    required this.labels,
    required this.index,
    required this.onPick,
    this.mono = false,
  });
  final List<String> keys, labels;
  final int index;
  final ValueChanged<int>? onPick;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: LT.bg,
        borderRadius: BorderRadius.circular(LTRadius.pill),
        border: Border.all(color: LT.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            Flexible(
              child: Semantics(
                button: true,
                selected: i == index,
                child: MouseRegion(
                  cursor: onPick == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
                  child: GestureDetector(
                    key: ValueKey(keys[i]),
                    behavior: HitTestBehavior.opaque,
                    onTap: onPick == null ? null : () => onPick!(i),
                    child: AnimatedContainer(
                      duration: LTMotion.state,
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: i == index ? LT.lime : Colors.transparent,
                        borderRadius: BorderRadius.circular(LTRadius.pill),
                      ),
                      // as wide as its words (not the whole row)
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              mono
                                  ? LTType.mono(
                                    size: 11.5,
                                    weight: FontWeight.w700,
                                    color: i == index ? LT.bg : LT.t2,
                                  )
                                  : LTType.inter(
                                    size: 12,
                                    weight: FontWeight.w700,
                                    color: i == index ? LT.bg : LT.t2,
                                  ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One of the three formats: a radio mark, the name, what it is for.
class ExportFormatCard extends StatelessWidget {
  const ExportFormatCard({
    super.key,
    required this.id,
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
    this.child,
    this.dense = false,
  });
  final String id;
  final IconData icon;
  final String title, description;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? child;

  /// ui-025 B (the phone's export window): three cards in a 390 px high
  /// screen.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? LT.lime : LT.t1;
    return Semantics(
      button: true,
      selected: selected,
      child: MouseRegion(
        cursor: onTap == null ? SystemMouseCursors.basic : SystemMouseCursors.click,
        child: GestureDetector(
          key: ValueKey('export-format-$id'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: LTMotion.state,
            padding: dense ? const EdgeInsets.fromLTRB(12, 9, 12, 9) : const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              color: selected ? LT.lime.withValues(alpha: .06) : LT.surface2.withValues(alpha: .5),
              borderRadius: BorderRadius.circular(LTRadius.card),
              border: Border.all(color: selected ? LT.lime : LT.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  key: ValueKey('export-format-$id-mark'),
                  width: 18,
                  height: 18,
                  margin: const EdgeInsets.only(top: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: selected ? LT.lime : LT.t3, width: 2),
                  ),
                  child:
                      selected
                          ? Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(color: LT.lime, shape: BoxShape.circle),
                          )
                          : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Ms(icon, size: 20, color: selected ? LT.lime : LT.t2),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              title,
                              style: LTType.inter(size: 15, weight: FontWeight.w800, color: ink),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: dense ? 2 : 4),
                      Text(
                        description,
                        style: LTType.inter(size: dense ? 11.5 : 12, color: LT.t2, height: dense ? 1.35 : 1.5),
                      ),
                      if (child != null) ...[const SizedBox(height: 12), child!],
                    ],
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

class ExportGoButton extends StatelessWidget {
  const ExportGoButton({super.key, required this.label, required this.pro, required this.onTap});
  final String label;

  /// Free user: the button carries a PRO mark (pressing opens the paywall).
  final bool pro;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: const ValueKey('export-go'),
          onTap: onTap,
          child: Container(
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: LT.lime,
              borderRadius: BorderRadius.circular(LTRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Ms(LtIcons.download, size: 20, color: LT.bg),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.bg),
                  ),
                ),
                if (pro) ...[
                  const SizedBox(width: 8),
                  Container(
                    key: const ValueKey('export-go-pro'),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: LT.bg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'PRO',
                      style: LTType.inter(
                        size: 10,
                        weight: FontWeight.w900,
                        color: LT.lime,
                        letterSpacing: .6,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// In the button's place while a file is made: what is being made, how far,
/// and "Cancel".
class ExportProgress extends StatelessWidget {
  const ExportProgress({super.key, required this.job, required this.onCancel, this.touch = false});
  final ExportJob job;
  final VoidCallback onCancel;

  /// ui-025 B (the phone): "Cancel" takes a 44 px press.
  final bool touch;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([job.progress, job.step]),
      builder: (context, _) {
        final value = job.progress.value.clamp(0.0, 1.0);
        final label = switch (job.step.value) {
          'mp3' => l.exportMakingMp3,
          'midi' => l.exportMakingMidi,
          'stems' => l.exportMakingStems,
          _ => l.exportMakingAudio,
        };
        return Column(
          key: const ValueKey('export-busy'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      label,
                      key: const ValueKey('export-busy-label'),
                      style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1),
                    ),
                  ),
                ),
                Text(
                  '${(value * 100).round()}%',
                  key: const ValueKey('export-percent'),
                  style: LTType.mono(size: 12, color: LT.t2),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(LTRadius.pill),
              child: LinearProgressIndicator(
                value: value,
                minHeight: 6,
                backgroundColor: LT.surface3,
                color: LT.lime,
              ),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey('export-cancel'),
                onPressed: onCancel,
                style: TextButton.styleFrom(
                  foregroundColor: LT.t1,
                  backgroundColor: LT.surface2,
                  minimumSize: Size(0, touch ? 44 : 40),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(LTRadius.control),
                    side: const BorderSide(color: LT.border),
                  ),
                ),
                child: Text(
                  l.exportCancel,
                  style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
