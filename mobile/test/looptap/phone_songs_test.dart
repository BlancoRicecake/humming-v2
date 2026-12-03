// ui-024 (docs/specs/ui/ui-024-phone-songs-new.md, PWO-05): the phone's
// song list. One 44 px top row, four cards a row (two rows on 844 x 390),
// the card menu, picking several songs.
//
// The real song list with a store on a temporary folder. The numbers in
// the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/guided_hum_panel.dart';
import 'package:provider/provider.dart';

import '../support/long_l10n.dart';
import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneSmall, kPhoneLarge, kPhoneInsets;
import '../support/smf_builder.dart';
import '../support/vocal_take.dart';

class _Store extends LoopStore {
  bool pro = true;
  @override
  bool get loaded => true;
  @override
  bool get proActive => pro;

  /// The last delete, so a test can let storage go idle.
  Future<void>? lastDelete;
  @override
  Future<void> delete(String id) => lastDelete = super.delete(id);
}

void main() {
  late Directory root;
  // (an editor opened from the list needs the sound plugins faked)
  final rig = VocalTakeRig();
  final overflows = <String>[];
  void Function(FlutterErrorDetails)? onError;

  setUp(() async {
    useOfflineTestFonts();
    SongsScreen.debugDesktopOverride = false;
    EditScreen.debugDesktopOverride = false;
    root = await Directory.systemTemp.createTemp('humtrack_phone_songs_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    await LoopStorage.load();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => root.path,
    );
    await rig.setUp(root);
    EditScreen.debugForgetPhoneViews();
    overflows.clear();
    onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) {
        overflows.add(d.toString());
      } else {
        onError?.call(d);
      }
    };
  });
  tearDown(() async {
    FlutterError.onError = onError;
    await rig.tearDown();
    SongsScreen.debugMidiPicker = null;
    SongsScreen.debugDesktopOverride = null;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// The list with [count] songs of the user ("Song 1" ...).
  Future<_Store> show(
    WidgetTester tester, {
    int count = 7,
    Size size = kPhone,
    String locale = 'ko',
    bool long = false,
    EdgeInsets insets = EdgeInsets.zero,
    bool pro = true,
  }) async {
    final store = _Store()..pro = pro;
    await tester.runAsync(() async {
      for (var i = 1; i <= count; i++) {
        await store.upsert(Song(id: 'lt$i', title: 'Song $i'));
      }
    });
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    overflows.clear();
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: long ? longL10nDelegates : L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(padding: insets, viewPadding: insets),
                child: child!,
              ),
          home: const SongsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
  }

  /// The i-th card on screen (1 = the first of the first row; the list is
  /// newest first, so that is not "Song 1").
  Rect card(WidgetTester tester, int i) {
    // (ui-031: the card's parts are "song-card-art-…", "-title-…": the card
    // itself is "song-card-<the song's id>")
    final whole = RegExp(r'^song-card-lt\d+$');
    final rects = [
      for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String> && whole.hasMatch((w.key! as ValueKey<String>).value)).evaluate())
        tester.getRect(find.byWidget(e.widget)),
    ]..sort((a, b) => a.top != b.top ? a.top.compareTo(b.top) : a.left.compareTo(b.left));
    return rects[i - 1];
  }

  Future<void> openMenu(WidgetTester tester, int i) async {
    await tester.tap(find.descendant(of: find.ancestor(of: k('song-card-lt$i'), matching: find.byType(Stack)).first, matching: find.byTooltip('더 보기')));
    await tester.pumpAndSettle();
  }

  group('A. the list', () {
    testWidgets('1, 2. one 44 px row: the logo\'s words, the buttons with a 44 px press and a name; no "select", no tag line', (tester) async {
      await show(tester);
      final header = tester.getRect(k('songs-header'));
      expect(header.height, 44);
      expect(header.top, 0);
      expect(find.textContaining('Hum'), findsOneWidget);
      expect(find.text('탭으로 만드는 비트'), findsNothing, reason: 'no tag line');
      expect(k('songs-select'), findsNothing);
      for (final (key, tip) in [
        ('songs-announcements', '공지사항'),
        ('songs-open-backup', '백업 파일 열기'),
        ('songs-settings', '설정'),
        ('songs-account', '계정'),
      ]) {
        final rect = tester.getRect(k(key));
        expect(rect.width, greaterThanOrEqualTo(44), reason: key);
        expect(rect.height, greaterThanOrEqualTo(44), reason: key);
        expect(header.contains(rect.center), isTrue, reason: key);
        expect(find.byTooltip(tip), findsWidgets, reason: tip);
      }
      expect(k('songs-pro'), findsOneWidget);
      expect(tester.getSize(k('songs-pro')).height, 44);
      // "new song" at the right end
      expect(find.descendant(of: k('songs-new'), matching: find.text('새 곡')), findsOneWidget);
      expect(tester.getRect(k('songs-new')).right, 844 - 12);
      // the buttons in the order of the picture
      final xs = [for (final key in ['songs-announcements', 'songs-open-backup', 'songs-pro', 'songs-settings', 'songs-account', 'songs-new']) tester.getRect(k(key)).left];
      expect(xs, [...xs]..sort());
      expect(overflows, isEmpty);
      await done(tester);
    });

    testWidgets('3. seven songs: four cards a row of 196 x 150 with 12 between, two rows in view, the eighth tile is "new song"', (tester) async {
      await show(tester);
      for (var i = 1; i <= 7; i++) {
        expect(card(tester, i).size, const Size(196, 150), reason: 'card $i');
        expect(card(tester, i).bottom, lessThanOrEqualTo(390), reason: 'card $i is whole');
      }
      expect(card(tester, 1).left, 12);
      expect(card(tester, 2).left - card(tester, 1).right, 12);
      expect(card(tester, 4).right, 844 - 12);
      expect(card(tester, 5).top - card(tester, 1).bottom, 12);
      expect(card(tester, 5).left, 12);
      final tile = tester.getRect(find.text('새 곡 만들기'));
      expect(tile.center.dx, greaterThan(card(tester, 7).right));
      expect(tile.center.dy, greaterThan(card(tester, 5).top));
      expect(find.text('새 루프 만들기'), findsNothing);
      // nothing to scroll
      expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.maxScrollExtent, 0);
      expect(overflows, isEmpty);
      await done(tester);
    });

    testWidgets('4. 667 x 375: three cards a row, two rows; 932 x 430: four', (tester) async {
      await show(tester, size: kPhoneSmall);
      expect(card(tester, 3).right, 667 - 12);
      expect(card(tester, 4).left, 12);
      expect(card(tester, 4).top, greaterThan(card(tester, 1).bottom));
      expect(card(tester, 1).height, 150);
      expect(card(tester, 4).bottom, lessThanOrEqualTo(375));
      expect(overflows, isEmpty);
      await done(tester);
      await show(tester, size: kPhoneLarge);
      expect(card(tester, 4).right, 932 - 12);
      expect(card(tester, 5).left, 12);
      expect(overflows, isEmpty);
      await done(tester);
    });

    testWidgets('5. no song of the user yet: the "first song" card in the first place, as high as a card, without its two lines', (tester) async {
      await show(tester, count: 0);
      final first = tester.getRect(k('first-song-card'));
      expect(first.height, 150);
      expect(first.left, 12);
      expect(find.text('첫 곡을 만들어 보세요'), findsOneWidget);
      expect(find.textContaining('로그인 없이'), findsNothing);
      expect(find.descendant(of: k('first-song-start'), matching: find.text('허밍으로 시작')), findsOneWidget);
      expect(overflows, isEmpty);
      await done(tester);
    });

    testWidgets('not Pro on a phone: no PRO chip (as before); the rest of the row is there', (tester) async {
      await show(tester, pro: false, count: 2);
      expect(k('songs-pro'), findsNothing);
      expect(k('songs-new'), findsOneWidget);
      expect(overflows, isEmpty);
      await done(tester);
    });
  });

  group('B. the card menu and picking several', () {
    testWidgets('6, 7. the menu: export, backup, rename, duplicate, select several, delete; "select several" picks that song', (tester) async {
      await show(tester);
      // the three dots take a finger
      final dots = find.descendant(of: find.ancestor(of: k('song-card-lt2'), matching: find.byType(Stack)).first, matching: find.byTooltip('더 보기'));
      expect(tester.getSize(dots).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(dots).height, greaterThanOrEqualTo(44));
      await openMenu(tester, 2);
      final names = ['내보내기', '백업 파일 만들기', '이름 바꾸기', '복제', '여러 곡 고르기', '삭제'];
      final ys = [for (final name in names) tester.getRect(find.text(name)).top];
      expect(ys, [...ys]..sort(), reason: 'in this order');
      expect(overflows, isEmpty);
      await tester.tap(k('card-select'));
      await tester.pumpAndSettle();
      expect(k('songs-select-bar'), findsOneWidget);
      expect(tester.getSize(k('songs-select-bar')).height, 44);
      expect(tester.widget<Text>(k('songs-select-count')).data, '1곡 고름');
      expect(k('songs-header'), findsNothing);
      expect(find.byTooltip('더 보기'), findsNothing, reason: 'no card menus while picking');
      expect(find.text('새 곡 만들기'), findsNothing, reason: 'no "new" tile while picking');
      expect(overflows, isEmpty);
      await done(tester);
    });

    testWidgets('7, 8. a long press picks; a press picks more and lets go; select all; close; the system\'s back ends it', (tester) async {
      await show(tester);
      await tester.longPress(k('song-card-lt1'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(k('songs-select-count')).data, '1곡 고름');
      await tester.tap(k('song-card-lt3'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(k('songs-select-count')).data, '2곡 고름');
      await tester.tap(k('song-card-lt3'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(k('songs-select-count')).data, '1곡 고름');
      for (final text in ['전체 선택', '백업 파일 만들기', '삭제']) {
        expect(find.descendant(of: k('songs-select-bar'), matching: find.text(text)), findsOneWidget);
      }
      // the three buttons are whole, at the right end
      expect(tester.getRect(k('songs-delete-picked')).right, 844 - 12);
      expect(tester.getRect(k('songs-select-all')).left, greaterThan(tester.getRect(k('songs-select-count')).right));
      expect(
        tester.state<ScrollableState>(find.descendant(of: k('songs-select-bar'), matching: find.byType(Scrollable)).first).position.maxScrollExtent,
        0,
      );
      await tester.tap(k('songs-select-all'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(k('songs-select-count')).data, '7곡 고름');
      await tester.tap(k('songs-select-done'));
      await tester.pumpAndSettle();
      expect(k('songs-select-bar'), findsNothing);
      expect(k('songs-header'), findsOneWidget);
      // the back button: the picking ends, the list stays
      await tester.longPress(k('song-card-lt2'));
      await tester.pumpAndSettle();
      expect(k('songs-select-bar'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(k('songs-select-bar'), findsNothing);
      expect(find.byType(SongsScreen), findsOneWidget);
      expect(overflows, isEmpty);
      await done(tester);
    });

    testWidgets('9. two songs picked: backup files are made of those two; delete asks and takes them away', (tester) async {
      final store = await show(tester, count: 3);
      await tester.longPress(k('song-card-lt1'));
      await tester.pumpAndSettle();
      await tester.tap(k('song-card-lt2'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(k('songs-export-picked'));
        await Future<void>.delayed(const Duration(milliseconds: 800));
      });
      await tester.pumpAndSettle();
      expect(File('${root.path}/looptap/exports/Song 1.humtrack').existsSync(), isTrue);
      expect(File('${root.path}/looptap/exports/Song 2.humtrack').existsSync(), isTrue);
      expect(File('${root.path}/looptap/exports/Song 3.humtrack').existsSync(), isFalse);
      expect(k('songs-select-bar'), findsNothing, reason: 'done after the backup');
      ScaffoldMessenger.of(tester.element(find.byType(SongsScreen))).removeCurrentSnackBar();
      await tester.pump();
      // delete
      await tester.longPress(k('song-card-lt1'));
      await tester.pumpAndSettle();
      await tester.tap(k('song-card-lt2'));
      await tester.pumpAndSettle();
      await tester.tap(k('songs-delete-picked'));
      await tester.pumpAndSettle();
      expect(find.text('곡 2개를 삭제할까요?'), findsOneWidget);
      expect(find.textContaining('작업물'), findsNothing);
      await tester.tap(k('songs-delete-confirm'));
      for (var i = 0; i < 200 && (store.songs.length > 1 || k('songs-select-bar').evaluate().isNotEmpty); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(store.songs.map((s) => s.title), ['Song 3']);
      await tester.runAsync(() async => store.lastDelete);
      await done(tester);
    });
  });

  group('28. nothing overflows', () {
    for (final (name, size, locale, long, insets) in const [
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('932', kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('notch', kPhone, 'ko', false, kPhoneInsets),
      ('notch 667', kPhoneSmall, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('the list (0, 3, 20 songs), the picking row and the card menu: $name', (tester) async {
        for (final count in [0, 3, 20]) {
          await show(tester, count: count, size: size, locale: locale, long: long, insets: insets);
          expect(overflows, isEmpty, reason: '$count songs');
          expect(tester.getSize(k('songs-header')).height, 44);
          await done(tester);
        }
        await show(tester, count: 3, size: size, locale: locale, long: long, insets: insets);
        await tester.tap(find.byType(PopupMenuButton<String>).first);
        await tester.pumpAndSettle();
        expect(k('card-select'), findsOneWidget);
        expect(overflows, isEmpty, reason: 'the menu');
        await tester.tap(k('card-select'));
        await tester.pumpAndSettle();
        expect(k('songs-select-bar'), findsOneWidget);
        expect(overflows, isEmpty, reason: 'the picking row');
        await done(tester);
      });
    }
  });

  group('C. the new song window', () {
    Future<void> leaveEditor(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await rig.settleIo(tester);
    }

    testWidgets('10. "new song" and the "new song" tile: three ways, three cards of one size, no focus ring; it fits', (tester) async {
      for (final size in [kPhone, kPhoneSmall]) {
        await show(tester, size: size);
        await tester.tap(k('songs-new'));
        await tester.pumpAndSettle();
        expect(k('new-song-dialog'), findsOneWidget);
        expect(find.text('새 곡을 어떻게 시작할까요?'), findsOneWidget);
        final cards = [for (final key in ['new-song-hum', 'new-song-midi', 'new-song-blank']) tester.getRect(k(key))];
        expect(cards[0].size, cards[1].size);
        expect(cards[1].size, cards[2].size);
        expect(cards[0].top, cards[2].top, reason: 'side by side');
        for (final text in ['허밍으로 시작', 'MIDI 파일로 시작', '빈 편집기로 시작']) {
          expect(find.text(text), findsOneWidget);
        }
        // no card is the marked one
        for (final key in ['new-song-hum', 'new-song-midi', 'new-song-blank']) {
          final card = tester.widget<Material>(find.ancestor(of: k(key), matching: find.byType(Material)).first);
          expect((card.shape! as RoundedRectangleBorder).side.width, 1, reason: key);
        }
        final window = tester.getRect(k('new-song-dialog'));
        expect(window.top, greaterThanOrEqualTo(0));
        expect(window.bottom, lessThanOrEqualTo(size.height));
        expect(
          tester.state<ScrollableState>(find.ancestor(of: k('new-song-dialog'), matching: find.byType(Scrollable)).first).position.maxScrollExtent,
          0,
          reason: 'no scrolling',
        );
        expect(overflows, isEmpty);
        await tester.tap(k('new-song-close'));
        await tester.pumpAndSettle();
        expect(k('new-song-dialog'), findsNothing);
        expect(find.byType(EditScreen), findsNothing);
        await done(tester);
      }
      // the tile at the end of the grid opens the same window
      await show(tester, count: 2);
      await tester.tap(find.text('새 곡 만들기'));
      await tester.pumpAndSettle();
      expect(k('new-song-dialog'), findsOneWidget);
      expect(find.byType(SimpleDialog), findsNothing, reason: 'the old chooser of two lines is gone');
      expect(find.text('직접 편집하기'), findsNothing);
      await done(tester);
    });

    testWidgets('11. a free account at its four songs: the subscription window first', (tester) async {
      await show(tester, count: 4, pro: false);
      await tester.tap(k('songs-new'));
      await tester.pumpAndSettle();
      expect(k('restore-purchases'), findsOneWidget, reason: 'the subscription window');
      expect(k('new-song-dialog'), findsNothing);
      await done(tester);
    });

    testWidgets('12. the "first song" card goes straight to humming; "new song" shows the three ways to a first-time user too', (tester) async {
      await show(tester, count: 0);
      await tester.tap(k('songs-new'));
      await tester.pumpAndSettle();
      expect(k('new-song-dialog'), findsOneWidget);
      await tester.tap(k('new-song-close'));
      await tester.pumpAndSettle();
      await tester.tap(k('first-song-start'));
      await tester.pumpAndSettle();
      expect(k('new-song-dialog'), findsNothing, reason: 'no window');
      expect(find.byType(EditScreen), findsOneWidget);
      await leaveEditor(tester);
    });

    testWidgets('13. "an empty editor": a song with no tracks, the track cards', (tester) async {
      await show(tester, count: 1);
      await tester.tap(k('songs-new'));
      await tester.pumpAndSettle();
      await tester.tap(k('new-song-blank'));
      await tester.pumpAndSettle();
      expect(find.byType(EditScreen), findsOneWidget);
      expect(k('phone-no-tracks'), findsOneWidget);
      expect(k('phone-top-bar'), findsOneWidget);
      expect(find.byType(GuidedHumPanel), findsNothing);
      expect(overflows, isEmpty);
      await leaveEditor(tester);
    });
  });

  group('F. a MIDI file as a new song', () {
    List<SmfEvent> everyBar(int channel, int pitch, int bars) => [
      for (var b = 0; b < bars; b++) ...smfNote(channel, pitch, b * kSmfBar, kSmfStep * 2),
    ];

    testWidgets('24, 26. the file picked: its song opens in the arrange view and says what it opened; no MIDI button in the row', (tester) async {
      await show(tester, count: 1);
      expect(k('songs-import-midi'), findsNothing);
      SongsScreen.debugMidiPicker =
          () async => (
            name: 'my tune.mid',
            bytes: smfSong(bpm: 96, parts: [everyBar(0, 72, 12), everyBar(1, 40, 12), everyBar(9, 36, 12)]),
          );
      await tester.tap(k('songs-new'));
      await tester.pumpAndSettle();
      await tester.tap(k('new-song-midi'));
      await tester.pump();
      for (var i = 0; i < 40 && find.byType(EditScreen).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(EditScreen), findsOneWidget);
      expect(find.byType(Arrangement), findsOneWidget, reason: 'the arrange view');
      expect(find.textContaining('my tune.mid'), findsOneWidget);
      expect(find.textContaining('트랙 3개'), findsOneWidget);
      expect(find.textContaining('12마디'), findsOneWidget);
      expect(overflows, isEmpty);
      // the note goes by itself
      await tester.pump(const Duration(seconds: 6));
      expect(find.textContaining('my tune.mid'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await rig.settleIo(tester);
    });

    testWidgets('25. a file that cannot be opened (not 4/4): the same window as the desktop, with the reason; no song', (tester) async {
      final store = await show(tester, count: 1);
      SongsScreen.debugMidiPicker = () async => (name: 'waltz.mid', bytes: smfSong(beats: 3, parts: [everyBar(0, 72, 4)]));
      await tester.tap(k('songs-new'));
      await tester.pumpAndSettle();
      await tester.tap(k('new-song-midi'));
      await tester.pump();
      for (var i = 0; i < 40 && find.text('이 MIDI 파일을 읽지 못했어요').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('이 MIDI 파일을 읽지 못했어요'), findsOneWidget);
      expect(find.text('4/4 박자가 아닌 파일은 아직 열 수 없어요'), findsOneWidget);
      expect(find.byType(EditScreen), findsNothing);
      expect(store.songs, hasLength(1));
      expect(overflows, isEmpty);
      await done(tester);
    });
  });
}
