// ui-013 A (docs/specs/ui/ui-013-save-and-backup.md): the save line under the
// title on desktop. A dot and a few words: grey "Not saved", lime
// "Saved · 14:02" (Ctrl+S) / "Auto-saved · 14:02" (12 s, on leave) / "Saved"
// (opened, nothing changed yet), red "Could not save" (a press tries again).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  final List<Song> _all = [];
  bool fail = false;
  int saves = 0;
  @override
  List<Song> get songs => _all;
  @override
  Future<void> upsert(Song song) async {
    if (fail) throw StateError('the disk said no');
    saves++;
    _all
      ..removeWhere((s) => s.id == song.id)
      ..add(song);
  }

  @override
  Future<void> sweepVocals() async {}
  @override
  bool get loaded => true;
  @override
  bool get proActive => true;
}

void main() {
  late Directory root;
  late _Store store;
  final errors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_save_state_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    store = _Store();
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Future<void> open(
    WidgetTester tester, {
    String locale = 'ko',
    bool desktop = true,
    bool inLibrary = true,
    Song? song,
    Size size = const Size(1280, 720),
  }) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    song ??= store.createBlank();
    if (inLibrary) store._all.add(song);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: song),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void editorTest(String description, WidgetTesterCallback body) {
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
      } finally {
        FlutterError.onError = onError;
      }
      expect(errors, isEmpty, reason: 'nothing overflows');
    });
  }

  Finder k(String key) => find.byKey(ValueKey(key));
  DesktopCommands commands(WidgetTester tester) => tester.widget<DesktopCommands>(find.byType(DesktopCommands));
  Color? dot(WidgetTester tester) => (tester.widget<Container>(k('top-save-dot')).decoration! as BoxDecoration).color;
  String line(WidgetTester tester) =>
      tester.widget<Text>(find.descendant(of: k('top-save-state'), matching: find.byType(Text))).data!;

  /// One edit: a new title (the same path as every edit, `_pushUndo`).
  Future<void> change(WidgetTester tester, String title) async {
    await tester.enterText(k('top-title'), title);
    await tester.pump();
  }

  /// Ctrl+S (the command the shortcut runs).
  Future<void> save(WidgetTester tester) async {
    commands(tester).save();
    await tester.pump();
    await tester.pump();
  }

  /// The save-failed notice at the bottom stays for a few seconds.
  Future<void> letNoticeGo(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
  }

  final time = RegExp(r'\d\d:\d\d$');

  for (final locale in const ['ko', 'en']) {
    final ko = locale == 'ko';
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      editorTest('$locale ${size.width.toInt()}: a song just opened says "Saved", an edit says "Not saved"', (tester) async {
        await open(tester, locale: locale, size: size);
        expect(line(tester), ko ? '저장됨' : 'Saved', reason: 'nothing to save yet (it used to be an empty line)');
        expect(dot(tester), LT.lime);
        expect(k('top-save-retry'), findsNothing);

        await change(tester, 'Night drive');
        expect(line(tester), ko ? '저장 안 됨' : 'Not saved');
        expect(dot(tester), LT.t2, reason: 'a grey dot');
        expect(store.saves, 0);
      });
    }

    editorTest('$locale: Ctrl+S says "Saved · time", the 12 s save says "Auto-saved · time"', (tester) async {
      await open(tester, locale: locale);
      await change(tester, 'Night drive');
      await save(tester);
      expect(store.saves, 1);
      expect(line(tester), startsWith(ko ? '저장됨 · ' : 'Saved · '));
      expect(time.hasMatch(line(tester)), isTrue, reason: line(tester));
      expect(dot(tester), LT.lime);

      // changed again: back to "not saved"
      await change(tester, 'Night drive 2');
      expect(line(tester), ko ? '저장 안 됨' : 'Not saved');
      expect(dot(tester), LT.t2);

      // the 12 s autosave
      await tester.pump(const Duration(seconds: 13));
      await tester.pump();
      expect(store.saves, 2);
      expect(line(tester), startsWith(ko ? '자동 저장됨 · ' : 'Auto-saved · '));
      expect(time.hasMatch(line(tester)), isTrue, reason: line(tester));
      expect(dot(tester), LT.lime);

      // and Ctrl+S after that is "Saved" again, not "Auto-saved"
      await change(tester, 'Night drive 3');
      await save(tester);
      expect(line(tester), startsWith(ko ? '저장됨 · ' : 'Saved · '));
    });

    editorTest('$locale: a failed save is a red line, a press on it saves again', (tester) async {
      await open(tester, locale: locale);
      await change(tester, 'Night drive');
      store.fail = true;
      await save(tester);
      expect(line(tester), ko ? '저장하지 못했어요' : 'Could not save');
      expect(dot(tester), LT.danger);
      expect(
        find.ancestor(
          of: k('top-save-state'),
          matching: find.byWidgetPredicate((w) => w is Tooltip && w.message == (ko ? '다시 저장하기' : 'Save again')),
        ),
        findsOneWidget,
      );
      expect(find.byType(SnackBar), findsOneWidget, reason: 'the notice at the bottom stays as it was');

      // pressing while it still fails: still red
      await tester.tap(k('top-save-retry'));
      await tester.pump();
      await tester.pump();
      expect(line(tester), ko ? '저장하지 못했어요' : 'Could not save');
      expect(store.saves, 0);

      // an edit does not hide the failure
      await change(tester, 'Night drive 2');
      expect(dot(tester), LT.danger);

      // the disk is back: the press saves, the red is gone
      store.fail = false;
      await tester.tap(k('top-save-retry'));
      await tester.pump();
      await tester.pump();
      expect(store.saves, 1);
      expect(store.songs.single.title, 'Night drive 2');
      expect(line(tester), startsWith(ko ? '저장됨 · ' : 'Saved · '));
      expect(dot(tester), LT.lime);
      expect(k('top-save-retry'), findsNothing);
      await letNoticeGo(tester);
    });
  }

  editorTest('a failed autosave turns red, the next autosave that lands clears it', (tester) async {
    await open(tester);
    await change(tester, 'Night drive');
    store.fail = true;
    await tester.pump(const Duration(seconds: 13));
    await tester.pump();
    expect(line(tester), '저장하지 못했어요');
    expect(dot(tester), LT.danger);

    store.fail = false;
    await tester.pump(const Duration(seconds: 12));
    await tester.pump();
    expect(store.saves, 1);
    expect(line(tester), startsWith('자동 저장됨 · '));
    expect(dot(tester), LT.lime);
    await letNoticeGo(tester);
  });

  editorTest('a brand-new song nobody touched also says "Saved" and is not written', (tester) async {
    await open(tester, inLibrary: false);
    expect(line(tester), '저장됨');
    expect(dot(tester), LT.lime);
    await tester.pump(const Duration(seconds: 13));
    await tester.pump();
    expect(store.saves, 0, reason: 'an untouched new song earns no library slot (as before)');
    expect(line(tester), '저장됨');
  });

  editorTest('a new song that already has notes (a MIDI file) is "Not saved" until its first save', (tester) async {
    final song = store.createBlank();
    song.sections.first.tracks['melody'] = TrackData(
      notes: [PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4, velocity: 96)],
    );
    await open(tester, inLibrary: false, song: song);
    expect(line(tester), '저장 안 됨', reason: 'nothing of it is in the library yet');
    expect(dot(tester), LT.t2);
    await tester.pump(const Duration(seconds: 13));
    await tester.pump();
    expect(store.saves, 1);
    expect(line(tester), startsWith('자동 저장됨 · '));
    expect(dot(tester), LT.lime);
  });

  editorTest('phone: the save line is the old one (no dot)', (tester) async {
    await open(tester, desktop: false, size: const Size(390, 844));
    expect(k('top-save-state'), findsNothing);
    expect(k('top-save-dot'), findsNothing);
  });
}
