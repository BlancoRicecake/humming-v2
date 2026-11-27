// ui-010 D ("내 소리"): the library of the sounds the user recorded for the
// sample pads. One folder, <Documents>/looptap/mysounds:
//
//   index.json     the sounds the library lists (id, name, length, made at)
//   <id>.wav       what a pad plays: mono, 44.1 kHz, 16 bit. Never rewritten.
//   <id>.src.wav   the recording it was made from (for "change it again")
//
// A song names the sounds its pads use (Song.padSounds), and a sound file is
// kept for as long as a song uses it: deleting a sound from the library takes
// it out of the list, not out of the songs. Nothing here is cleaned up
// automatically.
//
// The files are small (five seconds is 441 KB), so this reads and writes
// them synchronously.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../music/pad_sounds.dart';
import '../music/wav_codec.dart';
import 'loop_storage.dart';

class MySound {
  MySound({required this.id, required this.name, required this.ms, required this.madeAt});
  final String id;
  String name;

  /// Its length, in milliseconds.
  final int ms;
  final DateTime madeAt;

  String get kind => mySoundKind(id);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'ms': ms,
    'at': madeAt.millisecondsSinceEpoch,
  };

  static MySound? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], name = j['name'], ms = j['ms'], at = j['at'];
    if (id is! String || !isMySoundId(id) || name is! String || ms is! num) return null;
    return MySound(
      id: id,
      name: name,
      ms: ms.toInt(),
      madeAt: DateTime.fromMillisecondsSinceEpoch(at is num ? at.toInt() : 0),
    );
  }
}

/// Why a sound could not be added.
enum MySoundProblem { full, storage }

class MySoundException implements Exception {
  const MySoundException(this.problem, [this.detail = '']);
  final MySoundProblem problem;
  final String detail;
  @override
  String toString() => 'MySoundException(${problem.name}${detail.isEmpty ? '' : ', $detail'})';
}

class MySoundLibrary extends ChangeNotifier {
  MySoundLibrary._();
  static final MySoundLibrary instance = MySoundLibrary._();

  final List<MySound> _sounds = [];
  String? _loadedFrom;
  Directory? _debugFolder;
  final math.Random _random = math.Random();

  /// Tests / QA: keep the library in [folder] (null: the real place again).
  @visibleForTesting
  void debugUseFolder(Directory? folder) {
    _debugFolder = folder;
    _loadedFrom = null;
    _sounds.clear();
  }

  String? get _dir => _debugFolder?.path ?? LoopStorage.padSoundsDir;

  /// The newest first. Empty until the Documents folder is known.
  List<MySound> get sounds {
    _load();
    return List.unmodifiable(_sounds);
  }

  bool get full => sounds.length >= kMySoundLibraryMax;

