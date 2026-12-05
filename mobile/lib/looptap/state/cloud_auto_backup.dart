// biz-001 D (WO-09, docs/specs/biz/biz-001-desktop-subscription.md):
// automatic cloud backup on Windows.
//
// ui-026 B (PWO-07): and on phones, in a build with
// HUMTRACK_CLOUD_AUTO_PHONE (default off: the privacy policy has to say so
// first). There: on Wi-Fi only unless the user says otherwise (a song that
// has to wait says so), and an upload cut off by the app going to the
// background waits and starts over when the app is back (nothing is
// uploaded behind the user's back).
//
// Signed in on a Pro account, every song that was saved and then stayed
// unchanged for [quiet] is uploaded — one at a time, recordings and "my
// sounds" included — through the same backup-contract-1 calls as the manual
// "Back up to cloud" (state/cloud_backup.dart). What was uploaded is known
// from the song's own save time kept in its cloud link ([CloudLink.songAt]),
// so nothing is uploaded twice, also after a restart.
//
// A song the cloud has a newer version of (edited on another device) is never
// overwritten: it waits for the user ("get it as a new song"). A song whose
// cloud copy was deleted is not uploaded again by itself (ui-026 D).
//
// Nothing happens (no icon, no switch, no request) unless: Windows, a build
// with HUMTRACK_CLOUD_BACKUP and (2026-12-05) HUMTRACK_CLOUD_AUTO_PC, signed
// in, Pro, a server with the cloud feature, and the account window's switch.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;

import '../../audio/network_kind.dart';
import '../../services/iap_types.dart' show usesWebCheckout;
import '../models/loop_models.dart';
import 'cloud_backup.dart';
import 'loop_prefs.dart';
import 'loop_store.dart';
import '../../services/observability_service.dart';

/// This build has the cloud backup feature (HUMTRACK_CLOUD_BACKUP).
bool get cloudBackupBuilt => CloudAutoBackup.debugBuilt ?? kCloudBackupEnabled;

enum CloudAutoState {
  /// Changed; will upload once it stayed unchanged for a while.
  waiting,
  uploading,

  /// The cloud has this version.
  done,

  /// Could not be uploaded (see [CloudAutoBackup.errorOf]); "try again".
  failed,

  /// The cloud has a newer version from another device: not overwritten.
  changedElsewhere,

  /// ui-026 D: its cloud copy was deleted; not uploaded again by itself
  /// ("upload to cloud" on the song's menu keeps it there again).
  notKept,

  /// ui-026 B (phones): "upload on Wi-Fi only" is on and the phone is not on
  /// Wi-Fi (or would not say): it goes up once Wi-Fi is there.
  waitingWifi,
}

class _Lifecycle with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => CloudAutoBackup.instance._lifecycle(state);
}

class CloudAutoBackup extends ChangeNotifier {
  CloudAutoBackup._();
  static final CloudAutoBackup instance = CloudAutoBackup._();

  /// Tests / QA: the build flag.
  @visibleForTesting
  static bool? debugBuilt;

  /// How long a saved song must stay unchanged before it is uploaded.
  static Duration quiet = const Duration(seconds: 30);

  /// After a connection failure: when to try once more by itself.
  static Duration retryAfter = const Duration(minutes: 5);

  /// ui-026 B: this build may run the automatic backup on phones
  /// (HUMTRACK_CLOUD_AUTO_PHONE). Off until the privacy policy says that
  /// songs, recordings and sounds go up by themselves.
  static const bool _phoneAutoBuilt = bool.fromEnvironment('HUMTRACK_CLOUD_AUTO_PHONE');
  static bool get phoneAutoBuilt => debugPhoneAuto ?? _phoneAutoBuilt;

  /// Tests / QA: the phone build switch.
  @visibleForTesting
  static bool? debugPhoneAuto;

  /// (2026-12-05) this build may run the automatic backup on Windows
  /// (HUMTRACK_CLOUD_AUTO_PC). Off, as on phones, until the privacy policy
  /// says so: the one in force from 2026-12-07 says a song is stored when
  /// the user picks it and is "not synchronised by itself". Backing a song
  /// up by hand and getting songs stay (HUMTRACK_CLOUD_BACKUP).
  static const bool _pcAutoBuilt = bool.fromEnvironment('HUMTRACK_CLOUD_AUTO_PC');
  static bool get pcAutoBuilt => debugPcAuto ?? _pcAutoBuilt;

