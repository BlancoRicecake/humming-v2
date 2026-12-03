// ui-022 part 2, D and E (docs/specs/ui/ui-022-phone-drums-pad.md, PWO-03):
// the phone's sample pad. The pads of both hands with the grid between
// them, a "sound" button on every pad, the pad sound window in its phone
// look, "my sounds", "more".
//
// The real editor on a landscape phone screen. The sound plugin is a fake
// that writes down the notes it is told. The numbers in the test names are
// the acceptance tests of the spec's second part.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/audio/my_sound_kit.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/pad_sounds.dart';
import 'package:humming/looptap/music/percussion.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/my_sound_library.dart';
import 'package:humming/looptap/widgets/sheets/pad_sound_dialog.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:humming/looptap/widgets/surfaces/phone_drum_grid.dart';

import '../support/desktop_view.dart';
import '../support/phone_editor.dart';

/// Every drum note the editor sounds, as (channel, key).
class _Midi implements MidiPro {
  final List<(int, int)> notes = [];

  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;

  @override
  Future<void> playNote({int channel = 0, required int key, int velocity = 127, int sfId = 1}) async {
    if (channel != SynthEngine.clickChannel) notes.add((channel, key));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

Int16List _knock(double seconds) {
  final n = (seconds * 44100).round();
  return Int16List.fromList([
    for (var i = 0; i < n; i++)
      (math.sin(2 * math.pi * 180 * i / 44100) * math.exp(-i / (.15 * 44100)) * 24000).round(),
  ]);
}

void main() {
  final h = PhoneEditorHarness();
  final library = MySoundLibrary.instance;
  late _Midi midi;
  late List<String> played;

  setUp(() async {
    await h.setUp();
    LoopPrefs.instance.resetGridLayout();
    library.debugUseFolder(Directory('${h.root.path}/looptap/mysounds'));
    PadSoundNames.forgetAll();
    MySoundKit.instance.debugReset();
    played = [];
    MySoundKit.debugOnPlay = (what, _, __) => played.add(what);
    midi = _Midi();
    SynthEngine().debugUseMidiPro(midi, loadedSfId: 1);
  });
  tearDown(() async {
    SynthEngine().debugUseMidiPro(null);
    MySoundKit.debugOnPlay = null;
    library.debugUseFolder(null);
    MySoundKit.instance.debugReset();
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  const six = ['clap', 'shaker', 'tambourine', 'cowbell', 'maracas', 'claves'];
  const pad = 'beatDec';

  /// A song with a sample pad track. [kinds] null: a track that was never
  /// given pads of its own (it has its section's six).
  Song padSong({
    String id = 'pad',
    List<String>? kinds,
    List<(String, int)> hits = const [('clap', 0), ('shaker', 2)],
    Map<String, String> padSounds = const {},
    int sections = 1,
  }) {
    final s = h.song(id: id, tracks: ['melody', pad]);
    TrackData data() => TrackData(
      drumKinds: kinds == null ? null : List.of(kinds),
      drums: [for (final (kind, step) in hits) DrumNote(kind: kind, step: step)],
    );
    s.sections.first.tracks[pad] = data();
    for (var i = 1; i < sections; i++) {
      s.sections.add(
        Section(
          id: 'sec-$i',
          name: 'S$i',
          bars: 2,
          removedBaseTracks: Set.of(s.sections.first.removedBaseTracks),
        )..tracks[pad] = data(),
      );
    }
    if (padSounds.isEmpty) return s;
    return Song(
      id: s.id,
      title: s.title,
      bpm: s.bpm,
      bars: s.bars,
      sections: s.sections,
      padSounds: Map.of(padSounds),
    );
  }

  Future<void> openPads(
    WidgetTester tester,
    Song s, {
    Size size = kPhone,
    String locale = 'ko',
    bool long = false,
    EdgeInsets insets = EdgeInsets.zero,
  }) async {
    await h.open(tester, s, size: size, locale: locale, long: long, insets: insets);
    await phoneEditTrack(tester, pad);
    expect(find.byType(DrumSurface), findsOneWidget);
    midi.notes.clear();
    played.clear();
  }

  DrumSurface surface(WidgetTester tester) => tester.widget<DrumSurface>(find.byType(DrumSurface));

  /// The pads now, top first.
  List<String> pads(WidgetTester tester) => [for (final s in surface(tester).specs) s.kind];

  /// The kinds of the pads of a hand ('L' / 'R'), top to bottom.
  List<String> hand(WidgetTester tester, String side) {
    final found = [
      for (final kind in pads(tester))
        if (k('$side$kind').evaluate().isNotEmpty) (kind, tester.getRect(k('$side$kind')).top),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final p in found) p.$1];
  }

  /// The track's hits in the first section, as (kind, step).
  Set<(String, int)> hits(WidgetTester tester) => {
    for (final n in h.editor(tester).debugSections.first.tracks[pad]!.drumNotes) (n.kind, n.step),
  };

  Future<void> openSound(WidgetTester tester, String side, String kind) async {
    await tester.tap(k('pad-sound-$side-$kind'));
    await tester.pumpAndSettle();
    expect(k('pad-sound-dialog'), findsOneWidget);
  }

  Future<void> closeSound(WidgetTester tester) async {
    await tester.tap(k('pad-sound-close'));
    await tester.pumpAndSettle();
    // (a pad that was heard sends its note-off 0.22 s later)
    await tester.pump(const Duration(milliseconds: 300));
  }

  String title(WidgetTester tester) => tester.widget<Text>(k('pad-sound-title')).data!;

  /// The window is on the screen whole, and nothing in it scrolls.
  void expectWindowFits(WidgetTester tester, Finder window, Size size) {
    final rect = tester.getRect(window);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(size.height));
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(size.width));
    final scroll = tester.state<ScrollableState>(
      find.ancestor(of: window, matching: find.byType(Scrollable)).first,
    );
    expect(scroll.position.maxScrollExtent, 0, reason: 'the window does not scroll');
  }

  group('D. the sample pad screen', () {
    testWidgets('12. six pads: three for each hand, the grid of six rows between; the old row of six squares is gone', (tester) async {
      await openPads(tester, padSong());
      expect(pads(tester), six);
      expect(surface(tester).samplePad, isTrue);
      // the upper rows on the left
      expect(hand(tester, 'L'), ['clap', 'shaker', 'tambourine']);
      expect(hand(tester, 'R'), ['cowbell', 'maracas', 'claves']);
      for (final key in ['Lclap', 'Rclaves']) {
        expect(tester.getSize(k(key)).width, 150);
        expect(tester.getSize(k(key)).height, greaterThanOrEqualTo(85));
      }
      expect(tester.getRect(k('Lclap')).left, 16);
      expect(tester.getRect(k('Rclaves')).right, 844 - 16);
      // the row: pads | grid, "my sounds", more; no hum, no sounds chip
      expect(k('phone-surface-pads'), findsOneWidget);
      expect(k('phone-my-sounds'), findsOneWidget);
      expect(k('phone-tool-more'), findsOneWidget);
      expect(k('phone-hum'), findsNothing, reason: '20. no hum on the sample pad');
      expect(k('phone-drum-sounds'), findsNothing);
      // 22. the track's name is not "Beat Fill"; the kit's name is not in the row
      expect(find.textContaining('Beat Fill'), findsNothing);
      expect(find.descendant(of: k('phone-tool-row'), matching: find.text('Standard')), findsNothing);
      expect(find.descendant(of: k('phone-tool-row'), matching: find.text('샘플 패드')), findsOneWidget);
      expect(h.overflows, isEmpty);
    });

    testWidgets('12. the grid view is the drum grid, with the pads as rows', (tester) async {
      await openPads(tester, padSong());
      await tester.tap(k('phone-surface-grid'));
      await tester.pumpAndSettle();
      final grid = tester.widget<PhoneDrumGrid>(find.byType(PhoneDrumGrid));
      expect([for (final s in grid.specs) s.kind], six);
      expect(k('phone-drum-tool-add'), findsOneWidget);
      expect(k('phone-hum'), findsNothing);
      expect(h.overflows, isEmpty);
    });

    testWidgets('13. a pad plays its sound; its "sound" button (44 x 44) plays nothing and opens the pad sound window', (tester) async {
      await openPads(tester, padSong());
      await tester.tap(k('Lclap'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(midi.notes.map((n) => n.$2), [percussionMidi('clap')]);
      midi.notes.clear();
      for (final key in ['pad-sound-L-clap', 'pad-sound-R-claves']) {
        expect(tester.getSize(k(key)), const Size(44, 44), reason: key);
      }
      // in the pad's top right corner
      expect(tester.getRect(k('pad-sound-L-clap')).topRight, tester.getRect(k('Lclap')).topRight);
      await openSound(tester, 'L', 'clap');
      expect(midi.notes, isEmpty, reason: 'the button does not play the pad');
      await closeSound(tester);
    });

    testWidgets('17. a track whose pads were changed on the desktop opens as the sample pad too', (tester) async {
      const five = ['kick', 'clap', 'snare', 'triangle', 'shaker'];
      await openPads(tester, padSong(kinds: five, hits: const [('kick', 0)]));
      expect(pads(tester), five);
      expect(surface(tester).samplePad, isTrue);
      expect(hand(tester, 'L'), ['kick', 'clap', 'snare'], reason: 'the upper rows');
      expect(hand(tester, 'R'), ['triangle', 'shaker']);
      expect(k('pad-sound-L-kick'), findsOneWidget, reason: 'the sample pad, not the drum screen');
      expect(k('phone-hum'), findsNothing);
      // four pads or fewer: both hands have them all
      await openPads(tester, padSong(id: 'four', kinds: const ['kick', 'clap', 'snare', 'shaker'], hits: const []));
      expect(hand(tester, 'L'), ['kick', 'clap', 'snare', 'shaker']);
      expect(hand(tester, 'R'), ['kick', 'clap', 'snare', 'shaker']);
      expect(h.overflows, isEmpty);
    });

    testWidgets('16. "remove this pad" leaves five; "more" › add pad makes six again; at eight it is dim', (tester) async {
      await openPads(tester, padSong());
      await openSound(tester, 'R', 'claves');
      await tester.tap(k('pad-remove'));
      await tester.pumpAndSettle();
      expect(k('pad-sound-dialog'), findsNothing);
      expect(pads(tester), ['clap', 'shaker', 'tambourine', 'cowbell', 'maracas']);
      expect(hand(tester, 'L'), ['clap', 'shaker', 'tambourine']);
      expect(hand(tester, 'R'), ['cowbell', 'maracas']);

      await tester.tap(k('phone-tool-more'));
      await tester.pumpAndSettle();
      expect(find.text('패드 추가'), findsOneWidget);
      expect(find.text('킷 바꾸기'), findsOneWidget);
      expect(find.text('MIDI 파일에서 가져오기'), findsOneWidget);
      await tester.tap(k('phone-more-pad-add'));
      await tester.pumpAndSettle();
      // the first built-in sound no pad has; its window opens to pick another
      expect(pads(tester), ['clap', 'shaker', 'tambourine', 'cowbell', 'maracas', 'kick']);
      expect(k('pad-sound-dialog'), findsOneWidget);
      expect(title(tester), '패드 소리 · 오른쪽 3');
      await closeSound(tester);

      // one undo takes the new pad away again
      await tester.tap(k('phone-undo'));
      await tester.pumpAndSettle();
      expect(pads(tester).length, 5);
    });

    testWidgets('16. eight pads: four a hand, and "add pad" is dim', (tester) async {
      const eight = ['kick', 'snare', 'hihat', 'clap', 'shaker', 'tambourine', 'cowbell', 'maracas'];
      await openPads(tester, padSong(kinds: eight, hits: const []));
      expect(hand(tester, 'L'), eight.sublist(0, 4));
      expect(hand(tester, 'R'), eight.sublist(4));
      expect(tester.getSize(k('Lkick')).height, greaterThanOrEqualTo(60));
      await tester.tap(k('phone-tool-more'));
      await tester.pumpAndSettle();
      expect((tester.widget(k('phone-more-pad-add')) as dynamic).onTap, isNull);
      expect(h.overflows, isEmpty);
    });

    testWidgets('21. "more" › the kit opens the kit window', (tester) async {
      await openPads(tester, padSong());
      await tester.tap(k('phone-tool-more'));
      await tester.pumpAndSettle();
      await tester.tap(k('phone-more-kit'));
      await tester.pumpAndSettle();
      final sheet = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_InstrumentSheet');
      expect(sheet, findsOneWidget);
      Navigator.of(tester.element(sheet)).pop();
      await tester.pumpAndSettle();
    });
  });

  group('E. the pad sound window on the phone', () {
    testWidgets('14. "pad sound · left 1"; fifteen built-in sounds, five to a row; nothing that makes a sound', (tester) async {
      final mine = library.add(name: '내 박수', pcm: _knock(.2));
      await openPads(tester, padSong());
      await openSound(tester, 'L', 'clap');
      expect(title(tester), '패드 소리 · 왼쪽 1');
      expect(kPadSoundKinds.length, 15);
      final rects = [for (final kind in kPadSoundKinds) tester.getRect(k('pad-sound-$kind'))];
      expect({for (final r in rects) r.left.round()}.length, 5, reason: 'five columns');
      expect({for (final r in rects) r.top.round()}.length, 3, reason: 'three rows');
      for (final r in rects) {
        expect(r.height, 44);
      }
      // the title, the tabs and close are one line
      expect(tester.getRect(k('pad-sound-basic')).center.dy, closeTo(tester.getRect(k('pad-sound-title')).center.dy, 2));
      expect(find.descendant(of: k('pad-sound-mine'), matching: find.text('내 소리 1')), findsOneWidget);
      // "remove this pad" at the bottom right
      expect(tester.getRect(k('pad-remove')).right, closeTo(rects.last.right, 1));
      expectWindowFits(tester, k('pad-sound-dialog'), kPhone);

      // my sounds: the list, a listen button, and nothing else
      await tester.tap(k('pad-sound-mine'));
      await tester.pumpAndSettle();
      expect(k('my-sound-${mine.id}'), findsOneWidget);
      expect(k('my-sound-play-${mine.id}'), findsOneWidget);
      for (final key in ['my-sound-record', 'my-sound-file', 'my-sound-export', 'my-sound-more-${mine.id}']) {
        expect(k(key), findsNothing, reason: key);
      }
      expectWindowFits(tester, k('pad-sound-dialog'), kPhone);
      expect(h.overflows, isEmpty);
      await closeSound(tester);

      // the other hand, the third pad
      await openSound(tester, 'R', 'claves');
      expect(title(tester), '패드 소리 · 오른쪽 3');
      await closeSound(tester);
    });

    testWidgets('15. a built-in sound sounds once and is the pad\'s sound; its notes follow; every section has the same pads; one undo', (tester) async {
      await openPads(tester, padSong(sections: 2));
      await openSound(tester, 'L', 'clap');
      // (another pad's sound cannot be picked)
      expect(tester.widget<GestureDetector>(k('pad-sound-shaker')).onTap, isNull);
      await tester.tap(k('pad-sound-snare'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(midi.notes.map((n) => n.$2), [percussionMidi('snare')], reason: 'heard once');
      expect(k('pad-sound-dialog'), findsOneWidget, reason: 'the window stays open');
      // a second pick while it is open is the same undo step
      await tester.tap(k('pad-sound-triangle'));
      await tester.pump(const Duration(milliseconds: 300));
      await closeSound(tester);

      const next = ['triangle', 'shaker', 'tambourine', 'cowbell', 'maracas', 'claves'];
      expect(pads(tester), next);
      expect(k('Ltriangle'), findsOneWidget);
      expect(k('Lclap'), findsNothing);
      expect(hits(tester), {('triangle', 0), ('shaker', 2)}, reason: 'the notes put in with that pad follow');
      // where the desktop reads them: the track's own pads, the same in every section
      final sections = h.editor(tester).debugSections;
      expect(sections.length, 2);
      for (final sec in sections) {
        expect(sec.tracks[pad]!.drumKinds, next, reason: sec.name);
        expect(sec.tracks[pad]!.drumNotes.where((n) => n.kind == 'clap'), isEmpty, reason: sec.name);
      }

      await tester.tap(k('phone-undo'));
      await tester.pumpAndSettle();
      expect(pads(tester), six);
      expect(hits(tester), {('clap', 0), ('shaker', 2)});
    });

    testWidgets('18. a pad with a recorded sound: its name, and a press reaches the engine; one whose file is not here says so', (tester) async {
      final here = library.add(name: '내 박수', pcm: _knock(.2));
      final gone = library.add(name: '문 소리', pcm: _knock(.2));
      library.remove(gone.id, keepFile: false);
      final kinds = [mySoundKind(here.id), mySoundKind(gone.id), 'clap'];
      await openPads(
        tester,
        padSong(kinds: kinds, hits: const [], padSounds: {here.id: '내 박수', gone.id: '문 소리'}),
      );
      expect(find.descendant(of: k('L${kinds[0]}'), matching: find.text('내 박수')), findsOneWidget);
      expect(k('pad-absent-${kinds[0]}'), findsNothing);
      await tester.tap(k('L${kinds[0]}'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(played, [kinds[0]], reason: 'the engine is told to play it');
      // the other one: dim, with the reason
      expect(k('pad-absent-${kinds[1]}'), findsNWidgets(2));
      expect(find.text('이 소리는 이 기기에 없어요'), findsNWidgets(2));

      // in the window: both are listed; the lost one cannot be picked
      await openSound(tester, 'L', 'clap');
      expect(find.descendant(of: k('pad-sound-mine'), matching: find.text('내 소리 2')), findsOneWidget);
      await tester.tap(k('pad-sound-mine'));
      await tester.pumpAndSettle();
      expect(k('my-sound-${here.id}'), findsOneWidget);
      expect(k('my-sound-${gone.id}'), findsOneWidget);
      expect(find.text('소리를 찾을 수 없어요'), findsOneWidget);
      expect(k('my-sound-adopt-${gone.id}'), findsNothing);
      expect(h.overflows, isEmpty);
      await closeSound(tester);
    });

    testWidgets('18. a recorded sound picked for a pad is the pad\'s sound and the song keeps its name', (tester) async {
      final mine = library.add(name: '내 박수', pcm: _knock(.2));
      await openPads(tester, padSong());
      await openSound(tester, 'L', 'clap');
      await tester.tap(k('pad-sound-mine'));
      await tester.pumpAndSettle();
      await tester.tap(k('my-sound-${mine.id}'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(played, [mySoundKind(mine.id)]);
      await closeSound(tester);
      expect(pads(tester).first, mySoundKind(mine.id));
      expect(find.descendant(of: k('L${mySoundKind(mine.id)}'), matching: find.text('내 박수')), findsOneWidget);
      expect(hits(tester), contains((mySoundKind(mine.id), 0)));
    });

    testWidgets('19. "my sounds": the list to listen to; none: "made on a PC"', (tester) async {
      await openPads(tester, padSong());
      await tester.tap(k('phone-my-sounds'));
      await tester.pumpAndSettle();
      expect(k('my-sound-library'), findsOneWidget);
      expect(k('my-sound-empty'), findsOneWidget);
      expect(find.text('내 소리는 PC에서 만들 수 있어요'), findsOneWidget);
      for (final key in ['my-sound-record', 'my-sound-file', 'my-sound-export', 'pad-remove', 'pad-sound-basic']) {
        expect(k(key), findsNothing, reason: key);
      }
      expectWindowFits(tester, k('my-sound-library'), kPhone);
      await closeSound(tester);

      final mine = library.add(name: '내 박수', pcm: _knock(.2));
      await tester.pumpAndSettle();
      await tester.tap(k('phone-my-sounds'));
      await tester.pumpAndSettle();
      expect(k('my-sound-empty'), findsNothing);
      expect(k('my-sound-more-${mine.id}'), findsNothing);
      // the listen button and the row both play it; nothing changes a pad
      await tester.tap(k('my-sound-play-${mine.id}'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(k('my-sound-${mine.id}'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(played, [mySoundKind(mine.id), mySoundKind(mine.id)]);
      await closeSound(tester);
      expect(pads(tester), six);
      expect(h.overflows, isEmpty);
    });

    for (final (name, size, locale, long, insets) in const [
      ('844', kPhone, 'ko', false, EdgeInsets.zero),
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('932', kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('notch', kPhone, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('23. the sample pad (six, eight pads), the pad sound window and "my sounds" fit: $name', (tester) async {
        for (var i = 0; i < 5; i++) {
          library.add(name: '내 소리 ${i + 1}', pcm: _knock(.1));
        }
        const eight = ['kick', 'snare', 'hihat', 'clap', 'shaker', 'tambourine', 'cowbell', 'maracas'];
        await openPads(tester, padSong(id: 'fit8-$name', kinds: eight, hits: const []), size: size, locale: locale, long: long, insets: insets);
        expect(tester.getSize(k('Lkick')).width, 150);
        expect(h.overflows, isEmpty, reason: 'eight pads');
        await openPads(tester, padSong(id: 'fit6-$name'), size: size, locale: locale, long: long, insets: insets);
        expect(h.overflows, isEmpty, reason: 'six pads');

        // 14. the window, on both tabs
        await openSound(tester, 'L', 'clap');
        expectWindowFits(tester, k('pad-sound-dialog'), size);
        expect({for (final kind in kPadSoundKinds) tester.getRect(k('pad-sound-$kind')).top.round()}.length, 3);
        await tester.tap(k('pad-sound-mine'));
        await tester.pumpAndSettle();
        expectWindowFits(tester, k('pad-sound-dialog'), size);
        await closeSound(tester);

        await tester.tap(k('phone-my-sounds'));
        await tester.pumpAndSettle();
        expectWindowFits(tester, k('my-sound-library'), size);
        await closeSound(tester);

        // "more" with its three rows
        await tester.tap(k('phone-tool-more'));
        await tester.pumpAndSettle();
        expect(k('phone-more-pad-add'), findsOneWidget);
        expect(h.overflows, isEmpty);
      });
    }
  });
}