  MySound? byId(String id) {
    _load();
    for (final s in _sounds) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// The file a pad with sound [id] plays, or null while the folder is not
  /// known. The file may not exist.
  String? pathOf(String id) {
    final dir = _dir;
    return dir == null || !isMySoundId(id) ? null : '$dir/$id.wav';
  }

  String? _sourcePathOf(String id) {
    final dir = _dir;
    return dir == null ? null : '$dir/$id.src.wav';
  }

  bool hasFile(String id) {
    final path = pathOf(id);
    return path != null && File(path).existsSync();
  }

  /// The samples of sound [id], or null when its file is missing or is not a
  /// WAV. Any rate is brought to [kMySoundRate].
  Int16List? read(String id) {
    final path = pathOf(id);
    if (path == null) return null;
    try {
      final f = File(path);
      if (!f.existsSync()) return null;
      final wav = parseWav(f.readAsBytesSync());
      if (wav == null || wav.samples.isEmpty) return null;
      final samples =
          wav.sampleRate == kMySoundRate
              ? wav.samples
              : resampleLinear(wav.samples, wav.sampleRate, kMySoundRate);
      return pcm16Of(samples);
    } catch (e) {
      debugPrint('[mysound] read $id failed: $e');
      return null;
    }
  }

  void _load() {
    final dir = _dir;
    if (dir == null || _loadedFrom == dir) return;
    _loadedFrom = dir;
    _sounds.clear();
    try {
      final f = File('$dir/index.json');
      if (!f.existsSync()) return;
      final j = jsonDecode(f.readAsStringSync());
      final list = j is Map ? j['sounds'] : null;
      if (list is! List) return;
      final seen = <String>{};
      for (final e in list) {
        final s = MySound.fromJson(e);
        if (s != null && seen.add(s.id)) _sounds.add(s);
      }
      PadSoundNames.learn({for (final s in _sounds) s.kind: s.name});
    } catch (e) {
      // an unreadable index hides the list; the sound files stay, and the
      // songs that use them still play
      debugPrint('[mysound] index unreadable: $e');
    }
  }

  void _save() {
    final dir = _dir;
    if (dir == null) throw const MySoundException(MySoundProblem.storage, 'no folder');
    Directory(dir).createSync(recursive: true);
    final target = File('$dir/index.json');
    final tmp = File('$dir/index.json.tmp');
    tmp.writeAsStringSync(
      jsonEncode({'v': 1, 'sounds': [for (final s in _sounds) s.toJson()]}),
      flush: true,
    );
    tmp.renameSync(target.path);
  }

  String _newId() {
    final dir = _dir;
    for (;;) {
      final id =
          '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
          '${_random.nextInt(36 * 36).toRadixString(36).padLeft(2, '0')}';
      if (dir == null || !File('$dir/$id.wav').existsSync()) return id;
    }
  }

  /// "내 소리 3": [base] with the first number no sound of the library has.
  String nextName(String base) {
    final names = {for (final s in sounds) s.name};
    for (var n = 1; ; n++) {
      final name = '$base $n';
      if (!names.contains(name)) return name;
    }
  }

  /// Keep [pcm] (mono, [kMySoundRate]) as a new sound named [name]; [source]
  /// is the recording it was cut from. Throws [MySoundException].
  MySound add({required String name, required Int16List pcm, Int16List? source}) {
    _load();
    if (_sounds.length >= kMySoundLibraryMax) throw const MySoundException(MySoundProblem.full);
    final dir = _dir;
    if (dir == null || pcm.isEmpty) throw const MySoundException(MySoundProblem.storage, 'no folder');
    final id = _newId();
    final sound = MySound(
      id: id,
      name: name.trim().isEmpty ? id : name.trim(),
      ms: soundMs(pcm.length),
      madeAt: DateTime.now(),
    );
    final written = <File>[];
    try {
      Directory(dir).createSync(recursive: true);
      void write(String path, Int16List data) {
        final tmp = File('$path.tmp');
        written.add(tmp);
        tmp.writeAsBytesSync(wavOfPcm16(data), flush: true);
        tmp.renameSync(path);
        written.add(File(path));
      }

      write('$dir/$id.wav', pcm);
      if (source != null && source.isNotEmpty) write('$dir/$id.src.wav', source);
      _sounds.insert(0, sound);
      _save();
    } catch (e) {
      _sounds.remove(sound);
      for (final f in written) {
        try {
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }
      if (e is MySoundException) rethrow;
      throw MySoundException(MySoundProblem.storage, '$e');
    }
    PadSoundNames.learn({sound.kind: sound.name});
    notifyListeners();
    return sound;
  }

  /// List a sound whose file is already here (a song or a backup brought
  /// it) under [name]. False when there is no such file, the library is full
  /// or it is listed already.
  bool adopt(String id, String name) {
    _load();
    if (byId(id) != null || _sounds.length >= kMySoundLibraryMax) return false;
    final pcm = read(id);
    if (pcm == null) return false;
    final sound = MySound(id: id, name: name, ms: soundMs(pcm.length), madeAt: DateTime.now());
    _sounds.insert(0, sound);
    try {
      _save();
    } catch (e) {
      _sounds.remove(sound);
      debugPrint('[mysound] adopt $id failed: $e');
      return false;
    }
    PadSoundNames.learn({sound.kind: sound.name});
    notifyListeners();
    return true;
  }

  /// Take sound [id] out of the list. Its audio goes too unless [keepFile]:
  /// pass true while a song still plays it.
  void remove(String id, {required bool keepFile}) {
    _load();
    final at = _sounds.indexWhere((s) => s.id == id);
    if (at < 0) return;
    final sound = _sounds.removeAt(at);
    try {
      _save();
    } catch (e) {
      _sounds.insert(at, sound);
      throw MySoundException(MySoundProblem.storage, '$e');
    }
    for (final path in [if (!keepFile) pathOf(id), _sourcePathOf(id)]) {
      try {
        if (path != null && File(path).existsSync()) File(path).deleteSync();
      } catch (e) {
        debugPrint('[mysound] delete $path failed: $e');
      }
    }
    notifyListeners();
  }
}
