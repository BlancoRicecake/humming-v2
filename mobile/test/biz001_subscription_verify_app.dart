// QA-only Windows verification entry point for biz-001 A, C and D (WO-09:
// the Windows subscription window, the PRO button, the account window, the
// "could not check your subscription" strip; the export panel's one free
// export per account; the automatic cloud backup's marks, window and switch
// — its states are put on screen directly, nothing is uploaded;
// docs/specs/biz/biz-001-desktop-subscription.md).
// Never part of the product build.
//
// Starts the real app's services in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written), then shows the real
// song list over a stand-in account store, so every account state can be put
// on screen: nobody is signed in, no server is asked about a subscription, no
// browser is opened, nothing is paid; the free export's server, the save
// window and the render are stand-ins too (no file is made). Through the widgets' own callbacks (not
// OS mouse / keyboard input) it captures the windows with the real fonts (ko,
// en) into BIZ001_ROOT/captures with native-verification.json.
//
// Build: flutter build windows --debug --no-pub -t test/biz001_subscription_verify_app.dart
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/app.dart' show rootMessengerKey;
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/cloud_auto_backup.dart';
import 'package:humming/looptap/state/cloud_backup.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/sheets/account_sheet.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/free_export.dart';
import 'package:humming/services/iap_types.dart';
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'BIZ001_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\biz-001\verify',
);

String _inside(String path) {
  final full = p.normalize(p.absolute(path));
  if (!p.isWithin(p.normalize(_workspace), full)) {
    throw StateError('QA path escapes $_workspace: $path -> $full');
  }
  return full;
}

class _QaPathProvider extends PathProviderPlatform {
  _QaPathProvider(this.dirs);
  final Map<String, String> dirs;
  @override
  Future<String?> getApplicationDocumentsPath() async => dirs['documents'];
  @override
  Future<String?> getApplicationSupportPath() async => dirs['support'];
  @override
  Future<String?> getApplicationCachePath() async => dirs['cache'];
  @override
  Future<String?> getTemporaryPath() async => dirs['temp'];
  @override
  Future<String?> getLibraryPath() async => dirs['library'];
  @override
  Future<String?> getDownloadsPath() async => dirs['downloads'];
  @override
  Future<String?> getExternalStoragePath() async => dirs['documents'];
  @override
  Future<List<String>?> getExternalCachePaths() async => [dirs['cache']!];
  @override
  Future<List<String>?> getExternalStoragePaths({StorageDirectory? type}) async => [dirs['documents']!];
}

