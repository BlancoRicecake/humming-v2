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
import 'package:provider/provider.dart';

import '../support/long_l10n.dart';
import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneSmall, kPhoneLarge, kPhoneInsets;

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
    final rects = [
      for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('song-card-')).evaluate())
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
}
