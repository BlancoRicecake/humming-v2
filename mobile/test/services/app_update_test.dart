// ops-002 (docs/specs/ops/ops-002-update-notice.md): what the Windows program
// accepts as "a new version is out", and what it does with the installer.
// No network, no installer and no closing of anything: the host is a
// stand-in, the files are in a scratch folder.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/services/app_update.dart';
import 'package:humming/services/update_signature.dart';

import '../../tool/update_feed.dart' as tool;

class _Host implements UpdateHost {
  _Host(this.dir);
  final Directory dir;

  int? build = 48;

  /// The feed as the website would answer (a Map), or what fetching throws.
  Object? feed;
  int fetches = 0;

  /// What the installer URL serves.
  List<int> payload = const [];
  Object? downloadError;

  /// Completed by the test to let the download go on after its first part.
  Completer<void>? hold;
  final launched = <(String, List<String>)>[];
  Object? launchError;
  int quits = 0;

  @override
  Future<int?> currentBuild() async => build;

  /// What `latest.json.sig` serves (bytes), or what fetching it throws.
  Object? signature = utf8.encode('{"alg":"ES256","sig":"a stand-in"}');
  final signatureAsked = <Uri>[];

  @override
  Future<List<int>> fetchFeed(Uri url) async {
    if (url.path.endsWith('.sig')) {
      signatureAsked.add(url);
      final s = signature;
      if (s is List<int>) return s;
      throw s ?? const HttpException('update feed: HTTP 404');
    }
    fetches++;
    final f = feed;
    if (f is Map) return utf8.encode(jsonEncode(f));
    if (f is List<int>) return f;
    throw f ?? const SocketException('offline');
  }

  @override
  Future<Directory> folder() async => dir;

  @override
  Future<void> download(
    Uri url,
    File file, {
    required int limit,
    required void Function(int received) onProgress,
    required bool Function() cancelled,
  }) async {
    if (downloadError != null) throw downloadError!;
    final sink = file.openWrite();
    try {
      var sent = 0;
      final step = (payload.length / 4).ceil().clamp(1, 1 << 30);
      while (sent < payload.length) {
        if (cancelled()) return;
        final end = (sent + step).clamp(0, payload.length);
        sink.add(payload.sublist(sent, end));
        sent = end;
        if (sent > limit) throw const HttpException('larger than announced');
        onProgress(sent);
        if (hold != null && !hold!.isCompleted) await hold!.future;
      }
    } finally {
      await sink.flush();
      await sink.close();
    }
  }

  @override
  Future<void> launch(File installer, List<String> args) async {
    if (launchError != null) throw launchError!;
    launched.add((installer.path, args));
  }

  @override
  void quit() => quits++;
}

/// Most tests here are about what happens once a feed is believed: any
/// signature file will do. What a signature must be is in the group
/// "the signature".
bool _anySignature(List<int> feed, List<int> signature) => signature.isNotEmpty;

