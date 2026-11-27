// ui-012 (docs/specs/ui/ui-012-desktop-export.md): the desktop export on real
// files in an isolated folder, through the real render (the bundled sound
// font, a real background isolate). The file lands where it was asked to;
// "this section only" is as long as that section; the progress climbs to 1;
// a cancel stops the render and leaves nothing behind (not even over a file
// that was there); stems go into the chosen folder under the tracks' names.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/export_job.dart';
import 'package:humming/looptap/music/mp3_encoder.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/widgets/sheets/desktop_export_drawer.dart';

const _sr = 44100;

/// A (1 bar) then B (2 bars) at 120 BPM: 2 s and 4 s. Both have a melody
/// that runs to the section's last step; B also has a bass line.
List<Section> _sections() {
  PitchNote n(int midi, int step, int dur) => PitchNote(midi: midi, freq: 440, step: step, dur: dur, velocity: 100);
  final a = Section(id: 'A', name: 'A', bars: 1)
    ..tracks['melody'] = TrackData(notes: [for (var s = 0; s < 16; s += 4) n(60 + s ~/ 4, s, 4)]);
  final b = Section(id: 'B', name: 'B', bars: 2)
    ..tracks['melody'] = TrackData(notes: [for (var s = 0; s < 32; s += 4) n(64 + s ~/ 4, s, 4)])
    ..tracks['bass'] = TrackData(notes: [for (var s = 0; s < 32; s += 8) n(40, s, 8)]);
  return [a, b];
}

