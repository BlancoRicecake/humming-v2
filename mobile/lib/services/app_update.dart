// ops-002 (docs/specs/ops/ops-002-update-notice.md): the Windows program
// learns of a new version from one small file on the website and, when the
// person says so, downloads the installer, checks it and starts it.
//
// Nothing happens by itself: a newer build only shows a line over the song
// list. The installer is taken from hum-track.com (or a subdomain) only, and
// it is started only when its size and SHA-256 are the ones the file named.
// Nothing about the account is sent. A check that fails changes nothing.
//
// There is no cache on disk: whatever is known was answered in this run, so a
// PC without the internet is never told that it must update.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'app_log.dart';
import 'observability_service.dart';
import 'update_signature.dart';

/// Where the newest Windows build is described.
const String kUpdateFeedUrl = 'https://hum-track.com/download/windows/latest.json';

/// The page a person can get the installer from by hand.
final Uri kDownloadPageUri = Uri.parse('https://hum-track.com/download');

const int kUpdateMaxFeedBytes = 64 * 1024;
const int kUpdateMaxInstallerBytes = 600 * 1024 * 1024;
const int kUpdateMaxNotes = 300;

/// How the installer is started for an update: only its progress shows, it
/// waits for this program to close (`/UPDATE=1`, infra/windows/humtrack.iss)
/// and starts the new version when it is done.
const List<String> kUpdateInstallerArgs = [
  '/SILENT',
  '/SP-',
  '/SUPPRESSMSGBOXES',
  '/NORESTART',
  '/UPDATE=1',
];

/// https on hum-track.com or a subdomain, nothing else.
bool updateHostAllowed(Uri uri) {
  if (uri.scheme != 'https' || uri.userInfo.isNotEmpty || uri.hasPort) return false;
  final host = uri.host.toLowerCase();
  return host == 'hum-track.com' || host.endsWith('.hum-track.com');
}

/// This PC itself (the feed of an internal build under test).
bool _loopback(Uri uri) =>
    (uri.scheme == 'http' || uri.scheme == 'https') &&
    uri.userInfo.isEmpty &&
    (uri.host == '127.0.0.1' || uri.host == 'localhost');

class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.build,
    required this.url,
    required this.sha256,
    required this.size,
    this.minBuild,
    this.notesKo,
    this.notesEn,
  });

  final String version;
  final int build;

  /// Builds below this must update to go on.
  final int? minBuild;
  final Uri url;
  final String sha256; // lower-case hex
  final int size;
  final String? notesKo, notesEn;

  String? notes(String lang) => lang == 'ko' ? (notesKo ?? notesEn) : (notesEn ?? notesKo);

  /// The file name the installer is kept under (never taken from the URL).
  String get fileName => 'HumTrack-$version-$build-setup.exe';

  /// The feed, or null when anything about it is not as it must be.
  static UpdateInfo? parse(Object? json, {bool Function(Uri url) allow = updateHostAllowed}) {
    if (json is! Map || json['schema'] != 1) return null;
    final version = json['version'];
    final build = json['build'];
    final minBuild = json['min_build'];
    final rawUrl = json['url'];
    final hash = json['sha256'];
    final size = json['size'];
    if (version is! String || !RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,4}$').hasMatch(version)) return null;
    if (build is! int || build < 1) return null;
    if (minBuild != null && (minBuild is! int || minBuild < 1 || minBuild > build)) return null;
    if (rawUrl is! String || rawUrl.length > 300) return null;
    final url = Uri.tryParse(rawUrl);
    if (url == null || !allow(url) || !url.path.toLowerCase().endsWith('.exe')) return null;
    if (hash is! String || !RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(hash)) return null;
    if (size is! int || size < 1 || size > kUpdateMaxInstallerBytes) return null;
    String? notes(String key) {
      final v = json[key];
      if (v is! String) return null;
      final t = v.trim();
      return t.isEmpty || t.length > kUpdateMaxNotes ? null : t;
    }

    return UpdateInfo(
      version: version,
      build: build,
      minBuild: minBuild as int?,
      url: url,
      sha256: hash.toLowerCase(),
      size: size,
      notesKo: notes('notes_ko'),
      notesEn: notes('notes_en'),
    );
  }
}

