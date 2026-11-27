// ui-010 D-2 ("내 소리", 파일에서): a sound file as the samples of a pad
// sound. A 16-bit WAV is read here; an MP3 goes through the decoder that
// ships with Windows (music/mp3_encoder.dart). Any length up to the first
// five seconds, any rate, stereo folded to mono.
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import 'mp3_encoder.dart';
import 'pad_sounds.dart';
import 'wav_codec.dart';

/// A file larger than this is not opened (five seconds of anything is far
/// smaller; a whole album as one WAV is not a pad sound).
const int kSoundFileMaxBytes = 200 * 1024 * 1024;

class SoundFile {
  const SoundFile({required this.pcm, required this.cut, required this.name});

  /// Mono, [kMySoundRate], at most [kMySoundMaxMs] long.
  final Int16List pcm;

  /// The file was longer: only its first five seconds were taken.
  final bool cut;

  /// The file's name without its folder and extension.
  final String name;
}

/// The windows outside the app, replaceable (tests and QA never open one).
class MySoundHost {
  MySoundHost._();

  /// A sound file to open: its path, or null when the window was cancelled.
  /// [typeLabel]: the name of the file type in the window.
  static Future<String?> Function(String typeLabel) pickAudio = _pickAudio;

  static void reset() => pickAudio = _pickAudio;

  static Future<String?> _pickAudio(String typeLabel) async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: typeLabel, extensions: [if (Mp3Encoder.supported) 'mp3', 'wav']),
      ],
    );
    return file?.path;
  }
}

String _baseName(String path) {
  final name = path.split(RegExp(r'[\\/]')).last;
  final dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(0, dot) : name;
}

/// The sound of the file at [path]. Throws [FormatException] when it is not
/// a 16-bit WAV or an MP3 this PC can read, or holds no audio.
Future<SoundFile> readSoundFile(String path) async {
  final file = File(path);
  if (!file.existsSync()) throw const FormatException('no such file');
  if (file.lengthSync() > kSoundFileMaxBytes) throw const FormatException('too large');
  final Uint8List wavBytes;
  if (path.toLowerCase().endsWith('.mp3')) {
    final tmp = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'humtrack_padsound_${DateTime.now().microsecondsSinceEpoch}.wav',
    );
    try {
      // a little more than is kept, so "longer than five seconds" is known
      await Mp3Encoder.decodeFile(path, tmp.path, maxSeconds: kMySoundMaxMs ~/ 1000 + 1);
      wavBytes = tmp.readAsBytesSync();
    } on Mp3Exception catch (e) {
      throw FormatException('mp3: $e');
    } finally {
      try {
        if (tmp.existsSync()) tmp.deleteSync();
      } catch (e) {
        debugPrint('[mysound] temp file left: $e');
      }
    }
  } else {
    wavBytes = file.readAsBytesSync();
  }
  final wav = parseWav(wavBytes);
  if (wav == null || wav.samples.isEmpty) throw const FormatException('not a 16-bit WAV');
  // cut before resampling: a long file is not resampled whole
  final sourceMax = (wav.sampleRate * kMySoundMaxMs / 1000).round();
  final cut = wav.samples.length > sourceMax;
  final head = cut ? Float32List.sublistView(wav.samples, 0, sourceMax) : wav.samples;
  final samples =
      wav.sampleRate == kMySoundRate ? head : resampleLinear(head, wav.sampleRate, kMySoundRate);
  final max = kMySoundRate * kMySoundMaxMs ~/ 1000;
  return SoundFile(
    pcm: pcm16Of(samples.length > max ? Float32List.sublistView(samples, 0, max) : samples),
    cut: cut,
    name: _baseName(path),
  );
}
