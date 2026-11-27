// QA-only Windows verification entry point for ui-010 D-1, D-2 and D-3 ("내
// 소리": recording a sound, changing it, putting it on a sample pad, the
// library window and the exports;
// docs/specs/ui/ui-010-track-kinds-and-surfaces.md). Never part of the
// product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written). No microphone is
// opened (a recorder stand-in writes a knock), no sound is played (a silent
// synth; the kit's plays are counted), no OS file window is shown (the export
// host is a stand-in). Through the widgets' own callbacks (not OS mouse /
// keyboard input) it records, reviews, keeps, saves, reopens, exports the
// stems for real and reads them back, changes the sound again, reads a real
// MP3 through the Windows decoder (when UI010D_MP3 names one), and captures
// the windows with the real fonts (ko, en) into UI010D_ROOT/captures with
// native-verification.json.
//
// Build: flutter build windows --debug --no-pub -t test/ui010_my_sound_verify_app.dart --dart-define=HUMTRACK_QA_PRO=true
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/audio/my_sound_kit.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/my_sound_edit.dart';
import 'package:humming/looptap/music/my_sound_file.dart';
import 'package:humming/looptap/music/pad_sounds.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/state/my_sound_library.dart';
import 'package:humming/looptap/state/project_backup.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:record_platform_interface/record_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI010D_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-010d\verify',
);
const _sr = 44100;

/// A real MP3 for "from a file" (made by the ui-012 export check).
const _mp3 = String.fromEnvironment(
  'UI010D_MP3',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-012\verify\out\ko\Untitled loop 4.mp3',
);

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

/// No microphone: "recording" writes 0.5 s of nothing, a 0.4 s knock and a
/// second of nothing.
class _KnockRecorder extends RecordPlatform with MockPlatformInterfaceMixin {
  int starts = 0, stops = 0;
  String? path;

  static Int16List knock() => Int16List.fromList([
    for (var i = 0; i < (_sr * .4).round(); i++)
      (math.sin(2 * math.pi * 180 * i / _sr) * math.exp(-i / (.15 * _sr)) * 24000).round(),
  ]);

  @override
  Future<void> create(String id) async {}
  @override
  Future<bool> hasPermission(String id, {bool request = true}) async => true;
  @override
  Future<bool> isEncoderSupported(String id, AudioEncoder encoder) async => true;
  @override
  Future<List<InputDevice>> listInputDevices(String id) async => const [];
  @override
  Future<void> start(String id, RecordConfig config, {required String path}) async {
    starts++;
    this.path = path;
    final pcm = Int16List((_sr * 1.9).round())..setAll(_sr ~/ 2, knock());
    File(path).writeAsBytesSync(wavOfPcm16(pcm));
  }

  @override
  Future<String?> stop(String id) async {
    if (starts <= stops) return null;
    stops++;
    return path;
  }

  @override
  Future<void> dispose(String id) async {}
  @override
  Future<bool> isRecording(String id) async => starts > stops;
  @override
  Future<Amplitude> getAmplitude(String id) async {
    // a level that moves, so the picture shows a wave
    final t = DateTime.now().millisecondsSinceEpoch / 130.0;
    return Amplitude(current: -30 + 22 * math.sin(t).abs(), max: -6);
  }

