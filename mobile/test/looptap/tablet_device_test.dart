// ui-029 F, G, H (docs/specs/ui/ui-029-tablet-wide-layout.md, PWO-09): on a
// tablet the layout is the desktop one, and what goes with the DEVICE stays
// a phone's: the subscription, export, settings and account windows, where
// a backup file goes, the headset the device knows about, its own
// microphone.
//
// The numbers in the test names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart';
import 'package:humming/looptap/widgets/sheets/pad_sound_dialog.dart';
import 'package:humming/looptap/widgets/sheets/paywall_sheet.dart';

import '../support/phone_editor.dart';
import '../support/vocal_take.dart';

const _tablet = Size(1180, 820);

void main() {
  final h = PhoneEditorHarness();
  final rig = VocalTakeRig();
  var saveWindows = 0;

  setUp(() async {
    await h.setUp();
    await rig.setUp(h.root, synth: false);
    LayoutMode.debugDeviceShortSide = 820;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    LoopPrefs.instance.vocalBackingAsked.value = false;
    LoopPrefs.instance.vocalBackingOn.value = false;
    saveWindows = 0;
    ExportHost.pickFile = ({required suggestedName, required typeLabel, required extension, initialDirectory}) async {
      saveWindows++;
      return null;
    };
    ExportHost.pickFolder = ({initialDirectory}) async {
      saveWindows++;
      return null;
    };
  });
  tearDown(() async {
    ExportHost.reset();
    LayoutMode.debugDeviceShortSide = null;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    LoopPrefs.instance.vocalBackingAsked.value = false;
    LoopPrefs.instance.vocalBackingOn.value = false;
    await rig.tearDown();
    await h.tearDown();
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  Future<void> openEditor(WidgetTester tester, {String track = 'melody'}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _tablet;
    addTearDown(tester.view.reset);
    await h.open(tester, h.song(tracks: const ['melody', 'bass', 'drums', 'vocal']), size: _tablet);
    expect(find.byType(DesktopTopBar), findsOneWidget, reason: 'a tablet: the desktop layout');
    if (track != 'melody') {
      tester.widget<Arrangement>(find.byType(Arrangement)).onSelect(track);
      await tester.pump();
      await rig.settleIo(tester);
    }
  }

  Future<void> openSongs(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _tablet;
    addTearDown(tester.view.reset);
    await tester.binding.setSurfaceSize(_tablet);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    h.store.library.addAll([
      for (var i = 0; i < 3; i++) h.song(id: 'l$i', title: 'Song $i'),
    ]);
    await h.openWidget(tester, const SongsScreen());
    await tester.pumpAndSettle();
    expect(k('songs-select'), findsOneWidget, reason: 'a tablet: the desktop song list');
  }

  group('F. the windows that go with the device', () {
    testWidgets('19. the subscription window is the phone\'s two columns (the store), not the codes', (tester) async {
      await openSongs(tester);
      showPaywallSheet(tester.element(find.byType(SongsScreen)), trigger: PaywallTrigger.upgrade);
      await tester.pumpAndSettle();
      expect(k('paywall-phone'), findsOneWidget);
      expect(k('paywall-web'), findsNothing);
      expect(k('paywall-subscribe'), findsOneWidget);
      // in the middle, no larger than the frame's own size
      final sheet = tester.getRect(k('phone-sheet'));
      expect(sheet.width, lessThanOrEqualTo(860));
      expect(sheet.height, lessThanOrEqualTo(420));
      expect(sheet.center.dx, closeTo(_tablet.width / 2, 1));
      expect(h.overflows, isEmpty);
    });

    testWidgets('20. settings: the phone\'s window, with haptics, without the version update row', (tester) async {
      await openSongs(tester);
      await tester.tap(k('songs-settings'));
      await tester.pumpAndSettle();
      expect(k('phone-sheet'), findsOneWidget);
      expect(k('settings-haptics'), findsOneWidget);
      expect(k('settings-app-version'), findsOneWidget, reason: 'the plain version line');
      expect(find.byKey(const ValueKey('settings-version')), findsNothing);
      expect(h.overflows, isEmpty);
    });

    testWidgets('20. the account window is the phone\'s', (tester) async {
      await openSongs(tester);
      await tester.tap(k('songs-account'));
      await tester.pumpAndSettle();
      expect(k('phone-sheet'), findsOneWidget);
      expect(k('account-sheet'), findsOneWidget);
      expect(h.overflows, isEmpty);
    });

    testWidgets('20. export: the phone\'s window (the app\'s folder and the share sheet), no save window', (
      tester,
    ) async {
      await openEditor(tester);
      await tester.tap(k('top-export'));
      await tester.pumpAndSettle();
      expect(k('export-sheet'), findsOneWidget);
      expect(k('phone-sheet'), findsOneWidget);
      expect(saveWindows, 0);
      expect(h.overflows, isEmpty);
    });

    testWidgets('21. a backup file goes to the app\'s folder, not through a save window', (tester) async {
      await openSongs(tester);
      await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuItem<String> && w.value == 'backup'));
      await tester.pump();
      await rig.settleIo(tester);
      expect(saveWindows, 0);
    });
  });

  group('H. recording on a tablet', () {
    testWidgets('23. the vocal screen: the device knows the headset, so no switch, and it says how the take is recorded', (
      tester,
    ) async {
      rig.headset = null; // (asked, and the answer is "none": the speaker)
      await openEditor(tester, track: 'vocal');
      await rig.settleIo(tester);
      expect(k('vocal-backing-toggle'), findsNothing);
      expect(k('vocal-listen-status'), findsOneWidget);
      expect(find.descendant(of: k('vocal-listen-status'), matching: find.text('스피커 · 소리 없이 녹음')), findsOneWidget);
      // a headset goes on: the watch sees it
      rig.headset = 'wired';
      await tester.pump(const Duration(seconds: 2));
      await rig.settleIo(tester);
      expect(find.descendant(of: k('vocal-listen-status'), matching: find.text('이어폰으로 듣는 중')), findsOneWidget);
      expect(h.overflows, isEmpty);
    });

    testWidgets('23. the device cannot be asked: the switch, as on a PC', (tester) async {
      rig.headsetFails = true;
      await openEditor(tester, track: 'vocal');
      await rig.settleIo(tester);
      await tester.pump(const Duration(seconds: 2));
      await rig.settleIo(tester);
      expect(k('vocal-backing-toggle'), findsOneWidget);
      expect(k('vocal-listen-status'), findsNothing);
    });

    testWidgets('23. the hum window follows the device too (the phone\'s window, no switch)', (tester) async {
      await openEditor(tester);
      h.commands(tester).hum!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await rig.settleIo(tester);
      expect(k('hum-window'), findsOneWidget);
      expect(k('hum-listen-mode'), findsNothing);
      expect(h.overflows, isEmpty);
      await tester.tap(k('phone-sheet-close'));
      for (var i = 0; i < 30 && k('hum-window').evaluate().isNotEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
  });

  group('G. my sounds', () {
    testWidgets('22. a tablet makes sounds ("record", "from a file"); the kit file (a save window) is for a PC', (
      tester,
    ) async {
      await openSongs(tester);
      showMySoundLibraryDialog(tester.element(find.byType(SongsScreen)));
      await tester.pumpAndSettle();
      expect(k('my-sound-record'), findsOneWidget);
      expect(k('my-sound-file'), findsOneWidget);
      expect(k('my-sound-export'), findsNothing);
      expect(h.overflows, isEmpty);
    });

    testWidgets('a PC has the kit file', (tester) async {
      LayoutMode.debugDesktopOverride = true;
      await openSongs(tester);
      showMySoundLibraryDialog(tester.element(find.byType(SongsScreen)));
      await tester.pumpAndSettle();
      expect(k('my-sound-export'), findsOneWidget);
    });
  });

  group('H. "start with a hum" on a tablet', () {
    testWidgets('23. the desktop screen, with the microphone of the device (no list) and no switch', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = _tablet;
      addTearDown(tester.view.reset);
      await tester.binding.setSurfaceSize(_tablet);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await h.openWidget(tester, EditScreen(song: h.song(tracks: const ['melody']), humStart: true));
      await tester.pump();
      await rig.settleIo(tester);
      expect(k('hum-start'), findsOneWidget);
      expect(k('hum-mic-name'), findsOneWidget);
      expect(k('hum-listen-mode'), findsNothing);
      // the desktop look: the tall button
      expect(tester.getSize(k('hum-start')).height, 56);
      expect(h.overflows, isEmpty);
    });
  });

  test('a PC and a phone are as they were: the device decides, not the window', () {
    LayoutMode.debugDesktopOverride = true;
    expect(LayoutMode.desktopOs, isTrue);
    expect(LayoutMode.touch, isFalse);
    LayoutMode.debugDesktopOverride = false;
    expect(LayoutMode.desktopOs, isFalse);
    expect(LayoutMode.touch, isTrue);
  });
}
