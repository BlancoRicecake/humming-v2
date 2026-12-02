// dr-002 (docs/specs/drums/dr-002-open-hihat-tom.md): the open hi-hat and
// the tom are sounds a drum track can have. They are kept in a song under
// the names the app already had for "this percussion key" (midi_46,
// midi_50): an older build plays them, and a row a MIDI file brought in is
// the same row.
// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/l10n/generated/app_localizations_en.dart';
import 'package:humming/l10n/generated/app_localizations_ko.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/hum_map.dart';
import 'package:humming/looptap/music/percussion.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';

class _Midi implements MidiPro {
  final List<(int, int)> notes = [];

  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;

  @override
  Future<void> playNote({int channel = 0, required int key, int velocity = 127, int sfId = 1}) async {
    notes.add((channel, key));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the kind names are the lossless ones: GM 46 and 50', () {
    expect(kOpenHihatKind, 'midi_46');
    expect(kTomKind, 'midi_50');
    expect(percussionMidi(kOpenHihatKind), 46);
    expect(percussionMidi(kTomKind), 50);
    // what a MIDI file's open hi-hat and high tom become
    expect(percussionKind(46), kOpenHihatKind);
    expect(percussionKind(50), kTomKind);
  });

  test('1, 2. nine sounds to choose from, in the picker\'s order; eight rows at most', () {
    expect(kDrumKitKinds, ['kick', 'snare', 'hihat', 'midi_46', 'crash', 'ride', 'midi_50', 'rimshot', 'cowbell']);
    expect(kDrumRowsMax, 8);
  });

  test('3. the rows: the open hi-hat right above the hi-hat, the tom above the rimshot', () {
    expect(kDrumRowOrder, ['crash', 'ride', 'midi_46', 'hihat', 'midi_50', 'rimshot', 'snare', 'cowbell', 'kick']);
    expect(drumRowsSorted(kDrumKitKinds), kDrumRowOrder);
    expect(drumRowsSorted(['kick', 'midi_50', 'hihat', 'midi_46']), ['midi_46', 'hihat', 'midi_50', 'kick']);
    // a sound from outside the kit still stays on top
    expect(drumRowsSorted(['kick', 'clap', 'midi_46']), ['clap', 'midi_46', 'kick']);
  });

  test('4. their names and codes (not "MIDI 46")', () {
    expect(drumLabel(L10nKo(), kOpenHihatKind), '열린 하이햇');
    expect(drumLabel(L10nKo(), kTomKind), '탐');
    expect(drumLabel(L10nEn(), kOpenHihatKind), 'Open hi-hat');
    expect(drumLabel(L10nEn(), kTomKind), 'Tom');
    final specs = drumSpecsFor([kOpenHihatKind, kTomKind]);
    expect([for (final s in specs) s.short], ['OH', 'TM']);
    expect(specs.first.color, kDrumSpecs['hihat']!.color, reason: 'the hi-hat\'s colour');
    // any other key keeps the plain look
    expect(drumLabel(L10nEn(), 'midi_47'), 'MIDI 47');
    expect(drumSpecsFor(['midi_47']).single.short, '47');
  });

  test('5. a song keeps them as midi_46 / midi_50, and an old file with those rows is the same rows', () {
    final song = Song(
      id: 's',
      title: 'S',
      sections: [
        Section(id: 'A', name: 'A', bars: 1)
          ..tracks['drums'] = TrackData(
            drumKinds: drumRowsSorted(['kick', 'hihat', kOpenHihatKind, kTomKind]),
            drums: [DrumNote(kind: kOpenHihatKind, step: 2), DrumNote(kind: kTomKind, step: 14)],
          ),
      ],
    );
    final json = jsonEncode(song.toJson());
    expect(json, contains('"midi_46"'));
    expect(json, contains('"midi_50"'));
    expect(json, isNot(contains('openhihat')));
    final back = Song.fromJson(jsonDecode(json) as Map<String, dynamic>);
    final track = back.sections.single.tracks['drums']!;
    expect(track.drumKinds, ['midi_46', 'hihat', 'midi_50', 'kick']);
    expect([for (final n in track.drumNotes) n.kind], ['midi_46', 'midi_50']);
    // what this version shows for them
    expect([for (final s in drumSpecsFor(track.drumKinds)) s.short], ['OH', 'HH', 'TM', 'KK']);
  });

  test('6. a hit sends GM 46 / 50 on the drum channel', () async {
    // (the audio layer makes its recorded-vocal player when it is first used)
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channels = ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers.global/events', 'xyz.luan/audioplayers'];
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
        if (channel == 'xyz.luan/audioplayers' && call.method == 'create') {
          final name = 'xyz.luan/audioplayers/events/${(call.arguments as Map)['playerId']}';
          messenger.setMockMethodCallHandler(MethodChannel(name), (_) async => null);
        }
        return null;
      });
    }
    addTearDown(() {
      for (final channel in channels) {
        messenger.setMockMethodCallHandler(MethodChannel(channel), null);
      }
    });
    final midi = _Midi();
    SynthEngine().debugUseMidiPro(midi, loadedSfId: 1);
    addTearDown(() => SynthEngine().debugUseMidiPro(null));
    LoopAudio.instance.playDrum(kOpenHihatKind, channel: 9, vol: 1);
    LoopAudio.instance.playDrum(kTomKind, channel: 9, vol: 1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(midi.notes, containsAll([(9, 46), (9, 50)]));
    await Future<void>.delayed(const Duration(milliseconds: 300)); // (the note-offs)
  });

  test('10. beatboxing never gives them: kick, snare and hi-hat only', () {
    final kinds = <String?>{
      for (var pitch = 0; pitch < 128; pitch++) drumKind(null, null, pitch),
      for (var drum = 0; drum < 128; drum++) drumKind(drum, null, 60),
      for (final name in ['kick', 'snare', 'hihat', 'open_hihat', 'tom', 'hh', 'oh']) drumKind(null, name, 60),
    }..remove(null);
    expect(kinds.difference({'kick', 'snare', 'hihat'}), isEmpty);
  });
}
