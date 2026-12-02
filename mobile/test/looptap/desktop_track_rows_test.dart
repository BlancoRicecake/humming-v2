// ui-008 F (docs/specs/ui/ui-008-arrange-view.md "F. 트랙 줄"): the desktop
// track rows show the track's name (the kind by default, numbered; the user's
// own name when renamed, saved with the song) over its instrument, have a row
// menu (rename, instrument, duplicate, clear, delete), fade while muted, and
// the add-track window is six cards. Phones keep their rows.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/music/track_names.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/track_kind_cards.dart';
import 'package:provider/provider.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  Song? lastSaved;
  @override
  Future<void> upsert(Song song) async => lastSaved = song;
  @override
  bool get loaded => true;
}

void main() {
  late Directory root;
  late _Store store;
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_track_rows_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    store = _Store();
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
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('arrangement.dart') || text.contains('track_kind_cards.dart')) errors.add(text);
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

  /// Two sections; melody has notes in both, drums in the first.
  Song song({Map<String, String> names = const {}}) => Song(
    id: 'track-rows',
    title: 'Rows',
    bpm: 120,
    bars: 2,
    trackNames: names,
    sections: [
      Section(id: 'A', name: 'A', bars: 2)
        ..tracks['melody'] = TrackData(notes: [note(60, 0), note(64, 8)])
        ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0, velocity: 90)]),
      Section(id: 'B', name: 'B', bars: 2)..tracks['melody'] = TrackData(notes: [note(67, 0)]),
    ],
  );

  Future<void> open(WidgetTester tester, Song song, {bool desktop = true, String locale = 'en', bool arrange = true}) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = desktop ? const Size(1280, 720) : const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: song),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (desktop && arrange) {
      await showArrange(tester);
      await tester.pumpAndSettle();
    }
  }

  Arrangement lanes(WidgetTester tester) => tester.widget<Arrangement>(find.byType(Arrangement));
  DesktopCommands commands(WidgetTester tester) => tester.widget<DesktopCommands>(find.byType(DesktopCommands));
  String nameOf(WidgetTester tester, String id) => tester.widget<Text>(find.byKey(ValueKey('track-name-$id'), skipOffstage: false)).data!;
  List<String> rows(WidgetTester tester) => [for (final m in lanes(tester).tracks) m.id];

  Future<Song> saved(WidgetTester tester) async {
    commands(tester).save();
    await tester.pumpAndSettle();
    return store.lastSaved!;
  }

  /// The row menu's item [item] of track [id], through the ⋮ button.
  Future<void> menu(WidgetTester tester, String id, String item) async {
    await tester.ensureVisible(find.byKey(ValueKey('track-menu-$id'), skipOffstage: false));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('track-menu-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('track-menu-$item-$id')));
    await tester.pumpAndSettle();
  }

  test('default names: the kind, numbered from the second in list order; a typed name wins without shifting the others', () {
    final metas = sectionTrackMetas(const [TrackRef('melody_x1', 'melody'), TrackRef('audio_x1', 'audio'), TrackRef('guitarInput_x2', 'audio')]);
    String kind(TrackNameKind k) => k.name;
    final names = trackDisplayNames(metas, const {}, kind);
    expect(names['melody'], 'melody');
    expect(names['melodyDec'], 'melody 2', reason: 'an old Melody Fill reads as another melody');
    expect(names['melody_x1'], 'melody 3');
    expect(names['bass'], 'bass');
    expect(names['drums'], 'drums');
    expect(names['beatDec'], 'samplePad');
    expect(names['vocal'], 'vocal');
    expect(names['audio_x1'], 'vocal 2', reason: 'an Audio lane reads as another vocal');
    expect(names['guitarInput_x2'], 'instrument');
    final renamed = trackDisplayNames(metas, const {'melodyDec': 'Lead', 'bass': '  '}, kind);
    expect(renamed['melodyDec'], 'Lead');
    expect(renamed['melody_x1'], 'melody 3', reason: 'numbers do not shift');
    expect(renamed['bass'], 'bass', reason: 'a blank name is no name');
  });

  for (final (locale, melody, second, pad) in const [('ko', '멜로디', '멜로디 2', '샘플 패드'), ('en', 'Melody', 'Melody 2', 'Sample Pad')]) {
    editorTest('$locale: the row shows the track name over its instrument, in both desktop views', (tester) async {
      await open(tester, song(), locale: locale);
      expect(nameOf(tester, 'melody'), melody);
      expect(nameOf(tester, 'melodyDec'), second);
      expect(nameOf(tester, 'beatDec'), pad);
      expect(lanes(tester).tools!.names['melody'], melody);
      // the instrument is the small line
      final label = find.byKey(const ValueKey('track-label-melody'));
      expect(find.descendant(of: label, matching: find.text(lanes(tester).instrumentNames['melody']!)), findsOneWidget);
      // a vocal lane has no instrument line
      expect(find.descendant(of: find.byKey(const ValueKey('track-label-vocal'), skipOffstage: false), matching: find.text('Audio', skipOffstage: false), skipOffstage: false), findsNothing);
      for (final key in const ['solo-melody', 'mute-melody', 'track-menu-melody']) {
        final f = find.byKey(ValueKey(key));
        expect(find.ancestor(of: f, matching: find.byType(Tooltip)), findsWidgets, reason: key);
      }
      expect(find.byKey(const ValueKey('arrange-hint')), findsNothing);
      await editTrack(tester, 'melody');
      await tester.pumpAndSettle();
      expect(nameOf(tester, 'melody'), melody, reason: 'the edit view lists the same names');
      expect(errors, isEmpty);
    });
  }

  editorTest('rename in place from the menu and with F2: saved with the song, blank goes back to the kind, undo', (tester) async {
    await open(tester, song());
    await menu(tester, 'melody', 'rename');
    final field = find.byKey(const ValueKey('track-rename-field'));
    expect(field, findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, 'Melody');
    await tester.enterText(field, 'Chorus lead');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(nameOf(tester, 'melody'), 'Chorus lead');
    expect(nameOf(tester, 'melodyDec'), 'Melody 2', reason: 'the other melody keeps its number');
    var s = await saved(tester);
    expect(s.trackNames, {'melody': 'Chorus lead'});
    // the file round-trips, and a song without the field reads as before
    expect(Song.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>).trackNames, {'melody': 'Chorus lead'});
    final old = (jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>)..remove('trackNames');
    expect(Song.fromJson(old).trackNames, isEmpty);

    // Esc drops what was typed
    await tester.tap(find.byKey(const ValueKey('track-label-melody')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    await tester.enterText(field, 'Nope');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(nameOf(tester, 'melody'), 'Chorus lead');

    // a blank name: back to the kind
    await menu(tester, 'melody', 'rename');
    await tester.enterText(field, '   ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(nameOf(tester, 'melody'), 'Melody');
    s = await saved(tester);
    expect(s.trackNames, isEmpty);
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(nameOf(tester, 'melody'), 'Chorus lead');
    expect(errors, isEmpty);
  });

  editorTest('a song saved with names opens with them; a right-click on the name opens the same menu', (tester) async {
    await open(tester, song(names: {'bass': 'Sub'}));
    expect(nameOf(tester, 'bass'), 'Sub');
    final g = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('track-name-bass'))), kind: PointerDeviceKind.mouse, buttons: kSecondaryMouseButton);
    await g.up();
    await tester.pumpAndSettle();
    for (final item in const ['rename', 'instrument', 'duplicate', 'clear', 'delete']) {
      expect(find.byKey(ValueKey('track-menu-$item-bass')), findsOneWidget, reason: item);
    }
    expect(find.text('F2'), findsOneWidget);
  });

  editorTest('duplicate: a copy right under the track with the notes of every section; one undo; the menu selects for clear', (tester) async {
    await open(tester, song(names: {'melody': 'Lead'}));
    final before = rows(tester);
    await menu(tester, 'melody', 'duplicate');
    final after = rows(tester);
    expect(after.length, before.length + 1);
    final copy = after[after.indexOf('melody') + 1];
    expect(before.contains(copy), isFalse, reason: 'right under its source');
    expect(lanes(tester).activeId, copy);
    expect(nameOf(tester, copy), 'Lead 2');
    final s = await saved(tester);
    expect([for (final n in s.sections[0].tracks[copy]!.pitchNotes) n.midi], [60, 64]);
    expect([for (final n in s.sections[1].tracks[copy]!.pitchNotes) n.midi], [67], reason: 'every section');
    expect(identical(s.sections[0].tracks[copy], s.sections[0].tracks['melody']), isFalse);
    expect(s.sections.every((sec) => sec.extras.any((e) => e.id == copy && e.type == 'melody')), isTrue);
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(rows(tester), before);

    // clear: the row menu clears THAT track
    await menu(tester, 'drums', 'clear');
    expect(lanes(tester).activeId, 'drums');
    expect((await saved(tester)).sections[0].tracks['drums']!.drumNotes, isEmpty);
    expect((await saved(tester)).sections[0].tracks['melody']!.pitchNotes, hasLength(2));
    expect(errors, isEmpty);
  });

  editorTest('delete: asks when the track has notes, at once when empty; undo brings it back', (tester) async {
    await open(tester, song());
    await menu(tester, 'melody', 'delete');
    expect(find.byKey(const ValueKey('confirm-delete')), findsOneWidget);
    expect(find.textContaining('Delete the Melody track?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-cancel')));
    await tester.pumpAndSettle();
    expect(rows(tester), contains('melody'));
    await menu(tester, 'melody', 'delete');
    await tester.tap(find.byKey(const ValueKey('confirm-delete-ok')));
    await tester.pumpAndSettle();
    expect(rows(tester), isNot(contains('melody')));
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(rows(tester), contains('melody'));
    // bass is empty: no question
    await menu(tester, 'bass', 'delete');
    expect(find.byKey(const ValueKey('confirm-delete')), findsNothing);
    expect(rows(tester), isNot(contains('bass')));
    expect(errors, isEmpty);
  });

  editorTest('a muted row fades and its speaker turns red', (tester) async {
    await open(tester, song());
    // the fade wraps the whole row (name and lane)
    final row = find.byKey(const ValueKey('track-row-bass'));
    final fade = find.ancestor(of: row, matching: find.byType(Opacity));
    final before = fade.evaluate().length;
    await tester.tap(find.byKey(const ValueKey('mute-bass')));
    await tester.pumpAndSettle();
    expect(fade.evaluate().length, before + 1);
    expect(tester.widget<Opacity>(fade.first).opacity, .5);
    expect(find.ancestor(of: find.byKey(const ValueKey('track-row-melody')), matching: find.byType(Opacity)).evaluate().length, before, reason: 'only the muted row');
    final icon = tester.widget<Icon>(find.descendant(of: find.byKey(const ValueKey('mute-bass')), matching: find.byType(Icon)));
    expect(icon.color, const Color(0xFFEF4444));
  });

  for (final locale in const ['ko', 'en']) {
    editorTest('$locale: the add-track window is six cards (no Melody Fill, no Audio); a card adds its kind', (tester) async {
      await open(tester, song(), locale: locale);
      lanes(tester).onAddTrack!();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('add-track-cards')), findsOneWidget);
      expect(find.text(locale == 'ko' ? '어떤 트랙을 추가할까요?' : 'Which track do you want to add?'), findsOneWidget);
      final cards = find.descendant(of: find.byType(TrackKindCards), matching: find.byType(InkWell));
      expect(cards, findsNWidgets(6));
      for (final type in const ['melody', 'bass', 'drums', 'beatDec', 'vocal', 'guitarInput']) {
        expect(find.byKey(ValueKey('add-track-$type')), findsOneWidget, reason: type);
      }
      expect(find.byKey(const ValueKey('add-track-melodyDec')), findsNothing);
      expect(find.byKey(const ValueKey('add-track-audio')), findsNothing);
      final before = rows(tester).length;
      await tester.tap(find.byKey(const ValueKey('add-track-bass')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('add-track-cards')), findsNothing);
      expect(rows(tester).length, before + 1);
      expect(nameOf(tester, lanes(tester).activeId), locale == 'ko' ? '베이스 2' : 'Bass 2');
      expect(errors, isEmpty);
    });
  }

  testWidgets('the cards alone: five without instrument recording, two columns when narrow', (tester) async {
    useOfflineTestFonts();
    final picked = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Scaffold(body: Center(child: SizedBox(width: 400, child: TrackKindCards(onPick: picked.add, instrument: false)))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(InkWell), findsNWidgets(5));
    final a = tester.getRect(find.byKey(const ValueKey('add-track-melody'))), c = tester.getRect(find.byKey(const ValueKey('add-track-drums')));
    expect(c.top, greaterThan(a.top), reason: 'two to a row at 400 px');
    await tester.tap(find.byKey(const ValueKey('add-track-beatDec')));
    expect(picked, ['beatDec']);
    expect(tester.takeException(), isNull);
  });

  // ui-020 G: the phone rows read the desktop's names too (no row menu: a
  // long press opens the track window, phone_editor_skeleton_test.dart)
  editorTest('phone: the same names on its rows, no row menu', (tester) async {
    await open(tester, song(), desktop: false);
    await showPhoneArrange(tester); // ui-020: the track rows are in the arrange view
    expect(lanes(tester).tools, isNull);
    expect(find.byKey(const ValueKey('track-menu-melody')), findsNothing);
    expect(nameOf(tester, 'melody'), lanes(tester).phoneNames!['melody']);
    expect(nameOf(tester, 'melody'), isNot(lanes(tester).instrumentNames['melody']));
  });
}
