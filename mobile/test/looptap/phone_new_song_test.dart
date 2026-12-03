// ui-024 (docs/specs/ui/ui-024-phone-songs-new.md, PWO-05): what a new
// song opens on a phone. D: the editor with no tracks (the track kind cards
// in one row). The song list's side (the three ways, the MIDI file) is in
// phone_songs_test.dart.
//
// The real editor on a landscape phone screen. The numbers in the test
// names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

import '../support/desktop_view.dart';
import '../support/phone_editor.dart';
import '../support/vocal_take.dart' show FakeRecorder;

void main() {
  final h = PhoneEditorHarness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  Finder k(String key) => find.byKey(ValueKey(key));

  /// A song with no tracks (as "an empty editor" makes it, as the desktop
  /// saves one whose last track was deleted).
  Song blank([String id = 'blank']) => Song(
    id: id,
    title: 'Blank',
    sections: [
      Section(id: 'A', name: 'A', removedBaseTracks: {for (final t in kTracks) t.id}),
    ],
  );

  const kinds = ['melody', 'bass', 'drums', 'beatDec', 'vocal'];

  group('D. the editor with no tracks', () {
    testWidgets('13, 17. "no tracks yet", five cards in one row, "make a track by humming"; no sentence, no instrument card', (tester) async {
      await h.open(tester, blank());
      expect(k('phone-top-bar'), findsOneWidget, reason: 'the phone\'s own editor, not the old plain screen');
      expect(find.byType(AppBar), findsNothing);
      expect(k('phone-no-tracks'), findsOneWidget);
      expect(find.text('아직 트랙이 없어요'), findsOneWidget);
      expect(find.textContaining('어떤 트랙부터'), findsNothing, reason: 'no sentence');
      final cards = [for (final kind in kinds) tester.getRect(k('add-track-$kind'))];
      expect({for (final r in cards) r.top.round()}.length, 1, reason: 'one row');
      expect({for (final r in cards) (r.width.round(), r.height.round())}.length, 1, reason: 'one size');
      expect(cards.first.left, 16);
      expect(cards.last.right, 844 - 16);
      expect(k('add-track-guitarInput'), findsNothing);
      for (final name in ['멜로디', '베이스', '드럼', '샘플 패드', '보컬']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('허밍으로 트랙을 만들 수도 있어요'), findsOneWidget);
      expect(tester.getSize(k('no-tracks-hum')).height, greaterThanOrEqualTo(44));
      // nothing scrolls
      expect(
        tester.state<ScrollableState>(find.descendant(of: k('phone-no-tracks'), matching: find.byType(Scrollable)).first).position.maxScrollExtent,
        0,
      );
      expect(h.overflows, isEmpty);
    });

    testWidgets('16. no tool row; play and record do nothing; the arrange view shows the same cards; no mixer', (tester) async {
      await h.open(tester, blank());
      expect(k('phone-tool-row'), findsNothing);
      await tester.tap(k('phone-play'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(k('phone-record'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(k('phone-no-tracks'), findsOneWidget);
      expect(find.text('4'), findsNothing, reason: 'no count-in');
      await showPhoneArrange(tester);
      expect(k('phone-no-tracks'), findsOneWidget);
      expect(find.byType(Arrangement), findsNothing);
      await tester.tap(k('phone-mixer'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(k('phone-no-tracks'), findsOneWidget);
      expect(h.overflows, isEmpty);
    });

    testWidgets('14. a card makes its track and shows its edit view; undo brings the cards back', (tester) async {
      await h.open(tester, blank());
      await showPhoneArrange(tester);
      await tester.tap(k('add-track-drums'));
      await tester.pumpAndSettle();
      expect(k('phone-no-tracks'), findsNothing);
      expect(find.byType(DrumSurface), findsOneWidget, reason: 'the edit view, the drum pads');
      expect(k('phone-tool-row'), findsOneWidget);
      expect(tester.widget<Text>(k('phone-track-chip-name')).data, '드럼');
      expect([for (final m in h.editor(tester).debugSections.first.trackMetas) m.id], ['drums']);
      await tester.tap(k('phone-undo'));
      await tester.pumpAndSettle();
      expect(k('phone-no-tracks'), findsOneWidget);
      expect(h.editor(tester).debugSections.first.trackMetas, isEmpty);
      // every kind can be the first
      for (final kind in kinds) {
        await h.open(tester, blank('first-$kind'));
        await tester.tap(k('add-track-$kind'));
        await tester.pumpAndSettle();
        expect(k('phone-no-tracks'), findsNothing, reason: kind);
        expect([for (final m in h.editor(tester).debugSections.first.trackMetas) m.id], [kind]);
        expect(h.overflows, isEmpty, reason: kind);
      }
    });

    testWidgets('15. "make a track by humming": a melody track and the hum window', (tester) async {
      // (the window listens to the microphone while it waits)
      final recorder = RecordPlatform.instance;
      RecordPlatform.instance = FakeRecorder();
      addTearDown(() => RecordPlatform.instance = recorder);
      await h.open(tester, blank());
      await tester.tap(k('no-tracks-hum'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect([for (final m in h.editor(tester).debugSections.first.trackMetas) m.id], ['melody']);
      // ui-030 A: the phone's small hum window
      expect(k('hum-window'), findsOneWidget);
      expect(tester.widget<Text>(k('phone-sheet-title')).data, '허밍 · 멜로디');
      await tester.tap(k('phone-sheet-close'));
      // (closing stops the microphone first: real waits)
      for (var i = 0; i < 20 && k('hum-window').evaluate().isNotEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(k('hum-window'), findsNothing);
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(k('phone-track-chip-name')).data, '멜로디');
    });

    for (final (name, size, locale, long, insets) in const [
      ('667', kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('932', kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('notch', kPhone, 'ko', false, kPhoneInsets),
      ('notch 667', kPhoneSmall, 'ko', false, kPhoneInsets),
      ('en 667', kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('long 667', kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('28. the empty editor fits: $name', (tester) async {
        await h.open(tester, blank('fit-$name'), size: size, locale: locale, long: long, insets: insets);
        final cards = [for (final kind in kinds) tester.getRect(k('add-track-$kind'))];
        expect({for (final r in cards) r.top.round()}.length, 1, reason: 'one row');
        expect(cards.first.left, greaterThanOrEqualTo(insets.left));
        expect(cards.last.right, lessThanOrEqualTo(size.width - insets.right));
        expect(tester.getRect(k('no-tracks-hum')).bottom, lessThanOrEqualTo(size.height - insets.bottom));
        expect(h.overflows, isEmpty);
      });
    }
  });
}
