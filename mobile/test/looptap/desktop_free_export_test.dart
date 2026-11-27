// biz-001 C (docs/specs/biz/biz-001-desktop-subscription.md, WO-09): one
// free export per account, on the Windows export panel. The server, the
// signed-in account, the save window and the render are stand-ins here: no
// network, no file is made.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/export_job.dart';
import 'package:humming/looptap/music/mp3_encoder.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart';
import 'package:humming/services/free_export.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

const _me = 'user-a', _other = 'user-b';

class _Store extends LoopStore {
  bool pro = false, signedIn = true;
  @override
  List<Song> get songs => const [];
  @override
  Future<void> upsert(Song song) async {}
  @override
  Future<void> sweepVocals() async {}
  @override
  bool get loaded => true;
  @override
  bool get proActive => pro;
  @override
  bool get isSignedIn => signedIn;
  @override
  Map<String, String>? get user =>
      signedIn ? const {'name': 'me', 'email': 'me@example.com', 'provider': 'Google'} : null;
  @override
  Future<void> loadProducts() async {}
  @override
  Future<bool> refreshSubscription() async => true;
  void change(void Function(_Store s) f) {
    f(this);
    notifyListeners();
  }
}

/// The server's side: whether the account has its free export left.
class _Server implements FreeExportServer {
  /// null: the server cannot be asked (no internet).
  bool? left = true;

  /// The server has the routes (false: an older server, 404).
  bool has = true;
  bool recordFails = false;
  int asks = 0, offers = 0;
  final recorded = <String>[];
  Completer<void>? holdAsk;

  @override
  Future<bool> offered() async {
    offers++;
    if (left == null) throw StateError('offline');
    return has;
  }

  @override
  Future<bool> available() async {
    asks++;
    await holdAsk?.future;
    final answer = left;
    if (answer == null) throw StateError('offline');
    return answer;
  }

  @override
  Future<void> record(String type) async {
    if (recordFails) throw StateError('offline');
    recorded.add(type);
    left = false;
  }
}

ExportSong _song() => ExportSong(
  title: 'Untitled loop 4',
  songId: 'lt4',
  sections: [
    Section(id: 'A', name: 'A', bars: 2)
      ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4, velocity: 96)]),
  ],
  activeSection: 0,
  bpm: 92,
  trackNames: const {'melody': 'Melody'},
);

