// ui-012 (docs/specs/ui/ui-012-desktop-export.md): WAV → MP3 on Windows,
// through the encoder that ships with Windows (windows/runner/
// mp3_encoder.cpp, humtrack_mp3.dll). The encode blocks, so it runs in a
// background isolate; this isolate polls the progress and can cancel.
import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import 'export_job.dart';

/// Why an MP3 could not be made.
enum Mp3Problem {
  /// Not on Windows, or the DLL is missing.
  unavailable,

  /// This PC has no MP3 encoder (e.g. Windows N without the media pack).
  noEncoder,

  /// The WAV could not be read, or the encoder failed.
  failed,
}

class Mp3Exception implements Exception {
  const Mp3Exception(this.problem, [this.detail = '']);
  final Mp3Problem problem;
  final String detail;
  @override
  String toString() => 'Mp3Exception(${problem.name}${detail.isEmpty ? '' : ', $detail'})';
}

/// The fixed quality of every MP3 export.
const int kMp3Kbps = 192;

typedef Mp3EncodeFn =
    Future<void> Function(String wavPath, String mp3Path, {ExportJob? job, double from, double to});

typedef Mp3DecodeFn = Future<void> Function(String mp3Path, String wavPath, {int maxSeconds});

class Mp3Encoder {
  /// Tests / QA: something else than the DLL makes the file.
  @visibleForTesting
  static Mp3EncodeFn? debugEncode;

  /// MP3 is offered at all (the choice is hidden elsewhere).
  static bool get supported => debugEncode != null || (!kIsWeb && Platform.isWindows);

  static String get _dllPath =>
      '${File(Platform.resolvedExecutable).parent.path}\\humtrack_mp3.dll';

  /// Turn the 16-bit PCM WAV at [wavPath] into an MP3 at [mp3Path]
  /// ([kMp3Kbps]). [job] gets the progress ([from]…[to]) and can cancel;
  /// a cancelled or failed encode leaves no file. Throws [Mp3Exception] or
  /// [ExportCancelled].
  static Future<void> encodeFile(
    String wavPath,
    String mp3Path, {
    ExportJob? job,
    double from = 0,
    double to = 1,
  }) async {
    final override = debugEncode;
    if (override != null) {
      return override(wavPath, mp3Path, job: job, from: from, to: to);
    }
    if (kIsWeb || !Platform.isWindows) throw const Mp3Exception(Mp3Problem.unavailable);
    job?.check();
    final dll = _dllPath;
    final _Mp3Lib lib;
    try {
      lib = _Mp3Lib(DynamicLibrary.open(dll));
    } catch (e) {
      throw Mp3Exception(Mp3Problem.unavailable, '$e');
    }
    void stop() => lib.cancel();
    job?.onCancel(stop);
    final poll = Timer.periodic(const Duration(milliseconds: 80), (_) {
      job?.report(lib.progress() / 1000, from: from, to: to);
    });
    try {
      final code = await _encodeInBackground(dll, wavPath, mp3Path, kMp3Kbps);
      switch (code) {
        case 0:
          job?.report(1, from: from, to: to);
        case 1:
          throw const ExportCancelled();
        case 3:
          throw Mp3Exception(Mp3Problem.noEncoder, 'hr=0x${_hex(lib.hresult())}');
        default:
          throw Mp3Exception(Mp3Problem.failed, 'code=$code hr=0x${_hex(lib.hresult())}');
      }
    } finally {
      poll.cancel();
      job?.removeOnCancel(stop);
    }
  }

  /// Tests / QA: something else than the DLL reads the MP3.
  @visibleForTesting
  static Mp3DecodeFn? debugDecode;

