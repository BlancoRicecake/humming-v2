// QA-only Windows verification entry point for ui-012 (the desktop export
// panel and the desktop backup files;
// docs/specs/ui/ui-012-desktop-export.md). Never part of the product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written). The synth is silent;
// no Windows save window and no Explorer window is opened (stand-ins answer
// with paths inside the sandbox and note what would have been shown). The
// files are REAL: the real render, the real MP3 encoder (humtrack_mp3.dll),
// the real backup. Through the widgets' own callbacks (not OS mouse /
// keyboard input) it captures the screens with the real fonts at the window
// size (ko, en) into UI012_ROOT/captures with native-verification.json; the
// files it made stay in UI012_ROOT/out.
//
// Two builds: with --dart-define=HUMTRACK_QA_PRO=true (a subscriber: the
// whole flow) and without (a free user: the PRO mark and the subscription
// window's stand-in).
//
// Build: flutter build windows --debug --no-pub -t test/ui012_export_verify_app.dart [--dart-define=HUMTRACK_QA_PRO=true]
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/desktop_song_sections.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI012_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-012\verify',
);
const _pro = bool.fromEnvironment('HUMTRACK_QA_PRO');

String _inside(String path) {
  final full = p.normalize(p.absolute(path));
  if (!p.isWithin(p.normalize(_workspace), full)) {
    throw StateError('QA path escapes $_workspace: $path -> $full');
  }
  return full;
}

class _QaPathProvider extends PathProviderPlatform {
  _QaPathProvider(this.dirs);
  final Map<String, String> dirs;
  @override
  Future<String?> getApplicationDocumentsPath() async => dirs['documents'];
  @override
  Future<String?> getApplicationSupportPath() async => dirs['support'];
  @override
  Future<String?> getApplicationCachePath() async => dirs['cache'];
  @override
  Future<String?> getTemporaryPath() async => dirs['temp'];
  @override
  Future<String?> getLibraryPath() async => dirs['library'];
  @override
  Future<String?> getDownloadsPath() async => dirs['downloads'];
  @override
  Future<String?> getExternalStoragePath() async => dirs['documents'];
  @override
  Future<List<String>?> getExternalCachePaths() async => [dirs['cache']!];
  @override
  Future<List<String>?> getExternalStoragePaths({StorageDirectory? type}) async => [dirs['documents']!];
}

