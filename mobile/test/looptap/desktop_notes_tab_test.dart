// ui-011 B, C (docs/specs/ui/ui-011-inspector.md): the desktop Notes tab.
// Piano roll: the four lines, three action rows (left = do it, right = the
// value and its settings), the folded "Advanced" (saved), a footer of four
// icons named by their tooltips. Drum grid: velocity, fix timing, Advanced,
// two icons.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';
import 'package:provider/provider.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  @override
  Future<void> upsert(Song song) async {}
  @override
  bool get loaded => true;
}

PitchNote _n(int midi, double step, {double dur = 2, bool locked = false}) => PitchNote(
  midi: midi,
  freq: midiToFreq(midi),
  step: step.floor(),
  dur: dur.ceil(),
  offsetSteps: step - step.floor(),
  velocity: 100,
  locked: locked,
);

void main() {
  late Directory root;
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_notes_tab_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.editSurface.value = 'grid';
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<void> open(
    WidgetTester tester, {
    String locale = 'en',
    List<PitchNote>? melody,
    String track = 'melody',
    Size size = const Size(1280, 720),
  }) async {
    EditScreen.debugDesktopOverride = true;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['melody'] = TrackData(notes: melody ?? [_n(60, 0), _n(64, 8)])
      ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0, velocity: 100), DrumNote(kind: 'snare', step: 4, velocity: 90)]);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: Song(id: 'notes', title: 'Notes', bpm: 120, bars: 2, key: 'C', scale: 'major', sections: [sec])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await editTrack(tester, track);
    await tester.pumpAndSettle();
  }

  void editorTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if ((text.contains('notes_tab_parts.dart') || text.contains('step_grid.dart') || text.contains('drum_surface.dart')) && text.contains('overflowed')) errors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
      }
    });
  }

  Finder k(String key) => find.byKey(ValueKey(key));
  StepGrid grid(WidgetTester tester) => tester.widget<StepGrid>(find.byType(StepGrid));
  Future<void> tap(WidgetTester tester, String key) async {
    await tester.ensureVisible(k(key));
    await tester.tap(k(key));
    await tester.pumpAndSettle();
  }

  /// Click [step] on [midi]'s row (brought into view first).
  Future<void> clickNote(WidgetTester tester, double step, int midi) async {
    final ladder = grid(tester).ladder.reversed.toList();
    final row = ladder.indexWhere((r) => r.midi == midi);
    final scroll = tester.widget<SingleChildScrollView>(k('pitch-grid-viewport')).controller!;
    var lane = tester.getRect(k('pitch-grid-lane'));
    final vp = tester.getRect(k('pitch-grid-viewport'));
    final rowH = lane.height / ladder.length;
    scroll.jumpTo(((row + .5) * rowH - vp.height / 2).clamp(0.0, scroll.position.maxScrollExtent).toDouble());
    await tester.pump();
    lane = tester.getRect(k('pitch-grid-lane'));
    final v = tester.widget<PitchGridSurface>(find.byType(PitchGridSurface)).view!.view;
    await tester.tapAt(Offset(lane.left + (step - v.start) / v.length * lane.width, lane.top + (row + .5) * rowH));
    await tester.pumpAndSettle();
  }

  bool tooltip(String key, String message) =>
      find.ancestor(of: k(key), matching: find.byWidgetPredicate((w) => w is Tooltip && w.message == message)).evaluate().isNotEmpty;
  String textIn(WidgetTester tester, String key) =>
      tester.widgetList<Text>(find.descendant(of: k(key), matching: find.byType(Text))).map((t) => t.data ?? '').join('|');

  // (2026-12-01) the window as it first opens is 1264x681 inside: with lines
  // of 40 px the arpeggio row was cut by 23 px there
  editorTest('1264x681, the window as it first opens: the four lines and the three action rows are in view whole', (tester) async {
    await open(tester, size: const Size(1264, 681));
    await clickNote(tester, .5, 60);
    final footer = tester.getRect(k('grid-notes-footer'));
    for (final key in const [
      'notes-line-position',
      'notes-line-octave',
      'notes-line-length',
      'notes-line-note-velocity',
      'note-quantize',
      'note-chord-stamp',
      'note-arpeggiate',
    ]) {
      expect(tester.getRect(k(key)).bottom, lessThanOrEqualTo(footer.top), reason: '$key is in view');
    }
  });

  group('piano roll (B)', () {
    for (final locale in const ['ko', 'en']) {
      editorTest('$locale 1280x720: four lines, three action rows and the folded Advanced, nothing to scroll', (tester) async {
        await open(tester, locale: locale);
        final ko = locale == 'ko';
        await clickNote(tester, .5, 60);
        final footer = tester.getRect(k('grid-notes-footer'));
        const order = [
          'notes-line-position',
          'notes-line-octave',
          'notes-line-length',
          'notes-line-note-velocity',
          'note-quantize',
          'note-chord-stamp',
          'note-arpeggiate',
          'note-more',
        ];
        double last = 0;
        for (final key in order) {
          final r = tester.getRect(k(key));
          expect(r.top, greaterThanOrEqualTo(last), reason: '$key comes next');
          // the four lines and the three rows are in view whole; the folded
          // Advanced starts in view (six tracks above leave it no more room)
          if (key == 'note-more') {
            expect(r.top, lessThan(footer.top), reason: 'Advanced starts in view');
          } else {
            expect(r.bottom, lessThanOrEqualTo(footer.top), reason: '$key is in view');
          }
          last = r.top;
        }
        debugPrint('[ui-011] 1280x720 $locale: arpeggio row ends ${(footer.top - tester.getRect(k('note-arpeggiate')).bottom).toStringAsFixed(1)} px above the footer, Advanced header ${(tester.getRect(k('note-more')).bottom - footer.top).toStringAsFixed(1)} px past it');
        // an action row: name at the left, the value and a chevron at the right
        expect(textIn(tester, 'note-quantize'), ko ? '박자 맞추기' : 'Fix timing');
        expect(textIn(tester, 'note-quantize-settings'), '1/16');
        expect(textIn(tester, 'note-chord-stamp'), ko ? '화음 넣기' : 'Add chord');
        expect(textIn(tester, 'note-chord-settings'), isNotEmpty);
        expect(textIn(tester, 'note-arpeggiate'), ko ? '아르페지오' : 'Arpeggio');
        expect(textIn(tester, 'note-arpeggiate-settings'), ko ? '위로' : 'Up');
        for (final key in const ['note-quantize', 'note-chord-stamp', 'note-arpeggiate']) {
          // a 34 px row: 32 inside its 1 px border
          expect(tester.getSize(k(key)).height, 32, reason: key);
        }
        expect(tester.getRect(k('note-quantize')).right, lessThanOrEqualTo(tester.getRect(k('note-quantize-settings')).left));
        // folded: none of what is inside
        expect(find.descendant(of: find.ancestor(of: k('note-more'), matching: find.byType(Column)).first, matching: find.text(ko ? '고급' : 'Advanced')), findsOneWidget);
        for (final key in const ['note-split', 'note-glue', 'note-legato', 'note-fit-scale', 'note-humanize', 'note-velocity-deviation']) {
          expect(k(key), findsNothing, reason: key);
        }
        // gone for good on the desktop
        for (final key in const ['note-pitch-up', 'note-pitch-down', 'note-chance', 'note-multiple', 'note-select-all', 'note-humanize-settings']) {
          expect(k(key), findsNothing, reason: key);
        }
        expect(find.text(ko ? '더 보기' : 'More'), findsNothing);
        expect(errors, isEmpty);
      });
    }

    editorTest('an action row: the left does it now, the right opens its settings', (tester) async {
      await open(tester, melody: [_n(60, .4), _n(64, 8)]);
      await clickNote(tester, .9, 60);
      await tap(tester, 'note-quantize');
      expect(grid(tester).notes.firstWhere((n) => n.midi == 60).startSteps, 0, reason: 'quantized at once');
      expect(find.byType(BottomSheet), findsNothing);
      await tap(tester, 'note-quantize-settings');
      expect(find.byType(BottomSheet).evaluate().isNotEmpty || find.byType(Dialog).evaluate().isNotEmpty, isTrue, reason: 'the settings sheet');
      Navigator.of(tester.element(find.byType(Navigator).last)).maybePop();
      await tester.pumpAndSettle();
      // chord: the left adds notes under the picked one
      final before = grid(tester).notes.length;
      await clickNote(tester, 8.5, 64);
      await tap(tester, 'note-chord-stamp');
      expect(grid(tester).notes.length, greaterThan(before));
      tester.widget<DesktopCommands>(find.byType(DesktopCommands)).undo();
      await tester.pumpAndSettle();
      expect(grid(tester).notes.length, before);
    });

    editorTest('Advanced: velocity variation and five buttons; the fold is remembered; humanize: right click = settings', (tester) async {
      await open(tester, locale: 'ko');
      await clickNote(tester, .5, 60);
      expect(LoopPrefs.instance.notesAdvancedOpen.value, isFalse);
      await tap(tester, 'note-more');
      expect(LoopPrefs.instance.notesAdvancedOpen.value, isTrue);
      expect(find.descendant(of: k('notes-advanced-variation'), matching: find.text('강약 변화')), findsOneWidget);
      expect(find.descendant(of: k('notes-advanced-variation'), matching: k('note-velocity-deviation')), findsOneWidget);
      const labels = {'note-split': '분할', 'note-glue': '붙이기', 'note-legato': '레가토', 'note-fit-scale': '스케일에 맞추기', 'note-humanize': '휴머나이즈'};
      for (final e in labels.entries) {
        expect(textIn(tester, e.key), e.value);
        expect(tester.getSize(k(e.key)).height, 30, reason: e.key);
      }
      expect(tooltip('note-humanize', '휴머나이즈 · 길게 누르거나 우클릭하면 설정'), isTrue);
      await tester.ensureVisible(k('note-humanize'));
      await tester.tap(k('note-humanize'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet).evaluate().isNotEmpty || find.byType(Dialog).evaluate().isNotEmpty, isTrue, reason: 'humanize settings');
      Navigator.of(tester.element(find.byType(Navigator).last)).maybePop();
      await tester.pumpAndSettle();
      // another note, another track's grid: still open
      await clickNote(tester, 8.5, 64);
      expect(k('note-split'), findsOneWidget);
      await tap(tester, 'note-more');
      expect(LoopPrefs.instance.notesAdvancedOpen.value, isFalse);
      expect(k('note-split'), findsNothing);
    });

    for (final locale in const ['ko', 'en']) {
      editorTest('$locale: the footer is four icons with their names as tooltips; only delete is red; they work', (tester) async {
        await open(tester, locale: locale, melody: [_n(60, 0), _n(64, 8), _n(67, 16, locked: true)]);
        final ko = locale == 'ko';
        await clickNote(tester, .5, 60);
        final footer = tester.getRect(k('grid-notes-footer'));
        expect(footer.height, 48);
        final names = ko ? ['복제', '소리 끄기', '잠금', '삭제'] : ['Duplicate', 'Mute', 'Lock', 'Delete'];
        const keys = ['note-duplicate', 'note-mute', 'note-lock', 'note-delete'];
        for (var i = 0; i < 4; i++) {
          final r = tester.getRect(k(keys[i]));
          expect(footer.contains(r.center), isTrue, reason: keys[i]);
          expect(r.width, greaterThanOrEqualTo(36));
          expect(r.height, greaterThanOrEqualTo(36));
          expect(tooltip(keys[i], names[i]), isTrue, reason: '${keys[i]} tooltip ${names[i]}');
          expect(find.descendant(of: k(keys[i]), matching: find.byType(Text)), findsNothing, reason: 'an icon, no label');
        }
        Color iconColor(String key) => tester.widget<Icon>(find.descendant(of: k(key), matching: find.byType(Icon))).color!;
        expect(iconColor('note-delete'), isNot(iconColor('note-mute')));
        expect(iconColor('note-duplicate'), iconColor('note-mute'));

        // mute <-> unmute, lock <-> unlock: the icon's name follows
        await tap(tester, 'note-mute');
        expect(grid(tester).notes.firstWhere((n) => n.midi == 60).muted, isTrue);
        expect(tooltip('note-mute', ko ? '소리 켜기' : 'Unmute'), isTrue);
        await tap(tester, 'note-mute');
        await tap(tester, 'note-lock');
        expect(grid(tester).notes.firstWhere((n) => n.midi == 60).locked, isTrue);
        expect(tooltip('note-lock', ko ? '잠금 풀기' : 'Unlock'), isTrue);
        // a locked note: only unlock works
        expect(tester.widget<TextButton>(k('note-delete')).onPressed, isNull);
        expect(tester.widget<TextButton>(k('note-duplicate')).onPressed, isNull);
        await tap(tester, 'note-lock');
        await tap(tester, 'note-duplicate');
        expect(grid(tester).notes.where((n) => n.midi == 60), hasLength(2));
        await tap(tester, 'note-delete');
        expect(grid(tester).notes.where((n) => n.midi == 60), hasLength(1));
        expect(errors, isEmpty);
      });
    }
  });

  editorTest('another track selected with the Notes tab open: the tab lets go of the old grid in the same frame', (tester) async {
    await open(tester);
    await clickNote(tester, .5, 60);
    expect(k('grid-notes-tab'), findsOneWidget);
    await tap(tester, 'note-more');
    final lanes = tester.widget<Arrangement>(find.byType(Arrangement));
    // to the drums (pads: no grid at all), then to the bass (another grid)
    lanes.onSelect(lanes.tracks.firstWhere((m) => m.kind == TrackKind.drums).id);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(k('grid-notes-tab'), findsNothing);
    lanes.onSelect(lanes.tracks.firstWhere((m) => m.kind == TrackKind.pitched).id);
    await tester.pumpAndSettle();
    await clickNote(tester, 8.5, 64);
    expect(k('grid-notes-tab'), findsOneWidget);
    lanes.onSelect(lanes.tracks.firstWhere((m) => m.kind == TrackKind.bass).id);
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(k('grid-notes-tab'), findsNothing, reason: 'nothing picked on the bass');
  });

  group('drum grid (C)', () {
    Future<void> pickAll(WidgetTester tester) async {
      // (ui-010: a drum track is always on its grid)
      await tester.tap(k('drum-select-mode'));
      await tester.pumpAndSettle();
      await tester.tap(k('drum-grid-lanes'), warnIfMissed: false);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      await tester.tap(k('inspector-tab-notes'));
      await tester.pumpAndSettle();
    }

    for (final locale in const ['ko', 'en']) {
      editorTest('$locale: velocity, fix timing, Advanced (variation, humanize), two footer icons; no position, chance or "세기"', (tester) async {
        await open(tester, locale: locale, track: 'drums');
        final ko = locale == 'ko';
        await pickAll(tester);
        expect(k('drum-notes-tab'), findsOneWidget);
        expect(tester.widget<DrumGrid>(find.byType(DrumGrid)).notes, hasLength(2));
        expect(tester.widget<Text>(k('drum-notes-title')).data, ko ? '고른 노트 2개' : '2 notes selected');
        expect(tester.getSize(k('notes-line-drum-velocity')).height, 34);
        expect(find.descendant(of: k('notes-line-drum-velocity'), matching: find.text(ko ? '강약' : 'Velocity')), findsOneWidget);
        expect(find.descendant(of: k('notes-line-drum-velocity'), matching: k('drum-velocity')), findsOneWidget);
        expect(textIn(tester, 'drum-quantize'), ko ? '박자 맞추기' : 'Fix timing');
        expect(textIn(tester, 'drum-quantize-settings'), '1/16');
        expect(k('drum-humanize'), findsNothing, reason: 'folded');
        for (final gone in const ['drum-time-left', 'drum-time-right', 'drum-chance', 'drum-humanize-settings']) {
          expect(k(gone), findsNothing, reason: gone);
        }
        await tap(tester, 'drum-more');
        expect(find.descendant(of: k('notes-advanced-variation'), matching: find.text(ko ? '강약 변화' : 'Variation')), findsOneWidget);
        expect(textIn(tester, 'drum-humanize'), ko ? '휴머나이즈' : 'Humanize');
        // the Notes tab never says "세기" on the desktop
        expect(find.descendant(of: k('drum-notes-tab'), matching: find.textContaining('세기')), findsNothing);
        // the footer
        final footer = tester.getRect(k('drum-notes-footer'));
        expect(footer.height, 48);
        expect(tooltip('drum-mute', ko ? '소리 끄기' : 'Mute'), isTrue);
        expect(tooltip('drum-delete', ko ? '삭제' : 'Delete'), isTrue);
        for (final key in const ['drum-mute', 'drum-delete']) {
          expect(footer.contains(tester.getRect(k(key)).center), isTrue);
          expect(find.descendant(of: k(key), matching: find.byType(Text)), findsNothing);
        }
        await tap(tester, 'drum-mute');
        expect(tester.widget<DrumGrid>(find.byType(DrumGrid)).notes.every((n) => n.muted), isTrue);
        expect(tooltip('drum-mute', ko ? '소리 켜기' : 'Unmute'), isTrue);
        await tap(tester, 'drum-delete');
        expect(tester.widget<DrumGrid>(find.byType(DrumGrid)).notes, isEmpty);
        expect(errors, isEmpty);
      });
    }
  });

  group('saved', () {
    late Directory prefsRoot;
    setUp(() async {
      prefsRoot = await Directory.systemTemp.createTemp('humtrack_notes_tab_prefs_');
      LoopPrefs.rootOverride = prefsRoot;
    });
    tearDown(() async {
      LoopPrefs.rootOverride = null;
      LoopPrefs.instance.debugAllowReload();
      LoopPrefs.instance.resetGridLayout();
      await prefsRoot.delete(recursive: true);
    });

    test('notesAdvancedOpen: folded by default, saved, back after a restart', () async {
      expect(LoopPrefs.instance.notesAdvancedOpen.value, isFalse);
      await LoopPrefs.instance.setNotesAdvancedOpen(true);
      final saved = jsonDecode(await File('${prefsRoot.path}/looptap/prefs.json').readAsString()) as Map;
      expect(saved['notesAdvancedOpen'], isTrue);
      LoopPrefs.instance.resetGridLayout();
      expect(LoopPrefs.instance.notesAdvancedOpen.value, isFalse);
      LoopPrefs.instance.debugAllowReload();
      await LoopPrefs.instance.bootstrap();
      expect(LoopPrefs.instance.notesAdvancedOpen.value, isTrue);
    });
  });
}
