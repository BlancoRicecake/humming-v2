// ui-026 C (docs/specs/ui/ui-026-phone-account-cloud.md, PWO-07): the
// phone's "get songs from the cloud" window. The account's cloud copies in
// two columns: "Get" on the songs this device does not have, "On this
// device" on the ones it has; a copy always comes as a NEW song; a copy can
// be deleted from the cloud.
//
// The cloud is the in-memory server of test/support/fake_cloud.dart; the
// files (songs, links) are real, in a temporary folder. The numbers in the
// test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test/flutter_test.dart' as flutter_test show testWidgets;
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/state/cloud_auto_backup.dart';
import 'package:humming/looptap/state/cloud_backup.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/account_sheet.dart';
import 'package:humming/looptap/widgets/sheets/phone_cloud_songs_sheet.dart';

import '../support/fake_cloud.dart';
import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneInsets, kPhoneSmall;
import '../support/phone_sheets.dart';

class _Store extends LoopStore {
  bool pro = true;
  @override
  bool get isSignedIn => true;
  @override
  Map<String, String>? get user => const {'name': 'Heo', 'email': 'me@example.com', 'provider': 'Google'};
  @override
  bool get proActive => pro;
  @override
  bool get loaded => true;
  @override
  Future<void> loadProducts() async {}
}

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  late Directory root;
  late FakeCloud cloud;
  late CloudBackupApi api;
  late _Store store;
  final overflows = <String>[];

  Song song(String id, String title, {bool take = false}) => Song(
    id: id,
    title: title,
    sections: [
      Section(id: 'A', name: 'A', bars: 1)
        ..tracks['vocal'] = TrackData(clips: [if (take) VocalClip(path: 't.wav')]),
    ],
  );

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_phone_cloud_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    await LoopStorage.load();
    await Directory('${root.path}/looptap/vocals').create(recursive: true);
    File('${root.path}/looptap/vocals/t.wav')
        .writeAsBytesSync(encodeWavMono16(Float32List.fromList(List.filled(200, .2)), 44100));
    LayoutMode.debugDesktopOverride = false;
    CloudAutoBackup.debugBuilt = true;
    cloud = FakeCloud();
    api = fakeCloudApi(cloud);
    store = _Store();
    overflows.clear();
  });
  tearDown(() async {
    LayoutMode.debugDesktopOverride = null;
    CloudAutoBackup.debugBuilt = null;
    AccountHost.reset();
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  /// Let real IO finish, pumping frames, until [done].
  Future<void> settle(WidgetTester tester, bool Function() done) async {
    final clock = Stopwatch()..start();
    while (!done() && clock.elapsed < const Duration(seconds: 30)) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (!done()) fail('settle: the awaited state never came');
  }

  Future<void> drain(WidgetTester tester) => settle(tester, () => !LoopStorage.saving && !CloudLinks.busy);

  // every test drains its file work, also when it fails
  void testWidgets(String description, Future<void> Function(WidgetTester) body) =>
      flutter_test.testWidgets(description, (tester) async {
        try {
          await body(tester);
        } finally {
          await drain(tester);
        }
      });

  Future<void> show(
    WidgetTester tester, {
    CloudBackupApi? of,
    bool signedOut = false,
    Size size = kPhone,
    EdgeInsets insets = EdgeInsets.zero,
    String locale = 'ko',
    bool long = false,
  }) async {
    collectOverflows(overflows);
    // (not openPhoneSheet's pumpAndSettle: the window's spinner never settles)
    final host = await pumpPhoneHost(tester, store: store, size: size, insets: insets, locale: locale, long: long);
    if (signedOut) {
      showPhoneCloudSongs(host);
    } else {
      showPhoneCloudSongs(host, api: of ?? api);
    }
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  bool has(String key) => k(key).evaluate().isNotEmpty;

  testWidgets('10. the list: the name, the day, the size, the recordings; "get" on a song not here, "on this device" on one that is', (tester) async {
    // one song of this device was uploaded from here; the other only lives
    // in the cloud (uploaded from another device)
    final mine = song('lt1', '여름밤', take: true);
    await tester.runAsync(() async {
      await store.upsert(mine);
      await backupSong(api, mine, includeAudio: true);
      await backupSong(fakeCloudApi(cloud), song('lt9', '출근길 허밍'), includeAudio: false);
      // (the second upload linked lt9 on "this device" too: forget it, as
      // a device that never had the song)
      await CloudLinks.put(api.owner, 'lt9', null);
    });
    await show(tester);
    await settle(tester, () => has('cloud-copy-lt1'));
    expect(tester.widget<Text>(k('phone-sheet-title')).data, '클라우드에서 곡 받기');
    expect(tester.widget<Text>(k('phone-sheet-sub')).data, startsWith('올려 둔 곡 2개'));
    expect(find.text('여름밤'), findsOneWidget);
    expect(find.text('출근길 허밍'), findsOneWidget);
    expect(tester.widget<Text>(k('cloud-meta-lt1')).data, contains('녹음 1개'));
    expect(tester.widget<Text>(k('cloud-meta-lt1')).data, contains('MB'));
    expect(tester.widget<Text>(k('cloud-meta-lt9')).data, isNot(contains('녹음')));
    expect(k('cloud-here-lt1'), findsOneWidget);
    expect(k('cloud-get-lt1'), findsNothing);
    expect(k('cloud-get-lt9'), findsOneWidget);
    expect(k('cloud-here-lt9'), findsNothing);
    expect(find.text('이 기기에 있어요'), findsOneWidget);
    expect(find.text('받기'), findsOneWidget);
    // two columns, side by side
    final a = tester.getRect(k('cloud-copy-lt1')), b = tester.getRect(k('cloud-copy-lt9'));
    expect(a.top, b.top);
    expect((a.width - b.width).abs(), lessThan(1));
    for (final key in ['cloud-get-lt9', 'cloud-here-lt1', 'cloud-delete-lt1']) {
      expect(tester.getSize(k(key)).height, greaterThanOrEqualTo(44), reason: key);
    }
    // no explaining line at the bottom
    expect(find.textContaining('받은 곡은'), findsNothing);
    expect(overflows, isEmpty);
  });

  testWidgets('11, 12. "get" makes a new song and the row turns to "on this device"; getting it again asks first and never overwrites', (tester) async {
    await tester.runAsync(() async {
      await backupSong(api, song('lt9', '출근길 허밍'), includeAudio: false);
      await CloudLinks.put(api.owner, 'lt9', null);
    });
    await show(tester);
    await settle(tester, () => has('cloud-get-lt9'));
    await tester.tap(k('cloud-get-lt9'));
    await settle(tester, () => has('cloud-here-lt9'));
    expect(store.songs.map((s) => s.title), ['출근길 허밍']);
    expect(tester.widget<Text>(k('cloud-status')).data, contains('출근길 허밍'));
    expect(k('cloud-get-lt9'), findsNothing);
    final first = store.songs.single.id;

    await tester.tap(k('cloud-here-lt9'));
    await tester.pumpAndSettle();
    expect(k('cloud-again-confirm'), findsOneWidget);
    expect(find.text('한 번 더 받을까요? 새 곡으로 하나 더 생겨요.'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(store.songs, hasLength(1));
    await tester.tap(k('cloud-here-lt9'));
    await tester.pumpAndSettle();
    await tester.tap(k('cloud-again-yes'));
    await settle(tester, () => store.songs.length == 2);
    expect(store.songs.map((s) => s.id).toSet(), hasLength(2), reason: 'one more song, the first untouched');
    expect(store.songs.any((s) => s.id == first), isTrue);
    expect(cloud.rows.keys, ['lt9'], reason: 'getting uploads nothing');
  });

  testWidgets('13. the bin asks first; deleting takes the row away and leaves the song on this device', (tester) async {
    final mine = song('lt1', '여름밤');
    await tester.runAsync(() async {
      await store.upsert(mine);
      await backupSong(api, mine, includeAudio: false);
    });
    await show(tester);
    await settle(tester, () => has('cloud-delete-lt1'));
    await tester.tap(k('cloud-delete-lt1'));
    await tester.pumpAndSettle();
    expect(k('cloud-delete-confirm'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(cloud.rows, isNotEmpty);
    await tester.tap(k('cloud-delete-lt1'));
    await tester.pumpAndSettle();
    await tester.tap(k('cloud-delete-yes'));
    await settle(tester, () => cloud.rows.isEmpty && has('cloud-empty'));
    expect(k('cloud-copy-lt1'), findsNothing);
    expect(store.songs.single.title, '여름밤');
  });

  testWidgets('14. loading, a failed load with "try again", nothing there, nobody signed in; the arrow goes back', (tester) async {
    cloud.failUsage = true;
    await show(tester);
    expect(has('cloud-loading') || has('cloud-failed'), isTrue);
    await settle(tester, () => has('cloud-failed'));
    expect(k('cloud-retry'), findsOneWidget);
    cloud.failUsage = false;
    await tester.tap(k('cloud-retry'));
    await settle(tester, () => has('cloud-empty'));
    expect(tester.widget<Text>(k('phone-sheet-sub')).data, startsWith('올려 둔 곡 0개'));
    expect(tester.getSize(k('phone-sheet-back')).width, greaterThanOrEqualTo(44));
    await tester.tap(k('phone-sheet-back'));
    await tester.pumpAndSettle();
    expect(k('cloud-songs'), findsNothing);

    await show(tester, signedOut: true);
    expect(k('cloud-signed-out'), findsOneWidget);
    expect(cloud.requests.where((r) => r.path == '/projects' && r.method == 'GET'), hasLength(1), reason: 'signed out asks nothing');
  });

  testWidgets('without Pro: a line says uploads are locked; getting and deleting still work', (tester) async {
    await tester.runAsync(() async {
      await backupSong(api, song('lt9', '출근길 허밍'), includeAudio: false);
      await CloudLinks.put(api.owner, 'lt9', null);
    });
    store.pro = false;
    cloud.pro = false;
    await show(tester);
    await settle(tester, () => has('cloud-get-lt9'));
    expect(k('cloud-pro-note'), findsOneWidget);
    await tester.tap(k('cloud-get-lt9'));
    await settle(tester, () => store.songs.length == 1);
    expect(overflows, isEmpty);
  });

  testWidgets('the account window\'s row opens it, and the count is asked again afterwards', (tester) async {
    var counts = 0;
    AccountHost.cloudCount = () async {
      counts++;
      return 2;
    };
    var opened = 0;
    AccountHost.openCloudSongs = (context) async => opened++;
    await openPhoneSheet(tester, store: store, open: (context) => showAccountSheet(context));
    expect(counts, 1);
    await tester.tap(k('account-cloud-songs'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(counts, 2);
  });

  for (final (name, size, insets, locale, long) in const [
    ('notch', kPhone, kPhoneInsets, 'ko', false),
    ('667 en', kPhoneSmall, kPhoneInsets, 'en', false),
    ('667 long', kPhoneSmall, kPhoneInsets, 'ko', true),
  ]) {
    testWidgets('nothing overflows with five songs, long names and a status line: $name', (tester) async {
      await tester.runAsync(() async {
        for (var i = 0; i < 5; i++) {
          final s = song('lt$i', i == 0 ? '아주 아주 아주 아주 아주 아주 긴 제목의 곡 입니다' : '곡 $i', take: i.isEven);
          if (i < 2) await store.upsert(s);
          await backupSong(api, s, includeAudio: true);
          if (i >= 2) await CloudLinks.put(api.owner, 'lt$i', null);
        }
      });
      await show(tester, size: size, insets: insets, locale: locale, long: long);
      await settle(tester, () => has('cloud-copy-lt4'));
      await tester.ensureVisible(k('cloud-get-lt4'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(k('cloud-get-lt4'));
      await settle(tester, () => has('cloud-here-lt4'));
      expect(k('cloud-status'), findsOneWidget);
      expect(overflows, isEmpty);
    });
  }
}