/// Everything that touches the outside. Tests and QA put a stand-in here: no
/// network, no installer, and the program is not closed.
abstract class UpdateHost {
  /// This program's build number (null when the platform would not say).
  Future<int?> currentBuild();

  /// The feed's bytes. Throws when it could not be read.
  Future<List<int>> fetchFeed(Uri url);

  /// Where a downloaded installer is kept.
  Future<Directory> folder();

  /// Writes [url] into [file], telling [onProgress] how many bytes are there.
  /// Stops (and returns) once [cancelled] says so. Throws when it failed or
  /// when more than [limit] bytes came.
  Future<void> download(
    Uri url,
    File file, {
    required int limit,
    required void Function(int received) onProgress,
    required bool Function() cancelled,
  });

  /// Starts the installer and lets it go on by itself.
  Future<void> launch(File installer, List<String> args);

  /// Closes this program (the installer is waiting for that).
  void quit();
}

/// May a request for [from] be sent on to [to]? Only to an address that could
/// have been asked in the first place: hum-track.com over https, or the very
/// same server (the feed of an internal build on this PC).
bool updateRedirectAllowed(Uri from, Uri to) =>
    updateHostAllowed(to) ||
    (to.userInfo.isEmpty && to.scheme == from.scheme && to.host == from.host && to.port == from.port);

class _IoHost implements UpdateHost {
  const _IoHost();

  /// Says what is asking, and nothing about who.
  static const _userAgent = 'HumTrack-Updater (Windows)';

  /// GET [url], going along with at most three redirects and only to where
  /// [updateRedirectAllowed] says (the library's own following would go to
  /// any server, plain http included).
  static Future<HttpClientResponse> _get(
    HttpClient client,
    Uri url, {
    required Duration timeout,
    String? accept,
  }) async {
    var at = url;
    for (var hop = 0; ; hop++) {
      final request = await client.getUrl(at);
      request.followRedirects = false;
      if (accept != null) request.headers.set(HttpHeaders.acceptHeader, accept);
      final response = await request.close().timeout(timeout);
      if (!response.isRedirect) return response;
      final location = response.headers.value(HttpHeaders.locationHeader);
      await response.drain<void>();
      final next = location == null ? null : at.resolve(location);
      if (hop >= 3 || next == null || !updateRedirectAllowed(url, next)) {
        throw const HttpException('update: redirected to somewhere it may not go');
      }
      at = next;
    }
  }

  @override
  Future<int?> currentBuild() async {
    try {
      return int.tryParse((await PackageInfo.fromPlatform()).buildNumber);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<int>> fetchFeed(Uri url) async {
    final client =
        HttpClient()
          ..connectionTimeout = const Duration(seconds: 5)
          ..userAgent = _userAgent;
    try {
      final response = await _get(client, url, timeout: const Duration(seconds: 5), accept: 'application/json');
      if (response.statusCode != 200) {
        throw HttpException('update feed: HTTP ${response.statusCode}');
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 5))) {
        bytes.addAll(chunk);
        if (bytes.length > kUpdateMaxFeedBytes) {
          throw const HttpException('update feed: too large');
        }
      }
      return bytes;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<Directory> folder() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}${Platform.pathSeparator}updates');
  }

