// ui-012 E (docs/specs/ui/ui-012-desktop-export.md): on desktop "Make a
// backup file" asks where (a save window; a folder window for several
// songs) and writes the .humtrack right there. The notice offers "Open
// folder"; nothing goes to the in-app "exported files". Cancelling the
// window makes nothing and says nothing. Phones keep their flow
// (songs_backup_ui_test.dart).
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
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

class _Picker extends FileSelectorPlatform with MockPlatformInterfaceMixin {
  String? path;
  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => path == null ? null : XFile(path!);
}

class _Store extends LoopStore {
  @override
  bool get loaded => true;
  @override
  bool get proActive => true;
}

void main() {
  late Directory root, chosen;
  late _Picker picker;
  late List<Map<String, Object?>> fileAsks, folderAsks;
  late List<(String, bool)> reveals;
  String? fileAnswer, folderAnswer;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('humtrack_backup_save_');
    chosen = Directory('${root.path}${Platform.pathSeparator}chosen')..createSync();
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    await LoopStorage.load();
    LoopPrefs.instance.exportFolder = '';
    picker = _Picker();
    FileSelectorPlatform.instance = picker;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => root.path,
    );
    fileAsks = [];
    folderAsks = [];
    reveals = [];
    fileAnswer = '${chosen.path}${Platform.pathSeparator}Mine.humtrack';
    folderAnswer = chosen.path;
    ExportHost.pickFile = ({required suggestedName, required typeLabel, required extension, initialDirectory}) async {
      fileAsks.add({'name': suggestedName, 'type': typeLabel, 'ext': extension, 'dir': initialDirectory});
      return fileAnswer;
    };
    ExportHost.pickFolder = ({initialDirectory}) async {
      folderAsks.add({'dir': initialDirectory});
      return folderAnswer;
    };
    ExportHost.reveal = (path, {required isFolder}) async => reveals.add((path, isFolder));
  });
  tearDown(() async {
    ExportHost.reset();
    LoopPrefs.instance.exportFolder = '';
    SongsScreen.debugDesktopOverride = null;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<_Store> show(WidgetTester tester, {String locale = 'ko'}) async {
    useOfflineTestFonts();
    SongsScreen.debugDesktopOverride = true;
    EditScreen.debugDesktopOverride = true;
    final store = _Store();
    await tester.runAsync(() async {
      await store.upsert(Song(id: 'lt2', title: 'Two'));
      await store.upsert(Song(id: 'lt1', title: 'Mine'));
    });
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
          home: const SongsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  Finder k(String key) => find.byKey(ValueKey(key));
  List<String> names(Directory d) =>
      d.existsSync() ? (d.listSync().map((e) => e.uri.pathSegments.lastWhere((s) => s.isNotEmpty)).toList()..sort()) : <String>[];
  Directory inApp() => Directory('${root.path}/looptap/exports');

  /// Real file work under the test clock: let it run until [done].
  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 60 && !done(); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    await tester.pump();
  }

  Future<void> cardBackup(WidgetTester tester, String title, {String locale = 'ko'}) async {
    final l = lookupL10n(Locale(locale));
    final card = find.ancestor(of: find.text(title), matching: find.byType(Stack)).first;
    await tester.tap(find.descendant(of: card, matching: find.byTooltip(l.ltCardMore)));
    await tester.pumpAndSettle();
    await tester.tap(k('card-backup'));
    await tester.pumpAndSettle(); // the menu closes, then the action starts
  }

  for (final locale in const ['ko', 'en']) {
    final ko = locale == 'ko';
    testWidgets('$locale: one song — a save window, the file right there, "Open folder"', (tester) async {
      LoopPrefs.instance.exportFolder = chosen.path;
      await show(tester, locale: locale);
      await cardBackup(tester, 'Mine', locale: locale);
      await until(tester, () => find.byType(SnackBar).evaluate().isNotEmpty);
      await tester.pumpAndSettle();
      expect(fileAsks, [
        {'name': 'Mine', 'type': ko ? 'HumTrack 백업 파일' : 'HumTrack backup file', 'ext': 'humtrack', 'dir': chosen.path},
      ]);
      expect(names(chosen), ['Mine.humtrack'], reason: 'no .part left');
      expect(File(fileAnswer!).lengthSync(), greaterThan(100));
      expect(names(inApp()), isEmpty, reason: 'nothing in the in-app exported files');
      expect(find.textContaining(ko ? '백업 파일을 만들었어요 · Mine.humtrack' : 'Backup file made · Mine.humtrack'), findsOneWidget);
      expect(find.textContaining(ko ? '내보낸 파일' : 'Exported files'), findsNothing);
      await tester.tap(find.text(ko ? '폴더 열기' : 'Open folder'));
      await tester.pump();
      expect(reveals, [(fileAnswer!, false)]);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('cancelling the save window makes nothing and says nothing', (tester) async {
    fileAnswer = null;
    await show(tester);
    await cardBackup(tester, 'Mine');
    await until(tester, () => false);
    expect(fileAsks, hasLength(1));
    expect(names(chosen), isEmpty);
    expect(names(inApp()), isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a folder that cannot be written: the reason, no half file', (tester) async {
    fileAnswer = '${root.path}${Platform.pathSeparator}no such folder${Platform.pathSeparator}Mine.humtrack';
    await show(tester);
    await cardBackup(tester, 'Mine');
    await until(tester, () => find.byType(SnackBar).evaluate().isNotEmpty);
    expect(find.text(lookupL10n(const Locale('ko')).ltBackupFailed), findsOneWidget);
    expect(names(chosen), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the file made on desktop opens again as a new song', (tester) async {
    final store = await show(tester);
    await cardBackup(tester, 'Mine');
    await until(tester, () => find.byType(SnackBar).evaluate().isNotEmpty);
    ScaffoldMessenger.of(tester.element(find.byType(SongsScreen))).removeCurrentSnackBar();
    await tester.pump();
    picker.path = fileAnswer;
    await tester.runAsync(() async {
      await tester.tap(k('songs-open-backup'));
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    await tester.pumpAndSettle();
    expect(store.songs.where((s) => s.title == 'Mine'), hasLength(2));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('several songs — a folder window, one file each, never over a file', (tester) async {
    File('${chosen.path}/Two.humtrack').writeAsStringSync('an older file');
    await show(tester);
    await tester.tap(k('songs-select'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mine'));
    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    await tester.tap(k('songs-export-picked'));
    await until(tester, () => find.byType(SnackBar).evaluate().isNotEmpty);
    await tester.pumpAndSettle();
    expect(folderAsks, hasLength(1));
    expect(fileAsks, isEmpty);
    expect(names(chosen), ['Mine.humtrack', 'Two (2).humtrack', 'Two.humtrack']);
    expect(File('${chosen.path}/Two.humtrack').readAsStringSync(), 'an older file');
    expect(names(inApp()), isEmpty);
    expect(find.textContaining('백업 파일 2개를 만들었어요'), findsOneWidget);
    expect(k('songs-select-bar'), findsNothing, reason: 'done: select mode ends');
    expect(LoopPrefs.instance.exportFolder, chosen.path);
    await tester.tap(find.text('폴더 열기'));
    await tester.pump();
    expect(reveals, [(chosen.path, true)]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('several songs: cancelling the folder window keeps the selection', (tester) async {
    folderAnswer = null;
    await show(tester);
    await tester.tap(k('songs-select'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mine'));
    await tester.pumpAndSettle();
    await tester.tap(k('songs-export-picked'));
    await until(tester, () => false);
    expect(names(chosen), isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    expect(k('songs-select-bar'), findsOneWidget);
    expect(find.text('1개 선택'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
