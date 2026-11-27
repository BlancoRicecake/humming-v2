import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/guitar_engine.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/widgets/sheets/guitar_board.dart';

class _Engine extends Fake implements GuitarEngine {
  final opens = <int?>[];
  final gains = <double>[];
  final changes = <Set<GuitarEffect>>[];
  final amounts = <GuitarEffect, double>{};
  final details = <GuitarDetail, double>{};
  @override
  void setDetail(GuitarDetail parameter, double value) =>
      details[parameter] = value;
  @override
  void setAmount(GuitarEffect effect, double value) => amounts[effect] = value;
  bool disconnected = false;
  @override
  void refresh() {}
  @override
  List<String> devices({required bool output}) => [
    output ? 'USB phones' : 'Instrument',
  ];
  @override
  void open(int input, int? output) => opens.add(output);
  @override
  void Function() get close => () {};
  @override
  void Function() get stop => () {};
  @override
  void setEffects(Set<GuitarEffect> effects) => changes.add(Set.of(effects));
  @override
  double Function() get peak => () => .25;
  @override
  double Function() get outputPeak => () => .125;
  @override
  void Function(double) get volume => gains.add;
  @override
  int Function() get lost => () => disconnected ? 1 : 0;
  @override
  int Function() get frames => () => 4800;
  @override
  void record(int capacity) {}
  @override
  Float32List take({required bool wet}) =>
      Float32List.fromList([wet ? .5 : .25]);
}

class _RouteChanges extends NavigatorObserver {
  int pops = 0;
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pops++;
  }
}

