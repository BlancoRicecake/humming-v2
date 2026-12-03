// ui-025 B (PWO-06, docs/specs/ui/ui-025-phone-sheets.md): the phone's
// export window. Everyone gets it (a free user meets the subscription
// window only on its button). Left: the three formats. Right: the range and
// the button; while a file is made the progress and "Cancel"; afterwards
// "Your file is ready" with "Share or save" and, for audio, "Listen".
//
// The making, the free account's one free export and the words are the
// desktop panel's (desktop_export_drawer.dart, services/free_export.dart).
// What differs: the files go to the app's "exported files" folder and leave
// through the share sheet; there is no MP3 (the encoder is Windows-only).
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../services/free_export.dart';
import '../../../services/observability_service.dart';
import '../../../services/product_analytics.dart';
import '../../audio/loop_audio.dart';
import '../../music/export_job.dart';
import '../../music/song_util.dart';
import '../../state/loop_prefs.dart';
import '../../state/loop_store.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../phone_tool_row.dart';
import 'account_sheet.dart';
import 'desktop_export_drawer.dart';
import 'export_library_screen.dart';
import 'paywall_sheet.dart';
import 'phone_sheet.dart';

Future<void> showPhoneExportSheet(BuildContext context, ExportSong song) =>
    showPhoneSheet<void>(context, label: 'export', builder: (_) => PhoneExportSheet(song: song));

/// What the share sheet said (tests put their own in: no OS window there).
typedef PhoneExportShare = Future<ShareResultStatus> Function(List<XFile> files, String text, Rect? origin);

class PhoneExportSheet extends StatefulWidget {
  const PhoneExportSheet({super.key, required this.song});
  final ExportSong song;

  /// Tests / QA: the share sheet.
  @visibleForTesting
  static PhoneExportShare? debugShare;

  /// Tests / QA: where the files go (the real one is the app's "exported
  /// files" folder).
  @visibleForTesting
  static Future<Directory> Function()? debugFolder;

  /// Tests / QA: what makes the files (the real one renders through the
  /// sound font).
  @visibleForTesting
  static ExportMaker? debugMaker;

  /// Tests / QA: what the button opens for a free user (the real one is the
  /// subscription window).
  @visibleForTesting
  static Future<void> Function(BuildContext context)? debugPaywall;

  /// Tests / QA: what "sign in to export once for free" opens.
  @visibleForTesting
  static Future<void> Function(BuildContext context)? debugSignIn;

  @override
  State<PhoneExportSheet> createState() => _PhoneExportSheetState();
}

class _PhoneExportSheetState extends State<PhoneExportSheet> {
  late ExportFormat _format = switch (LoopPrefs.instance.exportFormat) {
    'midi' => ExportFormat.midi,
    'stems' => ExportFormat.stems,
    _ => ExportFormat.audio,
  };

  /// "This section only". Every time the window opens it is the whole song.
  bool _sectionOnly = false;
  ExportJob? _job;
  String? _error;

  /// The files just made (the right column shows them).
  ExportOutcome? _done;
  int _doneBytes = 0;

  /// This export was the account's free one.
  bool _freeSpent = false;

  /// What the share sheet said.
  String? _shareNote;
  bool _shareOk = true;
  bool _sharing = false;

  /// "Listen" is playing the file.
  bool _listening = false;
  Timer? _listenEnd;

  /// The free account's one free export (null = not known yet).
  FreeExportState? _free;
  late final LoopStore _store;
  (bool, bool)? _accountSeen;

  final _shareKey = GlobalKey();

  ExportSong get _song => widget.song;
  bool get _busy => _job != null;

  @override
  void initState() {
    super.initState();
    _store = context.read<LoopStore>();
    _accountSeen = (_store.isSignedIn, _store.proActive);
    _store.addListener(_accountChanged);
    if (!_store.proActive) {
      _free = FreeExport.instance.known;
      unawaited(_checkFree());
    }
  }

  void _accountChanged() {
    final now = (_store.isSignedIn, _store.proActive);
    if (now == _accountSeen) return;
    _accountSeen = now;
    unawaited(_checkFree());
  }

  Future<void> _checkFree() async {
    if (!mounted) return;
    final state = _store.proActive ? null : await FreeExport.instance.check();
    if (!mounted || state == _free) return;
    setState(() => _free = state);
  }

  Future<void> _signInForFree() async {
    if (_busy) return;
    final signIn = PhoneExportSheet.debugSignIn;
    // signing in changes the store: [_accountChanged] asks the server then
    await (signIn != null ? signIn(context) : showAccountSheet(context, forFreeExport: true));
  }

