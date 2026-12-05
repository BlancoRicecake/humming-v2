// biz-001 D (docs/specs/biz/biz-001-desktop-subscription.md, WO-09): what
// the automatic cloud backup shows — the mark on a song card, the "changed on
// another device" window, the account window's switch and status, and the
// song menu's "Back up to cloud" only while songs do not go up by
// themselves. The states are put on screen directly (the rules that produce
// them: cloud_auto_backup_test.dart); nothing is uploaded here.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:humming/looptap/widgets/sheets/account_sheet.dart';
import 'package:humming/looptap/widgets/song_cloud_badge.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  bool pro = true;
  @override
  bool get loaded => true;
  @override
  bool get proActive => pro;
  @override
  String? get proStatus => pro ? 'active' : null;
  @override
  bool get isSignedIn => true;
  @override
  bool get iapEnabled => false;
  @override
  Map<String, String>? get user => const {'name': 'me', 'email': 'me@example.com', 'provider': 'Google'};
  @override
  Future<void> loadProducts() async {}
  @override
  Future<bool> refreshSubscription() async => true;
}

CloudConflict _conflict() => CloudConflict(
  cloud: CloudCopy(
    projectId: 'lt2',
    title: 'From the phone',
    updatedAt: DateTime(2026, 11, 28, 9, 30),
    sizeBytes: 1200,
    key: 'k',
    sha256: 's',
    audioIncluded: true,
    takes: 0,
    rawUpdatedAt: '2026-11-28T09:30:00+00:00',
  ),
  upload: const CloudUpload(projectId: 'lt2', title: 'Second', meta: {}),
);