  /// ui-010 D-2: the first [maxSeconds] of the MP3 at [mp3Path] as a 16-bit
  /// PCM WAV at [wavPath], through the decoder that ships with Windows.
  /// Throws [Mp3Exception] (and leaves no file).
  static Future<void> decodeFile(String mp3Path, String wavPath, {int maxSeconds = 30}) async {
    final override = debugDecode;
    if (override != null) return override(mp3Path, wavPath, maxSeconds: maxSeconds);
    if (kIsWeb || !Platform.isWindows) throw const Mp3Exception(Mp3Problem.unavailable);
    final dll = _dllPath;
    final List<int> result;
    try {
      result = await _decodeInBackground(dll, mp3Path, wavPath, maxSeconds);
    } catch (e) {
      throw Mp3Exception(Mp3Problem.unavailable, '$e');
    }
    if (result[0] != 0) {
      throw Mp3Exception(Mp3Problem.failed, 'code=${result[0]} hr=0x${_hex(result[1])}');
    }
  }

  /// Whether this PC's Windows offers an MP3 encoder (false elsewhere).
  static Future<bool> encoderPresent() async {
    if (debugEncode != null) return true;
    if (kIsWeb || !Platform.isWindows) return false;
    final dll = _dllPath;
    try {
      return await Isolate.run(() => _Mp3Lib(DynamicLibrary.open(dll)).available() == 1);
    } catch (_) {
      return false;
    }
  }
}

/// The blocking encode on another isolate. A function of its own on purpose:
/// the closure sent over must hold only these strings (a closure made inside
/// [Mp3Encoder.encodeFile] would drag the open library along, which cannot
/// be sent).
Future<int> _encodeInBackground(String dll, String wavPath, String mp3Path, int kbps) =>
    Isolate.run(() => _encodeBlocking(dll, wavPath, mp3Path, kbps));

/// The blocking decode on another isolate: [code, hresult]. A function of
/// its own for the same reason as [_encodeInBackground].
Future<List<int>> _decodeInBackground(String dll, String mp3Path, String wavPath, int maxSeconds) =>
    Isolate.run(() => _decodeBlocking(dll, mp3Path, wavPath, maxSeconds));

List<int> _decodeBlocking(String dll, String mp3Path, String wavPath, int maxSeconds) {
  final lib = _Mp3Lib(DynamicLibrary.open(dll));
  final capacity = lib.capacity();
  if (!_put(lib.inPath(), capacity, mp3Path) || !_put(lib.outPath(), capacity, wavPath)) {
    return [4, 0];
  }
  final code = lib.decode(maxSeconds);
  return [code, lib.hresult()];
}

String _hex(int hr) => (hr & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0');

int _encodeBlocking(String dll, String wavPath, String mp3Path, int kbps) {
  final lib = _Mp3Lib(DynamicLibrary.open(dll));
  final capacity = lib.capacity();
  if (!_put(lib.inPath(), capacity, wavPath) || !_put(lib.outPath(), capacity, mp3Path)) return 4;
  return lib.encode(kbps);
}

/// [text] as zero-terminated UTF-16 into the DLL's own buffer.
bool _put(Pointer<Uint16> buffer, int capacity, String text) {
  final units = text.codeUnits;
  if (units.length + 1 > capacity) return false;
  final view = buffer.asTypedList(units.length + 1);
  view.setAll(0, units);
  view[units.length] = 0;
  return true;
}

class _Mp3Lib {
  _Mp3Lib(this._lib);
  final DynamicLibrary _lib;

  late final inPath = _lib
      .lookupFunction<Pointer<Uint16> Function(), Pointer<Uint16> Function()>('ht_mp3_in');
  late final outPath = _lib
      .lookupFunction<Pointer<Uint16> Function(), Pointer<Uint16> Function()>('ht_mp3_out');
  late final capacity = _lib.lookupFunction<Int32 Function(), int Function()>(
    'ht_mp3_path_capacity',
  );
  late final progress = _lib.lookupFunction<Int32 Function(), int Function()>('ht_mp3_progress');
  late final cancel = _lib.lookupFunction<Void Function(), void Function()>('ht_mp3_cancel');
  late final hresult = _lib.lookupFunction<Int32 Function(), int Function()>('ht_mp3_hresult');
  late final available = _lib.lookupFunction<Int32 Function(), int Function()>(
    'ht_mp3_available',
  );
  late final encode = _lib.lookupFunction<Int32 Function(Int32), int Function(int)>(
    'ht_mp3_encode',
  );
  late final decode = _lib.lookupFunction<Int32 Function(Int32), int Function(int)>(
    'ht_mp3_decode',
  );
}
