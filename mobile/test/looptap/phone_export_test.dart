// ui-025 B (docs/specs/ui/ui-025-phone-sheets.md, PWO-06): the phone's
// export window. Everyone gets the window; a free account's one free export
// is the desktop's rule (services/free_export.dart); the files go to the
// app's own folder and leave through the share sheet.
//
// The server, the signed-in account, the share sheet, the subscription
// window and the render are stand-ins: no network, no sound font. The files
// are real (a temporary folder). The numbers in the test names are the
// spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/export_job.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart';
import 'package:humming/looptap/widgets/sheets/export_library_screen.dart';
import 'package:humming/looptap/widgets/sheets/phone_export_sheet.dart';
import 'package:humming/services/free_export.dart';
import 'package:share_plus/share_plus.dart';

import '../support/offline_fonts.dart';
import '../support/phone_editor.dart';
import '../support/phone_sheets.dart';
import '../support/vocal_take.dart';

const _me = 'user-a';

class _Store extends LoopStore {
  bool pro = false, signedIn = true;
  @override
  List<Song> get songs => const [];
  @override
  bool get loaded => true;
  @override
  bool get proActive => pro;
  @override
  bool get isSignedIn => signedIn;
  @override
  Future<void> loadProducts() async {}
  void change(void Function(_Store s) f) {
    f(this);
    notifyListeners();
  }
}

/// The server's side: whether the account has its free export left.
class _Server implements FreeExportServer {
  /// null: the server cannot be asked (no internet).
  bool? left = true;
  bool has = true;
  final recorded = <String>[];

  @override
  Future<bool> offered() async {
    if (left == null) throw StateError('offline');
    return has;
  }

  @override
  Future<bool> available() async {
    final answer = left;
    if (answer == null) throw StateError('offline');
    return answer;
  }

  @override
  Future<void> record(String type) async {
    recorded.add(type);
    left = false;
  }
}

/// One second of silence (16 kHz, 16 bit, mono): 32 044 bytes.
Uint8List _wav() {
  final b = ByteData(44 + 32000);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      b.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  b.setUint32(4, 36 + 32000, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, 16000, Endian.little);
  b.setUint32(28, 32000, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  b.setUint32(40, 32000, Endian.little);
  return b.buffer.asUint8List();
}

Section _section(String name) => Section(id: name, name: name, bars: 2)
  ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: 261.63, step: 0, dur: 4, velocity: 96)]);

ExportSong _song({int sections = 1, String title = 'Untitled loop 4'}) => ExportSong(
  title: title,
  songId: 'lt4',
  sections: [for (var i = 0; i < sections; i++) _section(String.fromCharCode(65 + i))],
  activeSection: sections - 1,
  bpm: 92,
  trackNames: const {'melody': 'Melody'},
);

Finder k(String key) => find.byKey(ValueKey(key));

