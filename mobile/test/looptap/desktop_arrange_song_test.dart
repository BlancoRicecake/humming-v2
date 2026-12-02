// ui-008 A (docs/specs/ui/ui-008-arrange-view.md "A. 곡 전체 타임라인"): the
// desktop arrange view shows every section in song order (a repeated section
// once per repeat) with the edited one lit; a click on another section's part
// of a lane selects it; the edit view's track list and phones keep one section.
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/audition.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_song_sections.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';
import 'package:provider/provider.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  @override
  Future<void> upsert(Song song) async {}
  @override
  bool get loaded => true;
}

void main() {
  late Directory root;
  final laneErrors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_arrange_song_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
  });
  tearDown(() async {
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewEdit);
    await root.delete(recursive: true);
  });

  void editorTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      laneErrors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('arrangement.dart')) laneErrors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
      }
    });
  }

  PitchNote note(int midi, int step) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: 2);

  /// Verse (2 bars), Chorus (2 bars x2), Outro (2 bars): 8 bars = 128 steps.
  List<Section> three() => [
    Section(id: 'A', name: 'Verse', bars: 2)
      ..tracks['melody'] = TrackData(notes: [note(60, 0), note(64, 8)])
      ..tracks['bass'] = TrackData(notes: [note(40, 0)]),
    Section(id: 'B', name: 'Chorus', bars: 2, repeats: 2)
      ..tracks['melody'] = TrackData(notes: [note(67, 0), note(69, 16)])
      ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0, velocity: 90)]),
    Section(id: 'C', name: 'Outro', bars: 2)..tracks['bass'] = TrackData(notes: [note(43, 4)]),
  ];

  Future<void> open(WidgetTester tester, List<Section> sections, {bool desktop = true, Size size = const Size(1280, 720)}) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: Song(id: 'arrange-song', title: 'Arrange', bpm: 120, bars: 2, sections: sections)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Arrangement lanes(WidgetTester tester) => tester.widget<Arrangement>(find.byType(Arrangement));
  DesktopTopBar top(WidgetTester tester) => tester.widget<DesktopTopBar>(find.byType(DesktopTopBar));
  int activeIndex(WidgetTester tester) => lanes(tester).song!.firstWhere((s) => s.active).index;

  /// A point on [track]'s lane at song step [step].
  Offset laneAt(WidgetTester tester, String track, double step) {
    final area = tester.getRect(find.byKey(const ValueKey('song-spans')));
    final row = tester.getRect(find.byKey(ValueKey('track-row-$track')));
    return Offset(area.left + area.width * lanes(tester).visible.fraction(step), row.center.dy);
  }

  editorTest('arrange view: every section instance in song order, the edited one marked; the edit view keeps one section', (tester) async {
    await open(tester, three());
    await showArrange(tester);
    await tester.pumpAndSettle();
    final a = lanes(tester);
    expect([for (final s in a.song!) '${s.section.id}${s.repeat}@${s.start}+${s.steps}'], ['A0@0+32', 'B0@32+32', 'B1@64+32', 'C0@96+32']);
    expect(a.steps, 128);
    expect(a.visible.start, 0);
    expect(a.visible.end, 128, reason: 'the whole song fits');
    expect([for (final s in a.song!) s.active], [true, false, false, false]);
    expect(a.section.id, 'A');
    expect(find.byKey(const ValueKey('song-spans')), findsOneWidget);
    expect(SongSpan.at(a.song!, 70)!.repeat, 1);
    expect(SongSpan.at(a.song!, 500)!.section.id, 'C');

    await editTrack(tester, 'melody');
    await tester.pumpAndSettle();
    final edit = lanes(tester);
    expect(edit.song, isNull, reason: 'the track list above the grid is one section');
    expect(edit.steps, 32);
    expect(find.byKey(const ValueKey('song-spans')), findsNothing);
    expect(laneErrors, isEmpty);
  });

  editorTest('a click on the part of a lane in another section selects that section and the track; the view does not scroll', (tester) async {
    await open(tester, three());
    await showArrange(tester);
    await tester.pumpAndSettle();
    await tester.tapAt(laneAt(tester, 'bass', 40)); // Chorus, first time
    await tester.pump(const Duration(milliseconds: 400));
    expect(activeIndex(tester), 1);
    expect(lanes(tester).activeId, 'bass');
    expect(lanes(tester).section.id, 'B');
    expect([for (final s in lanes(tester).song!) s.active], [false, true, true, false], reason: 'both repeats are the edited section');
    expect(lanes(tester).visible.start, 0);
    expect(lanes(tester).visible.end, 128);

    await tester.tapAt(laneAt(tester, 'melody', 110)); // Outro
    await tester.pump(const Duration(milliseconds: 400));
    expect(activeIndex(tester), 2);
    expect(lanes(tester).activeId, 'melody');

    // a click on the track's name selects the track only
    await tester.tap(find.byKey(const ValueKey('track-label-drums')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(activeIndex(tester), 2);
    expect(lanes(tester).activeId, 'drums');
    expect(laneErrors, isEmpty);
  });

  editorTest('a double-click on the part of a lane in another section edits that section and track', (tester) async {
    await open(tester, three());
    await showArrange(tester);
    await tester.pumpAndSettle();
    final at = laneAt(tester, 'bass', 100); // Outro
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(top(tester).view, 'edit');
    expect(lanes(tester).section.id, 'C');
    expect(lanes(tester).activeId, 'bass');
  });

  editorTest('▶ moves the playhead inside the edited section, A across the song; the loop range sits on that section', (tester) async {
    await open(tester, three());
    await showArrange(tester);
    await tester.pumpAndSettle();
    await tester.tapAt(laneAt(tester, 'melody', 40));
    await tester.pump(const Duration(milliseconds: 400));
    expect(lanes(tester).playOffset, 32, reason: 'the Chorus starts at step 32');
    final area = tester.getRect(find.byKey(const ValueKey('song-spans')));
    double stepOfHead() =>
        (tester.getRect(find.byKey(const ValueKey('timeline-playhead'))).left - area.left) / area.width * 128;

    expect(stepOfHead(), closeTo(32, .5), reason: 'stopped: at the start of the edited section');
    await tester.tap(find.byKey(const ValueKey('top-play')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(stepOfHead(), inInclusiveRange(32, 64));
    await tester.tap(find.byKey(const ValueKey('top-stop')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('top-loop')));
    await tester.pumpAndSettle();
    final loop = lanes(tester).loopRange!;
    expect((loop.start, loop.end), (32, 64));
    lanes(tester).onLoopRange!(const PlaybackRange(48, 80)); // dragged past the section's end
    await tester.pumpAndSettle();
    expect((lanes(tester).loopRange!.start, lanes(tester).loopRange!.end), (48, 64), reason: 'kept inside the edited section');
    lanes(tester).onLoopRange!(const PlaybackRange(0, 16)); // in another section: nothing
    await tester.pumpAndSettle();
    expect((lanes(tester).loopRange!.start, lanes(tester).loopRange!.end), (48, 64));
    await tester.tap(find.byKey(const ValueKey('top-loop')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('top-play-all')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(top(tester).songPlaying, isTrue);
    expect(lanes(tester).song, hasLength(4), reason: 'the same timeline while the song plays');
    expect(lanes(tester).playOffset, 0);
    expect(stepOfHead(), inInclusiveRange(0, 31), reason: 'from the start of the song');
    await tester.tap(find.byKey(const ValueKey('top-stop')));
    await tester.pumpAndSettle();
    expect(laneErrors, isEmpty);
  });

  editorTest('phone keeps one section per timeline', (tester) async {
    await open(tester, three(), desktop: false, size: const Size(844, 390));
    await showPhoneArrange(tester); // ui-020: the track rows are in the arrange view
    expect(lanes(tester).song, isNull);
    expect(lanes(tester).steps, 32);
  });

  group('zoom and scroll (ui-008 H)', () {
    /// Six 4-bar sections: 24 bars = 384 steps (the whole song fits at 100 %).
    List<Section> six() => [for (var i = 0; i < 6; i++) Section(id: 'S$i', name: 'S$i', bars: 4)];

    Future<void> zoomIn(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('timeline-zoom-in')));
      await tester.pumpAndSettle();
    }

    String zoomLabel(WidgetTester tester) =>
        tester.widget<Text>(find.descendant(of: find.byKey(const ValueKey('timeline-zoom-label')), matching: find.byType(Text))).data!;

    editorTest('100 % shows the whole song; no scroll bar while it fits; the bar sits right under the rows', (tester) async {
      await open(tester, three());
      await showArrange(tester);
      await tester.pumpAndSettle();
      expect(zoomLabel(tester), '100%');
      expect(lanes(tester).visible.length, 128);
      expect(find.byKey(const ValueKey('timeline-scroll')), findsNothing, reason: 'the whole song is in view');
      await zoomIn(tester);
      final bar = tester.getRect(find.byKey(const ValueKey('timeline-scroll')));
      final lastRow = tester.getRect(find.byKey(ValueKey('track-row-${lanes(tester).tracks.last.id}')));
      expect(bar.top, greaterThanOrEqualTo(lastRow.bottom));
      expect(bar.top - lastRow.bottom, lessThan(60), reason: 'under the add-track row, not at the bottom of the window');
      expect(bar.bottom, lessThan(720 - 40));
      // double-click the percentage: back to the whole song
      final label = find.byKey(const ValueKey('timeline-zoom-label'));
      await tester.tap(label);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tap(label);
      await tester.pumpAndSettle();
      expect(zoomLabel(tester), '100%');
      expect(lanes(tester).visible.length, 128);
      expect(laneErrors, isEmpty);
    });

    editorTest('the zoom buttons zoom around the selected section and keep it in view', (tester) async {
      await open(tester, six());
      await showArrange(tester);
      await tester.pumpAndSettle();
      final band = tester.widget<SongSectionBand>(find.byType(SongSectionBand));
      band.onSwitch(2); // steps 128..192 of 384
      await tester.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await zoomIn(tester);
        final v = lanes(tester).visible;
        expect(v.length, lessThan(384));
        expect(v.start, lessThanOrEqualTo(128), reason: 'zoom ${i + 1}: the section starts in view');
        expect(v.end, greaterThanOrEqualTo(192), reason: 'zoom ${i + 1}: and ends in view');
        expect((v.start + v.end) / 2, closeTo(160, 1), reason: 'around its centre');
      }
      await tester.tap(find.byKey(const ValueKey('timeline-zoom-out')));
      await tester.pumpAndSettle();
      final out = lanes(tester).visible;
      expect(out.start <= 128 && out.end >= 192, isTrue);
      // the last section: the view cannot centre it past the song's end, but
      // it is in view
      band.onSwitch(5); // 320..384
      await tester.pumpAndSettle();
      await zoomIn(tester);
      final last = lanes(tester).visible;
      expect(last.end, closeTo(384, .5));
      expect(last.start, lessThanOrEqualTo(320));
      expect(laneErrors, isEmpty);
    });

    editorTest('Ctrl + wheel zooms around the pointer, Shift + wheel scrolls sideways, a plain wheel does neither', (tester) async {
      await open(tester, six());
      await showArrange(tester);
      await tester.pumpAndSettle();
      final area = tester.getRect(find.byKey(const ValueKey('song-spans')));
      final at = Offset(area.left + area.width * .75, area.top + 40);
      double stepAt() => lanes(tester).visible.stepAt(.75);
      final before = stepAt();
      Future<void> wheel(double dy) async {
        tester.binding.handlePointerEvent(PointerScrollEvent(position: at, scrollDelta: Offset(0, dy)));
        await tester.pumpAndSettle();
      }

      await wheel(-40);
      expect(lanes(tester).visible.length, 384, reason: 'no modifier: no zoom');

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await wheel(-40);
      await wheel(-40);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      final zoomed = lanes(tester).visible;
      expect(zoomed.length, lessThan(384));
      expect(stepAt(), closeTo(before, 1.5), reason: 'the step under the pointer stays there');

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await wheel(120);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      final scrolled = lanes(tester).visible;
      expect(scrolled.length, closeTo(zoomed.length, .001));
      expect(scrolled.start, greaterThan(zoomed.start));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      for (var i = 0; i < 12; i++) {
        await wheel(40);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(lanes(tester).visible.length, 384, reason: 'never below 100 %');
      expect(laneErrors, isEmpty);
    });

    editorTest('a longer song keeps its zoom and the selected section in view when its length changes', (tester) async {
      await open(tester, six());
      await showArrange(tester);
      await tester.pumpAndSettle();
      tester.widget<SongSectionBand>(find.byType(SongSectionBand)).onSwitch(4); // 256..320
      await tester.pumpAndSettle();
      await zoomIn(tester);
      await zoomIn(tester);
      final label = zoomLabel(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('section-tool-bars-8')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('section-tool-bars-8')));
      await tester.pumpAndSettle();
      expect(zoomLabel(tester), label, reason: 'the zoom is kept');
      final v = lanes(tester).visible;
      expect(lanes(tester).steps, 448, reason: 'the section is 8 bars now');
      expect(v.start, lessThanOrEqualTo(256));
      expect(v.end, greaterThan(256), reason: 'the selected section is still in view');
    });
  });

  // The largest song the model allows per section, 16 of them: 2,048 bars.
  editorTest('a 2,048-bar song (16 sections x 16 bars x 8 repeats) draws; time printed', (tester) async {
    final sections = [
      for (var i = 0; i < 16; i++)
        Section(id: 'S$i', name: 'S$i', bars: 16, repeats: 8)
          ..tracks['melody'] = TrackData(notes: [for (var s = 0; s < 256; s += 2) note(60 + s % 12, s)])
          ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < 256; s += 4) note(40 + s % 5, s)])
          ..tracks['drums'] = TrackData(drums: [for (var s = 0; s < 256; s += 2) DrumNote(kind: s % 4 == 0 ? 'kick' : 'hihat', step: s, velocity: 90)]),
    ];
    await open(tester, sections);
    await showArrange(tester);
    await tester.pumpAndSettle();
    expect(lanes(tester).song, hasLength(128));
    expect(lanes(tester).steps, 2048 * 16);
    // ui-008 H.1: 100 % keeps a bar at least 24 px wide, so a song this long
    // scrolls sideways and only the bars in view are drawn
    final area = tester.getRect(find.byKey(const ValueKey('song-spans')));
    final shown = lanes(tester).visible;
    expect(shown.start, 0);
    expect(area.width / (shown.length / 16), closeTo(24, .01), reason: 'px per bar');
    expect(find.byKey(const ValueKey('timeline-scroll')), findsOneWidget);
    final band = tester.widget<SongSectionBand>(find.byType(SongSectionBand));
    final watch = Stopwatch();
    const frames = 5;
    for (var i = 0; i < frames; i++) {
      // another section each time: every lane repaints
      band.onSwitch(2 + i * 3);
      watch.start();
      await tester.pump();
      watch.stop();
      expect(activeIndex(tester), 2 + i * 3);
    }
    debugPrint('[ui-008] 2,048-bar song: ${(watch.elapsedMilliseconds / frames).toStringAsFixed(1)} ms per select + frame (debug build, test binding)');
    expect(laneErrors, isEmpty);
  });
}
