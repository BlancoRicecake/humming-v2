// biz-001 D (docs/specs/biz/biz-001-desktop-subscription.md, WO-09): the
// automatic cloud backup's rules, against the in-memory cloud of
// support/fake_cloud.dart on real files in an isolated folder. No network.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/state/cloud_auto_backup.dart';
import 'package:humming/looptap/state/cloud_backup.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/state/project_backup.dart';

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

Uint8List _wav(int seed) => encodeWavMono16(
  Float32List.fromList([for (var i = 0; i < 300; i++) ((i * seed) % 89) / 200]),
  44100,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late FakeCloud cloud;
  late _Store store;
  late String me;
  final auto = CloudAutoBackup.instance;

  CloudBackupApi? api() => store.signedIn ? fakeCloudApi(cloud, owner: me, signedIn: () => store.signedIn ? me : null) : null;

  Song song(String id, {String title = '곡', bool vocal = false}) => Song(
    id: id,
    title: title,
    bpm: 100,
    bars: 1,
    sections: [
      Section(id: 'A', name: 'A', bars: 1)
        ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4, velocity: 96)])
        ..tracks['vocal'] = TrackData(clips: [if (vocal) VocalClip(path: 'take.wav', origPath: 'dry.wav')]),
    ],
  );

  /// Waits (real time) until [done]; fails after [ms].
  Future<void> until(bool Function() done, {int ms = 4000, String what = ''}) async {
    final end = DateTime.now().add(Duration(milliseconds: ms));
    while (!done()) {
      if (DateTime.now().isAfter(end)) fail('timed out: $what');
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  /// Long enough for a scheduled upload to have started if one was due.
  Future<void> idle() => Future<void>.delayed(const Duration(milliseconds: 150));

  void attach() => auto.attach(store, api: api);

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    root = await Directory.systemTemp.createTemp('humtrack_cloud_auto_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    await LoopStorage.load();
    await Directory('${root.path}/looptap/vocals').create(recursive: true);
    await File('${root.path}/looptap/vocals/take.wav').writeAsBytes(_wav(3));
    await File('${root.path}/looptap/vocals/dry.wav').writeAsBytes(_wav(5));
    cloud = FakeCloud();
    store = _Store();
    me = 'user-a';
    LoopPrefs.instance.cloudAutoBackup.value = true;
    CloudAutoBackup.debugBuilt = true;
    // (2026-12-05: the Windows automatic backup is behind its own build switch)
    CloudAutoBackup.debugPcAuto = true;
    CloudAutoBackup.quiet = const Duration(milliseconds: 40);
    CloudAutoBackup.retryAfter = const Duration(minutes: 5);
  });
  tearDown(() async {
    auto.debugReset();
    // an upload that was on its way finishes writing before the folder goes
    await Future<void>.delayed(const Duration(milliseconds: 200));
    CloudAutoBackup.debugBuilt = null;
    CloudAutoBackup.debugPcAuto = null;
    CloudAutoBackup.quiet = const Duration(seconds: 30);
    CloudAutoBackup.retryAfter = const Duration(minutes: 5);
    LoopPrefs.instance.cloudAutoBackup.value = true;
    debugDefaultTargetPlatformOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  // 2026-12-05: the privacy policy in force from 2026-12-07 says a song is
  // "not synchronised by itself". The first Windows release is built without
  // the switch: backing up by hand and getting songs stay.
  test('a Windows build without HUMTRACK_CLOUD_AUTO_PC: no switch is offered and nothing goes up by itself', () async {
    CloudAutoBackup.debugPcAuto = false;
    attach();
    expect(auto.offered, isFalse);
    await store.upsert(song('lt1', vocal: true));
    await Future<void>.delayed(CloudAutoBackup.quiet * 4);
    await idle();
    expect(cloud.puts, 0);
    expect(auto.counts.total, 0);
  });

  test('a saved song goes up by itself, recordings included, and is not uploaded twice', () async {
    attach();
    await store.upsert(song('lt1', vocal: true));
    await until(() => auto.stateOf('lt1') == CloudAutoState.waiting, what: 'waiting');
    expect(cloud.puts, 0, reason: 'not before it stayed unchanged for a while');
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    expect(cloud.puts, 1);
    final row = cloud.rows['lt1']!;
    expect(row['title'], '곡');
    expect(row['meta']['audioIncluded'], isTrue);
    expect(row['meta']['takes'], 2);
    final link = (await CloudLinks.load(me))['lt1']!;
    expect(link.songAt, store.songs.single.updatedAt!.millisecondsSinceEpoch);
    expect(auto.counts, (total: 1, done: 1, working: 0, failed: 0, elsewhere: 0));

    // nothing new: nothing more goes up, also after a restart of the program
    await auto.refresh(force: true);
    await idle();
    auto.debugReset();
    attach();
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done after restart');
    await idle();
    expect(cloud.puts, 1);
  });

  test('saving again while it waits starts the wait again: one upload, of the last version', () async {
    CloudAutoBackup.quiet = const Duration(milliseconds: 250);
    attach();
    await store.upsert(song('lt1', title: '첫 판'));
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await store.upsert(song('lt1', title: '둘째 판'));
    await Future<void>.delayed(const Duration(milliseconds: 180));
    expect(cloud.puts, 0, reason: '250 ms after the second save, not after the first');
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    expect(cloud.puts, 1);
    expect(cloud.rows['lt1']!['title'], '둘째 판');

    // a later change goes up as the next version of the same cloud copy
    await store.upsert(song('lt1', title: '셋째 판'));
    await until(() => cloud.rows['lt1']!['title'] == '셋째 판', what: 'third version');
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done again');
    expect(cloud.puts, 2);
    expect(cloud.rows, hasLength(1));
  });

  test('turned on with songs already here: all of them go up, one at a time', () async {
    for (final id in ['lt1', 'lt2', 'lt3']) {
      await store.upsert(song(id, title: id));
    }
    var inFlight = 0, most = 0;
    cloud.onPut = () {
      inFlight++;
      most = inFlight > most ? inFlight : most;
      Future<void>.delayed(const Duration(milliseconds: 1), () => inFlight--);
    };
    attach();
    await until(() => auto.counts.done == 3, what: 'three done');
    expect(cloud.rows.keys.toSet(), {'lt1', 'lt2', 'lt3'});
    expect(cloud.puts, 3);
    expect(most, 1);
  });

  test('a song changed while it went up stays "waiting" and its newer version follows', () async {
    attach();
    await store.upsert(song('lt1', title: '올리는 판'));
    var changed = false;
    cloud.onPut = () {
      if (changed) return;
      changed = true;
      store.upsert(song('lt1', title: '그 사이 고친 판'));
    };
    await until(() => cloud.rows['lt1']?['title'] == '그 사이 고친 판', what: 'the newer version');
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    expect(cloud.puts, 2);
    final link = (await CloudLinks.load(me))['lt1']!;
    expect(link.songAt, store.songs.single.updatedAt!.millisecondsSinceEpoch);
  });

  group('nothing happens', () {
    Future<void> expectNothing() async {
      attach();
      await store.upsert(song('lt1'));
      await idle();
      expect(auto.active, isFalse);
      expect(auto.stateOf('lt1'), isNull);
      expect(cloud.puts, 0);
    }

    test('on a free account', () async {
      store.pro = false;
      await expectNothing();
      expect(auto.offered, isFalse);
      expect(cloud.requests, isEmpty, reason: 'the server is not even asked');
    });
    test('signed out', () async {
      store.signedIn = false;
      await expectNothing();
      expect(cloud.requests, isEmpty);
    });
    test('in a build without the cloud feature', () async {
      CloudAutoBackup.debugBuilt = false;
      await expectNothing();
      expect(cloud.requests, isEmpty);
    });
    test('off Windows', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await expectNothing();
      expect(cloud.requests, isEmpty);
    });
    test('when the server has no cloud feature (no switch either)', () async {
      cloud.featureOn = false;
      await expectNothing();
      expect(auto.offered, isFalse);
    });
    test('with the switch off (the switch itself stays); turning it on uploads', () async {
      LoopPrefs.instance.cloudAutoBackup.value = false;
      await expectNothing();
      expect(auto.offered, isTrue);
      LoopPrefs.instance.cloudAutoBackup.value = true;
      await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done after switching on');
      expect(cloud.puts, 1);
      // and off again: the marks go, the cloud copy stays
      LoopPrefs.instance.cloudAutoBackup.value = false;
      await until(() => auto.stateOf('lt1') == null, what: 'marks gone');
      expect(cloud.rows, hasLength(1));
    });
  });

  test('losing Pro or signing out stops it; the marks go', () async {
    attach();
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    store.change((s) => s.pro = false);
    await until(() => !auto.active, what: 'inactive');
    expect(auto.stateOf('lt1'), isNull);
    await store.upsert(song('lt1', title: '무료일 때 고침'));
    await idle();
    expect(cloud.puts, 1);
    // Pro again: what changed meanwhile goes up
    store.change((s) => s.pro = true);
    await until(() => cloud.rows['lt1']!['title'] == '무료일 때 고침', what: 'caught up');
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done again');
  });

  test('a failed upload says why and "try again" uploads; the cloud copy is untouched meanwhile', () async {
    attach();
    await store.upsert(song('lt1', title: '첫 판'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    cloud.failPut = true;
    await store.upsert(song('lt1', title: '둘째 판'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.failed, what: 'failed');
    expect(auto.errorOf('lt1'), isA<CloudFailed>());
    expect(cloud.rows['lt1']!['title'], '첫 판');
    expect(auto.counts.failed, 1);
    cloud.failPut = false;
    auto.retry('lt1');
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done after retry');
    expect(cloud.rows['lt1']!['title'], '둘째 판');
    expect(auto.errorOf('lt1'), isNull);
  });

  test('a connection failure is tried once more by itself after a while', () async {
    CloudAutoBackup.retryAfter = const Duration(milliseconds: 200);
    attach();
    cloud.failPut = true;
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.failed, what: 'failed');
    cloud.failPut = false;
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done by itself');
  });

  test('a full cloud says so', () async {
    cloud.quota = 10;
    attach();
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.failed, what: 'failed');
    expect(auto.errorOf('lt1'), isA<CloudQuotaExceeded>());
    expect(cloud.rows, isEmpty);
  });

  test('changed on another device: never overwritten; "get it as a new song" keeps both', () async {
    attach();
    await store.upsert(song('lt1', title: '같이 쓰는 곡'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    // another device (same account) uploads its own edit of the same copy
    final phone = fakeCloudApi(cloud, owner: me);
    final theirs = await buildProjectBackupForTest(song('lt1', title: '폰에서 고친 곡'));
    await phone.upload(
      projectId: 'lt1',
      title: '폰에서 고친 곡',
      bytes: theirs,
      audioIncluded: true,
      takes: 0,
      missingTakes: 0,
      expected: cloud.rows['lt1']!['updated_at'] as String,
    );
    final theirVersion = cloud.rows['lt1']!['updated_at'];

    await store.upsert(song('lt1', title: 'PC에서 고친 곡'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.changedElsewhere, what: 'changed elsewhere');
    expect(cloud.rows['lt1']!['title'], '폰에서 고친 곡', reason: 'not overwritten');
    expect(cloud.rows['lt1']!['updated_at'], theirVersion);
    expect(auto.elsewhereOf('lt1')!.title, '폰에서 고친 곡');
    expect(auto.counts.elsewhere, 1);

    final got = await auto.takeElsewhere('lt1');
    expect(got.title, '폰에서 고친 곡');
    expect(got.id, isNot('lt1'));
    expect({for (final s in store.songs) s.title}, {'PC에서 고친 곡', '폰에서 고친 곡'});
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'own copy done');
    await until(() => auto.stateOf(got.id) == CloudAutoState.done, what: 'the taken song is up to date');
    expect({for (final r in cloud.rows.values) r['title']}, {'PC에서 고친 곡', '폰에서 고친 곡'});
    final links = await CloudLinks.load(me);
    expect(links[got.id]!.projectId, 'lt1', reason: 'the taken song continues the shared copy');
    expect(links['lt1']!.projectId, isNot('lt1'), reason: "this PC's song is a copy of its own now");
    final puts = cloud.puts;
    await auto.refresh(force: true);
    await idle();
    expect(cloud.puts, puts, reason: 'nothing more to upload');
  });

  // ui-026 D (it used to go up again while the song was here)
  test('16. a copy deleted on another device is not uploaded again: the song is "not kept"', () async {
    attach();
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    // deleted on another device: this device still has the link
    cloud.rows.clear();
    await store.upsert(song('lt1', title: '고친 곡'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.notKept, what: 'not kept');
    expect(cloud.rows, isEmpty);
    expect(await CloudNotKept.load(me), {'lt1'});
    expect((await CloudLinks.load(me))['lt1'], isNull, reason: 'the stale link goes');
    expect(auto.counts.total, 0, reason: 'not counted');
    // saved again: left alone, also after a restart of the program
    await store.upsert(song('lt1', title: '또 고친 곡'));
    await idle();
    auto.debugReset();
    attach();
    await until(() => auto.stateOf('lt1') == CloudAutoState.notKept, what: 'not kept after restart');
    await idle();
    expect(cloud.rows, isEmpty);
  });

  test('15, 17. a copy deleted from this device is not uploaded again; "upload to cloud" keeps the song there again', () async {
    attach();
    await store.upsert(song('lt1'));
    await store.upsert(song('lt2'));
    await until(() => auto.counts.done == 2, what: 'both up');
    await deleteCopy(api()!, 'lt1');
    await until(() => auto.stateOf('lt1') == CloudAutoState.notKept, what: 'not kept');
    expect(auto.stateOf('lt2'), CloudAutoState.done, reason: 'the other song is as it was');
    await store.upsert(song('lt1', title: '고친 곡'));
    await idle();
    expect(cloud.rows.keys, ['lt2']);
    final puts = cloud.puts;

    await auto.keep('lt1');
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'kept again');
    expect(cloud.rows['lt1']?['title'], '고친 곡');
    expect(cloud.puts, puts + 1);
    expect(await CloudNotKept.load(me), isEmpty);
    // and from now on it goes up by itself again
    await store.upsert(song('lt1', title: '한 번 더'));
    await until(() => cloud.rows['lt1']?['title'] == '한 번 더', what: 'by itself again');
  });

  test('17. backing a song up by hand takes its "not kept" mark off', () async {
    await store.upsert(song('lt1'));
    await CloudNotKept.add(me, ['lt1']);
    expect(await CloudNotKept.load(me), {'lt1'});
    await backupSong(api()!, store.songs.single, includeAudio: false);
    expect(await CloudNotKept.load(me), isEmpty);
    expect(cloud.rows.keys, ['lt1']);
  });

  test('19. "not kept" is kept for each account apart', () async {
    attach();
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    await deleteCopy(api()!, 'lt1');
    await until(() => auto.stateOf('lt1') == CloudAutoState.notKept, what: 'not kept');
    // another account signs in on this device: the song is not marked for it
    me = 'user-b';
    store.change((s) {});
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'up for the other account');
    expect(await CloudNotKept.load('user-a'), {'lt1'});
    expect(await CloudNotKept.load('user-b'), isEmpty);
  });

  test('a song deleted here leaves its cloud copy and its mark goes', () async {
    attach();
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    await store.delete('lt1');
    await until(() => auto.counts.total == 0, what: 'mark gone');
    expect(cloud.rows.keys, ['lt1']);
  });

  test('another account signs in: counted again for that account', () async {
    attach();
    await store.upsert(song('lt1'));
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    final mine = await CloudLinks.load('user-a');
    // the other account's cloud is its own (the stand-in holds one account)
    cloud.rows.clear();
    cloud.objects.clear();
    me = 'user-b';
    store.change((_) {});
    await until(() => cloud.puts == 2, what: 'uploaded for the other account');
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done for the other account');
    expect((await CloudLinks.load('user-b'))['lt1'], isNotNull);
    expect((await CloudLinks.load('user-a'))['lt1']!.updatedAt, mine['lt1']!.updatedAt, reason: "the first account's record is untouched");
  });

  test('a manual backup counts too: nothing is uploaded again', () async {
    await store.upsert(song('lt1'));
    await backupSong(api()!, store.songs.single, includeAudio: true);
    expect(cloud.puts, 1);
    attach();
    await until(() => auto.stateOf('lt1') == CloudAutoState.done, what: 'done');
    await idle();
    expect(cloud.puts, 1);
  });
}

/// A project backup of [song] as another device would upload it.
Future<Uint8List> buildProjectBackupForTest(Song song) async =>
    (await buildProjectBackup(song, includeAudio: false)).bytes;
