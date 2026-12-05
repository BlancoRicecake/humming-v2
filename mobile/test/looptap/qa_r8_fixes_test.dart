// The Windows r8 QA report (2026-12-05), items 5 and 6:
//   5  with one track the list above the editor has no room to resize into:
//      the handle shows no grip and takes no drag
//   6  the "listening on headphones" switch says what is chosen: off, it
//      reads "listening on speakers"
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/listen_mode_switch.dart';

import '../support/phone_editor.dart';

void main() {
  final h = PhoneEditorHarness();
  setUp(() async {
    await h.setUp();
    LayoutMode.debugDesktopOverride = true; // a PC
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    LoopPrefs.instance.vocalBackingOn.value = false;
  });
  tearDown(() async {
    LoopPrefs.instance.vocalBackingOn.value = false;
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  Future<void> open(WidgetTester tester, List<String> tracks) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 720);
    addTearDown(tester.view.reset);
    await h.open(tester, h.song(id: 'qa-${tracks.length}', tracks: tracks), size: const Size(1280, 720));
    LayoutMode.debugDesktopOverride = true;
  }

  group('5. the handle between the track list and the editor', () {
    testWidgets('one track: nothing to resize, so no grip and no drag; the fold button stays', (tester) async {
      await open(tester, const ['melody']);
      expect(find.byType(DesktopSplitHandle), findsOneWidget);
      expect(tester.widget<DesktopSplitHandle>(find.byType(DesktopSplitHandle)).resizable, isFalse);
      expect(k('split-handle-fixed'), findsOneWidget);
      expect(k('edit-tracks-fold'), findsOneWidget);
      // a drag on it moves nothing
      final before = tester.getSize(k('edit-timeline')).height;
      await tester.drag(find.byType(DesktopSplitHandle), const Offset(-300, 60), warnIfMissed: false);
      await tester.pump();
      expect(tester.getSize(k('edit-timeline')).height, before);
      expect(h.overflows, isEmpty);
    });

    testWidgets('several tracks: the handle resizes as before', (tester) async {
      await open(tester, const ['melody', 'bass', 'drums', 'vocal']);
      expect(tester.widget<DesktopSplitHandle>(find.byType(DesktopSplitHandle)).resizable, isTrue);
      expect(k('split-handle-fixed'), findsNothing);
    });
  });

  group('6. the listening switch', () {
    for (final (locale, on, off) in const [
      ('ko', '이어폰으로 듣는 중', '스피커로 듣는 중'),
      ('en', 'Listening on headphones', 'Listening on speakers'),
    ]) {
      testWidgets('off it says speakers, on it says headphones ($locale)', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(locale),
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: const Scaffold(body: Center(child: ListenModeSwitch(id: 'listen'))),
          ),
        );
        expect(find.text(off), findsOneWidget);
        expect(find.text(on), findsNothing);
        await tester.tap(k('listen'));
        await tester.pumpAndSettle();
        expect(find.text(on), findsOneWidget);
        expect(find.text(off), findsNothing);
      });
    }
  });
}