void main() {
  late Directory root;
  late _Store store;
  late _Server server;
  late bool authOn;
  late String me;
  final errors = <String>[];

  String? fileAnswer;
  late int fileAsks, paywalls;
  late List<ExportRequest> made;
  Completer<ExportResult>? hold;
  Object? fail;

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_free_export_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance
      ..exportFormat = 'audio'
      ..exportAudioType = 'wav'
      ..exportFolder = ''
      ..freeExportPending = {};
    store = _Store();
    server = _Server();
    authOn = true;
    me = _me;
    FreeExport.instance.debugReset();
    FreeExport.debugServer = server;
    FreeExport.debugAccount = () => (enabled: authOn, userId: store.signedIn ? me : null);
    fileAnswer = r'C:\Music\Untitled loop 4.wav';
    fileAsks = 0;
    paywalls = 0;
    made = [];
    hold = null;
    fail = null;
    Mp3Encoder.debugEncode = (wav, mp3, {job, from = 0, to = 1}) async {};
    ExportHost.pickFile = ({required suggestedName, required typeLabel, required extension, initialDirectory}) async {
      fileAsks++;
      return fileAnswer;
    };
    ExportHost.pickFolder = ({initialDirectory}) async => r'C:\Music\HumTrack';
    ExportHost.reveal = (path, {required isFolder}) async {};
    DesktopExportDrawer.debugPaywall = (context) async => paywalls++;
    DesktopExportDrawer.debugSignIn = null;
    DesktopExportDrawer.debugMaker = (request, job) async {
      made.add(request);
      final failure = fail;
      if (failure != null) throw failure;
      final waiting = hold;
      if (waiting != null) {
        final stopped = Completer<ExportResult>();
        job.onCancel(() {
          if (!stopped.isCompleted) stopped.completeError(const ExportCancelled());
        });
        return Future.any([waiting.future, stopped.future]);
      }
      return ExportResult(files: [File(request.target)]);
    };
  });
  tearDown(() async {
    ExportHost.reset();
    DesktopExportDrawer.debugMaker = null;
    DesktopExportDrawer.debugPaywall = null;
    DesktopExportDrawer.debugSignIn = null;
    Mp3Encoder.debugEncode = null;
    FreeExport.debugServer = null;
    FreeExport.debugAccount = null;
    FreeExport.instance.debugReset();
    LoopPrefs.instance
      ..exportFormat = 'audio'
      ..exportAudioType = 'wav'
      ..exportFolder = ''
      ..freeExportPending = {};
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// A window opening or closing (a spinner under it never "settles").
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// A screen with one button that opens the panel.
  Future<void> show(WidgetTester tester, {String locale = 'ko'}) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => Align(
                    alignment: Alignment.topLeft,
                    child: TextButton(
                      onPressed: () => showDesktopExportDrawer(context, _song()),
                      child: const Text('open'),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
    await open(tester);
  }

  Future<void> go(WidgetTester tester) async {
    await tester.tap(k('export-go'));
    await tester.pumpAndSettle();
  }

  void panelTest(String description, WidgetTesterCallback body, {TargetPlatform platform = TargetPlatform.windows}) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('overflowed')) errors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      debugDefaultTargetPlatformOverride = platform;
      try {
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
        FlutterError.onError = onError;
      }
      expect(errors, isEmpty, reason: 'nothing overflows');
    });
  }

  for (final locale in const ['ko', 'en']) {
    final ko = locale == 'ko';
    panelTest('$locale: a free account exports once without the subscription window; after that it is PRO only', (
      tester,
    ) async {
      await show(tester, locale: locale);
      expect(tester.widget<Text>(k('export-free-note')).data, ko ? '무료로 한 번 내보낼 수 있어요' : 'You can export once for free');
      expect(k('export-go-pro'), findsNothing, reason: 'no PRO mark while the free export is left');
      expect(k('export-pro-note'), findsNothing);
      expect(server.asks, 1);

      await go(tester);
      expect(paywalls, 0);
      expect(fileAsks, 1);
      expect(made.single.target, r'C:\Music\Untitled loop 4.wav');
      expect(server.recorded, ['wav'], reason: 'recorded after the file was made');
      expect(LoopPrefs.instance.freeExportPending, isEmpty, reason: 'the server has it');
      expect(k('export-drawer'), findsNothing);
      expect(k('export-done'), findsOneWidget);

      await open(tester);
      expect(tester.widget<Text>(k('export-free-used')).data, ko ? '무료 내보내기를 이미 썼어요' : 'You have used your free export');
      expect(k('export-go-pro'), findsOneWidget);
      expect(k('export-free-note'), findsNothing);
      await go(tester);
      expect(paywalls, 1);
      expect(fileAsks, 1, reason: 'the subscription window, no save window');
      expect(made, hasLength(1));
      expect(server.recorded, ['wav']);
    });

    panelTest('$locale: signed out — "sign in to export once for free" opens the sign-in; signed in, it is there', (
      tester,
    ) async {
      store.signedIn = false;
      await show(tester, locale: locale);
      expect(
        find.descendant(
          of: k('export-free-sign-in'),
          matching: find.text(ko ? '로그인하면 무료로 한 번 내보낼 수 있어요' : 'Sign in to export once for free'),
        ),
        findsOneWidget,
      );
      expect(k('export-go-pro'), findsOneWidget);
      expect(server.asks, 0, reason: 'nobody to ask about');
      expect(server.offers, 1, reason: 'only whether the server counts free exports');
      // the button itself: the subscription window, as before
      await go(tester);
      expect(paywalls, 1);
      expect(fileAsks, 0);

      // the real sign-in window says why, and closes itself once signed in
      await tester.tap(k('export-free-sign-in'));
      await settle(tester);
      expect(tester.widget<Text>(k('account-title')).data, ko ? '로그인하고 무료로 내보내기' : 'Sign in to export for free');
      expect(
        tester.widget<Text>(k('account-sign-in-sub')).data,
        ko ? '무료 내보내기는 계정마다 한 번이에요. 로그인하면 바로 쓸 수 있어요.' : 'The free export is once per account. Sign in and it is yours.',
      );
      store.change((s) => s.signedIn = true); // "the browser came back"
      await settle(tester);
      expect(k('account-sheet'), findsNothing, reason: 'the sign-in window closed itself');
      expect(server.asks, 1, reason: 'asked once about the account that signed in');
      expect(k('export-free-note'), findsOneWidget);
      expect(k('export-go-pro'), findsNothing);
      await go(tester);
      expect(paywalls, 1);
      expect(server.recorded, ['wav']);
    });
  }

  panelTest('closing the sign-in window without signing in changes nothing', (tester) async {
    store.signedIn = false;
    var asked = 0;
    DesktopExportDrawer.debugSignIn = (context) async => asked++;
    await show(tester);
    await tester.tap(k('export-free-sign-in'));
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(k('export-free-sign-in'), findsOneWidget);
    expect(server.asks, 0);
  });

  panelTest('only a finished export counts: a failure, a cancelled save window and "Cancel" cost nothing', (
    tester,
  ) async {
    await show(tester);
    // the render fails
    fail = const FileSystemException('disk full');
    await go(tester);
    expect(k('export-error'), findsOneWidget);
    expect(server.recorded, isEmpty);
    expect(k('export-free-note'), findsOneWidget);
    expect(k('export-go-pro'), findsNothing);
    fail = null;
    // the save window is cancelled
    fileAnswer = null;
    await go(tester);
    expect(made, hasLength(1));
    expect(server.recorded, isEmpty);
    // "Cancel" while it is made
    fileAnswer = r'C:\Music\x.wav';
    hold = Completer<ExportResult>();
    await tester.tap(k('export-go'));
    await tester.pump();
    await tester.pump();
    expect(k('export-busy'), findsOneWidget);
    await tester.tap(k('export-cancel'));
    await tester.pumpAndSettle();
    expect(server.recorded, isEmpty);
    expect(LoopPrefs.instance.freeExportPending, isEmpty);
    expect(k('export-free-note'), findsOneWidget);
    // and now it works: once
    hold = null;
    await go(tester);
    expect(paywalls, 0);
    expect(server.recorded, ['wav']);
  });

  panelTest('what was made is recorded: MIDI', (tester) async {
    await show(tester);
    await tester.tap(k('export-format-midi'));
    await tester.pumpAndSettle();
    fileAnswer = r'C:\Music\x.mid';
    await go(tester);
    expect(server.recorded, ['midi']);
  });

  panelTest('the server cannot be asked: the panel is as before (PRO only → the subscription window)', (tester) async {
    server.left = null;
    await show(tester);
    expect(server.asks, 1);
    expect(tester.widget<Text>(k('export-pro-note')).data, '내보내기는 PRO에서 쓸 수 있어요');
    expect(k('export-go-pro'), findsOneWidget);
    expect(k('export-free-note'), findsNothing);
    expect(k('export-free-sign-in'), findsNothing);
    await go(tester);
    expect(paywalls, 1);
    expect(fileAsks, 0);
  });

  panelTest('signed out and the server does not count free exports yet: nothing is promised', (tester) async {
    store.signedIn = false;
    server.has = false;
    await show(tester);
    expect(server.offers, 1);
    expect(k('export-free-sign-in'), findsNothing);
    expect(tester.widget<Text>(k('export-pro-note')).data, '내보내기는 PRO에서 쓸 수 있어요');
    expect(k('export-go-pro'), findsOneWidget);
    await go(tester);
    expect(paywalls, 1);
  });

  panelTest('a build without sign-in never asks and is as before', (tester) async {
    authOn = false;
    await show(tester);
    expect(server.asks, 0);
    expect(server.offers, 0);
    expect(k('export-pro-note'), findsOneWidget);
    expect(k('export-go-pro'), findsOneWidget);
  });

  panelTest('made but the record could not be sent: used on this PC, sent again the next time', (tester) async {
    await show(tester);
    server.recordFails = true; // the internet went while the file was made
    await go(tester);
    expect(made, hasLength(1), reason: 'the file is made all the same');
    expect(k('export-done'), findsOneWidget);
    expect(server.recorded, isEmpty);
    expect(LoopPrefs.instance.freeExportPending, {_me: 'wav'});

    // still no internet: used here, the server's "available" is not trusted
    final asks = server.asks;
    await open(tester);
    expect(k('export-free-used'), findsOneWidget);
    expect(k('export-go-pro'), findsOneWidget);
    expect(server.asks, asks, reason: 'not asked: this PC knows better');
    await tester.tap(k('export-close'));
    await tester.pumpAndSettle();

    // the internet is back: the next time the panel opens the record goes
    server.recordFails = false;
    await open(tester);
    expect(server.recorded, ['wav']);
    expect(LoopPrefs.instance.freeExportPending, isEmpty);
    expect(k('export-free-used'), findsOneWidget);
  });

  panelTest('a subscriber: no note, the server is never asked; becoming Pro on the panel removes the note', (
    tester,
  ) async {
    store.pro = true;
    await show(tester);
    expect(server.asks, 0);
    for (final key in const ['export-free-note', 'export-free-used', 'export-free-sign-in', 'export-pro-note', 'export-go-pro']) {
      expect(k(key), findsNothing, reason: key);
    }
    await go(tester);
    expect(made, hasLength(1));
    expect(server.recorded, isEmpty, reason: 'a subscriber keeps the free export');

    store.pro = false;
    await open(tester);
    expect(k('export-free-note'), findsOneWidget);
    store.change((s) => s.pro = true); // subscribed on the phone meanwhile
    await tester.pumpAndSettle();
    expect(k('export-free-note'), findsNothing);
    expect(k('export-go-pro'), findsNothing);
  });

  panelTest('subscribing while the free export is being made leaves the free export unused', (tester) async {
    await show(tester);
    hold = Completer<ExportResult>();
    await tester.tap(k('export-go'));
    await tester.pump();
    await tester.pump();
    store.change((s) => s.pro = true);
    await tester.pump();
    hold!.complete(ExportResult(files: [File(r'C:\Music\x.wav')]));
    await tester.pumpAndSettle();
    expect(k('export-done'), findsOneWidget);
    expect(server.recorded, isEmpty);
    expect(LoopPrefs.instance.freeExportPending, isEmpty);
  });

  panelTest('not Windows: the panel is as before and the server is never asked', (tester) async {
    await show(tester);
    expect(server.asks, 0);
    expect(k('export-pro-note'), findsOneWidget);
    expect(k('export-go-pro'), findsOneWidget);
    await go(tester);
    expect(paywalls, 1);
  }, platform: TargetPlatform.macOS);

  group('the rule', () {
    test('what is known without asking', () async {
      final free = FreeExport.instance;
      expect(free.known, isNull, reason: 'signed in, not asked yet');
      expect(await free.check(), FreeExportState.available);
      expect(free.known, FreeExportState.available);
      store.signedIn = false;
      expect(free.known, FreeExportState.signedOut);
      expect(await free.check(), FreeExportState.signedOut);
      authOn = false;
      expect(free.known, FreeExportState.unknown);
      expect(await free.check(), FreeExportState.unknown);
      expect(server.asks, 1);
    });

    test('signed out: "sign in" is offered only by a server that counts free exports', () async {
      final free = FreeExport.instance;
      store.signedIn = false;
      server.has = false;
      expect(free.known, FreeExportState.unknown);
      expect(await free.check(), FreeExportState.unknown, reason: 'an older server: 404');
      server.left = null;
      expect(await free.check(), FreeExportState.unknown, reason: 'no internet');
      server
        ..left = true
        ..has = true;
      expect(await free.check(), FreeExportState.signedOut);
      expect(free.known, FreeExportState.signedOut);
      final offers = server.offers;
      expect(await free.check(), FreeExportState.signedOut);
      expect(server.offers, offers, reason: 'learnt once');
      expect(server.asks, 0);
    });

    test('an answer for an account that signed out meanwhile is dropped', () async {
      final free = FreeExport.instance;
      server.holdAsk = Completer<void>();
      final asking = free.check();
      me = _other; // another account signed in while the answer was on its way
      server.holdAsk!.complete();
      expect(await asking, FreeExportState.unknown);
      expect(free.known, isNull, reason: 'nothing learnt about the new account');
    });

    test('each account has its own; a record that was not sent goes only as its own account', () async {
      final free = FreeExport.instance;
      server.recordFails = true;
      free.markUsed('stems');
      await Future<void>.delayed(Duration.zero);
      expect(LoopPrefs.instance.freeExportPending, {_me: 'stems'});
      expect(free.known, FreeExportState.used);

      // the other account signs in on this PC: asked on its own, and the
      // first account's record is not sent with the other's token
      me = _other;
      server.recordFails = false;
      expect(await free.check(), FreeExportState.available);
      await Future<void>.delayed(Duration.zero);
      expect(server.recorded, isEmpty);
      expect(LoopPrefs.instance.freeExportPending, {_me: 'stems'});

      // back as the first account: used, and the record goes
      me = _me;
      expect(await free.check(), FreeExportState.used);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(server.recorded, ['stems']);
      expect(LoopPrefs.instance.freeExportPending, isEmpty);
    });

    test('a record that was not sent survives a restart of the program', () async {
      LoopPrefs.rootOverride = root;
      addTearDown(() => LoopPrefs.rootOverride = null);
      await LoopPrefs.instance.setFreeExportPending(_me, 'mp3');
      LoopPrefs.instance.freeExportPending = {};
      LoopPrefs.instance.debugAllowReload();
      await LoopPrefs.instance.bootstrap();
      expect(LoopPrefs.instance.freeExportPending, {_me: 'mp3'});
      expect(FreeExport.instance.known, FreeExportState.used);
      // sent: the file forgets it
      await LoopPrefs.instance.setFreeExportPending(_me, null);
      LoopPrefs.instance.debugAllowReload();
      await LoopPrefs.instance.bootstrap();
      expect(LoopPrefs.instance.freeExportPending, isEmpty);
    });

    test('the server does not know: unknown, and nothing is remembered', () async {
      final free = FreeExport.instance;
      server.left = null;
      expect(await free.check(), FreeExportState.unknown);
      expect(free.known, isNull);
    });
  });
}
