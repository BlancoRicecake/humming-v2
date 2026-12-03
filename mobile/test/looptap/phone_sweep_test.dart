// The phone sweep (work order PWO-10 E, docs/work-orders/phone-sweep.md):
// every main phone screen, window and notice, opened at three screen sizes,
// in English, with the long made-up texts, with the notch on either side
// and with the device's text 1.3 times as large. What overflows, what is
// under the notch and what could not be opened is written to a report; in
// the configurations marked for it a picture of every stop is saved.
//
// A tool, not a check: it runs only with an output folder and it never
// fails on what it finds.
//
//   flutter test --no-pub test/looptap/phone_sweep_test.dart \
//     --dart-define=HUMTRACK_SWEEP_OUT=C:/src/humming-v2/artifacts/phone/sweep
//   (add --dart-define=HUMTRACK_SWEEP_REAL_FONT=true for real letters and
//   the pictures; without it the test font, whose letters are wider)
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart' show LoadIssue;
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart' show DesktopCommands;
import 'package:humming/looptap/widgets/sheets/paywall_sheet.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/services/iap_service.dart' show kProductMonthly, kProductYearly;
import 'package:provider/provider.dart';

import '../support/long_l10n.dart';
import '../support/offline_fonts.dart';
import '../support/phone_editor.dart';
import '../support/phone_sheets.dart' show collectOverflows;
import '../support/real_fonts.dart';
import '../support/vocal_take.dart';

const _out = String.fromEnvironment('HUMTRACK_SWEEP_OUT');
const _realFont = bool.fromEnvironment('HUMTRACK_SWEEP_REAL_FONT');

class _Config {
  const _Config(this.size, this.words, this.insets, this.scale, {this.shots = false});
  final Size size;

  /// 'ko', 'en', or 'long' (Korean, every text made longer).
  final String words;
  final EdgeInsets insets;
  final double scale;

  /// Pictures of every stop (with the real font only).
  final bool shots;

  String get name {
    final notch =
        insets == EdgeInsets.zero
            ? 'flat'
            : insets.left > 0 && insets.right > 0
            ? 'notch-both'
            : insets.left > 0
            ? 'notch-left'
            : 'notch-right';
    return '${size.width.toInt()}x${size.height.toInt()}_${words}_${notch}_x$scale';
  }
}

const _notchLeft = EdgeInsets.fromLTRB(47, 0, 0, 21);
const _notchRight = EdgeInsets.fromLTRB(0, 0, 47, 21);

final _configs = [
  for (final size in const [kPhone, kPhoneSmall, kPhoneLarge]) ...[
    _Config(size, 'ko', EdgeInsets.zero, 1, shots: true),
    _Config(size, 'en', EdgeInsets.zero, 1, shots: size == kPhoneSmall),
    _Config(size, 'long', EdgeInsets.zero, 1),
    _Config(size, 'ko', _notchLeft, 1, shots: size == kPhone),
    _Config(size, 'ko', _notchRight, 1, shots: size == kPhone),
    _Config(size, 'ko', EdgeInsets.zero, 1.3, shots: true),
    _Config(size, 'en', kPhoneInsets, 1.3, shots: size == kPhoneSmall),
    _Config(size, 'long', kPhoneInsets, 1),
  ],
];

/// config \t stop \t kind \t what
final _report = <String>[];

class _NoticeStore extends PhoneStore {
  @override
  LoadIssue get loadIssue => LoadIssue.recoveredFromBackup;
}

PitchNote _n(int midi, int step, int dur, {int? velocity}) =>
    PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: velocity);

