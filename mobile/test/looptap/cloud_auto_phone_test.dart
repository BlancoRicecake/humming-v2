// ui-026 B (docs/specs/ui/ui-026-phone-account-cloud.md, PWO-07): the
// automatic cloud backup on phones. Only in a build with the phone switch
// (HUMTRACK_CLOUD_AUTO_PHONE); on Wi-Fi only unless the user says otherwise;
// an upload cut off by the app going to the background waits and starts
// over. Against the in-memory cloud of support/fake_cloud.dart on real
// files; the connection and the app's lifecycle are stand-ins.
//
// The numbers in the test names are the spec's acceptance tests. The rules
// shared with the desktop: cloud_auto_backup_test.dart.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/network_kind.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/state/cloud_auto_backup.dart';
import 'package:humming/looptap/state/cloud_backup.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';

import '../support/fake_cloud.dart';

class _Store extends LoopStore {
  bool pro = true, signedIn = true;
  @override
  bool get proActive => pro;
  @override
  bool get isSignedIn => signedIn;
  void change(void Function(_Store s) f) {
    f(this);
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late FakeCloud cloud;
  late _Store store;
  late NetworkKind network;
  late int asked;
  final auto = CloudAutoBackup.instance;
  const me = 'user-a';

  CloudBackupApi? api() => store.signedIn ? fakeCloudApi(cloud, owner: me, signedIn: () => store.signedIn ? me : null) : null;

  Song song(String id, {String title = '곡'}) => Song(
    id: id,
    title: title,
    bpm: 100,
    bars: 1,
    sections: [
      Section(id: 'A', name: 'A', bars: 1)
        ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4, velocity: 96)]),
    ],
  );

  Future<void> until(bool Function() done, {int ms = 4000, String what = ''}) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (!done()) {
      if (DateTime.now().isAfter(end)) fail('timed out: $what');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  /// Long enough for a scheduled upload to have started if one was due.
  Future<void> idle() => Future<void>.delayed(const Duration(milliseconds: 200));

  void attach() => auto.attach(store, api: api);

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    root = await Directory.systemTemp.createTemp('humtrack_cloud_phone_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    await LoopStorage.load();
    cloud = FakeCloud();
    store = _Store();
    network = NetworkKind.wifi;
    asked = 0;
    debugNetworkKind = () async {
      asked++;
      return network;
    };
    LoopPrefs.instance.cloudAutoBackup.value = true;
    LoopPrefs.instance.cloudWifiOnly.value = true;
    CloudAutoBackup.debugBuilt = true;
    CloudAutoBackup.debugPhoneAuto = true;
    CloudAutoBackup.quiet = const Duration(milliseconds: 40);
    CloudAutoBackup.wifiRecheck = const Duration(milliseconds: 80);
  });
  tearDown(() async {
    auto.debugReset();
    // an upload that was on its way finishes writing before the folder goes
    await Future<void>.delayed(const Duration(milliseconds: 200));
    debugNetworkKind = null;
    CloudAutoBackup.debugBuilt = null;
    CloudAutoBackup.debugPhoneAuto = null;
    CloudAutoBackup.quiet = const Duration(seconds: 30);
    CloudAutoBackup.wifiRecheck = const Duration(seconds: 30);
    LoopPrefs.instance.cloudAutoBackup.value = false;
    LoopPrefs.instance.cloudWifiOnly.value = true;
    debugDefaultTargetPlatformOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  test('21. a phone with the build switch, on Wi-Fi: a saved song goes up by itself; switched off, nothing does', () async {
    attach();
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    expect(auto.offered, isTrue);
    expect(cloud.rows.keys, ['lt1']);
    expect(asked, greaterThan(0), reason: 'the connection is looked at before an upload');

    LoopPrefs.instance.cloudAutoBackup.value = false;
    final puts = cloud.puts;
    await store.upsert(song('lt2'));
    await idle();
    expect(cloud.puts, puts);
    expect(auto.stateOf('lt2'), isNull);
  });

  test('25. a phone build without the switch: no row, no request, nothing goes up', () async {
    CloudAutoBackup.debugPhoneAuto = false;
    attach();
    await store.upsert(song('lt1'));
    await idle();
    expect(auto.offered, isFalse);
    expect(auto.teaser, isFalse);
    expect(auto.active, isFalse);
    expect(cloud.requests, isEmpty);
    expect(asked, 0);
  });

  test('22. Wi-Fi only, on mobile data: the song waits for Wi-Fi and goes up when Wi-Fi is there', () async {
    network = NetworkKind.cellular;
    attach();
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.waitingWifi, what: 'waiting for Wi-Fi');
    expect(cloud.puts, 0);
    expect(auto.waitingWifi, 1);
    expect(auto.counts, (total: 1, done: 0, working: 1, failed: 0, elsewhere: 0));
    // looked at again by itself; still mobile data
    final before = asked;
    await until(() => asked > before, what: 'asked again');
    expect(cloud.puts, 0);
    // Wi-Fi: it goes up at the next look
    network = NetworkKind.wifi;
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done on Wi-Fi');
    expect(cloud.puts, 1);
    expect(auto.waitingWifi, 0);
  });

  test('22. Wi-Fi only, and the phone would not say what it is connected through (or is not connected): nothing goes up', () async {
    for (final kind in [NetworkKind.unknown, NetworkKind.none]) {
      network = kind;
      attach();
      await store.upsert(song('lt-${kind.name}'));
      await until(() => auto.stateOf('lt-${kind.name}') == CloudAutoState.waitingWifi, what: '$kind');
      await idle();
      expect(cloud.puts, 0, reason: '$kind');
      auto.debugReset();
    }
  });

  test('23. "Wi-Fi only" turned off: it goes up on mobile data too, at once for a song that was waiting', () async {
    network = NetworkKind.cellular;
    attach();
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.waitingWifi, what: 'waiting for Wi-Fi');
    LoopPrefs.instance.cloudWifiOnly.value = false;
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done on mobile data');
    final seen = asked;
    await store.upsert(song('lt2'));
    await until(() => auto.stateOf('lt2') == CloudAutoState.done, what: 'the next one too');
    expect(asked, seen, reason: 'the connection is not asked about when it does not matter');
  });

  test('24. an upload cut off by the app going to the background waits (it has not failed) and starts over when the app is back', () async {
    attach();
    cloud.failPut = true;
    auto.debugLifecycle(AppLifecycleState.paused);
    await store.upsert(song('lt1'));
    await until(() => cloud.requests.any((r) => r.method == 'PUT'), what: 'the upload was tried');
    await idle();
    expect(auto.stateOf('lt1'), CloudAutoState.waiting, reason: 'not "failed"');
    expect(auto.errorOf('lt1'), isNull);
    expect(auto.counts.failed, 0);
    expect(cloud.rows, isEmpty);
    // back in front: from the start again
    cloud.failPut = false;
    auto.debugLifecycle(AppLifecycleState.resumed);
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done after coming back');
    expect(cloud.rows.keys, ['lt1']);
  });

  test('24. an upload that fails while the app is in front is a failure, as on the desktop', () async {
    attach();
    cloud.failPut = true;
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.failed, what: 'failed');
    expect(auto.errorOf('lt1'), isA<CloudFailed>());
  });

  test('3. a signed-in account without Pro on such a phone: nothing runs, the row is offered with a PRO mark', () async {
    store.pro = false;
    attach();
    await store.upsert(song('lt1'));
    await idle();
    expect(auto.offered, isFalse);
    expect(auto.teaser, isTrue);
    expect(cloud.requests, isEmpty);
    // signed out: not even that
    store.change((s) => s.signedIn = false);
    expect(auto.teaser, isFalse);
  });

  test('the desktop is as it was: no Wi-Fi question, no PRO row', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    // (2026-12-05: in a build with the Windows switch)
    CloudAutoBackup.debugPcAuto = true;
    addTearDown(() => CloudAutoBackup.debugPcAuto = null);
    network = NetworkKind.cellular;
    attach();
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    expect(asked, 0);
    store.change((s) => s.pro = false);
    expect(auto.teaser, isFalse);
  });
}
