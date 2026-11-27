// ui-006 C (docs/specs/ui/ui-006-new-song-start.md): "start from a MIDI
// file" on desktop. The card opens the file window at once (no passage
// window); the whole file becomes a song that opens in the arrange view with
// only the file's tracks and a line that says what was opened; a file that
// cannot be read gets a window with the reason and "pick another file".
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';
import '../support/smf_builder.dart';

class _Store extends LoopStore {
  _Store(this._all);
  final List<Song> _all;
  @override
  List<Song> get songs => _all;
  @override
  Future<void> upsert(Song song) async {}
  @override
  bool get loaded => true;
  @override
  bool get proActive => true; // no free quota in the way
}

List<SmfEvent> everyBar(int channel, int pitch, int from, int to) => [
  for (var b = from; b <= to; b++) ...smfNote(channel, pitch, (b - 1) * kSmfBar, kSmfStep * 2),
];

/// 20 bars: a lead, a bass line and drums.
Uint8List goodFile() => smfSong(
  bpm: 96,
  parts: [
    [smfName('Lead'), ...everyBar(0, 72, 1, 20)],
    everyBar(1, 40, 1, 20),
    everyBar(9, 36, 1, 20),
  ],
);

void main() {
  late Directory root;
  final errors = <String>[];
  // what the file window gives, one answer for each time it opens
  late List<({String name, Uint8List bytes})?> answers;
  var opened = 0;

  setUp(() async {
    useOfflineTestFonts();
    // the real-async wait for the MIDI isolate lets the audio player plugin
    // reach for its channels (the same as midi_section_import_test)
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in const ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers.global/events', 'xyz.luan/audioplayers']) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
    }
    root = await Directory.systemTemp.createTemp('humtrack_midi_start_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    answers = [];
    opened = 0;
    SongsScreen.debugMidiPicker = () async => answers[opened++];
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
    SongsScreen.debugMidiPicker = null;
    SongsScreen.debugDesktopOverride = null;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<void> home(WidgetTester tester, {String locale = 'en', Size size = const Size(1280, 720)}) async {
    SongsScreen.debugDesktopOverride = true;
    EditScreen.debugDesktopOverride = true;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: _Store([Song(id: 'mine', title: 'Mine')]),
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const SongsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void uiTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final e = d.exceptionAsString();
        if (e.contains('overflowed')) {
          errors.add(d.toString());
        } else if (e.contains('MissingPluginException') && e.contains('audioplayers')) {
          // the per-player event channel, not mocked: nothing to do with this
        } else {
          onError?.call(d);
        }
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
      }
    });
  }

  Finder k(String key) => find.byKey(ValueKey(key));

  /// Click the MIDI card and wait for the file to be read (the parsing runs
  /// in an isolate) until [until] is on the screen.
  Future<void> waitFor(WidgetTester tester, Finder until) async {
    for (var i = 0; i < 150 && until.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 400));
    expect(until, findsOneWidget);
  }

  Future<void> pickMidiCard(WidgetTester tester) async {
    await tester.tap(k('songs-new'));
    await tester.pumpAndSettle();
    await tester.tap(k('new-song-midi'));
    await tester.pump();
  }

  for (final locale in const ['ko', 'en']) {
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      uiTest('$locale ${size.width.toInt()}x${size.height.toInt()}: the whole file opens in the arrange view, with its tracks only and a line that says so', (tester) async {
        answers = [(name: 'my tune.mid', bytes: goodFile())];
        await home(tester, locale: locale, size: size);
        await pickMidiCard(tester);
        await waitFor(tester, find.byType(EditScreen));
        expect(opened, 1);
        expect(find.byType(AlertDialog), findsNothing, reason: 'no passage window');
        final song = tester.widget<EditScreen>(find.byType(EditScreen)).song;
        expect(song.title, 'my tune');
        expect([for (final s in song.sections) '${s.name}:${s.bars}'], ['A:8', 'B:8', 'C:4']);
        expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewArrange);
        expect(k('no-tracks'), findsNothing);
        expect([for (final m in tester.widget<Arrangement>(find.byType(Arrangement)).tracks) m.id], unorderedEquals(['melody', 'melodyDec', 'drums']), reason: 'only the tracks of the file');
        final note = find.descendant(of: k('midi-opened'), matching: find.byType(Text));
        expect(tester.widget<Text>(note).data, locale == 'ko' ? 'my tune.mid을 열었어요 · 트랙 3개 · 20마디' : 'Opened my tune.mid · 3 tracks · 20 bars');
        final rect = tester.getRect(k('midi-opened'));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(size.width));
        expect(rect.top, lessThan(120), reason: 'just under the top bar');
        // it goes away by itself
        await tester.pump(const Duration(seconds: 5));
        await tester.pump();
        expect(k('midi-opened'), findsNothing);
        expect(errors, isEmpty);
      });
    }
  }

  uiTest('a click on the line puts it away at once', (tester) async {
    answers = [(name: 'a.mid', bytes: goodFile())];
    await home(tester);
    await pickMidiCard(tester);
    await waitFor(tester, find.byType(EditScreen));
    await tester.tap(k('midi-opened'));
    await tester.pump();
    expect(k('midi-opened'), findsNothing);
  });

  uiTest('the file window was cancelled: still on the song list, no song, no window', (tester) async {
    answers = [null];
    await home(tester);
    await pickMidiCard(tester);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.byType(EditScreen), findsNothing);
    expect(k('midi-open-failed'), findsNothing);
    expect(k('new-song-dialog'), findsNothing);
    expect(find.byType(SongsScreen), findsOneWidget);
  });

  for (final locale in const ['ko', 'en']) {
    uiTest('$locale: a file that is not MIDI: the "could not read" window without a reason; Close goes back to the list', (tester) async {
      answers = [(name: 'broken.mid', bytes: Uint8List.fromList(List.filled(200, 7)))];
      await home(tester, locale: locale);
      await pickMidiCard(tester);
      await waitFor(tester, k('midi-open-failed'));
      final ko = locale == 'ko';
      expect(find.text(ko ? '이 MIDI 파일을 읽지 못했어요' : 'Could not read this MIDI file'), findsOneWidget);
      expect(find.text(ko ? '파일이 손상됐거나 지원하지 않는 형식일 수 있어요. 다른 파일로 다시 해 보세요.' : 'The file may be damaged or in a format that is not supported. Try again with another file.'), findsOneWidget);
      expect(k('midi-open-failed-reason'), findsNothing);
      expect(find.descendant(of: k('midi-open-failed-close'), matching: find.text(ko ? '닫기' : 'Close')), findsOneWidget);
      expect(find.descendant(of: k('midi-open-failed-again'), matching: find.text(ko ? '다른 파일 고르기' : 'Pick another file')), findsOneWidget);
      await tester.tap(k('midi-open-failed-close'));
      await tester.pumpAndSettle();
      expect(k('midi-open-failed'), findsNothing);
      expect(find.byType(EditScreen), findsNothing);
      expect(opened, 1);
      expect(errors, isEmpty);
    });
  }

  final reasons = <String, (Uint8List Function(), String, String)>{
    'the tempo changes': (
      () => smfSong(parts: [everyBar(0, 60, 1, 4)], conductor: [smfTempo(90, tick: kSmfBar * 2)]),
      '템포가 중간에 바뀌는 파일은 아직 열 수 없어요',
      'Files whose tempo changes cannot be opened yet',
    ),
    'not in 4/4': (
      () => smfSong(beats: 3, parts: [everyBar(0, 60, 1, 4)]),
      '4/4 박자가 아닌 파일은 아직 열 수 없어요',
      'Files that are not in 4/4 cannot be opened yet',
    ),
    'the tempo is out of range': (
      () => smfSong(bpm: 300, parts: [everyBar(0, 60, 1, 4)]),
      '빠르기가 40~240 BPM의 정수가 아닌 파일은 아직 열 수 없어요',
      'Files whose tempo is not a whole number from 40 to 240 BPM cannot be opened yet',
    ),
    'longer than 128 bars': (
      () => smfSong(parts: [everyBar(0, 60, 1, 129)]),
      '128마디보다 긴 파일은 아직 열 수 없어요',
      'Files longer than 128 bars cannot be opened yet',
    ),
    'too many parts': (
      () => smfSong(parts: [for (var i = 0; i < 14; i++) everyBar(0, 60 + i, 1, 2)]),
      '악기 줄이 너무 많은 파일은 아직 열 수 없어요',
      'Files with too many instrument parts cannot be opened yet',
    ),
    'no notes': (
      () => smfSong(parts: [[smfProgram(0, 5)]]),
      '음이 하나도 없는 파일이에요',
      'The file has no notes',
    ),
  };
  for (final entry in reasons.entries) {
    for (final locale in const ['ko', 'en']) {
      uiTest('$locale: ${entry.key}: the window says why', (tester) async {
        answers = [(name: 'x.mid', bytes: entry.value.$1())];
        await home(tester, locale: locale, size: const Size(960, 600));
        await pickMidiCard(tester);
        await waitFor(tester, k('midi-open-failed'));
        expect(tester.widget<Text>(k('midi-open-failed-reason')).data, locale == 'ko' ? entry.value.$2 : entry.value.$3);
        expect(find.byType(EditScreen), findsNothing);
        expect(errors, isEmpty);
      });
    }
  }

  uiTest('"pick another file" opens the file window again; the second file opens. Esc closes the window', (tester) async {
    answers = [
      (name: 'waltz.mid', bytes: smfSong(beats: 3, parts: [everyBar(0, 60, 1, 4)])),
      (name: 'waltz.mid', bytes: smfSong(beats: 3, parts: [everyBar(0, 60, 1, 4)])),
      null,
      (name: 'waltz.mid', bytes: smfSong(beats: 3, parts: [everyBar(0, 60, 1, 4)])),
      (name: 'drums only.mid', bytes: smfSong(parts: [everyBar(9, 36, 1, 3)])),
    ];
    await home(tester);
    await pickMidiCard(tester);
    await waitFor(tester, k('midi-open-failed'));
    // Esc: closed, on the list
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(k('midi-open-failed'), findsNothing);
    expect(find.byType(EditScreen), findsNothing);
    expect(opened, 1);
    // again: "pick another", cancelled in the file window
    await pickMidiCard(tester);
    await waitFor(tester, k('midi-open-failed'));
    expect(opened, 2);
    await tester.tap(k('midi-open-failed-again'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pumpAndSettle();
    expect(opened, 3, reason: 'the file window opened again');
    expect(k('midi-open-failed'), findsNothing);
    expect(find.byType(EditScreen), findsNothing);
    // again: "pick another", a good file this time
    await pickMidiCard(tester);
    await waitFor(tester, k('midi-open-failed'));
    await tester.tap(k('midi-open-failed-again'));
    await tester.pump();
    await waitFor(tester, find.byType(EditScreen));
    expect(opened, 5);
    final song = tester.widget<EditScreen>(find.byType(EditScreen)).song;
    expect([for (final m in song.sections.single.trackMetas) m.id], ['drums'], reason: 'a file of drums only: a song with the drum track only');
    expect(song.sections.single.bars, 4);
    expect(tester.widget<Text>(find.descendant(of: k('midi-opened'), matching: find.byType(Text))).data, 'Opened drums only.mid · 1 track · 4 bars');
  });
}
