// QA-only Windows verification entry point for ui-009 (desktop edit view: the
// thin track list and its fold, the grid's tool row, the Key popover, the
// piano keys, the one-line Notes tab; docs/specs/ui/ui-009-edit-view-grid.md).
// Never part of the product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written), opens the current
// EditScreen on a sandbox song and, through the widgets' own callbacks and
// pointer events made in code (not OS mouse / keyboard input), captures the
// edit view with the real fonts at the window size and in a 960x600 box, into
// UI009_ROOT/captures with native-verification.json. UI009_WAIT=1 keeps the
// window open after.
//
// Build: flutter build windows --debug --no-pub -t test/ui009_edit_grid_verify_app.dart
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
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI009_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-009\verify',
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
  PitchNote n(int midi, int step, int dur) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: 96);
  List<DrumNote> beat() => [
    for (var s = 0; s < 32; s += 2) DrumNote(kind: 'hihat', step: s, velocity: 70),
    for (var s = 0; s < 32; s += 8) DrumNote(kind: 'kick', step: s, velocity: 100),
    for (var s = 4; s < 32; s += 8) DrumNote(kind: 'snare', step: s, velocity: 90),
  ];
  final a = Section(id: 'A', name: 'A', bars: 2)
    ..tracks['melody'] = TrackData(notes: [n(69, 0, 4), n(72, 4, 2), n(71, 6, 2), n(69, 8, 8), n(72, 16, 4), n(74, 20, 4), n(76, 24, 6)])
    ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < 32; s += 8) n(45, s, 6)])
    ..tracks['drums'] = TrackData(drums: beat());
  return Song(id: 'ui009-verify', title: '음 넣는 화면 확인', bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [a]);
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
  final wait = Platform.environment['UI009_WAIT'] == '1';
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

    // a mouse click made in code at a screen point (not OS input)
    var pointer = 900;
    Future<void> click(Offset at, {int buttons = kPrimaryButton}) async {
      final id = pointer++;
      GestureBinding.instance.handlePointerEvent(PointerDownEvent(pointer: id, position: at, kind: PointerDeviceKind.mouse, buttons: buttons));
      await settle(60);
      GestureBinding.instance.handlePointerEvent(PointerUpEvent(pointer: id, position: at, kind: PointerDeviceKind.mouse));
      await settle(500);
    }

    StepGrid? grid() => find<StepGrid>();
    String? textUnder(String key) {
      String? found;
      void visit(Element e) {
        if (found != null) return;
        final w = e.widget;
        if (w is Text && w.data != null) found = w.data;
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

    /// Screen point of [step] on [midi]'s row, the row brought into view.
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
      final size = box ?? window;
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[tag] = c;
      measure[tag] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewEdit);
      await LoopPrefs.instance.setEditTracksFolded(false);
      await LoopPrefs.instance.setEditSurface('pads');
      await LoopPrefs.instance.setGridInKeyOnly(true);
      await LoopPrefs.instance.setScaleSnap(false);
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
      find<Arrangement>()!.onSelect('melody');
      await settle(600);

      // 1. the thin track list, pads (the first run's side)
      final header = rectOf(const ValueKey('arrangement-thin-header'));
      c['thinHeader28'] = header?.height == 28;
      final tracks = find<Arrangement>()!.tracks;
      final list = rectOf(const ValueKey('edit-timeline'));
      m['tracks'] = tracks.length;
      m['trackList'] = list?.height;
      final rows = [for (final t in tracks) rectOf(ValueKey('track-label-${t.id}'))];
      c['rows23'] = rows.every((r) => r != null && r.height == 23);
      // at the window size every track is in view (the 960x600 box scrolls the list)
      c['everyTrackInView'] = box != null || (list != null && rows.every((r) => r != null && r.bottom <= list.bottom + .5));
      for (final gone in const ['timeline-zoom-in', 'timeline-zoom-out', 'timeline-ruler', 'section-add', 'song-section-band']) {
        c['gone:$gone'] = rectOf(ValueKey(gone)) == null;
      }
      c['sectionChip'] = textUnder('edit-section-chip') == (ko ? 'A · 2마디' : 'A · 2 bars');
      c['foldButton30x16'] = rectOf(const ValueKey('edit-tracks-fold'))?.size == const Size(30, 16);
      c['padsFirst'] = grid() == null && rectOf(const ValueKey('pads-melody')) != null;
      c['humSaysHum'] = textUnder('desktop-hum') == (ko ? '허밍' : 'Hum');
      c['noKeyButtonOnPads'] = rectOf(const ValueKey('grid-key')) == null;
      await capture('$tag-01-pads');

      // 2. the grid, the Add tool
      final toGrid = tapOfText(ko ? '그리드' : 'Grid', under: 'EditScreen');
      if (toGrid == null) throw StateError('no Pads | Grid switch');
      toGrid();
      await settle(900);
      c['gridShown'] = grid() != null;
      c['surfaceSaved'] = LoopPrefs.instance.editSurface.value == 'grid';
      for (final key in const ['note-draw', 'note-select', 'note-erase']) {
        c['tool36x30:$key'] = rectOf(ValueKey(key))?.size == const Size(36, 30);
      }
      c['noteOrChord'] = textUnder('grid-add-single') == (ko ? '한 음' : 'Note') && textUnder('grid-chord-stamp') == (ko ? '코드' : 'Chord');
      for (final gone in const ['note-area', 'note-scale-snap', 'note-copy', 'note-paste', 'grid-picked-count']) {
        c['gone:$gone'] = rectOf(ValueKey(gone)) == null;
      }
      c['keyButton'] = textUnder('grid-key') == (ko ? '키' : 'Key');
      final hum = rectOf(const ValueKey('desktop-hum'));
      final keyButton = rectOf(const ValueKey('grid-key'));
      c['keyLeftOfHumInWindow'] = hum != null && keyButton != null && keyButton.right <= hum.left && hum.right <= size.width + .5;
      c['pianoKeys54'] = rectOf(const ValueKey('pitch-grid-keys'))?.width == 54 && find<PitchGridSurface>()!.pianoKeys;
      final lane = rectOf(const ValueKey('pitch-grid-lane'))!;
      final viewport = rectOf(const ValueKey('pitch-grid-viewport'))!;
      final rowH = lane.height / grid()!.ladder.length;
      m['rowHeight'] = rowH;
      m['gridViewport'] = viewport.height;
      m['rowsInView'] = viewport.height / rowH;
      // the window is 1264x681 here (a 1280x720 outer window): the 15-row
      // promise is for 1280x720 and is checked in the widget tests
      c['rows20'] = (rowH - 20).abs() < .01;
      await noteAt(8.5, 69);
      await capture('$tag-02-grid-add');

      // 3. a click on a note with the Add tool: picked, the Notes tab
      await click(await noteAt(1.5, 69));
      c['clickPicks'] = textUnder('grid-picked-count') == (ko ? '1개 고름' : '1 selected');
      c['copyShown'] = rectOf(const ValueKey('note-copy')) != null;
      c['pasteHidden'] = rectOf(const ValueKey('note-paste')) == null;
      c['noNewNote'] = grid()!.notes.length == 7;
      if (box == null) {
        final footer = rectOf(const ValueKey('grid-notes-footer'));
        c['notesTab'] = rectOf(const ValueKey('grid-notes-tab')) != null;
        c['notesTitle'] = textUnder('grid-notes-title') == (ko ? '고른 노트 1개' : '1 note selected');
        for (final line in const ['notes-line-position', 'notes-line-octave', 'notes-line-length', 'notes-line-note-velocity']) {
          final r = rectOf(ValueKey(line));
          c['line40:$line'] = r != null && r.height == 40 && footer != null && r.bottom <= footer.top + .5;
        }
        final snap = rectOf(const ValueKey('note-snap')), position = rectOf(const ValueKey('notes-line-position'));
        c['snapAtRightEnd'] = snap != null && position != null && (position.right - 12 - snap.right).abs() < 1.5;
      }
      await capture('$tag-03-note-picked');
      await tap('note-copy');
      c['pasteAfterCopy'] = rectOf(const ValueKey('note-paste')) != null;

      // 4. a new note is picked; a right click removes it
      await click(await noteAt(28.5, 72));
      c['placedIsPicked'] = grid()!.notes.length == 8 && textUnder('grid-picked-count') == (ko ? '1개 고름' : '1 selected');
      await capture('$tag-04-note-placed');
      await click(await noteAt(28.5, 72), buttons: kSecondaryButton);
      c['rightClickDeletes'] = grid()!.notes.length == 7;

      // 5. the Key popover
      await tap('grid-key', 700);
      final popover = rectOf(const ValueKey('grid-key-popover'));
      c['keyPopover'] = popover != null && popover.right <= size.width + .5;
      c['keySwitches'] = rectOf(const ValueKey('grid-in-key-only')) != null && rectOf(const ValueKey('grid-scale-snap')) != null;
      await capture('$tag-05-key-popover');
      await tap('grid-in-key-only', 700);
      c['switchKeepsPopover'] = rectOf(const ValueKey('grid-key-popover')) != null && grid()!.ladder.length == 128;
      await tap('grid-key', 500);
      c['popoverCloses'] = rectOf(const ValueKey('grid-key-popover')) == null;

      // 6. every semitone row: the keys interlock
      await noteAt(8.5, 69);
      await capture('$tag-06-all-rows');
      await LoopPrefs.instance.setGridInKeyOnly(true);
      await settle(600);

      // 7. Chord, Select, Erase
      await click(await noteAt(30.5, 64)); // (a note: Esc-free way to drop the pick is the next tool)
      await click(await noteAt(30.5, 64), buttons: kSecondaryButton);
      await tap('grid-chord-stamp');
      await capture('$tag-07-chord');
      await tap('grid-add-single');
      await tap('note-select');
      c['selectHidesNoteOrChord'] = rectOf(const ValueKey('grid-add-single')) == null;
      await capture('$tag-08-select');
      await tap('note-erase');
      await capture('$tag-09-erase');
      await tap('note-draw');

      // 8. the list folded; the chip picks the track
      final before = rectOf(const ValueKey('pitch-grid-viewport'))!.height;
      await tap('edit-tracks-fold', 800);
      final folded = rectOf(const ValueKey('pitch-grid-viewport'))!.height;
      m['gridViewportFolded'] = folded;
      c['foldGivesTheGridRoom'] = folded > before + 100 && LoopPrefs.instance.editTracksFolded.value;
      c['foldedListGone'] = rectOf(const ValueKey('arrangement-thin-header')) == null;
      await capture('$tag-10-folded');
      await tap('minimap-arrange', 900);
      c['trackPicker'] = rectOf(const ValueKey('edit-track-pick-bass')) != null;
      await capture('$tag-11-track-picker');
      await tap('edit-track-pick-bass', 900);
      c['pickedBass'] = grid() != null && grid()!.notes.length == 4;
      c['bassOpensOnGridToo'] = grid() != null;
      await tap('edit-tracks-fold', 800);
      c['unfolds'] = rectOf(const ValueKey('arrangement-thin-header')) != null && !LoopPrefs.instance.editTracksFolded.value;
      await capture('$tag-12-bass-grid');
      c['inWindow'] = (rectOf(const ValueKey('desktop-hum'))?.right ?? 9999) <= size.width + .5;
      navigator!.pop();
      await settle(800);
    }

    await pass('ko', null);
    await pass('ko', const Size(960, 600));
    await pass('en', const Size(960, 600));
    await LocaleService.instance.setLocale(const Locale('ko'));
    await LoopPrefs.instance.setEditSurface('grid');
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
    debugPrint('[ui009-verify] automatic part done (passed=${report['passed']}); waiting for manual checks. Close the window to quit.');
    return;
  }
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