  @override
  Stream<RecordState> onStateChanged(String id) => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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

/// The first widget of type [T] under the widget with [key].
T? findUnder<T extends Widget>(String key) {
  T? result;
  void visit(Element element) {
    if (element.widget is T) result ??= element.widget as T;
    element.visitChildren(visit);
  }

  void start(Element e) {
    if (result != null) return;
    if (e.widget.key == ValueKey(key)) {
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return result;
}

/// The first State of type [T] under the widget with [key].
T? stateUnder<T extends State>(String key) {
  T? result;
  void visit(Element element) {
    if (element is StatefulElement && element.state is T) result ??= element.state as T;
    element.visitChildren(visit);
  }

  void start(Element e) {
    if (result != null) return;
    if (e.widget.key == ValueKey(key)) {
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return result;
}

/// How well [out] is "[src] times one gain", at the best of a few lags.
double correlation(Float32List out, int from, Int16List src) {
  var best = 0.0;
  for (var lag = 0; lag < 128; lag++) {
    var dot = 0.0, ss = 0.0, oo = 0.0;
    for (var i = 0; i < src.length && from + lag + i < out.length; i++) {
      final o = out[from + lag + i];
      dot += o * src[i];
      ss += src[i] * src[i].toDouble();
      oo += o * o;
    }
    if (oo > 0) best = math.max(best, dot / math.sqrt(ss * oo));
  }
  return best;
}

/// Two bars at 92 BPM. The sample pad track hits its first pad (the clap, to
/// become the recorded sound) on beats 2 and 4 of each bar.
Song _song(String id) {
  PitchNote n(int midi, int step, int dur) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: 96);
  final a = Section(id: 'A', name: 'A', bars: 2)
    ..tracks['melody'] = TrackData(notes: [n(69, 0, 28)])
    ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < 32; s += 8) n(45, s, 6)])
    ..tracks['drums'] = TrackData(drums: [for (var s = 0; s < 32; s += 4) DrumNote(kind: 'kick', step: s, velocity: 100)])
    ..tracks['beatDec'] = TrackData(
      drums: [
        for (final s in const [4, 12, 20, 28]) DrumNote(kind: 'clap', step: s, velocity: 110),
      ],
    );
  return Song(id: id, title: 'Untitled loop 4', bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [a]);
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
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final exports = Directory(p.join(root, 'out'));
  if (exports.existsSync()) exports.deleteSync(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'mode': 'widget callbacks made in code (no OS mouse / keyboard input); recorder stand-in (no microphone); silent synth; export host stand-in',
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
  Future<bool> waitUntil(bool Function() test, [int ms = 20000]) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (DateTime.now().isBefore(end)) {
      if (test()) return true;
      await settle(100);
    }
    return test();
  }

  final plays = <String>[];
  MySoundKit.debugOnPlay = (what, channel, velocity) => plays.add(what);
  String? folderAnswer, fileAnswer;
  final fileAsks = <String>[];
  ExportHost.pickFile = ({required suggestedName, required typeLabel, required extension, initialDirectory}) async {
    fileAsks.add('$suggestedName.$extension ($typeLabel)');
    return fileAnswer;
  };
  ExportHost.pickFolder = ({initialDirectory}) async => folderAnswer;
  ExportHost.reveal = (path, {required isFolder}) async {};
  final library = MySoundLibrary.instance;

  try {
    await app.main();
    final recorder = _KnockRecorder();
    RecordPlatform.instance = recorder; // after the plugins registered theirs
    FlutterError.onError = (d) => errors.add(d.toString());
    await settle(1000);
    LoopPrefs.instance.metro.value = false;
    void visitNav(Element e) {
      if (e is StatefulElement && e.state is NavigatorState) navigator ??= e.state as NavigatorState;
      e.visitChildren(visitNav);
    }

    visitNav(WidgetsBinding.instance.rootElement!);
    final store = Provider.of<LoopStore>(navigator!.context, listen: false);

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
    bool inWindow(String key) {
      final r = rectOf(key);
      return r != null && r.left >= -.5 && r.top >= -.5 && r.right <= window.width + .5 && r.bottom <= window.height + .5;
    }

    List<double> box(String key) {
      final r = rectOf(key)!;
      return [r.left, r.top, r.width, r.height];
    }

    DrumGrid? grid() => find<DrumGrid>();
    List<String> rows() => [for (final s in grid()!.specs) s.kind];
    const six = ['clap', 'shaker', 'tambourine', 'cowbell', 'maracas', 'claves'];

    for (final lang in const ['ko', 'en']) {
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[lang] = c;
      measure[lang] = m;
      // a fresh library for each language
      for (final s in library.sounds.toList()) {
        library.remove(s.id, keepFile: false);
      }
      plays.clear();
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      await LoopPrefs.instance.setEditTracksFolded(false);
      final songId = 'ui010d-$lang';
      navigator!.push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: _song(songId))));
      await settle(2000);
      find<Arrangement>()!.onOpenTrack!('beatDec');
      await settle(1400);