  @override
  Future<void> download(
    Uri url,
    File file, {
    required int limit,
    required void Function(int received) onProgress,
    required bool Function() cancelled,
  }) async {
    final client =
        HttpClient()
          ..connectionTimeout = const Duration(seconds: 10)
          ..userAgent = _userAgent;
    IOSink? sink;
    try {
      final response = await _get(client, url, timeout: const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw HttpException('update download: HTTP ${response.statusCode}');
      }
      if (response.contentLength > limit) {
        throw const HttpException('update download: larger than announced');
      }
      sink = file.openWrite();
      var received = 0;
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        if (cancelled()) return;
        received += chunk.length;
        if (received > limit) {
          throw const HttpException('update download: larger than announced');
        }
        sink.add(chunk);
        onProgress(received);
      }
    } finally {
      try {
        await sink?.flush();
        await sink?.close();
      } catch (_) {
        // the caller checks the file itself
      }
      client.close(force: true);
    }
  }

  @override
  Future<void> launch(File installer, List<String> args) async {
    await Process.start(installer.path, args, mode: ProcessStartMode.detached);
  }

  @override
  void quit() => exit(0);
}

/// The feed carries no signature of a key this program has.
class UpdateNotSigned implements Exception {
  const UpdateNotSigned();
  @override
  String toString() => 'the update feed is not signed by a known key';
}

enum UpdateStage { idle, downloading, verifying, starting, failed }

enum UpdateFailure {
  /// The file did not arrive.
  download,

  /// It arrived, but it is not the file the feed named. It was removed.
  damaged,

  /// It is good, but the installer did not start.
  start,
}

/// Was this feed signed by a key the program carries? ([feed]: its bytes as
/// they came; [signature]: the file beside it.)
typedef UpdateVerifier = bool Function(List<int> feed, List<int> signature);

class AppUpdate extends ChangeNotifier {
  AppUpdate({
    UpdateHost host = const _IoHost(),
    Uri? feed,
    bool Function(Uri url)? allow,
    UpdateVerifier? verifier,
    this.interval = const Duration(hours: 6),
    this.quitDelay = const Duration(milliseconds: 400),
  }) : _host = host,
       _feed = feed,
       _allow = allow,
       _verifier = verifier ?? verifyUpdateSignature;

  /// Where the signature of a feed is: the feed's own address + ".sig".
  static Uri signatureOf(Uri feed) => feed.replace(path: '${feed.path}.sig');

  static AppUpdate _instance = AppUpdate();
  static AppUpdate get instance => _instance;
  @visibleForTesting
  static set instance(AppUpdate value) => _instance = value;

  /// Only the Windows program updates itself (the phones' stores do that).
  static bool supported(TargetPlatform platform) => platform == TargetPlatform.windows;

  static const _environment = String.fromEnvironment(
    'APP_ENVIRONMENT',
    defaultValue: kReleaseMode ? 'production' : 'development',
  );

  final UpdateHost _host;
  final Uri? _feed;
  final bool Function(Uri url)? _allow;
  final UpdateVerifier _verifier;

  /// How often a running program asks again.
  final Duration interval;

  /// Between starting the installer and closing (the note on the screen is
  /// read, the installer gets going).
  final Duration quitDelay;

  int? _build;
  UpdateInfo? _info;
  bool _later = false;

  /// "Must update" is let go for this run: the update failed and the person
  /// chose to go on, or this very installer was started before and the
  /// program is still the old build (a feed that names the wrong build would
  /// otherwise install, restart and demand again without end).
  bool _waived = false;
  String? _startedHash;
  bool? _lastCheckOk;
  Future<bool>? _checking;
  Timer? _timer;
  bool _started = false;
  bool _disposed = false;

  UpdateStage _stage = UpdateStage.idle;
  UpdateFailure? _failure;
  int _received = 0;
  bool _cancelled = false;

  /// This program's build, once known.
  int? get currentBuild => _build;

  /// The newer build, when there is one.
  UpdateInfo? get available {
    final info = _info, build = _build;
    return info != null && build != null && info.build > build ? info : null;
  }

  /// This build may not go on without updating.
  bool get required {
    final info = available, min = info?.minBuild;
    return info != null && min != null && _build! < min && !_waived && info.sha256 != _startedHash;
  }

  /// After a failed update of a build that must update: may the person go on
  /// with this build for now? A feed or a download address that is wrong
  /// would otherwise keep everyone out of the program.
  bool get canWaive => required && _stage == UpdateStage.failed;

