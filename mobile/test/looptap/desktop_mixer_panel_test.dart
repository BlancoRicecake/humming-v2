// ui-007 G (docs/specs/ui/ui-007-top-bar-mixer.md "G. 믹서 패널"): the desktop
// mixer is a panel docked under the work area: the top bar stays usable, the
// strips drive the editor's own volume / Solo / mute, and Pan and groove are
// not in it. Phones keep the mixer sheet.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/desktop_inspector.dart';
import 'package:humming/looptap/widgets/desktop_mixer_panel.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/looptap/widgets/sheets/phone_mixer_panel.dart';
import 'package:provider/provider.dart';

import '../support/desktop_view.dart';
import '../support/offline_fonts.dart';

class _Store extends LoopStore {
  Song? lastSaved;
  @override
  Future<void> upsert(Song song) async => lastSaved = song;
  @override
  bool get loaded => true;
}

void main() {
  late Directory root;
  late _Store store;
  final panelErrors = <String>[];

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_mixer_panel_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    store = _Store();
    LoopPrefs.instance.metro.value = false;
  });
  tearDown(() async {
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  /// Ahem glyphs overflow fixed-width labels elsewhere in the editor: those
  /// reports are filtered; the mixer panel's own are collected.
  void editorTest(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      panelErrors.clear();
      final onError = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.toString();
        if (text.contains('desktop_mixer_panel.dart')) panelErrors.add(text);
        if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
      };
      try {
        await body(tester);
      } finally {
        FlutterError.onError = onError;
      }
    });
  }

  Future<void> open(WidgetTester tester, Size size, {bool desktop = true, String locale = 'en'}) async {
    EditScreen.debugDesktopOverride = desktop;
    // the real window size (MediaQuery too): the inspector docks from 1100 px
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sec = Section(id: 'A', name: 'A', bars: 2)
      ..tracks['melody'] = TrackData(notes: [PitchNote(midi: 60, freq: midiToFreq(60), step: 0, dur: 4)])
      ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0, velocity: 90)]);
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: Song(id: 'mixer-panel', title: 'Mixer', bpm: 120, bars: 2, sections: [sec])),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final panel = find.byKey(const ValueKey('mixer-panel'));
  DesktopMixerPanel mixer(WidgetTester tester) => tester.widget<DesktopMixerPanel>(find.byType(DesktopMixerPanel));
  DesktopTopBar top(WidgetTester tester) => tester.widget<DesktopTopBar>(find.byType(DesktopTopBar));
  String text(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data!;

  Future<void> toggleMixer(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('top-mixer')));
    await tester.pumpAndSettle();
  }

  Future<Song> saved(WidgetTester tester) async {
    tester.widget<DesktopCommands>(find.byType(DesktopCommands)).save();
    await tester.pumpAndSettle();
    return store.lastSaved!;
  }

  group('docked panel (1280x720)', () {
    editorTest('edit and arrange view: 172 px at the bottom, left of the inspector; the top bar stays usable', (tester) async {
      await open(tester, const Size(1280, 720));
      expect(panel, findsNothing, reason: 'closed when a song opens');
      for (final view in ['edit', 'arrange']) {
        if (view == 'edit') {
          await editTrack(tester, 'melody');
        } else {
          await showArrange(tester);
        }
        await tester.pumpAndSettle();
        if (panel.evaluate().isEmpty) await toggleMixer(tester);
        final r = tester.getRect(panel);
        final inspector = tester.getRect(find.byType(DesktopInspector));
        expect(r.height, DesktopMixerPanel.height, reason: view);
        expect(DesktopMixerPanel.height, 172);
        expect(r.bottom, 720, reason: view);
        expect(r.left, 0, reason: view);
        expect(r.right, inspector.left, reason: '$view: beside the inspector, not under it');
        expect(inspector.bottom, 720, reason: '$view: the inspector keeps its full height');
        expect(find.descendant(of: panel, matching: find.text('Mixer')), findsOneWidget);
        expect(find.descendant(of: panel, matching: find.text('Adjust the volumes while it plays')), findsOneWidget);
      }
      expect(top(tester).view, 'arrange', reason: 'the panel stayed open across the view switch');
      // not a modal: play and stop work with the panel open
      await tester.tap(find.byKey(const ValueKey('top-play')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(top(tester).playing, isTrue);
      expect(panel, findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('top-stop')));
      await tester.pumpAndSettle();
      expect(top(tester).playing, isFalse);
      expect(panelErrors, isEmpty);
    });

    editorTest('one strip per listed track; volume, Solo and mute act at once (also while playing) and match the inspector', (tester) async {
      await open(tester, const Size(1280, 720));
      await editTrack(tester, 'melody');
      await tester.pumpAndSettle();
      await toggleMixer(tester);
      final ids = [for (final m in mixer(tester).tracks) m.id];
      expect(ids, containsAll(['melody', 'bass', 'drums', 'vocal']));
      for (final id in ids) {
        expect(find.byKey(ValueKey('mixer-strip-$id')), findsOneWidget, reason: id);
      }
      // no Pan, no groove here; the inspector keeps them
      expect(find.descendant(of: panel, matching: find.textContaining('Pan')), findsNothing);
      expect(find.descendant(of: panel, matching: find.textContaining('Groove')), findsNothing);
      expect(find.byKey(const ValueKey('mixer-pan-melody')), findsNothing);
      // (ui-008 G: in the inspector Pan is "Left–right" under Advanced)
      expect(find.byKey(const ValueKey('inspector-advanced'), skipOffstage: false), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('top-play')));
      await tester.pump(const Duration(milliseconds: 200));
      final slider = tester.getRect(find.byKey(const ValueKey('mixer-vol-melody')));
      await tester.dragFrom(Offset(slider.left + slider.width * .85, slider.center.dy), Offset(-slider.width * .5, 0));
      await tester.pump(const Duration(milliseconds: 200));
      expect(top(tester).playing, isTrue, reason: 'the volume moved while it plays');
      final v = int.parse(text(tester, 'mixer-vol-label-melody'));
      expect(v, lessThan(85));
      expect((mixer(tester).vol['melody']! * 100).round(), v);
      expect(text(tester, 'inspector-volume-label'), '$v', reason: 'the inspector shows the same value');
      await tester.tap(find.byKey(const ValueKey('top-stop')));
      await tester.pumpAndSettle();
      expect(((await saved(tester)).vol['melody']! * 100).round(), v);

      await tester.tap(find.byKey(const ValueKey('mixer-solo-bass')));
      await tester.pumpAndSettle();
      expect(mixer(tester).solos, {'bass'});
      await tester.tap(find.byKey(const ValueKey('mixer-solo-bass')));
      await tester.pumpAndSettle();
      expect(mixer(tester).solos, isEmpty);

      await tester.tap(find.byKey(const ValueKey('mixer-mute-melody')));
      await tester.pumpAndSettle();
      expect(mixer(tester).mutes['melody'], isTrue);
      expect(tester.widget<Slider>(find.byKey(const ValueKey('mixer-vol-melody'))).onChanged, isNull, reason: 'no volume drag while muted, like the inspector');
      expect(tester.widget<Slider>(find.byKey(const ValueKey('inspector-volume'))).onChanged, isNull);
      // (ui-011: the inspector has no mute button of its own any more)
      await tester.tap(find.byKey(const ValueKey('mixer-mute-melody')));
      await tester.pumpAndSettle();
      expect(mixer(tester).mutes['melody'], isFalse);
      expect(tester.widget<Slider>(find.byKey(const ValueKey('inspector-volume'))).onChanged, isNotNull);
      expect(panelErrors, isEmpty);
    });

    editorTest('close: the panel button, Esc with the focus inside, Ctrl+M; a fresh editor opens with it closed', (tester) async {
      await open(tester, const Size(1280, 720));
      await toggleMixer(tester);
      await tester.tap(find.byKey(const ValueKey('mixer-panel-close')));
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(top(tester).mixerOpen, isFalse);

      await toggleMixer(tester);
      // Esc outside the panel leaves it open
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);
      Focus.of(tester.element(find.descendant(of: find.byKey(const ValueKey('mixer-solo-melody')), matching: find.byType(Text)))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'editor commands', reason: 'the focus is back on the editor');
      // ... so the shortcuts keep working
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(panel, findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await open(tester, const Size(1280, 720));
      expect(panel, findsNothing, reason: 'the open state is not kept');
    });
  });

  group('small window (960x600)', () {
    for (final locale in const ['ko', 'en']) {
      editorTest('$locale: at least four whole strips, no overflow, and the edit view keeps 200 px over the panel', (tester) async {
        const size = Size(960, 600);
        await open(tester, size, locale: locale);
        await editTrack(tester, 'melody');
        await tester.pumpAndSettle();
        await toggleMixer(tester);
        final r = tester.getRect(panel);
        expect(r.bottom, size.height);
        var whole = 0;
        for (final m in mixer(tester).tracks) {
          final s = tester.getRect(find.byKey(ValueKey('mixer-strip-${m.id}')));
          expect(s.width, greaterThanOrEqualTo(DesktopMixerPanel.minStripWidth));
          if (s.left >= r.left - .5 && s.right <= r.right + .5) whole++;
        }
        expect(whole, greaterThanOrEqualTo(4));
        // tool row + grid between the split handle and the panel
        final handle = tester.getRect(find.byType(DesktopSplitHandle));
        expect(r.top - handle.bottom, greaterThanOrEqualTo(200));
        // closing gives the room back to the timeline
        final withPanel = tester.getSize(find.byKey(const ValueKey('edit-timeline'))).height;
        await toggleMixer(tester);
        expect(tester.getSize(find.byKey(const ValueKey('edit-timeline'))).height, greaterThanOrEqualTo(withPanel));
        await toggleMixer(tester);
        await showArrange(tester);
        await tester.pumpAndSettle();
        expect(tester.getRect(panel).bottom, size.height);
        expect(panelErrors, isEmpty);
      });
    }
  });

  group('the panel alone', () {
    Future<void> pumpPanel(WidgetTester tester, int count, double width) async {
      useOfflineTestFonts();
      final tracks = [
        for (var i = 0; i < count; i++) kTracks[i % kTracks.length].copyWith(id: 't$i', label: 'Track ${i + 1}'),
      ];
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: SizedBox(
                width: width,
                child: DesktopMixerPanel(
                  tracks: tracks,
                  names: const {'t0': 'My lead'},
                  vol: const {'t0': .5},
                  mutes: const {},
                  solos: const {},
                  onVol: (_, _) {},
                  onToggleSolo: (_) {},
                  onToggleMute: (_) {},
                  onClose: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('few tracks share the width; a renamed track shows its name; volume reads 0–100', (tester) async {
      await pumpPanel(tester, 2, 700);
      expect(tester.getSize(find.byKey(const ValueKey('mixer-strip-t0'))).width, 350);
      expect(find.text('My lead'), findsOneWidget);
      expect(find.text('Track 2'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const ValueKey('mixer-vol-label-t0'))).data, '50');
      expect(tester.widget<Text>(find.byKey(const ValueKey('mixer-vol-label-t1'))).data, '85', reason: 'the default volume');
      expect(tester.takeException(), isNull);
    });

    testWidgets('many tracks keep 150 px each and scroll sideways inside the panel', (tester) async {
      await pumpPanel(tester, 9, 700);
      final box = tester.getRect(find.byKey(const ValueKey('mixer-panel')));
      expect(tester.getSize(find.byKey(const ValueKey('mixer-strip-t0'))).width, DesktopMixerPanel.minStripWidth);
      final last = find.byKey(const ValueKey('mixer-strip-t8'));
      expect(tester.getRect(last).left, greaterThan(box.right), reason: 'past the edge until scrolled');
      await tester.drag(find.byKey(const ValueKey('mixer-strips')), const Offset(-2000, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(last).right, closeTo(box.right, .5));
      expect(box.width, 700, reason: 'the panel itself does not grow');
      expect(tester.takeException(), isNull);
    });
  });

  // ui-020 E: the phone has its own panel under the top bar (no Pan, no
  // groove: phone_editor_skeleton_test.dart); never the docked desktop one
  // (ui-029: a touch device of 1100 x 800 is a tablet now, with the desktop
  // layout: the phone is a phone's size)
  editorTest('phone: its own mixer panel; no docked panel', (tester) async {
    await open(tester, const Size(844, 390), desktop: false);
    await tester.tap(find.byTooltip('Mixer'));
    await tester.pumpAndSettle();
    expect(find.byType(PhoneMixerPanel), findsOneWidget);
    expect(find.byKey(const ValueKey('mixer-pan-melody')), findsNothing);
    expect(find.byType(DesktopMixerPanel), findsNothing);
  });
}
