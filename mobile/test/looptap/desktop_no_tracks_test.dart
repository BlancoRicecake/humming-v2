// ui-006 D (docs/specs/ui/ui-006-new-song-start.md): the editor of a song
// without tracks ("start with an empty editor"). Desktop: the arrange view
// with "no tracks yet" and the six track cards; Edit, play and record are off
// and the inspector says why it is empty. A card makes the first track (still
// the arrange view); deleting the last track brings the cards back.
// After the first track: a bubble under its row (once ever), the track opens
// on its grid, and an empty grid shows "shall we put the first note in?".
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
import 'package:humming/looptap/widgets/desktop_mixer_panel.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/surfaces/step_grid.dart';
import 'package:humming/looptap/widgets/track_kind_cards.dart';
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
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_no_tracks_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    // ui-028: "how are you listening?" was answered (headphones): a hum
    // take is heard, as before
    LoopPrefs.instance.vocalBackingAsked.value = true;
    LoopPrefs.instance.vocalBackingOn.value = true;
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.vocalBackingAsked.value = false;
    LoopPrefs.instance.vocalBackingOn.value = false;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<void> open(WidgetTester tester, {String locale = 'en', bool desktop = true, Size size = const Size(1280, 720), Song? song}) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = _Store();
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: song ?? store.createBlank()),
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
        if (text.contains('overflowed')) errors.add(text);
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
  DesktopCommands commands(WidgetTester tester) => tester.widget<DesktopCommands>(find.byType(DesktopCommands));
  bool tooltip(String key, String message) =>
      find.ancestor(of: k(key), matching: find.byWidgetPredicate((w) => w is Tooltip && w.message == message)).evaluate().isNotEmpty;
  VoidCallback? tapOf(WidgetTester tester, String key) => tester.widget<GestureDetector>(k(key)).onTap;

  for (final locale in const ['ko', 'en']) {
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      editorTest('$locale ${size.width.toInt()}x${size.height.toInt()}: no tracks = the arrange view with the cards; Edit, play and record are off', (tester) async {
        LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit; // the saved view
        await open(tester, locale: locale, size: size);
        final ko = locale == 'ko';
        expect(k('no-tracks'), findsOneWidget);
        expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewArrange, reason: 'a song without tracks opens in the arrange view');
        expect(find.text(ko ? '아직 트랙이 없어요' : 'No tracks yet'), findsOneWidget);
        expect(find.text(ko ? '어떤 트랙부터 만들까요? 나중에 얼마든지 더하거나 지울 수 있어요.' : 'Which track first? You can add and delete tracks any time.'), findsOneWidget);
        // the same cards as the add-track window, all the same size
        expect(find.descendant(of: k('no-tracks'), matching: find.byType(TrackKindCards)), findsOneWidget);
        final sizes = {
          for (final type in const ['melody', 'bass', 'drums', 'beatDec', 'vocal', 'guitarInput']) tester.getSize(k('add-track-$type')),
        };
        expect(sizes, hasLength(1), reason: 'six cards of one size');
        expect(find.byType(Arrangement), findsNothing, reason: 'no track list yet');
        // off: the Edit view (it says why), play, the whole song, record
        expect(tester.widget<TextButton>(k('view-edit')).onPressed, isNull);
        expect(tooltip('view-edit', ko ? '트랙을 먼저 추가하세요' : 'Add a track first'), isTrue);
        for (final key in const ['top-play', 'top-play-all', 'top-record']) {
          expect(tapOf(tester, key), isNull, reason: key);
        }
        // the inspector
        if (size.width >= 1100) {
          expect(find.descendant(of: k('inspector-no-tracks'), matching: find.text(ko ? '트랙을 추가하면 여기에 설정이 보여요' : 'Add a track and its settings show here')), findsOneWidget);
          expect(k('inspector-track-name'), findsNothing);
        }
        // the shortcuts do nothing (and nothing throws)
        commands(tester).play();
        commands(tester).playAll?.call();
        commands(tester).record();
        commands(tester).hum?.call();
        commands(tester).viewToggle?.call();
        await tester.pump();
        expect(k('no-tracks'), findsOneWidget);
        expect(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_HumModal'), findsNothing);
        expect(errors, isEmpty);
      });
    }
  }

  editorTest('no tracks: Space, R, Enter and the other keys do nothing; the mixer opens empty', (tester) async {
    await open(tester);
    for (final key in [LogicalKeyboardKey.space, LogicalKeyboardKey.keyR, LogicalKeyboardKey.enter, LogicalKeyboardKey.delete, LogicalKeyboardKey.keyA, LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.f2]) {
      await tester.sendKeyEvent(key);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(k('no-tracks'), findsOneWidget);
    expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewArrange);
    expect(tester.widget<EditScreen>(find.byType(EditScreen)).song.sections.single.trackMetas, isEmpty);
    await tester.tap(k('top-mixer'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(DesktopMixerPanel), findsOneWidget);
    expect(tester.widget<DesktopMixerPanel>(find.byType(DesktopMixerPanel)).tracks, isEmpty);
    expect(errors, isEmpty);
  });

  editorTest('a card makes the first track, selected, still in the arrange view; then everything is on again', (tester) async {
    await open(tester);
    await tester.tap(k('add-track-bass'));
    await tester.pumpAndSettle();
    expect(k('no-tracks'), findsNothing);
    final lanes = tester.widget<Arrangement>(find.byType(Arrangement));
    expect([for (final m in lanes.tracks) m.id], ['bass'], reason: 'the base bass track came back, nothing else');
    expect(lanes.activeId, 'bass');
    expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewArrange, reason: 'it stays in the arrange view');
    expect(k('timeline-minimap'), findsNothing);
    expect(tester.widget<TextButton>(k('view-edit')).onPressed, isNotNull);
    expect(tapOf(tester, 'top-play'), isNotNull);
    expect(k('inspector-no-tracks'), findsNothing);
    expect(tester.widget<Text>(k('inspector-track-name')).data, 'Bass');
    // a second one, from the usual add-track row
    lanes.onAddTrack!();
    await tester.pumpAndSettle();
    await tester.tap(k('add-track-drums'));
    await tester.pumpAndSettle();
    expect([for (final m in tester.widget<Arrangement>(find.byType(Arrangement)).tracks) m.id], ['bass', 'drums']);
  });

  editorTest('deleting the last track brings the cards back; undo brings the track back', (tester) async {
    await open(tester);
    await tester.tap(k('add-track-melody'));
    await tester.pumpAndSettle();
    // to the edit view, then delete the only track from there
    tester.widget<Arrangement>(find.byType(Arrangement)).onOpenTrack!('melody');
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewEdit);
    tester.widget<Arrangement>(find.byType(Arrangement)).tools!.onDelete('melody');
    await tester.pumpAndSettle();
    expect(k('no-tracks'), findsOneWidget);
    expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewArrange);
    expect(tester.widget<TextButton>(k('view-edit')).onPressed, isNull);
    commands(tester).undo();
    await tester.pumpAndSettle();
    expect(k('no-tracks'), findsNothing);
    expect([for (final m in tester.widget<Arrangement>(find.byType(Arrangement)).tracks) m.id], ['melody']);
  });

  editorTest('"make a track by humming": a melody track, then the humming window', (tester) async {
    await open(tester, locale: 'ko');
    expect(find.descendant(of: k('no-tracks-hum'), matching: find.text('허밍으로 트랙을 만들 수도 있어요')), findsOneWidget);
    await tester.tap(k('no-tracks-hum'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final modal = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_HumModal');
    expect(modal, findsOneWidget);
    Navigator.of(tester.element(modal)).pop();
    await tester.pumpAndSettle();
    expect([for (final m in tester.widget<Arrangement>(find.byType(Arrangement)).tracks) m.id], ['melody'], reason: 'the track stays when the window is cancelled');
  });

  editorTest('a song with tracks is not touched: the saved view, no cards', (tester) async {
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    await open(tester, song: Song(id: 'full', title: 'Full', sections: [Section(id: 'A', name: 'A')]));
    expect(k('no-tracks'), findsNothing);
    expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewEdit);
    expect(tester.widget<Arrangement>(find.byType(Arrangement)).tracks, hasLength(kTracks.length));
  });

  // (ui-024 D: a phone has the cards too, in one row:
  // test/looptap/phone_new_song_test.dart)
  editorTest('phone: the cards in its own editor (not the desktop\'s screen, not the old plain one)', (tester) async {
    await open(tester, desktop: false, size: const Size(844, 390));
    expect(k('no-tracks'), findsNothing);
    expect(k('phone-no-tracks'), findsOneWidget);
    expect(find.byType(TrackKindCards), findsOneWidget);
    expect(find.widgetWithText(FilledButton, lookupL10n(const Locale('en')).addTrackTitle), findsNothing);
  });

  group('after the first track', () {
    for (final locale in const ['ko', 'en']) {
      editorTest('$locale: a bubble under the first track row, once ever; a click anywhere puts it away', (tester) async {
        await open(tester, locale: locale);
        expect(k('first-track-hint'), findsNothing);
        await tester.tap(k('add-track-melody'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: k('first-track-hint'),
            matching: find.text(locale == 'ko' ? '줄을 더블클릭하거나 Enter를 누르면 음을 넣는 화면이 열려요' : 'Double-click the row or press Enter to open the screen where you put the notes in'),
          ),
          findsOneWidget,
        );
        expect(LoopPrefs.instance.firstTrackHintSeen.value, isTrue, reason: 'saved as seen when it shows');
        // under the row, over the lanes
        final row = tester.getRect(k('track-label-melody')), bubble = tester.getRect(k('first-track-hint'));
        expect(bubble.top, greaterThanOrEqualTo(row.bottom - 1));
        expect(bubble.left, greaterThan(row.right));
        await tester.tapAt(const Offset(640, 500));
        await tester.pumpAndSettle();
        expect(k('first-track-hint'), findsNothing);
        // never again: not for the first track of an empty editor either
        tester.widget<Arrangement>(find.byType(Arrangement)).tools!.onDelete('melody');
        await tester.pumpAndSettle();
        await tester.tap(k('add-track-bass'));
        await tester.pumpAndSettle();
        expect(k('first-track-hint'), findsNothing);
        expect(errors, isEmpty);
      });
    }

    editorTest('a key puts the bubble away too, and still does what it does', (tester) async {
      await open(tester);
      await tester.tap(k('add-track-melody'));
      await tester.pumpAndSettle();
      expect(k('first-track-hint'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(k('first-track-hint'), findsNothing);
      // a second first track: the key that opens the track (Enter) is not
      // swallowed by the bubble
      LoopPrefs.instance.firstTrackHintSeen.value = false;
      tester.widget<Arrangement>(find.byType(Arrangement)).tools!.onDelete('melody');
      await tester.pumpAndSettle();
      await tester.tap(k('add-track-bass'));
      await tester.pumpAndSettle();
      expect(k('first-track-hint'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(k('first-track-hint'), findsNothing);
      expect(LoopPrefs.instance.desktopView.value, LoopPrefs.kDesktopViewEdit, reason: 'Enter opened the track');
      expect(errors, isEmpty);
    });

    editorTest('no bubble for a track added to a song that has tracks', (tester) async {
      await open(tester, song: Song(id: 'full', title: 'Full', sections: [Section(id: 'A', name: 'A')]));
      await showArrange(tester);
      tester.widget<Arrangement>(find.byType(Arrangement)).onAddTrack!();
      await tester.pumpAndSettle();
      await tester.tap(k('add-track-bass'));
      await tester.pumpAndSettle();
      expect(k('first-track-hint'), findsNothing);
      expect(LoopPrefs.instance.firstTrackHintSeen.value, isFalse);
    });

    editorTest('the first track opens on its grid (the saved pads / grid side is not changed) with the guide; the first note puts the guide away', (tester) async {
      await open(tester, locale: 'ko');
      await tester.tap(k('add-track-melody'));
      await tester.pumpAndSettle();
      expect(LoopPrefs.instance.editSurface.value, 'pads');
      tester.widget<Arrangement>(find.byType(Arrangement)).onOpenTrack!('melody');
      await tester.pumpAndSettle();
      expect(k('first-track-hint'), findsNothing, reason: 'opening the track puts the bubble away');
      expect(k('pitch-grid-viewport'), findsOneWidget, reason: 'the grid, not the pads');
      expect(LoopPrefs.instance.editSurface.value, 'pads', reason: 'the saved side stays as the user left it');
      expect(find.descendant(of: k('empty-grid-guide'), matching: find.text('첫 음을 넣어 볼까요?')), findsOneWidget);
      for (final tip in const ['칸을 누르면 음이 들어가고, 끌면 길어져요', '밝은 줄은 곡의 키에 어울리는 음이에요', '오른쪽 위 "허밍"으로 흥얼거려 넣을 수도 있어요']) {
        expect(find.descendant(of: k('empty-grid-guide'), matching: find.text(tip)), findsOneWidget, reason: tip);
      }
      // the card takes no clicks: a click on it lands on the cell behind
      await tester.tapAt(tester.getCenter(k('empty-grid-guide')));
      await tester.pumpAndSettle();
      expect(tester.widget<StepGrid>(find.byType(StepGrid)).notes, hasLength(1));
      expect(k('empty-grid-guide'), findsNothing, reason: 'the first note is in');
      // a second pitched track follows the saved side (pads)
      await showArrange(tester);
      tester.widget<Arrangement>(find.byType(Arrangement)).onAddTrack!();
      await tester.pumpAndSettle();
      await tester.tap(k('add-track-bass'));
      await tester.pumpAndSettle();
      tester.widget<Arrangement>(find.byType(Arrangement)).onOpenTrack!('bass');
      await tester.pumpAndSettle();
      expect(k('pitch-grid-viewport'), findsNothing);
      expect(k('pads-bass'), findsOneWidget);
      expect(errors, isEmpty);
    });

    editorTest('any empty grid shows the guide; the phone never does', (tester) async {
      LoopPrefs.instance.editSurface.value = 'grid';
      await open(tester, song: Song(id: 'full', title: 'Full', sections: [Section(id: 'A', name: 'A')]));
      await showArrange(tester);
      tester.widget<Arrangement>(find.byType(Arrangement)).onOpenTrack!('melody');
      await tester.pumpAndSettle();
      expect(k('empty-grid-guide'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await open(tester, desktop: false, size: const Size(390, 844), song: Song(id: 'full', title: 'Full', sections: [Section(id: 'A', name: 'A')]));
      expect(k('empty-grid-guide'), findsNothing);
    });
  });
}
