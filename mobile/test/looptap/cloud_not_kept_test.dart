// ui-026 D (docs/specs/ui/ui-026-phone-account-cloud.md, PWO-07; the
// desktop and the phone): what the song list shows of a song whose cloud
// copy was deleted (a grey "not kept" mark, "upload to cloud" on its menu),
// and the question when a song that has a cloud copy is deleted (both,
// this device only, not at all). The rules behind the mark:
// cloud_auto_backup_test.dart.
//
// The cloud is the in-memory server of support/fake_cloud.dart; the songs
// and the links are real files in a temporary folder.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test/flutter_test.dart' as flutter_test show testWidgets;
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/app.dart' show rootMessengerKey;
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/cloud_auto_backup.dart';
import 'package:humming/looptap/state/cloud_backup.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/atoms.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/cloud_backup_actions.dart';
import 'package:provider/provider.dart';

import '../support/fake_cloud.dart';
import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone;

class _Store extends LoopStore {
  bool signedIn = true;
  @override
  bool get loaded => true;
  @override
  bool get proActive => true;
  @override
  bool get isSignedIn => signedIn;
  @override
  Future<void> loadProducts() async {}
}

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  late Directory root;
  late FakeCloud cloud;
  late CloudBackupApi api;
  late _Store store;
  final auto = CloudAutoBackup.instance;

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_not_kept_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    await LoopStorage.load();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => root.path,
    );
    cloud = FakeCloud();
    api = fakeCloudApi(cloud);
    store = _Store();
    CloudAutoBackup.debugBuilt = true;
    LoopPrefs.instance.cloudAutoBackup.value = true;
    debugCloudApi = () => store.signedIn ? api : null;
  });
  tearDown(() async {
    debugCloudApi = null;
    auto.debugReset();
    CloudAutoBackup.debugBuilt = null;
    LoopPrefs.instance.cloudAutoBackup.value = false;
    SongsScreen.debugDesktopOverride = null;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  /// Let real file and "network" work finish, pumping frames, until [done].
  Future<void> settle(WidgetTester tester, bool Function() done) async {
    final clock = Stopwatch()..start();
    while (!done() && clock.elapsed < const Duration(seconds: 30)) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (!done()) fail('settle: the awaited state never came');
  }

  // every test drains its file work, also when it fails
  void testWidgets(String description, Future<void> Function(WidgetTester) body) =>
      flutter_test.testWidgets(description, (tester) async {
        try {
          await body(tester);
        } finally {
          await settle(tester, () => !LoopStorage.saving && !CloudLinks.busy);
        }
      });

  /// The song list with three songs; [uploaded] have a cloud copy.
  Future<void> list(WidgetTester tester, {required bool desktop, List<String> uploaded = const []}) async {
    SongsScreen.debugDesktopOverride = desktop;
    EditScreen.debugDesktopOverride = desktop;
    await tester.runAsync(() async {
      for (final (id, title) in const [('lt1', 'First'), ('lt2', 'Second'), ('lt3', 'Third')]) {
        final song = Song(id: id, title: title);
        await store.upsert(song);
        if (uploaded.contains(id)) {
          await backupSong(api, store.songs.firstWhere((s) => s.id == id), includeAudio: false);
        }
      }
    });
    await tester.binding.setSurfaceSize(desktop ? const Size(1264, 681) : kPhone);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(store.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          scaffoldMessengerKey: rootMessengerKey,
          locale: const Locale('ko'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const SongsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> openMenu(WidgetTester tester, String id) async {
    await tester.tap(
      find.descendant(
        of: find.ancestor(of: k('song-card-$id'), matching: find.byType(Stack)).first,
        matching: find.byTooltip('더 보기'),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// "Delete" on the open menu, then wait for the question (it reads the
  /// links file first).
  Future<void> pressDelete(WidgetTester tester) async {
    await tester.tap(find.text('삭제').last);
    await tester.pump();
    await settle(tester, () => find.byType(AlertDialog).evaluate().isNotEmpty);
  }

  for (final desktop in [true, false]) {
    final where = desktop ? 'desktop' : 'phone';

    testWidgets('15, 17 ($where). a song that is not kept in the cloud: a grey mark, and "upload to cloud" on its menu only', (tester) async {
      await list(tester, desktop: desktop);
      auto.debugShow(states: {'lt1': CloudAutoState.done, 'lt2': CloudAutoState.notKept});
      await tester.pump();
      final mark = tester.widget<Ms>(find.descendant(of: k('song-cloud-lt2-notKept'), matching: find.byType(Ms)));
      expect(mark.icon, LtIcons.cloudOff);
      expect(mark.color, LT.t3);
      expect(tester.widget<Tooltip>(k('song-cloud-lt2')).message, '클라우드에 올리지 않아요');
      // (the account window's status does not count it)
      expect(auto.counts, (total: 1, done: 1, working: 0, failed: 0, elsewhere: 0));

      // songs go up by themselves: no "back up to cloud" on a kept song
      await openMenu(tester, 'lt1');
      expect(k('card-cloud'), findsNothing);
      expect(k('card-cloud-keep'), findsNothing);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      // the song that is not kept: "upload to cloud"
      await openMenu(tester, 'lt2');
      expect(k('card-cloud'), findsNothing);
      expect(find.descendant(of: k('card-cloud-keep'), matching: find.text('클라우드에 올리기')), findsOneWidget);
      await tester.tap(k('card-cloud-keep'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('18 ($where). deleting a song that has a cloud copy asks about the copy: not at all, this device only, both', (tester) async {
      await list(tester, desktop: desktop, uploaded: ['lt1', 'lt2']);
      expect(cloud.rows.keys.toSet(), {'lt1', 'lt2'});

      await openMenu(tester, 'lt1');
      await pressDelete(tester);
      expect(k('songs-delete-cloud'), findsOneWidget);
      expect(find.textContaining('클라우드에 올려 둔 것도 지울까요?'), findsOneWidget);
      expect(find.text('둘 다 지우기'), findsOneWidget);
      expect(find.text('이 기기에서만 지우기'), findsOneWidget);
      // not at all
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(store.songs.map((s) => s.id).toSet(), {'lt1', 'lt2', 'lt3'});
      expect(cloud.rows.keys.toSet(), {'lt1', 'lt2'});

      // this device only: the copy stays
      await openMenu(tester, 'lt1');
      await pressDelete(tester);
      await tester.tap(k('songs-delete-device-only'));
      await settle(tester, () => store.songs.length == 2);
      expect(store.songs.map((s) => s.id).toSet(), {'lt2', 'lt3'});
      expect(cloud.rows.keys.toSet(), {'lt1', 'lt2'});

      // both
      await openMenu(tester, 'lt2');
      await pressDelete(tester);
      await tester.tap(k('songs-delete-both'));
      await settle(tester, () => store.songs.length == 1 && cloud.rows.length == 1);
      expect(store.songs.single.id, 'lt3');
      expect(cloud.rows.keys, ['lt1']);
      expect(find.byType(SnackBar), findsNothing);
      // (the link writes the screen started must be through before the file
      // is read outside the test's clock: the queue is one for both)
      await settle(tester, () => !LoopStorage.saving && !CloudLinks.busy);
      await tester.runAsync(() async {
        expect(await CloudNotKept.load(api.owner), isEmpty, reason: 'a song that is gone is not marked');
      });
    });
  }

  testWidgets('ui-026 B. a song that waits for Wi-Fi (the phone): a Wi-Fi mark that says so', (tester) async {
    await list(tester, desktop: false);
    auto.debugShow(states: {'lt1': CloudAutoState.waitingWifi});
    await tester.pump();
    final mark = tester.widget<Ms>(find.descendant(of: k('song-cloud-lt1-waitingWifi'), matching: find.byType(Ms)));
    expect(mark.icon, LtIcons.wifi);
    expect(tester.widget<Tooltip>(k('song-cloud-lt1')).message, 'Wi-Fi를 기다려요');
  });

  testWidgets('18. a song without a cloud copy, or nobody signed in: the confirmation there was', (tester) async {
    await list(tester, desktop: true, uploaded: ['lt1']);
    await openMenu(tester, 'lt3');
    await pressDelete(tester);
    expect(k('songs-delete-cloud'), findsNothing);
    expect(find.text('둘 다 지우기'), findsNothing);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();

    store.signedIn = false;
    await openMenu(tester, 'lt1');
    await pressDelete(tester);
    expect(k('songs-delete-cloud'), findsNothing);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(store.songs, hasLength(3));
  });

  testWidgets('18. several songs picked on the phone: asked once; "both" deletes the songs and the one copy', (tester) async {
    await list(tester, desktop: false, uploaded: ['lt2']);
    await tester.longPress(k('song-card-lt1'));
    await tester.pumpAndSettle();
    await tester.tap(k('song-card-lt2'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: k('songs-select-bar'), matching: find.text('삭제')));
    await tester.pump();
    await settle(tester, () => find.byType(AlertDialog).evaluate().isNotEmpty);
    expect(k('songs-delete-cloud'), findsOneWidget);
    await tester.tap(k('songs-delete-both'));
    await settle(tester, () => store.songs.length == 1 && cloud.rows.isEmpty);
    expect(store.songs.single.id, 'lt3');
    expect(k('songs-select-bar'), findsNothing);
  });

  testWidgets('18. "both" when the cloud cannot be reached: the song is deleted and a line says the copy is still there', (tester) async {
    await list(tester, desktop: true, uploaded: ['lt1']);
    cloud.featureOn = false;
    await openMenu(tester, 'lt1');
    await pressDelete(tester);
    await tester.tap(k('songs-delete-both'));
    await settle(tester, () => find.byType(SnackBar).evaluate().isNotEmpty);
    expect(store.songs.map((s) => s.id).toSet(), {'lt2', 'lt3'});
    expect(find.textContaining('클라우드에 올려 둔 것은 지우지 못했어요'), findsOneWidget);
    expect(cloud.rows.keys, ['lt1']);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