/// Two sections, six tracks; a melody, a very soft bass, drums.
Song _song(String id) {
  final a = Section(id: 'a', name: 'A', bars: 2);
  final b = Section(id: 'b', name: 'B', bars: 4);
  a.tracks['melody']!.pitchNotes.addAll([
    _n(69, 0, 6),
    _n(72, 6, 3),
    _n(71, 9, 3),
    _n(69, 12, 12),
    _n(72, 24, 6),
    _n(74, 30, 2),
  ]);
  a.tracks['bass']!.pitchNotes.addAll([
    _n(45, 0, 8, velocity: 4),
    _n(43, 8, 8, velocity: 5),
    _n(41, 16, 8, velocity: 6),
    _n(40, 24, 8, velocity: 7),
  ]);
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
  final overflows = <String>[];

  setUp(() async {
    await h.setUp();
    if (!_realFont) useOfflineTestFonts();
    await rig.setUp(h.root, synth: false);
    SongsScreen.debugDesktopOverride = false;
    SongsScreen.debugNow = () => DateTime(2026, 12, 4, 15);
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.editSurface.value = 'pads';
  });
  tearDown(() async {
    SongsScreen.debugDesktopOverride = null;
    SongsScreen.debugNow = null;
    LoopPrefs.instance.resetGridLayout();
    LoopPrefs.instance.editSurface.value = 'pads';
    await rig.tearDown();
    await h.tearDown();
  });
  tearDownAll(() {
    if (_out.isEmpty) return;
    final file = File('$_out/report-${_realFont ? 'real' : 'test'}-font.tsv');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('${_report.join('\n')}\n');
  });

  for (final config in _configs) {
    testWidgets('sweep ${config.name}', (tester) async {
      if (_out.isEmpty) return;
      if (_realFont) await tester.runAsync(loadScreenshotFonts);
      collectOverflows(overflows);
      final capture = GlobalKey();
      var opened = 0;
      final safe = Rect.fromLTRB(
        config.insets.left,
        config.insets.top,
        config.size.width - config.insets.right,
        config.size.height - config.insets.bottom,
      );
      Finder k(String key) => find.byKey(ValueKey(key));

      void note(String stop, String kind, String what) => _report.add('${config.name}\t$stop\t$kind\t$what');

      /// Frames until the screen is still (a spinner or a meter never is:
      /// it stops after a second and a half).
      Future<void> settle() async {
        await tester.pump();
        for (var i = 0; i < 30 && tester.binding.hasScheduledFrame; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      Future<void> show(Widget home, {PhoneStore? store}) async {
        EditScreen.debugForgetPhoneViews();
        await tester.binding.setSurfaceSize(config.size);
        await tester.pumpWidget(
          RepaintBoundary(
            key: capture,
            child: ChangeNotifierProvider<LoopStore>.value(
              value: store ?? h.store,
              child: MaterialApp(
                key: ValueKey('sweep-${opened++}'),
                theme: loopTapTheme(),
                debugShowCheckedModeBanner: false,
                locale: Locale(config.words == 'en' ? 'en' : 'ko'),
                localizationsDelegates: config.words == 'long' ? longL10nDelegates : L10n.localizationsDelegates,
                supportedLocales: L10n.supportedLocales,
                builder:
                    (context, child) => MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        textScaler: TextScaler.linear(config.scale),
                        padding: config.insets,
                        viewPadding: config.insets,
                      ),
                      child: child!,
                    ),
                home: home,
              ),
            ),
          ),
        );
        await settle();
      }

      Future<void> editor({Song? song}) => show(EditScreen(key: ValueKey('sweep-song-$opened'), song: song ?? _song('s$opened')));

      Future<void> tap(String key) async {
        // (a row that scrolls sideways: bring the button in first)
        await tester.ensureVisible(k(key).first);
        await settle();
        await tester.tap(k(key).first);
        await settle();
      }

      /// A button of the top bar's right end ('undo', 'redo', 'mixer',
      /// 'export'). On a narrow screen the four are folded into one menu.
      Future<void> barAction(String id) async {
        if (k('phone-$id').evaluate().isNotEmpty) return tap('phone-$id');
        await tap('phone-editor-more');
        await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuItem<String> && w.value == id));
        await settle();
      }

      Future<void> hold(String key) async {
        await tester.longPress(k(key));
        await settle();
      }

      /// The edit view of [track] (the track chip, its list).
      Future<void> edit(String track) async {
        await tap('phone-view-edit');
        await tap('phone-track-chip');
        await tester.ensureVisible(k('phone-track-item-$track'));
        await settle();
        await tap('phone-track-item-$track');
      }

      Future<void> picture(String stop) async {
        if (!_realFont || !config.shots) return;
        final boundary = capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('$_out/${config.name}/$stop.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }

      /// [keys] that are on the screen are inside the safe area.
      Future<void> inSafeArea(String stop, List<String> keys) async {
        for (final key in keys) {
          final found = k(key);
          if (found.evaluate().isEmpty) continue;
          var r = tester.getRect(found.first);
          bool outside() =>
              r.left < safe.left - .5 || r.right > safe.right + .5 || r.top < safe.top - .5 || r.bottom > safe.bottom + .5;
          if (!outside()) continue;
          // in a row that scrolls sideways it is reached by scrolling
          await tester.ensureVisible(found.first);
          await settle();
          r = tester.getRect(found.first);
          if (!outside()) {
            note(stop, 'SCROLLED', key);
            continue;
          }
          {
            note(
              stop,
              'HIDDEN',
              '$key ${r.left.round()}..${r.right.round()} x ${r.top.round()}..${r.bottom.round()} '
                  'outside ${safe.left.round()}..${safe.right.round()} x ${safe.top.round()}..${safe.bottom.round()}',
            );
          }
        }
      }

      /// The words under [keys] are whole (not ended with "…").
      void whole(String stop, List<String> keys) {
        for (final key in keys) {
          final text = find.descendant(of: k(key), matching: find.byType(RichText));
          if (text.evaluate().isEmpty) continue;
          if (tester.renderObject<RenderParagraph>(text.first).didExceedMaxLines) note(stop, 'CUT', key);
        }
      }

      /// [keys] are seen in the column [view] without scrolling it.
      void inView(String stop, String view, List<String> keys) {
        if (k(view).evaluate().isEmpty) return;
        final box = tester.getRect(k(view));
        for (final key in keys) {
          if (k(key).evaluate().isEmpty) continue;
          final r = tester.getRect(k(key).first);
          if (r.top < box.top - .5 || r.bottom > box.bottom + .5) {
            note(stop, 'NEEDS-SCROLL', '$key ${r.top.round()}..${r.bottom.round()} in ${box.top.round()}..${box.bottom.round()}');
          }
        }
      }

      String summary(String report) {
        final by = RegExp(r'overflowed by ([\d.]+) pixels on the (\w+)').firstMatch(report);
        final where = RegExp(r'(\w+\.dart):(\d+)').firstMatch(report);
        return '${by?.group(1) ?? '?'} px ${by?.group(2) ?? '?'} @ ${where?.group(1) ?? '?'}:${where?.group(2) ?? '?'}';
      }

      /// One stop: [go] gets there; what overflowed on the way is written
      /// down, a picture is taken, [keys] are looked for under the notch.
      Future<void> stop(
        String name,
        Future<void> Function() go, {
        List<String> keys = const [],
        bool shot = true,
        void Function()? also,
      }) async {
        final before = overflows.length;
        try {
          await go();
          if (shot) await picture(name);
          also?.call();
          await inSafeArea(name, keys);
        } catch (e) {
          note(name, 'FAILED', e.toString().split('\n').first);
        }
        for (final report in {for (final o in overflows.sublist(before)) summary(o)}) {
          note(name, 'OVERFLOW', report);
        }
        final extra = tester.takeException();
        if (extra != null) note(name, 'FAILED', extra.toString().split('\n').first);
        note(name, 'VISITED', '');
      }

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await settle();
      }

      const bar = ['phone-back', 'phone-export', 'phone-editor-more', 'phone-play', 'phone-record', 'phone-bpm', 'phone-key', 'phone-mixer'];

      // ── the editor ──
      await stop('01-arrange', editor, keys: [...bar, 'phone-section-chip-0', 'track-name-melody', 'solo-melody']);
      await stop('02-arrange-section-tools', () async {
        await editor();
        await tap('phone-section-chip-0');
      }, keys: bar);
      await stop('03-track-window', () async {
        await editor();
        await hold('track-name-melody');
      }, keys: ['phone-sheet', 'track-sheet-close'], also: () => whole('03-track-window', ['track-sheet-up', 'track-sheet-down']));
      await stop('04-mixer', () async {
        await editor();
        await barAction('mixer');
      }, keys: ['phone-mixer-close'], also: () => whole('04-mixer', ['mixer-solo-melody', 'mixer-solo-drums']));
      await stop('05-playback-settings', () async {
        await editor();
        await tap('phone-bpm');
      }, keys: ['playback-settings']);
      await stop('06-range-loop', () async {
        await editor();
        await tap('solo-melody');
        await tap('phone-bpm');
        await tester.ensureVisible(k('play-loop'));
        await settle();
        await tap('play-loop');
      }, keys: ['playback-settings']);
      await stop('07-key-window', () async {
        await editor();
        await tap('phone-key');
      });
      await stop('08-solo-notice', () async {
        await editor();
        await tap('solo-bass');
      }, keys: bar);
      await stop('09-save-failed', () async {
        await editor();
        await edit('melody');
        h.store.failing = true;
        await tester.runAsync(() async => tester.widget<DesktopCommands>(find.byType(DesktopCommands)).save());
        await settle();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
        await settle();
      }, keys: bar, also: () => whole('09-save-failed', ['phone-save-state']));
      h.store.failing = false;
      await stop('10-edit-drum-pads', () async {
        await editor();
        await edit('drums');
      }, keys: [...bar, 'phone-track-chip', 'phone-hum', 'phone-tool-more']);
      await stop('11-track-list', () async {
        await editor();
        await tap('phone-view-edit');
        await tap('phone-track-chip');
      });
      await stop('12-edit-melody-pads', () async {
        await editor();
        await edit('melody');
      }, keys: [...bar, 'phone-track-chip', 'phone-hum', 'phone-tool-more']);
      await stop('13-pads-more', () async {
        await editor();
        await edit('melody');
        await tap('phone-tool-more');
      }, keys: ['phone-more-menu']);
      await stop('14-hum-window', () async {
        await editor();
        await edit('melody');
        await tester.tap(k('phone-hum'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await rig.settleIo(tester);
        await picture('14-hum-window');
        await tester.tap(k('phone-sheet-close'));
        for (var i = 0; i < 30 && k('hum-window').evaluate().isNotEmpty; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }, shot: false);
      LoopPrefs.instance.editSurface.value = 'grid';
      await stop('15-edit-melody-grid', () async {
        await editor();
        await edit('melody');
      }, keys: [...bar, 'phone-track-chip', 'phone-tool-add', 'phone-tool-pick', 'phone-tool-erase', 'phone-tool-more']);
      await stop('16-grid-more', () async {
        await editor();
        await edit('melody');
        await tap('phone-tool-more');
      }, keys: ['phone-more-menu']);

      /// The grid with two notes picked: the row of the picked notes.
      Future<void> picked() async {
        await editor();
        await edit('melody');
        await tap('phone-tool-pick');
        final roll = tester.widget<PitchGridSurface>(find.byType(PitchGridSurface));
        final lane = tester.getRect(k('pitch-grid-lane'));
        final rows = [for (final r in roll.ladder.reversed) r.midi];
        for (final (step, midi) in const [(7.0, 72), (10.0, 71)]) {
          await tester.tapAt(
            Offset(lane.left + step * lane.width / roll.steps, lane.top + (rows.indexOf(midi) + .5) * roll.look!.rowHeight),
          );
          await settle();
        }
      }

      await stop('17-grid-picked', picked, keys: ['phone-selection-row', 'phone-sel-quantize', 'phone-sel-more', 'phone-sel-delete']);
      for (final (name, key) in const [
        ('18-quantize-window', 'phone-sel-quantize'),
        ('19-arpeggio-window', 'phone-sel-arp'),
        ('20-chord-window', 'phone-sel-chord'),
      ]) {
        await stop(name, () async {
          await picked();
          await tester.ensureVisible(k(key));
          await settle();
          await hold(key);
        }, keys: ['phone-sheet'], also: () => whole(name, ['quantize-window-apply', 'arp-window-apply', 'chord-window-apply']));
      }
      await stop('21-more-window', () async {
        await picked();
        await tap('phone-sel-more');
      }, keys: ['phone-sheet']);
      await stop('22-split-window', () async {
        await picked();
        await tap('phone-sel-more');
        await tester.ensureVisible(k('note-split'));
        await settle();
        await tap('note-split');
      }, keys: ['phone-sheet']);
      await stop('23-instrument-window', () async {
        await editor();
        await edit('melody');
        await tap('phone-tool-more');
        await tap('phone-more-instrument');
      }, keys: ['phone-sheet']);
      LoopPrefs.instance.editSurface.value = 'pads';
      await stop('24-sample-pad', () async {
        await editor();
        await edit('beatDec');
      }, keys: [...bar, 'phone-track-chip', 'phone-tool-more']);
      await stop('25-vocal-record', () async {
        await editor();
        await edit('vocal');
        await rig.settleIo(tester);
      }, keys: [...bar, 'phone-track-chip', 'phone-vocal-actions']);
      await stop('26-vocal-sound', () async {
        await editor();
        await edit('vocal');
        await rig.settleIo(tester);
        await tap('phone-vocal-view-sound');
      }, keys: bar);
      await stop('27-export-window', () async {
        await editor();
        await barAction('export');
      }, keys: ['phone-sheet']);
      await stop('29-top-bar-menu', () async {
        await editor();
        if (k('phone-editor-more').evaluate().isEmpty) return;
        await tap('phone-editor-more');
      });
      await stop('28-no-tracks', () async {
        await editor(
          song: Song(
            id: 'blank$opened',
            title: 'Untitled loop 5',
            sections: [
              Section(id: 'a', name: 'A', bars: 2, removedBaseTracks: {for (final t in kTracks) t.id}),
            ],
          ),
        );
      }, keys: [...bar, 'no-tracks-hum']);

      // ── the song list ──
      Future<void> list(int songs, {PhoneStore? store}) async {
        final s = store ?? h.store;
        s.library
          ..clear()
          ..addAll([
            for (var i = 0; i < songs; i++)
              _song('l$i')
                ..title = i.isEven ? 'Untitled loop ${i + 1}' : '여름밤의 드라이브 $i'
                ..updatedAt = DateTime(2026, 12, 4 - i, 9),
          ]);
        await show(const SongsScreen(), store: s);
      }

      const top = ['songs-new', 'songs-settings', 'songs-account', 'songs-announcements', 'songs-open-backup'];
      await stop('30-songs', () => list(7), keys: top);
      await stop('31-songs-empty-first-song', () => list(0), keys: top);
      await stop('32-songs-library-notice', () => list(3, store: _NoticeStore()), keys: top);
      await stop('33-songs-picking', () async {
        await list(7);
        await hold('song-card-l1');
      }, keys: ['songs-select-bar', 'songs-select-done']);
      await stop('34-new-song-window', () async {
        // (three songs: a free account's fifth song opens the paywall)
        await list(3);
        await tap('songs-new');
      }, keys: ['new-song-dialog', 'new-song-close']);
      await stop('35-settings', () async {
        await list(3);
        await tap('songs-settings');
      }, keys: ['phone-sheet']);
      await stop('36-account', () async {
        await list(3);
        await tap('songs-account');
      }, keys: ['phone-sheet']);
      await stop('37-paywall', () async {
        await list(3);
        showPaywallSheet(tester.element(find.byType(SongsScreen)), trigger: PaywallTrigger.export);
        await settle();
      }, keys: ['phone-sheet'], also: () {
        // (what is billed and the auto-renewal words are with the button;
        // the plans are in the part that scrolls)
        inView('37-paywall', 'phone-sheet', ['paywall-billed', 'paywall-disclosure', 'paywall-subscribe']);
        inView('37-paywall', 'phone-sheet-right', ['paywall-plan-$kProductYearly', 'paywall-plan-$kProductMonthly']);
      });
      await stop('38-announcements', () async {
        await list(3);
        await tap('songs-announcements');
      }, keys: ['policy-notice-tile']);
      await stop('39-policy-notice', () async {
        await list(3);
        await tap('songs-announcements');
        if (k('policy-notice-tile').evaluate().isEmpty) {
          await tester.scrollUntilVisible(k('policy-notice-tile'), 120, maxScrolls: 20);
        }
        await tap('policy-notice-tile');
      });
      await back();

      await tester.pumpWidget(const SizedBox());
      await tester.binding.setSurfaceSize(null);
    });
  }
}
