// ui-014 B (docs/specs/ui/ui-014-l10n-and-shortcuts.md, WO-10): the shortcut
// list after the desktop refresh — names follow the new screens, nothing of a
// feature that is gone, and a key that plays a pad or a piano key is never
// also a grid shortcut (the instrument key comes first, also after the user
// moved the keys).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/desktop_instrument.dart';
import 'package:humming/looptap/widgets/shortcut_help.dart';

import '../support/step_grid_harness.dart';

PitchNote at(int midi, int step, {int dur = 1}) =>
    PitchNote(midi: midi, freq: 261.63, step: step, dur: dur, velocity: 96);

void main() {
  tearDown(() => LoopPrefs.instance.keyboardBindings.value = {});

  group('the list', () {
    for (final locale in const ['ko', 'en']) {
      test('$locale: names follow the new screens; nothing of groove or play chance', () {
        final l = lookupL10n(Locale(locale));
        final ko = locale == 'ko';
        final edit = [for (final s in kEditShortcuts) s.label(l)];
        final desk = [for (final s in kDesktopShortcuts) desktopShortcutLabel(l, s.id)];
        final all = [...edit, ...desk].join('\n');
        for (final gone in ko ? ['그루브', '확률', '퀀타이즈', '펼치기 (아르페지오)', '코드 깔기', '피아노롤'] : ['Groove', 'Chance', 'Quantize', 'Arpeggiate', 'Chord below', 'Piano roll']) {
          expect(all.toLowerCase(), isNot(contains(gone.toLowerCase())), reason: gone);
        }
        expect(edit, contains(ko ? '박자 맞추기 (선택, 없으면 트랙 전체)' : 'Fix timing (selection, or the whole track)'));
        expect(edit, contains(ko ? '박자 맞추기 설정' : 'Fix timing options'));
        expect(edit, contains(ko ? '아르페지오' : 'Arpeggio'));
        expect(edit, contains(ko ? '선택한 노트에 화음 넣기' : 'Add a chord to the selected notes'));
        expect(edit, contains(ko ? '화음 종류 고르기' : 'Pick the chord kind'));
        expect(edit, contains(ko ? '강약 올리기/내리기' : 'Velocity up/down'));
        expect(desk, contains(ko ? '믹서' : 'Mixer'));
        expect(desk, contains(l.topPlayAll));
        // the notes under the list speak of the grid too
        expect(l.shortcutHelpLegatoNote, isNot(contains(ko ? '피아노롤' : 'piano roll')));
        expect(l.shortcutHelpHumNote, isNot(contains(ko ? '피아노롤' : 'piano roll')));
        expect(l.shortcutSectionPianoRoll, ko ? '그리드 (넣기 · 고르기)' : 'Grid (add · select)');
      });
    }

    test('the mixer is Ctrl+M and the whole song is Shift+Space; no shortcut is Ctrl+G', () {
      DesktopShortcut one(DesktopShortcutId id) => kDesktopShortcuts.firstWhere((s) => s.id == id);
      expect(one(DesktopShortcutId.mixer).key, LogicalKeyboardKey.keyM);
      expect(one(DesktopShortcutId.mixer).command, isTrue);
      expect(one(DesktopShortcutId.playAll).key, LogicalKeyboardKey.space);
      expect(one(DesktopShortcutId.playAll).shift, isTrue);
      expect(kDesktopShortcuts.where((s) => s.key == LogicalKeyboardKey.keyG && s.command && !s.shift), isEmpty);
    });
  });

  group('a pad key comes before a grid letter', () {
    Widget pads({List<String> labels = const ['C', 'D', 'E'], required Widget child}) => DesktopInstrument(
      capturePointerFocus: false,
      group: 'piano',
      identity: 'melody',
      labels: labels,
      onDown: (_) => () {},
      child: child,
    );

    testWidgets('owns(): only keys that play a pad on screen right now', (tester) async {
      expect(DesktopInstrument.owns(PhysicalKeyboardKey.keyA), isFalse, reason: 'no instrument on screen');
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(body: pads(labels: const ['C', '', 'E'], child: const SizedBox())),
        ),
      );
      expect(DesktopInstrument.owns(PhysicalKeyboardKey.keyA), isTrue);
      expect(DesktopInstrument.owns(PhysicalKeyboardKey.keyS), isFalse, reason: 'a slot with nothing on it');
      expect(DesktopInstrument.owns(PhysicalKeyboardKey.keyD), isTrue);
      expect(DesktopInstrument.owns(PhysicalKeyboardKey.keyF), isFalse, reason: 'past the last pad');
      expect(DesktopInstrument.owns(PhysicalKeyboardKey.keyM), isFalse);
      // the user moves the first key to M
      LoopPrefs.instance.keyboardBindings.value = {
        'piano': [PhysicalKeyboardKey.keyM.usbHidUsage, ...pianoKeys.skip(1).map((k) => k.usbHidUsage)],
      };
      expect(DesktopInstrument.owns(PhysicalKeyboardKey.keyM), isTrue);
      expect(DesktopInstrument.owns(PhysicalKeyboardKey.keyA), isFalse);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      expect(DesktopInstrument.owns(PhysicalKeyboardKey.keyM), isFalse, reason: 'gone from the screen');
    });

    testWidgets('M mutes the selection — unless M plays a piano key', (tester) async {
      var hits = 0;
      final key = await mountGrid(
        tester,
        [at(60, 1)],
        wrap:
            (grid) => DesktopInstrument(
              capturePointerFocus: false,
              group: 'piano',
              identity: 'melody',
              labels: const ['C', 'D', 'E'],
              onDown: (_) {
                hits++;
                return () {};
              },
              child: grid,
            ),
      );
      final state = key.currentState!;
      await tester.tapAt(gridPoint(tester, 1.5, 60));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM, physicalKey: PhysicalKeyboardKey.keyM);
      await tester.pump();
      expect(state.notes.single.muted, isTrue, reason: 'the grid shortcut, as before');
      expect(hits, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyM, physicalKey: PhysicalKeyboardKey.keyM);
      await tester.pump();
      expect(state.notes.single.muted, isFalse);
      final commits = state.commits;

      LoopPrefs.instance.keyboardBindings.value = {
        'piano': [PhysicalKeyboardKey.keyM.usbHidUsage, ...pianoKeys.skip(1).map((k) => k.usbHidUsage)],
      };
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyM, physicalKey: PhysicalKeyboardKey.keyM);
      await tester.pump();
      expect(hits, 1, reason: 'the piano key plays');
      expect(state.notes.single.muted, isFalse, reason: 'and the grid leaves the key alone');
      expect(state.commits, commits);
    });
  });
}