void main() {
  final payload = List<int>.generate(4000, (i) => i % 251);
  final hash = sha256.convert(payload).toString();

  Map<String, Object?> feed({
    int build = 50,
    Object? minBuild,
    String url = 'https://download.hum-track.com/windows/HumTrack-1.1.0-50-windows-x64-setup.exe',
    String? sha,
    Object? size,
  }) => {
    'schema': 1,
    'version': '1.1.0',
    'build': build,
    if (minBuild != null) 'min_build': minBuild,
    'url': url,
    'sha256': sha ?? hash,
    'size': size ?? payload.length,
    'notes_ko': '노트 탭이 더 잘 보여요.',
    'notes_en': 'The notes tab is easier to read.',
  };

  group('the feed', () {
    test('a good one is read', () {
      final info = UpdateInfo.parse(feed(minBuild: 49))!;
      expect(info.version, '1.1.0');
      expect(info.build, 50);
      expect(info.minBuild, 49);
      expect(info.url.host, 'download.hum-track.com');
      expect(info.sha256, hash);
      expect(info.size, payload.length);
      expect(info.notes('ko'), '노트 탭이 더 잘 보여요.');
      expect(info.notes('en'), 'The notes tab is easier to read.');
      expect(info.fileName, 'HumTrack-1.1.0-50-setup.exe');
    });

    test('the installer may only come from hum-track.com over https', () {
      for (final url in [
        'http://download.hum-track.com/a.exe',
        'https://hum-track.com.evil.example/a.exe',
        'https://evil.example/hum-track.com/a.exe',
        'https://nothum-track.com/a.exe',
        'https://user@hum-track.com/a.exe',
        'https://hum-track.com:8443/a.exe',
        'file:///C:/a.exe',
        'https://hum-track.com/a.zip',
        'not a url at all',
      ]) {
        expect(UpdateInfo.parse(feed(url: url)), isNull, reason: url);
      }
      expect(UpdateInfo.parse(feed(url: 'https://hum-track.com/download/a.exe')), isNotNull);
      expect(UpdateInfo.parse(feed(url: 'https://Download.Hum-Track.com/a.EXE')), isNotNull);
    });

    test('anything else that is off drops the whole feed', () {
      expect(UpdateInfo.parse(null), isNull);
      expect(UpdateInfo.parse(const []), isNull);
      expect(UpdateInfo.parse({...feed(), 'schema': 2}), isNull);
      expect(UpdateInfo.parse({...feed(), 'version': '1.1'}), isNull);
      expect(UpdateInfo.parse({...feed(), 'build': '50'}), isNull);
      expect(UpdateInfo.parse({...feed(), 'build': 0}), isNull);
      expect(UpdateInfo.parse(feed(minBuild: 51)), isNull, reason: 'nobody could ever satisfy it');
      expect(UpdateInfo.parse(feed(minBuild: 'x')), isNull);
      expect(UpdateInfo.parse(feed(sha: 'abc')), isNull);
      expect(UpdateInfo.parse(feed(sha: 'z' * 64)), isNull);
      expect(UpdateInfo.parse(feed(size: 0)), isNull);
      expect(UpdateInfo.parse(feed(size: kUpdateMaxInstallerBytes + 1)), isNull);
      expect(UpdateInfo.parse(feed(size: '4000')), isNull);
    });

    test('notes are optional; a too long note is left out, the update stays', () {
      final info = UpdateInfo.parse({...feed(), 'notes_ko': 'x' * (kUpdateMaxNotes + 1), 'notes_en': null})!;
      expect(info.notesKo, isNull);
      expect(info.notes('ko'), isNull);
      // one language only: the other reads it
      final one = UpdateInfo.parse({...feed(), 'notes_en': null})!;
      expect(one.notes('en'), '노트 탭이 더 잘 보여요.');
    });

    test('upper-case hex is the same file', () {
      expect(UpdateInfo.parse(feed(sha: hash.toUpperCase()))!.sha256, hash);
    });
  });

  test('a redirect is followed only to hum-track.com over https, or to the very same server', () {
    final feedUrl = Uri.parse('https://hum-track.com/download/windows/latest.json');
    for (final to in [
      'https://www.hum-track.com/download/windows/latest.json',
      'https://download.hum-track.com/windows/a.exe',
      'https://hum-track.com/other.json',
    ]) {
      expect(updateRedirectAllowed(feedUrl, Uri.parse(to)), isTrue, reason: to);
    }
    for (final to in [
      'http://hum-track.com/download/windows/latest.json',
      'https://evil.example/latest.json',
      'https://hum-track.com.evil.example/a.exe',
      'https://hum-track.com:8443/a.exe',
      'https://user@hum-track.com/a.exe',
      'file:///C:/Windows/System32/calc.exe',
    ]) {
      expect(updateRedirectAllowed(feedUrl, Uri.parse(to)), isFalse, reason: to);
    }
    // an internal build's feed on this PC may send on within that server only
    final local = Uri.parse('http://127.0.0.1:8791/latest.json');
    expect(updateRedirectAllowed(local, Uri.parse('http://127.0.0.1:8791/files/a.exe')), isTrue);
    expect(updateRedirectAllowed(local, Uri.parse('http://127.0.0.1:9999/a.exe')), isFalse);
    expect(updateRedirectAllowed(local, Uri.parse('http://192.168.0.5:8791/a.exe')), isFalse);
  });

  test('only the Windows program updates itself', () {
    expect(AppUpdate.supported(TargetPlatform.windows), isTrue);
    for (final p in [TargetPlatform.macOS, TargetPlatform.linux, TargetPlatform.android, TargetPlatform.iOS]) {
      expect(AppUpdate.supported(p), isFalse, reason: p.name);
    }
  });

  // The feed says which file every PC installs. It is believed only with a
  // signature made by a key that is on no server.
  group('the signature', () {
    List<int> hex(String s) => [for (var i = 0; i < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)];

    // RFC 6979, A.2.5: ECDSA, P-256, SHA-256, message "sample"
    final rfcKey = base64.encode(hex('C9AFA9D845BA75166B5C215767B1D6934E50C3DB36E89B127B8A622B120F6721'));
    final rfcPublic = base64.encode(
      hex(
        '04'
        '60FED4BA255A9D31C961EB74C6356D68C049B8923B61FA6CE669622E60F29FB6'
        '7903FE1008B8BC99A41AE9E95628BC64F2F1B20C2D7E9F5177A3C294D4462299',
      ),
    );
    final rfcSignature = base64.encode(
      hex(
        'EFD48B2AACB6A8FD1140DD9CD45E81D69D2C877B56AAF991C34D0EA84EAF3716'
        'F7CB1C942D657C41D436C7A1B6E29F65F3E900DBB9AFF4064DC4AB2F843ACDA8',
      ),
    );
    final sample = utf8.encode('sample');

    test('signing is the standard one (the published example comes out exactly)', () {
      expect(tool.updatePublicKey(rfcKey), rfcPublic);
      final file = tool.signUpdateFeed(sample, rfcKey);
      expect(jsonDecode(file), {'alg': 'ES256', 'sig': rfcSignature});
      expect(verifyUpdateSignature(sample, utf8.encode(file), keys: [rfcPublic]), isTrue);
    });

    test('one changed byte, another key, or no key: not accepted', () {
      final file = utf8.encode(tool.signUpdateFeed(sample, rfcKey));
      expect(verifyUpdateSignature(utf8.encode('Sample'), file, keys: [rfcPublic]), isFalse);
      expect(verifyUpdateSignature([...sample, 10], file, keys: [rfcPublic]), isFalse);
      final other = tool.updatePublicKey(tool.newUpdateKey());
      expect(verifyUpdateSignature(sample, file, keys: [other]), isFalse);
      expect(verifyUpdateSignature(sample, file, keys: const []), isFalse);
      // the right key among others is enough
      expect(verifyUpdateSignature(sample, file, keys: [other, 'not a key', rfcPublic]), isTrue);
    });

    test('whatever is not a signature file is "no", never an error', () {
      Map<String, Object?> good() => {'alg': 'ES256', 'sig': rfcSignature};
      final zeros = base64.encode(List<int>.filled(64, 0));
      final ones = base64.encode(List<int>.filled(64, 255));
      for (final file in <Object>[
        '',
        'not json',
        '[]',
        jsonEncode({...good(), 'alg': 'none'}),
        jsonEncode({...good(), 'alg': 'HS256'}),
        jsonEncode({'alg': 'ES256'}),
        jsonEncode({'alg': 'ES256', 'sig': 42}),
        jsonEncode({'alg': 'ES256', 'sig': 'not base64 !!'}),
        jsonEncode({'alg': 'ES256', 'sig': base64.encode(hex('00' * 63))}),
        jsonEncode({'alg': 'ES256', 'sig': zeros}),
        jsonEncode({'alg': 'ES256', 'sig': ones}),
        jsonEncode({...good(), 'pad': 'x' * 2000}),
      ]) {
        expect(verifyUpdateSignature(sample, utf8.encode(file as String), keys: [rfcPublic]), isFalse, reason: file);
      }
      expect(verifyUpdateSignature(sample, const [0xff, 0xfe, 0x00], keys: [rfcPublic]), isFalse);
    });

    test('a new key signs, and only its own public half accepts', () {
      final key = tool.newUpdateKey(), public = tool.updatePublicKey(key);
      expect(base64.decode(key), hasLength(32));
      expect(base64.decode(public), hasLength(65));
      final feedBytes = utf8.encode(jsonEncode(feed()));
      final file = utf8.encode(tool.signUpdateFeed(feedBytes, key));
      expect(verifyUpdateSignature(feedBytes, file, keys: [public]), isTrue);
      expect(tool.signUpdateFeed(feedBytes, key), tool.signUpdateFeed(feedBytes, key), reason: 'no randomness when signing');
      expect(tool.newUpdateKey(), isNot(key));
      // not with the keys the program carries: this key is not one of them
      expect(verifyUpdateSignature(feedBytes, file), isFalse);
    });

    test('the program carries two keys (one in use, one in reserve), well-formed and different', () {
      expect(kUpdateFeedKeys, hasLength(2));
      expect(kUpdateFeedKeys.toSet(), hasLength(2));
      for (final key in kUpdateFeedKeys) {
        final bytes = base64.decode(key);
        expect(bytes, hasLength(65));
        expect(bytes.first, 4, reason: 'an uncompressed curve point');
      }
    });

    test('the signature is asked for beside the feed', () {
      expect(
        AppUpdate.signatureOf(Uri.parse('https://hum-track.com/download/windows/latest.json')).toString(),
        'https://hum-track.com/download/windows/latest.json.sig',
      );
    });

    group('in the program', () {
      late Directory dir;
      late _Host host;
      final key = tool.newUpdateKey(), public = tool.updatePublicKey(key);
      AppUpdate make() => AppUpdate(
        host: host,
        feed: Uri.parse('https://hum-track.com/download/windows/latest.json'),
        verifier: (f, s) => verifyUpdateSignature(f, s, keys: [public]),
      );

      setUp(() async {
        dir = await Directory.systemTemp.createTemp('humtrack_update_sig_test_');
        host = _Host(dir)..payload = payload;
      });
      tearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });

      test('a signed feed is an update', () async {
        final bytes = utf8.encode(jsonEncode(feed()));
        host
          ..feed = bytes
          ..signature = utf8.encode(tool.signUpdateFeed(bytes, key));
        final update = make();
        addTearDown(update.dispose);
        expect(await update.check(), isTrue);
        expect(update.available?.build, 50);
        expect(host.signatureAsked.single.toString(), 'https://hum-track.com/download/windows/latest.json.sig');
      });

      test('a feed changed after it was signed is nothing: no update, and nobody is made to update', () async {
        final signed = utf8.encode(jsonEncode(feed()));
        host
          // the same feed with min_build added and another installer named
          ..feed = utf8.encode(jsonEncode(feed(minBuild: 50, url: 'https://download.hum-track.com/windows/other-setup.exe')))
          ..signature = utf8.encode(tool.signUpdateFeed(signed, key));
        final update = make();
        addTearDown(update.dispose);
        expect(await update.check(), isFalse);
        expect(update.available, isNull);
        expect(update.required, isFalse);
        expect(update.lastCheckOk, isFalse);
      });

      test('signed by a key the program does not carry: nothing', () async {
        final bytes = utf8.encode(jsonEncode(feed(minBuild: 50)));
        host
          ..feed = bytes
          ..signature = utf8.encode(tool.signUpdateFeed(bytes, tool.newUpdateKey()));
        final update = make();
        addTearDown(update.dispose);
        expect(await update.check(), isFalse);
        expect(update.available, isNull);
      });

      test('no signature file: nothing', () async {
        host
          ..feed = feed(minBuild: 50)
          ..signature = null;
        final update = make();
        addTearDown(update.dispose);
        expect(await update.check(), isFalse);
        expect(update.available, isNull);
        expect(update.required, isFalse);
      });

      test('with the keys the program really carries, a feed nobody signed with them is nothing', () async {
        final bytes = utf8.encode(jsonEncode(feed()));
        host
          ..feed = bytes
          ..signature = utf8.encode(tool.signUpdateFeed(bytes, key));
        final update = AppUpdate(host: host, feed: Uri.parse('https://hum-track.com/download/windows/latest.json'));
        addTearDown(update.dispose);
        expect(await update.check(), isFalse);
        expect(update.available, isNull);
      });

      test('what was known stays when a later feed is not signed', () async {
        final bytes = utf8.encode(jsonEncode(feed()));
        host
          ..feed = bytes
          ..signature = utf8.encode(tool.signUpdateFeed(bytes, key));
        final update = make();
        addTearDown(update.dispose);
        await update.check();
        host.feed = utf8.encode(jsonEncode(feed(build: 99, minBuild: 99)));
        expect(await update.check(), isFalse);
        expect(update.available?.build, 50);
        expect(update.required, isFalse);
      });
    });
  });

  group('the program', () {
    late Directory dir;
    late _Host host;
    late AppUpdate update;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('humtrack_update_test_');
      host = _Host(dir)..payload = payload;
      update = AppUpdate(
        verifier: _anySignature,
        host: host,
        feed: Uri.parse('https://hum-track.com/download/windows/latest.json'),
        quitDelay: Duration.zero,
      );
    });
    tearDown(() async {
      update.dispose();
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    List<String> files() => [for (final e in dir.listSync()) e.uri.pathSegments.last]..sort();

    test('a higher build is announced; the same or a lower one is not', () async {
      host.feed = feed(build: 50);
      expect(await update.check(), isTrue);
      expect(update.available?.version, '1.1.0');
      expect(update.showBanner, isTrue);
      expect(update.required, isFalse);
      expect(update.lastCheckOk, isTrue);

      host.feed = feed(build: 48);
      expect(await update.check(), isTrue);
      expect(update.available, isNull);
      expect(update.showBanner, isFalse);

      host.feed = feed(build: 47);
      await update.check();
      expect(update.available, isNull);
    });

    test('a check that fails shows nothing and keeps what was known', () async {
      host.feed = null; // offline
      expect(await update.check(), isFalse);
      expect(update.available, isNull);
      expect(update.lastCheckOk, isFalse);

      host.feed = feed();
      await update.check();
      expect(update.available, isNotNull);

      for (final bad in <Object>[
        const SocketException('offline'),
        utf8.encode('<html>not found</html>'),
        utf8.encode('{"schema": 1}'),
        List<int>.filled(kUpdateMaxFeedBytes + 1, 32),
      ]) {
        host.feed = bad;
        expect(await update.check(), isFalse, reason: '$bad'.substring(0, 20));
        expect(update.available?.build, 50, reason: 'still known');
        expect(update.lastCheckOk, isFalse);
      }
    });

    test('a feed that points somewhere else is not an update', () async {
      host.feed = feed(url: 'https://evil.example/HumTrack-setup.exe');
      expect(await update.check(), isFalse);
      expect(update.available, isNull);
    });

    test('checks that overlap are one request', () async {
      host.feed = feed();
      final a = update.check(), b = update.check();
      expect(update.checking, isTrue);
      await Future.wait([a, b]);
      expect(host.fetches, 1);
      expect(update.checking, isFalse);
    });

    test('"later" hides the line until a still newer build appears', () async {
      host.feed = feed(build: 50);
      await update.check();
      update.later();
      expect(update.showBanner, isFalse);
      expect(update.available, isNotNull, reason: 'the settings window still shows it');
      await update.check();
      expect(update.showBanner, isFalse, reason: 'the same build again');
      host.feed = {...feed(build: 51), 'version': '1.1.1'};
      await update.check();
      expect(update.showBanner, isTrue);
    });

    test('a build below min_build must update; without min_build nobody must', () async {
      host.feed = feed(build: 50, minBuild: 49);
      await update.check();
      expect(update.required, isTrue);
      expect(update.showBanner, isFalse, reason: 'the window says it, not the line');

      host.build = 49;
      final other = AppUpdate(verifier: _anySignature, host: host, feed: Uri.parse('https://hum-track.com/x.json'));
      addTearDown(other.dispose);
      await other.check();
      expect(other.available, isNotNull);
      expect(other.required, isFalse, reason: '49 is not below 49');
    });

    test('without the internet nobody is told to update (nothing is kept on disk)', () async {
      host.feed = feed(build: 50, minBuild: 50);
      await update.check();
      expect(update.required, isTrue);
      // the next run of the program, offline
      final next = AppUpdate(verifier: _anySignature, host: _Host(dir), feed: Uri.parse('https://hum-track.com/x.json'));
      addTearDown(next.dispose);
      await next.check();
      expect(next.required, isFalse);
      expect(next.available, isNull);
    });

    test('install: downloaded, checked, started with the update arguments, and the program closes', () async {
      host.feed = feed();
      await update.check();
      final stages = <UpdateStage>[];
      update.addListener(() {
        if (stages.isEmpty || stages.last != update.stage) stages.add(update.stage);
      });
      await update.install();
      expect(stages, [UpdateStage.downloading, UpdateStage.verifying, UpdateStage.starting]);
      expect(host.launched, hasLength(1));
      final (path, args) = host.launched.single;
      expect(path, endsWith('HumTrack-1.1.0-50-setup.exe'));
      expect(args, ['/SILENT', '/SP-', '/SUPPRESSMSGBOXES', '/NORESTART', '/UPDATE=1']);
      expect(File(path).readAsBytesSync(), payload);
      // the installer, and the note of which one was started
      expect(files(), ['HumTrack-1.1.0-50-setup.exe', 'started.txt']);
      expect(File('${dir.path}/started.txt').readAsStringSync(), hash);
      expect(host.quits, 1);
      expect(update.progress, 1);
    });

    // A feed whose address or hash is wrong, with min_build, would otherwise
    // keep every user out of the program for as long as it stays wrong.
    test('a required update that fails can be put off for this run; one that has not failed cannot', () async {
      host.feed = feed(build: 50, minBuild: 50);
      await update.check();
      expect(update.required, isTrue);
      expect(update.canWaive, isFalse, reason: 'nothing was tried yet');
      update.waive();
      expect(update.required, isTrue, reason: 'no way around before trying');

      host.downloadError = const SocketException('no such host');
      await update.install();
      expect(update.stage, UpdateStage.failed);
      expect(update.canWaive, isTrue);
      update.waive();
      expect(update.required, isFalse);
      expect(update.stage, UpdateStage.idle);
      expect(update.available, isNotNull, reason: 'it is still there to be had');
      expect(update.showBanner, isTrue, reason: 'the line over the list takes over');
      // the next check of this run does not bring the demand back
      await update.check();
      expect(update.required, isFalse);
      expect(host.quits, 0);

      // the next run asks again
      final next = AppUpdate(verifier: _anySignature, host: host, feed: Uri.parse('https://hum-track.com/x.json'));
      addTearDown(next.dispose);
      await next.check();
      expect(next.required, isTrue);
    });

    test('a damaged required update can be put off too', () async {
      host.feed = feed(build: 50, minBuild: 50, sha: 'ab' * 32);
      await update.check();
      await update.install();
      expect(update.failure, UpdateFailure.damaged);
      expect(update.canWaive, isTrue);
    });

    // The feed says build 51 and min_build 51, the installer is really 50:
    // install, restart, "must update" again, without end.
    test('the installer that was started before is not demanded again while the build stays the same', () async {
      host.feed = feed(build: 51, minBuild: 51);
      await update.check();
      expect(update.required, isTrue);
      await update.install();
      expect(host.launched, hasLength(1));

      // the program after the restart: still build 48
      final host2 = _Host(dir)
        ..payload = payload
        ..feed = feed(build: 51, minBuild: 51);
      final next = AppUpdate(verifier: _anySignature, host: host2, feed: Uri.parse('https://hum-track.com/x.json'), quitDelay: Duration.zero);
      addTearDown(next.dispose);
      next.start();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(host2.fetches, 1);
      expect(next.available, isNotNull);
      expect(next.required, isFalse, reason: 'this very file was installed and changed nothing');
      expect(next.showBanner, isTrue);
      expect(files(), ['started.txt'], reason: 'the old installer is swept, the note stays');

      // a different file (the feed was put right) is demanded again
      host2.feed = feed(build: 51, minBuild: 51, sha: 'cd' * 32);
      await next.check();
      expect(next.required, isTrue);
    });

    test('a note that is not a hash is ignored', () async {
      File('${dir.path}/started.txt').writeAsStringSync('../../something');
      host.feed = feed(build: 50, minBuild: 50);
      update.start();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(update.required, isTrue);
    });

    test('a file that is not the announced one is removed and never started', () async {
      // the right size, other bytes
      host.feed = feed();
      await update.check();
      host.payload = List<int>.filled(payload.length, 7);
      await update.install();
      expect(update.stage, UpdateStage.failed);
      expect(update.failure, UpdateFailure.damaged);
      expect(host.launched, isEmpty);
      expect(host.quits, 0);
      expect(files(), isEmpty);

      // shorter than announced
      update.reset();
      expect(update.stage, UpdateStage.idle);
      host.payload = payload.sublist(0, 100);
      await update.install();
      expect(update.failure, UpdateFailure.damaged);
      expect(host.launched, isEmpty);
      expect(files(), isEmpty);
    });

    test('more bytes than announced stops the download', () async {
      host.feed = feed();
      await update.check();
      host.payload = [...payload, ...payload];
      await update.install();
      expect(update.stage, UpdateStage.failed);
      expect(update.failure, UpdateFailure.download);
      expect(host.launched, isEmpty);
      expect(files(), isEmpty);
    });

    test('a download that fails says so; trying again works', () async {
      host.feed = feed();
      await update.check();
      host.downloadError = const SocketException('gone');
      await update.install();
      expect(update.failure, UpdateFailure.download);
      expect(host.quits, 0);
      host.downloadError = null;
      update.reset();
      await update.install();
      expect(host.launched, hasLength(1));
      expect(host.quits, 1);
    });

    test('cancel: the part is removed, nothing is started, and one can start again', () async {
      host.feed = feed();
      await update.check();
      host.hold = Completer<void>();
      final running = update.install();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(update.stage, UpdateStage.downloading);
      expect(update.progress, greaterThan(0));
      expect(update.progress, lessThan(1));
      update.cancel();
      host.hold!.complete();
      await running;
      expect(update.stage, UpdateStage.idle);
      expect(host.launched, isEmpty);
      expect(files(), isEmpty);
      host.hold = null;
      await update.install();
      expect(host.launched, hasLength(1));
    });

    test('an installer that does not start: the program stays open', () async {
      host.feed = feed();
      await update.check();
      host.launchError = const ProcessException('setup.exe', []);
      await update.install();
      expect(update.stage, UpdateStage.failed);
      expect(update.failure, UpdateFailure.start);
      expect(host.quits, 0);
    });

    test('a new check does not change the version while its installer is on the way', () async {
      host.feed = feed();
      await update.check();
      host.hold = Completer<void>();
      final running = update.install();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      host.feed = {...feed(build: 51, sha: 'a' * 64), 'version': '1.1.1'};
      await update.check();
      expect(update.available?.build, 50);
      host.hold!.complete();
      await running;
      expect(host.launched.single.$1, endsWith('HumTrack-1.1.0-50-setup.exe'));
    });

    test('nothing to install: nothing happens', () async {
      await update.install();
      expect(update.stage, UpdateStage.idle);
      expect(host.launched, isEmpty);
    });

    test('starting sweeps the installers of earlier updates', () async {
      File('${dir.path}/HumTrack-1.0.0-1-setup.exe').writeAsBytesSync([1, 2, 3]);
      File('${dir.path}/HumTrack-1.0.0-1-setup.exe.part').writeAsBytesSync([1]);
      host.feed = feed(build: 48);
      update.start();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(files(), isEmpty);
      expect(host.fetches, 1);
    });
  });
}