/// No sound: the count-in clicks and the melody are not played.
class _SilentMidi implements MidiPro {
  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

/// Global rect of the first render box matching [test].
Rect? _rectWhere(bool Function(Element e) test) {
  Rect? result;
  void visit(Element e) {
    if (result != null) return;
    if (test(e)) {
      final box = e.renderObject;
      if (box is RenderBox && box.hasSize) {
        result = box.localToGlobal(Offset.zero) & box.size;
        return;
      }
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
}

Rect? rectOf(String key) => _rectWhere((e) => e.widget.key == ValueKey(key));

Element? elementNamed(String name) {
  Element? found;
  void visit(Element e) {
    if (found != null) return;
    if (e.widget.runtimeType.toString() == name) {
      found = e;
      return;
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return found;
}

/// The tap / press callback under [key]: a GestureDetector's onTap, an
/// InkResponse's onTap or a button's onPressed (the first one found).
VoidCallback? tapOf(String key) {
  VoidCallback? found;
  void visit(Element e) {
    if (found != null) return;
    final w = e.widget;
    if (w is GestureDetector && w.onTap != null) found = w.onTap;
    if (w is InkResponse && w.onTap != null) found = w.onTap;
    if (w is ButtonStyleButton && w.onPressed != null) found = w.onPressed;
    if (found == null) e.visitChildren(visit);
  }

  void start(Element e) {
    if (found != null) return;
    if (e.widget.key == ValueKey(key)) {
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found;
}

String textsUnder(String key) {
  final found = <String>[];
  void visit(Element e) {
    final w = e.widget;
    if (w is Text && w.data != null) found.add(w.data!);
    e.visitChildren(visit);
  }

  var done = false;
  void start(Element e) {
    if (done) return;
    if (e.widget.key == ValueKey(key)) {
      done = true;
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found.join('|');
}

T? find<T extends Widget>() {
  T? result;
  void visit(Element element) {
    if (element.widget is T) result ??= element.widget as T;
    element.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
}

List<S> statesOf<S extends State>() {
  final result = <S>[];
  void visit(Element element) {
    if (element is StatefulElement && element.state is S) result.add(element.state as S);
    element.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
}

Rect? rectOfText(String text) => _rectWhere((e) => e.widget is Text && (e.widget as Text).data == text);

bool hasTextContaining(String text) => _rectWhere((e) => e.widget is Text && ((e.widget as Text).data ?? '').contains(text)) != null;

/// Seconds of a 16-bit PCM WAV, from its header ("fmt " and "data").
Map<String, Object?> wavInfo(String path) {
  final b = File(path).readAsBytesSync();
  final d = ByteData.sublistView(b);
  if (b.length < 44 || String.fromCharCodes(b.sublist(0, 4)) != 'RIFF') return {'ok': false};
  var at = 12, rate = 0, channels = 0, bits = 0, data = 0;
  while (at + 8 <= b.length) {
    final id = String.fromCharCodes(b.sublist(at, at + 4));
    final size = d.getUint32(at + 4, Endian.little);
    if (id == 'fmt ') {
      channels = d.getUint16(at + 10, Endian.little);
      rate = d.getUint32(at + 12, Endian.little);
      bits = d.getUint16(at + 22, Endian.little);
    } else if (id == 'data') {
      data = size;
      break;
    }
    at += 8 + size + (size & 1);
  }
  var peak = 0;
  for (var i = 44; i + 1 < b.length; i += 2) {
    final v = d.getInt16(i, Endian.little).abs();
    if (v > peak) peak = v;
  }
  return {
    'ok': rate > 0 && channels > 0 && bits == 16,
    'bytes': b.length,
    'rate': rate,
    'channels': channels,
    'seconds': rate == 0 ? 0 : data / (rate * channels * 2),
    'peak': peak / 32768,
  };
}

/// The frames of an MPEG-1 Layer III file: how many, which bit rates, seconds.
Map<String, Object?> mp3Info(String path) {
  const bitrates = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0];
  const rates = [44100, 48000, 32000, 0];
  final b = File(path).readAsBytesSync();
  var i = 0;
  if (b.length > 10 && b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33) {
    i = 10 + ((b[6] << 21) | (b[7] << 14) | (b[8] << 7) | b[9]);
  }
  var frames = 0, rate = 0;
  final kbps = <String, int>{};
  while (i + 4 <= b.length) {
    final h = (b[i] << 24) | (b[i + 1] << 16) | (b[i + 2] << 8) | b[i + 3];
    final ver = (h >> 19) & 3, layer = (h >> 17) & 3, br = (h >> 12) & 15, sr = (h >> 10) & 3, pad = (h >> 9) & 1;
    if ((h >> 21) & 0x7FF != 0x7FF || ver != 3 || layer != 1 || br == 0 || br == 15 || sr == 3) {
      i++;
      continue;
    }
    frames++;
    rate = rates[sr];
    kbps['${bitrates[br]}'] = (kbps['${bitrates[br]}'] ?? 0) + 1;
    i += 144 * bitrates[br] * 1000 ~/ rates[sr] + pad;
  }
  return {'ok': frames > 0, 'bytes': b.length, 'frames': frames, 'rate': rate, 'kbps': kbps, 'seconds': rate == 0 ? 0 : frames * 1152 / rate};
}

/// A (2 bars) · B (4 bars) · C (2 bars) at 92 BPM with a melody, a bass line
/// and drums, as in the design.
Song _song(String id, String title) {
  PitchNote n(int midi, int step, int dur) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: 96);
  Section sec(String name, int bars, int shift) =>
      Section(id: name, name: name, bars: bars)
        ..tracks['melody'] = TrackData(notes: [for (var s = 0; s < bars * 16; s += 4) n(64 + (s ~/ 4 + shift) % 5, s, 4)])
        ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < bars * 16; s += 8) n(40 + shift, s, 6)])
        ..tracks['drums'] = TrackData(
          drums: [
            for (var s = 0; s < bars * 16; s += 4) DrumNote(kind: s % 8 == 0 ? 'kick' : 'snare', step: s),
          ],
        );
  return Song(id: id, title: title, bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [sec('A', 2, 0), sec('B', 4, 2), sec('C', 2, 4)]);
}

Future<void> main() async {
  final root = _inside(_root);
  final dirs = {
    for (final name in ['documents', 'support', 'cache', 'temp', 'library', 'downloads']) name: _inside(p.join(root, 'data', name)),
  };
  for (final d in dirs.values) {
    await Directory(d).create(recursive: true);
  }
  final sysTemp = p.normalize(p.absolute(Directory.systemTemp.path));
  if (!p.isWithin(p.normalize(_workspace), sysTemp)) {
    throw StateError('Set TMP/TEMP inside $_workspace before launching (currently $sysTemp), e.g. ${dirs['temp']}');
  }
  PathProviderPlatform.instance = _QaPathProvider(dirs);
  SharedPreferences.setMockInitialValues({}); // never the user's AppData file
  LoopStorage.rootOverride = Directory(dirs['documents']!);
  SynthEngine().debugUseMidiPro(_SilentMidi(), loadedSfId: 1); // no sound
  const tag = _pro ? 'pro' : 'free';
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final made = Directory(p.join(root, 'out'));
  if (_pro && await made.exists()) await made.delete(recursive: true);
  await made.create(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'build': tag,
    'mode':
        'widget callbacks made in code; silent synth; no Windows save window and no Explorer window (stand-ins with sandbox paths); '
        'the render, the MP3 encoder and the backup are the real ones',
    'sandbox': dirs,
    'systemTemp': sysTemp,
    'captures': <String, dynamic>{},
    'checks': <String, dynamic>{},
    'measure': <String, dynamic>{},
  };
  final errors = <String>[];
  final checks = report['checks'] as Map<String, dynamic>;
  final measure = report['measure'] as Map<String, dynamic>;
  NavigatorState? navigator;
  Future<void> settle([int ms = 500]) => Future<void>.delayed(Duration(milliseconds: ms));

  // the stand-ins for the windows outside the app
  final fileAsks = <Map<String, Object?>>[], folderAsks = <Map<String, Object?>>[];
  final reveals = <Map<String, Object?>>[];
  String? fileAnswer, folderAnswer;
  ExportHost.pickFile = ({required suggestedName, required typeLabel, required extension, initialDirectory}) async {
    fileAsks.add({'name': suggestedName, 'type': typeLabel, 'ext': extension, 'dir': initialDirectory});
    return fileAnswer;
  };
  ExportHost.pickFolder = ({initialDirectory}) async {
    folderAsks.add({'dir': initialDirectory});
    return folderAnswer;
  };
  ExportHost.reveal = (path, {required isFolder}) async => reveals.add({'path': path, 'folder': isFolder});
  var paywalls = 0;
  DesktopExportDrawer.debugPaywall = (context) async => paywalls++;

  try {
    await app.main();
    FlutterError.onError = (d) => errors.add(d.toString());
    await settle(1000);
    LoopPrefs.instance.metro.value = false;
    void visitNav(Element e) {
      if (e is StatefulElement && e.state is NavigatorState) navigator ??= e.state as NavigatorState;
      e.visitChildren(visitNav);
    }

    visitNav(WidgetsBinding.instance.rootElement!);
    final store = Provider.of<LoopStore>(navigator!.context, listen: false);
    report['proActive'] = store.proActive;
    await store.upsert(_song('lt-ui012-2', '여름 스케치'));
    await store.upsert(_song('lt-ui012-1', 'Untitled loop 4'));
    await settle(800);

    Future<void> capture(String name, {int wait = 700}) async {
      await settle(wait);
      final view = WidgetsBinding.instance.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & view.size, pixelRatio: view.flutterView.devicePixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(p.join(out.path, '$name.png'));
      await file.writeAsBytes(png!.buffer.asUint8List());
      (report['captures'] as Map<String, dynamic>)[name] = {'file': file.path, 'width': image.width, 'height': image.height};
      image.dispose();
    }

    Future<void> tap(String key, [int ms = 600]) async {
      final f = tapOf(key);
      if (f == null) throw StateError('no tap callback under $key');
      f();
      await settle(ms);
    }

    final window = WidgetsBinding.instance.renderViews.first.size;
    measure['window'] = {'width': window.width, 'height': window.height};
    bool has(String key) => rectOf(key) != null;
    bool fits(Rect? r) => r != null && r.left >= -.5 && r.top >= -.5 && r.right <= window.width + .5 && r.bottom <= window.height + .5;
    bool inWindow(String key) => fits(rectOf(key));
    Future<bool> waitUntil(bool Function() done, [int ms = 30000]) async {
      for (var t = 0; t < ms && !done(); t += 100) {
        await settle(100);
      }
      return done();
    }

    Future<void> openEditor() async {
      navigator!.push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: store.songs.firstWhere((s) => s.id == 'lt-ui012-1'))));
      await settle(2200);
      find<SongSectionBand>()!.onSwitch(1); // the editor shows section B
      await settle(700);
    }

    Future<void> clearNotice() async {
      ScaffoldMessenger.of(navigator!.context).removeCurrentSnackBar();
      await settle(300);
    }

    for (final lang in const ['ko', 'en']) {
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[lang] = c;
      measure[lang] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      await LoopPrefs.instance.setExportChoice(format: 'audio', audioType: 'wav', folder: '');
      await settle(900);
      fileAsks.clear();
      folderAsks.clear();
      reveals.clear();
      final dir = Directory(p.join(made.path, lang));
      await dir.create(recursive: true);

      await openEditor();
      final paywallsBefore = paywalls;
      await tap('top-export', 900);

      if (!_pro) {
        // ── D. a free user: the panel opens, the button carries PRO ──
        c['panelOpensForFree'] = has('export-drawer') && paywalls == paywallsBefore;
        c['proMark'] = inWindow('export-go-pro') && textsUnder('export-pro-note') == (ko ? '내보내기는 PRO에서 쓸 수 있어요' : 'Export is part of PRO');
        await capture('$lang-x7-free');
        final before = paywalls;
        await tap('export-go', 700);
        c['buttonOpensSubscription'] = paywalls == before + 1 && fileAsks.isEmpty && has('export-drawer');
        navigator!.pop();
        await settle(700);
        navigator!.pop();
        await settle(1200);
        continue;
      }

      // ── A. the panel ──
      final drawer = rectOf('export-drawer');
      m['drawer'] = drawer == null ? null : [drawer.left, drawer.top, drawer.width, drawer.height];
      c['panel'] = drawer != null && drawer.width == 430 && drawer.right <= window.width + .5;
      c['parts'] = ['export-scope-song', 'export-scope-section', 'export-format-audio', 'export-format-midi', 'export-format-stems', 'export-audio-wav', 'export-audio-mp3', 'export-go'].every(inWindow);
      c['words'] =
          textsUnder('export-scope-section') == (ko ? '이 섹션만 (B)' : 'This section only (B)') &&
          textsUnder('export-audio-hint') == (ko ? 'WAV는 소리가 가장 좋고 파일이 커요.' : 'WAV sounds best and makes a big file.') &&
          textsUnder('export-go') == (ko ? '내보내기' : 'Export') &&
          !has('export-go-pro');
      c['gone'] =
          rectOfText(ko ? '공유' : 'Share') == null &&
          rectOfText(ko ? '내보낸 파일' : 'Exported files') == null &&
          !has('export-midi-all-notes') &&
          !has('export-new-variation');
      await capture('$lang-x1-audio-wav');
      await tap('export-audio-mp3');
      c['mp3Hint'] = textsUnder('export-audio-hint') == (ko ? 'MP3는 파일이 작아서 보내기 편해요.' : 'MP3 makes a small file that is easy to send.');
      await capture('$lang-x3-audio-mp3');
      await tap('export-scope-section');
      await tap('export-format-midi');
      c['midiPicked'] = !has('export-audio-wav');
      await capture('$lang-x2-section-midi');
      await tap('export-format-stems');
      await capture('$lang-x2b-stems');

      // ── B. the progress (held at 62 % for the picture, then the real export) ──
      await tap('export-scope-song');
      await tap('export-format-audio');
      await tap('export-audio-wav');
      final hold = Completer<void>();
      DesktopExportDrawer.debugMaker = (request, job) async {
        job.step.value = 'audio';
        job.report(.62);
        await hold.future;
        return makeExport(request, job);
      };
      fileAnswer = p.join(dir.path, 'Untitled loop 4.wav');
      tapOf('export-go')!();
      c['busy'] =
          await waitUntil(() => has('export-busy'), 3000) &&
          textsUnder('export-busy-label') == (ko ? '오디오를 만드는 중이에요' : 'Making the audio') &&
          textsUnder('export-percent') == '62%' &&
          textsUnder('export-cancel') == (ko ? '취소' : 'Cancel') &&
          !has('export-go') &&
          tapOf('export-close') == null;
      await capture('$lang-x5-progress', wait: 300);
      hold.complete();
      DesktopExportDrawer.debugMaker = null;
      c['wavDone'] = await waitUntil(() => !has('export-drawer') && hasTextContaining(ko ? '내보냈어요 · Untitled loop 4.wav' : 'Exported · Untitled loop 4.wav'));
      c['wavAsk'] = fileAsks.last['name'] == 'Untitled loop 4' && fileAsks.last['ext'] == 'wav';
      await capture('$lang-x6-done');
      final wavAll = wavInfo(fileAnswer!);
      m['wav'] = wavAll;
      // A 2 + B 4 + C 2 bars at 92 BPM = 8 bars × 4 beats × 60/92 s, plus the 1.2 s tail
      const songSeconds = 8 * 4 * 60 / 92 + 1.2;
      const sectionSeconds = 4 * 4 * 60 / 92 + 1.2;
      c['wavFile'] = wavAll['ok'] == true && ((wavAll['seconds']! as num) - songSeconds).abs() < .05 && (wavAll['peak']! as num) > .2;
      final action = find<SnackBarAction>();
      action?.onPressed();
      await settle(200);
      c['openFolder'] = reveals.isNotEmpty && reveals.last['path'] == fileAnswer && reveals.last['folder'] == false;
      await clearNotice();

      Future<String> export(String key, {required String file, bool section = false, String? audio}) async {
        await tap('top-export', 900);
        if (section) await tap('export-scope-section');
        await tap('export-format-$key');
        if (audio != null) await tap('export-audio-$audio');
        fileAnswer = p.join(dir.path, file);
        folderAnswer = p.join(dir.path, 'stems${section ? ' B' : ''}');
        if (key == 'stems') await Directory(folderAnswer!).create(recursive: true);
        tapOf('export-go')!();
        await waitUntil(() => !has('export-drawer') && find<SnackBar>() != null);
        await settle(600);
        return key == 'stems' ? folderAnswer! : fileAnswer!;
      }

      // "this section only" (B, 4 bars)
      final wavB = wavInfo(await export('audio', file: 'Untitled loop 4 - B.wav', section: true, audio: 'wav'));
      m['wavSection'] = wavB;
      c['sectionAsk'] = fileAsks.last['name'] == 'Untitled loop 4 - B';
      c['sectionLength'] = wavB['ok'] == true && ((wavB['seconds']! as num) - sectionSeconds).abs() < .05;
      await clearNotice();

      // ── C. MP3 (the real encoder) ──
      final mp3Path = await export('audio', file: 'Untitled loop 4.mp3', audio: 'mp3');
      final mp3 = File(mp3Path).existsSync() ? mp3Info(mp3Path) : {'ok': false};
      m['mp3'] = mp3;
      c['mp3Ask'] = fileAsks.last['ext'] == 'mp3' && fileAsks.last['type'] == (ko ? 'MP3 오디오' : 'MP3 audio');
      c['mp3File'] = mp3['ok'] == true && ((mp3['seconds']! as num) - songSeconds).abs() < .1 && (mp3['kbps']! as Map).keys.join() == '192';
      c['mp3Notice'] = hasTextContaining(ko ? '내보냈어요 · Untitled loop 4.mp3' : 'Exported · Untitled loop 4.mp3');
      c['mp3Remembered'] = LoopPrefs.instance.exportAudioType == 'mp3';
      await capture('$lang-x6b-done-mp3', wait: 200);
      await clearNotice();

      // MIDI
      final midPath = await export('midi', file: 'Untitled loop 4.mid');
      final mid = File(midPath).existsSync() ? File(midPath).readAsBytesSync() : Uint8List(0);
      m['midi'] = {'bytes': mid.length};
      c['midiFile'] = mid.length > 22 && String.fromCharCodes(mid.sublist(0, 4)) == 'MThd' && fileAsks.last['ext'] == 'mid';
      await clearNotice();

      // stems (a folder)
      final stemsDir = Directory(await export('stems', file: 'unused'));
      final stems = stemsDir.listSync().whereType<File>().map((f) => p.basename(f.path)).toList()..sort();
      m['stems'] = {
        'files': stems,
        'seconds': [for (final s in stems) wavInfo(p.join(stemsDir.path, s))['seconds']],
      };
      c['stemsFiles'] =
          stems.length == 3 &&
          stems.every((s) => s.startsWith('Untitled loop 4 - ') && s.endsWith('.wav')) &&
          (m['stems'] as Map)['seconds'].toSet().length == 1;
      c['stemsNotice'] = hasTextContaining(ko ? '내보냈어요 · 스템 3개' : 'Exported · 3 stems') && folderAsks.isNotEmpty;
      await capture('$lang-x6c-done-stems', wait: 200);
      find<SnackBarAction>()?.onPressed();
      await settle(200);
      c['stemsOpenFolder'] = reveals.last['path'] == stemsDir.path && reveals.last['folder'] == true;
      c['folderRemembered'] = LoopPrefs.instance.exportFolder == stemsDir.path;
      await clearNotice();

      // a place that cannot be written: the panel stays and says why
      await tap('top-export', 900);
      await tap('export-format-audio');
      await tap('export-audio-wav');
      fileAnswer = p.join(dir.path, 'no such folder', 'x.wav');
      tapOf('export-go')!();
      c['failure'] =
          await waitUntil(() => has('export-error')) &&
          textsUnder('export-error') == (ko ? '그 자리에 저장하지 못했어요. 다른 폴더를 골라 주세요.' : 'Could not save there. Pick another folder.') &&
          textsUnder('export-go') == (ko ? '다시 시도' : 'Try again') &&
          has('export-drawer');
      await capture('$lang-x5b-failed');
      navigator!.pop(); // the panel
      await settle(700);
      navigator!.pop(); // the editor
      await settle(1500);

      // nothing went to the in-app "exported files"
      final inApp = Directory(p.join(dirs['documents']!, 'looptap', 'exports'));
      c['nothingInApp'] = !inApp.existsSync() || inApp.listSync().isEmpty;
      c['noHalfFiles'] = dir.listSync(recursive: true).every((e) => !e.path.endsWith('.part') && !e.path.endsWith('.part.mp3'));

      // ── E. backup files from the song list ──
      final menu = statesOf<PopupMenuButtonState<String>>().first; // the first card: Untitled loop 4
      menu.showButtonMenu();
      await settle(700);
      fileAnswer = p.join(dir.path, 'Untitled loop 4.humtrack');
      await tap('card-backup', 300);
      c['backupOne'] =
          await waitUntil(() => hasTextContaining(ko ? '백업 파일을 만들었어요 · Untitled loop 4.humtrack' : 'Backup file made · Untitled loop 4.humtrack')) &&
          File(fileAnswer!).existsSync() &&
          File(fileAnswer!).lengthSync() > 100 &&
          fileAsks.last['ext'] == 'humtrack';
      m['backup'] = {'bytes': File(fileAnswer!).existsSync() ? File(fileAnswer!).lengthSync() : 0};
      await capture('$lang-b1-backup-made');
      await clearNotice();
      await tap('songs-select', 700);
      await tap('songs-select-all', 500);
      folderAnswer = p.join(dir.path, 'backups');
      await Directory(folderAnswer!).create(recursive: true);
      await tap('songs-export-picked', 300);
      final count = store.songs.length;
      c['backupSeveral'] =
          await waitUntil(() => hasTextContaining(ko ? '백업 파일 $count개를 만들었어요' : 'Made $count backup files')) &&
          Directory(folderAnswer!).listSync().length == count &&
          !has('songs-select-bar');
      await capture('$lang-b2-backups-made');
      await clearNotice();
      c['nothingInAppAfterBackup'] = !inApp.existsSync() || inApp.listSync().isEmpty;
    }
    await LocaleService.instance.setLocale(const Locale('ko'));
    report['asks'] = {'files': fileAsks.length, 'folders': folderAsks.length, 'paywalls': paywalls};
    report['flutterErrors'] = errors;
    bool ok(Object? v) => v is Map ? v.values.every(ok) : v == true;
    report['passed'] = errors.isEmpty && checks.values.every(ok);
  } catch (e, stack) {
    report['error'] = e.toString();
    report['stack'] = stack.toString();
    report['flutterErrors'] = errors;
  }
  await File(p.join(out.path, 'native-verification-$tag.json')).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