void main() {
  late Directory root, folder;
  late _Store store;
  late _Server server;
  late int paywalls, signIns;
  late List<ExportRequest> made;
  late List<(List<XFile>, String)> shared;
  late List<String> played;
  late ShareResultStatus shareAnswer;
  Completer<void>? hold;
  Object? fail;
  final overflows = <String>[];
  final rig = VocalTakeRig();

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_phone_export_');
    // (the sound plugins' stand-ins: "listen" plays through the vocal player)
    await rig.setUp(root, synth: false);
    folder = Directory('${root.path}/exports')..createSync();
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance
      ..exportFormat = 'audio'
      ..freeExportPending = {};
    store = _Store();
    server = _Server();
    FreeExport.instance.debugReset();
    FreeExport.debugServer = server;
    FreeExport.debugAccount = () => (enabled: true, userId: store.signedIn ? _me : null);
    paywalls = 0;
    signIns = 0;
    made = [];
    shared = [];
    played = [];
    shareAnswer = ShareResultStatus.success;
    hold = null;
    fail = null;
    PhoneExportSheet.debugFolder = () async => folder;
    PhoneExportSheet.debugPaywall = (context) async => paywalls++;
    PhoneExportSheet.debugSignIn = (context) async => signIns++;
    PhoneExportSheet.debugShare = (files, text, origin) async {
      shared.add((files, text));
      return shareAnswer;
    };
    PhoneExportSheet.debugMaker = (request, job) async {
      made.add(request);
      final failure = fail;
      if (failure != null) throw failure;
      final waiting = hold;
      if (waiting != null) {
        final stopped = Completer<void>();
        job.onCancel(() {
          if (!stopped.isCompleted) stopped.completeError(const ExportCancelled());
        });
        await Future.any([waiting.future, stopped.future]);
      }
      switch (request.format) {
        case ExportFormat.stems:
          final files = [
            for (final name in ['Melody', 'Bass']) File('${request.target}/${request.title} - $name.wav'),
          ];
          for (final f in files) {
            f.writeAsBytesSync(_wav());
          }
          return ExportResult(files: files);
        case ExportFormat.midi:
          File(request.target).writeAsBytesSync(List.filled(300, 1));
          return ExportResult(files: [File(request.target)]);
        case ExportFormat.audio:
          File(request.target).writeAsBytesSync(_wav());
          return ExportResult(files: [File(request.target)], skippedVocals: 0);
      }
    };
    LoopAudio.instance.debugOnPlayVocal = played.add;
    overflows.clear();
  });

  tearDown(() async {
    await rig.tearDown();
    PhoneExportSheet.debugFolder = null;
    PhoneExportSheet.debugPaywall = null;
    PhoneExportSheet.debugSignIn = null;
    PhoneExportSheet.debugShare = null;
    PhoneExportSheet.debugMaker = null;
    LoopAudio.instance.debugOnPlayVocal = null;
    FreeExport.debugServer = null;
    FreeExport.debugAccount = null;
    FreeExport.instance.debugReset();
    LoopPrefs.instance
      ..exportFormat = 'audio'
      ..freeExportPending = {};
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  /// Let the real file work (reserving the name, measuring the file) finish.
  Future<void> io(WidgetTester tester) async {
    // (every step of real file work needs its own turn outside the fake
    // clock, and a pump to carry on after it)
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> show(
    WidgetTester tester, {
    ExportSong? song,
    Size size = kPhone,
    EdgeInsets insets = EdgeInsets.zero,
    String locale = 'ko',
    bool long = false,
  }) async {
    // (the framework puts its own handler in when the test starts: wrap
    // that one, so a real failure still reads as itself)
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
      open: (context) => showPhoneExportSheet(context, song ?? _song()),
    );
  }

  Future<void> go(WidgetTester tester) async {
    await tester.tap(k('export-go'));
    await tester.pump();
    await io(tester);
  }

  List<String> files() => [for (final f in folder.listSync()) f.path.substring(f.path.lastIndexOf(RegExp(r'[\\/]')) + 1)]..sort();

  group('from the editor', () {
    final h = PhoneEditorHarness();
    setUp(() async {
      await h.setUp();
      await rig.setUp(h.root, synth: false);
      // (the harness's store: a free user, nobody signed in)
      FreeExport.debugAccount = () => (enabled: true, userId: null);
    });
    tearDown(h.tearDown);

    testWidgets('4. a free user presses export: the export window with the three formats, not the subscription window', (tester) async {
      await h.open(tester, h.song());
      await tester.tap(k('phone-export'));
      await tester.pumpAndSettle();
      expect(k('export-sheet'), findsOneWidget);
      for (final id in ['audio', 'midi', 'stems']) {
        expect(k('export-format-$id'), findsOneWidget, reason: id);
      }
      expect(paywalls, 0);
      expect(find.text('HumTrack Pro'), findsNothing);
      expect(find.text('HumTrack PRO'), findsNothing);
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      expect(k('export-sheet'), findsNothing);
    });

    testWidgets('4. the song card\'s "export" (the editor opened to export): the same window', (tester) async {
      await tester.binding.setSurfaceSize(kPhone);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await h.openWidget(tester, EditScreen(song: h.song(), exportOnOpen: true));
      await tester.pumpAndSettle();
      expect(k('export-sheet'), findsOneWidget);
      expect(k('export-format-audio'), findsOneWidget);
      expect(paywalls, 0);
    });
  });

  group('the window', () {
    testWidgets('5. picking a format moves the mark; the window opens again with the last one', (tester) async {
      store.pro = true;
      await show(tester);
      expect(find.descendant(of: k('export-format-audio-mark'), matching: find.byType(Container)), findsWidgets);
      await tester.tap(k('export-format-midi'));
      await tester.pumpAndSettle();
      expect(LoopPrefs.instance.exportFormat, 'midi');
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      await show(tester);
      await go(tester);
      expect(made.single.format, ExportFormat.midi);
    });

    testWidgets('6. one section: no range; two: "whole song / this section only (name)"; never WAV / MP3', (tester) async {
      store.pro = true;
      await show(tester);
      expect(k('export-scope-song'), findsNothing);
      expect(k('export-audio-wav'), findsNothing);
      expect(k('export-audio-mp3'), findsNothing);
      expect(find.text('MP3'), findsNothing);
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();

      await show(tester, song: _song(sections: 2));
      expect(find.text('곡 전체'), findsOneWidget);
      expect(find.text('이 섹션만 (B)'), findsOneWidget);
      expect(tester.getSize(k('export-scope-section')).height, greaterThanOrEqualTo(44));
      await tester.tap(k('export-scope-section'));
      await tester.pumpAndSettle();
      await go(tester);
      expect(made.single.sectionOnly, isTrue);
      expect(made.single.audioType, ExportAudioType.wav);
      expect(files(), ['Untitled loop 4 - B.wav']);
    });

    testWidgets('7. the words above the button and the PRO mark, state by state', (tester) async {
      // PRO
      store.pro = true;
      await show(tester);
      for (final key in ['export-free-note', 'export-free-used', 'export-free-sign-in', 'export-pro-note', 'export-go-pro']) {
        expect(k(key), findsNothing, reason: 'pro: $key');
      }
      expect(find.descendant(of: k('export-go'), matching: find.text('내보내기')), findsOneWidget);
      // free, signed in, not used
      store.change((s) => s.pro = false);
      await tester.pumpAndSettle();
      expect(find.text('무료로 한 번 내보낼 수 있어요'), findsOneWidget);
      expect(k('export-go-pro'), findsNothing);
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      // used
      server.left = false;
      FreeExport.instance.debugReset();
      await show(tester);
      expect(find.text('무료 내보내기를 이미 썼어요'), findsOneWidget);
      expect(k('export-go-pro'), findsOneWidget);
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      // signed out
      store.signedIn = false;
      FreeExport.instance.debugReset();
      await show(tester);
      expect(find.text('로그인하면 무료로 한 번 내보낼 수 있어요'), findsOneWidget);
      expect(tester.getSize(k('export-free-sign-in')).height, greaterThanOrEqualTo(44));
      expect(k('export-go-pro'), findsOneWidget);
      await tester.tap(k('export-free-sign-in'));
      await tester.pumpAndSettle();
      expect(signIns, 1);
      await tester.tap(k('phone-sheet-close'));
      await tester.pumpAndSettle();
      // the server cannot be asked
      store.signedIn = true;
      server.left = null;
      FreeExport.instance.debugReset();
      await show(tester);
      expect(find.text('내보내기는 PRO에서 쓸 수 있어요'), findsOneWidget);
      expect(k('export-go-pro'), findsOneWidget);
      expect(overflows, isEmpty);
    });

    testWidgets('8, 12. the free export: made without the subscription window, counted after the file is made, and said so', (tester) async {
      await show(tester);
      hold = Completer<void>();
      await go(tester);
      expect(paywalls, 0);
      expect(k('export-busy'), findsOneWidget);
      expect(server.recorded, isEmpty, reason: 'not before the file is made');
      hold!.complete();
      await io(tester);
      expect(k('export-ready'), findsOneWidget);
      expect(server.recorded, ['wav']);
      expect(find.text('무료 내보내기 한 번을 썼어요. 다음부터는 PRO에서 할 수 있어요.'), findsOneWidget);
      // back on the formats: the free one is used
      await tester.tap(k('export-format-midi'));
      await tester.pumpAndSettle();
      expect(find.text('무료 내보내기를 이미 썼어요'), findsOneWidget);
      expect(k('export-go-pro'), findsOneWidget);
    });

    testWidgets('8. a cancelled or failed free export is not counted', (tester) async {
      await show(tester);
      hold = Completer<void>();
      await go(tester);
      await tester.tap(k('export-cancel'));
      await io(tester);
      expect(k('export-busy'), findsNothing);
      expect(server.recorded, isEmpty);
      expect(find.text('무료로 한 번 내보낼 수 있어요'), findsOneWidget);
      hold = null;
      fail = StateError('render');
      await go(tester);
      expect(k('export-error'), findsOneWidget);
      expect(server.recorded, isEmpty);
      expect(files(), isEmpty);
    });

    testWidgets('9. used / signed out / not known: the button opens the subscription window and the export window stays', (tester) async {
      for (final state in ['used', 'signedOut', 'unknown']) {
        store.signedIn = state != 'signedOut';
        server.left = state == 'unknown' ? null : false;
        FreeExport.instance.debugReset();
        paywalls = 0;
        await show(tester);
        await go(tester);
        expect(paywalls, 1, reason: state);
        expect(made, isEmpty, reason: state);
        expect(k('export-sheet'), findsOneWidget, reason: state);
        expect(k('export-go'), findsOneWidget, reason: state);
        await tester.tap(k('phone-sheet-close'));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('9. subscribed in the subscription window: the export goes on', (tester) async {
      server.left = false;
      PhoneExportSheet.debugPaywall = (context) async {
        paywalls++;
        store.change((s) => s.pro = true);
      };
      await show(tester);
      await go(tester);
      expect(paywalls, 1);
      expect(k('export-ready'), findsOneWidget);
      expect(server.recorded, isEmpty);
      expect(k('export-free-spent'), findsNothing);
    });

    testWidgets('10. while a file is made: the progress and "cancel"; a press outside does not close; cancel leaves no file', (tester) async {
      store.pro = true;
      await show(tester);
      hold = Completer<void>();
      await go(tester);
      expect(k('export-busy'), findsOneWidget);
      expect(find.text('오디오를 만드는 중이에요'), findsOneWidget);
      expect(k('export-go'), findsNothing);
      expect(tester.getSize(k('export-cancel')).height, greaterThanOrEqualTo(44));
      await tester.tapAt(const Offset(3, 200));
      await tester.pump(const Duration(milliseconds: 300));
      expect(k('export-sheet'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 300));
      expect(k('export-sheet'), findsOneWidget);
      await tester.tap(k('export-cancel'));
      await io(tester);
      expect(k('export-busy'), findsNothing);
      expect(k('export-go'), findsOneWidget);
      expect(files(), isEmpty);
      // and now a press outside closes
      await tester.tapAt(const Offset(3, 200));
      await tester.pumpAndSettle();
      expect(k('export-sheet'), findsNothing);
    });

    testWidgets('11. made: "your file is ready", the name and size, share with that file, "listen" for audio', (tester) async {
      store.pro = true;
      await show(tester);
      await go(tester);
      expect(find.text('파일을 만들었어요'), findsOneWidget);
      expect(tester.widget<Text>(k('export-ready-file')).data, 'Untitled loop 4.wav · 32 KB');
      expect(files(), ['Untitled loop 4.wav']);
      expect(k('export-free-spent'), findsNothing);
      for (final key in ['export-share', 'export-listen']) {
        expect(tester.getSize(k(key)).height, greaterThanOrEqualTo(44), reason: key);
      }
      await tester.tap(k('export-share'));
      await tester.pumpAndSettle();
      expect(shared.single.$1.single.path, endsWith('Untitled loop 4.wav'));
      expect(find.text('공유 앱으로 파일을 전달했어요.'), findsOneWidget);
      shareAnswer = ShareResultStatus.dismissed;
      await tester.tap(k('export-share'));
      await tester.pumpAndSettle();
      expect(find.text('파일은 생성했지만 공유를 취소했어요.'), findsOneWidget);
      // listen: the file plays; the button is "stop" until it has played
      await tester.tap(k('export-listen'));
      await tester.pump();
      await io(tester);
      expect(played.single, endsWith('Untitled loop 4.wav'));
      expect(find.text('멈추기'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.text('들어 보기'), findsOneWidget);
      // a second export of the same title does not overwrite the first
      await tester.tap(k('export-format-audio'));
      await tester.pumpAndSettle();
      await go(tester);
      expect(files(), ['Untitled loop 4 (2).wav', 'Untitled loop 4.wav']);
      // (let the sound plugin's stand-in time out)
      await tester.pump(const Duration(seconds: 20));
    });

    testWidgets('11. MIDI and stems: no "listen"; stems are counted and shared together', (tester) async {
      store.pro = true;
      await show(tester);
      await tester.tap(k('export-format-midi'));
      await tester.pumpAndSettle();
      await go(tester);
      expect(tester.widget<Text>(k('export-ready-file')).data, 'Untitled loop 4.mid · 1 KB');
      expect(k('export-listen'), findsNothing);
      await tester.tap(k('export-format-stems'));
      await tester.pumpAndSettle();
      expect(k('export-ready'), findsNothing);
      await go(tester);
      expect(tester.widget<Text>(k('export-ready-file')).data, '스템 2개 · 63 KB');
      expect(k('export-listen'), findsNothing);
      await tester.tap(k('export-share'));
      await tester.pumpAndSettle();
      expect(shared.single.$1, hasLength(2));
    });

    testWidgets('13. a failure: one red line and "try again"; a file that could not be written says nothing of folders', (tester) async {
      store.pro = true;
      await show(tester);
      fail = const FileSystemException('disk full');
      await go(tester);
      final text = tester.widget<Text>(k('export-error')).data!;
      expect(text, '파일을 저장하지 못했어요. 폰의 저장 공간을 확인해 주세요.');
      expect(text.contains('폴더'), isFalse);
      expect(find.descendant(of: k('export-go'), matching: find.text('다시 시도')), findsOneWidget);
      expect(files(), isEmpty);
      fail = const ExportNothing();
      await go(tester);
      expect(tester.widget<Text>(k('export-error')).data, '내보낼 트랙이 없어요.');
      fail = null;
      await go(tester);
      expect(k('export-ready'), findsOneWidget);
    });

    testWidgets('14. "exported files" in the top row opens the list', (tester) async {
      store.pro = true;
      await show(tester);
      expect(find.byTooltip('내보낸 파일'), findsOneWidget);
      expect(tester.getSize(k('export-files')).width, greaterThanOrEqualTo(44));
      await tester.tap(k('export-files'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ExportLibraryScreen), findsOneWidget);
    });

    for (final (name, size, insets, locale, long) in const [
      ('844', kPhone, EdgeInsets.zero, 'ko', false),
      ('notch', kPhone, kPhoneInsets, 'ko', false),
      ('667', kPhoneSmall, EdgeInsets.zero, 'ko', false),
      ('932', kPhoneLarge, EdgeInsets.zero, 'ko', false),
      ('en 667', kPhoneSmall, kPhoneInsets, 'en', false),
      ('long 667', kPhoneSmall, kPhoneInsets, 'ko', true),
    ]) {
      testWidgets('15. nothing overflows and the button stays in view (choosing, making, made): $name', (tester) async {
        // (a free user who is not signed in: the tallest footer)
        store.signedIn = false;
        await show(
          tester,
          song: _song(sections: 2, title: '아주 아주 아주 아주 아주 긴 제목의 곡 입니다'),
          size: size,
          insets: insets,
          locale: locale,
          long: long,
        );
        final sheet = phoneSheetRect(tester);
        final button = tester.getRect(k('export-go'));
        expect(sheet.contains(button.topLeft) && sheet.contains(button.bottomRight), isTrue);
        expect(button.height, greaterThanOrEqualTo(44));
        store.change((s) => s.pro = true);
        await tester.pumpAndSettle();
        hold = Completer<void>();
        await go(tester);
        expect(k('export-busy'), findsOneWidget);
        hold!.complete();
        await io(tester);
        expect(k('export-ready'), findsOneWidget);
        expect(overflows, isEmpty);
      });
    }
  });
}
