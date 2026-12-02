// ui-020: review screenshots of the phone editor with real glyphs. Runs only
// when HUMTRACK_SCREENS_OUT names a folder (the way grid_usability_test's
// review screenshots do); otherwise it does nothing.
//
//   flutter test --no-pub test/looptap/phone_screens_test.dart \
//     --dart-define=HUMTRACK_SCREENS_OUT=C:/src/humming-v2/artifacts/phone/shots
//
// Malgun Gothic stands in for Inter (Korean and Latin in one file), so the
// widths are close to the app's, not equal.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:provider/provider.dart';

import '../support/phone_editor.dart';

const _screensOut = String.fromEnvironment('HUMTRACK_SCREENS_OUT');
String get _screensDir =>
    _screensOut.isNotEmpty ? _screensOut : (Platform.environment['HUMTRACK_SCREENS_OUT'] ?? '');

PitchNote _n(int midi, int step, int dur) =>
    PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur);

void main() {
  final h = PhoneEditorHarness();
  setUp(h.setUp);
  tearDown(h.tearDown);

  testWidgets('phone editor screenshots for review (HUMTRACK_SCREENS_OUT only)', (tester) async {
    if (_screensDir.isEmpty) return;
    // (the real async gaps of the captures let the audio plugin's missing
    // event channel report itself: nothing to do with the pictures)
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      final text = d.toString();
      // (and the windows there were, which PWO-10 D gives a new frame: a
      // picture of one that does not fit is what the review wants)
      if (!d.exceptionAsString().contains('MissingPluginException') && !text.contains('overflowed')) onError?.call(d);
    };
    addTearDown(() => FlutterError.onError = onError);
    await tester.runAsync(_loadScreenshotFonts);
    final capture = GlobalKey();

    Song song(String id, {String locale = 'ko'}) {
      final a = Section(id: 'a', name: 'A', bars: 2);
      final b = Section(id: 'b', name: 'B', bars: 4);
      a.tracks['melody']!.pitchNotes.addAll([
        _n(69, 0, 6), _n(72, 6, 3), _n(71, 9, 3), _n(69, 12, 12), _n(72, 24, 6), _n(74, 30, 2),
      ]);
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
      return Song(
        id: id,
        title: 'Untitled loop 4',
        bpm: 92,
        bars: 2,
        key: 'A',
        scale: 'minor',
        sections: [a, b],
      );
    }

    Future<void> open(Song s, {Size size = kPhone, EdgeInsets insets = EdgeInsets.zero, String locale = 'ko'}) async {
      EditScreen.debugForgetPhoneViews();
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        RepaintBoundary(
          key: capture,
          child: ChangeNotifierProvider<LoopStore>.value(
            value: h.store,
            child: MaterialApp(
              theme: loopTapTheme(),
              debugShowCheckedModeBanner: false,
              locale: Locale(locale),
              localizationsDelegates: L10n.localizationsDelegates,
              supportedLocales: L10n.supportedLocales,
              builder:
                  (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(padding: insets, viewPadding: insets),
                    child: child!,
                  ),
              home: EditScreen(key: ValueKey('shot-${s.id}'), song: s),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> shot(String name) async {
      final boundary = capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('$_screensDir/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(png!.buffer.asUint8List());
        image.dispose();
      });
    }

    Future<void> tap(String key) async {
      await tester.tap(phoneKey(key));
      await tester.pumpAndSettle();
    }

    // 01 arrange view (a song with something in it opens there)
    h.store.library.add(song('s1'));
    await open(song('s1'));
    await shot('01-arrange');
    // 02 the section tools
    await tap('phone-section-chip-0');
    await shot('02-arrange-section-tools');
    await tap('phone-section-chip-0');
    // 03 the track window
    await tester.longPress(phoneKey('track-name-melody'));
    await tester.pumpAndSettle();
    await shot('03-track-window');
    await tap('track-sheet-close');
    // 04 the mixer
    await tap('phone-mixer');
    await shot('04-mixer');
    await tap('phone-mixer-close');
    // 05 edit view: drums pads
    await tap('phone-view-edit');
    await shot('05-edit-drums-pads');
    // 06 the track list
    await tap('phone-track-chip');
    await shot('06-track-list');
    await tap('phone-track-item-melody');
    // 07 edit view: melody pads, 08 melody grid
    await shot('07-edit-melody-pads');
    await tap('phone-surface-grid');
    await shot('08-edit-melody-grid');
    // 09 the playback settings from the BPM chip
    await tap('phone-bpm');
    await shot('09-playback-settings');
    Navigator.of(tester.element(find.text('재생 설정'))).pop();
    await tester.pumpAndSettle();
    // 10 the small phone, 11 the large phone, 12 a notch and a home bar
    await open(song('s2'), size: kPhoneSmall);
    await tap('phone-view-edit');
    await shot('10-667x375-edit');
    await tap('phone-view-arrange');
    await tap('phone-section-chip-0');
    await shot('10-667x375-arrange-tools');
    await open(song('s3'), size: kPhoneLarge);
    await shot('11-932x430-arrange');
    await open(song('s4'), insets: kPhoneInsets);
    await tap('phone-section-chip-0');
    await shot('12-notch-arrange-tools');
    await tap('phone-view-edit');
    await shot('12-notch-edit');
    // 13 English
    await open(song('s5'), locale: 'en');
    await tap('phone-section-chip-0');
    await shot('13-en-arrange-tools');
    await tap('phone-view-edit');
    await shot('13-en-edit');
    await open(song('s6'), locale: 'en', size: kPhoneSmall);
    await tap('phone-view-edit');
    await shot('13-en-667x375-edit');

    // ── ui-021 (PWO-02): the note entry ──
    PitchGridSurface roll() => tester.widget<PitchGridSurface>(find.byType(PitchGridSurface));
    Offset at(double step, int midi) {
      final lane = tester.getRect(phoneKey('pitch-grid-lane'));
      final highToLow = [for (final r in roll().ladder.reversed) r.midi];
      return Offset(
        lane.left + step * lane.width / roll().steps,
        lane.top + (highToLow.indexOf(midi) + .5) * roll().look!.rowHeight,
      );
    }

    Future<void> tapAt(double step, int midi) async {
      await tester.tapAt(at(step, midi));
      await tester.pumpAndSettle();
    }

    Future<void> melodyGrid(String id, {Size size = kPhone, EdgeInsets insets = EdgeInsets.zero, String locale = 'ko'}) async {
      LoopPrefs.instance.editSurface.value = 'grid';
      await open(song(id), size: size, insets: insets, locale: locale);
      await tap('phone-view-edit');
      await tap('phone-track-chip');
      await tap('phone-track-item-melody');
    }

    Future<void> closeMenu() async {
      Navigator.of(tester.element(phoneKey('phone-more-menu'))).pop();
      await tester.pumpAndSettle();
    }

    // the pads and their "more"
    LoopPrefs.instance.editSurface.value = 'pads';
    await open(song('n1'));
    await tap('phone-view-edit');
    await tap('phone-track-chip');
    await tap('phone-track-item-melody');
    await shot('PWO-02/01-pads');
    await tap('phone-pad-mode-chord');
    await tap('phone-tool-more');
    await shot('PWO-02/02-pads-more');
    await closeMenu();
    await tap('phone-track-chip');
    await tap('phone-track-item-bass');
    await shot('PWO-02/03-pads-bass');
    // the grid: the add tool
    await melodyGrid('n2');
    await shot('PWO-02/04-grid-add');
    // two notes picked: the row
    await tap('phone-tool-pick');
    await tapAt(7, 72);
    await tapAt(10, 71);
    await shot('PWO-02/05-grid-picked-row');
    // the row's "more"
    await tap('phone-sel-more');
    await shot('PWO-02/06-row-more');
    Navigator.of(tester.element(phoneKey('phone-more-sheet'))).pop();
    await tester.pumpAndSettle();
    // the windows of the row (the ones there were)
    await tester.longPress(phoneKey('phone-sel-quantize'));
    await tester.pumpAndSettle();
    await shot('PWO-02/07-window-quantize');
    Navigator.of(tester.element(find.text('박자 맞추기').last)).pop();
    await tester.pumpAndSettle();
    await tester.longPress(phoneKey('phone-sel-arp'));
    await tester.pumpAndSettle();
    await shot('PWO-02/08-window-arpeggio');
    Navigator.of(tester.element(find.text('아르페지오').last)).pop();
    await tester.pumpAndSettle();
    // a chord put in
    await tap('phone-tool-add');
    await tap('phone-add-chord');
    await tapAt(20.5, 69);
    await shot('PWO-02/09-grid-chord');
    await tester.longPress(phoneKey('phone-add-chord'));
    await tester.pumpAndSettle();
    await shot('PWO-02/10-window-chord-kind');
    Navigator.of(tester.element(find.text('코드 종류').last)).pop();
    await tester.pumpAndSettle();
    // the grid's "more", then every row with the piano keys
    await tapAt(28.5, 76); // (lets the chord go)
    await tap('phone-tool-more');
    await shot('PWO-02/11-grid-more');
    await tap('phone-more-in-key');
    await closeMenu();
    await shot('PWO-02/12-grid-every-row');
    await tap('phone-tool-erase');
    await shot('PWO-02/13-grid-erase-tool');
    LoopPrefs.instance.gridInKeyOnly.value = true;
    // the small phone, a notch and a home bar, English
    for (final (name, size, insets, locale) in const [
      ('14-667x375', kPhoneSmall, EdgeInsets.zero, 'ko'),
      ('15-notch', kPhone, kPhoneInsets, 'ko'),
      ('16-en-667x375', kPhoneSmall, EdgeInsets.zero, 'en'),
    ]) {
      await melodyGrid('n-$name', size: size, insets: insets, locale: locale);
      await shot('PWO-02/$name-grid');
      await tapAt(7, 72);
      await shot('PWO-02/$name-grid-picked');
      await tap('phone-surface-pads');
      await shot('PWO-02/$name-pads');
    }
    LoopPrefs.instance.editSurface.value = 'pads';
    await tester.pumpWidget(const SizedBox());
    await tester.binding.setSurfaceSize(null);
  });
}

/// Real glyphs for the review screenshots only (Malgun Gothic covers Korean
/// and Latin; the icon fonts from the SDK and pub caches).
Future<void> _loadScreenshotFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    var any = false;
    for (final p in paths) {
      final f = File(p);
      if (f.existsSync()) {
        final bytes = await f.readAsBytes();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
        any = true;
      }
    }
    if (any) await loader.load();
  }

  const malgun = ['C:/Windows/Fonts/malgun.ttf', 'C:/Windows/Fonts/malgunbd.ttf'];
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? 'C:/src/flutter';
  for (final family in [
    'Roboto',
    'Inter',
    'JetBrainsMono',
    'FlutterTest',
    'Ahem',
    'monospace',
    'sans-serif',
    for (final family in ['Inter', 'JetBrainsMono'])
      for (final w in [
        'regular',
        'italic',
        for (final x in [100, 200, 300, 400, 500, 600, 700, 800, 900]) ...['$x', '${x}italic'],
      ])
        '${family}_$w',
  ]) {
    await load(family, malgun);
  }
  final pub = '${Platform.environment['LOCALAPPDATA']}/Pub/Cache/hosted/pub.dev';
  final symbols =
      Directory(pub).existsSync()
          ? [
            for (final d in Directory(pub).listSync())
              if (d.path.contains('material_symbols_icons-'))
                '${d.path}/lib/fonts/MaterialSymbolsOutlined.ttf',
          ]
          : <String>[];
  await load('packages/material_symbols_icons/MaterialSymbolsOutlined', symbols);
  await load('MaterialSymbolsOutlined', symbols);
  await load('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}