void main() {
  late Directory root;
  late _Store store;
  final auto = CloudAutoBackup.instance;
  final errors = <String>[];

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_cloud_auto_ui_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    await LoopStorage.load();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => root.path,
    );
    LoopPrefs.instance.cloudAutoBackup.value = true;
    CloudAutoBackup.debugBuilt = true;
    // (2026-12-05: the Windows automatic backup is behind its own build switch)
    CloudAutoBackup.debugPcAuto = true;
    store = _Store();
  });
  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    auto.debugReset();
    CloudAutoBackup.debugBuilt = null;
    CloudAutoBackup.debugPcAuto = null;
    CloudAutoBackup.debugTake = null;
    LoopPrefs.instance.cloudAutoBackup.value = true;
    SongsScreen.debugDesktopOverride = null;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  void uiTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('overflowed')) errors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        FlutterError.onError = onError;
      }
      expect(errors, isEmpty, reason: 'nothing overflows');
    });
  }

  /// The song list with three songs.
  Future<void> list(WidgetTester tester, {String locale = 'ko'}) async {
    SongsScreen.debugDesktopOverride = true;
    EditScreen.debugDesktopOverride = true;
    await tester.runAsync(() async {
      for (final (id, title) in const [('lt1', 'First'), ('lt2', 'Second'), ('lt3', 'Third')]) {
        await store.upsert(Song(id: id, title: title));
      }
    });
    tester.view.physicalSize = const Size(1264, 681);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(store.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          scaffoldMessengerKey: rootMessengerKey,
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const SongsScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  String tip(WidgetTester tester, String id) => tester.widget<Tooltip>(k('song-cloud-$id')).message!;
  Ms mark(WidgetTester tester, String id, String state) =>
      tester.widget<Ms>(find.descendant(of: k('song-cloud-$id-$state'), matching: find.byType(Ms)));

  for (final locale in const ['ko', 'en']) {
    final ko = locale == 'ko';
    uiTest('$locale: each card says where its song stands in the cloud', (tester) async {
      await list(tester, locale: locale);
      expect(find.byType(Tooltip).evaluate().where((e) => '${e.widget.key}'.contains('song-cloud')), isEmpty, reason: 'nothing before the backup runs');

      auto.debugShow(states: {'lt1': CloudAutoState.done, 'lt2': CloudAutoState.uploading, 'lt3': CloudAutoState.waiting});
      await tester.pump();
      expect(mark(tester, 'lt1', 'done').icon, LtIcons.cloudDone);
      expect(mark(tester, 'lt1', 'done').color, LT.lime);
      expect(tip(tester, 'lt1'), ko ? '클라우드에 올라가 있어요' : 'Backed up to the cloud');
      expect(mark(tester, 'lt2', 'uploading').icon, LtIcons.cloudSync);
      expect(tip(tester, 'lt2'), ko ? '클라우드에 올리는 중' : 'Uploading to the cloud');
      expect(tip(tester, 'lt3'), ko ? '곧 클라우드에 올려요' : 'Will upload to the cloud soon');
      // the mark sits left of the card's menu, inside the card
      final card = tester.getRect(k('song-card-lt1'));
      final badge = tester.getRect(k('song-cloud-lt1'));
      expect(card.contains(badge.topLeft) && card.contains(badge.bottomRight), isTrue);

      auto.debugShow(
        states: {'lt1': CloudAutoState.failed, 'lt2': CloudAutoState.changedElsewhere, 'lt3': CloudAutoState.failed},
        errors: {'lt1': const CloudFailed('http 500'), 'lt3': const CloudQuotaExceeded(10, 10)},
        conflicts: {'lt2': _conflict()},
      );
      await tester.pump();
      expect(mark(tester, 'lt1', 'failed').icon, LtIcons.cloudOff);
      expect(mark(tester, 'lt1', 'failed').color, LT.danger);
      final l = lookupL10n(Locale(locale));
      expect(tip(tester, 'lt1'), '${l.ltCloudFailed}\n${ko ? '눌러서 다시 시도해요' : 'Click to try again'}');
      expect(tip(tester, 'lt3'), startsWith(l.ltCloudQuotaExceeded), reason: 'a full cloud says so');
      expect(mark(tester, 'lt2', 'changedElsewhere').color, LT.amber);
      expect(tip(tester, 'lt2'), ko ? '다른 기기에서 바뀐 곡이 있어요' : 'This song was changed on another device');

      // "try again" on the failed one
      await tester.tap(k('song-cloud-lt1'));
      await tester.pump();
      expect(auto.stateOf('lt1'), CloudAutoState.waiting);
      expect(k('song-cloud-lt1-waiting'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 50)); // its (stand-in) upload timer
    });

    uiTest('$locale: "changed on another device" — later changes nothing; "get it as a new song" takes it', (tester) async {
      await list(tester, locale: locale);
      auto.debugShow(states: {'lt2': CloudAutoState.changedElsewhere}, conflicts: {'lt2': _conflict()});
      await tester.pump();
      await tester.tap(k('song-cloud-lt2'));
      await settle(tester);
      expect(tester.widget<Text>(k('cloud-elsewhere-title')).data, ko ? '다른 기기에서 바뀐 곡이 있어요' : 'This song was changed on another device');
      expect(
        tester.widget<Text>(k('cloud-elsewhere-body')).data,
        ko
            ? '이 PC의 곡은 그대로 두고, 다른 기기에서 바뀐 곡을 새 곡으로 받아요. 두 곡 모두 클라우드에 남아요.'
            : "This PC's song stays as it is, and the song from the other device arrives as a new song. Both stay in the cloud.",
      );
      expect(tester.widget<Text>(k('cloud-elsewhere-copy')).data, startsWith('From the phone · '));
      expect(find.descendant(of: k('cloud-elsewhere-get'), matching: find.text(ko ? '따로 받기' : 'Get it as a new song')), findsOneWidget);
      await tester.tap(k('cloud-elsewhere-later'));
      await settle(tester);
      expect(k('cloud-elsewhere'), findsNothing);
      expect(auto.stateOf('lt2'), CloudAutoState.changedElsewhere, reason: 'the mark stays');

      // it fails once (no internet), then works
      var takes = 0;
      CloudAutoBackup.debugTake = (id) async {
        takes++;
        if (takes == 1) throw const CloudFailed('offline');
        return Song(id: 'lt9', title: 'From the phone');
      };
      await tester.tap(k('song-cloud-lt2'));
      await settle(tester);
      await tester.tap(k('cloud-elsewhere-get'));
      await settle(tester);
      expect(tester.widget<Text>(k('cloud-elsewhere-error')).data, lookupL10n(Locale(locale)).ltCloudFailed);
      expect(auto.stateOf('lt2'), CloudAutoState.changedElsewhere);
      await tester.tap(k('cloud-elsewhere-get'));
      await settle(tester);
      expect(k('cloud-elsewhere'), findsNothing);
      expect(find.text(lookupL10n(Locale(locale)).ltCloudRestored('From the phone')), findsOneWidget);
      expect(auto.stateOf('lt2'), CloudAutoState.done);
      expect(takes, 2);
    });

    uiTest('$locale: the account window — the switch (on), how the songs stand, the way to the cloud list', (tester) async {
      tester.view.physicalSize = const Size(1264, 681);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(store.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<LoopStore>.value(
          value: store,
          child: MaterialApp(
            scaffoldMessengerKey: rootMessengerKey,
            locale: Locale(locale),
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(onPressed: () => showAccountSheet(context), child: const Text('open')),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      expect(k('account-sheet'), findsOneWidget);
      expect(k('account-cloud'), findsNothing, reason: 'not where the backup cannot run');

      String status() => tester.widget<Text>(k('account-cloud-status')).data!;
      auto.debugShow(states: {'lt1': CloudAutoState.done, 'lt2': CloudAutoState.done, 'lt3': CloudAutoState.done});
      await tester.pump();
      expect(find.descendant(of: k('account-cloud'), matching: find.text(ko ? '클라우드 자동 백업' : 'Automatic cloud backup')), findsOneWidget);
      expect(tester.widget<Switch>(k('account-cloud-auto')).value, isTrue);
      expect(status(), ko ? '곡 3개가 모두 올라가 있어요' : 'All 3 songs are backed up');
      expect(find.descendant(of: k('account-cloud-open'), matching: find.text(ko ? '클라우드 곡 보기' : 'See cloud songs')), findsOneWidget);

      auto.debugShow(states: {'lt1': CloudAutoState.done, 'lt2': CloudAutoState.uploading, 'lt3': CloudAutoState.waiting});
      await tester.pump();
      expect(status(), ko ? '2개 올리는 중' : 'Uploading 2');
      auto.debugShow(states: {'lt1': CloudAutoState.changedElsewhere, 'lt2': CloudAutoState.uploading});
      await tester.pump();
      expect(status(), ko ? '다른 기기에서 바뀐 곡 1개' : '1 changed on another device');
      auto.debugShow(states: {'lt1': CloudAutoState.failed, 'lt2': CloudAutoState.changedElsewhere});
      await tester.pump();
      expect(status(), ko ? '1개를 올리지 못했어요' : '1 could not be uploaded');
      auto.debugShow();
      await tester.pump();
      expect(status(), ko ? '아직 올릴 곡이 없어요' : 'No songs to back up yet');
      auto.debugShow(states: {'lt1': CloudAutoState.done});
      await tester.pump();
      expect(status(), ko ? '곡 1개가 모두 올라가 있어요' : 'Your song is backed up');

      // off: said, and remembered
      await tester.tap(k('account-cloud-auto'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(LoopPrefs.instance.cloudAutoBackup.value, isFalse);
      expect(tester.widget<Switch>(k('account-cloud-auto')).value, isFalse);
      expect(status(), ko ? '꺼져 있어요. 켜면 곡이 저절로 올라가요(녹음과 내 소리도 함께). 곡 메뉴에서 하나씩 올릴 수도 있어요.' : 'Off. On: songs go up by themselves (recordings and your own sounds too). You can also back up songs one by one from the song menu.');
      expect(auto.active, isFalse);
      await tester.tap(k('account-cloud-auto'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(LoopPrefs.instance.cloudAutoBackup.value, isTrue);
      expect(auto.active, isTrue);
    });
  }

  uiTest('the song menu\'s "Back up to cloud": only while songs do not go up by themselves', (tester) async {
    await list(tester);
    Future<bool> menuHasCloud() async {
      // (the menu sits over the card, not inside it; any card's will do)
      await tester.tap(find.byType(PopupMenuButton<String>).first);
      await settle(tester);
      final has = k('card-cloud').evaluate().isNotEmpty;
      await tester.tapAt(const Offset(5, 5));
      await settle(tester);
      return has;
    }

    expect(await menuHasCloud(), isTrue, reason: 'built, not running (the server has not been asked)');
    auto.debugShow(states: {'lt1': CloudAutoState.done});
    await tester.pump();
    expect(await menuHasCloud(), isFalse, reason: 'running');
    LoopPrefs.instance.cloudAutoBackup.value = false;
    await tester.pump();
    expect(k('song-cloud-lt1'), findsNothing, reason: 'switched off: no marks');
    expect(await menuHasCloud(), isTrue);
    CloudAutoBackup.debugBuilt = false;
    expect(await menuHasCloud(), isFalse, reason: 'a build without the cloud feature');
  });

  uiTest('while picking songs the mark is not shown', (tester) async {
    await list(tester);
    auto.debugShow(states: {'lt1': CloudAutoState.done});
    await tester.pump();
    expect(k('song-cloud-lt1'), findsOneWidget);
    expect(find.byType(SongCloudBadge), findsNWidgets(3));
  });
}
