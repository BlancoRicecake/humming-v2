// ui-010 A (docs/specs/ui/ui-010-track-kinds-and-surfaces.md): a song made
// before the track kinds were tidied (Melody Fill, Beat Fill, an Audio lane,
// a Guitar IN lane) opens as it is: the same notes, read as Melody 2, Sample
// Pad, Vocal 2 and Instrument. On desktop every kind has its own icon (the
// instrument recording in violet); the phone keeps the stored type's.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/music/track_names.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/atoms.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/looptap/widgets/track_kind_cards.dart';
import 'package:provider/provider.dart';

import '../support/offline_fonts.dart';
import '../support/desktop_view.dart';

class _Store extends LoopStore {
  Song? saved;
  @override
  Future<void> upsert(Song song) async => saved = song;
  @override
  bool get loaded => true;
}

void main() {
  late Directory root;

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_track_kinds_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    LoopPrefs.instance.metro.value = false;
    LoopPrefs.instance.resetGridLayout();
  });
  tearDown(() async {
    LoopPrefs.instance.resetGridLayout();
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  PitchNote note(int midi, int step) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: 2, velocity: 90);

  /// A song as an older build saved it: every base track holds something, and
  /// there is an Audio lane and a Guitar IN lane (stored as an audio extra).
  Song oldSong() {
    final sec = Section(
        id: 'A',
        name: 'A',
        bars: 2,
        extras: [const TrackRef('audio_x1', 'audio'), TrackRef('${kGuitarInputTrack.id}_x2', 'audio')],
      )
      ..tracks['melody'] = TrackData(notes: [note(60, 0), note(64, 8)])
      ..tracks['melodyDec'] = TrackData(notes: [note(72, 4)])
      ..tracks['bass'] = TrackData(notes: [note(36, 0)])
      ..tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0, velocity: 100), DrumNote(kind: 'hihat', step: 2, velocity: 70)])
      ..tracks['beatDec'] = TrackData(drums: [DrumNote(kind: 'clap', step: 4, velocity: 80), DrumNote(kind: 'shaker', step: 6, velocity: 60)]);
    final song = Song(id: 'old', title: 'Old', bpm: 100, bars: 2, key: 'C', scale: 'major', sections: [sec]);
    // through the file format, the way a saved song comes back
    return Song.fromJson(jsonDecode(jsonEncode(song.toJson())) as Map<String, dynamic>);
  }

  Future<_Store> open(WidgetTester tester, Song song, {bool desktop = true, String locale = 'en'}) async {
    EditScreen.debugDesktopOverride = desktop;
    tester.view.physicalSize = desktop ? const Size(1280, 720) : const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) onError?.call(d);
    };
    addTearDown(() => FlutterError.onError = onError);
    final store = _Store();
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: EditScreen(song: song),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  Arrangement lanes(WidgetTester tester) => tester.widget<Arrangement>(find.byType(Arrangement));

  test('the old kinds survive the file format untouched', () {
    final song = oldSong();
    final sec = song.sections.single;
    expect([for (final m in sec.trackMetas) m.id], ['melody', 'melodyDec', 'bass', 'drums', 'beatDec', 'vocal', 'audio_x1', 'guitarInput_x2']);
    expect(sec.tracks['melodyDec']!.pitchNotes.single.midi, 72);
    expect([for (final n in sec.tracks['beatDec']!.drumNotes) n.kind], ['clap', 'shaker']);
    expect([for (final e in sec.extras) e.type], ['audio', 'audio']);
    // and the names they read as
    final kinds = [for (final m in sec.trackMetas) trackNameKind(m)];
    expect(kinds, [
      TrackNameKind.melody,
      TrackNameKind.melody,
      TrackNameKind.bass,
      TrackNameKind.drums,
      TrackNameKind.samplePad,
      TrackNameKind.vocal,
      TrackNameKind.vocal,
      TrackNameKind.instrument,
    ]);
  });

  for (final locale in const ['ko', 'en']) {
    testWidgets('$locale desktop: an old song opens with every track, named by kind, one icon a kind', (tester) async {
      await open(tester, oldSong(), locale: locale);
      final tracks = lanes(tester).tracks;
      expect(tracks, hasLength(8));
      final names = lanes(tester).tools!.names;
      expect(
        [for (final m in tracks) names[m.id]],
        locale == 'ko'
            ? ['멜로디', '멜로디 2', '베이스', '드럼', '샘플 패드', '보컬', '보컬 2', '악기 녹음']
            : ['Melody', 'Melody 2', 'Bass', 'Drums', 'Sample Pad', 'Vocal', 'Vocal 2', 'Instrument'],
      );
      Map<String, TrackMeta> by = {for (final m in tracks) m.id: m};
      expect(by['melody']!.icon, LtIcons.piano);
      expect(by['melodyDec']!.icon, LtIcons.piano, reason: 'one more melody track');
      expect(by['drums']!.icon, LtIcons.drums);
      expect(by['beatDec']!.icon, LtIcons.samplePad);
      expect(by['drums']!.icon, isNot(by['beatDec']!.icon));
      expect(by['vocal']!.icon, LtIcons.mic);
      expect(by['audio_x1']!.icon, LtIcons.mic, reason: 'an Audio lane is a vocal track');
      expect(by['guitarInput_x2']!.icon, LtIcons.cable);
      expect(by['guitarInput_x2']!.color, kAudioTrack.color, reason: 'violet');
      expect(by['drums']!.color, kTracks.firstWhere((t) => t.id == 'drums').color, reason: 'the other colours are the type\'s own');
      // the add window offers the six kinds with the same icons
      final l = lookupL10n(Locale(locale));
      final choices = trackKindChoices(l, instrument: true);
      expect([for (final c in choices) c.type], ['melody', 'bass', 'drums', 'beatDec', 'vocal', 'guitarInput']);
      expect([for (final c in choices) c.icon], [for (final c in choices) trackKindIcon(c.kind)]);
    });
  }

  testWidgets('phone: one icon a kind and the instrument recording in violet, as on the desktop', (tester) async {
    await open(tester, oldSong(), desktop: false);
    await showPhoneArrange(tester); // ui-020: the track rows are in the arrange view
    final by = {for (final m in lanes(tester).tracks) m.id: m};
    // ui-020 decision 25 (2026-12-02): the desktop's icons
    expect(by['melody']!.icon, LtIcons.piano);
    expect(by['melodyDec']!.icon, LtIcons.piano);
    expect(by['bass']!.icon, LtIcons.audiotrack);
    expect(by['drums']!.icon, LtIcons.drums);
    expect(by['beatDec']!.icon, LtIcons.samplePad);
    expect(by['vocal']!.icon, LtIcons.mic);
    expect(by['audio_x1']!.icon, LtIcons.mic);
    expect(by['guitarInput_x2']!.icon, LtIcons.cable);
    // the colours too (2026-12-02): the instrument recording in violet,
    // the others the type's own
    expect(by['guitarInput_x2']!.color, kAudioTrack.color);
    expect(by['guitarInput_x2']!.color, isNot(kGuitarInputTrack.color));
    expect(by['drums']!.color, kTracks.firstWhere((t) => t.id == 'drums').color);

    // the track chip and its list show the same icons
    await showPhoneEdit(tester);
    await tester.tap(find.byKey(const ValueKey('phone-track-chip')));
    await tester.pumpAndSettle();
    Finder inItem(String id, IconData icon) =>
        find.descendant(of: find.byKey(ValueKey('phone-track-item-$id')), matching: find.byIcon(icon));
    expect(inItem('drums', LtIcons.drums), findsOneWidget);
    expect(inItem('beatDec', LtIcons.samplePad), findsOneWidget);
    expect(inItem('guitarInput_x2', LtIcons.cable), findsOneWidget);
  });
}
