// biz-001 C (WO-09, docs/specs/biz/biz-001-desktop-subscription.md): one free
// export per account.
//
// A free account may export once. It is counted on the server per account
// (GET / POST /account/free-export), so it needs a signed-in account and the
// internet. The export panel asks when it opens; the use is recorded only
// after the file was made (a failed or cancelled export costs nothing). When
// the record could not be sent it is kept here (preferences) and sent again
// the next time the panel asks — until then this PC already treats the free
// export as used.
//
// A server that does not know the routes yet, no internet, or a build
// without sign-in all read as [FreeExportState.unknown]: the panel then does
// what it did before (the subscription window). Signed out, the server is
// first asked whether it counts free exports at all, so "sign in to export
// once for free" is never promised by a server that could not keep it.
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../looptap/state/loop_prefs.dart';
import '../main.dart' show engineApi;
import 'auth_service.dart';

enum FreeExportState {
  /// Nobody is signed in (and the server counts free exports): sign in to
  /// use it.
  signedOut,

  /// Could not be asked (no internet, no such route yet, no sign-in in this
  /// build).
  unknown,

  /// This account still has its free export.
  available,

  /// This account used it.
  used,
}

/// What the server is asked. Tests and QA put a stand-in here (no network).
abstract class FreeExportServer {
  /// Whether the server counts free exports at all — asked without an
  /// account. Throws when the server could not be reached.
  Future<bool> offered();

  /// Whether the signed-in account still has its free export. Throws when
  /// the server could not say.
  Future<bool> available();

  /// Records the use ([type]: 'wav', 'mp3', 'midi' or 'stems'). Throws when
  /// it was not recorded. Recording twice is harmless.
  Future<void> record(String type);
}

class _HttpServer implements FreeExportServer {
  const _HttpServer();
  static const _path = '/account/free-export';

  // the global dio carries the signed-in account's bearer token
  Options get _options =>
      Options(validateStatus: (_) => true, receiveTimeout: const Duration(seconds: 8));

  @override
  Future<bool> offered() async {
    // no account, no token: a server that has the route refuses (401), one
    // that does not has no such page (404)
    final r = await engineApi.dio.get<dynamic>(_path, options: _options);
    return r.statusCode == 401 || r.statusCode == 200;
  }

  @override
  Future<bool> available() async {
    final r = await engineApi.dio.get<Map<String, dynamic>>(_path, options: _options);
    final available = r.data?['available'];
    if (r.statusCode != 200 || available is! bool) {
      throw StateError('free export: HTTP ${r.statusCode}');
    }
    return available;
  }

  @override
  Future<void> record(String type) async {
    final platform = switch (defaultTargetPlatform) {
      TargetPlatform.windows => 'windows',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.linux => 'linux',
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => null,
    };
    final r = await engineApi.dio.post<Map<String, dynamic>>(
      _path,
      data: {'export_type': type, if (platform != null) 'platform': platform},
      options: _options,
    );
    if (r.statusCode != 200 || r.data?['available'] != false) {
      throw StateError('free export: HTTP ${r.statusCode}');
    }
  }
}

class FreeExport {
  FreeExport._();
  static final FreeExport instance = FreeExport._();

  /// Tests / QA: the server.
  @visibleForTesting
  static FreeExportServer? debugServer;

  /// Tests / QA: who is signed in (the real answer is the auth service's).
  @visibleForTesting
  static ({bool enabled, String? userId}) Function()? debugAccount;

  FreeExportServer get _server => debugServer ?? const _HttpServer();

  ({bool enabled, String? userId}) get _account =>
      debugAccount?.call() ??
      (enabled: AuthService.instance.enabled, userId: AuthService.instance.current.userId);

  /// The last answer per account, so a panel opened again shows it at once.
  final Map<String, FreeExportState> _last = {};

  /// The server counts free exports (learnt once per run).
  bool _offered = false;

  /// What is known right now without asking (null: not asked yet for the
  /// signed-in account).
  FreeExportState? get known {
    final account = _account;
    if (!account.enabled) return FreeExportState.unknown;
    final uid = account.userId;
    if (uid == null) return _offered ? FreeExportState.signedOut : FreeExportState.unknown;
    if (LoopPrefs.instance.freeExportPending.containsKey(uid)) return FreeExportState.used;
    return _last[uid];
  }

  /// Asks the server about the signed-in account.
  Future<FreeExportState> check() async {
    final account = _account;
    if (!account.enabled) return FreeExportState.unknown;
    final uid = account.userId;
    if (uid == null) {
      if (!_offered) {
        try {
          _offered = await _server.offered();
        } catch (e) {
          debugPrint('[free-export] offer not known: ${e.runtimeType}');
        }
        // signed in while that was asked: ask about the account
        if (_account.userId != null) return check();
      }
      return _offered ? FreeExportState.signedOut : FreeExportState.unknown;
    }
    final pending = LoopPrefs.instance.freeExportPending[uid];
    if (pending != null) {
      // made earlier, not recorded yet: used here, and tell the server now
      unawaited(_send(uid, pending));
      return _last[uid] = FreeExportState.used;
    }
    try {
      final available = await _server.available();
      // another account signed in while the answer was on its way
      if (_account.userId != uid) return FreeExportState.unknown;
      _offered = true;
      return _last[uid] = available ? FreeExportState.available : FreeExportState.used;
    } catch (e) {
      debugPrint('[free-export] check failed: ${e.runtimeType}');
      return FreeExportState.unknown;
    }
  }

  /// The signed-in account's free export was just used ([type]: what was
  /// made). Remembered here first (at once; the preferences file is written
  /// behind), then sent to the server.
  void markUsed(String type) {
    final uid = _account.userId;
    if (uid == null) return;
    _last[uid] = FreeExportState.used;
    unawaited(LoopPrefs.instance.setFreeExportPending(uid, type));
    unawaited(_send(uid, type));
  }

  Future<void> _send(String uid, String type) async {
    // only as that account: the request carries the signed-in account's token
    if (_account.userId != uid) return;
    try {
      await _server.record(type);
      unawaited(LoopPrefs.instance.setFreeExportPending(uid, null));
    } catch (e) {
      debugPrint('[free-export] record not sent (kept for later): ${e.runtimeType}');
    }
  }

  @visibleForTesting
  void debugReset() {
    _last.clear();
    _offered = false;
  }
}