      // 1. the "my sounds" tab, empty
      await tap('pad-sound-L-clap', 900);
      await tap('pad-sound-mine', 600);
      c['tabEmpty'] =
          textsUnder('my-sound-empty') == (ko ? '아직 없어요. 박수나 목소리를 녹음해 보세요.' : 'Nothing here yet. Record a clap or your voice.') &&
          textsUnder('my-sound-record') == (ko ? '녹음하기' : 'Record') &&
          textsUnder('my-sound-file') == (ko ? '파일에서' : 'From a file') &&
          textsUnder('my-sound-export') == (ko ? '내 소리 묶음 내보내기 (.sf2)' : 'Export my sounds (.sf2)') &&
          !has('pad-sound-kick');
      c['laterIsOff'] = tapOf('my-sound-file') != null && tapOf('my-sound-export') == null;
      c['tabInWindow'] = inWindow('pad-sound-dialog') && inWindow('pad-remove');
      await capture('$lang-d1-my-sounds-empty');

      // 2. recording (a stand-in: no microphone)
      final startsBefore = recorder.starts;
      tapOf('my-sound-record')!();
      await settle(1700);
      c['recording'] =
          recorder.starts == startsBefore + 1 &&
          textsUnder('my-sound-recorder-title') == (ko ? '녹음 중' : 'Recording') &&
          textsUnder('my-sound-recorder-hint') == (ko ? '패드에 올릴 소리를 내세요. 5초까지 녹음돼요.' : 'Make the sound for the pad. It records up to 5 seconds.') &&
          textsUnder('my-sound-recorder-stop') == (ko ? '그만' : 'Stop') &&
          textsUnder('my-sound-recorder-cancel') == (ko ? '취소' : 'Cancel');
      final clock = findUnder<Text>('my-sound-recorder-clock');
      m['clock'] = clock?.textSpan?.toPlainText();
      c['clock'] = (clock?.textSpan?.toPlainText() ?? '').startsWith('0:01.') && (clock?.textSpan?.toPlainText() ?? '').endsWith(' / 0:05');
      c['recorderInWindow'] = inWindow('my-sound-recorder') && inWindow('my-sound-recorder-stop') && inWindow('my-sound-recorder-wave');
      m['recorder'] = box('my-sound-recorder');
      await capture('$lang-d2-recording', wait: 100);
      await tap('my-sound-recorder-stop', 1200);

      // 3. the review: the quiet ends are cut off
      c['review'] =
          !has('my-sound-recorder') &&
          has('my-sound-review') &&
          textsUnder('my-sound-review-title') == (ko ? '들어 보고, 바꾸고, 패드에 올리기' : 'Listen, change it, put it on the pad') &&
          textsUnder('my-sound-review-note') == (ko ? '앞뒤 조용한 부분을 잘랐어요 · 0.4초' : 'The quiet ends were cut off · 0.4 s') &&
          textsUnder('my-sound-review-play') == (ko ? '들어 보기' : 'Listen') &&
          textsUnder('my-sound-review-again') == (ko ? '다시 녹음' : 'Record again') &&
          textsUnder('my-sound-review-keep') == (ko ? '패드에 올리기' : 'Put on the pad');
      final name = findUnder<TextField>('my-sound-review-name')!.controller!;
      c['defaultName'] = name.text == (ko ? '내 소리 1' : 'My sound 1');
      c['takeFileGone'] = recorder.path != null && !File(recorder.path!).existsSync();
      await tap('my-sound-review-play', 300);
      c['listen'] = plays.join(',') == 'preview';
      name.text = ko ? '박수' : 'Clap';
      c['reviewInWindow'] = inWindow('my-sound-review') && inWindow('my-sound-review-keep') && inWindow('my-sound-review-wave') && inWindow('my-sound-change');
      m['review'] = box('my-sound-review');
      c['changeBox'] =
          textsUnder('my-sound-change') ==
          (ko
              ? '소리 바꾸기|처음으로|음높이|0|빠르기|×1.0|톤|보통|크기|0dB|거꾸로|끝을 서서히|울림'
              : 'Change the sound|Reset|Pitch|0|Speed|×1.0|Tone|Normal|Level|0dB|Reverse|Fade out|Reverb');
      await capture('$lang-d3-review');
      // the controls: a few changes, then back
      void slide(String key, double v) {
        final s = findUnder<Slider>(key)!;
        s.onChanged!(v);
        findUnder<Slider>(key)!.onChangeEnd!(v);
      }