  /// Tests / QA: the Windows build switch.
  @visibleForTesting
  static bool? debugPcAuto;

  /// ui-026 B: while songs wait for Wi-Fi, how often the connection is
  /// looked at again.
  static Duration wifiRecheck = const Duration(seconds: 30);

  LoopStore? _store;
  CloudBackupApi? Function()? _apiOf;

  /// The account the states below belong to.
  String? _owner;

  /// The server has the cloud feature for this account (null: not known).
  bool? _serverHasIt;

  final Map<String, CloudAutoState> _states = {};
  final Map<String, Object> _errors = {};
  final Map<String, CloudConflict> _conflicts = {};
  final Map<String, Timer> _timers = {};

  /// Song id → the save time this object has already taken care of.
  final Map<String, int> _seen = {};
  final List<String> _queue = [];
  bool _working = false, _refreshing = false, _again = false;
  String? _lastSignature;
  Timer? _retry;

  /// Starts watching [store]. [api] gives the cloud API for the account
  /// signed in now (null when signed out).
  void attach(LoopStore store, {required CloudBackupApi? Function() api}) {
    detach();
    _store = store;
    _apiOf = api;
    store.addListener(_changed);
    LoopPrefs.instance.cloudAutoBackup.addListener(_changed);
    CloudNotKept.changes.addListener(_forced);
    LoopPrefs.instance.cloudWifiOnly.addListener(_retryWifi);
    if (_phone && !_observing) {
      WidgetsBinding.instance.addObserver(_life);
      _observing = true;
    }
    _changed();
  }

  void detach() {
    _store?.removeListener(_changed);
    LoopPrefs.instance.cloudAutoBackup.removeListener(_changed);
    CloudNotKept.changes.removeListener(_forced);
    LoopPrefs.instance.cloudWifiOnly.removeListener(_retryWifi);
    if (_observing) {
      WidgetsBinding.instance.removeObserver(_life);
      _observing = false;
    }
    _background = false;
    _store = null;
    _apiOf = null;
    _forget(account: true);
  }

  static bool get _phone =>
      defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
  static bool get _platform =>
      (usesWebCheckout(defaultTargetPlatform) && pcAutoBuilt) || (_phone && phoneAutoBuilt);

  final _Lifecycle _life = _Lifecycle();
  bool _observing = false;

  /// The app is in the background (phones).
  bool _background = false;

  /// The app went to the background while the upload that is running now
  /// was on its way.
  bool _cutOff = false;

  /// Songs whose upload was cut off by the app going to the background:
  /// they start over when the app is back.
  final Set<String> _interrupted = {};
  Timer? _wifiTimer;
  static int _at(Song song) => song.updatedAt?.millisecondsSinceEpoch ?? 0;

  /// The account window shows the switch.
  bool get offered => _debugOffered ?? (_eligible && _serverHasIt == true);

  bool? _debugOffered;

  /// ui-026 A (phones): the automatic backup could run here but the account
  /// is not Pro: the account window shows the row with a PRO mark.
  bool get teaser {
    final debug = _debugTeaser;
    if (debug != null) return debug;
    final store = _store;
    return store != null && _phone && cloudBackupBuilt && _platform && store.isSignedIn && !store.proActive;
  }

  bool? _debugTeaser;

  /// ui-026 B: how many songs wait for Wi-Fi.
  int get waitingWifi => _states.values.where((s) => s == CloudAutoState.waitingWifi).length;

