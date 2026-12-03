// ui-013 B · C (docs/specs/ui/ui-013-save-and-backup.md): the desktop song
// list and Settings. Every icon button on top says what it is; "Open a backup
// file" lives on the song list only; the card menu puts Export and "Make a
// backup file" first, each with a line of explanation; Settings drops
// haptics, "Exported files" and "Open backup", and keeps the five legal
// documents behind one "Terms and policies" row. Phones are as they were.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/state/project_backup.dart';
import 'package:humming/screens/legal_doc_screen.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

class _Picker extends FileSelectorPlatform with MockPlatformInterfaceMixin {
  String? path;
  int opened = 0;
  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    opened++;
    return path == null ? null : XFile(path!);
  }
}

class _Store extends LoopStore {
  @override
  bool get loaded => true;
  @override
  bool get proActive => true; // no quota gate in the way
}

void main() {
  late Directory root;
  late _Picker picker;
  final errors = <String>[];

  setUp(() async {
    root = await Directory.systemTemp.createTemp('humtrack_songs_backup_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    await LoopStorage.load();
    picker = _Picker();
    FileSelectorPlatform.instance = picker;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => root.path,
    );
  });
  tearDown(() async {
    SongsScreen.debugDesktopOverride = null;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<_Store> show(
    WidgetTester tester, {
    String locale = 'ko',
    bool desktop = true,
    Size size = const Size(1280, 720),
  }) async {
    useOfflineTestFonts();
    SongsScreen.debugDesktopOverride = desktop;
    EditScreen.debugDesktopOverride = desktop;
    final store = _Store();
    await tester.runAsync(() => store.upsert(Song(id: 'lt1', title: 'Mine')));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const SongsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  void uiTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      errors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('overflowed')) errors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        FlutterError.onError = onError;
      }
      expect(errors, isEmpty, reason: 'nothing overflows');
    });
  }

  Finder k(String key) => find.byKey(ValueKey(key));
  bool tooltip(String key, String message) =>
      find.ancestor(of: k(key), matching: find.byWidgetPredicate((w) => w is Tooltip && w.message == message)).evaluate().isNotEmpty ||
      find.descendant(of: k(key), matching: find.byWidgetPredicate((w) => w is Tooltip && w.message == message)).evaluate().isNotEmpty;
  List<String?> menu(WidgetTester tester) =>
      tester.widgetList<PopupMenuItem<String>>(find.byType(PopupMenuItem<String>)).map((i) => i.value).toList();
  double y(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy;

  for (final locale in const ['ko', 'en']) {
    final ko = locale == 'ko';
    final l = lookupL10n(Locale(locale));
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      final tag = '$locale ${size.width.toInt()}';

      uiTest('$tag: the five icon buttons on top say what they are', (tester) async {
        await show(tester, locale: locale, size: size);
        expect(tooltip('songs-announcements', ko ? '공지사항' : 'Announcements'), isTrue);
        expect(tooltip('songs-open-backup', ko ? '백업 파일 열기' : 'Open a backup file'), isTrue);
        expect(tooltip('songs-select', ko ? '여러 곡 고르기' : 'Select several songs'), isTrue);
        expect(tooltip('songs-settings', ko ? '설정' : 'Settings'), isTrue);
        expect(tooltip('songs-account', ko ? '계정' : 'Account'), isTrue);
        // in the order of the design: announcements, backup, select … new song
        final xs = [
          for (final key in const ['songs-announcements', 'songs-open-backup', 'songs-select', 'songs-settings', 'songs-account', 'songs-new'])
            tester.getTopLeft(k(key)).dx,
        ];
        expect(xs, [...xs]..sort(), reason: '$xs');
        expect(k('songs-import-midi'), findsNothing, reason: 'the MIDI file is in the "new song" window (ui-006)');
      });

      uiTest('$tag: the card menu — Export and "Make a backup file" first, each with a line', (tester) async {
        await show(tester, locale: locale, size: size);
        await tester.tap(find.byTooltip(l.ltCardMore));
        await tester.pumpAndSettle();
        expect(menu(tester), ['export', 'backup', 'rename', 'duplicate', 'delete']);
        expect(
          find.descendant(of: k('card-export'), matching: find.text(ko ? '음악 파일로 (오디오 · MIDI · 스템)' : 'As music files (audio · MIDI · stems)')),
          findsOneWidget,
        );
        expect(find.descendant(of: k('card-backup'), matching: find.text(ko ? '백업 파일 만들기' : 'Make a backup file')), findsOneWidget);
        expect(
          find.descendant(of: k('card-backup'), matching: find.text(ko ? '나중에 다시 열 수 있는 작업 파일' : 'A working file you can open again later')),
          findsOneWidget,
        );
        // the hint sits under its name, inside the row
        final name = tester.getRect(find.text(l.backupMake));
        final hint = tester.getRect(k('card-backup-hint'));
        expect(hint.top, greaterThanOrEqualTo(name.bottom));
        expect(tester.getRect(k('card-backup')).bottom, greaterThanOrEqualTo(hint.bottom));
      });

      uiTest('$tag: Settings — no haptics, files or backup; the legal documents behind one row', (tester) async {
        await show(tester, locale: locale, size: size);
        await tester.tap(k('songs-settings'));
        await tester.pumpAndSettle();
        expect(find.text(l.ltSettingsHaptics), findsNothing);
        expect(find.text(l.ltFilesTitle), findsNothing);
        expect(k('settings-open-backup'), findsNothing);
        expect(find.text(l.ltBackupOpen), findsNothing);
        expect(find.text(l.privacyTitle), findsNothing, reason: 'the documents are one press further');
        // the order of the design
        final rows = [
          l.ltSettingsMetronome,
          l.ltSettingsVocalSync,
          l.menuLanguage,
          l.annTitle,
          l.ltSettingsAnalytics,
          l.settingsLegal,
          l.ltSettingsContact,
          l.ltSettingsAbout,
        ];
        final ys = [for (final r in rows) y(tester, r)];
        expect(ys, [...ys]..sort(), reason: '$rows $ys');

        await tester.ensureVisible(k('settings-legal'));
        await tester.pumpAndSettle();
        await tester.tap(k('settings-legal'));
        await tester.pumpAndSettle();
        expect(k('settings-legal-list'), findsOneWidget);
        expect(find.text(ko ? '약관과 정책' : 'Terms and policies'), findsOneWidget);
        for (final doc in [l.policyNoticeTitle, l.privacyTitle, l.termsTitle, l.refundScreenTitle, l.ltSettingsOpenSource]) {
          expect(find.text(doc), findsOneWidget, reason: doc);
        }
        expect(find.text(l.ltSettingsMetronome), findsNothing);

        // ← brings the list back
        await tester.tap(k('settings-legal-back'));
        await tester.pumpAndSettle();
        expect(k('settings-legal-list'), findsNothing);
        expect(find.text(l.ltSettingsMetronome), findsOneWidget);
        expect(k('settings-legal'), findsOneWidget);
      });
    }

    uiTest('$locale: select mode says "Make a backup file"', (tester) async {
      await show(tester, locale: locale);
      await tester.tap(k('songs-select'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: k('songs-export-picked'), matching: find.text(ko ? '백업 파일 만들기' : 'Make a backup file')), findsOneWidget);
      expect(find.text(l.ltSongsExportPicked), findsNothing);
    });
  }

  uiTest('a legal document opens from the inner list (two presses from Settings)', (tester) async {
    await show(tester);
    await tester.tap(k('songs-settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(k('settings-legal'));
    await tester.pumpAndSettle();
    await tester.tap(k('settings-legal'));
    await tester.pumpAndSettle();
    await tester.tap(k('settings-legal-terms'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LegalDocScreen), findsOneWidget);
  });

  uiTest('"Open a backup file" on the song list adds the backup as a new song', (tester) async {
    final store = await show(tester);
    late File made;
    await tester.runAsync(() async {
      made = (await createProjectBackup(store.songs.single)).file;
    });
    expect(made.existsSync(), isTrue);

    // cancelled: nothing happens, nothing is said
    picker.path = null;
    await tester.tap(k('songs-open-backup'));
    await tester.pumpAndSettle();
    expect(picker.opened, 1);
    expect(find.byType(SnackBar), findsNothing);
    expect(store.songs, hasLength(1));

    picker.path = made.path;
    await tester.runAsync(() async {
      await tester.tap(k('songs-open-backup'));
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    await tester.pumpAndSettle();
    expect(picker.opened, 2);
    expect(store.songs.where((s) => s.title == 'Mine'), hasLength(2));
    expect(find.textContaining('Mine'), findsWidgets);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  // (ui-024: the phone's list has its own row and menu order now:
  // test/looptap/phone_songs_test.dart)
  uiTest('phone: its own row and menu; its own settings', (tester) async {
    await show(tester, desktop: false, size: const Size(1000, 700));
    final l = lookupL10n(const Locale('ko'));
    expect(k('songs-open-backup'), findsOneWidget);
    expect(k('songs-select'), findsNothing);
    expect(tooltip('songs-account', l.songsAccountTip), isTrue);

    await tester.tap(find.byTooltip(l.ltCardMore));
    await tester.pumpAndSettle();
    expect(menu(tester), ['export', 'backup', 'rename', 'duplicate', 'select', 'delete']);
    expect(k('card-export-hint'), findsNothing);
    expect(k('card-backup-hint'), findsNothing);
    await tester.tap(k('card-select'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: k('songs-select-bar'), matching: find.text(l.ltBackupMake)), findsOneWidget);
    await tester.tap(k('songs-select-done'));
    await tester.pumpAndSettle();

    await tester.tap(k('songs-settings'));
    await tester.pumpAndSettle();
    // ui-025 D: the phone's settings are its own two columns
    expect(k('settings-phone'), findsOneWidget);
    expect(find.text(l.ltSettingsHaptics), findsOneWidget);
    expect(find.text(l.ltFilesTitle), findsNothing, reason: 'in the export window now');
    expect(k('settings-open-backup'), findsNothing, reason: 'on the top row of the list');
    expect(k('settings-legal'), findsOneWidget);
    expect(find.text(l.privacyTitle), findsNothing, reason: 'behind "terms and policies"');
  });
}
