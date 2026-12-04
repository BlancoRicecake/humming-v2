// ui-029 A (docs/specs/ui/ui-029-tablet-wide-layout.md, PWO-09): a tablet
// whose window is large enough shows the desktop layout, and the layout
// follows the window (split view, a resized window, a turn to portrait).
//
// The device here is a touch device (the phone harness); the screen sizes
// are the work order's four and the smallest tablet that qualifies. The
// numbers in the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';

import '../support/phone_editor.dart';

const kTabletAir = Size(1180, 820);
const kTablets = [
  ('1180x820', kTabletAir),
  ('1280x800', Size(1280, 800)),
  ('1366x1024', Size(1366, 1024)),
  ('1024x768', Size(1024, 768)),
  ('1007x601', Size(1007, 601)),
];

PitchNote _n(int midi, int step, int dur) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur);

void main() {
  final h = PhoneEditorHarness();
  setUp(() async {
    await h.setUp();
    LayoutMode.debugDeviceShortSide = 820;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    LoopPrefs.instance.inspectorOpen.value = true;
  });
  tearDown(() async {
    LayoutMode.debugDeviceShortSide = null;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// The device's window (what MediaQuery says; the phone harness's surface
  /// size alone does not change it).
  void window(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
  }

  bool desktopShown() => find.byType(DesktopTopBar).evaluate().isNotEmpty;
  bool phoneShown() => k('phone-top-bar').evaluate().isNotEmpty;

  Song song({String id = 'tab'}) {
    final s = h.song(id: id, tracks: const ['melody', 'bass', 'drums', 'vocal']);
    s.sections.first.tracks['melody']!.pitchNotes.addAll([
      _n(69, 0, 4),
      _n(72, 4, 4),
      _n(71, 8, 8),
    ]);
    for (final step in [0, 8, 16, 24]) {
      s.sections.first.tracks['drums']!.drumNotes.add(DrumNote(kind: 'kick', step: step));
    }
    return s;
  }

  group('the rule', () {
    test('1, 3. a PC is always wide; a touch device needs a tablet\'s screen and a window of 960 x 600', () {
      LayoutMode.debugDesktopOverride = true;
      expect(LayoutMode.wideFor(const Size(400, 300)), isTrue);
      LayoutMode.debugDesktopOverride = false;
      LayoutMode.debugDeviceShortSide = 820;
      expect(LayoutMode.wideFor(kTabletAir), isTrue);
      expect(LayoutMode.wideFor(const Size(960, 600)), isTrue);
      expect(LayoutMode.wideFor(const Size(959, 820)), isFalse, reason: 'split view');
      expect(LayoutMode.wideFor(const Size(1180, 599)), isFalse, reason: 'a low window');
      expect(LayoutMode.wideFor(const Size(820, 1180)), isFalse, reason: 'portrait');
      // a phone, however wide its window
      LayoutMode.debugDeviceShortSide = 430;
      expect(LayoutMode.wideFor(const Size(932, 430)), isFalse);
      expect(LayoutMode.wideFor(const Size(1280, 720)), isFalse);
      LayoutMode.debugDeviceShortSide = 599;
      expect(LayoutMode.wideFor(const Size(1280, 720)), isFalse);
      // (a device that is not a PC is a touch device)
      expect(LayoutMode.touch, isTrue);
      expect(LayoutMode.desktopOs, isFalse);
    });

    testWidgets('1. a phone keeps the phone layout', (tester) async {
      LayoutMode.debugDeviceShortSide = 390;
      window(tester, kPhone);
      await h.open(tester, song());
      expect(phoneShown(), isTrue);
      expect(desktopShown(), isFalse);
    });
  });

  group('the editor on a tablet', () {
    for (final (name, size) in kTablets) {
      for (final (words, locale, long) in const [('ko', 'ko', false), ('en', 'en', false), ('long', 'ko', true)]) {
        testWidgets('2. the desktop layout, nothing overflows: $name $words', (tester) async {
          LayoutMode.debugDeviceShortSide = size.shortestSide;
          window(tester, size);
          await h.open(tester, song(id: 'tab-$name-$words'), size: size, locale: locale, long: long);
          expect(desktopShown(), isTrue);
          expect(phoneShown(), isFalse);
          expect(k('view-edit'), findsOneWidget);
          expect(h.overflows, isEmpty, reason: 'edit view, melody');
          // every track's editing screen
          for (final track in ['drums', 'bass', 'vocal']) {
            tester.widget<Arrangement>(find.byType(Arrangement)).onSelect(track);
            await tester.pumpAndSettle();
            expect(h.overflows, isEmpty, reason: 'edit view, $track');
          }
          await tester.tap(k('view-arrange'));
          await tester.pumpAndSettle();
          expect(h.overflows, isEmpty, reason: 'arrange view');
        });
      }
    }

    // (the sweep at a tablet's sizes: large device text, the mixer, the
    // song list)
    for (final (name, size) in kTablets) {
      for (final locale in const ['ko', 'en']) {
        testWidgets('2. large text (1.3): the editor, the mixer and the song list do not overflow: $name $locale', (
          tester,
        ) async {
          LayoutMode.debugDeviceShortSide = size.shortestSide;
          window(tester, size);
          await h.open(tester, song(id: 'big-$name-$locale'), size: size, locale: locale, textScale: 1.3);
          expect(desktopShown(), isTrue);
          expect(h.overflows, isEmpty, reason: 'edit view');
          tester.widget<Arrangement>(find.byType(Arrangement)).onSelect('drums');
          await tester.pumpAndSettle();
          expect(h.overflows, isEmpty, reason: 'drums');
          await tester.tap(k('view-arrange'));
          await tester.pumpAndSettle();
          expect(h.overflows, isEmpty, reason: 'arrange view');
          await tester.tap(k('top-mixer'));
          await tester.pumpAndSettle();
          expect(h.overflows, isEmpty, reason: 'the mixer');
          h.store.library.addAll([for (var i = 0; i < 5; i++) song(id: 'big-l$i-$name-$locale')]);
          await h.openWidget(tester, const SongsScreen(), locale: locale, textScale: 1.3);
          await tester.pumpAndSettle();
          expect(k('songs-select'), findsOneWidget);
          expect(h.overflows, isEmpty, reason: 'the song list');
        });
      }
    }

    testWidgets('2. the song list is the desktop one', (tester) async {
      h.store.library.addAll([for (var i = 0; i < 5; i++) song(id: 'l$i')]);
      window(tester, kTabletAir);
      await tester.binding.setSurfaceSize(kTabletAir);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await h.openWidget(tester, const SongsScreen());
      await tester.pumpAndSettle();
      expect(k('songs-select'), findsOneWidget, reason: 'the desktop header\'s button');
      expect(h.overflows, isEmpty);
      window(tester, const Size(700, 820));
      await tester.binding.setSurfaceSize(const Size(700, 820));
      await tester.pumpAndSettle();
      expect(k('songs-select'), findsNothing);
      expect(h.overflows, isEmpty);
    });
  });

  group('the layout follows the window', () {
    Future<void> resize(WidgetTester tester, Size size) async {
      window(tester, size);
      await tester.binding.setSurfaceSize(size);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('4. narrow: the phone layout; wide again: the desktop layout. The song, the changes, undo, the track and the view stay', (
      tester,
    ) async {
      window(tester, kTabletAir);
      await h.open(tester, song(), size: kTabletAir);
      expect(desktopShown(), isTrue);
      // a change, on the bass track, in the edit view
      tester.widget<Arrangement>(find.byType(Arrangement)).onSelect('bass');
      await tester.pumpAndSettle();
      h.editor(tester).debugAddNotesToActive([_n(45, 0, 8)]);
      await tester.pump();
      List<PitchNote> bass() => h.editor(tester).debugSections.first.tracks['bass']!.pitchNotes;
      expect(bass(), hasLength(1));

      await resize(tester, const Size(700, 820));
      expect(phoneShown(), isTrue, reason: 'split view');
      expect(desktopShown(), isFalse);
      expect(bass(), hasLength(1));
      // the same side: the edit view, the bass track
      expect(k('phone-tool-row'), findsOneWidget);
      expect(find.descendant(of: k('phone-track-chip'), matching: find.text('베이스')), findsOneWidget);
      expect(h.overflows, isEmpty);
      // a change made here, in the phone layout: the tempo (it is in undo)
      final bpm = (await h.save(tester)).bpm;
      await tester.tap(k('phone-bpm'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('템포 높이기'));
      await tester.pumpAndSettle();
      Navigator.of(tester.element(k('playback-settings'))).pop();
      await tester.pumpAndSettle();
      expect((await h.save(tester)).bpm, bpm + 1);

      await resize(tester, kTabletAir);
      expect(desktopShown(), isTrue);
      expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewEdit);
      expect(bass(), hasLength(1));
      // undo still knows the change made in the other layout
      h.commands(tester).undo();
      await tester.pump();
      expect((await h.save(tester)).bpm, bpm);
      expect(bass(), hasLength(1));
      expect(h.overflows, isEmpty);
    });

    testWidgets('4. the arrange view stays the arrange view both ways', (tester) async {
      window(tester, kTabletAir);
      await h.open(tester, song(), size: kTabletAir);
      await tester.tap(k('view-arrange'));
      await tester.pumpAndSettle();
      await resize(tester, const Size(700, 820));
      expect(phoneShown(), isTrue);
      expect(k('phone-tool-row'), findsNothing, reason: 'the phone\'s arrange view');
      // over to the edit view on the phone layout, then wide again
      await tester.tap(k('phone-view-edit'));
      await tester.pumpAndSettle();
      await resize(tester, kTabletAir);
      expect(desktopShown(), isTrue);
      expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewEdit);
    });

    testWidgets('4. what plays goes on through the change', (tester) async {
      window(tester, kTabletAir);
      await h.open(tester, song(), size: kTabletAir);
      h.commands(tester).play();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.widget<DesktopTopBar>(find.byType(DesktopTopBar)).playing, isTrue);
      await resize(tester, const Size(700, 820));
      expect(phoneShown(), isTrue);
      expect(find.byTooltip('일시정지'), findsOneWidget, reason: 'still playing');
      await resize(tester, kTabletAir);
      expect(tester.widget<DesktopTopBar>(find.byType(DesktopTopBar)).playing, isTrue);
      h.commands(tester).play();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    });

    testWidgets('5. not during a take: the layout waits until it has ended', (tester) async {
      window(tester, kTabletAir);
      await h.open(tester, song(), size: kTabletAir);
      // the record button: the count-in runs
      h.commands(tester).record();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await resize(tester, const Size(700, 820));
      expect(desktopShown(), isTrue, reason: 'a take is counted in');
      // the take is stopped: the next frame is the phone layout
      h.commands(tester).record();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(phoneShown(), isTrue);
      expect(desktopShown(), isFalse);
    });

    testWidgets('a turn to portrait is the phone layout', (tester) async {
      window(tester, kTabletAir);
      await h.open(tester, song(), size: kTabletAir);
      await resize(tester, const Size(820, 1180));
      expect(phoneShown(), isTrue);
    });
  });
}
