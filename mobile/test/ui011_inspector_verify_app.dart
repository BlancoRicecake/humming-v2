// QA-only Windows verification entry point for ui-011 (the desktop inspector:
// the Track tab, the Notes tab of the piano roll and the drum grid, no play
// chance; docs/specs/ui/ui-011-inspector.md). Never part of the product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written), opens the current
// EditScreen on a sandbox song and, through the widgets' own callbacks and
// pointer events made in code (not OS mouse / keyboard input), captures the
// inspector with the real fonts at the window size (ko, en), into
// UI011_ROOT/captures with native-verification.json. UI011_WAIT=1 keeps the
// window open after.
//
// Build: flutter build windows --debug --no-pub -t test/ui011_inspector_verify_app.dart
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI011_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-011\verify',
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

T? find<T extends Widget>([Key? key]) {
  T? result;
  void visit(Element element) {
    if (element.widget is T && (key == null || element.widget.key == key)) {
      result ??= element.widget as T;
    }
    element.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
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

Rect? rectOf(Key key) => _rectWhere((e) => e.widget.key == key);
Rect? rectOfType(String type) => _rectWhere((e) => e.widget.runtimeType.toString() == type);

/// The nearest GestureDetector tap above a Text showing [label], inside the
/// first widget of runtime type [under].
VoidCallback? tapOfText(String label, {required String under}) {
  VoidCallback? found;
  void visit(Element e, VoidCallback? tap) {
    if (found != null) return;
    final w = e.widget;
    if (w is GestureDetector && w.onTap != null) tap = w.onTap;
    if (w is Text && w.data == label && tap != null) {
      found = tap;
      return;
    }
    e.visitChildren((c) => visit(c, tap));
  }

  void start(Element e) {
    if (found != null) return;
    if (e.widget.runtimeType.toString() == under) {
      visit(e, null);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found;
}

/// The tap / press callback under [key]: a GestureDetector's onTap, an
/// InkResponse's onTap or a button's onPressed (the first one found).
VoidCallback? tapOf(Key key) {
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
    if (e.widget.key == key) {
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found;
}

Song _song() {
  PitchNote n(int midi, int step, int dur, {double chance = 1}) =>
      PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: 96, chance: chance);
  List<DrumNote> beat() => [
    for (var s = 0; s < 32; s += 2) DrumNote(kind: 'hihat', step: s, velocity: 70),
    for (var s = 0; s < 32; s += 8) DrumNote(kind: 'kick', step: s, velocity: 100, chance: s == 8 ? .5 : 1),
    for (var s = 4; s < 32; s += 8) DrumNote(kind: 'snare', step: s, velocity: 90),
  ];
  final a = Section(id: 'A', name: 'A', bars: 2)
    ..tracks['melody'] = TrackData(notes: [n(69, 0, 4, chance: .5), n(72, 4, 2), n(71, 6, 2), n(69, 8, 8), n(72, 16, 4), n(74, 20, 4), n(76, 24, 6)])
    ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < 32; s += 8) n(45, s, 6)])
    ..tracks['drums'] = TrackData(drums: beat());
  return Song(id: 'ui011-verify', title: '속성 패널 확인', bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [a]);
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
  final wait = Platform.environment['UI011_WAIT'] == '1';
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'mode': 'automatic part = widget callbacks and pointer events made in code (no OS mouse / keyboard input)',
    'wait': wait,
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

    Future<void> capture(String name) async {
      await settle(700);
      final view = WidgetsBinding.instance.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & view.size, pixelRatio: view.flutterView.devicePixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(p.join(out.path, '$name.png'));
      await file.writeAsBytes(png!.buffer.asUint8List());
      (report['captures'] as Map<String, dynamic>)[name] = {'file': file.path, 'width': image.width, 'height': image.height};
      image.dispose();
    }

    Future<void> tap(String key, [int ms = 500]) async {
      final f = tapOf(ValueKey(key));
      if (f == null) throw StateError('no tap callback under $key');
      f();
      await settle(ms);
    }

    var pointer = 900;
    Future<void> click(Offset at) async {
      final id = pointer++;
      GestureBinding.instance.handlePointerEvent(PointerDownEvent(pointer: id, position: at, kind: PointerDeviceKind.mouse));
      await settle(60);
      GestureBinding.instance.handlePointerEvent(PointerUpEvent(pointer: id, position: at, kind: PointerDeviceKind.mouse));
      await settle(500);
    }

    StepGrid? grid() => find<StepGrid>();

    /// Every text under [key], top to bottom of the tree, joined with "|".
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

    /// Any text on screen containing [word].
    bool says(String word) {
      var found = false;
      void visit(Element e) {
        if (found) return;
        final w = e.widget;
        if (w is Text && (w.data ?? '').toLowerCase().contains(word)) found = true;
        if (w is Tooltip && (w.message ?? '').toLowerCase().contains(word)) found = true;
        e.visitChildren(visit);
      }

      visit(WidgetsBinding.instance.rootElement!);
      return found;
    }

    bool tooltipOver(String key, String message) {
      var found = false;
      void visit(Element e, bool under) {
        if (found) return;
        final w = e.widget;
        final now = under || (w is Tooltip && w.message == message);
        if (now && w.key == ValueKey(key)) {
          found = true;
          return;
        }
        e.visitChildren((c) => visit(c, now));
      }

      visit(WidgetsBinding.instance.rootElement!, false);
      return found;
    }

    Future<Offset> noteAt(double step, int midi) async {
      final ladder = grid()!.ladder.reversed.toList();
      final row = ladder.indexWhere((r) => r.midi == midi);
      if (row < 0) throw StateError('row $midi is not shown');
      final scroll = find<SingleChildScrollView>(const ValueKey('pitch-grid-viewport'))!.controller!;
      final vp = rectOf(const ValueKey('pitch-grid-viewport'))!;
      var lane = rectOf(const ValueKey('pitch-grid-lane'))!;
      final rowH = lane.height / ladder.length;
      scroll.jumpTo(((row + .5) * rowH - vp.height / 2).clamp(0.0, scroll.position.maxScrollExtent).toDouble());
      await settle(200);
      lane = rectOf(const ValueKey('pitch-grid-lane'))!;
      final v = find<PitchGridSurface>()!.view!.view;
      return Offset(lane.left + (step - v.start) / v.length * lane.width, lane.top + (row + .5) * rowH);
    }

    final window = WidgetsBinding.instance.renderViews.first.size;
    measure['window'] = {'width': window.width, 'height': window.height};

    Future<void> pass(String lang, Size? box) async {
      final tag = '$lang-${box == null ? 'window' : '${box.width.toInt()}x${box.height.toInt()}'}';
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[tag] = c;
      measure[tag] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewEdit);
      await LoopPrefs.instance.setEditTracksFolded(false);
      await LoopPrefs.instance.setEditSurface('grid');
      await LoopPrefs.instance.setInspectorAdvancedOpen(false);
      await LoopPrefs.instance.setNotesAdvancedOpen(false);
      navigator!.push(
        MaterialPageRoute<void>(
          builder:
              (context) =>
                  box == null
                      ? EditScreen(song: _song())
                      : Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: box.width,
                          height: box.height,
                          child: MediaQuery(
                            data: MediaQuery.of(context).copyWith(size: box),
                            child: EditScreen(song: _song()),
                          ),
                        ),
                      ),
        ),
      );
      await settle(2000);
      Arrangement lanes() => find<Arrangement>()!;
      String idOf(TrackKind kind) => lanes().tracks.firstWhere((t) => t.kind == kind).id;
      Future<void> select(TrackKind kind) async {
        lanes().onSelect(idOf(kind));
        await settle(700);
      }

      // 1. the Track tab, every kind
      await select(TrackKind.pitched);
      final tab = rectOf(const ValueKey('inspector-track-tab'))!;
      bool inView(String key) => (rectOf(ValueKey(key))?.bottom ?? 9999) <= tab.bottom + .5;
      for (final gone in const ['inspector-solo', 'inspector-mute', 'inspector-hum', 'inspector-groove']) {
        c['gone:$gone'] = rectOf(ValueKey(gone)) == null;
      }
      c['melodyLines'] =
          textsUnder('inspector-instrument').startsWith(ko ? '악기|' : 'Instrument|') &&
          textsUnder('inspector-midi-import') == (ko ? 'MIDI 파일에서 가져오기' : 'Import from a MIDI file') &&
          textsUnder('inspector-clear') == (ko ? '노트 모두 지우기' : 'Delete all notes');
      c['octaveLine40'] = rectOf(const ValueKey('inspector-octave-line'))?.height == 40;
      c['volumeLine40'] = rectOf(const ValueKey('inspector-volume-line'))?.height == 40;
      c['melodyNoScroll'] = inView('inspector-clear');
      c['pencil'] = rectOf(const ValueKey('inspector-rename')) != null && tooltipOver('inspector-rename', ko ? '이름 바꾸기' : 'Rename');
      m['trackTabRoom'] = tab.bottom - (rectOf(const ValueKey('inspector-clear'))?.bottom ?? 0);
      await capture('$tag-01-track-melody');

      // the name in place
      await tap('inspector-rename', 700);
      final field = find<TextField>(const ValueKey('inspector-name-field'));
      c['renameField'] = field != null && field.controller!.selection.end == field.controller!.text.length && field.controller!.selection.start == 0;
      field?.controller!.text = ko ? '후렴 멜로디' : 'Hook';
      await capture('$tag-02-renaming');
      field?.onSubmitted?.call(field.controller!.text);
      await settle(600);
      final renamed = ko ? '후렴 멜로디' : 'Hook';
      c['renamedHere'] = textsUnder('inspector-track-name') == renamed;
      c['renamedOnRow'] = lanes().tools?.names[idOf(TrackKind.pitched)] == renamed;
      await tap('inspector-advanced', 600);
      c['advancedOpens'] = rectOf(const ValueKey('inspector-pan')) != null;
      await capture('$tag-03-track-advanced');
      await tap('inspector-advanced', 400);

      await select(TrackKind.drums);
      c['drumKit'] = textsUnder('inspector-instrument').startsWith(ko ? '드럼 세트|' : 'Drum kit|');
      c['drumNoOctave'] = rectOf(const ValueKey('inspector-octave-line')) == null;
      c['drumNoScroll'] = inView('inspector-clear');
      await capture('$tag-04-track-drums');

      await select(TrackKind.vocal);
      c['vocalLines'] =
          rectOf(const ValueKey('inspector-instrument')) == null &&
          rectOf(const ValueKey('inspector-midi-import')) == null &&
          textsUnder('inspector-clear') == (ko ? '녹음 지우기' : 'Delete the recording') &&
          textsUnder('inspector-track-summary') == (ko ? '녹음 없음' : 'No recording');
      await capture('$tag-05-track-vocal');

      // 2. the Notes tab of the piano roll
      await select(TrackKind.pitched);
      await click(await noteAt(1.5, 69));
      final footer = rectOf(const ValueKey('grid-notes-footer'));
      c['notesTab'] = rectOf(const ValueKey('grid-notes-tab')) != null && footer?.height == 48;
      for (final key in const ['notes-line-position', 'notes-line-octave', 'notes-line-length', 'notes-line-note-velocity', 'note-quantize', 'note-chord-stamp', 'note-arpeggiate']) {
        final r = rectOf(ValueKey(key));
        // The four lines must be in view. The three action rows need a
        // screen 720 tall (widget tests check that); this window is 681 tall
        // inside (and a box cannot be larger than the window), so for them
        // only the distance to the footer is recorded (negative = cut off).
        c['inView:$key'] = r != null && footer != null && (r.bottom <= footer.top + .5 || key.startsWith('note-'));
        m['bottomToFooter:$key'] = footer == null || r == null ? null : footer.top - r.bottom;
      }
      c['actionRows'] =
          textsUnder('note-quantize') == (ko ? '박자 맞추기' : 'Fix timing') &&
          textsUnder('note-quantize-settings') == '1/16' &&
          textsUnder('note-chord-stamp') == (ko ? '화음 넣기' : 'Add chord') &&
          textsUnder('note-arpeggiate') == (ko ? '아르페지오' : 'Arpeggio') &&
          textsUnder('note-arpeggiate-settings') == (ko ? '위로' : 'Up');
      for (final gone in const ['note-pitch-up', 'note-chance', 'note-multiple', 'note-select-all', 'note-humanize-settings', 'note-split']) {
        c['gone:$gone'] = rectOf(ValueKey(gone)) == null;
      }
      c['footerIcons'] =
          tooltipOver('note-duplicate', ko ? '복제' : 'Duplicate') &&
          tooltipOver('note-mute', ko ? '소리 끄기' : 'Mute') &&
          tooltipOver('note-lock', ko ? '잠금' : 'Lock') &&
          tooltipOver('note-delete', ko ? '삭제' : 'Delete') &&
          textsUnder('grid-notes-footer').isEmpty;
      await capture('$tag-06-notes');
      await tap('note-more', 700);
      c['advancedNotes'] =
          LoopPrefs.instance.notesAdvancedOpen.value &&
          textsUnder('note-split') == (ko ? '분할' : 'Split') &&
          textsUnder('note-legato') == (ko ? '레가토' : 'Legato') &&
          textsUnder('note-humanize') == (ko ? '휴머나이즈' : 'Humanize') &&
          textsUnder('notes-advanced-variation').startsWith(ko ? '강약 변화' : 'Variation');
      final tabScroll = find<SingleChildScrollView>();
      await capture('$tag-07-notes-advanced');
      // the bottom of the tab (scrolled), then back
      void scrollNotes(bool end) {
        void visit(Element e) {
          final w = e.widget;
          if (w is SingleChildScrollView && e.findAncestorWidgetOfExactType<Column>()?.key == const ValueKey('grid-notes-tab')) {
            final pos = Scrollable.maybeOf(e.findAncestorStateOfType<ScrollableState>()?.context ?? e)?.position;
            pos?.jumpTo(end ? pos.maxScrollExtent : 0);
          }
          e.visitChildren(visit);
        }

        visit(WidgetsBinding.instance.rootElement!);
      }

      scrollNotes(true);
      await capture('$tag-08-notes-advanced-end');
      scrollNotes(false);
      c['hadScrollView'] = tabScroll != null;

      // 3. no chance anywhere; the lane says velocity
      await tap('velocity-lane-fold', 800);
      c['laneNoSwitch'] = rectOf(const ValueKey('velocity-lane-chance')) == null && textsUnder('velocity-lane-velocity') == (ko ? '강약' : 'Velocity');
      c['noChanceWord'] = !says('확률') && !says('chance');
      c['chanceKept'] = grid()!.notes.any((n) => n.chance == .5);
      await capture('$tag-09-velocity-lane');
      await tap('velocity-lane-fold', 600);
      await tap('note-more', 400);

      // 4. the drum grid's Notes tab
      await select(TrackKind.drums);
      // drums keep their own side (pads first): to the grid
      tapOfText(ko ? '그리드' : 'Grid', under: 'EditScreen')?.call();
      await settle(900);
      final drums = find<DrumGrid>();
      c['drumGrid'] = drums != null && !drums.showChance;
      await tap('drum-select-mode', 600);
      final lanesRect = rectOf(const ValueKey('drum-grid-lanes'));
      if (lanesRect != null) {
        await click(Offset(lanesRect.left + lanesRect.width / 64, lanesRect.top + 10));
      }
      m['drumPicked'] = textsUnder('drum-notes-title');
      c['drumNotesTab'] = rectOf(const ValueKey('drum-notes-tab')) != null;
      if (c['drumNotesTab'] == true) {
        c['drumRows'] =
            rectOf(const ValueKey('notes-line-drum-velocity'))?.height == 40 &&
            textsUnder('drum-quantize') == (ko ? '박자 맞추기' : 'Fix timing') &&
            rectOf(const ValueKey('drum-time-left')) == null &&
            rectOf(const ValueKey('drum-chance')) == null;
        await tap('drum-more', 700);
        c['drumAdvanced'] = textsUnder('drum-humanize') == (ko ? '휴머나이즈' : 'Humanize');
        c['drumFooter'] = tooltipOver('drum-mute', ko ? '소리 끄기' : 'Mute') && tooltipOver('drum-delete', ko ? '삭제' : 'Delete');
        c['drumNoOldWords'] = !says('세기') && !says('확률') && !says('chance');
        await capture('$tag-10-drum-notes');
        await tap('drum-more', 400);
      }
      navigator!.pop();
      await settle(800);
    }

    await pass('ko', null);
    await pass('en', null);
    await LocaleService.instance.setLocale(const Locale('ko'));
    navigator!.push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: _song())));
    await settle(1500);
    report['flutterErrors'] = errors;
    bool ok(Object? v) => v is Map ? v.values.every(ok) : v == true;
    report['passed'] = errors.isEmpty && checks.values.every(ok);
  } catch (e, stack) {
    report['error'] = e.toString();
    report['stack'] = stack.toString();
    report['flutterErrors'] = errors;
  }
  await File(p.join(out.path, 'native-verification.json')).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
  if (wait) {
    debugPrint('[ui011-verify] automatic part done (passed=${report['passed']}); waiting for manual checks. Close the window to quit.');
    return;
  }
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