      slide('my-sound-pitch', 3);
      await settle(200);
      slide('my-sound-speed', 6);
      await settle(200);
      slide('my-sound-tone', -.6);
      await settle(200);
      slide('my-sound-level', 2);
      await settle(200);
      await tap('my-sound-reverse', 200);
      await tap('my-sound-reverb', 400);
      c['changed'] =
          textsUnder('my-sound-pitch-value') == '+3' &&
          textsUnder('my-sound-speed-value') == '×0.8' &&
          textsUnder('my-sound-tone-value') == (ko ? '먹먹하게' : 'Muffled') &&
          textsUnder('my-sound-level-value') == '+2dB' &&
          textsUnder('my-sound-review-note') == (ko ? '길이 · 1.4초' : 'Length · 1.4 s');
      await capture('$lang-d3b-changed');
      await tap('my-sound-reset', 400);
      c['reset'] =
          textsUnder('my-sound-pitch-value') == '0' &&
          textsUnder('my-sound-review-note') == (ko ? '앞뒤 조용한 부분을 잘랐어요 · 0.4초' : 'The quiet ends were cut off · 0.4 s') &&
          tapOf('my-sound-reset') == null;
      await tap('my-sound-review-keep', 1200);

      // 4. kept, on the pad, the window still open on it
      final sound = library.sounds.length == 1 ? library.sounds.single : null;
      c['kept'] = sound != null && sound.name == (ko ? '박수' : 'Clap') && sound.ms >= 400 && sound.ms <= 450;
      if (sound == null) throw StateError('nothing was kept');
      final kind = sound.kind;
      m['sound'] = {'id': sound.id, 'ms': sound.ms, 'file': library.pathOf(sound.id), 'bytes': File(library.pathOf(sound.id)!).lengthSync()};
      c['listed'] =
          !has('my-sound-review') &&
          has('pad-sound-dialog') &&
          textsUnder('my-sound-${sound.id}') == (ko ? '박수|0.4초' : 'Clap|0.4 s');
      c['onThePad'] = rows().join(',') == [kind, ...six.sublist(1)].join(',') && grid()!.notes.length == 4 && grid()!.notes.every((n) => n.kind == kind);
      c['pickPlays'] = plays.isNotEmpty && plays.last == kind;
      c['kitHasIt'] = MySoundKit.instance.has(kind);
      await capture('$lang-d4-my-sounds-list');
      await tap('pad-sound-close', 900);

      // 5. the pad and its row
      c['padShowsName'] = textsUnder('drum-pad-L-$kind').split('|').toSet().containsAll({ko ? '박수' : 'Clap', ko ? '내 소리' : 'My sounds'});
      c['rowShowsName'] = textsUnder('drum-row-$kind') == (ko ? '박수|내 소리' : 'Clap|My sounds');
      c['padInWindow'] = inWindow('drum-pad-L-$kind') && inWindow('drum-desk-grid');
      plays.clear();
      LoopAudio.instance.playDrum(kind, channel: 10, vol: 1);
      await settle(300);
      c['padPlays'] = plays.join(',') == kind;
      await capture('$lang-d5-on-the-pad');

