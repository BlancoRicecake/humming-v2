// ops-001 (docs/specs/ops/ops-001-error-recording.md): what is recorded when
// something fails, what never leaves the device, and the sign-in token on
// every request to the engine.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/api/engine_api.dart';
import 'package:humming/services/app_log.dart';
import 'package:humming/services/observability_service.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

class _Capture implements HttpClientAdapter {
  final seen = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    seen.add(options);
    return ResponseBody.fromString('{}', 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('what names the person is taken out', () {
    test('the user folder in a path, whichever way the slashes go', () {
      expect(
        scrubPrivate(r"PathAccessException: Cannot rename 'C:\Users\Hong Gildong\Documents\looptap\songs.json.tmp'"),
        r"PathAccessException: Cannot rename 'C:\Users\<user>\Documents\looptap\songs.json.tmp'",
      );
      expect(scrubPrivate('C:/Users/gildong/AppData/Roaming/x'), 'C:/Users/<user>/AppData/Roaming/x');
      expect(scrubPrivate('open /Users/gildong/Library/x and /home/gildong/.config'), 'open /Users/<user>/Library/x and /home/<user>/.config');
      expect(scrubPrivate(r'D:\Music\song.wav'), r'D:\Music\song.wav', reason: 'not a user folder');
    });

    test('e-mail addresses, sign-in tokens, the query of an address', () {
      expect(scrubPrivate('user hong.gildong+a@example.co.kr signed in'), 'user <email> signed in');
      expect(
        scrubPrivate('Authorization: Bearer abcDEF123456.ghiJKL789012.mnoPQR345678'),
        'Authorization: Bearer <token>',
      );
      expect(scrubPrivate('token eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxMjM0NTY3ODkwIn0.abcdefghijkl done'), 'token <token> done');
      expect(
        scrubPrivate('PUT https://bucket.example.com/vocals/u1/p1/bk.humtrack?X-Amz-Signature=abc&X-Amz-Expires=300 failed'),
        'PUT https://bucket.example.com/vocals/u1/p1/bk.humtrack?<query> failed',
      );
      expect(scrubPrivate('GET https://api.hum-track.com/soundfonts 200'), 'GET https://api.hum-track.com/soundfonts 200');
    });

    test('an error report: the message, the exceptions and the trail before it', () {
      final event = SentryEvent(
        message: SentryMessage(r'save failed in C:\Users\gildong\Documents'),
        exceptions: [SentryException(type: 'FileSystemException', value: r"Cannot open 'C:\Users\gildong\a.json'")],
        breadcrumbs: [
          Breadcrumb(message: 'mail hong@example.com', data: {'path': r'C:\Users\gildong\x', 'count': 3}),
        ],
      );
      final out = ObservabilityService.scrubEvent(event);
      expect(out.message!.formatted, r'save failed in C:\Users\<user>\Documents');
      expect(out.exceptions!.single.value, r"Cannot open 'C:\Users\<user>\a.json'");
      expect(out.breadcrumbs!.single.message, 'mail <email>');
      expect(out.breadcrumbs!.single.data, {'path': r'C:\Users\<user>\x', 'count': 3});
      expect(ObservabilityService.scrubBreadcrumb(null), isNull);
    });
  });

  // Left alone, the crash reporter writes into whatever folder the program
  // was started from (seen: `.sentry-native` inside the release folder).
  group('where a crash is kept until it is sent', () {
    test("Windows: next to the program's own log, whatever the start folder", () {
      expect(
        ObservabilityService.crashFolder({'APPDATA': r'C:\Users\김 하늘\AppData\Roaming'}, windows: true),
        r'C:\Users\김 하늘\AppData\Roaming\com.humming\HumTrack\crash',
      );
      expect(
        ObservabilityService.crashFolder({'APPDATA': r'D:\Profiles\me\Roaming\'}, windows: true),
        r'D:\Profiles\me\Roaming\com.humming\HumTrack\crash',
      );
    });
    test("no answer from Windows, or not Windows: the reporter's own default", () {
      expect(ObservabilityService.crashFolder(const {}, windows: true), isNull);
      expect(ObservabilityService.crashFolder({'APPDATA': '  '}, windows: true), isNull);
      expect(ObservabilityService.crashFolder({'APPDATA': r'C:\x'}, windows: false), isNull);
    });
  });

  group('the record on the PC', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('humtrack_log_'));
    tearDown(() {
      AppLog.instance.stop();
      ObservabilityService.instance.debugForgetReports();
      dir.deleteSync(recursive: true);
    });
    List<String> lines() => File('${dir.path}/humtrack.log').readAsLinesSync();

    test('nothing is written before it is started; then one line a start and one a failure, scrubbed', () {
      AppLog.instance.write('save', 'too early');
      expect(AppLog.instance.folder, isNull);
      AppLog.instance.start(dir, header: 'HumTrack 1.0.14+48 · windows 10.0 · sentry off');
      expect(AppLog.instance.folder, dir.path);
      AppLog.instance.write('save', "FileSystemException: 'C:\\Users\\gildong\\Documents\\looptap\\songs.json'\nline two");
      final out = lines();
      expect(out, hasLength(2));
      expect(out[0], matches(RegExp(r'^\d{4}-\d\d-\d\dT[\d:.]+Z \[start\] HumTrack 1\.0\.14\+48 · windows 10\.0 · sentry off$')));
      expect(out[1], endsWith(r"[save] FileSystemException: 'C:\Users\<user>\Documents\looptap\songs.json' | line two"));
    });

    test('a long line is cut; a file that grew large starts over and the old one is kept once', () {
      File('${dir.path}/humtrack.log').writeAsStringSync('x' * (AppLog.maxBytes + 1));
      File('${dir.path}/humtrack.1.log').writeAsStringSync('older');
      AppLog.instance.start(dir, header: 'h');
      expect(File('${dir.path}/humtrack.1.log').lengthSync(), AppLog.maxBytes + 1);
      AppLog.instance.write('export', 'y' * 2000);
      final out = lines();
      expect(out, hasLength(2));
      expect(out[1].length, lessThan(AppLog.maxLine + 60));
      expect(out[1], endsWith('…'));
    });

    test('a failure the app caught: always a line; a report once in ten minutes a kind; never for "no internet"', () {
      AppLog.instance.start(dir, header: 'h');
      final service = ObservabilityService.instance;
      final t0 = DateTime(2026, 12, 1, 10);
      expect(service.report('save', const FileSystemException('disk full'), null, hint: 'song library', now: t0), isTrue);
      expect(service.report('save', const FileSystemException('disk full'), null, now: t0.add(const Duration(minutes: 9))), isFalse);
      expect(service.report('save', const FileSystemException('disk full'), null, now: t0.add(const Duration(minutes: 11))), isTrue);
      expect(service.report('export', const FileSystemException('disk full'), null, now: t0), isTrue, reason: 'another area');
      expect(service.report('save', StateError('other'), null, now: t0), isTrue, reason: 'another kind');
      expect(service.report('export', StateError('nothing'), null, send: false, now: t0.add(const Duration(hours: 1))), isFalse);
      // no internet: a line, no report
      for (final offline in <Object>[
        const SocketException('Failed host lookup'),
        TimeoutException('slow'),
        DioException(requestOptions: RequestOptions(path: '/iap/status'), type: DioExceptionType.connectionError),
        DioException(requestOptions: RequestOptions(path: '/iap/status'), type: DioExceptionType.receiveTimeout),
        DioException(requestOptions: RequestOptions(path: '/x'), error: const SocketException('reset')),
      ]) {
        expect(ObservabilityService.isNetworkTrouble(offline), isTrue, reason: '$offline');
        expect(service.report('subscription', offline, null, now: t0), isFalse);
      }
      // the server answering "no" is not "no internet"
      final refused = DioException(
        requestOptions: RequestOptions(path: '/iap/status'),
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: RequestOptions(path: '/iap/status'), statusCode: 500),
      );
      expect(ObservabilityService.isNetworkTrouble(refused), isFalse);
      expect(service.report('subscription', refused, null, now: t0), isTrue);
      final out = lines();
      expect(out, hasLength(1 + 6 + 5 + 1), reason: 'every call left its line');
      expect(out[1], endsWith("[save] song library · FileSystemException: FileSystemException: disk full, path = ''"));
    });
  });

