// ui-022: the backup files for the check on a real phone. Runs only when
// HUMTRACK_FIXTURE_OUT names a folder; otherwise it does nothing.
//
//   flutter test --no-pub test/looptap/phone_my_sound_fixture_test.dart \
//     --dart-define=HUMTRACK_FIXTURE_OUT=C:/src/humming-v2/artifacts/phone/fixtures
//
// It writes two songs (open them on the phone with "open a backup file"):
//   my-sound-check.humtrack          a drum track whose fourth pad is a
//                                    recorded sound (a short high beep) that
//                                    plays on beats 2 and 4
//   my-sound-check-absent.humtrack   the same song with another sound whose
//                                    file is not in the backup: the pad is
//                                    silent and says so
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/pad_sounds.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/my_sound_library.dart';
import 'package:humming/looptap/state/project_backup.dart';

const _out = String.fromEnvironment('HUMTRACK_FIXTURE_OUT');
String get _outDir => _out.isNotEmpty ? _out : (Platform.environment['HUMTRACK_FIXTURE_OUT'] ?? '');

/// A short high beep that dies away: easy to tell from a drum.
Int16List _beep() {
  const rate = 44100;
  final n = (.3 * rate).round();
  return Int16List.fromList([
    for (var i = 0; i < n; i++)
      ((math.sin(2 * math.pi * 880 * i / rate) + .4 * math.sin(2 * math.pi * 1760 * i / rate)) *
              math.exp(-i / (.07 * rate)) *
              20000)
          .round(),
  ]);
}

Song _song(String title, MySound sound) => Song(
  id: 'lt-my-sound-check',
  title: title,
  bpm: 92,
  bars: 2,
  padSounds: {sound.id: sound.name},
  sections: [
    Section(id: 'A', name: 'A', bars: 2)
      ..tracks['drums'] = TrackData(
        drumKinds: ['hihat', 'snare', 'kick', sound.kind],
        drums: [
          for (final step in [0, 8, 16, 24]) DrumNote(kind: 'kick', step: step),
          for (final step in [4, 12, 20, 28]) DrumNote(kind: sound.kind, step: step, velocity: 120),
          for (var step = 0; step < 32; step += 2) DrumNote(kind: 'hihat', step: step, velocity: 80),
        ],
      ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('backup files for the phone check (HUMTRACK_FIXTURE_OUT only)', () async {
    if (_outDir.isEmpty) return;
    final root = await Directory.systemTemp.createTemp('humtrack_fixture_');
    addTearDown(() async {
      LoopStorage.rootOverride = null;
      await root.delete(recursive: true);
    });
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    final library = MySoundLibrary.instance;
    PadSoundNames.forgetAll();
    final out = Directory(_outDir)..createSync(recursive: true);

    // 1. the sound travels with the song
    final beep = library.add(name: '삑', pcm: _beep());
    final withSound = await buildProjectBackup(_song('내 소리 확인', beep));
    expect(withSound.missing, 0);
    expect(decodeProjectBackup(withSound.bytes).audio.keys, ['my_${beep.id}.wav']);
    File('${out.path}/my-sound-check.humtrack').writeAsBytesSync(withSound.bytes);

    // 2. a song whose sound is not in the file
    final gone = library.add(name: '없는 소리', pcm: _beep());
    library.remove(gone.id, keepFile: false);
    final without = await buildProjectBackup(_song('내 소리 확인 (소리 없음)', gone));
    expect(without.missing, 1);
    expect(decodeProjectBackup(without.bytes).audio, isEmpty);
    File('${out.path}/my-sound-check-absent.humtrack').writeAsBytesSync(without.bytes);
  });
}
