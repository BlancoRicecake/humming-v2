// ops-002 (docs/specs/ops/ops-002-update-notice.md), Windows: the line over
// the song list, the update window in each of its states, the window of a
// build that must update, and the version row in Settings. The service is a
// stand-in: nothing is fetched, downloaded, started or closed.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/screens/sign_in_gate.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/account_sheet.dart';
import 'package:humming/looptap/widgets/sheets/settings_sheet.dart';
import 'package:humming/looptap/widgets/update_notice.dart';
import 'package:humming/services/app_update.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

class _Update extends AppUpdate {
  UpdateInfo? info;
  bool must = false, hidden = false, asking = false;
  bool? lastOk;
  UpdateStage at = UpdateStage.idle;
  UpdateFailure? why;
  double done = 0;
  int installs = 0, cancels = 0, quits = 0, checks = 0, resets = 0, waives = 0;

  @override
  UpdateInfo? get available => info;
  @override
  bool get required => must;
  @override
  bool get showBanner => info != null && !hidden && !must;
  @override
  bool get checking => asking;
  @override
  bool? get lastCheckOk => lastOk;
  @override
  UpdateStage get stage => at;
  @override
  UpdateFailure? get failure => why;
  @override
  double get progress => done;
  @override
  bool get busy =>
      at == UpdateStage.downloading || at == UpdateStage.verifying || at == UpdateStage.starting;
  @override
  void start() {}
  @override
  Future<bool> check() async {
    checks++;
    return true;
  }

  @override
  void later() => change((u) => u.hidden = true);
  @override
  Future<void> install() async {
    installs++;
    change((u) => u.at = UpdateStage.downloading);
  }

  @override
  void cancel() {
    cancels++;
    change((u) => u.at = UpdateStage.idle);
  }

  @override
  void reset() {
    resets++;
    change((u) {
      u.at = UpdateStage.idle;
      u.why = null;
    });
  }

  @override
  void quitProgram() => quits++;

  @override
  void waive() {
    waives++;
    change((u) {
      u.must = false;
      u.at = UpdateStage.idle;
      u.why = null;
    });
  }

  void change(void Function(_Update u) f) {
    f(this);
    notifyListeners();
  }
}

final _info = UpdateInfo(
  version: '1.1.0',
  build: 50,
  url: Uri.parse('https://download.hum-track.com/windows/HumTrack-1.1.0-50-windows-x64-setup.exe'),
  sha256: '',
  size: 114063270,
  notesKo: '노트 탭이 더 잘 보여요.',
  notesEn: 'The notes tab is easier to read.',
);

