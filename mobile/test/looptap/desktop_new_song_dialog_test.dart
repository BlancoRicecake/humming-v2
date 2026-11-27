// ui-006 A (docs/specs/ui/ui-006-new-song-start.md): the desktop "new song"
// window. Three cards of the same size and look (humming, a MIDI file, an
// empty editor); Tab moves, Enter picks, Esc closes; the first-song card
// opens the same window; no MIDI import icon in the header. The phone keeps
// its own flow.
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
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/new_song_dialog.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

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

void main() {
  late Directory root;
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_new_song_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
    SongsScreen.debugDesktopOverride = null;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<_Store> home(WidgetTester tester, {String locale = 'en', bool desktop = true, Size size = const Size(1280, 720), List<Song>? songs}) async {
    SongsScreen.debugDesktopOverride = desktop;
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = _Store(songs ?? [Song(id: 'mine', title: 'Mine')]);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const SongsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  void uiTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('new_song_dialog.dart') && text.contains('overflowed')) errors.add(text);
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
  Future<void> openDialog(WidgetTester tester) async {
    await tester.tap(k('songs-new'));
    await tester.pumpAndSettle();
    expect(k('new-song-dialog'), findsOneWidget);
  }

  const cards = ['new-song-hum', 'new-song-midi', 'new-song-blank'];

  for (final locale in const ['ko', 'en']) {
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      uiTest('$locale ${size.width.toInt()}x${size.height.toInt()}: three cards in one row, the same size and look; no MIDI icon in the header', (tester) async {
        await home(tester, locale: locale, size: size);
        final ko = locale == 'ko';
        expect(k('songs-import-midi'), findsNothing);
        await openDialog(tester);
        expect(find.text(ko ? '새 곡을 어떻게 시작할까요?' : 'How do you want to start the new song?'), findsOneWidget);
        final rects = [for (final key in cards) tester.getRect(k(key))];
        // (to a tenth of a pixel: a third of the row is not a whole number)
        expect({for (final r in rects) '${(r.width * 10).round()}x${(r.height * 10).round()}'}, hasLength(1), reason: 'one size: ${[for (final r in rects) r.size]}');
        expect({for (final r in rects) (r.top * 10).round()}, hasLength(1), reason: 'one row');
        expect(rects[1].left - rects[0].right, closeTo(14, .01));
        expect(rects[2].left - rects[1].right, closeTo(14, .01));
        expect(rects[2].right, lessThanOrEqualTo(size.width));
        // the same look: one surface for the three Material cards, no accent
        // background; the two without the focus have one border, and the
        // one with the focus (the first) has a ring, a neutral line
        Material card(String key) => tester.widget<Material>(find.ancestor(of: k(key), matching: find.byType(Material)).first);
        expect({for (final key in cards) card(key).color}, {LT.surface2}, reason: 'no card is the highlighted one');
        expect(card(cards[1]).shape, card(cards[2]).shape);
        final ring = (card(cards[0]).shape! as RoundedRectangleBorder).side;
        expect(ring.width, 2);
        expect(ring.color, LT.t1, reason: 'the focus ring is not the accent colour');
        expect((card(cards[1]).shape! as RoundedRectangleBorder).side.color, LT.border);
        for (final key in cards) {
          final ink = tester.widget<InkWell>(k(key));
          expect(ink.focusColor, Colors.transparent, reason: 'the focus does not fill the card');
        }
        final titles = ko ? ['허밍으로 시작', 'MIDI 파일로 시작', '빈 편집기로 시작'] : ['Start by humming', 'Start from a MIDI file', 'Start with an empty editor'];
        for (var i = 0; i < 3; i++) {
          expect(find.descendant(of: k(cards[i]), matching: find.text(titles[i])), findsOneWidget);
        }
        expect(find.descendant(of: k('new-song-blank'), matching: find.text(ko ? '트랙이 하나도 없는 편집기를 바로 열어요.' : 'Open the editor right away, with no tracks in it.')), findsOneWidget);
        expect(errors, isEmpty);
      });
    }
  }

  uiTest('keys: the first card has the focus, Tab moves on, Enter picks; Esc and the close button close without a song', (tester) async {
    await home(tester);
    await openDialog(tester);
    bool focused(String key) => Focus.of(tester.element(find.descendant(of: k(key), matching: find.byType(Padding)).first)).hasPrimaryFocus;
    expect(focused('new-song-hum'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focused('new-song-midi'), isTrue);
    // the ring went with the focus
    RoundedRectangleBorder border(String key) =>
        tester.widget<Material>(find.ancestor(of: k(key), matching: find.byType(Material)).first).shape! as RoundedRectangleBorder;
    expect(border('new-song-midi').side.width, 2);
    expect(border('new-song-hum').side.width, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focused('new-song-blank'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(k('new-song-dialog'), findsNothing);
    expect(find.byType(EditScreen), findsNothing, reason: 'no song was made');
    await openDialog(tester);
    await tester.tap(k('new-song-close'));
    await tester.pumpAndSettle();
    expect(k('new-song-dialog'), findsNothing);
    expect(find.byType(EditScreen), findsNothing);
    // Tab to the third card, Enter: the empty editor
    await openDialog(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(EditScreen), findsOneWidget);
    expect(k('no-tracks'), findsOneWidget);
  });

  uiTest('"empty editor" opens an editor with no tracks; "humming" opens the guided start', (tester) async {
    await home(tester);
    await openDialog(tester);
    await tester.tap(k('new-song-blank'));
    await tester.pumpAndSettle();
    final blank = tester.widget<EditScreen>(find.byType(EditScreen));
    expect(blank.song.sections.single.trackMetas, isEmpty);
    expect(blank.guidedStart, isFalse);
    expect(k('no-tracks'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await home(tester);
    await openDialog(tester);
    await tester.tap(k('new-song-hum'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final hum = tester.widget<EditScreen>(find.byType(EditScreen));
    expect(hum.guidedStart, isTrue);
    expect(hum.guidedEntrySource, 'new_song');
    expect(hum.song.sections.single.trackMetas, isNotEmpty, reason: 'the guided start keeps its tracks (until the hum screens are redone)');
  });

  for (final locale in const ['ko', 'en']) {
    uiTest('$locale: with no song of your own the first-song card says "start a new song" and opens the same window', (tester) async {
      await home(tester, locale: locale, songs: []);
      expect(find.descendant(of: k('first-song-start'), matching: find.text(locale == 'ko' ? '새 곡 시작하기' : 'Start a new song')), findsOneWidget);
      await tester.ensureVisible(k('first-song-start'));
      await tester.tap(k('first-song-start'));
      await tester.pumpAndSettle();
      expect(k('new-song-dialog'), findsOneWidget, reason: 'the same three ways, the first song too');
      expect(find.byType(EditScreen), findsNothing);
    });
  }

  uiTest('phone: its own flow (the chooser of two lines, the MIDI icon), no cards', (tester) async {
    await home(tester, desktop: false, size: const Size(844, 390));
    expect(k('songs-import-midi'), findsOneWidget);
    await tester.tap(k('songs-new'));
    await tester.pumpAndSettle();
    expect(k('new-song-dialog'), findsNothing);
    expect(find.byType(SimpleDialog), findsOneWidget);
  });

  test('the three ways', () => expect(NewSongStart.values, hasLength(3)));
}