      // 6. saved; the stems for real, read back
      find<DesktopCommands>()!.save();
      await settle(1500);
      final saved = store.songs.where((s) => s.id == songId).firstOrNull;
      c['saved'] = saved != null && saved.padSounds[sound.id] == (ko ? '박수' : 'Clap') && saved.sections.single.tracks['beatDec']!.drumKinds!.first == kind;
      final onDisk = File(p.join(dirs['documents']!, 'looptap', 'songs.json')).readAsStringSync();
      c['savedOnDisk'] = onDisk.contains('"padSounds"') && onDisk.contains(kind);
      final stems = Directory(p.join(exports.path, lang))..createSync(recursive: true);
      folderAnswer = stems.path;
      await LoopPrefs.instance.setExportChoice(format: 'stems', audioType: 'wav', folder: '');
      await tap('top-export', 900);
      tapOf('export-go')!();
      c['stemsDone'] = await waitUntil(() => !has('export-drawer') && stems.listSync().length >= 4, 60000);
      await settle(600);
      final files = [for (final f in stems.listSync().whereType<File>()) f]..sort((a, b) => a.path.compareTo(b.path));
      m['stems'] = [for (final f in files) p.basename(f.path)];
      // beat 2 of bar 1 at 92 BPM: step 4
      final hit = (4 * 60 / 92 / 4 * _sr).round();
      final scores = <String, double>{};
      for (final f in files) {
        final wav = parseWav(f.readAsBytesSync());
        if (wav != null) scores[p.basename(f.path)] = correlation(wav.samples, hit - 16, library.read(sound.id)!);
      }
      m['stemCorrelation'] = scores;
      c['stemHasTheSound'] = scores.values.where((v) => v > .99).length == 1 && scores.values.where((v) => v < .5).length == scores.length - 1;
      // … and it is the knock that was "recorded", from its first sample
      final kept = library.read(sound.id)!;
      final lead = kept.indexWhere((v) => v.abs() > 240);
      m['leadMs'] = lead * 1000 / _sr;
      c['keptIsTheKnock'] = lead >= 0 && lead <= _sr * 4 ~/ 1000 && correlation(floatOf(kept), lead > 8 ? lead - 8 : 0, _KnockRecorder.knock().sublist(0, 12000)) > .99;
      c['noKitLeft'] = !Directory(p.join(dirs['support']!, 'looptap', 'sf2')).listSync().any((f) => p.basename(f.path).startsWith('padkit_'));
      await capture('$lang-d6-stems-done', wait: 200);