  @override
  void dispose() {
    _store.removeListener(_accountChanged);
    _listenEnd?.cancel();
    if (_listening) unawaited(LoopAudio.instance.stopVocal());
    // closed some other way while making: stop and leave nothing behind
    final job = _job;
    if (job != null) {
      job.cancel();
      unawaited(job.discard());
    }
    super.dispose();
  }

  void _pickFormat(ExportFormat format) {
    if (_busy) return;
    if (format == _format && _done == null) return;
    _stopListening();
    setState(() {
      _format = format;
      _error = null;
      _done = null;
      _shareNote = null;
    });
    LoopPrefs.instance.setExportChoice(format: format.name);
  }

  Future<void> _go() async {
    if (_busy) return;
    final l = L10n.of(context);
    final store = _store;
    // biz-001 C: a free account that still has its one free export goes on
    // without the subscription window
    final free = !store.proActive && _free == FreeExportState.available;
    if (!store.proActive && !free) {
      final paywall = PhoneExportSheet.debugPaywall;
      await (paywall != null ? paywall(context) : showPaywallSheet(context, trigger: PaywallTrigger.export));
      // not subscribed: stay on the window with everything as it was
      if (!mounted || !store.proActive) return;
    }
    final job = ExportJob();
    setState(() {
      _error = null;
      _job = job;
    });
    final format = _format;
    final type = switch (format) {
      ExportFormat.midi => 'midi',
      ExportFormat.stems => 'stems',
      ExportFormat.audio => 'wav',
    };
    // the name the export reserved in the folder (empty until the file is
    // moved over it)
    File? reserved;
    try {
      final title =
          _sectionOnly ? '${_song.title} - ${_song.sections[_song.activeSection].name}' : _song.title;
      final folder = await (PhoneExportSheet.debugFolder ?? exportsFolder)();
      final String target;
      if (format == ExportFormat.stems) {
        target = folder.path;
      } else {
        reserved = await uniqueExportFile(
          folder,
          exportFileName(title, fallback: _song.songId),
          format == ExportFormat.midi ? 'mid' : 'wav',
        );
        target = reserved.path;
      }
      job.check();
      final request = ExportRequest(
        song: _song,
        sectionOnly: _sectionOnly,
        format: format,
        audioType: ExportAudioType.wav,
        target: target,
      );
      final result = await (PhoneExportSheet.debugMaker ?? makeExport)(request, job);
      job.check();
      // the file is made: only now the free export counts as used (a
      // subscription that began meanwhile leaves it untouched)
      final spent = free && !store.proActive;
      if (spent) FreeExport.instance.markUsed(type);
      ProductAnalytics.instance.track(
        switch (format) {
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
      var bytes = 0;
      for (final f in result.files) {
        try {
          bytes += await f.length();
        } catch (_) {}
      }
      if (!mounted) {
        job.dispose();
        return;
      }
      setState(() {
        _job = null;
        _done = ExportOutcome(request, result);
        _doneBytes = bytes;
        _freeSpent = spent;
        _shareNote = null;
        if (spent) _free = FreeExportState.used;
      });
      job.dispose();
    } on ExportCancelled {
      await job.discard();
      await _drop(reserved);
      if (mounted) setState(() => _job = null);
      job.dispose();
    } catch (e, st) {
      debugPrint('[export] $type failed: $e\n$st');
      // ops-001 ("nothing to export" is the song's state, not a failure)
      ObservabilityService.instance.report('export', e, st, hint: type, send: e is! ExportNothing);
      await job.discard();
      await _drop(reserved);
      ProductAnalytics.instance.track(
        ProductEvent.exportFailed,
        properties: {'feature': 'export', 'export_type': type, 'error_code': 'render'},
      );
      if (mounted) {
        setState(() {
          _job = null;
          _error = switch (e) {
            ExportNothing() => l.exportFailedNothing,
            FileSystemException() => l.phoneExportFailedWrite,
            _ => l.ltExportFailed,
          };
        });
      }
      job.dispose();
    }
  }

  /// The reserved name of an export that made nothing.
  Future<void> _drop(File? reserved) async {
    if (reserved == null) return;
    try {
      if (await reserved.exists() && await reserved.length() == 0) await reserved.delete();
    } catch (_) {}
  }

  Future<void> _share() async {
    final done = _done;
    if (done == null || _sharing) return;
    final l = L10n.of(context);
    setState(() => _sharing = true);
    final files = [
      for (final f in done.result.files)
        XFile(
          f.path,
          mimeType: switch (f.path.toLowerCase()) {
            final p when p.endsWith('.mid') => 'audio/midi',
            final p when p.endsWith('.wav') => 'audio/wav',
            _ => 'application/octet-stream',
          },
        ),
    ];
    final text =
        done.request.format == ExportFormat.stems ? '${_song.title} stems' : _name(done.result.files.first);
    // (a tablet shows the share sheet as a popover anchored to a rect)
    final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
    try {
      final share = PhoneExportSheet.debugShare;
      final status =
          share != null
              ? await share(files, text, origin)
              : (await SharePlus.instance.share(
                ShareParams(files: files, text: text, sharePositionOrigin: origin),
              )).status;
      if (!mounted) return;
      setState(() {
        _sharing = false;
        _shareOk = true;
        _shareNote = switch (status) {
          ShareResultStatus.success => l.ltExportShared,
          ShareResultStatus.dismissed => l.ltExportShareCancelled,
          ShareResultStatus.unavailable => l.ltExportShareUnconfirmed,
        };
      });
    } catch (e) {
      debugPrint('[export] share failed: ${e.runtimeType}');
      if (!mounted) return;
      setState(() {
        _sharing = false;
        _shareOk = false;
        _shareNote = l.ltExportShareFailed;
      });
    }
  }

  Future<void> _listen() async {
    final done = _done;
    if (done == null) return;
    if (_listening) {
      _stopListening();
      return;
    }
    final file = done.result.files.first;
    setState(() => _listening = true);
    unawaited(LoopAudio.instance.playVocal(file.path, vol: 1));
    // the button goes back to "Listen" when the file has played through
    final length = await wavLength(file);
    if (!mounted || !_listening) return;
    _listenEnd?.cancel();
    // (a length that could not be told: the button stays "Stop")
    if (length > Duration.zero) {
      _listenEnd = Timer(length + const Duration(milliseconds: 300), _stopListening);
    }
  }

  void _stopListening() {
    _listenEnd?.cancel();
    _listenEnd = null;
    if (!_listening) return;
    unawaited(LoopAudio.instance.stopVocal());
    if (mounted) setState(() => _listening = false);
  }

  static String _name(File f) => f.path.substring(f.path.lastIndexOf(RegExp(r'[\\/]')) + 1);

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final pro = context.watch<LoopStore>().proActive;
    final free = pro ? null : _free;
    final sections = _song.sections;
    final totalBars = sections.fold<int>(0, (a, s) => a + s.bars * s.repeats);
    final active = sections[_song.activeSection.clamp(0, sections.length - 1)];
    final done = _done;
    final artNote = _format == ExportFormat.midi && (_song.articulations?.hasArticulations ?? false);
    Widget card(ExportFormat format, IconData icon, String title, String description) => Padding(
      padding: EdgeInsets.only(top: format == ExportFormat.audio ? 0 : 8),
      child: ExportFormatCard(
        id: format.name,
        icon: icon,
        title: title,
        description: description,
        selected: _format == format,
        dense: true,
        onTap: _busy ? null : () => _pickFormat(format),
      ),
    );
    return PopScope(
      // while a file is being made the way out is "Cancel"
      canPop: !_busy,
      child: PhoneSheet(
        key: const ValueKey('export-sheet'),
        title: l.ltExportTitle(_song.title),
        sub: l.ltExportMeta(sections.length, totalBars, _song.bpm),
        canClose: !_busy,
        actions: [
          PhoneSheetIcon(
            key: const ValueKey('export-files'),
            icon: Icons.folder_open,
            tooltip: l.ltFilesTitle,
            onTap: _busy ? null : () => showExportLibrary(context),
          ),
        ],
        left: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            card(ExportFormat.audio, LtIcons.graphicEq, l.exportAudio, l.exportAudioDesc),
            card(ExportFormat.midi, LtIcons.piano, l.exportMidi, l.exportMidiDesc),
            card(ExportFormat.stems, LtIcons.layers, l.exportStems, l.exportStemsDesc),
          ],
        ),
        right:
            done != null
                ? _result(l, done)
                : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (sections.length > 1) ...[
                      Text(
                        l.exportScope,
                        style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t2),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: PhoneSegments<bool>(
                          id: 'export-scope',
                          height: 44,
                          enabled: !_busy,
                          value: _sectionOnly,
                          options: [
                            PhoneSegment(false, 'song', label: l.exportScopeSong),
                            PhoneSegment(true, 'section', label: l.exportScopeSection(active.name)),
                          ],
                          onChanged:
                              (v) => setState(() {
                                _sectionOnly = v;
                                _error = null;
                              }),
                        ),
                      ),
                    ],
                    // gt-003: the .mid keeps sounding pitch and length only
                    if (artNote)
                      Padding(
                        key: const ValueKey('export-midi-articulation-note'),
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          l.exportMidiTechniqueNote,
                          style: LTType.inter(size: 11.5, color: LT.t2, height: 1.4),
                        ),
                      ),
                  ],
                ),
        rightFooter:
            done != null
                ? null
                : _busy
                ? ExportProgress(job: _job!, onCancel: () => _job?.cancel(), touch: true)
                : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            key: const ValueKey('export-error'),
                            style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.danger),
                          ),
                        ),
                      ),
                    if (!pro) _freeNote(l, free),
                    ExportGoButton(
                      label: _error == null ? l.exportGo : l.exportRetry,
                      pro: !pro && free != FreeExportState.available,
                      onTap: _go,
                    ),
                  ],
                ),
      ),
    );
  }

  /// What a free user reads above the button.
  Widget _freeNote(L10n l, FreeExportState? free) {
    Widget line(String key, String text, {bool strong = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        key: ValueKey(key),
        textAlign: TextAlign.center,
        style: LTType.inter(
          size: 12,
          weight: strong ? FontWeight.w700 : FontWeight.w500,
          color: strong ? LT.t1 : LT.t2,
        ),
      ),
    );
    return switch (free) {
      FreeExportState.available => line('export-free-note', l.exportFreeOnce, strong: true),
      FreeExportState.used => line('export-free-used', l.exportFreeUsed),
      FreeExportState.signedOut => Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('export-free-sign-in'),
          behavior: HitTestBehavior.opaque,
          onTap: _signInForFree,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            child: Text(
              l.exportFreeSignIn,
              textAlign: TextAlign.center,
              style: LTType.inter(
                size: 12,
                weight: FontWeight.w700,
                color: LT.t1,
              ).copyWith(decoration: TextDecoration.underline, decorationColor: LT.t3),
            ),
          ),
        ),
      ),
      _ => line('export-pro-note', l.exportProOnly),
    };
  }

  /// The right column after a file was made.
  Widget _result(L10n l, ExportOutcome done) {
    final files = done.result.files;
    final stems = done.request.format == ExportFormat.stems;
    final audio = done.request.format == ExportFormat.audio;
    final what = stems ? l.phoneExportStemsCount(files.length) : files.map(_name).join(', ');
    Widget button(
      String key,
      IconData icon,
      String label, {
      required VoidCallback? onTap,
      bool primary = false,
      Key? boxKey,
    }) => Semantics(
      button: true,
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          key: boxKey,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: primary ? LT.lime : LT.surface2,
            borderRadius: BorderRadius.circular(LTRadius.control),
            border: Border.all(color: primary ? LT.lime : LT.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Ms(icon, size: 18, color: primary ? LT.bg : LT.t1),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 13, weight: FontWeight.w800, color: primary ? LT.bg : LT.t1),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    Widget note(String key, String text, {Color color = LT.t2}) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        text,
        key: ValueKey(key),
        textAlign: TextAlign.center,
        style: LTType.inter(size: 11.5, color: color, height: 1.4),
      ),
    );
    return Padding(
      key: const ValueKey('export-ready'),
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          const Ms(LtIcons.checkCircle, size: 34, color: LT.lime),
          const SizedBox(height: 8),
          Text(
            l.phoneExportReady,
            textAlign: TextAlign.center,
            style: LTType.inter(size: 17, weight: FontWeight.w800, color: LT.t1),
          ),
          const SizedBox(height: 4),
          Text(
            '$what · ${exportSizeText(_doneBytes)}',
            key: const ValueKey('export-ready-file'),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: LTType.mono(size: 11, color: LT.t2),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              button(
                'export-share',
                LtIcons.iosShare,
                l.phoneExportShare,
                primary: true,
                boxKey: _shareKey,
                onTap: _sharing ? null : _share,
              ),
              if (audio)
                button(
                  'export-listen',
                  _listening ? LtIcons.stop : LtIcons.playArrow,
                  _listening ? l.phoneExportStop : l.phoneExportListen,
                  onTap: _listen,
                ),
            ],
          ),
          if (_shareNote != null)
            Semantics(
              liveRegion: true,
              child: note('export-share-note', _shareNote!, color: _shareOk ? LT.t1 : LT.danger),
            ),
          if (done.result.skippedVocals > 0)
            note('export-skipped-vocals', l.ltExportVocalSkipped(done.result.skippedVocals), color: LT.t1),
          if (_freeSpent) note('export-free-spent', l.phoneExportFreeSpent),
        ],
      ),
    );
  }
}

/// "812 KB", "2.1 MB".
String exportSizeText(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// How long the 16-bit PCM WAV [file] plays (zero when it cannot be told).
Future<Duration> wavLength(File file) async {
  try {
    final size = await file.length();
    final raf = await file.open();
    try {
      await raf.setPosition(28);
      final b = await raf.read(4);
      if (b.length < 4) return Duration.zero;
      final byteRate = b[0] | (b[1] << 8) | (b[2] << 16) | (b[3] << 24);
      if (byteRate <= 0 || size <= 44) return Duration.zero;
      return Duration(milliseconds: ((size - 44) * 1000 / byteRate).round());
    } finally {
      await raf.close();
    }
  } catch (_) {
    return Duration.zero;
  }
}
