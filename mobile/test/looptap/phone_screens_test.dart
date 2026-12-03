// ui-020: review screenshots of the phone editor with real glyphs. Runs only
// when HUMTRACK_SCREENS_OUT names a folder (the way grid_usability_test's
// review screenshots do); otherwise it does nothing.
//
//   flutter test --no-pub test/looptap/phone_screens_test.dart \
//     --dart-define=HUMTRACK_SCREENS_OUT=C:/src/humming-v2/artifacts/phone/shots
//
// Malgun Gothic stands in for Inter (Korean and Latin in one file), so the
// widths are close to the app's, not equal.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/api/engine_api.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/audio/my_sound_kit.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/pad_sounds.dart';
import 'package:humming/looptap/music/vocal_fx_catalog.dart';
import 'package:humming/looptap/state/my_sound_library.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/music/vocal_midi.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/surfaces/pitch_grid_surface.dart';
import 'package:humming/models/models.dart' as eng;
import 'package:humming/looptap/state/cloud_auto_backup.dart';
import 'package:humming/looptap/state/cloud_backup.dart';
import 'package:humming/looptap/widgets/cloud_backup_actions.dart' show debugCloudApi;
import 'package:humming/looptap/widgets/sheets/account_sheet.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart' show ExportResult;
import 'package:humming/looptap/widgets/sheets/guitar_stroke_panel.dart';
import 'package:humming/looptap/widgets/sheets/phone_cloud_songs_sheet.dart';
import 'package:humming/services/iap_types.dart' show kProductYearly;
import 'package:humming/looptap/widgets/sheets/paywall_sheet.dart';
import 'package:humming/looptap/widgets/sheets/phone_export_sheet.dart';
import 'package:humming/looptap/widgets/sheets/phone_sheet.dart';
import 'package:humming/looptap/widgets/sheets/vocal_midi_sheet.dart';
import 'package:humming/services/free_export.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../support/fake_cloud.dart';
import '../support/phone_editor.dart';
import '../support/vocal_take.dart';

const _screensOut = String.fromEnvironment('HUMTRACK_SCREENS_OUT');
String get _screensDir =>
    _screensOut.isNotEmpty ? _screensOut : (Platform.environment['HUMTRACK_SCREENS_OUT'] ?? '');

PitchNote _n(int midi, int step, int dur) =>
    PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur);

/// The song list's store for the pictures: a Pro account (no quota window
/// in the way of "new song").
class _ShotStore extends PhoneStore {
  @override
  bool get proActive => true;
}

/// ui-025: a free account that is signed in, with a store to buy from.
class _FreeStore extends PhoneStore {
  bool signedIn = true;

  /// ui-026: on a yearly Pro plan.
  bool pro = false;
  @override
  bool get iapEnabled => true;
  @override
  bool get isSignedIn => signedIn;
  @override
  Map<String, String>? get user =>
      signedIn ? const {'name': 'Heo', 'email': 'heo@example.com', 'provider': 'Google'} : null;
  @override
  bool get proActive => pro;
  @override
  String? get proStatus => pro ? 'active' : null;
  @override
  String? get proProductId => pro ? kProductYearly : null;
  @override
  DateTime? get proRenewsAt => pro ? DateTime(2027, 12, 1) : null;
  @override
  Future<void> loadProducts() async {}
}

/// ui-025: the server's count of the account's one free export.
class _FreeServer implements FreeExportServer {
  bool left = true;
  @override
  Future<bool> offered() async => true;
  @override
  Future<bool> available() async => left;
  @override
  Future<void> record(String type) async => left = false;
}

/// A hum "converted" to a little melody.
class _ShotEngine extends EngineApi {
  _ShotEngine() : super(baseUrl: 'http://test.invalid');
  @override
  Future<eng.AnalyzeResponse> analyze(String path, eng.AnalyzeOptions options, {CancelToken? cancelToken}) async =>
      eng.AnalyzeResponse.fromJson({
        'waveform': <String, dynamic>{},
        'notes': <Map<String, dynamic>>[
          for (final (i, (pitch, len)) in const [(57, 4), (60, 2), (59, 2), (57, 8), (62, 4), (64, 4), (65, 6)].indexed)
            <String, dynamic>{
              'pitch': pitch,
              'pitch_original': pitch,
              'step': const [0, 4, 6, 8, 16, 20, 24][i],
              'dur_steps': len,
              'start': const [0, 4, 6, 8, 16, 20, 24][i] * .163,
              'duration': len * .163,
              'end': (const [0, 4, 6, 8, 16, 20, 24][i] + len) * .163,
              'confidence': .9,
            },
        ],
      });
}

