// ui-012 (docs/specs/ui/ui-012-desktop-export.md): the desktop export panel.
// Range, three format cards (one picked), "Export" → a save window → the
// file is made where the user chose, with the progress and "Cancel" in the
// button's place; done = the panel closes and a notice offers "Open
// folder". A free user sees the same panel and meets the subscription
// window on the button only. No share row, no "exported files", no chance
// options. The save window, the file manager and the render are stand-ins
// here (desktop_export_real_test.dart runs the real render).
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/export_job.dart';
import 'package:humming/looptap/music/mp3_encoder.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  bool pro = true;
  final List<Song> _all = [];
  @override
  List<Song> get songs => _all;
  @override
  Future<void> upsert(Song song) async {}
  @override
  Future<void> sweepVocals() async {}
  @override
  bool get loaded => true;
  @override
  bool get proActive => pro;
  void subscribe() {
    pro = true;
    notifyListeners();
  }
}

Section _section(String id, int bars, {int repeats = 1}) =>
    Section(id: id, name: id, bars: bars, repeats: repeats)
      ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4, velocity: 96)]);

ExportSong _song({int sections = 3}) => ExportSong(
  title: 'Untitled loop 4',
  songId: 'lt4',
  sections: [_section('A', 2), if (sections > 1) _section('B', 4), if (sections > 2) _section('C', 2)],
  activeSection: sections > 1 ? 1 : 0,
  bpm: 92,
  trackNames: const {'melody': 'Melody'},
);

