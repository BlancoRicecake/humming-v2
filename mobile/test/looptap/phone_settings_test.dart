// ui-025 D (docs/specs/ui/ui-025-phone-sheets.md, PWO-06): the phone's
// settings window. Two columns of 46 px rows, the five legal documents
// behind "terms and policies", the app's version and "delete account" on
// the bottom line.
//
// The numbers in the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/state/cloud_auto_backup.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/settings_sheet.dart';
import 'package:humming/services/locale_service.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneInsets, kPhoneLarge, kPhoneSmall;
import '../support/phone_sheets.dart';

class _Store extends LoopStore {
  bool signedIn = false;
  @override
  bool get loaded => true;
  @override
  bool get isSignedIn => signedIn;
}

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  late Directory root;
  late _Store store;
  final overflows = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_phone_settings_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    CloudAutoBackup.debugBuilt = true;
    PackageInfo.setMockInitialValues(
      appName: 'HumTrack',
      packageName: 'app.humtrack',
      version: '1.0.14',
      buildNumber: '48',
      buildSignature: '',
    );
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.haptics.value = true;
    LoopPrefs.instance.vocalLatencyMs.value = 110;
    store = _Store();
    overflows.clear();
  });
  tearDown(() async {
    CloudAutoBackup.debugBuilt = null;
    LocaleService.instance.selected.value = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<void> show(
    WidgetTester tester, {
    Size size = kPhone,
    EdgeInsets insets = EdgeInsets.zero,
    String locale = 'ko',
    bool long = false,
    double textScale = 1,
  }) async {
    final framework = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) {
        overflows.add(d.toString());
      } else {
        framework?.call(d);
      }
    };
    addTearDown(() => FlutterError.onError = framework);
    await openPhoneSheet(
      tester,
      store: store,
      size: size,
      insets: insets,
      locale: locale,
      long: long,
      textScale: textScale,
      open: (context) => showSettingsSheet(context),
    );
  }

  double scrollOf(WidgetTester tester, String side) =>
      tester.state<ScrollableState>(find.descendant(of: k('phone-sheet-$side'), matching: find.byType(Scrollable))).position.maxScrollExtent;

  const leftRows = ['settings-metronome', 'settings-haptics', 'settings-vocal-sync', 'settings-language'];
  const rightRows = ['settings-announcements', 'settings-analytics', 'settings-cloud-backup', 'settings-legal', 'settings-contact'];

  testWidgets('23. four rows on the left, five on the right, in order; no "exported files", "open backup", "about"', (tester) async {
    await show(tester);
    expect(find.text('설정'), findsOneWidget);
    final left = tester.getRect(k('phone-sheet-left')), right = tester.getRect(k('phone-sheet-right'));
    for (final (rows, column) in [(leftRows, left), (rightRows, right)]) {
      var last = double.negativeInfinity;
      for (final key in rows) {
        final r = tester.getRect(k(key));
        expect(column.contains(r.center), isTrue, reason: key);
        expect(r.top, greaterThan(last), reason: key);
        expect(r.height, greaterThanOrEqualTo(46), reason: key);
        last = r.top;
      }
    }
    for (final text in ['메트로놈 클릭', '햅틱', '보컬 싱크', '언어', '공지사항', '익명 사용 통계', '클라우드 백업', '약관과 정책', '문의하기']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('내보낸 파일'), findsNothing);
    expect(k('settings-open-backup'), findsNothing);
    expect(find.text('정보'), findsNothing);
    expect(find.textContaining('v0.4'), findsNothing);
    expect(overflows, isEmpty);
  });

  testWidgets('23. a build without the cloud: four rows on the right', (tester) async {
    CloudAutoBackup.debugBuilt = false;
    await show(tester);
    expect(k('settings-cloud-backup'), findsNothing);
    expect(k('settings-legal'), findsOneWidget);
  });

  testWidgets('24. a row with a switch takes the press anywhere; vocal sync steps by 10 ms; the language is picked', (tester) async {
    await show(tester);
    // (the words, far from the switch)
    await tester.tap(find.text('메트로놈 클릭'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.metro.value, isTrue);
    await tester.tap(find.text('햅틱'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.haptics.value, isFalse);
    // the switch itself still works
    await tester.tap(find.descendant(of: k('settings-metronome'), matching: find.byType(Switch)));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.metro.value, isFalse);

    for (final key in ['settings-vocal-sync-less', 'settings-vocal-sync-more']) {
      final size = tester.getSize(k(key));
      expect(size.width, greaterThanOrEqualTo(44), reason: key);
      expect(size.height, greaterThanOrEqualTo(44), reason: key);
    }
    expect(tester.widget<Text>(k('settings-vocal-sync-value')).data, '110ms');
    await tester.tap(k('settings-vocal-sync-more'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('settings-vocal-sync-value')).data, '120ms');
    expect(LoopPrefs.instance.vocalLatencyMs.value, 120);
    await tester.tap(k('settings-vocal-sync-less'));
    await tester.pumpAndSettle();
    await tester.tap(k('settings-vocal-sync-less'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.vocalLatencyMs.value, 100);

    expect(tester.getSize(k('settings-lang-en')).height, greaterThanOrEqualTo(44));
    await tester.tap(k('settings-lang-en'));
    await tester.pumpAndSettle();
    expect(LocaleService.instance.selected.value?.languageCode, 'en');
    await tester.tap(k('settings-lang-ko'));
    await tester.pumpAndSettle();
    expect(LocaleService.instance.selected.value?.languageCode, 'ko');
    expect(overflows, isEmpty);
  });

  testWidgets('25. "terms and policies": the five documents in the same window, and back', (tester) async {
    await show(tester);
    await tester.tap(k('settings-legal'));
    await tester.pumpAndSettle();
    expect(k('settings-legal-list'), findsOneWidget);
    expect(k('settings-phone'), findsNothing);
    expect(tester.widget<Text>(k('phone-sheet-title')).data, '약관과 정책');
    for (final key in ['settings-legal-notice', 'settings-legal-privacy', 'settings-legal-terms', 'settings-legal-refund', 'settings-legal-licenses']) {
      expect(k(key), findsOneWidget, reason: key);
      expect(tester.getSize(k(key)).height, greaterThanOrEqualTo(46), reason: key);
    }
    expect(scrollOf(tester, 'left'), 0);
    await tester.tap(k('phone-sheet-back'));
    await tester.pumpAndSettle();
    expect(k('settings-phone'), findsOneWidget);
    expect(k('settings-legal-list'), findsNothing);
    expect(overflows, isEmpty);
  });

  testWidgets('26. the bottom line: the real version; "delete account" only when signed in, with its confirm window', (tester) async {
    await show(tester);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('settings-app-version')).data, 'HumTrack 1.0.14');
    expect(k('settings-delete-account'), findsNothing);
    await tester.tap(k('phone-sheet-close'));
    await tester.pumpAndSettle();

    store.signedIn = true;
    await show(tester);
    expect(find.text('회원 탈퇴'), findsOneWidget);
    expect(tester.getSize(k('settings-delete-account')).height, greaterThanOrEqualTo(44));
    final sheet = phoneSheetRect(tester);
    expect(sheet.contains(tester.getCenter(k('settings-delete-account'))), isTrue);
    await tester.tap(k('settings-delete-account'));
    await tester.pumpAndSettle();
    expect(find.text('회원 탈퇴할까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(k('settings-phone'), findsOneWidget);
  });

  for (final (name, insets) in const [('844', EdgeInsets.zero), ('notch', kPhoneInsets)]) {
    testWidgets('27. 844 x 390 ($name), signed in, with the cloud row: everything in view without scrolling', (tester) async {
      store.signedIn = true;
      await show(tester, insets: insets);
      expect(scrollOf(tester, 'left'), 0);
      expect(scrollOf(tester, 'right'), 0);
      final sheet = phoneSheetRect(tester);
      for (final key in [...leftRows, ...rightRows, 'settings-app-version', 'settings-delete-account']) {
        final r = tester.getRect(k(key));
        expect(sheet.contains(r.topLeft) && sheet.contains(r.bottomRight), isTrue, reason: key);
      }
      expect(overflows, isEmpty);
    });
  }

  for (final (name, size, insets, locale, long, scale) in const [
    ('667', kPhoneSmall, EdgeInsets.zero, 'ko', false, 1.0),
    ('667 notch', kPhoneSmall, kPhoneInsets, 'ko', false, 1.0),
    ('932', kPhoneLarge, EdgeInsets.zero, 'ko', false, 1.0),
    ('en 667', kPhoneSmall, kPhoneInsets, 'en', false, 1.0),
    ('long 667', kPhoneSmall, kPhoneInsets, 'ko', true, 1.0),
    ('large text', kPhone, kPhoneInsets, 'ko', false, 1.5),
  ]) {
    testWidgets('27. nothing overflows, and every row is reached by scrolling: $name', (tester) async {
      store.signedIn = true;
      await show(tester, size: size, insets: insets, locale: locale, long: long, textScale: scale);
      await tester.ensureVisible(k('settings-language'));
      await tester.ensureVisible(k('settings-contact'));
      await tester.pumpAndSettle();
      final sheet = phoneSheetRect(tester);
      expect(sheet.contains(tester.getCenter(k('settings-contact'))), isTrue);
      await tester.tap(k('settings-legal'));
      await tester.pumpAndSettle();
      expect(k('settings-legal-list'), findsOneWidget);
      expect(overflows, isEmpty);
    });
  }
}