ExportSong _song() => ExportSong(
  title: '밤 드라이브',
  songId: 'lt-real',
  sections: _sections(),
  activeSection: 1,
  bpm: 120,
  vol: const {'melody': .85, 'bass': .85},
  trackNames: const {'melody': '멜로디', 'bass': '베이스'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late Directory out;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('humtrack_export_real_');
    out = Directory('${root.path}/chosen')..createSync();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    // the render loads the bundled GM font: assets straight from the repo,
    // its cache copy under the isolated root
    messenger.setMockMessageHandler('flutter/assets', (message) {
      final path = utf8.decode(message!.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes));
      final file = File(path);
      return SynchronousFuture(file.existsSync() ? ByteData.sublistView(file.readAsBytesSync()) : null);
    });
    messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => root.path);
    addTearDown(() {
      messenger.setMockMessageHandler('flutter/assets', null);
      messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), null);
    });
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    await LoopStorage.load();
  });
  tearDown(() async {
    Mp3Encoder.debugEncode = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  ExportRequest request(ExportFormat format, String target, {bool sectionOnly = false, ExportAudioType type = ExportAudioType.wav}) =>
      ExportRequest(song: _song(), sectionOnly: sectionOnly, format: format, audioType: type, target: target);

  List<String> names(Directory d) => d.listSync().map((e) => e.uri.pathSegments.lastWhere((s) => s.isNotEmpty)).toList()..sort();

  test('WAV: the whole song lands at the chosen path, the progress climbs to 1', () async {
    final job = ExportJob();
    final seen = <double>[];
    job.progress.addListener(() => seen.add(job.progress.value));
    final target = '${out.path}/밤 드라이브.wav';
    final result = await makeExport(request(ExportFormat.audio, target), job);
    expect(result.files.single.path, target);
    expect(names(out), ['밤 드라이브.wav'], reason: 'no .part left, nothing in the in-app exports');
    expect(Directory('${root.path}/looptap/exports').existsSync() ? names(Directory('${root.path}/looptap/exports')) : <String>[], isEmpty);
    final wav = parseWav(File(target).readAsBytesSync())!;
    expect(wav.sampleRate, _sr);
    expect(wav.channels, 2);
    expect(wav.samples.length / _sr, closeTo(6 + 1.2, .05), reason: 'A 2 s + B 4 s + the 1.2 s tail');
    expect(seen, isNotEmpty);
    expect(seen.length, greaterThan(10), reason: 'real progress, not one jump');
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], greaterThanOrEqualTo(seen[i - 1]));
    }
    expect(seen.last, 1);
    expect(job.written, isEmpty);
    expect(job.step.value, 'audio');
  });

  test('"this section only" is as long as that section', () async {
    final target = '${out.path}/b.wav';
    await makeExport(request(ExportFormat.audio, target, sectionOnly: true), ExportJob());
    final wav = parseWav(File(target).readAsBytesSync())!;
    expect(wav.samples.length / _sr, closeTo(4 + 1.2, .05), reason: 'B is 2 bars at 120 BPM + the tail');
  });

  test('a cancel stops the render and leaves nothing — the file that was there stays', () async {
    final target = '${out.path}/keep.wav';
    File(target).writeAsStringSync('the old file');
    final job = ExportJob();
    job.progress.addListener(() {
      if (job.progress.value > .2) job.cancel();
    });
    final started = DateTime.now();
    await expectLater(makeExport(request(ExportFormat.audio, target), job), throwsA(isA<ExportCancelled>()));
    await job.discard();
    expect(job.cancelled, isTrue);
    expect(names(out), ['keep.wav']);
    expect(File(target).readAsStringSync(), 'the old file');
    expect(DateTime.now().difference(started).inSeconds, lessThan(20));
  });

  test('MIDI: a .mid at the chosen path', () async {
    final job = ExportJob();
    final target = '${out.path}/song.mid';
    final result = await makeExport(request(ExportFormat.midi, target), job);
    expect(result.files.single.path, target);
    final bytes = File(target).readAsBytesSync();
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'MThd');
    expect(names(out), ['song.mid']);
    expect(job.progress.value, 1);
    expect(job.step.value, 'midi');
  });

  test('stems: one file a track in the chosen folder, named after the tracks, never over a file', () async {
    File('${out.path}/밤 드라이브 - 멜로디.wav').writeAsStringSync('mine');
    final job = ExportJob();
    final result = await makeExport(request(ExportFormat.stems, out.path), job);
    expect(names(out), ['밤 드라이브 - 멜로디 (2).wav', '밤 드라이브 - 멜로디.wav', '밤 드라이브 - 베이스.wav']);
    expect(File('${out.path}/밤 드라이브 - 멜로디.wav').readAsStringSync(), 'mine');
    expect(result.files, hasLength(2));
    final lengths = {for (final f in result.files) parseWav(f.readAsBytesSync())!.samples.length};
    expect(lengths, hasLength(1), reason: 'the stems start and end together');
    expect(lengths.single / _sr, closeTo(6 + 1.2, .05));
    expect(job.written, isEmpty);
    expect(job.progress.value, closeTo(1, .05));
    expect(job.step.value, 'stems');
  });

  test('stems of one section carry the section in their names; a cancel removes what was made', () async {
    final result = await makeExport(request(ExportFormat.stems, out.path, sectionOnly: true), ExportJob());
    expect(names(out), ['밤 드라이브 - B - 멜로디.wav', '밤 드라이브 - B - 베이스.wav']);
    expect(parseWav(result.files.first.readAsBytesSync())!.samples.length / _sr, closeTo(4 + 1.2, .05));
    for (final f in result.files) {
      f.deleteSync();
    }

    final job = ExportJob();
    job.progress.addListener(() {
      if (job.progress.value > 0) job.cancel();
    });
    await expectLater(makeExport(request(ExportFormat.stems, out.path), job), throwsA(isA<ExportCancelled>()));
    await job.discard();
    expect(names(out), isEmpty);
  });

  test('stems with no sounding track: nothing to export', () async {
    final song = ExportSong(title: 'Empty', songId: 'e', sections: [Section(id: 'A', name: 'A', bars: 1)], activeSection: 0, bpm: 120);
    final r = ExportRequest(song: song, sectionOnly: false, format: ExportFormat.stems, audioType: ExportAudioType.wav, target: out.path);
    await expectLater(makeExport(r, ExportJob()), throwsA(isA<ExportNothing>()));
    expect(names(out), isEmpty);
  });

  test('MP3: the rendered WAV goes through the encoder, the file lands at the chosen path', () async {
    String? gotWav;
    double? wavSeconds;
    Mp3Encoder.debugEncode = (wavPath, mp3Path, {job, from = 0, to = 1}) async {
      gotWav = wavPath;
      wavSeconds = parseWav(File(wavPath).readAsBytesSync())!.samples.length / _sr;
      expect(mp3Path, endsWith('.part.mp3'));
      job?.report(.5, from: from, to: to);
      await File(mp3Path).writeAsBytes([0xFF, 0xFB, 0x90, 0x00]);
    };
    final job = ExportJob();
    final steps = <String>[];
    job.step.addListener(() => steps.add(job.step.value));
    final target = '${out.path}/노래.v2.mp3';
    final result = await makeExport(request(ExportFormat.audio, target, type: ExportAudioType.mp3), job);
    expect(result.files.single.path, target);
    expect(names(out), ['노래.v2.mp3']);
    expect(File(target).readAsBytesSync(), [0xFF, 0xFB, 0x90, 0x00]);
    expect(wavSeconds, closeTo(6 + 1.2, .05));
    expect(File(gotWav!).existsSync(), isFalse, reason: 'the temporary WAV is gone');
    expect(steps, ['audio', 'mp3']);
    expect(job.written, isEmpty);
  });

  test('MP3: an encoder that fails leaves no file', () async {
    Mp3Encoder.debugEncode = (wavPath, mp3Path, {job, from = 0, to = 1}) async {
      await File(mp3Path).writeAsBytes([1, 2, 3]);
      throw const Mp3Exception(Mp3Problem.noEncoder);
    };
    final job = ExportJob();
    await expectLater(
      makeExport(request(ExportFormat.audio, '${out.path}/x.mp3', type: ExportAudioType.mp3), job),
      throwsA(isA<Mp3Exception>()),
    );
    await job.discard();
    expect(names(out), isEmpty);
  });
}