void main() {
  late Directory root;
  late _Store store;
  final errors = <String>[];

  // what the stand-in windows were asked and what they answer
  late List<Map<String, Object?>> fileAsks, folderAsks;
  late List<(String, bool)> reveals;
  String? fileAnswer, folderAnswer;
  // the stand-in maker: what it was asked, and how it ends
  late List<ExportRequest> made;
  late List<ExportJob> jobs;
  Completer<ExportResult>? hold;
  Object? fail;

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_export_drawer_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance
      ..exportFormat = 'audio'
      ..exportAudioType = 'wav'
      ..exportFolder = '';
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
    store = _Store();
    fileAsks = [];
    folderAsks = [];
    reveals = [];
    fileAnswer = r'C:\Music\HumTrack\Untitled loop 4.wav';
    folderAnswer = r'C:\Music\HumTrack';
    made = [];
    jobs = [];
    hold = null;
    fail = null;
    Mp3Encoder.debugEncode = (wav, mp3, {job, from = 0, to = 1}) async {};
    ExportHost.pickFile = ({required suggestedName, required typeLabel, required extension, initialDirectory}) async {
      fileAsks.add({'name': suggestedName, 'type': typeLabel, 'ext': extension, 'dir': initialDirectory});
      return fileAnswer;
    };
    ExportHost.pickFolder = ({initialDirectory}) async {
      folderAsks.add({'dir': initialDirectory});
      return folderAnswer;
    };
    ExportHost.reveal = (path, {required isFolder}) async => reveals.add((path, isFolder));
    DesktopExportDrawer.debugMaker = (request, job) async {
      made.add(request);
      jobs.add(job);
      job.step.value = switch ((request.format, request.audioType)) {
        (ExportFormat.midi, _) => 'midi',
        (ExportFormat.stems, _) => 'stems',
        _ => 'audio',
      };
      final failure = fail;
      if (failure != null) throw failure;
      final waiting = hold;
      if (waiting != null) {
        final stopped = Completer<ExportResult>();
        void stop() {
          if (!stopped.isCompleted) stopped.completeError(const ExportCancelled());
        }

        job.onCancel(stop);
        return Future.any([waiting.future, stopped.future]);
      }
      return ExportResult(
        files:
            request.format == ExportFormat.stems
                ? [for (final n in ['Melody', 'Bass', 'Drums']) File('${request.target}\\${request.title} - $n.wav')]
                : [File(request.target)],
      );
    };
    DesktopExportDrawer.debugPaywall = null;
  });
  tearDown(() async {
    ExportHost.reset();
    DesktopExportDrawer.debugMaker = null;
    DesktopExportDrawer.debugPaywall = null;
    Mp3Encoder.debugEncode = null;
    LoopPrefs.instance
      ..exportFormat = 'audio'
      ..exportAudioType = 'wav'
      ..exportFolder = '';
    LoopPrefs.instance.resetGridLayout();
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  /// A screen with one button that opens the panel for [song].
  Future<void> show(
    WidgetTester tester, {
    String locale = 'ko',
    Size size = const Size(1280, 720),
    ExportSong? song,
    bool open = true,
  }) async {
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
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => Center(
                    child: TextButton(
                      onPressed: () => showDesktopExportDrawer(context, song ?? _song()),
                      child: const Text('open'),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
    if (open) {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }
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
      } finally {
        FlutterError.onError = onError;
      }
      expect(errors, isEmpty, reason: 'nothing overflows');
    });
  }

  Finder k(String key) => find.byKey(ValueKey(key));
  bool picked(WidgetTester tester, String id) =>
      ((tester.widget<Container>(k('export-format-$id-mark')).decoration! as BoxDecoration).border! as Border).top.color == LT.lime;
  Future<void> go(WidgetTester tester) async {
    await tester.tap(k('export-go'));
    await tester.pump();
    await tester.pump();
  }

  for (final locale in const ['ko', 'en']) {
    final ko = locale == 'ko';
    final l = lookupL10n(Locale(locale));
    for (final size in const [Size(1280, 720), Size(960, 600)]) {
      uiTest('$locale ${size.width.toInt()}: range, three cards, one button — nothing else', (tester) async {
        await show(tester, locale: locale, size: size);
        expect(tester.getSize(k('export-drawer')).width, 430);
        expect(find.text(l.ltExportTitle('Untitled loop 4')), findsOneWidget);
        expect(find.text(l.ltExportMeta(3, 8, 92)), findsOneWidget);
        expect(find.descendant(of: k('export-scope-song'), matching: find.text(ko ? '곡 전체' : 'Whole song')), findsOneWidget);
        expect(
          find.descendant(of: k('export-scope-section'), matching: find.text(ko ? '이 섹션만 (B)' : 'This section only (B)')),
          findsOneWidget,
          reason: 'the section the editor shows',
        );
        for (final id in const ['audio', 'midi', 'stems']) {
          expect(k('export-format-$id'), findsOneWidget);
        }
        expect(picked(tester, 'audio'), isTrue);
        expect(picked(tester, 'midi'), isFalse);
        expect(picked(tester, 'stems'), isFalse);
        expect(find.text(ko ? '바로 들을 수 있는 음악 파일이에요. 친구에게 보내거나 올릴 때 써요.' : l.exportAudioDesc), findsOneWidget);
        expect(find.text(l.exportMidiDesc), findsOneWidget);
        expect(find.text(l.exportStemsDesc), findsOneWidget);
        expect(k('export-audio-wav'), findsOneWidget);
        expect(k('export-audio-mp3'), findsOneWidget);
        expect(tester.widget<Text>(k('export-audio-hint')).data, ko ? 'WAV는 소리가 가장 좋고 파일이 커요.' : 'WAV sounds best and makes a big file.');
        expect(find.descendant(of: k('export-go'), matching: find.text(ko ? '내보내기' : 'Export')), findsOneWidget);
        expect(k('export-go-pro'), findsNothing, reason: 'a subscriber');
        expect(k('export-pro-note'), findsNothing);
        // gone on desktop
        expect(find.text(l.ltExportShareTitle), findsNothing);
        expect(find.text(l.ltFilesTitle), findsNothing);
        expect(find.text(l.ltExportFooter), findsNothing);
        expect(k('export-midi-all-notes'), findsNothing);
        expect(k('export-new-variation'), findsNothing);
        // the whole panel is inside the window
        expect(tester.getRect(k('export-go')).bottom, lessThanOrEqualTo(size.height));

        // MP3: its own line
        await tester.tap(k('export-audio-mp3'));
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(k('export-audio-hint')).data, ko ? 'MP3는 파일이 작아서 보내기 편해요.' : 'MP3 makes a small file that is easy to send.');
        // another card: the WAV | MP3 switch belongs to the audio card only
        await tester.tap(k('export-format-midi'));
        await tester.pumpAndSettle();
        expect(picked(tester, 'midi'), isTrue);
        expect(picked(tester, 'audio'), isFalse);
        expect(k('export-audio-wav'), findsNothing);
        await tester.ensureVisible(k('export-format-stems'));
        await tester.pumpAndSettle();
        await tester.tap(k('export-format-stems'));
        await tester.pumpAndSettle();
        expect(picked(tester, 'stems'), isTrue);
      });
    }

    uiTest('$locale: Export → the save window → made there → a notice with "Open folder"', (tester) async {
      LoopPrefs.instance.exportFolder = root.path;
      hold = Completer<ExportResult>();
      await show(tester, locale: locale);
      await go(tester);
      expect(fileAsks, [
        {'name': 'Untitled loop 4', 'type': ko ? 'WAV 오디오' : 'WAV audio', 'ext': 'wav', 'dir': root.path},
      ]);
      expect(made.single.target, r'C:\Music\HumTrack\Untitled loop 4.wav');
      expect(made.single.format, ExportFormat.audio);
      expect(made.single.audioType, ExportAudioType.wav);
      expect(made.single.sectionOnly, isFalse);
      expect(made.single.sections, hasLength(3));
      expect(LoopPrefs.instance.exportFolder, r'C:\Music\HumTrack', reason: 'the folder is remembered');

      // in the button's place: what is made, how far, Cancel
      expect(k('export-go'), findsNothing);
      expect(tester.widget<Text>(k('export-busy-label')).data, ko ? '오디오를 만드는 중이에요' : 'Making the audio');
      jobs.single.report(.62);
      await tester.pump();
      expect(tester.widget<Text>(k('export-percent')).data, '62%');
      expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, closeTo(.62, .001));
      expect(find.descendant(of: k('export-cancel'), matching: find.text(ko ? '취소' : 'Cancel')), findsOneWidget);
      // the panel cannot be closed while a file is made
      await tester.tapAt(const Offset(20, 300));
      await tester.pumpAndSettle();
      expect(k('export-drawer'), findsOneWidget);
      expect(k('export-busy'), findsOneWidget);

      hold!.complete(ExportResult(files: [File(r'C:\Music\HumTrack\Untitled loop 4.wav')]));
      await tester.pumpAndSettle();
      expect(k('export-drawer'), findsNothing, reason: 'done: the panel closes');
      expect(find.text(ko ? '내보냈어요 · Untitled loop 4.wav' : 'Exported · Untitled loop 4.wav'), findsOneWidget);
      await tester.tap(find.text(ko ? '폴더 열기' : 'Open folder'));
      await tester.pump();
      expect(reveals, [(r'C:\Music\HumTrack\Untitled loop 4.wav', false)]);
    });

    uiTest('$locale: a failure keeps the panel, says why, and the button tries again', (tester) async {
      fail = const FileSystemException('access denied');
      await show(tester, locale: locale);
      await go(tester);
      await tester.pumpAndSettle();
      expect(k('export-drawer'), findsOneWidget);
      expect(tester.widget<Text>(k('export-error')).data, ko ? '그 자리에 저장하지 못했어요. 다른 폴더를 골라 주세요.' : 'Could not save there. Pick another folder.');
      expect(find.descendant(of: k('export-go'), matching: find.text(ko ? '다시 시도' : 'Try again')), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      fail = const Mp3Exception(Mp3Problem.noEncoder);
      await go(tester);
      await tester.pumpAndSettle();
      expect(fileAsks, hasLength(2), reason: 'again from the save window');
      expect(tester.widget<Text>(k('export-error')).data, ko ? '이 PC에서는 MP3를 만들 수 없어요. WAV로 내보내 주세요.' : 'This PC cannot make MP3 files. Export as WAV instead.');

      fail = const ExportNothing();
      await go(tester);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(k('export-error')).data, ko ? '내보낼 트랙이 없어요.' : 'There is no track to export.');

      // a change of mind clears the old reason
      await tester.tap(k('export-format-midi'));
      await tester.pumpAndSettle();
      expect(k('export-error'), findsNothing);
      expect(find.descendant(of: k('export-go'), matching: find.text(ko ? '내보내기' : 'Export')), findsOneWidget);

      fail = null;
      fileAnswer = r'C:\Music\x.mid';
      await go(tester);
      await tester.pumpAndSettle();
      expect(k('export-drawer'), findsNothing);
      expect(find.text(ko ? '내보냈어요 · x.mid' : 'Exported · x.mid'), findsOneWidget);
    });

    uiTest('$locale: a free user sees the panel; the button opens the subscription window', (tester) async {
      store.pro = false;
      var paywalls = 0;
      var subscribe = false;
      DesktopExportDrawer.debugPaywall = (context) async {
        paywalls++;
        if (subscribe) store.subscribe();
      };
      await show(tester, locale: locale);
      expect(k('export-drawer'), findsOneWidget, reason: 'no subscription window first');
      expect(paywalls, 0);
      expect(k('export-go-pro'), findsOneWidget);
      expect(tester.widget<Text>(k('export-pro-note')).data, ko ? '내보내기는 PRO에서 쓸 수 있어요' : 'Export is part of PRO');

      // picks made before the subscription window stay
      await tester.tap(k('export-scope-section'));
      await tester.tap(k('export-audio-mp3'));
      await tester.pumpAndSettle();
      await go(tester);
      await tester.pumpAndSettle();
      expect(paywalls, 1);
      expect(fileAsks, isEmpty, reason: 'closed without subscribing: nothing happens');
      expect(made, isEmpty);
      expect(k('export-drawer'), findsOneWidget);

      subscribe = true;
      fileAnswer = r'C:\Music\Untitled loop 4 - B.mp3';
      await go(tester);
      await tester.pumpAndSettle();
      expect(paywalls, 2);
      expect(fileAsks.single, containsPair('name', 'Untitled loop 4 - B'), reason: 'straight on to the save window');
      expect(fileAsks.single, containsPair('ext', 'mp3'));
      expect(made.single.sectionOnly, isTrue);
      expect(made.single.audioType, ExportAudioType.mp3);
      expect(k('export-drawer'), findsNothing);
    });
  }

  uiTest('cancelling the save window makes nothing and stays on the panel', (tester) async {
    fileAnswer = null;
    await show(tester);
    await go(tester);
    await tester.pumpAndSettle();
    expect(fileAsks, hasLength(1));
    expect(made, isEmpty);
    expect(k('export-drawer'), findsOneWidget);
    expect(k('export-go'), findsOneWidget);
    expect(k('export-error'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  uiTest('"Cancel" while making stops it, removes what was written, keeps the panel', (tester) async {
    hold = Completer<ExportResult>();
    await show(tester);
    await go(tester);
    final half = File('${root.path}/half.wav.part')..writeAsStringSync('half');
    jobs.single.written.add(half);
    await tester.tap(k('export-cancel'));
    // removing the half file is real file work: let it run, step by step
    for (var i = 0; i < 40 && k('export-go').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(jobs.single.cancelled, isTrue);
    expect(half.existsSync(), isFalse);
    expect(k('export-drawer'), findsOneWidget);
    expect(k('export-go'), findsOneWidget, reason: 'back to the button');
    expect(k('export-error'), findsNothing, reason: 'a cancel is not a failure');
    expect(find.byType(SnackBar), findsNothing);
  });

  uiTest('"this section only": that section, its name in the file name; the range starts over next time', (tester) async {
    await show(tester);
    await tester.tap(k('export-scope-section'));
    await tester.pumpAndSettle();
    fileAnswer = r'C:\Music\Untitled loop 4 - B.wav';
    await go(tester);
    await tester.pumpAndSettle();
    expect(fileAsks.single, containsPair('name', 'Untitled loop 4 - B'));
    expect(made.single.sectionOnly, isTrue);
    expect(made.single.sections.single.id, 'B');
    expect(made.single.title, 'Untitled loop 4 - B');

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    fileAnswer = r'C:\Music\Untitled loop 4.wav';
    await go(tester);
    await tester.pumpAndSettle();
    expect(made.last.sectionOnly, isFalse, reason: 'every opening starts at the whole song');
  });

  uiTest('the format and WAV/MP3 are remembered; a one-section song has no range row', (tester) async {
    await show(tester, song: _song(sections: 1));
    expect(k('export-scope-song'), findsNothing);
    await tester.tap(k('export-audio-mp3'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.exportAudioType, 'mp3');
    await tester.tap(k('export-format-stems'));
    await tester.pumpAndSettle();
    expect(LoopPrefs.instance.exportFormat, 'stems');
    await tester.tap(k('export-close'));
    await tester.pumpAndSettle();
    expect(k('export-drawer'), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(picked(tester, 'stems'), isTrue);
    await tester.tap(k('export-format-audio'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(k('export-audio-hint')).data, 'MP3는 파일이 작아서 보내기 편해요.');
  });

  uiTest('stems: a folder window, "Exported · 3 stems", the folder opens', (tester) async {
    LoopPrefs.instance.exportFormat = 'stems';
    await show(tester);
    await go(tester);
    await tester.pumpAndSettle();
    expect(fileAsks, isEmpty);
    expect(folderAsks, hasLength(1));
    expect(made.single.format, ExportFormat.stems);
    expect(made.single.target, r'C:\Music\HumTrack');
    expect(LoopPrefs.instance.exportFolder, r'C:\Music\HumTrack');
    expect(find.text('내보냈어요 · 스템 3개'), findsOneWidget);
    await tester.tap(find.text('폴더 열기'));
    await tester.pump();
    expect(reveals, [(r'C:\Music\HumTrack', true)]);
  });

  uiTest('MIDI: a .mid save window; takes that could not go in are said in the notice', (tester) async {
    LoopPrefs.instance.exportFormat = 'midi';
    fileAnswer = r'C:\Music\song.mid';
    DesktopExportDrawer.debugMaker = (request, job) async {
      made.add(request);
      return ExportResult(files: [File(request.target)], skippedVocals: 2);
    };
    await show(tester);
    expect(k('export-audio-wav'), findsNothing);
    await go(tester);
    await tester.pumpAndSettle();
    expect(fileAsks.single, containsPair('ext', 'mid'));
    expect(fileAsks.single, containsPair('type', 'MIDI 파일'));
    expect(find.textContaining('내보냈어요 · song.mid'), findsOneWidget);
    expect(find.textContaining(lookupL10n(const Locale('ko')).ltExportVocalSkipped(2)), findsOneWidget);
  });

  uiTest('the editor: the export button opens this panel with the song as it is (also for a free user)', (tester) async {
    store.pro = false;
    DesktopExportDrawer.debugPaywall = (context) async => store.subscribe();
    EditScreen.debugDesktopOverride = true;
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final song = Song(id: 'lt9', title: 'Night drive', bpm: 100, bars: 2, sections: [_section('A', 2), _section('B', 2)]);
    store._all.add(song);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: song),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(k('top-export'));
    await tester.pumpAndSettle();
    expect(k('export-drawer'), findsOneWidget, reason: 'no subscription window before the panel');
    expect(find.text('"Night drive" export'), findsNothing);
    expect(find.text(lookupL10n(const Locale('en')).ltExportTitle('Night drive')), findsOneWidget);
    expect(k('export-go-pro'), findsOneWidget);
    fileAnswer = r'C:\Music\Night drive.wav';
    await go(tester);
    await tester.pumpAndSettle();
    final sent = made.single.song;
    expect(sent.title, 'Night drive');
    expect(sent.bpm, 100);
    expect(sent.sections, hasLength(2));
    expect(sent.activeSection, 0);
    expect(sent.trackNames['melody'], isNotEmpty, reason: 'the names on screen, for the stems');
    expect(k('export-drawer'), findsNothing);
    expect(find.text('Exported · Night drive.wav'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
  });
}