  /// ui-026 B: the app went to the background / came back (phones).
  void _lifecycle(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.hidden || AppLifecycleState.detached:
        _background = true;
        _cutOff = true;
      case AppLifecycleState.resumed:
        if (!_background) return;
        _background = false;
        // what was cut off starts over; what waits for Wi-Fi looks again
        for (final id in _interrupted.toList()) {
          if (_states[id] == CloudAutoState.waiting) _schedule(id, Duration.zero);
        }
        _interrupted.clear();
        _retryWifi();
        unawaited(refresh(force: true));
      case AppLifecycleState.inactive:
        break;
    }
  }

  /// Tests: the app's lifecycle.
  @visibleForTesting
  void debugLifecycle(AppLifecycleState state) => _lifecycle(state);

  /// The songs that wait for Wi-Fi look at the connection again (the timer,
  /// the app coming back, "Wi-Fi only" turned off).
  void _retryWifi() {
    _wifiTimer?.cancel();
    _wifiTimer = null;
    for (final e in _states.entries.toList()) {
      if (e.value == CloudAutoState.waitingWifi) _schedule(e.key, Duration.zero);
    }
  }

  /// Tests / QA: what "get it as a new song" does (the real one downloads
  /// the cloud's version and uploads this PC's as a copy of its own).
  @visibleForTesting
  static Future<Song> Function(String songId)? debugTake;

  /// Tests / QA: puts states on screen without a cloud behind them.
  @visibleForTesting
  void debugShow({
    bool offered = true,
    bool? teaser,
    Map<String, CloudAutoState> states = const {},
    Map<String, Object> errors = const {},
    Map<String, CloudConflict> conflicts = const {},
  }) {
    _debugOffered = offered;
    _debugTeaser = teaser;
    _states
      ..clear()
      ..addAll(states);
    _errors
      ..clear()
      ..addAll(errors);
    _conflicts
      ..clear()
      ..addAll(conflicts);
    notifyListeners();
  }

  /// Songs are uploaded by themselves right now.
  bool get active => offered && LoopPrefs.instance.cloudAutoBackup.value;

  bool get _eligible {
    final store = _store;
    return store != null && cloudBackupBuilt && _platform && store.isSignedIn && store.proActive;
  }

  CloudAutoState? stateOf(String songId) => active ? _states[songId] : null;
  Object? errorOf(String songId) => _errors[songId];

  /// How many songs are in each state (the account window's status line).
  /// (songs that are not kept in the cloud are not counted)
  ({int total, int done, int working, int failed, int elsewhere}) get counts {
    var done = 0, working = 0, failed = 0, elsewhere = 0;
    for (final s in _states.values) {
      switch (s) {
        case CloudAutoState.done:
          done++;
        case CloudAutoState.waiting || CloudAutoState.uploading || CloudAutoState.waitingWifi:
          working++;
        case CloudAutoState.failed:
          failed++;
        case CloudAutoState.changedElsewhere:
          elsewhere++;
        case CloudAutoState.notKept:
          break;
      }
    }
    return (total: done + working + failed + elsewhere, done: done, working: working, failed: failed, elsewhere: elsewhere);
  }

  void _changed() => unawaited(refresh());

  /// (a song became "not kept in the cloud", or kept again: the songs are
  /// the same, so look regardless)
  void _forced() => unawaited(refresh(force: true));

  void _forget({bool account = false}) {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    _retry?.cancel();
    _retry = null;
    _wifiTimer?.cancel();
    _wifiTimer = null;
    _interrupted.clear();
    _queue.clear();
    _states.clear();
    _errors.clear();
    _conflicts.clear();
    _seen.clear();
    _lastSignature = null;
    if (account) {
      _owner = null;
      _serverHasIt = null;
    }
  }

  /// Looks at the account and the songs again and schedules what changed.
  Future<void> refresh({bool force = false}) async {
    if (_refreshing) {
      _again = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _again = false;
        await _refresh(force: force);
      } while (_again);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _refresh({required bool force}) async {
    final store = _store;
    if (store == null) return;
    final api = _eligible ? _apiOf?.call() : null;
    if (api == null) {
      if (_owner != null || _states.isNotEmpty) {
        _forget(account: true);
        notifyListeners();
      }
      return;
    }
    if (api.owner != _owner) {
      _forget(account: true);
      _owner = api.owner;
    }
    if (_serverHasIt == null) {
      try {
        await api.usage();
        _serverHasIt = true;
      } on CloudAccountChanged {
        return;
      } on CloudFailed {
        // no connection right now: ask again later
        _retry ??= Timer(retryAfter, () {
          _retry = null;
          _changed();
        });
        return;
      } on CloudException {
        _serverHasIt = false; // no cloud feature here / not Pro for the server
      } catch (e) {
        debugPrint('[cloud-auto] not known: ${e.runtimeType}');
        return;
      }
      notifyListeners();
    }
    if (!active) {
      if (_states.isNotEmpty) {
        final owner = _owner, has = _serverHasIt;
        _forget();
        _owner = owner;
        _serverHasIt = has;
        notifyListeners();
      }
      return;
    }
    final songs = store.songs;
    final signature = '${api.owner}|${[for (final s in songs) '${s.id}:${_at(s)}'].join(',')}';
    if (!force && signature == _lastSignature) return;
    final links = await CloudLinks.load(api.owner);
    final off = await CloudNotKept.load(api.owner);
    if (_owner != api.owner || !active) return;
    _lastSignature = signature;
    final ids = <String>{};
    for (final song in songs) {
      ids.add(song.id);
      final at = _at(song);
      if (off.contains(song.id)) {
        // ui-026 D: its cloud copy was deleted: left alone
        _seen[song.id] = at;
        _timers.remove(song.id)?.cancel();
        _queue.remove(song.id);
        _errors.remove(song.id);
        _conflicts.remove(song.id);
        _states[song.id] = CloudAutoState.notKept;
        continue;
      }
      if (_states[song.id] == CloudAutoState.notKept) {
        // kept again: as a song never looked at
        _states.remove(song.id);
        _seen.remove(song.id);
      }
      if (links[song.id]?.songAt == at) {
        _seen[song.id] = at;
        _timers.remove(song.id)?.cancel();
        if (_states[song.id] != CloudAutoState.uploading) {
          _states[song.id] = CloudAutoState.done;
          _errors.remove(song.id);
          _conflicts.remove(song.id);
        }
        continue;
      }
      if (_seen[song.id] == at && _states[song.id] != null) continue; // this version is taken care of
      _seen[song.id] = at;
      _errors.remove(song.id);
      _conflicts.remove(song.id);
      if (_states[song.id] != CloudAutoState.uploading) _states[song.id] = CloudAutoState.waiting;
      _schedule(song.id, quiet);
    }
    for (final id in _states.keys.toList()) {
      if (ids.contains(id)) continue; // deleted here: its cloud copy stays
      _states.remove(id);
      _errors.remove(id);
      _conflicts.remove(id);
      _seen.remove(id);
      _timers.remove(id)?.cancel();
      _queue.remove(id);
    }
    notifyListeners();
  }

  void _schedule(String songId, Duration delay) {
    _timers.remove(songId)?.cancel();
    _queue.remove(songId);
    _timers[songId] = Timer(delay, () {
      _timers.remove(songId);
      if (!_queue.contains(songId)) _queue.add(songId);
      unawaited(_pump());
    });
  }

  Future<void> _pump() async {
    if (_working) return;
    _working = true;
    try {
      while (_queue.isNotEmpty) {
        final id = _queue.removeAt(0);
        await _upload(id);
      }
    } finally {
      _working = false;
    }
  }

  Future<void> _upload(String songId) async {
    final store = _store;
    final api = active ? _apiOf?.call() : null;
    if (store == null || api == null || api.owner != _owner) return;
    final song = store.songs.where((s) => s.id == songId).firstOrNull;
    if (song == null || _states[songId] == CloudAutoState.notKept) return;
    final at = _at(song);
    // ui-026 B (phones): on Wi-Fi only, unless the user said otherwise. A
    // connection the phone would not name is not Wi-Fi.
    if (_phone && LoopPrefs.instance.cloudWifiOnly.value) {
      final kind = await networkKind();
      if (_owner != api.owner || !_states.containsKey(songId) || !active) return;
      if (kind != NetworkKind.wifi) {
        _states[songId] = CloudAutoState.waitingWifi;
        _wifiTimer ??= Timer(wifiRecheck, _retryWifi);
        notifyListeners();
        return;
      }
    }
    _cutOff = _background;
    _states[songId] = CloudAutoState.uploading;
    notifyListeners();

    // changed again while this went up: the timer of the newer version
    // uploads it; until then it is "waiting"
    void settle(CloudAutoState state) {
      if (_owner != api.owner || !_states.containsKey(songId)) return;
      _states[songId] = _seen[songId] == at ? state : CloudAutoState.waiting;
    }

    try {
      try {
        await backupSong(api, song, includeAudio: true);
      } on CloudConflict catch (c) {
        if (c.cloud != null) {
          // a newer version from another device: never overwritten
          if (_owner == api.owner && _states.containsKey(songId)) {
            _conflicts[songId] = c;
            _states[songId] = CloudAutoState.changedElsewhere;
          }
          return;
        }
        // ui-026 D: the cloud copy was deleted (on another device): the
        // song is not uploaded again by itself
        await CloudLinks.put(api.owner, songId, null);
        await CloudNotKept.add(api.owner, [songId]);
        if (_owner == api.owner && _states.containsKey(songId)) {
          _states[songId] = CloudAutoState.notKept;
        }
        return;
      }
      settle(CloudAutoState.done);
    } on CloudAccountChanged {
      // the listener on the store starts over for the new account
    } on CloudUnavailable {
      _serverHasIt = false;
      _forget();
    } catch (e, st) {
      debugPrint('[cloud-auto] upload failed: ${e.runtimeType}');
      ObservabilityService.instance.report('cloud', e, st, hint: 'automatic backup', send: e is CloudFailed || e is! CloudException);
      if (_owner == api.owner && _states.containsKey(songId) && _phone && _cutOff && e is CloudFailed) {
        // ui-026 B: cut off by the app going to the background: not a
        // failure. It waits, and starts over when the app is back.
        _states[songId] = CloudAutoState.waiting;
        _interrupted.add(songId);
        if (!_background) _schedule(songId, Duration.zero);
      } else if (_owner == api.owner && _states.containsKey(songId)) {
        _errors[songId] = e;
        settle(CloudAutoState.failed);
        if (e is CloudFailed) {
          _retry ??= Timer(retryAfter, () {
            _retry = null;
            for (final id in [
              for (final s in _states.entries)
                if (s.value == CloudAutoState.failed && _errors[s.key] is CloudFailed) s.key,
            ]) {
              retry(id);
            }
          });
        }
      }
    } finally {
      notifyListeners();
    }
  }

  /// "Try again" on a song that could not be uploaded.
  void retry(String songId) {
    if (_states[songId] != CloudAutoState.failed) return;
    _errors.remove(songId);
    _states[songId] = CloudAutoState.waiting;
    notifyListeners();
    _schedule(songId, Duration.zero);
  }

  /// ui-026 D: "upload to cloud" on a song that is not kept there: it is
  /// kept again, and goes up now.
  Future<void> keep(String songId) async {
    final owner = _owner;
    if (owner == null) return;
    await CloudNotKept.remove(owner, songId);
    await refresh(force: true);
    if (_states[songId] == CloudAutoState.waiting) _schedule(songId, Duration.zero);
  }

  /// The cloud's newer version of [songId] (for the "changed on another
  /// device" window); null when there is none.
  CloudCopy? elsewhereOf(String songId) => _conflicts[songId]?.cloud;

  /// "Get it as a new song": the other device's version arrives as a new
  /// song here, and this PC's song goes on as a cloud copy of its own.
  /// Nothing is overwritten. Returns the new song.
  Future<Song> takeElsewhere(String songId) async {
    final take = debugTake;
    if (take != null) {
      final taken = await take(songId);
      _conflicts.remove(songId);
      _states[songId] = CloudAutoState.done;
      notifyListeners();
      return taken;
    }
    final store = _store;
    final api = _apiOf?.call();
    final conflict = _conflicts[songId];
    final cloud = conflict?.cloud;
    final song = store?.songs.where((s) => s.id == songId).firstOrNull;
    if (store == null || api == null || conflict == null || cloud == null || song == null) {
      throw const CloudFailed('nothing to take');
    }
    final taken = await restoreCopy(api, store, cloud);
    _conflicts.remove(songId);
    _states[songId] = CloudAutoState.uploading;
    notifyListeners();
    final at = _at(song);
    try {
      await backupAsNewCopy(api, song, includeAudio: true);
      if (_states.containsKey(songId)) {
        _states[songId] = _seen[songId] == at ? CloudAutoState.done : CloudAutoState.waiting;
      }
    } catch (e) {
      // the other device's song is here; this PC's own copy goes up later
      if (_states.containsKey(songId)) {
        _errors[songId] = e;
        _states[songId] = CloudAutoState.failed;
      }
    } finally {
      notifyListeners();
    }
    return taken.song;
  }

  @visibleForTesting
  void debugReset() {
    detach();
    _debugOffered = null;
    _debugTeaser = null;
    _working = false;
    _refreshing = false;
    _again = false;
  }
}