  /// Goes on with this build until the program is started again. The line
  /// over the song list stays.
  void waive() {
    if (!canWaive) return;
    _waived = true;
    _later = false;
    _stage = UpdateStage.idle;
    _failure = null;
    AppLog.instance.write('update', 'a required update could not be installed; going on with this build');
    notifyListeners();
  }

  /// The line over the song list.
  bool get showBanner => available != null && !_later && !required;

  bool get checking => _checking != null;

  /// How the last check went (null: not asked yet).
  bool? get lastCheckOk => _lastCheckOk;

  UpdateStage get stage => _stage;
  UpdateFailure? get failure => _failure;
  bool get busy =>
      _stage == UpdateStage.downloading ||
      _stage == UpdateStage.verifying ||
      _stage == UpdateStage.starting;

  /// 0…1 of the download.
  double get progress {
    final size = available?.size ?? 0;
    return size <= 0 ? 0 : (_received / size).clamp(0, 1).toDouble();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }

  /// The feed, who may serve the installer, and whether the feed must be
  /// signed. An internal build may be pointed at a feed on this PC
  /// (HUMTRACK_UPDATE_FEED, the one feed that needs no signature: the key is
  /// not on the PC of whoever tries a build), a public one never.
  ({Uri feed, bool Function(Uri) allow, bool signed}) _source() {
    final feed = _feed;
    if (feed != null) return (feed: feed, allow: _allow ?? updateHostAllowed, signed: true);
    // only the builds made for checking by hand ("internal") and debug runs:
    // a packaged build of any other name never reads the variable
    if (_environment == 'internal' || !kReleaseMode) {
      final raw = Platform.environment['HUMTRACK_UPDATE_FEED'];
      final local = raw == null ? null : Uri.tryParse(raw);
      if (local != null && _loopback(local)) {
        return (feed: local, allow: (u) => updateHostAllowed(u) || _loopback(u), signed: false);
      }
    }
    return (feed: Uri.parse(kUpdateFeedUrl), allow: updateHostAllowed, signed: true);
  }

  /// Asks once now and then every [interval]; clears installers of earlier
  /// updates. Returns at once (the answer comes behind).
  void start() {
    if (_started) return;
    _started = true;
    unawaited(_sweep().whenComplete(check));
    _timer = Timer.periodic(interval, (_) => unawaited(check()));
  }

  /// The note of which installer was started last (its SHA-256), kept across
  /// the restart the installer brings.
  static const startedNote = 'started.txt';

  Future<void> _sweep() async {
    try {
      final dir = await _host.folder();
      if (!await dir.exists()) return;
      await for (final entry in dir.list()) {
        if (entry is! File || busy) continue;
        if (entry.uri.pathSegments.last == startedNote) {
          final text = (await entry.readAsString()).trim().toLowerCase();
          if (RegExp(r'^[0-9a-f]{64}$').hasMatch(text)) _startedHash = text;
          continue;
        }
        await entry.delete();
      }
    } catch (_) {
      // an old installer left behind harms nothing
    }
  }

  /// Reads the feed. True when it answered (whether or not there is a newer
  /// build). Checks that overlap share one request.
  Future<bool> check() => _checking ??= _check().whenComplete(() {
    _checking = null;
    notifyListeners();
  });

