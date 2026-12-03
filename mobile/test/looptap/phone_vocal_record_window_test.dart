// ui-030 B (docs/specs/ui/ui-030-phone-small-sheets.md, PWO-10): the vocal
// record window that is left on the phone (an instrument's audio track,
// "a sample of my own sound"). Its frame and what it does are as they were;
// through the speaker it says it in the words of the vocal screen's chip.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/headset.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/sheets/vocal_record_modal.dart';

import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneSmall;
import '../support/phone_sheets.dart';
import '../support/vocal_take.dart';

class _Store extends LoopStore {
  @override
  bool get loaded => true;
}

void main() {
  late Directory root;
  final rig = VocalTakeRig();
  final overflows = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_phone_vocal_window_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    await rig.setUp(root, synth: false);
    overflows.clear();
  });
  tearDown(() async {
    LayoutMode.debugDesktopOverride = null;
    await rig.tearDown();
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  /// The window on a bare screen, in its count-in.
  Future<void> open(
    WidgetTester tester, {
    required HeadsetRoute headset,
    bool desktop = false,
    Size size = kPhone,
    String locale = 'ko',
    bool long = false,
  }) async {
    collectOverflows(overflows);
    LayoutMode.debugDesktopOverride = desktop;
    final host = await pumpPhoneHost(tester, store: _Store(), size: size, locale: locale, long: long);
    showVocalRecordModal(
      host,
      accent: LT.lime,
      bpm: 120,
      bars: 1,
      headset: headset,
      keyTonic: 'C',
      scale: 'major',
      latencyMs: 0,
      onDone: (_, _) async => true,
    );
    await tester.pump();
    await rig.settleIo(tester);
  }

  Future<void> cancel(WidgetTester tester, [String word = '취소']) async {
    await tester.tap(find.text(word).first);
    for (var i = 0; i < 20 && find.text(word).evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(word), findsNothing);
  }

  testWidgets('through the speaker the phone says "speaker · recording without sound"', (tester) async {
    await open(tester, headset: HeadsetRoute.none);
    expect(find.text('스피커 · 소리 없이 녹음'), findsOneWidget);
    expect(find.textContaining('이어폰이 없어요'), findsNothing);
    expect(overflows, isEmpty);
    await cancel(tester);
  });

  testWidgets('with a headset the phone says what it said', (tester) async {
    await open(tester, headset: HeadsetRoute.wired);
    expect(find.text('스피커 · 소리 없이 녹음'), findsNothing);
    expect(find.textContaining('루프에 맞춰 불러주세요'), findsOneWidget);
    await cancel(tester);
  });

  testWidgets('the desktop says what it said', (tester) async {
    await open(tester, headset: HeadsetRoute.none, desktop: true, size: const Size(1280, 720));
    expect(find.text('스피커 · 소리 없이 녹음'), findsNothing);
    expect(find.textContaining('이어폰이 없어요'), findsOneWidget);
    await cancel(tester);
  });

  for (final (name, locale, long, word) in const [('en', 'en', false, 'Cancel'), ('long', 'ko', true, null)]) {
    testWidgets('667 x 375, through the speaker, nothing overflows: $name', (tester) async {
      await open(tester, headset: HeadsetRoute.none, size: kPhoneSmall, locale: locale, long: long);
      expect(overflows, isEmpty);
      if (word != null) {
        await cancel(tester, word);
      } else {
        // ("back" is the window's "cancel")
        final window = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_VocalRecordModal');
        expect(window, findsOneWidget);
        await tester.binding.handlePopRoute();
        for (var i = 0; i < 20 && window.evaluate().isNotEmpty; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(window, findsNothing);
      }
    });
  }
}
