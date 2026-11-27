// ui-010 05d ("내 소리"): the experiment the work order asks for first — a
// SoundFont the app writes itself, while it runs, is played by the synth that
// plays everything else (MeltySynth: the live engine on Windows / iOS / macOS
// and the export render). No audio device is opened: every check renders to
// memory and compares the numbers with the PCM that went in.
//
// With HT_SF2_REPORT=<file> the measurements are also written as JSON.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dart_melty_soundfont/dart_melty_soundfont.dart';
import 'package:dart_melty_soundfont/soundfont.dart' show SoundFont;
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/melty_synth_backend.dart';
import 'package:humming/looptap/music/sf2_writer.dart';
import 'package:humming/looptap/music/soundfont_catalog.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/music/wav_export.dart';

import '../support/smf_builder.dart';

const int _sr = 44100;

final Map<String, Object> _report = <String, Object>{};

/// A clap-like burst: seeded noise with a fast decay.
Int16List _burst(double seconds, {int seed = 7}) {
  final rnd = math.Random(seed);
  final n = (seconds * _sr).round();
  final out = Int16List(n);
  for (var i = 0; i < n; i++) {
    final env = math.exp(-i / (0.08 * _sr));
    out[i] = ((rnd.nextDouble() * 2 - 1) * env * 26000).round();
  }
  return out;
}

/// A knock-like tone that dies away.
Int16List _knock(double seconds, double hz) {
  final n = (seconds * _sr).round();
  final out = Int16List(n);
  for (var i = 0; i < n; i++) {
    final env = math.exp(-i / (0.15 * _sr));
    out[i] = (math.sin(2 * math.pi * hz * i / _sr) * env * 24000).round();
  }
  return out;
}

/// A long sound that is as loud at its end as at its start (the hard case
/// for "a note-off must not cut it").
Int16List _long(double seconds) {
  final n = (seconds * _sr).round();
  final out = Int16List(n);
  for (var i = 0; i < n; i++) {
    final hz = 220 + 660 * i / n;
    out[i] = (math.sin(2 * math.pi * hz * i / _sr) * 16000).round();
  }
  return out;
}

Synthesizer _load(Uint8List sf2, {bool effects = false}) => Synthesizer.loadByteData(
  ByteData.sublistView(sf2),
  SynthesizerSettings(sampleRate: _sr, enableReverbAndChorus: effects),
);

/// [frames] of mono output (the mean of both sides; the kit is centred).
Float32List _render(Synthesizer synth, int frames) {
  final l = Float32List(frames), r = Float32List(frames);
  synth.render(l, r);
  final out = Float32List(frames);
  for (var i = 0; i < frames; i++) {
    out[i] = (l[i] + r[i]) / 2;
  }
  return out;
}

double _rms(List<double> x, [int from = 0, int? to]) {
  final end = to ?? x.length;
  var sum = 0.0;
  for (var i = from; i < end; i++) {
    sum += x[i] * x[i];
  }
  return math.sqrt(sum / math.max(1, end - from));
}

double _db(double ratio) => ratio <= 0 ? -200 : 20 * math.log(ratio) / math.ln10;

/// How well [out] is "[src] times one gain": the gain, the correlation and
/// what is left over (dB below the sound).
({double gain, double correlation, double residualDb}) _fit(Float32List out, Int16List src) {
  var dot = 0.0, ss = 0.0, oo = 0.0;
  final n = math.min(out.length, src.length);
  for (var i = 0; i < n; i++) {
    final s = src[i] / 32768;
    dot += out[i] * s;
    ss += s * s;
    oo += out[i] * out[i];
  }
  final gain = dot / ss;
  var rest = 0.0;
  for (var i = 0; i < n; i++) {
    final d = out[i] - gain * src[i] / 32768;
    rest += d * d;
  }
  return (
    gain: gain,
    correlation: dot / math.sqrt(ss * oo),
    residualDb: _db(math.sqrt(rest / (gain * gain * ss))),
  );
}