  Future<bool> _check() async {
    Future.microtask(notifyListeners); // "checking…"
    try {
      _build ??= await _host.currentBuild();
      final source = _source();
      final bytes = await _host.fetchFeed(source.feed).timeout(const Duration(seconds: 12));
      if (bytes.length > kUpdateMaxFeedBytes) throw const FormatException('too large');
      if (source.signed) {
        // before a single field is believed: was it signed by a key this
        // program carries? (the website alone cannot say what gets installed)
        final signature = await _host.fetchFeed(signatureOf(source.feed)).timeout(const Duration(seconds: 12));
        if (!_verifier(bytes, signature)) throw const UpdateNotSigned();
      }
      final info = UpdateInfo.parse(jsonDecode(utf8.decode(bytes)), allow: source.allow);
      if (info == null) throw const FormatException('not a valid update feed');
      // while an installer of the known version is on its way, that stands
      if (!busy) {
        if (_info?.build != info.build) _later = false;
        _info = info;
      }
      _lastCheckOk = true;
      return true;
    } catch (e) {
      // what was known stays; nothing is shown for a failed check
      _lastCheckOk = false;
      if (e is UpdateNotSigned) {
        // a feed that is there but not ours: a mistake when publishing, or
        // someone else writing on the website. Worth knowing about either way.
        ObservabilityService.instance.report('update', e, null, hint: 'feed signature');
      } else {
        AppLog.instance.write('update', 'check failed: ${e.runtimeType}');
      }
      return false;
    }
  }

  /// "Later": the line is hidden until the program starts again (or a still
  /// newer build appears).
  void later() {
    if (_later) return;
    _later = true;
    notifyListeners();
  }

  /// "Close the program" of a build that must update.
  void quitProgram() => _host.quit();

  /// Stops the download.
  void cancel() {
    if (_stage == UpdateStage.downloading) _cancelled = true;
  }

  /// Back to the first page after a failure.
  void reset() {
    if (busy) return;
    _stage = UpdateStage.idle;
    _failure = null;
    notifyListeners();
  }

  void _set(UpdateStage stage, [UpdateFailure? failure]) {
    _stage = stage;
    _failure = failure;
    notifyListeners();
  }

  /// Downloads the installer, checks it, starts it and closes the program.
  Future<void> install() async {
    final info = available;
    if (info == null || busy) return;
    _cancelled = false;
    _received = 0;
    _set(UpdateStage.downloading);
    File? part;
    try {
      final dir = await _host.folder();
      await dir.create(recursive: true);
      final sep = Platform.pathSeparator;
      final file = File('${dir.path}$sep${info.fileName}');
      part = File('${file.path}.part');
      if (await part.exists()) await part.delete();
      var shown = 0;
      await _host.download(
        info.url,
        part,
        limit: info.size,
        cancelled: () => _cancelled,
        onProgress: (received) {
          _received = received;
          // a notice for every whole percent, not for every chunk
          final percent = info.size <= 0 ? 0 : received * 100 ~/ info.size;
          if (percent != shown) {
            shown = percent;
            notifyListeners();
          }
        },
      );
      if (_cancelled) {
        await _discard(part);
        _set(UpdateStage.idle);
        return;
      }
      _set(UpdateStage.verifying);
      final good =
          await part.exists() &&
          await part.length() == info.size &&
          (await sha256.bind(part.openRead()).first).toString() == info.sha256;
      if (!good) {
        await _discard(part);
        AppLog.instance.write('update', 'the downloaded installer is not the announced file');
        _set(UpdateStage.failed, UpdateFailure.damaged);
        return;
      }
      if (await file.exists()) await file.delete();
      final installer = await part.rename(file.path);
      try {
        await File('${dir.path}$sep$startedNote').writeAsString(info.sha256, flush: true);
      } catch (_) {
        // without the note a wrong feed can ask again; the update itself goes on
      }
      _set(UpdateStage.starting);
      try {
        await _host.launch(installer, kUpdateInstallerArgs);
      } catch (e, st) {
        ObservabilityService.instance.report('update', e, st, hint: 'installer did not start');
        _set(UpdateStage.failed, UpdateFailure.start);
        return;
      }
      AppLog.instance.write('update', 'installer started for ${info.version}+${info.build}');
      await Future<void>.delayed(quitDelay);
      _host.quit();
    } catch (e, st) {
      if (part != null) await _discard(part);
      ObservabilityService.instance.report('update', e, st, hint: 'update download failed');
      _set(UpdateStage.failed, UpdateFailure.download);
    }
  }

  Future<void> _discard(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // swept the next time the program starts
    }
  }
}
