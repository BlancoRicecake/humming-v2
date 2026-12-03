// ui-030 D (docs/specs/ui/ui-030-phone-small-sheets.md, PWO-10): the
// phone's instrument window, in the frame of the other phone windows: the
// categories in a list on the left, the chosen category's instruments in a
// grid on the right. A press on an instrument sets it at once (as before).
//
// The window by itself on a bare phone screen. The numbers in the test
// names are the spec's acceptance tests.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/layout_mode.dart';
import 'package:humming/looptap/music/instruments.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/sheets/instrument_sheet.dart';

import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneInsets, kPhoneSmall;
import '../support/phone_sheets.dart';

class _Store extends LoopStore {
  @override
  bool get loaded => true;
}

void main() {
  final prefs = LoopPrefs.instance;
  final overflows = <String>[];
  final picks = <int>[];
  Finder k(String key) => find.byKey(ValueKey(key));
  Finder inside(String column, Finder what) => find.descendant(of: k(column), matching: what);

  setUp(() {
    useOfflineTestFonts();
    LayoutMode.debugDesktopOverride = false;
    prefs.instrumentFavorites.value = const {};
    overflows.clear();
    picks.clear();
  });
  tearDown(() {
    LayoutMode.debugDesktopOverride = null;
    prefs.instrumentFavorites.value = const {};
  });

  Future<void> open(
    WidgetTester tester, {
    String track = 'melody',
    String label = '멜로디',
    int program = 0,
    Size size = kPhone,
    EdgeInsets insets = EdgeInsets.zero,
    String locale = 'ko',
    bool long = false,
  }) async {
    collectOverflows(overflows);
    final host = await pumpPhoneHost(tester, store: _Store(), size: size, insets: insets, locale: locale, long: long);
    showInstrumentSheet(host, trackId: track, trackLabel: label, currentProgram: program, onPick: picks.add);
    await tester.pumpAndSettle();
  }

  bool chosen(WidgetTester tester, String key) =>
      tester.widget<Semantics>(inside(key, find.byType(Semantics)).first).properties.selected == true;

  bool picked(WidgetTester tester, int program) =>
      tester.widget<Semantics>(inside('instrument-$program', find.byType(Semantics)).first).properties.selected == true;

  final melody = instrumentCategoriesForTrack('melody');

  testWidgets('22. the phone frame: the categories on the left, the instruments of the current one on the right', (tester) async {
    final second = melody[1].instruments.first.program;
    await open(tester, program: second);
    expect(k('instrument-window'), findsOneWidget);
    expect(phoneSheetRect(tester), const Rect.fromLTRB(8, 8, 844 - 8, 390 - 8));
    expect(tester.widget<Text>(k('phone-sheet-title')).data, '멜로디 악기');
    expect(tester.getSize(k('phone-sheet-close')).height, greaterThanOrEqualTo(44));
    for (var i = 0; i < melody.length; i++) {
      expect(inside('phone-sheet-left', k('instrument-category-$i')), findsOneWidget, reason: melody[i].label);
    }
    expect(tester.getSize(k('instrument-category-0')).height, greaterThanOrEqualTo(44));
    // it opens on the category of the track's instrument
    expect(chosen(tester, 'instrument-category-1'), isTrue);
    expect(chosen(tester, 'instrument-category-0'), isFalse);
    for (final inst in melody[1].instruments) {
      expect(inside('phone-sheet-right', k('instrument-${inst.program}')), findsOneWidget, reason: inst.label);
    }
    expect(picked(tester, second), isTrue, reason: 'the track’s instrument is marked');
    expect(k('instrument-${melody[0].instruments.first.program}'), findsNothing);
    // three in a row
    final cells = [for (final inst in melody[1].instruments.take(4)) tester.getRect(k('instrument-${inst.program}'))];
    if (cells.length >= 3) {
      expect({cells[0].top, cells[1].top, cells[2].top}, hasLength(1));
      expect(cells[1].left, greaterThan(cells[0].right));
    }
    if (cells.length == 4) expect(cells[3].top, greaterThan(cells[0].top));
    expect(cells.first.height, greaterThanOrEqualTo(48));
    // the left column is the narrow one
    expect(tester.getSize(k('phone-sheet-left')).width, lessThan(tester.getSize(k('phone-sheet-right')).width / 2));
    expect(overflows, isEmpty);
  });

  testWidgets('22. a category changes the right side; an instrument is set at once and marked; the window stays', (tester) async {
    await open(tester, program: melody[0].instruments.first.program);
    final first = melody[0].instruments.first.program;
    expect(k('instrument-$first'), findsOneWidget);
    await tester.tap(k('instrument-category-2'));
    await tester.pumpAndSettle();
    expect(chosen(tester, 'instrument-category-2'), isTrue);
    expect(k('instrument-$first'), findsNothing);
    final other = melody[2].instruments.last.program;
    await tester.ensureVisible(k('instrument-$other'));
    await tester.pumpAndSettle();
    expect(picked(tester, other), isFalse);
    await tester.tap(find.descendant(of: k('instrument-$other'), matching: find.byType(Text)).first);
    await tester.pumpAndSettle();
    expect(picks, [other]);
    expect(picked(tester, other), isTrue);
    expect(k('instrument-window'), findsOneWidget, reason: 'several can be tried before closing');
    await tester.tap(k('phone-sheet-close'));
    await tester.pumpAndSettle();
    expect(k('instrument-window'), findsNothing);
    expect(overflows, isEmpty);
  });

  testWidgets('22. the star: a favourite makes a "favourites" category first; taking the star off takes it away', (tester) async {
    final first = melody[0].instruments.first;
    await open(tester, program: first.program);
    expect(find.text('즐겨찾기'), findsNothing);
    final star = find.descendant(of: k('instrument-${first.program}'), matching: find.byType(IconButton));
    expect(tester.getSize(star).height, greaterThanOrEqualTo(44));
    await tester.tap(star);
    await tester.pumpAndSettle();
    expect(picks, isEmpty, reason: 'the star does not pick the instrument');
    expect(prefs.favoritesForInstrumentRole('melody'), [first.program]);
    expect(tester.widget<Text>(inside('instrument-category-0', find.byType(Text))).data, '즐겨찾기');
    expect(k('instrument-category-${melody.length}'), findsOneWidget, reason: 'one more category');
    await tester.tap(k('instrument-category-0'));
    await tester.pumpAndSettle();
    expect(inside('phone-sheet-right', find.byType(IconButton)), findsOneWidget, reason: 'the one favourite');
    await tester.tap(inside('phone-sheet-right', find.byType(IconButton)));
    await tester.pumpAndSettle();
    expect(prefs.favoritesForInstrumentRole('melody'), isEmpty);
    expect(find.text('즐겨찾기'), findsNothing);
    expect(overflows, isEmpty);
  });

  testWidgets('22. a drum track: the kits', (tester) async {
    await open(tester, track: 'drums', label: '드럼');
    expect(tester.widget<Text>(k('phone-sheet-title')).data, '드럼 악기');
    expect(find.text('Standard'), findsWidgets);
    final kits = instrumentCategoriesForTrack('drums');
    expect(k('instrument-category-${kits.length - 1}'), findsOneWidget);
    expect(overflows, isEmpty);
  });

  for (final (name, size, insets, locale, long) in const [
    ('844', kPhone, EdgeInsets.zero, 'ko', false),
    ('notch', kPhone, kPhoneInsets, 'ko', false),
    ('667', kPhoneSmall, kPhoneInsets, 'ko', false),
    ('en 667', kPhoneSmall, kPhoneInsets, 'en', false),
    ('long 667', kPhoneSmall, kPhoneInsets, 'ko', true),
  ]) {
    testWidgets('23. nothing overflows and every category and instrument is reached: $name', (tester) async {
      await open(tester, size: size, insets: insets, locale: locale, long: long);
      final frame = phoneSheetRect(tester);
      expect(frame.left, greaterThanOrEqualTo(insets.left + 8));
      expect(frame.right, lessThanOrEqualTo(size.width - insets.right - 8));
      expect(frame.bottom, lessThanOrEqualTo(size.height - 8));
      for (var i = 0; i < melody.length; i++) {
        await tester.ensureVisible(k('instrument-category-$i'));
        await tester.pumpAndSettle();
        expect(frame.contains(tester.getCenter(k('instrument-category-$i'))), isTrue, reason: 'category $i');
        await tester.tap(k('instrument-category-$i'));
        await tester.pumpAndSettle();
        for (final inst in [melody[i].instruments.first, melody[i].instruments.last]) {
          await tester.ensureVisible(k('instrument-${inst.program}'));
          await tester.pumpAndSettle();
          expect(frame.contains(tester.getCenter(k('instrument-${inst.program}'))), isTrue, reason: inst.label);
        }
        expect(overflows, isEmpty, reason: melody[i].label);
      }
      if (size == kPhoneSmall && !long) {
        // a narrow phone: two in a row
        final cells = [for (final inst in melody.last.instruments.take(3)) k('instrument-${inst.program}')];
        if (cells.length == 3) {
          await tester.ensureVisible(cells[0]);
          await tester.pumpAndSettle();
          expect(tester.getRect(cells[0]).top, tester.getRect(cells[1]).top);
          expect(tester.getRect(cells[2]).top, greaterThan(tester.getRect(cells[0]).top));
        }
      }
    });
  }

  testWidgets('25. the desktop keeps its window', (tester) async {
    LayoutMode.debugDesktopOverride = true;
    final host = await pumpPhoneHost(tester, store: _Store(), size: const Size(1280, 720));
    showInstrumentSheet(host, trackId: 'melody', trackLabel: '멜로디', currentProgram: 0, onPick: picks.add);
    await tester.pumpAndSettle();
    expect(k('instrument-window'), findsNothing);
    expect(k('phone-sheet'), findsNothing);
    expect(find.text('멜로디 악기'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsWidgets, reason: 'the category chips in a row');
  });
}