void main() {
  testWidgets('compact library adds a pedal without powering it on', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(420, 620));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final board = GuitarPedalSettings();
    await tester.pumpWidget(
      MaterialApp(localizationsDelegates: L10n.localizationsDelegates, supportedLocales: L10n.supportedLocales, 
        home: Scaffold(
          body: GuitarBoard(
            pedals: board,
            maxFrames: 48000,
            save: (_, _) async => true,
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('library-reverb')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('library-toggle')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('library-reverb')));
    await tester.pump();
    expect(board.selected, GuitarEffect.reverb);
    expect(board.enabled, isEmpty);
    expect(
      GuitarPedalSettings.fromJson(board.toJson()).installed,
      contains(GuitarEffect.reverb),
    );
    expect(find.byKey(const ValueKey('detail-reverbDecay')), findsOneWidget);
  });
  test(
    'speaker level is saved and restored independently of other outputs',
    () async {
      final root = await Directory('build').createTemp('guitar-monitor-prefs-');
      LoopPrefs.rootOverride = root;
      addTearDown(() async {
        LoopPrefs.rootOverride = null;
        await root.delete(recursive: true);
      });
      final prefs = LoopPrefs.instance;
      await prefs.saveGuitarMonitorDb('Speakers', -10);
      final file = File('${root.path}/looptap/prefs.json');
      final saved = jsonDecode(await file.readAsString());
      expect(saved['guitarMonitorLevels']['Speakers'], -10);
      saved['guitarMonitorLevels']['Speakers'] = -9;
      await file.writeAsString(jsonEncode(saved));
      prefs.debugAllowReload();
      await prefs.bootstrap();
      expect(prefs.guitarMonitorDb('Speakers'), -9);
      expect(prefs.guitarMonitorDb('USB phones'), -18);
    },
  );
  testWidgets(
    'monitor starts at -18 dB and restores the selected speaker gain on reconnect',
    (tester) async {
      final engine = _Engine();
      final routes = _RouteChanges();
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(localizationsDelegates: L10n.localizationsDelegates, supportedLocales: L10n.supportedLocales, 
          navigatorObservers: [routes],
          home: Scaffold(
            body: SingleChildScrollView(
              child: GuitarBoard(
                maxFrames: 48000,
                createEngine: () => engine,
                save: (_, _) async => true,
              ),
            ),
          ),
        ),
      );
      Future<void> select(int index, String name) async {
        await tester.tap(find.byType(DropdownButtonFormField<int>).at(index));
        await tester.pumpAndSettle();
        await tester.tap(find.text(name).last);
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byKey(const ValueKey('guitar-instrument')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('pedal-overdrive')).hitTestable(),
        findsNothing,
      );
      await select(0, 'Instrument');
      await select(1, 'USB phones');
      await tester.tap(find.text('Listen on selected output'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(engine.gains.single, closeTo(.12589, .00001));
      expect(find.text('App output level').hitTestable(), findsOneWidget);
      final slider = tester.widget<Slider>(
        find.byType(Slider).hitTestable().last,
      );
      slider.onChanged!(0);
      expect(engine.gains.last, 1);
      slider.onChanged!(12);
      expect(engine.gains.last, closeTo(3.981, .001));
      slider.onChanged!(-60);
      expect(engine.gains.last, 0);
      final popsBeforeReturn = routes.pops;
      slider.onChanged!(-12);
      slider.onChangeEnd!(-12);
      await tester.tap(find.byKey(const ValueKey('return-guitar-board')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      for (final name in ['overdrive', 'distortion', 'delay', 'overdrive']) {
        final toggle = find.byKey(ValueKey('pedal-$name'));
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump();
      }
      expect(engine.changes, [
        <GuitarEffect>{},
        {GuitarEffect.overdrive},
        {GuitarEffect.overdrive, GuitarEffect.distortion},
        {GuitarEffect.overdrive, GuitarEffect.distortion, GuitarEffect.delay},
        {GuitarEffect.distortion, GuitarEffect.delay},
      ]);
      Future<void> click(String key) async {
        final target = find.byKey(ValueKey(key));
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pump();
      }

      final changesBeforeSelection = engine.changes.length;
      await click('select-delay');
      expect(engine.changes.length, changesBeforeSelection);
      expect(find.byKey(const ValueKey('detail-driveTone')), findsNothing);
      tester
          .widget<Slider>(find.byKey(const ValueKey('amount-delay')))
          .onChanged!(.72);
      await tester.pump();
      expect(engine.amounts[GuitarEffect.delay], .72);
      await tester.ensureVisible(find.byKey(const ValueKey('knob-delay')));
      await tester.drag(
        find.byKey(const ValueKey('knob-delay')),
        const Offset(0, -32),
      );
      await tester.pump();
      expect(engine.amounts[GuitarEffect.delay], greaterThan(.72));
      expect(engine.details[GuitarDetail.delayTime], 320);
      expect(engine.details[GuitarDetail.feedback], .32);
      for (final name in ['noiseGate', 'chorus', 'reverb']) {
        await click('library-$name');
      }
      for (final name in ['noiseGate', 'chorus', 'reverb', 'amp']) {
        final toggle = find.byKey(ValueKey('pedal-$name'));
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump();
      }
      expect(
        engine.changes.last,
        containsAll([
          GuitarEffect.noiseGate,
          GuitarEffect.chorus,
          GuitarEffect.reverb,
          GuitarEffect.amp,
        ]),
      );
      expect(engine.details[GuitarDetail.gateThreshold], -54);
      final bassKnob = find.byKey(const ValueKey('amp-knob-bass'));
      await tester.ensureVisible(bassKnob);
      await tester.drag(bassKnob, const Offset(0, -32));
      await tester.pump();
      expect(engine.details[GuitarDetail.bass], greaterThan(0));
      expect(
        tester.widget<Slider>(find.byKey(const ValueKey('detail-bass'))).value,
        engine.details[GuitarDetail.bass],
      );
      for (final p in GuitarDetail.values) {
        await click('select-${p.effect.name}');
        tester
            .widget<Slider>(find.byKey(ValueKey('detail-${p.name}')))
            .onChanged!(p.max);
        await tester.pump();
        expect(engine.details[p], p.max);
      }
      await click('library-chorus');
      expect(find.byKey(const ValueKey('pedal-chorus')), findsNothing);
      expect(engine.changes.last, isNot(contains(GuitarEffect.chorus)));
      await click('library-chorus');
      expect(
        tester
            .widget<Slider>(find.byKey(const ValueKey('detail-chorusMix')))
            .value,
        1,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('guitar-instrument')),
      );
      await tester.tap(find.byKey(const ValueKey('guitar-instrument')));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.text('App output level').hitTestable(), findsOneWidget);
      expect(engine.opens, [0]);
      expect(routes.pops, popsBeforeReturn);
      expect(engine.gains.last, closeTo(.25119, .00001));
      await tester.tap(find.text('Stop audio').hitTestable());
      await tester.pump();
      await tester.tap(find.text('Listen on selected output'));
      await tester.pump();
      expect(engine.opens, [0, 0]);
      expect(engine.gains.last, closeTo(.25119, .00001));
      await tester.pumpWidget(const SizedBox.shrink());
      semantics.dispose();
    },
  );
  testWidgets('input-only take survives disconnect without opening speakers', (
    tester,
  ) async {
    final engine = _Engine();
    var saved = false;
    await tester.pumpWidget(
      MaterialApp(localizationsDelegates: L10n.localizationsDelegates, supportedLocales: L10n.supportedLocales, 
        home: Scaffold(
          body: GuitarBoard(
            maxFrames: 48000,
            createEngine: () => engine,
            save: (dry, wet) async {
              expect(dry.single, .25);
              expect(wet.single, .5);
              saved = true;
              return true;
            },
          ),
        ),
      ),
    );
    expect(engine.opens, isEmpty);
    await tester.tap(find.byKey(const ValueKey('guitar-instrument')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Instrument').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check input'));
    await tester.pump();
    expect(engine.opens, [null]);
    await tester.tap(find.text('Record this section'));
    await tester.pump();
    engine.disconnected = true;
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Audio stopped').hitTestable(), findsOneWidget);
    await tester.tap(find.textContaining('Save to song'));
    await tester.pumpAndSettle();
    expect(saved, true);
    expect(engine.opens, [null]);
  });
}
