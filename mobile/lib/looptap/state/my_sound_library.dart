// ui-010 D ("내 소리"): the library of the sounds the user recorded for the
// sample pads. One folder, <Documents>/looptap/mysounds:
//
//   index.json     the sounds the library lists (id, name, length, made at)
//   <id>.wav       what a pad plays: mono, 44.1 kHz, 16 bit. Never rewritten.
//   <id>.src.wav   the recording it was made from (for "change it again";
//                  the values it was made with are in the index)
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
  MySound({required this.id, required this.name, required this.ms, required this.madeAt, this.edit});
  final String id;
  String name;

  /// Its length, in milliseconds.
  final int ms;
  final DateTime madeAt;

  /// The values it was made with from its recording (music/my_sound_edit.dart),
  /// as stored; null for a sound that came without them.
  final Map<String, dynamic>? edit;

  String get kind => mySoundKind(id);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'ms': ms,
    'at': madeAt.millisecondsSinceEpoch,
    if (edit != null) 'edit': edit,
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
      edit: j['edit'] is Map ? (j['edit'] as Map).cast<String, dynamic>() : null,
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
  Int16List? read(String id) => _readWav(pathOf(id), id);

  /// The recording sound [id] was made from, or null when it was not kept.
  Int16List? readSource(String id) => isMySoundId(id) ? _readWav(_sourcePathOf(id), id) : null;

  Int16List? _readWav(String? path, String id) {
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
    _replace(tmp, target.path);
  }

  /// Puts [tmp] in the place of [path]. Windows refuses the rename while
  /// another program holds the file for a moment (a virus scanner, the
  /// search indexer): try again a few times before giving up, as the song
  /// saver does (atomic_json.dart).
  static void _replace(File tmp, String path) {
    for (var attempt = 0; ; attempt++) {
      try {
        tmp.renameSync(path);
        return;
      } on FileSystemException {
        if (attempt >= 8) rethrow;
        sleep(Duration(milliseconds: 15 * (attempt + 1)));
      }
    }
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
  /// is the recording it was made from, with the values [edit]. Throws
  /// [MySoundException].
  MySound add({
    required String name,
    required Int16List pcm,
    Int16List? source,
    Map<String, dynamic>? edit,
  }) {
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
      edit: edit,
    );
    final written = <File>[];
    try {
      Directory(dir).createSync(recursive: true);
      void write(String path, Int16List data) {
        final tmp = File('$path.tmp');
        written.add(tmp);
        tmp.writeAsBytesSync(wavOfPcm16(data), flush: true);
        _replace(tmp, path);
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

  /// Give sound [id] another name.
  void rename(String id, String name) {
    final sound = byId(id);
    final next = name.trim();
    if (sound == null || next.isEmpty || next == sound.name) return;
    final before = sound.name;
    sound.name = next;
    try {
      _save();
    } catch (e) {
      sound.name = before;
      throw MySoundException(MySoundProblem.storage, '$e');
    }
    PadSoundNames.learn({sound.kind: next});
    notifyListeners();
  }

  /// "Change it again": sound [id]'s place in the list goes to a NEW sound
  /// (a new id: a sound's audio never changes) made of [pcm] with the values
  /// [edit]; its name and its recording move over. The old audio goes unless
  /// [keepOldFile] (a song still plays it). Throws [MySoundException].
  MySound replace(
    String id, {
    required Int16List pcm,
    required Map<String, dynamic> edit,
    required bool keepOldFile,
  }) {
    _load();
    final at = _sounds.indexWhere((s) => s.id == id);
    final dir = _dir;
    if (at < 0 || dir == null || pcm.isEmpty) {
      throw const MySoundException(MySoundProblem.storage, 'no such sound');
    }
    final old = _sounds[at];
    final next = MySound(
      id: _newId(),
      name: old.name,
      ms: soundMs(pcm.length),
      madeAt: old.madeAt,
      edit: edit,
    );
    final file = File('$dir/${next.id}.wav');
    final oldSource = File('$dir/$id.src.wav'), newSource = File('$dir/${next.id}.src.wav');
    try {
      final tmp = File('${file.path}.tmp')..writeAsBytesSync(wavOfPcm16(pcm), flush: true);
      _replace(tmp, file.path);
      // a sound without a recording (it came with a backup): what it was
      // until now is its recording from here on
      if (oldSource.existsSync()) {
        oldSource.copySync(newSource.path);
      } else if (File('$dir/$id.wav').existsSync()) {
        File('$dir/$id.wav').copySync(newSource.path);
      }
      _sounds[at] = next;
      _save();
    } catch (e) {
      _sounds[at] = old;
      for (final f in [file, newSource, File('${file.path}.tmp')]) {
        try {
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }
      throw MySoundException(MySoundProblem.storage, '$e');
    }
    for (final f in [oldSource, if (!keepOldFile) File('$dir/$id.wav')]) {
      try {
        if (f.existsSync()) f.deleteSync();
      } catch (e) {
        debugPrint('[mysound] delete ${f.path} failed: $e');
      }
    }
    PadSoundNames.learn({next.kind: next.name});
    notifyListeners();
    return next;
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