void main() {
  final clap = _burst(0.4), knock = _knock(0.6, 180), long = _long(5.0);
  List<Sf2Sound> sounds() => [
    Sf2Sound(name: '내 박수', pcm: clap, key: 60),
    Sf2Sound(name: '문 두드림', pcm: knock, key: 61),
    Sf2Sound(name: 'long sweep', pcm: long, key: 62),
  ];

  tearDownAll(() {
    final path = Platform.environment['HT_SF2_REPORT'];
    if (path == null || path.isEmpty) return;
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent('  ').convert(_report));
  });

  test('the synth accepts a kit the app wrote, with its names and keys', () {
    final bytes = buildSf2Kit(name: 'HumTrack 내 소리', sounds: sounds());
    final font = SoundFont.fromByteData(ByteData.sublistView(bytes));
    expect(font.presets, hasLength(1));
    expect(font.presets.single.bankNumber, 128);
    expect(font.presets.single.patchNumber, 0);
    expect(font.instruments.single.regions, hasLength(3));
    expect(font.sampleHeaders.map((h) => h.end - h.start), [clap.length, knock.length, long.length]);
    expect(font.sampleHeaders.map((h) => h.originalPitch), [60, 61, 62]);
    expect(bytes.length.isEven, isTrue);
    // the RIFF size covers the whole file
    expect(ByteData.sublistView(bytes).getUint32(4, Endian.little), bytes.length - 8);
    _report['kitBytes'] = bytes.length;
    // kept next to the report so another program can be pointed at it
    final report = Platform.environment['HT_SF2_REPORT'];
    if (report != null && report.isNotEmpty) {
      File('${File(report).parent.path}/experiment-kit.sf2')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes, flush: true);
    }
  });

  test('each key plays its own sound, as recorded', () {
    final bytes = buildSf2Kit(name: 'kit', sounds: sounds());
    final fits = <String, Object>{};
    for (final (key, src, label) in [(60, clap, 'clap'), (61, knock, 'knock'), (62, long, 'long')]) {
      final synth = _load(bytes);
      synth.noteOn(channel: 9, key: key, velocity: 127);
      final out = _render(synth, src.length);
      final fit = _fit(out, src);
      fits[label] = {
        'gain': fit.gain,
        'correlation': fit.correlation,
        'residualDb': fit.residualDb,
      };
      // the same pitch and speed, nothing added: a transposed, resampled or
      // filtered copy would not line up sample for sample
      expect(fit.correlation, greaterThan(0.99999), reason: label);
      expect(fit.residualDb, lessThan(-60), reason: label);
      // nothing after the end of the sample
      final after = _render(synth, 4096);
      expect(_rms(after), lessThan(1e-4), reason: '$label rings on');
    }
    _report['fidelity'] = fits;

    // for the record: the same clap through a kit with the SoundFont
    // defaults (1 ms delay, 1 ms attack, low-pass at 19.9 kHz)
    final plain = buildSf2Kit(name: 'kit', sounds: sounds(), instantAttack: false, openFilter: false);
    final plainSynth = _load(plain)..noteOn(channel: 9, key: 60, velocity: 127);
    final plainFit = _fit(_render(plainSynth, clap.length), clap);
    _report['fidelityWithDefaults'] = {
      'clapCorrelation': plainFit.correlation,
      'clapResidualDb': plainFit.residualDb,
    };

    // a key with no sound is silent
    final synth = _load(bytes);
    synth.noteOn(channel: 9, key: 63, velocity: 127);
    expect(_rms(_render(synth, 8192)), 0);

    // the other sounds do not leak into a key
    final only = _load(bytes)..noteOn(channel: 9, key: 60, velocity: 127);
    final out = _render(only, clap.length);
    expect(_fit(out, knock).correlation.abs(), lessThan(0.05));
  });

  test('a short note (the 220 ms the pads send) does not cut a 5 s sound', () {
    // the level in the last 100 ms of the sound, against a held note
    double droopDb(Uint8List bytes) {
      final held = _load(bytes)..noteOn(channel: 9, key: 62, velocity: 127);
      final heldOut = _render(held, long.length);
      final tapped = _load(bytes)..noteOn(channel: 9, key: 62, velocity: 127);
      final off = (0.220 * _sr).round();
      final head = _render(tapped, off);
      tapped.noteOff(channel: 9, key: 62);
      final tail = _render(tapped, long.length - off);
      final tappedOut = Float32List(long.length)
        ..setAll(0, head)
        ..setAll(off, tail);
      final from = long.length - (_sr ~/ 10);
      return _db(_rms(tappedOut, from) / _rms(heldOut, from));
    }

    final ours = droopDb(buildSf2Kit(name: 'kit', sounds: sounds()));
    final specMax = droopDb(buildSf2Kit(name: 'kit', sounds: sounds(), releaseTimecents: 8000));
    _report['tapDroopDbAt5s'] = {'release16000': ours, 'release8000': specMax};
    expect(ours, greaterThan(-0.1));
    expect(specMax, lessThan(-3)); // why the file goes past the 8000 of the spec
  });

  test('the first milliseconds (the attack of a clap)', () {
    final source = [for (final v in clap) v / 32768];
    // level of each of the first 1.45 ms blocks against the rest of the sound
    List<double> blocks(Uint8List bytes) {
      final synth = _load(bytes)..noteOn(channel: 9, key: 60, velocity: 127);
      final out = _render(synth, clap.length);
      final gain = _rms(out, 512) / _rms(source, 512);
      return [
        for (var b = 0; b < 4; b++)
          _rms(out, b * 64, (b + 1) * 64) / _rms(source, b * 64, (b + 1) * 64) / gain,
      ];
    }

    final ours = blocks(buildSf2Kit(name: 'kit', sounds: sounds()));
    final defaults = blocks(buildSf2Kit(name: 'kit', sounds: sounds(), instantAttack: false));
    _report['attackBlockLevel'] = {'instant': ours, 'soundFontDefault': defaults};
    for (final level in ours) {
      expect(level, closeTo(1, 0.02));
    }
    expect(defaults.first, lessThan(0.7)); // the default swallows the first hit
  });

  test('high notes are not dulled', () {
    const tones = [1000.0, 5000.0, 10000.0, 15000.0, 18000.0];
    Int16List sine(double hz) {
      final n = _sr ~/ 5;
      return Int16List.fromList([
        for (var i = 0; i < n; i++) (math.sin(2 * math.pi * hz * i / _sr) * 20000).round(),
      ]);
    }

    final kit = [
      for (var i = 0; i < tones.length; i++)
        Sf2Sound(name: '${tones[i]}', pcm: sine(tones[i]), key: 60 + i),
    ];
    // level of each tone against the 1 kHz tone, in dB
    List<double> response(Uint8List bytes) {
      final levels = <double>[];
      for (var i = 0; i < tones.length; i++) {
        final synth = _load(bytes)..noteOn(channel: 9, key: 60 + i, velocity: 127);
        final out = _render(synth, kit[i].pcm.length);
        levels.add(_rms(out, 2048, out.length - 2048));
      }
      return [for (final l in levels) _db(l / levels.first)];
    }

    final ours = response(buildSf2Kit(name: 'kit', sounds: kit));
    final defaults = response(buildSf2Kit(name: 'kit', sounds: kit, openFilter: false));
    _report['toneLevelDb'] = {'hz': tones, 'openFilter': ours, 'soundFontDefault': defaults};
    for (final db in ours) {
      expect(db.abs(), lessThan(0.05));
    }
  });

  test('the synth adds its room sound unless the channel turns it off', () {
    final bytes = buildSf2Kit(name: 'kit', sounds: sounds());
    // what is still sounding in the second after the knock has ended
    double tail(bool dry) {
      final synth = _load(bytes, effects: true);
      if (dry) {
        synth
          ..processMidiMessage(channel: 9, command: 0xB0, data1: 91, data2: 0)
          ..processMidiMessage(channel: 9, command: 0xB0, data1: 93, data2: 0);
      }
      synth.noteOn(channel: 9, key: 61, velocity: 127);
      final body = _rms(_render(synth, knock.length), 0, _sr ~/ 10);
      return _db(_rms(_render(synth, _sr)) / body);
    }

    final wet = tail(false), dry = tail(true);
    _report['roomTailDb'] = {'default': wet, 'sendOff': dry};
    expect(dry, lessThan(-90));
    expect(wet, greaterThan(dry));
  });

  test('velocity makes it quieter, 127 is the loudest', () {
    final bytes = buildSf2Kit(name: 'kit', sounds: sounds());
    double gainAt(int velocity) {
      final synth = _load(bytes)..noteOn(channel: 9, key: 61, velocity: velocity);
      return _fit(_render(synth, knock.length), knock).gain;
    }

    final g127 = gainAt(127), g100 = gainAt(100), g64 = gainAt(64);
    _report['gain'] = {'v127': g127, 'v100': g100, 'v64': g64};
    expect(g127, greaterThan(g100));
    expect(g100, greaterThan(g64));
    expect(g127, lessThanOrEqualTo(1.0));
  });

  test('the engine that is already playing takes a kit made a moment ago', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Directory('${Directory.current.path}/../artifacts/ui-010d/temp/live')
      ..createSync(recursive: true);
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    const slot = 5000;
    // the catalog knows a slot whose file does not exist yet
    File('${dir.path}/catalog.json').writeAsStringSync(
      jsonEncode([
        {'id': 'my-sounds', 'slot': slot, 'label': 'My sounds', 'role': 'drums', 'sf_bank': 128},
      ]),
    );
    final catalog = SoundfontCatalog.instance..debugSetDirectory(dir);
    await catalog.warm();
    expect(catalog.localPath(slot), isNull);

    final gm = Synthesizer.loadByteData(
      ByteData.sublistView(File('assets/sounds/GeneralUser-GS.sf2').readAsBytesSync()),
      SynthesizerSettings(sampleRate: _sr, enableReverbAndChorus: false),
    );
    // what a piano note alone gives over the same time (taken first, while
    // the engine has no kit: the engine is one object for the whole app)
    final gm2 = Synthesizer.loadByteData(
      ByteData.sublistView(File('assets/sounds/GeneralUser-GS.sf2').readAsBytesSync()),
      SynthesizerSettings(sampleRate: _sr, enableReverbAndChorus: false),
    );
    final engine = MeltyEngine()
      ..debugReset()
      ..debugInstallMain(gm2);
    addTearDown(engine.debugReset);
    await engine.noteOn(channel: 0, pitch: 60, velocity: 100, program: 0);
    final pianoBefore = <int>[], pianoAfter = <int>[];
    for (var b = 0; b < 22; b++) {
      pianoBefore.addAll(engine.debugRenderBlock(gm2));
    }
    for (var b = 0; b < 30; b++) {
      pianoAfter.addAll(engine.debugRenderBlock(gm2));
    }
    engine
      ..debugReset()
      ..debugInstallMain(gm);

    // the engine is running: a piano note sounds for half a second
    await engine.noteOn(channel: 0, pitch: 60, velocity: 100, program: 0);
    final before = <int>[];
    for (var b = 0; b < 22; b++) {
      before.addAll(engine.debugRenderBlock(gm));
    }
    expect(_rms([for (final v in before) v / 32768]), greaterThan(0.005));

    // … now the kit is made and saved, then asked for on a pad channel
    final watch = Stopwatch()..start();
    final bytes = buildSf2Kit(name: 'HumTrack 내 소리', sounds: sounds());
    final buildMs = watch.elapsedMicroseconds / 1000;
    File('${dir.path}/my-sounds.sf2').writeAsBytesSync(bytes, flush: true);
    watch.reset();
    await engine.ensureDrumKitOn(10, slot);
    final loadMs = watch.elapsedMicroseconds / 1000;
    _report['liveInsert'] = {'kitBytes': bytes.length, 'buildMs': buildMs, 'loadAndBindMs': loadMs};

    await engine.noteOn(channel: 10, pitch: 61, velocity: 127);
    final mixed = <int>[];
    for (var b = 0; b < 30; b++) {
      mixed.addAll(engine.debugRenderBlock(gm));
    }

    // nothing changed for the piano while the kit was being put in
    expect(before, pianoBefore);

    // what the kit added (left side), against the knock that was saved
    final added = Float32List(knock.length);
    for (var i = 0; i < knock.length && 2 * i < mixed.length; i++) {
      added[i] = (mixed[2 * i] - pianoAfter[2 * i]) / 32768;
    }
    final fit = _fit(added, knock);
    _report['liveInsertFit'] = {'gain': fit.gain, 'correlation': fit.correlation};
    // the output passes a soft limiter, so the sum is not exactly linear
    expect(fit.correlation, greaterThan(0.98));
  });

  test('the export render plays the kit from its file', () {
    final dir = Directory('${Directory.current.path}/../artifacts/ui-010d/temp/export')
      ..createSync(recursive: true);
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final path = '${dir.path}/kit.sf2';
    File(path).writeAsBytesSync(buildSf2Kit(name: 'kit', sounds: sounds()), flush: true);
    // 120 bpm: the knock on beat 2 (0.5 s), a sixteenth long
    final midi = smfSong(
      bpm: 120,
      parts: [
        [...smfNote(9, 61, kSmfPpq, kSmfStep, velocity: 127)],
      ],
    );
    final wavs = renderWavForExport({
      'sf2s': [path],
      'jobs': [
        {'sf2': 0, 'midi': midi},
      ],
      'sampleRate': _sr,
      'tail': 1.2,
      'mix': false,
      'reverb': false,
    });
    final wav = parseWav(wavs.single)!;
    // the sequencer starts a note on a 64-sample block: find the first
    // sample that sounds (the knock starts at zero, so one before it)
    var at = 0;
    while (at < wav.samples.length && wav.samples[at].abs() < 1e-4) {
      at++;
    }
    final startMs = at * 1000 / _sr;
    expect(startMs, closeTo(500, 3));
    final heard = Float32List.sublistView(wav.samples, at - 1, at - 1 + knock.length);
    final fit = _fit(heard, knock);
    _report['exportFit'] = {
      'startMs': startMs,
      'gain': fit.gain,
      'correlation': fit.correlation,
      'residualDb': fit.residualDb,
    };
    expect(fit.correlation, greaterThan(0.999));
  });

  test('how long a big kit takes to make and to load', () {
    // eight pads of five seconds: the most one sample pad track can hold
    final big = [
      for (var i = 0; i < 8; i++) Sf2Sound(name: 'pad $i', pcm: _long(5.0), key: 36 + i),
    ];
    final watch = Stopwatch()..start();
    final bytes = buildSf2Kit(name: 'big', sounds: big);
    final buildMs = watch.elapsedMicroseconds / 1000;
    watch.reset();
    final synth = _load(bytes, effects: true);
    final loadMs = watch.elapsedMicroseconds / 1000;
    synth.noteOn(channel: 9, key: 43, velocity: 100);
    expect(_rms(_render(synth, 4096)), greaterThan(0.01));

    // a library of sixty sounds of two seconds
    final many = [
      for (var i = 0; i < 60; i++) Sf2Sound(name: 'sound $i', pcm: _knock(2.0, 100.0 + i), key: 36 + i),
    ];
    watch.reset();
    final manyBytes = buildSf2Kit(name: 'many', sounds: many);
    final manyBuildMs = watch.elapsedMicroseconds / 1000;
    watch.reset();
    _load(manyBytes, effects: true);
    final manyLoadMs = watch.elapsedMicroseconds / 1000;
    _report['timing'] = {
      'eightPads5s': {'bytes': bytes.length, 'buildMs': buildMs, 'loadMs': loadMs},
      'sixtySounds2s': {'bytes': manyBytes.length, 'buildMs': manyBuildMs, 'loadMs': manyLoadMs},
    };
  });

  test('what the writer refuses', () {
    expect(() => buildSf2Kit(name: 'x', sounds: const []), throwsArgumentError);
    expect(
      () => buildSf2Kit(
        name: 'x',
        sounds: [Sf2Sound(name: 'a', pcm: Int16List(0), key: 60)],
      ),
      throwsArgumentError,
    );
    expect(
      () => buildSf2Kit(
        name: 'x',
        sounds: [
          Sf2Sound(name: 'a', pcm: clap, key: 60),
          Sf2Sound(name: 'b', pcm: knock, key: 60),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => buildSf2Kit(
        name: 'x',
        sounds: [Sf2Sound(name: 'a', pcm: clap, key: 128)],
      ),
      throwsArgumentError,
    );
  });
}