/// No sound: the count-in clicks and the melody are not played.
class _SilentMidi implements MidiPro {
  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

/// Global rect of the first render box matching [test].
Rect? _rectWhere(bool Function(Element e) test) {
  Rect? result;
  void visit(Element e) {
    if (result != null) return;
    if (test(e)) {
      final box = e.renderObject;
      if (box is RenderBox && box.hasSize) {
        result = box.localToGlobal(Offset.zero) & box.size;
        return;
      }
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
}

Rect? rectOf(String key) => _rectWhere((e) => e.widget.key == ValueKey(key));

Element? elementNamed(String name) {
  Element? found;
  void visit(Element e) {
    if (found != null) return;
    if (e.widget.runtimeType.toString() == name) {
      found = e;
      return;
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return found;
}

/// The tap / press callback under [key]: a GestureDetector's onTap, an
/// InkResponse's onTap or a button's onPressed (the first one found).
VoidCallback? tapOf(String key) {
  VoidCallback? found;
  void visit(Element e) {
    if (found != null) return;
    final w = e.widget;
    if (w is GestureDetector && w.onTap != null) found = w.onTap;
    if (w is InkResponse && w.onTap != null) found = w.onTap;
    if (w is ButtonStyleButton && w.onPressed != null) found = w.onPressed;
    if (found == null) e.visitChildren(visit);
  }

  void start(Element e) {
    if (found != null) return;
    if (e.widget.key == ValueKey(key)) {
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found;
}

String textsUnder(String key) {
  final found = <String>[];
  void visit(Element e) {
    final w = e.widget;
    if (w is Text && w.data != null) found.add(w.data!);
    e.visitChildren(visit);
  }

  var done = false;
  void start(Element e) {
    if (done) return;
    if (e.widget.key == ValueKey(key)) {
      done = true;
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found.join('|');
}

/// A stand-in for the server's count of free exports (no network).
class _FreeServer implements FreeExportServer {
  bool left = true;
  int asks = 0;
  final recorded = <String>[];

  @override
  Future<bool> offered() async => true;

  @override
  Future<bool> available() async {
    asks++;
    return left;
  }

  @override
  Future<void> record(String type) async {
    recorded.add(type);
    left = false;
  }
}

/// A stand-in for the account: what the server would say, set from here.
class _Account extends LoopStore {
  bool signedIn = false;
  bool pro = false;
  String? status, product, storeName;
  DateTime? renews, lapsed, checked;
  int? daysLeft;
  bool offlineGone = false;
  int refreshes = 0;
  bool refreshOk = true;
  void Function(_Account a)? onRefresh;

  @override
  bool get loaded => true;
  @override
  bool get proActive => pro;
  @override
  String? get proStatus => status;
  @override
  String? get proProductId => product;
  @override
  String? get proStore => storeName;
  @override
  DateTime? get proRenewsAt => renews;
  @override
  DateTime? get proLapsedAt => pro ? null : lapsed;
  @override
  bool get proLapsedWasTrial => false;
  @override
  DateTime? get proCheckedAt => checked;
  @override
  bool get proUnverified => daysLeft != null;
  @override
  int? get proOfflineDaysLeft => daysLeft;
  @override
  bool get proOfflineLapsed => offlineGone;
  @override
  bool get iapEnabled => false;
  @override
  bool get isSignedIn => signedIn;
  @override
  Map<String, String>? get user =>
      signedIn ? const {'name': 'me', 'email': 'me@example.com', 'provider': 'Google'} : null;
  @override
  Future<void> loadProducts() async {}
  @override
  Future<bool> signInWith(String provider) async => false;
  @override
  Future<void> signOut() async {
    signedIn = false;
    pro = false;
    notifyListeners();
  }

  @override
  Future<bool> refreshSubscription() async {
    refreshes++;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    onRefresh?.call(this);
    notifyListeners();
    return refreshOk;
  }

  void set(void Function(_Account a) f) {
    f(this);
    notifyListeners();
  }

  void free() => set((a) {
    a
      ..pro = false
      ..status = null
      ..product = null
      ..storeName = null
      ..renews = null
      ..lapsed = null
      ..daysLeft = null
      ..offlineGone = false
      ..refreshOk = true
      ..onRefresh = null;
  });
}

Future<void> main() async {
  final root = _inside(_root);
  final dirs = {
    for (final name in ['documents', 'support', 'cache', 'temp', 'library', 'downloads']) name: _inside(p.join(root, 'data', name)),
  };
  for (final d in dirs.values) {
    await Directory(d).create(recursive: true);
  }
  final sysTemp = p.normalize(p.absolute(Directory.systemTemp.path));
  if (!p.isWithin(p.normalize(_workspace), sysTemp)) {
    throw StateError('Set TMP/TEMP inside $_workspace before launching (currently $sysTemp), e.g. ${dirs['temp']}');
  }
  PathProviderPlatform.instance = _QaPathProvider(dirs);
  SharedPreferences.setMockInitialValues({}); // never the user's AppData file
  LoopStorage.rootOverride = Directory(dirs['documents']!);
  SynthEngine().debugUseMidiPro(_SilentMidi(), loadedSfId: 1); // no sound
  final opened = <String>[];
  AccountHost.openUrl = (url) async => opened.add(url.toString()); // no browser
  // the export panel: no save window, no render, no file manager
  var saveAsks = 0;
  ExportHost.pickFile = ({required suggestedName, required typeLabel, required extension, initialDirectory}) async {
    saveAsks++;
    return p.join(dirs['downloads']!, '$suggestedName.$extension');
  };
  ExportHost.pickFolder = ({initialDirectory}) async => dirs['downloads'];
  ExportHost.reveal = (path, {required isFolder}) async {};
  DesktopExportDrawer.debugMaker = (request, job) async => ExportResult(files: [File(request.target)]);
  final freeServer = _FreeServer();
  FreeExport.debugServer = freeServer;
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'mode': 'widget callbacks made in code (no OS mouse / keyboard input); a stand-in account store (nobody signed in, no server asked about an account or a subscription, no browser, no payment); the real start itself fetches the fonts and the public sound list',
    'sandbox': dirs,
    'systemTemp': sysTemp,
    'captures': <String, dynamic>{},
    'checks': <String, dynamic>{},
    'measure': <String, dynamic>{},
  };
  final errors = <String>[];
  final checks = report['checks'] as Map<String, dynamic>;
  final measure = report['measure'] as Map<String, dynamic>;
  Future<void> settle([int ms = 500]) => Future<void>.delayed(Duration(milliseconds: ms));
  try {
    // the real start (preferences, language, fonts), then the song list
    // again over the stand-in account
    await app.main();
    await settle(800);
    final account = _Account();
    // who the free export is counted for: the stand-in account
    FreeExport.debugAccount = () => (enabled: true, userId: account.signedIn ? 'qa-account' : null);
    final exportSong = ExportSong(
      title: 'Untitled loop 1',
      songId: 'lt1',
      sections: [
        Section(id: 'A', name: 'A', bars: 2)
          ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4, velocity: 96)]),
      ],
      activeSection: 0,
      bpm: 92,
      trackNames: const {'melody': 'Melody'},
    );
    for (var i = 1; i <= 3; i++) {
      await account.upsert(Song(id: 'lt$i', title: 'Untitled loop $i'));
    }
    runApp(
      ChangeNotifierProvider<LoopStore>.value(
        value: account,
        child: ValueListenableBuilder<Locale?>(
          valueListenable: LocaleService.instance.selected,
          builder:
              (_, locale, __) => MaterialApp(
                title: 'HumTrack',
                debugShowCheckedModeBanner: false,
                theme: loopTapTheme(),
                locale: locale,
                localizationsDelegates: L10n.localizationsDelegates,
                supportedLocales: L10n.supportedLocales,
                scaffoldMessengerKey: rootMessengerKey,
                home: const SongsScreen(),
              ),
        ),
      ),
    );
    FlutterError.onError = (d) => errors.add(d.toString());
    await settle(1500);
    LoopPrefs.instance.metro.value = false;

    Future<void> capture(String name, {int wait = 600}) async {
      await settle(wait);
      final view = WidgetsBinding.instance.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & view.size, pixelRatio: view.flutterView.devicePixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(p.join(out.path, '$name.png'));
      await file.writeAsBytes(png!.buffer.asUint8List());
      (report['captures'] as Map<String, dynamic>)[name] = {'file': file.path, 'width': image.width, 'height': image.height};
      image.dispose();
    }

    Future<void> tap(String key, [int ms = 600]) async {
      final f = tapOf(key);
      if (f == null) throw StateError('no tap callback under $key');
      f();
      await settle(ms);
    }

    final window = WidgetsBinding.instance.renderViews.first.size;
    measure['window'] = {'width': window.width, 'height': window.height};
    bool has(String key) => rectOf(key) != null;
    bool inWindow(String key) {
      final r = rectOf(key);
      return r != null && r.left >= -.5 && r.top >= -.5 && r.right <= window.width + .5 && r.bottom <= window.height + .5;
    }

    List<double> box(String key) {
      final r = rectOf(key)!;
      return [r.left, r.top, r.width, r.height];
    }

    for (final lang in const ['ko', 'en']) {
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[lang] = c;
      measure[lang] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      account
        ..signedIn = false
        ..refreshes = 0
        ..free();
      opened.clear();
      await settle(900);

      // 1. free: the PRO button opens the subscription window
      c['proButton'] = inWindow('songs-pro') && !has('pro-offline-banner');
      await tap('songs-pro', 900);
      c['paywall'] =
          inWindow('paywall-web') &&
          textsUnder('paywall-title') == 'HumTrack PRO' &&
          textsUnder('paywall-benefit-songs') == (ko ? '곡을 마음껏|무료는 4곡까지' : 'As many songs as you like|The free plan stops at 4 songs') &&
          textsUnder('paywall-benefit-export') == (ko ? '내보내기|오디오(WAV · MP3) · MIDI · 스템' : 'Export|Audio (WAV · MP3) · MIDI · stems') &&
          textsUnder('paywall-benefit-cloud').startsWith(ko ? '클라우드 자동 백업|' : 'Automatic cloud backup|') &&
          textsUnder('paywall-plan-yearly') == (ko ? '연간|월 ₩4,583 꼴|₩55,000' : 'Yearly|₩4,583 / month|₩55,000') &&
          textsUnder('paywall-plan-monthly').endsWith('₩5,500') &&
          textsUnder('paywall-subscribe') == (ko ? '구독하기' : 'Subscribe') &&
          textsUnder('paywall-have-sub') == (ko ? '폰에서 이미 구독했어요 · 로그인' : 'I already subscribed on my phone · Sign in');
      c['paywallLinks'] = inWindow('paywall-terms') && inWindow('paywall-refund') && inWindow('paywall-have-sub') && inWindow('paywall-subscribe');
      c['nothingOfAStore'] = !has('restore-purchases') && !has('paywall-account-pro-only') && !has('desktop-refresh-pro');
      m['paywall'] = box('paywall-web');
      await capture('$lang-u1-paywall');

      // 2. "subscribe", signed out: sign in first; then "not ready yet"
      tapOf('paywall-subscribe')!();
      await settle(900);
      c['signInToSubscribe'] =
          inWindow('account-sheet') &&
          textsUnder('account-title') == (ko ? '로그인하고 구독하기' : 'Sign in to subscribe') &&
          textsUnder('account-sign-in-sub').startsWith(ko ? '구독은 계정에 붙어요.' : 'The subscription belongs to your account.');
      m['signIn'] = box('account-sheet');
      await capture('$lang-u2-sign-in-to-subscribe');
      account.set((a) => a.signedIn = true); // "the browser came back"
      await settle(1400);
      c['webSoon'] =
          !has('account-sheet') &&
          has('paywall-web') &&
          textsUnder('paywall-web-soon').startsWith(ko ? 'PC에서 결제하는 기능은 준비 중이에요.' : 'Paying on the PC is not ready yet.') &&
          inWindow('paywall-web-soon') &&
          inWindow('paywall-terms') &&
          account.refreshes == 1 &&
          opened.isEmpty;
      c['checkAgainLabel'] = textsUnder('paywall-have-sub') == (ko ? '구독 다시 확인' : 'Check my subscription again');
      await capture('$lang-u1b-not-ready-yet');
      await tap('paywall-have-sub', 900);
      c['noSubscription'] = textsUnder('paywall-check-note') == (ko ? '이 계정에는 구독이 없어요.' : 'This account has no subscription.');
      account.refreshOk = false;
      await tap('paywall-have-sub', 900);
      c['checkFailed'] = textsUnder('paywall-check-note').startsWith(ko ? '확인하지 못했어요.' : 'That could not be checked.');
      // the phone's subscription reaches the server: the window closes
      account
        ..refreshOk = true
        ..onRefresh = (a) {
          a
            ..pro = true
            ..status = 'active'
            ..product = kProductYearly
            ..storeName = 'app_store'
            ..renews = DateTime(2027, 11, 26)
            ..checked = DateTime.now();
        };
      await tap('paywall-have-sub', 1400);
      c['proClosesWindow'] = !has('paywall-web') && account.pro;
      account.onRefresh = null;
      rootMessengerKey.currentState?.clearSnackBars();
      await settle(500);

      // 3. Pro: the PRO button opens the account window
      await tap('songs-pro', 900);
      final today = DateTime.now();
      account.set((a) => a.checked = DateTime(today.year, today.month, today.day, 20, 1));
      await settle(300);
      c['accountPro'] =
          inWindow('account-sheet') &&
          textsUnder('account-title') == (ko ? '계정' : 'Account') &&
          textsUnder('account-email') == 'me@example.com' &&
          textsUnder('account-plan-title') == (ko ? 'PRO · 연간 구독' : 'PRO · yearly') &&
          textsUnder('account-plan-sub') == (ko ? '다음 결제일 2027년 11월 26일 · ₩55,000' : 'Next payment November 26, 2027 · ₩55,000') &&
          textsUnder('account-manage') == (ko ? '구독 관리' : 'Manage subscription') &&
          textsUnder('account-checked-at') == (ko ? '오늘 20:01' : 'Today 20:01') &&
          inWindow('account-sign-out');
      m['account'] = box('account-sheet');
      await capture('$lang-u5-account-pro');
      await tap('account-manage', 300);
      c['manageOpensTheStore'] = opened.length == 1 && opened.single == 'https://apps.apple.com/account/subscriptions';
      opened.clear();
      account.set((a) => a
        ..status = 'trial'
        ..renews = DateTime(2026, 12, 5));
      await settle(300);
      c['accountTrial'] = textsUnder('account-plan-title') == (ko ? 'PRO · 무료 체험 중' : 'PRO · free trial') && textsUnder('account-plan-sub').endsWith('₩55,000');
      account.set((a) => a
        ..status = 'cancelled'
        ..renews = DateTime(2027, 11, 26));
      await settle(300);
      c['accountCancelled'] =
          textsUnder('account-plan-title') == (ko ? 'PRO · 해지했어요' : 'PRO · cancelled') &&
          textsUnder('account-plan-sub') == (ko ? '2027년 11월 26일까지 쓸 수 있어요' : 'Yours until November 26, 2027');
      await capture('$lang-u5b-account-cancelled');
      account.set((a) => a
        ..pro = false
        ..status = 'expired'
        ..lapsed = DateTime(2026, 11, 20));
      await settle(300);
      c['accountEnded'] =
          textsUnder('account-plan-title') == (ko ? 'PRO가 2026-11-20에 끝났어요' : 'PRO ended on 2026-11-20') &&
          textsUnder('account-resubscribe') == (ko ? '다시 구독하기' : 'Subscribe again');
      await capture('$lang-u5c-account-ended');
      account.set((a) => a
        ..status = null
        ..lapsed = null);
      await settle(300);
      c['accountFree'] =
          textsUnder('account-plan-title') == (ko ? '무료 · 곡 4개까지' : 'Free · up to 4 songs') &&
          textsUnder('account-learn-pro') == (ko ? 'PRO 알아보기' : 'See what PRO gives');
      await capture('$lang-u5d-account-free');
      // "last checked" asks again
      final before = account.refreshes;
      await tap('account-checked', 700);
      c['checkedAsksAgain'] = account.refreshes == before + 1;
      await rootNavigator().maybePop();
      await settle(700);

      // 4. the strip: Pro that could not be checked, then a week without the server
      account.set((a) => a
        ..pro = true
        ..status = 'active'
        ..daysLeft = 5);
      await settle(500);
      c['offlineStrip'] =
          inWindow('pro-offline-banner') &&
          textsUnder('pro-offline-text') ==
              (ko
                  ? '인터넷에 연결되지 않아 구독을 확인하지 못했어요. 5일 동안은 PRO로 계속 쓸 수 있어요.'
                  : 'Your subscription could not be checked (no internet). PRO keeps working for 5 more days.') &&
          textsUnder('pro-offline-retry') == (ko ? '다시 확인' : 'Check again');
      m['strip'] = box('pro-offline-banner');
      await capture('$lang-u7-offline-strip');
      account.set((a) => a
        ..pro = false
        ..daysLeft = null
        ..offlineGone = true);
      await settle(500);
      c['offlineLapsed'] = inWindow('pro-offline-banner') && textsUnder('pro-offline-text').startsWith(ko ? '7일 동안 구독을 확인하지 못해 무료로 바뀌었어요.' : 'Your subscription could not be checked for 7 days');
      await capture('$lang-u7b-offline-lapsed');
      account.onRefresh = (a) => a.offlineGone = false;
      await tap('pro-offline-retry', 900);
      c['retryClearsStrip'] = !has('pro-offline-banner');
      account.onRefresh = null;

      // 5. the export panel: one free export per account (C)
      account
        ..signedIn = false
        ..free();
      freeServer
        ..left = true
        ..asks = 0
        ..recorded.clear();
      FreeExport.instance.debugReset();
      LoopPrefs.instance.freeExportPending = {};
      saveAsks = 0;
      await settle(500);
      void openExport() => unawaited(showDesktopExportDrawer(elementNamed('SongsScreen')!, exportSong));
      openExport();
      await settle(900);
      c['exportSignedOut'] =
          inWindow('export-drawer') &&
          textsUnder('export-free-sign-in') == (ko ? '로그인하면 무료로 한 번 내보낼 수 있어요' : 'Sign in to export once for free') &&
          inWindow('export-free-sign-in') &&
          has('export-go-pro') &&
          !has('export-pro-note') &&
          freeServer.asks == 0;
      await capture('$lang-u8c-export-signed-out');
      tapOf('export-free-sign-in')!();
      await settle(900);
      c['exportSignIn'] =
          inWindow('account-sheet') &&
          textsUnder('account-title') == (ko ? '로그인하고 무료로 내보내기' : 'Sign in to export for free') &&
          textsUnder('account-sign-in-sub').startsWith(ko ? '무료 내보내기는 계정마다 한 번이에요.' : 'The free export is once per account.');
      await capture('$lang-u8d-sign-in-to-export');
      account.set((a) => a.signedIn = true); // "the browser came back"
      await settle(1400);
      c['exportFreeOnce'] =
          !has('account-sheet') &&
          textsUnder('export-free-note') == (ko ? '무료로 한 번 내보낼 수 있어요' : 'You can export once for free') &&
          inWindow('export-free-note') &&
          !has('export-go-pro') &&
          freeServer.asks == 1;
      m['export'] = box('export-drawer');
      await capture('$lang-u8-export-free-once');
      await tap('export-go', 1400);
      c['exportFreeDone'] =
          !has('export-drawer') &&
          !has('paywall-web') &&
          has('export-done') &&
          saveAsks == 1 &&
          freeServer.recorded.join(',') == 'wav' &&
          LoopPrefs.instance.freeExportPending.isEmpty;
      rootMessengerKey.currentState?.clearSnackBars();
      await settle(500);
      openExport();
      await settle(900);
      c['exportFreeUsed'] =
          textsUnder('export-free-used') == (ko ? '무료 내보내기를 이미 썼어요' : 'You have used your free export') &&
          inWindow('export-free-used') &&
          has('export-go-pro') &&
          !has('export-free-note');
      await capture('$lang-u9-export-free-used');
      tapOf('export-go')!();
      await settle(900);
      c['exportUsedOpensPaywall'] = inWindow('paywall-web') && saveAsks == 1 && freeServer.recorded.length == 1;
      await tap('paywall-close', 700);
      await tap('export-close', 700);
      c['exportClosed'] = !has('export-drawer') && !has('paywall-web');

      // 6. automatic cloud backup (D): the marks on the cards, the "changed
      // on another device" window, the account window's switch
      final auto = CloudAutoBackup.instance;
      CloudAutoBackup.debugBuilt = true;
      LoopPrefs.instance.cloudAutoBackup.value = true;
      account.set((a) => a
        ..pro = true
        ..status = 'active'
        ..product = kProductYearly
        ..storeName = 'app_store'
        ..renews = DateTime(2027, 11, 26)
        ..checked = DateTime(today.year, today.month, today.day, 20, 1));
      auto.debugShow(states: {'lt1': CloudAutoState.done, 'lt2': CloudAutoState.done, 'lt3': CloudAutoState.uploading});
      await settle(600);
      bool inCard(String id) {
        final card = rectOf('song-card-$id'), mark = rectOf('song-cloud-$id');
        return card != null && mark != null && card.contains(mark.topLeft) && card.contains(mark.bottomRight);
      }

      c['cloudMarks'] =
          inCard('lt1') && inCard('lt2') && inCard('lt3') && has('song-cloud-lt1-done') && has('song-cloud-lt2-done') && has('song-cloud-lt3-uploading');
      m['cloudMark'] = box('song-cloud-lt1');
      await capture('$lang-u6-cloud-marks');
      auto.debugShow(
        states: {'lt1': CloudAutoState.failed, 'lt2': CloudAutoState.changedElsewhere, 'lt3': CloudAutoState.waiting},
        errors: {'lt1': const CloudQuotaExceeded(10, 10)},
        conflicts: {
          'lt2': CloudConflict(
            cloud: CloudCopy(
              projectId: 'lt2',
              title: 'Untitled loop 2',
              updatedAt: DateTime(2026, 11, 28, 9, 30),
              sizeBytes: 1200,
              key: 'k',
              sha256: 's',
              audioIncluded: true,
              takes: 0,
              rawUpdatedAt: '2026-11-28T09:30:00+00:00',
            ),
            upload: const CloudUpload(projectId: 'lt2', title: 'Untitled loop 2', meta: {}),
          ),
        },
      );
      await settle(600);
      c['cloudProblems'] = has('song-cloud-lt1-failed') && has('song-cloud-lt2-changedElsewhere') && has('song-cloud-lt3-waiting');
      await capture('$lang-u6b-cloud-problems');
      await tap('song-cloud-lt2-tap', 900);
      c['cloudElsewhere'] =
          inWindow('cloud-elsewhere') &&
          textsUnder('cloud-elsewhere-title') == (ko ? '다른 기기에서 바뀐 곡이 있어요' : 'This song was changed on another device') &&
          textsUnder('cloud-elsewhere-body').startsWith(ko ? '이 PC의 곡은 그대로 두고,' : "This PC's song stays as it is,") &&
          textsUnder('cloud-elsewhere-copy').startsWith('Untitled loop 2 · ') &&
          textsUnder('cloud-elsewhere-get') == (ko ? '따로 받기' : 'Get it as a new song') &&
          textsUnder('cloud-elsewhere-later') == (ko ? '나중에' : 'Later');
      m['cloudElsewhere'] = box('cloud-elsewhere');
      await capture('$lang-u6c-changed-elsewhere');
      CloudAutoBackup.debugTake = (id) async => Song(id: 'lt9', title: 'Untitled loop 2');
      await tap('cloud-elsewhere-get', 900);
      c['cloudTaken'] = !has('cloud-elsewhere') && has('song-cloud-lt2-done');
      rootMessengerKey.currentState?.clearSnackBars();
      auto.debugShow(states: {'lt1': CloudAutoState.done, 'lt2': CloudAutoState.done, 'lt3': CloudAutoState.done});
      await settle(500);
      await tap('songs-pro', 900);
      c['cloudSwitch'] =
          inWindow('account-sheet') &&
          inWindow('account-cloud') &&
          inWindow('account-sign-out') &&
          textsUnder('account-cloud').startsWith(ko ? '클라우드 자동 백업|' : 'Automatic cloud backup|') &&
          textsUnder('account-cloud-status') == (ko ? '곡 3개가 모두 올라가 있어요' : 'All 3 songs are backed up') &&
          textsUnder('account-cloud-open') == (ko ? '클라우드 곡 보기' : 'See cloud songs');
      m['accountWithCloud'] = box('account-sheet');
      await capture('$lang-u5e-account-cloud');
      LoopPrefs.instance.cloudAutoBackup.value = false; // the switch, off
      await settle(500);
      c['cloudOff'] =
          textsUnder('account-cloud-status') == (ko ? '꺼져 있어요. 곡 메뉴에서 하나씩 올릴 수 있어요.' : 'Off. You can back up songs one by one from the song menu.') &&
          !has('song-cloud-lt1') &&
          inWindow('account-sign-out');
      await capture('$lang-u5f-account-cloud-off');
      LoopPrefs.instance.cloudAutoBackup.value = true;
      await rootNavigator().maybePop();
      auto.debugShow(offered: false);
      CloudAutoBackup.debugTake = null;
      CloudAutoBackup.debugBuilt = null;
      await settle(600);
      c['cloudGone'] = !has('song-cloud-lt1') && !has('account-sheet');
    }
    await LocaleService.instance.setLocale(const Locale('ko'));
    report['flutterErrors'] = errors;
    bool ok(Object? v) => v is Map ? v.values.every(ok) : v == true;
    report['passed'] = errors.isEmpty && checks.values.every(ok);
  } catch (e, stack) {
    report['error'] = e.toString();
    report['stack'] = stack.toString();
    report['flutterErrors'] = errors;
  }
  await File(p.join(out.path, 'native-verification.json')).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}

/// The app's navigator (to close the window on top).
NavigatorState rootNavigator() {
  NavigatorState? found;
  void visit(Element e) {
    if (found != null) return;
    if (e is StatefulElement && e.state is NavigatorState) {
      found = e.state as NavigatorState;
      return;
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return found!;
}