void main() {
  final errors = <String>[];
  final opened = <Uri>[];
  late _Update update;

  Finder k(String key) => find.byKey(ValueKey(key));
  String textOf(WidgetTester tester, String key) => tester.widget<Text>(k(key)).data!;
  String richOf(WidgetTester tester, String key) => tester.widget<Text>(k(key)).textSpan!.toPlainText();

  Future<void> pump(WidgetTester tester, {String locale = 'ko', Widget? body}) async {
    useOfflineTestFonts();
    tester.view.physicalSize = const Size(1264, 681);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = LoopStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(
            body: body ??
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Column(children: [UpdateBanner(), Text('the songs')]),
                ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void noticeTest(String description, WidgetTesterCallback body, {TargetPlatform platform = TargetPlatform.windows}) {
    testWidgets(description, (tester) async {
      errors.clear();
      opened.clear();
      debugDefaultTargetPlatformOverride = platform;
      update = _Update();
      final before = AppUpdate.instance;
      AppUpdate.instance = update;
      AccountHost.openUrl = (url) async => opened.add(url);
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('overflowed')) errors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
        expect(errors, isEmpty);
      } finally {
        FlutterError.onError = onError;
        debugDefaultTargetPlatformOverride = null;
        AppUpdate.instance = before;
        AccountHost.reset();
        update.dispose();
      }
    });
  }

  noticeTest('nothing newer: no line', (tester) async {
    await pump(tester);
    expect(k('update-banner'), findsNothing);
    expect(find.text('the songs'), findsOneWidget);
  });

  for (final locale in ['ko', 'en']) {
    final ko = locale == 'ko';
    noticeTest('$locale: a newer build — one line with what changed, "later" and "update"', (tester) async {
      await pump(tester, locale: locale);
      update.change((u) => u.info = _info);
      await tester.pumpAndSettle();
      expect(k('update-banner'), findsOneWidget);
      expect(
        richOf(tester, 'update-banner-text'),
        ko
            ? '새 버전이 나왔어요 (1.1.0)  노트 탭이 더 잘 보여요.'
            : 'A new version is out (1.1.0)  The notes tab is easier to read.',
      );
      expect(find.descendant(of: k('update-banner-later'), matching: find.text(ko ? '나중에' : 'Later')), findsOneWidget);
      expect(find.descendant(of: k('update-banner-now'), matching: find.text(ko ? '업데이트' : 'Update')), findsOneWidget);

      // the window: what it is, what will happen
      await tester.tap(k('update-banner-now'));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'update-title'), ko ? '새 버전이 나왔어요' : 'A new version is out');
      expect(textOf(tester, 'update-version'), ko ? '1.1.0 · 109MB' : '1.1.0 · 109 MB');
      expect(textOf(tester, 'update-notes'), ko ? '노트 탭이 더 잘 보여요.' : 'The notes tab is easier to read.');
      expect(
        textOf(tester, 'update-body'),
        ko
            ? '설치하는 동안 프로그램이 닫혔다가 새 버전으로 다시 켜져요. 만든 곡은 그대로 있어요.'
            : 'The program closes while it installs and opens again as the new version. Your songs stay as they are.',
      );
      expect(k('update-quit'), findsNothing);

      // downloading: the bar, the percent, cancel
      await tester.tap(k('update-start'));
      await tester.pump();
      expect(update.installs, 1);
      update.change((u) => u.done = .42);
      await tester.pump();
      expect(textOf(tester, 'update-status'), ko ? '내려받는 중 42%' : 'Downloading 42%');
      expect(tester.widget<LinearProgressIndicator>(k('update-progress')).value, .42);
      expect(k('update-later'), findsNothing, reason: 'not closed while it downloads');

      update.change((u) => u.at = UpdateStage.verifying);
      await tester.pump();
      expect(textOf(tester, 'update-status'), ko ? '받은 파일을 확인하는 중' : 'Checking the downloaded file');
      expect(k('update-cancel'), findsNothing);

      update.change((u) => u.at = UpdateStage.starting);
      await tester.pump();
      expect(
        textOf(tester, 'update-status'),
        ko ? '설치를 시작해요. 프로그램이 닫혀요.' : 'Starting the installer. The program will close.',
      );

      // each failure in its own words, with the way out by hand
      for (final (failure, koText, enText) in [
        (UpdateFailure.download, '내려받지 못했어요. 인터넷 연결을 확인하고 다시 해 주세요.', 'Could not download. Check your internet connection and try again.'),
        (UpdateFailure.damaged, '받은 파일이 올바르지 않아서 지웠어요. 다시 해 주세요.', 'The downloaded file was not right, so it was removed. Please try again.'),
        (UpdateFailure.start, '설치를 시작하지 못했어요. 홈페이지에서 설치 파일을 받아 주세요.', 'Could not start the installer. Please get the installer from the website.'),
      ]) {
        update.change((u) {
          u.at = UpdateStage.failed;
          u.why = failure;
        });
        await tester.pump();
        expect(textOf(tester, 'update-failed'), ko ? koText : enText);
      }
      await tester.tap(k('update-web'));
      await tester.pump();
      expect(opened, [Uri.parse('https://hum-track.com/download')]);
      await tester.tap(k('update-retry'));
      await tester.pump();
      expect(update.installs, 2);
      expect(update.at, UpdateStage.downloading);
    });
  }

  noticeTest('"later" hides the line; the window closes with "later" and with Esc', (tester) async {
    update.info = _info;
    await pump(tester);
    await tester.tap(k('update-banner-now'));
    await tester.pumpAndSettle();
    await tester.tap(k('update-later'));
    await tester.pumpAndSettle();
    expect(k('update-dialog'), findsNothing);
    expect(k('update-banner'), findsOneWidget, reason: 'closing the window is not "later" for the line');
    await tester.tap(k('update-banner-later'));
    await tester.pumpAndSettle();
    expect(k('update-banner'), findsNothing);
  });

  noticeTest('cancel while it downloads goes back to the first page', (tester) async {
    update.info = _info;
    await pump(tester);
    await tester.tap(k('update-banner-now'));
    await tester.pumpAndSettle();
    await tester.tap(k('update-start'));
    await tester.pump();
    await tester.tap(k('update-cancel'));
    await tester.pumpAndSettle();
    expect(update.cancels, 1);
    expect(k('update-start'), findsOneWidget);
    expect(k('update-progress'), findsNothing);
  });

  for (final locale in ['ko', 'en']) {
    final ko = locale == 'ko';
    noticeTest('$locale: a build that must update gets the window at once; it only updates or closes the program', (tester) async {
      await pump(tester, locale: locale);
      update.change((u) {
        u.info = _info;
        u.must = true;
      });
      await tester.pumpAndSettle();
      expect(k('update-banner'), findsNothing, reason: 'the window says it');
      expect(k('update-dialog'), findsOneWidget);
      expect(textOf(tester, 'update-title'), ko ? '업데이트가 필요해요' : 'This version needs an update');
      expect(
        textOf(tester, 'update-required-body'),
        ko ? '이 버전은 더 쓸 수 없어요. 새 버전으로 업데이트해 주세요.' : 'This version can no longer be used. Please update to the new version.',
      );
      expect(k('update-later'), findsNothing);
      // not closed by a click beside it or by going back
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      final NavigatorState navigator = tester.state(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(k('update-dialog'), findsOneWidget);
      // the window is shown once, however often the service speaks
      update.change((u) => u.lastOk = true);
      await tester.pumpAndSettle();
      expect(k('update-dialog'), findsOneWidget);
      await tester.tap(k('update-quit'));
      await tester.pump();
      expect(update.quits, 1);
      await tester.tap(k('update-start'));
      await tester.pump();
      expect(update.installs, 1);
      // before anything was tried there is no way around it
      expect(k('update-waive'), findsNothing);
      // an update that cannot be had must not keep anyone out: after a
      // failure one can go on with this build ("later")
      update.change((u) {
        u.at = UpdateStage.failed;
        u.why = UpdateFailure.download;
      });
      await tester.pump();
      expect(k('update-close'), findsNothing);
      expect(k('update-quit'), findsOneWidget);
      expect(k('update-retry'), findsOneWidget);
      expect(
        find.descendant(of: k('update-web'), matching: find.text(ko ? '홈페이지에서 받기' : 'Get it from the website')),
        findsOneWidget,
      );
      expect(find.descendant(of: k('update-waive'), matching: find.text(ko ? '나중에' : 'Later')), findsOneWidget);
      await tester.tap(k('update-waive'));
      await tester.pumpAndSettle();
      expect(update.waives, 1);
      expect(k('update-dialog'), findsNothing);
      expect(k('update-banner'), findsOneWidget, reason: 'the line over the list takes over');
    });
  }

  // A check every six hours can find "must update" while a song is open.
  // "Close the program" from a window over the editor would lose what was
  // not saved yet.
  noticeTest('a build that must update is not told over an open song: the window waits for the list', (tester) async {
    await pump(tester);
    final NavigatorState navigator = tester.state(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('a song is open'))));
    await tester.pumpAndSettle();
    expect(find.text('a song is open'), findsOneWidget);
    update.change((u) {
      u.info = _info;
      u.must = true;
    });
    await tester.pumpAndSettle();
    expect(k('update-dialog'), findsNothing, reason: 'the song is on the screen');
    // more news from the service changes nothing
    update.change((u) => u.lastOk = true);
    await tester.pumpAndSettle();
    expect(k('update-dialog'), findsNothing);
    // back on the list
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('a song is open'), findsNothing);
    expect(k('update-dialog'), findsOneWidget);
    expect(textOf(tester, 'update-title'), '업데이트가 필요해요');
  });

  noticeTest('nor over another window on the list: it comes when that window is closed', (tester) async {
    await pump(tester);
    final context = tester.element(find.text('the songs'));
    showDialog<void>(context: context, builder: (_) => const AlertDialog(content: Text('settings')));
    await tester.pumpAndSettle();
    update.change((u) {
      u.info = _info;
      u.must = true;
    });
    await tester.pumpAndSettle();
    expect(k('update-dialog'), findsNothing);
    Navigator.of(tester.element(find.text('settings'))).pop();
    await tester.pumpAndSettle();
    expect(k('update-dialog'), findsOneWidget);
  });

  noticeTest('the sign-in screen shows the line too: someone who cannot get in can still update', (tester) async {
    update.info = _info;
    await pump(tester, body: const SignInScreen());
    expect(k('sign-in-gate'), findsOneWidget);
    expect(k('update-banner'), findsOneWidget);
    await tester.tap(k('update-banner-now'));
    await tester.pumpAndSettle();
    expect(k('update-dialog'), findsOneWidget);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS, TargetPlatform.macOS]) {
    noticeTest('${platform.name}: no line, whatever the service knows', (tester) async {
      update.info = _info;
      await pump(tester);
      expect(k('update-banner'), findsNothing);
    }, platform: platform);
  }

  group('Settings', () {
    Future<void> open(WidgetTester tester, String locale, {bool desktop = true}) async {
      await pump(
        tester,
        locale: locale,
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSettingsSheet(context, desktop: desktop),
            child: const Text('open'),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    String subOf(WidgetTester tester) => [
      for (final t in tester.widgetList<Text>(find.descendant(of: k('settings-version'), matching: find.byType(Text))))
        t.data,
    ].join(' | ');

    for (final locale in ['ko', 'en']) {
      final ko = locale == 'ko';
      noticeTest('$locale: the version row says what the last check found, checks again, and updates', (tester) async {
        await open(tester, locale);
        await tester.ensureVisible(k('settings-version'));
        // (the test has no platform package: the version itself is empty)
        expect(subOf(tester), ko ? '버전 |  | 업데이트 확인' : 'Version |  | Check for updates');
        await tester.tap(k('settings-version'));
        await tester.pump();
        expect(update.checks, 1);

        update.change((u) => u.asking = true);
        await tester.pump();
        expect(subOf(tester), contains(ko ? ' · 확인하는 중' : ' · Checking'));
        await tester.tap(k('settings-version'), warnIfMissed: false);
        await tester.pump();
        expect(update.checks, 1, reason: 'one at a time');

        update.change((u) {
          u.asking = false;
          u.lastOk = true;
        });
        await tester.pump();
        expect(subOf(tester), contains(ko ? ' · 최신 버전이에요' : ' · Up to date'));

        update.change((u) => u.lastOk = false);
        await tester.pump();
        expect(subOf(tester), contains(ko ? ' · 확인하지 못했어요' : ' · Could not check'));

        update.change((u) => u.info = _info);
        await tester.pump();
        expect(subOf(tester), contains(ko ? ' → 1.1.0 업데이트가 있어요' : ' → 1.1.0 update available'));
        expect(textOf(tester, 'settings-version-action'), ko ? '업데이트' : 'Update');
        await tester.tap(k('settings-version'));
        await tester.pumpAndSettle();
        expect(k('update-dialog'), findsOneWidget);
      });
    }

    noticeTest('the phones have no version row (their stores update them)', (tester) async {
      await open(tester, 'ko', desktop: false);
      expect(k('settings-version'), findsNothing);
    }, platform: TargetPlatform.android);
  });
}