  group('the sign-in token on every request to the engine', () {
    tearDown(() => EngineApi.tokenProvider = null);

    test('a client made anywhere carries it; signed out, none; one already set stays', () async {
      final signedOut = EngineApi(baseUrl: 'https://example.invalid');
      final adapter = _Capture();
      signedOut.dio.httpClientAdapter = adapter;
      await signedOut.dio.get<dynamic>('/analyze');
      expect(adapter.seen.single.headers.containsKey('Authorization'), isFalse);

      EngineApi.tokenProvider = () async => 'token-1';
      final api = EngineApi(baseUrl: 'https://example.invalid');
      final seen = _Capture();
      api.dio.httpClientAdapter = seen;
      await api.dio.get<dynamic>('/analyze');
      expect(seen.seen.single.headers['Authorization'], 'Bearer token-1');
      await api.dio.get<dynamic>('/x', options: Options(headers: {'Authorization': 'Bearer other'}));
      expect(seen.seen.last.headers['Authorization'], 'Bearer other');

      // no token, or the token cannot be had: the request still goes out
      EngineApi.tokenProvider = () async => null;
      await api.dio.get<dynamic>('/analyze');
      expect(seen.seen.last.headers.containsKey('Authorization'), isFalse);
      EngineApi.tokenProvider = () async => throw StateError('no session');
      await api.dio.get<dynamic>('/analyze');
      expect(seen.seen, hasLength(4));
      expect(seen.seen.last.headers.containsKey('Authorization'), isFalse);
    });
  });
}
