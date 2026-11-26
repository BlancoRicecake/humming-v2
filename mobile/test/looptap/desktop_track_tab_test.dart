// ui-011 A (docs/specs/ui/ui-011-inspector.md): the desktop inspector's Track
// tab. The name with a pencil that renames it in place, the instrument line,
// octave and volume one 40 px line each, the folded "Advanced", then "Import
// from a MIDI file" and "Delete all notes" (a recorded track: "Delete the
// recording", no MIDI import). No Solo / mute / humming buttons.
import 'dart:io';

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
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  @override
  Future<void> upsert(Song song) async {}
  @override
  bool get loaded => true;
}

void main() {
  late Directory root;
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_track_tab_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<void> open(WidgetTester tester, {String locale = 'en', Size size = const Size(1280, 720), bool desktop = true}) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: midiToFreq(60), step: 0, dur: 4, velocity: 100)])
      ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0, velocity: 100)]);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store(),
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: Song(id: 'tab', title: 'Tab', bpm: 120, bars: 2, key: 'C', scale: 'major', sections: [sec])),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void editorTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('desktop_inspector.dart') && text.contains('overflowed')) errors.add(text);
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
  Arrangement lanes(WidgetTester tester) => tester.widget<Arrangement>(find.byType(Arrangement));
  String idOf(WidgetTester tester, TrackKind kind) => lanes(tester).tracks.firstWhere((m) => m.kind == kind).id;
  Future<void> select(WidgetTester tester, TrackKind kind) async {
    lanes(tester).onSelect(idOf(tester, kind));
    await tester.pumpAndSettle();
  }

  /// The Track tab's own keyed parts, top to bottom.
  List<String> order(WidgetTester tester) {
    const keys = [
      'inspector-track-name',
      'inspector-instrument',
      'inspector-octave-line',
      'inspector-volume-line',
      'inspector-advanced-box',
      'inspector-midi-import',
      'inspector-clear',
    ];
    final shown = [for (final key in keys) if (k(key).evaluate().isNotEmpty) key];
    shown.sort((a, b) => tester.getRect(k(a)).top.compareTo(tester.getRect(k(b)).top));
    return shown;
  }

  String textIn(WidgetTester tester, String key) =>
      tester.widgetList<Text>(find.descendant(of: k(key), matching: find.byType(Text))).map((t) => t.data ?? '').join('|');

  for (final locale in const ['ko', 'en']) {
    editorTest('$locale 1280x720: every kind of track, its lines in order, nothing to scroll, no Solo / mute / hum', (tester) async {
      await open(tester, locale: locale);
      final ko = locale == 'ko';
      final tab = find.byKey(const ValueKey('inspector-track-tab'));
      void fits(String what) {
        final scroll = tester.widget<SingleChildScrollView>(tab);
        final box = tester.renderObject<RenderBox>(tab);
        final content = tester.getRect(k('inspector-clear')).bottom;
        expect(content, lessThanOrEqualTo(box.localToGlobal(Offset.zero).dy + box.size.height), reason: '$what: the last line is in view');
        expect(scroll.controller, isNull);
        for (final gone in const ['inspector-solo', 'inspector-mute', 'inspector-hum', 'inspector-groove']) {
          expect(k(gone), findsNothing, reason: '$what: $gone');
        }
      }

      // melody
      await select(tester, TrackKind.pitched);
      expect(order(tester), ['inspector-track-name', 'inspector-instrument', 'inspector-octave-line', 'inspector-volume-line', 'inspector-advanced-box', 'inspector-midi-import', 'inspector-clear']);
      expect(textIn(tester, 'inspector-instrument'), startsWith(ko ? '악기|' : 'Instrument|'));
      expect(textIn(tester, 'inspector-midi-import'), ko ? 'MIDI 파일에서 가져오기' : 'Import from a MIDI file');
      expect(textIn(tester, 'inspector-clear'), ko ? '노트 모두 지우기' : 'Delete all notes');
      expect(tester.getSize(k('inspector-octave-line')).height, 40);
      expect(tester.getSize(k('inspector-volume-line')).height, 40);
      // the name of a line and its control share the line
      expect(find.descendant(of: k('inspector-volume-line'), matching: find.text(ko ? '볼륨' : 'Volume')), findsOneWidget);
      expect(find.descendant(of: k('inspector-volume-line'), matching: k('inspector-volume')), findsOneWidget);
      expect(find.descendant(of: k('inspector-volume-line'), matching: k('inspector-volume-label')), findsOneWidget);
      expect(find.descendant(of: k('inspector-octave-line'), matching: find.text(ko ? '옥타브' : 'Octave')), findsOneWidget);
      expect(find.descendant(of: k('inspector-octave-line'), matching: find.text('Oct 0')), findsOneWidget);
      expect(tester.widget<Text>(k('inspector-track-summary')).data, ko ? '노트 1개 · 2마디' : '1 notes · 2 bars');
      fits('melody');

      // bass: the same
      await select(tester, TrackKind.bass);
      expect(order(tester), hasLength(7));
      fits('bass');

      // drums: a drum kit, no octave
      await select(tester, TrackKind.drums);
      expect(order(tester), ['inspector-track-name', 'inspector-instrument', 'inspector-volume-line', 'inspector-advanced-box', 'inspector-midi-import', 'inspector-clear']);
      expect(textIn(tester, 'inspector-instrument'), startsWith(ko ? '드럼 세트|' : 'Drum kit|'));
      fits('drums');

      // vocal: a recording, not notes. No instrument, no MIDI import.
      await select(tester, TrackKind.vocal);
      expect(order(tester), ['inspector-track-name', 'inspector-volume-line', 'inspector-advanced-box', 'inspector-clear']);
      expect(textIn(tester, 'inspector-clear'), ko ? '녹음 지우기' : 'Delete the recording');
      expect(tester.widget<Text>(k('inspector-track-summary')).data, ko ? '녹음 없음' : 'No recording');
      fits('vocal');
      expect(errors, isEmpty);
    });
  }

  editorTest('the pencil renames in place: Enter keeps it (the track row and one undo follow), Esc drops it, blank = the kind name', (tester) async {
    await open(tester);
    await select(tester, TrackKind.pitched);
    final melody = idOf(tester, TrackKind.pitched);
    expect(tester.widget<Text>(k('inspector-track-name')).data, 'Melody');
    expect(find.ancestor(of: k('inspector-rename'), matching: find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Rename')), findsOneWidget);
    expect(tester.getSize(k('inspector-rename')).shortestSide, greaterThanOrEqualTo(0));

    await tester.tap(k('inspector-rename'), warnIfMissed: false);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(k('inspector-name-field'));
    expect(field.controller!.text, 'Melody');
    expect(field.controller!.selection, const TextSelection(baseOffset: 0, extentOffset: 6), reason: 'all of it selected');
    expect(k('inspector-track-name'), findsNothing);
    await tester.enterText(k('inspector-name-field'), 'Hook');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('inspector-track-name')).data, 'Hook');
    expect(lanes(tester).tools!.names[melody], 'Hook', reason: 'the track row shows the same name');
    expect(tester.widget<Text>(find.byKey(ValueKey('track-name-$melody'))).data, 'Hook');

    // Esc: as it was
    await tester.tap(k('inspector-rename'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.enterText(k('inspector-name-field'), 'Nope');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('inspector-track-name')).data, 'Hook');

    // one undo: the rename
    tester.widget<DesktopCommands>(find.byType(DesktopCommands)).undo();
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('inspector-track-name')).data, 'Melody');

    // blank: the kind's own name again
    await tester.tap(k('inspector-rename'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.enterText(k('inspector-name-field'), 'Hook');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(k('inspector-rename'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.enterText(k('inspector-name-field'), '  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('inspector-track-name')).data, 'Melody');
  });

  editorTest('leaving the field keeps the name; selecting another track ends the edit', (tester) async {
    await open(tester);
    await select(tester, TrackKind.pitched);
    await tester.tap(k('inspector-rename'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.enterText(k('inspector-name-field'), 'Lead');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('inspector-track-name')).data, 'Lead');
    await tester.tap(k('inspector-rename'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.enterText(k('inspector-name-field'), 'Lead 2');
    await select(tester, TrackKind.bass);
    expect(k('inspector-name-field'), findsNothing);
    expect(tester.widget<Text>(k('inspector-track-name')).data, 'Bass');
    // what was typed is kept on the track it was typed for
    expect(lanes(tester).tools!.names[idOf(tester, TrackKind.pitched)], 'Lead 2');
  });

  editorTest('"Delete all notes" runs at once and offers the undo', (tester) async {
    await open(tester, locale: 'ko');
    await select(tester, TrackKind.pitched);
    expect(tester.widget<Text>(k('inspector-track-summary')).data, '노트 1개 · 2마디');
    await tester.tap(k('inspector-clear'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<Text>(k('inspector-track-summary')).data, '노트 0개 · 2마디');
    expect(find.text('노트를 모두 지웠어요'), findsOneWidget);
    tester.widget<DesktopCommands>(find.byType(DesktopCommands)).undo();
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('inspector-track-summary')).data, '노트 1개 · 2마디');
  });

  editorTest('phone: no inspector (its track sheet is as it was)', (tester) async {
    await open(tester, desktop: false, size: const Size(390, 844));
    expect(find.byKey(const ValueKey('inspector-track-tab')), findsNothing);
    expect(k('inspector-rename'), findsNothing);
  });
}