/// "Convert to MIDI" that never answers (the window before a conversion).
class _ShotMidi extends VocalMidiService {
  @override
  Future<VocalMidiAnalysis> convert(
    VocalClip clip, {
    required int bpm,
    required int bars,
    required String keyRoot,
    required String scale,
    required double swing,
  }) => Completer<VocalMidiAnalysis>().future;
}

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
    Navigator.of(tester.element(phoneKey('playback-settings'))).pop();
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

    // ── ui-022 part 2 (PWO-03): the drums and the sample pad ──
    final library = MySoundLibrary.instance;
    library.debugUseFolder(Directory('${h.root.path}/looptap/mysounds'));
    PadSoundNames.forgetAll();
    MySoundKit.instance.debugReset();
    addTearDown(() {
      library.debugUseFolder(null);
      MySoundKit.instance.debugReset();
    });
    Int16List knock(double seconds) {
      final n = (seconds * 44100).round();
      return Int16List.fromList([
        for (var i = 0; i < n; i++)
          (math.sin(2 * math.pi * 180 * i / 44100) * math.exp(-i / (.15 * 44100)) * 24000).round(),
      ]);
    }

    /// The song with the drum track's rows [drums] and the sample pad's
    /// pads [pads] (null: as they are).
    Song beatSong(String id, {List<String>? drums, List<String>? pads, Map<String, String> padSounds = const {}}) {
      final base = song(id);
      for (final sec in base.sections) {
        if (drums != null) sec.tracks['drums']!.drumKinds = List.of(drums);
        if (pads != null) sec.tracks['beatDec']!.drumKinds = List.of(pads);
      }
      final a = base.sections.first;
      if (drums != null) {
        for (final (kind, steps) in [
          ('crash', [0]),
          ('ride', [8, 12, 24, 28]),
          ('midi_46', [14, 30]),
          ('midi_50', [27, 29]),
          ('rimshot', [6, 22]),
          ('cowbell', [3, 19]),
        ]) {
          if (!drums.contains(kind)) continue;
          for (final step in steps) {
            a.tracks['drums']!.drumNotes.add(DrumNote(kind: kind, step: step));
          }
        }
      }
      final padKinds = pads ?? a.fillKinds;
      for (var i = 0; i < padKinds.length && i < 6; i++) {
        for (var step = i; step < 32; step += 6 + i * 2) {
          a.tracks['beatDec']!.drumNotes.add(DrumNote(kind: padKinds[i], step: step));
        }
      }
      return Song(
        id: base.id,
        title: base.title,
        bpm: base.bpm,
        bars: base.bars,
        key: base.key,
        scale: base.scale,
        sections: base.sections,
        padSounds: Map.of(padSounds),
      );
    }

    Future<void> openTrack(
      Song s,
      String track, {
      Size size = kPhone,
      EdgeInsets insets = EdgeInsets.zero,
      String locale = 'ko',
    }) async {
      await open(s, size: size, insets: insets, locale: locale);
      await tap('phone-view-edit');
      await tap('phone-track-chip');
      await tap('phone-track-item-$track');
    }

    Future<void> closeWindow(String key) async {
      await tap(key);
      await tester.pump(const Duration(milliseconds: 300));
    }

    const seven = ['crash', 'ride', 'midi_46', 'hihat', 'midi_50', 'snare', 'kick'];
    const eight = ['crash', 'ride', 'midi_46', 'hihat', 'midi_50', 'rimshot', 'snare', 'kick'];

    // A. the drum pads: three sounds, five, eight
    await openTrack(beatSong('d1'), 'drums');
    await shot('PWO-03/01-drum-pads-three');
    await tap('phone-tool-more');
    await shot('PWO-03/02-drum-more');
    await closeMenu();
    // C. the sounds
    await tap('phone-drum-sounds');
    await shot('PWO-03/03-drum-sounds-window');
    await tap('phone-drum-sound-crash');
    await tap('phone-drum-sound-cowbell');
    await shot('PWO-03/04-drum-sounds-window-five');
    await closeWindow('phone-drum-sounds-close');
    await shot('PWO-03/05-drum-pads-five');
    await openTrack(beatSong('d2', drums: eight), 'drums');
    await shot('PWO-03/06-drum-pads-eight');
    // B. the drum grid
    await tap('phone-surface-grid');
    await shot('PWO-03/07-drum-grid-eight-rows');
    await openTrack(beatSong('d3', drums: seven), 'drums');
    await tap('phone-surface-grid');
    await shot('PWO-03/08-drum-grid-seven-rows');
    await tap('phone-drum-tool-erase');
    await shot('PWO-03/09-drum-grid-erase-tool');
    await openTrack(beatSong('d4'), 'drums');
    await tap('phone-surface-grid');
    await shot('PWO-03/10-drum-grid-three-rows');
    // (section B is four bars: the cells keep their width and the grid scrolls)
    await tap('phone-view-arrange');
    await tap('phone-section-chip-1');
    await tap('phone-view-edit');
    await shot('PWO-03/11-drum-grid-four-bars');

    // D. the sample pad
    final clap = library.add(name: '내 박수', pcm: knock(.3));
    final door = library.add(name: '문 두드리기', pcm: knock(.5));
    await openTrack(beatSong('p1'), 'beatDec');
    await shot('PWO-03/12-sample-pad');
    await tap('phone-tool-more');
    await shot('PWO-03/13-sample-pad-more');
    await closeMenu();
    // E. the pad sound window
    await tap('pad-sound-L-clap');
    await shot('PWO-03/14-pad-sound-window');
    await tap('pad-sound-mine');
    await shot('PWO-03/15-pad-sound-window-mine');
    await closeWindow('pad-sound-close');
    await tap('phone-my-sounds');
    await shot('PWO-03/16-my-sounds');
    await closeWindow('pad-sound-close');
    await tap('phone-surface-grid');
    await shot('PWO-03/17-sample-pad-grid');
    // pads with recorded sounds: one here, one whose file is not on this phone
    final lost = library.add(name: '컵 소리', pcm: knock(.2));
    library.remove(lost.id, keepFile: false);
    await openTrack(
      beatSong(
        'p2',
        pads: [mySoundKind(clap.id), mySoundKind(lost.id), 'clap', 'shaker', 'tambourine', 'cowbell', 'maracas', 'claves'],
        padSounds: {clap.id: '내 박수', lost.id: '컵 소리'},
      ),
      'beatDec',
    );
    await tester.pump(const Duration(seconds: 6)); // (the notice goes)
    await tester.pumpAndSettle();
    await shot('PWO-03/18-sample-pad-eight-my-sounds');
    library
      ..remove(clap.id, keepFile: false)
      ..remove(door.id, keepFile: false);
    await openTrack(beatSong('p3'), 'beatDec');
    await tap('pad-sound-R-claves');
    await tap('pad-sound-mine');
    await shot('PWO-03/19-pad-sound-window-mine-empty');
    await closeWindow('pad-sound-close');
    library.add(name: '내 박수', pcm: knock(.3));

    // the small phone, a notch and a home bar, English
    for (final (name, size, insets, locale) in const [
      ('20-667x375', kPhoneSmall, EdgeInsets.zero, 'ko'),
      ('21-notch', kPhone, kPhoneInsets, 'ko'),
      ('22-en-667x375', kPhoneSmall, EdgeInsets.zero, 'en'),
    ]) {
      await openTrack(beatSong('x-$name', drums: eight), 'drums', size: size, insets: insets, locale: locale);
      await shot('PWO-03/$name-drum-pads-eight');
      await tap('phone-drum-sounds');
      await shot('PWO-03/$name-drum-sounds-window');
      await closeWindow('phone-drum-sounds-close');
      await tap('phone-surface-grid');
      await shot('PWO-03/$name-drum-grid-eight-rows');
      await tap('phone-track-chip');
      await tap('phone-track-item-beatDec');
      await tap('phone-surface-pads');
      await shot('PWO-03/$name-sample-pad');
      await tap('pad-sound-L-clap');
      await shot('PWO-03/$name-pad-sound-window');
      await tap('pad-sound-mine');
      await shot('PWO-03/$name-pad-sound-window-mine');
      await closeWindow('pad-sound-close');
    }

    // ── ui-023 (PWO-04): the vocal track ──
    final rig = VocalTakeRig();
    await rig.setUp(h.root);
    addTearDown(rig.tearDown);

    /// The song with a vocal take in section A ([fx]: the effects on it).
    Song vocalSong(String id, {bool recorded = true, List<FxNode> fx = const []}) {
      final base = song(id);
      if (recorded) {
        final peaks = [
          for (var i = 0; i < 64; i++)
            (.18 + .5 * math.sin(i / 64 * math.pi * 6).abs() * (.6 + .4 * math.sin(i * 1.7).abs())).clamp(.05, 1.0),
        ];
        base.sections.first.tracks['vocal'] = TrackData(
          clip: peaks,
          vocalPath: 'shot_vocal.wav',
          vocalAligned: true,
          clips: [VocalClip(path: 'shot_vocal.wav', durSteps: 32, peaks: peaks, fx: [for (final f in fx) f.copy()])],
        );
      }
      return base;
    }

    Future<void> openVocal(
      Song s, {
      Size size = kPhone,
      EdgeInsets insets = EdgeInsets.zero,
      String locale = 'ko',
    }) async {
      await openTrack(s, 'vocal', size: size, insets: insets, locale: locale);
      await rig.settleIo(tester); // the headset route
    }

    Future<void> press(String key) async {
      await tester.tap(phoneKey(key));
      await tester.pump();
      await rig.settleIo(tester);
    }

    final warm = vocalEffectPresets.firstWhere((p) => p.id == 'warm').nodes();

    // the record side: earphones, nothing recorded
    rig.headset = 'wired';
    await openVocal(vocalSong('v1', recorded: false));
    await shot('PWO-04/01-record-empty-earphones');
    // the speaker, a take with a sound on it
    rig.headset = null;
    await openVocal(vocalSong('v2', fx: warm));
    await shot('PWO-04/02-record-recorded-speaker');
    await tap('phone-vocal-range-song');
    await shot('PWO-04/03-record-whole-song-empty');
    await tap('phone-vocal-range-section');
    // a take on the speaker: the count-in, then the beat in the box
    await press('vocal-rec');
    await shot('PWO-04/04-record-count-in');
    for (var i = 0; i < 6 && phoneKey('vocal-live').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 660));
      await rig.settleIo(tester);
    }
    await tester.pump(const Duration(milliseconds: 700));
    await shot('PWO-04/05-record-take-beat-on-screen');
    await press('vocal-rec');
    for (var i = 0; i < 150 && phoneKey('vocal-take').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    for (var i = 0; i < 7; i++) {
      await tester.pump(const Duration(seconds: 1)); // (the "add a track" note goes)
    }
    await tester.pumpAndSettle();
    // the device cannot say: the question
    rig.headsetFails = true;
    await openVocal(vocalSong('v3', recorded: false));
    await press('vocal-rec');
    await shot('PWO-04/06-listen-question');
    await press('vocal-ask-close');
    rig.headsetFails = false;

    // the sound side
    await openVocal(vocalSong('v4', fx: warm));
    await tap('phone-vocal-view-sound');
    await shot('PWO-04/07-sound');
    await tap('vocal-fx-add');
    await shot('PWO-04/08-sound-add-effect');
    await tap('vocal-fx-add-close');
    await openVocal(vocalSong('v5', recorded: false));
    await tap('phone-vocal-view-sound');
    await shot('PWO-04/09-sound-nothing-recorded');

    for (final (name, size, insets, locale) in const [
      ('10-667x375', kPhoneSmall, EdgeInsets.zero, 'ko'),
      ('11-notch', kPhone, kPhoneInsets, 'ko'),
      ('12-en-667x375', kPhoneSmall, EdgeInsets.zero, 'en'),
    ]) {
      await openVocal(vocalSong('vx-$name', fx: warm), size: size, insets: insets, locale: locale);
      await shot('PWO-04/$name-record');
      await tap('phone-vocal-view-sound');
      await shot('PWO-04/$name-sound');
      await tap('vocal-fx-add');
      await shot('PWO-04/$name-sound-add-effect');
      await tap('vocal-fx-add-close');
    }
    rig.headsetFails = true;
    await openVocal(vocalSong('vq', recorded: false), size: kPhoneSmall, locale: 'en');
    await press('vocal-rec');
    await shot('PWO-04/13-en-667x375-listen-question');
    await press('vocal-ask-close');
    rig.headsetFails = false;

    // ── ui-024 (PWO-05): the song list and what a new song opens ──
    final shop = _ShotStore();
    SongsScreen.debugDesktopOverride = false;
    addTearDown(() => SongsScreen.debugDesktopOverride = null);

    Future<void> openHome(
      Widget home, {
      PhoneStore? store,
      Size size = kPhone,
      EdgeInsets insets = EdgeInsets.zero,
      String locale = 'ko',
    }) async {
      EditScreen.debugForgetPhoneViews();
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        RepaintBoundary(
          key: capture,
          child: ChangeNotifierProvider<LoopStore>.value(
            value: store ?? shop,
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
              home: home,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    void fill(int count) {
      const titles = ['보컬 스케치', 'Untitled loop 6', '드럼 연습', '출근길 허밍', 'Untitled loop 3', '여름밤', 'Untitled loop 1'];
      const keys = ['F', 'E', 'A', 'G', 'D', 'C', 'A'];
      const bpms = [72, 84, 120, 98, 76, 110, 92];
      shop.library
        ..clear()
        ..addAll([
          for (var i = 0; i < count; i++)
            Song(
              id: 'lt${i + 1}',
              title: titles[i % titles.length],
              key: keys[i % keys.length],
              scale: i.isEven ? 'major' : 'minor',
              bpm: bpms[i % bpms.length],
              bars: const [8, 2, 4, 8, 2, 16, 2][i % 7],
            ),
        ]);
    }

    Song blankSong(String id) => Song(
      id: id,
      title: 'Untitled loop 8',
      sections: [
        Section(id: 'A', name: 'A', removedBaseTracks: {for (final t in kTracks) t.id}),
      ],
    );
    Song humSong(String id) => Song(
      id: id,
      title: 'Untitled loop 8',
      key: 'A',
      scale: 'minor',
      bpm: 92,
      sections: [
        Section(
          id: 'A',
          name: 'A',
          bars: 2,
          removedBaseTracks: {
            for (final t in kTracks)
              if (t.id != 'melody') t.id,
          },
        ),
      ],
    );

    Future<void> waitKey(String key) async {
      for (var i = 0; i < 150 && phoneKey(key).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    /// The hum start from "ready" to "listen", a picture of each step.
    Future<void> humSteps(String prefix, {Size size = kPhone, EdgeInsets insets = EdgeInsets.zero, String locale = 'ko', bool all = true}) async {
      await openHome(
        EditScreen(key: ValueKey('hum-$prefix'), song: humSong('h-$prefix'), humStart: true, humEngine: _ShotEngine()),
        size: size,
        insets: insets,
        locale: locale,
      );
      await rig.settleIo(tester);
      await shot('PWO-05/$prefix-hum-1-ready');
      await press('hum-start');
      if (all) await shot('PWO-05/$prefix-hum-2-count-in');
      for (var i = 0; i < 6 && phoneKey('hum-recording').evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 660));
        await rig.settleIo(tester);
      }
      await tester.pump(const Duration(milliseconds: 700));
      if (all) await shot('PWO-05/$prefix-hum-3-recording');
      await tester.tap(phoneKey('hum-done'));
      await tester.pump();
      await waitKey('hum-review');
      await tester.pump(const Duration(milliseconds: 300));
      await shot('PWO-05/$prefix-hum-4-listen');
    }

    // A. the list
    fill(7);
    await openHome(const SongsScreen());
    await shot('PWO-05/01-songs');
    await tester.tap(find.byType(PopupMenuButton<String>).first);
    await tester.pumpAndSettle();
    await shot('PWO-05/02-songs-card-menu');
    await tap('card-select');
    await tap('song-card-lt5');
    await shot('PWO-05/03-songs-picking');
    await tap('songs-select-done');
    // C. the three ways
    await tap('songs-new');
    await shot('PWO-05/04-new-song-window');
    await tap('new-song-close');
    fill(0);
    await openHome(const SongsScreen());
    await shot('PWO-05/05-songs-first-song');
    fill(20);
    await openHome(const SongsScreen());
    await shot('PWO-05/06-songs-twenty');
    // D. the empty editor
    await openHome(EditScreen(key: const ValueKey('blank-1'), song: blankSong('b1')));
    await shot('PWO-05/07-empty-editor');
    // E. start with a hum: the speaker, then a headset on the ready step
    rig.headset = null;
    await humSteps('08');
    rig.headset = 'wired';
    await openHome(EditScreen(key: const ValueKey('hum-ear'), song: humSong('h-ear'), humStart: true, humEngine: _ShotEngine()));
    await rig.settleIo(tester);
    await shot('PWO-05/09-hum-1-ready-earphones');
    rig.headset = null;
    // F. a MIDI file opened
    await openHome(
      EditScreen(key: const ValueKey('midi-1'), song: song('m1'), midiOpenedNote: 'my tune.mid을 열었어요 · 트랙 6개 · 6마디'),
    );
    await shot('PWO-05/10-midi-opened');

    for (final (name, size, insets, locale) in const [
      ('20-667x375', kPhoneSmall, EdgeInsets.zero, 'ko'),
      ('21-notch', kPhone, kPhoneInsets, 'ko'),
      ('22-en-667x375', kPhoneSmall, EdgeInsets.zero, 'en'),
    ]) {
      fill(7);
      await openHome(const SongsScreen(), size: size, insets: insets, locale: locale);
      await shot('PWO-05/$name-songs');
      await tap('songs-new');
      await shot('PWO-05/$name-new-song-window');
      await tap('new-song-close');
      await openHome(EditScreen(key: ValueKey('blank-$name'), song: blankSong('b-$name')), size: size, insets: insets, locale: locale);
      await shot('PWO-05/$name-empty-editor');
      await humSteps(name, size: size, insets: insets, locale: locale, all: name.startsWith('20'));
    }

    // ── ui-031 (WO-12): the song cards, desktop and phone ──
    final clock = DateTime(2026, 12, 3, 15, 0);
    SongsScreen.debugNow = () => clock;
    addTearDown(() => SongsScreen.debugNow = null);
    Section part(String id, List<String> tracks, {int bars = 2, int repeats = 1}) => Section(
      id: id,
      name: id,
      bars: bars,
      repeats: repeats,
      removedBaseTracks: {
        for (final t in kTracks)
          if (!tracks.contains(t.id)) t.id,
      },
    );
    Song melodyCard(String id, String title, String key, String scale, int bpm, List<(int, int, int)> tune, Duration ago, {String track = 'melody'}) {
      final a = part('A', ['melody', 'melodyDec', 'bass', 'drums', 'vocal'], bars: 8, repeats: 2);
      a.tracks[track] = TrackData(notes: [for (final (midi, step, dur) in tune) _n(midi, step, dur)]);
      return Song(id: id, title: title, key: key, scale: scale, bpm: bpm, sections: [a])..updatedAt = clock.subtract(ago);
    }

    final cards = <Song>[
      melodyCard('c0', '여름밤', 'C', 'major', 110, const [(72, 8, 24), (69, 32, 16), (72, 48, 44), (67, 92, 6), (65, 98, 8), (62, 106, 22)], const Duration(days: 1)),
      () {
        final a = part('A', ['drums']);
        a.tracks['drums'] = TrackData(
          drums: [
            for (var st = 0; st < 32; st += 2) DrumNote(kind: 'hihat', step: st),
            for (final st in [4, 12, 20, 28]) DrumNote(kind: 'snare', step: st),
            for (final st in [0, 7, 8, 13, 16, 19, 24, 30]) DrumNote(kind: 'kick', step: st),
          ],
        );
        return Song(id: 'c1', title: '드럼 연습', key: 'A', scale: 'minor', bpm: 120, sections: [a])
          ..updatedAt = clock.subtract(const Duration(days: 13));
      }(),
      () {
        final a = part('A', ['vocal'], bars: 8);
        a.tracks['vocal'] = TrackData(
          clip: [for (var i = 0; i < 64; i++) (.15 + .6 * math.sin(i / 64 * math.pi * 5).abs() * (.5 + .5 * math.sin(i * 1.3).abs())).clamp(.05, 1.0)],
        );
        return Song(id: 'c2', title: '보컬 스케치', key: 'F', scale: 'major', bpm: 72, sections: [a])
          ..updatedAt = clock.subtract(const Duration(minutes: 5));
      }(),
      Song(id: 'c3', title: 'Untitled loop 9', sections: [part('A', ['melody'])])..updatedAt = clock.subtract(const Duration(seconds: 20)),
      melodyCard('c4', '출근길 허밍', 'G', 'major', 98, const [(67, 0, 8), (71, 8, 8), (74, 16, 16), (72, 32, 8), (71, 40, 8), (69, 48, 16), (67, 64, 32), (64, 96, 16), (67, 112, 16)], const Duration(hours: 3)),
      melodyCard('c5', '베이스만 있는 곡', 'E', 'minor', 84, const [(40, 0, 16), (43, 16, 16), (45, 32, 16), (38, 48, 16), (40, 64, 32), (47, 96, 32)], const Duration(days: 3), track: 'bass'),
      melodyCard('c6', '아주 아주 아주 아주 아주 긴 제목의 곡 입니다', 'D', 'dorian', 76, const [(62, 0, 4), (65, 4, 4), (69, 8, 8), (67, 16, 16), (62, 32, 32), (60, 64, 64)], const Duration(days: 40)),
    ];
    shop.library
      ..clear()
      ..addAll(cards);
    SongsScreen.debugDesktopOverride = true;
    EditScreen.debugDesktopOverride = true;
    await openHome(const SongsScreen(), size: const Size(1264, 681));
    await shot('WO-12/01-desktop-1264');
    await openHome(const SongsScreen(), size: const Size(960, 600));
    await shot('WO-12/02-desktop-960');
    await openHome(const SongsScreen(), size: const Size(1264, 681), locale: 'en');
    await shot('WO-12/03-desktop-en');
    SongsScreen.debugDesktopOverride = false;
    EditScreen.debugDesktopOverride = false;
    await openHome(const SongsScreen());
    await shot('WO-12/04-phone-844');
    await tester.longPress(phoneKey('song-card-c0'));
    await tester.pumpAndSettle();
    await tap('song-card-c4');
    await shot('WO-12/05-phone-picking');
    await tap('songs-select-done');
    await openHome(const SongsScreen(), size: kPhoneSmall);
    await shot('WO-12/06-phone-667');
    await openHome(const SongsScreen(), insets: kPhoneInsets);
    await shot('WO-12/07-phone-notch');
    await openHome(const SongsScreen(), size: kPhoneSmall, locale: 'en');
    await shot('WO-12/08-phone-en-667');

    // ── ui-025 (PWO-06): export, subscription, settings, playback settings ──
    final free6 = _FreeStore();
    final server6 = _FreeServer();
    FreeExport.instance.debugReset();
    FreeExport.debugServer = server6;
    FreeExport.debugAccount = () => (enabled: true, userId: free6.signedIn ? 'shot' : null);
    final out6 = Directory('${h.root.path}/exports6')..createSync();
    Completer<void>? hold6;
    PhoneExportSheet.debugFolder = () async => out6;
    PhoneExportSheet.debugShare = (files, text, origin) async => ShareResultStatus.success;
    PhoneExportSheet.debugMaker = (request, job) async {
      job.step.value = 'audio';
      job.report(.42);
      await hold6?.future;
      File(request.target).writeAsBytesSync(Uint8List(2200000));
      return ExportResult(files: [File(request.target)]);
    };
    CloudAutoBackup.debugBuilt = true;
    PackageInfo.setMockInitialValues(
      appName: 'HumTrack',
      packageName: 'app.humtrack',
      version: '1.0.14',
      buildNumber: '48',
      buildSignature: '',
    );
    addTearDown(() {
      FreeExport.debugServer = null;
      FreeExport.debugAccount = null;
      FreeExport.instance.debugReset();
      PhoneExportSheet.debugFolder = null;
      PhoneExportSheet.debugShare = null;
      PhoneExportSheet.debugMaker = null;
      CloudAutoBackup.debugBuilt = null;
    });
    free6.library.add(song('s6'));
    // what the real font says of the windows' scrolling (name: left, right)
    final scroll6 = <String>[];
    double scrollOf(String side) =>
        tester
            .state<ScrollableState>(
              find.descendant(of: phoneKey('phone-sheet-$side').last, matching: find.byType(Scrollable)),
            )
            .position
            .maxScrollExtent;
    Future<void> shot6(String name, {bool whole = false}) async {
      final left = scrollOf('left'), right = scrollOf('right');
      scroll6.add('$name: left $left, right $right');
      if (whole) {
        expect(left, 0, reason: '$name: the left column scrolls');
        expect(right, 0, reason: '$name: the right column scrolls');
      }
      await shot('PWO-06/$name');
    }

    Future<void> io6() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 12)));
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    Future<void> closeTop() async {
      await tester.tap(phoneKey('phone-sheet-close').last);
      await tester.pumpAndSettle();
    }

    Future<void> editor6({Size size = kPhone, EdgeInsets insets = EdgeInsets.zero, String locale = 'ko'}) => openHome(
      EditScreen(key: ValueKey('shot6-${size.width}-${insets.left}-$locale'), song: song('s6')),
      store: free6,
      size: size,
      insets: insets,
      locale: locale,
    );
    Future<void> list6({Size size = kPhone, EdgeInsets insets = EdgeInsets.zero, String locale = 'ko'}) =>
        openHome(const SongsScreen(), store: free6, size: size, insets: insets, locale: locale);
    Future<void> paywall6(PaywallTrigger trigger) async {
      showPaywallSheet(tester.element(find.byType(SongsScreen)), trigger: trigger);
      await tester.pumpAndSettle();
    }

    // the export window: a free account's one free export, from start to end
    await editor6();
    await tap('phone-export');
    await shot6('01-export-free-once', whole: true);
    hold6 = Completer<void>();
    await tester.tap(phoneKey('export-go'));
    await tester.pump();
    await io6();
    await shot6('02-export-making', whole: true);
    hold6.complete();
    hold6 = null;
    await io6();
    await shot6('03-export-made', whole: true);
    await tap('export-format-midi');
    await shot6('04-export-free-used', whole: true);
    // its button now opens the subscription window
    await tap('export-go');
    await shot6('05-paywall-from-export', whole: true);
    await closeTop();
    await tap('export-format-stems');
    await shot6('06-export-stems', whole: true);
    await closeTop();
    // nobody signed in
    free6.signedIn = false;
    FreeExport.instance.debugReset();
    await editor6(size: kPhoneSmall);
    await tap('phone-export');
    await shot6('07-export-signed-out-667');
    await closeTop();
    await editor6(insets: kPhoneInsets, locale: 'en');
    await tap('phone-export');
    await shot6('08-export-notch-en');
    await closeTop();
    free6.signedIn = true;

    // the subscription window
    await list6();
    await paywall6(PaywallTrigger.upgrade);
    await shot6('09-paywall', whole: true);
    await tap('paywall-plan-humtrack_pro_monthly_v2');
    await shot6('10-paywall-monthly', whole: true);
    await closeTop();
    await paywall6(PaywallTrigger.songQuota);
    await shot6('11-paywall-song-limit', whole: true);
    await closeTop();
    await list6(insets: kPhoneInsets);
    await paywall6(PaywallTrigger.export);
    await shot6('12-paywall-notch', whole: true);
    await closeTop();
    await list6(size: kPhoneSmall);
    await paywall6(PaywallTrigger.export);
    await shot6('13-paywall-667');
    await closeTop();
    await list6(insets: kPhoneInsets, locale: 'en');
    await paywall6(PaywallTrigger.export);
    await shot6('14-paywall-notch-en');
    await closeTop();

    // settings
    await list6();
    await tap('songs-settings');
    await shot6('15-settings', whole: true);
    await tap('settings-legal');
    await shot6('16-settings-legal', whole: true);
    await tap('phone-sheet-back');
    await closeTop();
    await list6(insets: kPhoneInsets);
    await tap('songs-settings');
    await shot6('17-settings-notch', whole: true);
    await closeTop();
    await list6(size: kPhoneSmall);
    await tap('songs-settings');
    await shot6('18-settings-667');
    await closeTop();
    await list6(insets: kPhoneInsets, locale: 'en');
    await tap('songs-settings');
    await shot6('19-settings-notch-en');
    await closeTop();

    // the playback settings under the BPM chip
    await editor6();
    await tap('phone-bpm');
    await shot('PWO-06/20-playback');
    Navigator.of(tester.element(phoneKey('playback-settings'))).pop();
    await tester.pumpAndSettle();
    await editor6(size: kPhoneSmall, insets: kPhoneInsets, locale: 'en');
    await tap('phone-bpm');
    await shot('PWO-06/21-playback-667-en');
    Navigator.of(tester.element(phoneKey('playback-settings'))).pop();
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => File('$_screensDir/PWO-06/scroll.txt').writeAsString('${scroll6.join('\n')}\n'),
    );

    // ── ui-026 (PWO-07): the account window, the cloud's songs, the marks ──
    final auto7 = CloudAutoBackup.instance;
    final cloud7 = FakeCloud();
    final api7 = fakeCloudApi(cloud7);
    AccountHost.cloudCount = () async => 4;
    debugCloudApi = () => api7;
    LoopPrefs.instance.cloudAutoAsked = true;
    addTearDown(() {
      AccountHost.reset();
      debugCloudApi = null;
      auto7.debugReset();
      LoopPrefs.instance.cloudAutoBackup.value = false;
      LoopPrefs.instance.cloudWifiOnly.value = true;
      LoopPrefs.instance.cloudAutoAsked = false;
    });
    Future<void> wait7(bool Function() done) async {
      final clock = Stopwatch()..start();
      while (!done() && clock.elapsed < const Duration(seconds: 20)) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 20));
      }
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> account7() async {
      showAccountSheet(tester.element(find.byType(SongsScreen)));
      await tester.pumpAndSettle();
    }

    // the songs: two that are here and in the cloud, two only in the cloud
    Song named(String id, String title) => song(id)..title = title;
    final here7 = [named('c1', '여름밤'), named('c2', '드럼 연습')];
    free6.library
      ..clear()
      ..addAll(here7);
    await tester.runAsync(() async {
      for (final one in [...here7, named('c3', '출근길 허밍'), named('c4', '보컬 스케치')]) {
        await backupSong(api7, one, includeAudio: false);
      }
      await CloudLinks.put(api7.owner, 'c3', null);
      await CloudLinks.put(api7.owner, 'c4', null);
    });

    // the account window: Pro with the backup on, Pro with it off, free, signed out
    free6.pro = true;
    auto7.debugShow(states: {'c1': CloudAutoState.done, 'c2': CloudAutoState.done});
    LoopPrefs.instance.cloudAutoBackup.value = true;
    await list6();
    await account7();
    await shot6('../PWO-07/01-account-pro', whole: true);
    await closeTop();
    LoopPrefs.instance.cloudAutoBackup.value = false;
    await list6(insets: kPhoneInsets);
    await account7();
    await shot6('../PWO-07/02-account-backup-off-notch', whole: true);
    // turning it on the first time
    LoopPrefs.instance.cloudAutoAsked = false;
    await tap('account-cloud');
    await shot('PWO-07/03-backup-ask');
    await tap('cloud-auto-no');
    LoopPrefs.instance.cloudAutoAsked = true;
    await closeTop();
    free6.pro = false;
    auto7.debugShow(offered: false, teaser: true);
    await list6();
    await account7();
    await shot6('../PWO-07/04-account-free', whole: true);
    await closeTop();
    free6.signedIn = false;
    await list6();
    await account7();
    await shot6('../PWO-07/05-account-signed-out', whole: true);
    await closeTop();
    free6.signedIn = true;
    free6.pro = true;
    auto7.debugShow(states: {'c1': CloudAutoState.failed, 'c2': CloudAutoState.waitingWifi});
    LoopPrefs.instance.cloudAutoBackup.value = true;
    await list6(size: kPhoneSmall);
    await account7();
    await shot6('../PWO-07/06-account-667');
    await closeTop();
    await list6(insets: kPhoneInsets, locale: 'en');
    await account7();
    await shot6('../PWO-07/07-account-notch-en');
    await closeTop();

    // "get songs from the cloud"
    Future<void> cloud7Songs() async {
      showPhoneCloudSongs(tester.element(find.byType(SongsScreen)), api: api7);
      await wait7(() => phoneKey('cloud-copy-c4').evaluate().isNotEmpty);
    }

    await list6();
    await cloud7Songs();
    await shot('PWO-07/08-cloud-songs');
    await tester.tap(phoneKey('cloud-here-c1'));
    await tester.pumpAndSettle();
    await shot('PWO-07/09-cloud-songs-again');
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    await closeTop();
    await list6(size: kPhoneSmall, insets: kPhoneInsets, locale: 'en');
    await cloud7Songs();
    await shot('PWO-07/10-cloud-songs-667-en');
    await closeTop();

    // the marks on the cards, and the question when a song with a cloud
    // copy is deleted
    free6.library.add(named('c5', '올리지 않는 곡'));
    auto7.debugShow(
      states: {'c1': CloudAutoState.done, 'c2': CloudAutoState.waitingWifi, 'c5': CloudAutoState.notKept},
    );
    await list6();
    await shot('PWO-07/11-card-marks');
    await tester.tap(
      find.descendant(
        of: find.ancestor(of: phoneKey('song-card-c5'), matching: find.byType(Stack)).first,
        matching: find.byTooltip('더 보기'),
      ),
    );
    await tester.pumpAndSettle();
    await shot('PWO-07/12-card-menu-upload');
    await tester.tapAt(const Offset(6, 6));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.ancestor(of: phoneKey('song-card-c1'), matching: find.byType(Stack)).first,
        matching: find.byTooltip('더 보기'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제').last);
    await tester.pump();
    await wait7(() => find.byType(AlertDialog).evaluate().isNotEmpty);
    await shot('PWO-07/13-delete-ask');
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    await wait7(() => !CloudLinks.busy);

    // ── ui-030 (PWO-10): the small windows ──
    SongsScreen.debugDesktopOverride = false;
    EditScreen.debugDesktopOverride = false;
    rig.headset = null;
    rig.headsetFails = false;
    Future<void> gone10(String key) async {
      for (var i = 0; i < 60 && phoneKey(key).evaluate().isNotEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    /// The editor on [track]'s pads with its hum window open.
    Future<void> hum10(
      String id,
      String track, {
      Size size = kPhone,
      EdgeInsets insets = EdgeInsets.zero,
      String locale = 'ko',
    }) async {
      LoopPrefs.instance.editSurface.value = 'pads';
      await openHome(
        EditScreen(key: ValueKey('shot10-$id'), song: song('p10-$id'), humEngine: _ShotEngine()),
        size: size,
        insets: insets,
        locale: locale,
      );
      await tap('phone-view-edit');
      await tap('phone-track-chip');
      await tap('phone-track-item-$track');
      await tester.tap(phoneKey('phone-hum'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await rig.settleIo(tester);
    }

    Future<void> closeHum10() async {
      await tester.tap(phoneKey('phone-sheet-close'));
      await gone10('hum-window');
    }

    Future<void> closeSettings10() async {
      Navigator.of(tester.element(phoneKey('playback-settings'))).pop();
      await tester.pumpAndSettle();
    }

    Future<void> hold10(String key) async {
      await tester.longPress(phoneKey(key));
      await tester.pumpAndSettle();
    }

    Future<void> show10(String key) async {
      await tester.ensureVisible(phoneKey(key));
      await tester.pumpAndSettle();
      await tap(key);
    }

    // the hum window: ready, the count-in, the take (through the speaker
    // the border shows the beat), with earphones, a drum track
    await hum10('hum', 'melody');
    await shot('PWO-10/01-hum-ready');
    await press('hum-start');
    await shot('PWO-10/02-hum-count-in');
    for (var i = 0; i < 6 && phoneKey('hum-recording').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 660));
      await rig.settleIo(tester);
    }
    await tester.pump(const Duration(milliseconds: 700));
    await shot('PWO-10/03-hum-recording-speaker');
    await closeHum10();
    rig.headset = 'wired';
    await hum10('hum-ear', 'melody');
    await shot('PWO-10/04-hum-ready-earphones');
    await closeHum10();
    rig.headset = null;
    await hum10('beatbox', 'drums');
    await shot('PWO-10/05-beatbox-ready');
    await closeHum10();
    await hum10('hum-small', 'melody', size: kPhoneSmall, insets: kPhoneInsets, locale: 'en');
    await shot('PWO-10/06-hum-ready-667-en');
    await closeHum10();

    // the range loop: a page of the playback settings
    await melodyGrid('p10-loop');
    await tap('phone-bpm');
    await tap('play-loop');
    await tap('loop-range');
    await tap('loop-end-less');
    await shot('PWO-10/07-range-loop');
    await closeSettings10();
    await tap('phone-view-arrange');
    await tap('solo-melody');
    await tap('phone-bpm');
    await tap('play-loop');
    await shot('PWO-10/08-range-loop-solo');
    await tap('loop-clear-solo');
    await tap('loop-whole');
    await closeSettings10();

    // the windows of the picked notes
    await melodyGrid('p10-notes');
    await tap('phone-tool-pick');
    await tapAt(7, 72);
    await tapAt(10, 71);
    await hold10('phone-sel-quantize');
    await shot('PWO-10/09-quantize');
    await closeTop();
    await hold10('phone-sel-arp');
    await shot('PWO-10/10-arpeggio');
    await closeTop();
    await hold10('phone-sel-chord');
    await shot('PWO-10/11-chord-kind');
    await closeTop();
    await tap('phone-sel-more');
    await shot('PWO-10/12-more');
    await show10('note-split');
    await shot('PWO-10/13-split');
    await closeTop();
    await show10('note-humanize-settings');
    await shot('PWO-10/14-humanize');
    await closeTop();
    await closeTop();
    // the instrument window, "convert to MIDI"
    await tap('phone-tool-more');
    await tap('phone-more-instrument');
    await shot('PWO-10/15-instrument');
    await closeTop();
    unawaited(
      showPhoneSheet<void>(
        tester.element(find.byType(EditScreen)),
        builder:
            (_) => VocalMidiSheet(
              clip: VocalClip(path: 'shot.wav'),
              bpm: 92,
              bars: 2,
              keyRoot: 'A',
              scale: 'minor',
              swing: 0,
              service: _ShotMidi(),
            ),
      ),
    );
    await tester.pumpAndSettle();
    await shot('PWO-10/16-midi');
    await closeTop();

    // a small phone in English
    await melodyGrid('p10-small', size: kPhoneSmall, insets: kPhoneInsets, locale: 'en');
    await tap('phone-tool-pick');
    await tapAt(7, 72);
    await tapAt(10, 71);
    await hold10('phone-sel-quantize');
    await shot('PWO-10/17-quantize-667-en');
    await closeTop();
    await hold10('phone-sel-arp');
    await shot('PWO-10/18-arpeggio-667-en');
    await closeTop();
    await tap('phone-sel-more');
    await shot('PWO-10/19-more-667-en');
    await closeTop();
    await tap('phone-tool-more');
    await tap('phone-more-instrument');
    await shot('PWO-10/20-instrument-667-en');
    await closeTop();
    await tap('phone-bpm');
    await tap('play-loop');
    await shot('PWO-10/21-range-loop-667-en');
    await closeSettings10();

    // ── ui-027 (PWO-08): the names ──
    // a chromatic song: the key chip, the key window, the solo notice of a
    // very soft track, the song's card
    final chromatic = Song.fromJson({...song('p08').toJson(), 'key': 'C', 'scale': 'chromatic'});
    final bass8 = chromatic.sections.first.tracks['bass']!.pitchNotes;
    for (var i = 0; i < bass8.length; i++) {
      bass8[i] = bass8[i].copyWith(velocity: 4 + i);
    }
    await open(chromatic);
    await shot('PWO-08/01-key-chip-chromatic');
    await tap('phone-key');
    await shot('PWO-08/02-key-window');
    Navigator.of(tester.element(find.text('크로매틱').last)).pop();
    await tester.pumpAndSettle();
    await tap('solo-bass');
    await shot('PWO-08/03-solo-notice');
    await tap('solo-bass');
    h.store.library
      ..clear()
      ..add(chromatic);
    await openHome(const SongsScreen(), store: h.store);
    await shot('PWO-08/04-song-card');
    // a note that only sounds sometimes keeps its mark (nothing is asked)
    final sometimes = song('p08-chance');
    final melody8 = sometimes.sections.first.tracks['melody']!.pitchNotes;
    melody8[0] = melody8[0].copyWith(chance: .5);
    melody8[3] = melody8[3].copyWith(chance: .3);
    LoopPrefs.instance.editSurface.value = 'grid';
    await open(sometimes);
    await tap('phone-view-edit');
    await tap('phone-track-chip');
    await tap('phone-track-item-melody');
    await shot('PWO-08/05-chance-marks');
    // the windows: "음 길이", "전위", "강약"
    await tap('phone-tool-pick');
    await tapAt(7, 72);
    await tapAt(10, 71);
    await hold10('phone-sel-arp');
    await shot('PWO-08/06-arpeggio-note-length');
    await closeTop();
    await hold10('phone-sel-chord');
    await shot('PWO-08/07-chord-inversion');
    await closeTop();
    unawaited(showGuitarStrokePanel(tester.element(find.byType(EditScreen)), canApply: true, canRevert: false));
    await tester.pumpAndSettle();
    await shot('PWO-08/08-guitar-stroke');
    Navigator.of(tester.element(find.byType(BottomSheet))).pop();
    await tester.pumpAndSettle();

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