      // 7. closed and opened again from the saved song
      navigator!.pop();
      await settle(1200);
      MySoundKit.instance.debugReset();
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      final reopened = Song.fromJson((jsonDecode(jsonEncode(saved!.toJson())) as Map).cast<String, dynamic>());
      navigator!.push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: reopened)));
      await settle(2000);
      find<Arrangement>()!.onOpenTrack!('beatDec');
      await settle(1400);
      c['reopened'] = rows().first == kind && textsUnder('drum-row-$kind') == (ko ? '박수|내 소리' : 'Clap|My sounds') && MySoundKit.instance.has(kind);
      await tap('pad-sound-L-$kind', 900);
      c['opensOnMine'] = has('my-sound-${sound.id}') && !has('pad-sound-kick');
      await capture('$lang-d7-reopened');
      await tap('pad-sound-close', 800);

      // 8. a backup file carries the sound
      final backup = await buildProjectBackup(saved);
      final contents = decodeProjectBackup(backup.bytes);
      c['backup'] = backup.missing == 0 && contents.audio.keys.contains('my_${sound.id}.wav') && contents.audio['my_${sound.id}.wav']!.length == File(library.pathOf(sound.id)!).lengthSync();

      // 9. the sound's menu; "change it again": the pad moves to the new sound
      await tap('pad-sound-L-$kind', 900);
      stateUnder<PopupMenuButtonState<String>>('my-sound-more-${sound.id}')!.showButtonMenu();
      await settle(700);
      c['menu'] =
          textsUnder('my-sound-menu-again') == (ko ? '다시 바꾸기' : 'Change again') &&
          textsUnder('my-sound-menu-rename') == (ko ? '이름 바꾸기' : 'Rename') &&
          textsUnder('my-sound-menu-delete') == (ko ? '지우기' : 'Delete') &&
          inWindow('my-sound-menu-delete');
      await capture('$lang-d8-menu');
      await tap('my-sound-menu-again', 1200);
      c['againWindow'] =
          textsUnder('my-sound-review-title') == (ko ? '소리 다시 바꾸기' : 'Change the sound again') &&
          textsUnder('my-sound-review-keep') == (ko ? '이대로 바꾸기' : 'Change it') &&
          !has('my-sound-review-name') &&
          !has('my-sound-review-again') &&
          inWindow('my-sound-review') &&
          inWindow('my-sound-review-keep');
      slide('my-sound-pitch', 4);
      await settle(200);
      await tap('my-sound-reverb', 400);
      await capture('$lang-d9-change-again');
      await tap('my-sound-review-keep', 1200);
      final changed = library.sounds.length == 1 ? library.sounds.single : null;
      if (changed == null) throw StateError('the changed sound is not in the library');
      final recording = library.readSource(changed.id);
      final values = MySoundEdit.fromJson(changed.edit);
      c['changedAgain'] =
          changed.id != sound.id &&
          changed.name == (ko ? '박수' : 'Clap') &&
          values != null &&
          values.pitch == 4 &&
          values.reverb &&
          recording != null &&
          recording.length == (_sr * 1.9).round() &&
          changed.ms > 1300 && changed.ms < 1400;
      // what is kept is what the values give from the recording, sample for sample
      final kept2 = library.read(changed.id)!, again2 = renderMySound(recording!, values!);
      var same = kept2.length == again2.length;
      for (var i = 0; same && i < kept2.length; i++) {
        same = kept2[i] == again2[i];
      }
      c['keptIsTheValues'] = same;
      c['padMoved'] = rows().first == changed.kind && grid()!.notes.every((n) => n.kind == changed.kind) && MySoundKit.instance.has(changed.kind);
      c['oldAudioKept'] = library.hasFile(sound.id);
      m['changedAgain'] = {'id': changed.id, 'ms': changed.ms};
      await capture('$lang-d9b-changed-in-list');

      // 10. from a file: a real MP3 through the Windows decoder
      if (File(_mp3).existsSync()) {
        MySoundHost.pickAudio = (label) async => _mp3;
        tapOf('my-sound-file')!();
        c['mp3Opens'] = await waitUntil(() => has('my-sound-review'), 15000);
        await settle(500);
        c['mp3Window'] =
            textsUnder('my-sound-review-note') == (ko ? '파일의 앞 5초만 가져왔어요' : 'Only the first 5 seconds of the file were taken') &&
            textsUnder('my-sound-review-again') == (ko ? '다른 파일' : 'Another file') &&
            findUnder<TextField>('my-sound-review-name')!.controller!.text == 'Untitled loop 4';
        await capture('$lang-d10-from-mp3');
        await tap('my-sound-review-keep', 1200);
        final fromFile = library.sounds.first;
        final audio = library.read(fromFile.id)!;
        var sum = 0.0;
        for (final v in audio) {
          sum += v * v.toDouble();
        }
        m['mp3'] = {'ms': fromFile.ms, 'rms': math.sqrt(sum / audio.length) / 32768};
        // (the quiet first milliseconds an MP3 starts with are cut off)
        c['mp3Kept'] = fromFile.name == 'Untitled loop 4' && fromFile.ms > 4900 && fromFile.ms <= 5000 && math.sqrt(sum / audio.length) / 32768 > .05;
        c['mp3OnPad'] = rows().first == fromFile.kind;
        // back to the changed sound for the next steps
        await tap('my-sound-${changed.id}', 600);
        MySoundHost.reset();
      } else {
        m['mp3'] = 'no file at $_mp3';
      }

      // 11. delete: off the list, the pad keeps its sound
      stateUnder<PopupMenuButtonState<String>>('my-sound-more-${changed.id}')!.showButtonMenu();
      await settle(700);
      await tap('my-sound-menu-delete', 900);
      c['deleteAsks'] = has('my-sound-delete') && textsUnder('my-sound-delete').contains(ko ? '박수' : 'Clap');
      await capture('$lang-d11-delete-asks');
      await tap('my-sound-delete-ok', 900);
      c['deleted'] =
          library.byId(changed.id) == null &&
          library.hasFile(changed.id) &&
          rows().first == changed.kind &&
          textsUnder('my-sound-${changed.id}') == (ko ? '박수|이 곡에만 있어요|보관함에 넣기' : 'Clap|Only in this song|Add to my sounds');
      await capture('$lang-d11b-only-in-song');
      await tap('pad-sound-close', 800);

      // 12. the Track tab's row and the library window; the library as a .sf2
      final listed = library.sounds.length;
      c['inspectorRow'] = textsUnder('inspector-my-sounds') == (ko ? '내 소리 보관함|$listed개' : 'My sounds|$listed') && inWindow('inspector-my-sounds') && has('inspector-instrument');
      await tap('inspector-my-sounds', 900);
      c['libraryWindow'] =
          has('my-sound-library') &&
          textsUnder('pad-sound-title') == (ko ? '내 소리 보관함' : 'My sounds') &&
          !has('pad-sound-mine') &&
          !has('pad-remove') &&
          inWindow('my-sound-library') &&
          inWindow('my-sound-export');
      final kitFile = p.join(exports.path, lang, 'HumTrack kit.sf2');
      fileAnswer = kitFile;
      tapOf('my-sound-export')!();
      c['kitExported'] = await waitUntil(() => has('my-sound-export-done') && File(kitFile).existsSync(), 10000);
      c['kitAsk'] = fileAsks.last == (ko ? 'HumTrack 내 소리.sf2 (사운드 폰트)' : 'HumTrack my sounds.sf2 (SoundFont)');
      c['kitNotice'] = textsUnder('my-sound-export-done') == (ko ? '내보냈어요 · HumTrack kit.sf2|폴더 열기' : 'Exported · HumTrack kit.sf2|Open folder');
      final kitBytes = File(kitFile).readAsBytesSync();
      m['kit'] = {'bytes': kitBytes.length, 'sounds': listed};
      c['kitIsSoundFont'] = String.fromCharCodes(kitBytes.sublist(0, 4)) == 'RIFF' && String.fromCharCodes(kitBytes.sublist(8, 12)) == 'sfbk' && !File('$kitFile.part').existsSync();
      await capture('$lang-d12-library');
      await tap('pad-sound-close', 800);

      // 13. a .mid goes out with the kit of the song's recorded sounds
      final midiFile = p.join(exports.path, lang, 'with kit.mid');
      fileAnswer = midiFile;
      await LoopPrefs.instance.setExportChoice(format: 'midi', audioType: 'wav', folder: '');
      await tap('top-export', 900);
      tapOf('export-go')!();
      c['midiWithKit'] = await waitUntil(() => !has('export-drawer') && File(midiFile).existsSync() && File(p.join(exports.path, lang, 'with kit.sf2')).existsSync(), 20000);
      await settle(500);
      c['midiNotice'] = textsUnder('export-done').contains(ko ? '내보냈어요 · with kit.mid, with kit.sf2' : 'Exported · with kit.mid, with kit.sf2');
      m['midi'] = {
        'mid': File(midiFile).existsSync() ? File(midiFile).lengthSync() : 0,
        'sf2': File(p.join(exports.path, lang, 'with kit.sf2')).existsSync() ? File(p.join(exports.path, lang, 'with kit.sf2')).lengthSync() : 0,
      };
      await capture('$lang-d13-midi-with-kit', wait: 200);
      fileAnswer = null;
      navigator!.pop();
      await settle(1200);
    }
    await LocaleService.instance.setLocale(const Locale('ko'));
    report['flutterErrors'] = errors;
    bool ok(Object? v) => v is Map ? v.values.every(ok) : v == true;
    report['passed'] = errors.isEmpty && checks.values.every(ok);
  } catch (e, stack) {
    report['error'] = e.toString();
    report['stack'] = stack.toString();
    report['flutterErrors'] = errors;
  }
  await File(p.join(out.path, 'native-verification.json')).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
