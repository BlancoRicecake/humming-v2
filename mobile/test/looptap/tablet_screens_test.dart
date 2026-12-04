// ui-029 (PWO-09): review pictures of the desktop layout on a tablet, with
// real glyphs. Runs only when HUMTRACK_TABLET_OUT names a folder; otherwise
// it does nothing.
//
//   flutter test --no-pub test/looptap/tablet_screens_test.dart \
//     --dart-define=HUMTRACK_TABLET_OUT=C:/src/humming-v2/artifacts/phone/tablet
//
// Malgun Gothic stands in for Inter, so the widths are close to the app's,
// not equal.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/sheets/paywall_sheet.dart';
import 'package:provider/provider.dart';

import '../support/phone_editor.dart';
import '../support/real_fonts.dart';
import '../support/vocal_take.dart';

const _out = String.fromEnvironment('HUMTRACK_TABLET_OUT');

PitchNote _n(int midi, int step, int dur) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur);

Song _song(String id) {
  final a = Section(id: 'a', name: 'A', bars: 2);
  final b = Section(id: 'b', name: 'B', bars: 4);
  a.tracks['melody']!.pitchNotes.addAll([_n(69, 0, 6), _n(72, 6, 3), _n(71, 9, 3), _n(69, 12, 12), _n(72, 24, 6), _n(74, 30, 2)]);
  a.tracks['bass']!.pitchNotes.addAll([_n(45, 0, 8), _n(43, 8, 8), _n(41, 16, 8), _n(40, 24, 8)]);
  for (final step in [0, 7, 10, 16, 23, 26]) {
    a.tracks['drums']!.drumNotes.add(DrumNote(kind: 'kick', step: step));
  }
  for (final step in [4, 12, 20, 28]) {
    a.tracks['drums']!.drumNotes.add(DrumNote(kind: 'snare', step: step));
  }
  for (var step = 0; step < 32; step += 2) {
    a.tracks['drums']!.drumNotes.add(DrumNote(kind: 'hihat', step: step));
  }
  b.tracks['melody']!.pitchNotes.addAll([_n(64, 0, 16), _n(67, 16, 16)]);
  return Song(id: id, title: 'Untitled loop 4', bpm: 92, bars: 2, key: 'A', scale: 'minor', sections: [a, b]);
}

void main() {
  final h = PhoneEditorHarness();
  final rig = VocalTakeRig();
  setUp(() async {
    await h.setUp();
    await rig.setUp(h.root, synth: false);
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    LoopPrefs.instance.inspectorOpen.value = true;
    LoopPrefs.instance.editSurface.value = 'grid';
    SongsScreen.debugNow = () => DateTime(2026, 12, 4, 15);
  });
  tearDown(() async {
    LayoutMode.debugDeviceShortSide = null;
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    LoopPrefs.instance.editSurface.value = 'pads';
    SongsScreen.debugNow = null;
    await rig.tearDown();
    await h.tearDown();
  });

  for (final (name, size, locale) in const [
    ('1180x820-ko', Size(1180, 820), 'ko'),
    ('1024x768-ko', Size(1024, 768), 'ko'),
    ('1007x601-en', Size(1007, 601), 'en'),
  ]) {
    testWidgets('tablet pictures $name (HUMTRACK_TABLET_OUT only)', (tester) async {
      if (_out.isEmpty) return;
      await tester.runAsync(loadScreenshotFonts);
      LayoutMode.debugDeviceShortSide = size.shortestSide;
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final capture = GlobalKey();
      var opened = 0;
      Finder k(String key) => find.byKey(ValueKey(key));

      Future<void> settle() async {
        await tester.pump();
        for (var i = 0; i < 30 && tester.binding.hasScheduledFrame; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      Future<void> show(Widget home) async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: capture,
            child: ChangeNotifierProvider<LoopStore>.value(
              value: h.store,
              child: MaterialApp(
                key: ValueKey('tablet-${opened++}'),
                theme: loopTapTheme(),
                debugShowCheckedModeBanner: false,
                locale: Locale(locale),
                localizationsDelegates: L10n.localizationsDelegates,
                supportedLocales: L10n.supportedLocales,
                home: home,
              ),
            ),
          ),
        );
        await settle();
        await rig.settleIo(tester);
        await settle();
      }

      Future<void> picture(String stop) async {
        final boundary = capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1.5);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('$_out/$name/$stop.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }

      Future<void> editor() => show(EditScreen(key: ValueKey('tab-song-$opened'), song: _song('s$opened')));
      Future<void> track(String id) async {
        tester.widget<Arrangement>(find.byType(Arrangement)).onSelect(id);
        await settle();
        await rig.settleIo(tester);
        await settle();
      }

      await editor();
      await picture('01-edit-melody-grid');
      await track('drums');
      await picture('02-edit-drums');
      await track('vocal');
      await picture('03-edit-vocal');
      await track('melody');
      await tester.tap(k('view-arrange'));
      await settle();
      await picture('04-arrange');
      await tester.tap(k('top-mixer'));
      await settle();
      await picture('05-arrange-mixer');

      h.store.library
        ..clear()
        ..addAll([
          for (var i = 0; i < 5; i++)
            _song('l$i')
              ..title = i.isEven ? 'Untitled loop ${i + 1}' : '여름밤의 드라이브 $i'
              ..updatedAt = DateTime(2026, 12, 4 - i, 9),
        ]);
      await show(const SongsScreen());
      await picture('06-songs');
      await tester.tap(k('songs-settings'));
      await settle();
      await picture('07-settings');
      await tester.binding.handlePopRoute();
      await settle();
      showPaywallSheet(tester.element(find.byType(SongsScreen)), trigger: PaywallTrigger.upgrade);
      await settle();
      await picture('08-paywall');
      await tester.binding.handlePopRoute();
      await settle();

      await tester.pumpWidget(const SizedBox());
    });
  }
}
