// ui-010 D ("내 소리"): the live kit of the user's recorded sounds. It turns
// the sounds the editor may have to play (the open song's pads and the
// library, for listening before picking) into ONE SoundFont, hands it to the
// synth, and plays a sound by its pad kind.
//
// A sound is a key of the kit. The keys are this kit's own business: the
// export render and the .sf2 export number their kits themselves.
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../audio/synth.dart';
import '../../services/observability_service.dart';
import '../music/pad_sounds.dart';
import '../music/sf2_writer.dart';
import '../state/my_sound_library.dart';

class MySoundKit {
  MySoundKit._();
  static final MySoundKit instance = MySoundKit._();

  /// The key of the sound that is being made (heard before it is kept).
  static const int previewKey = 127;

  final SynthEngine _engine = SynthEngine();

  // what the kit holds now: sound id → key
  Map<String, int> _keys = const {};
  Set<String> _ids = const {};
  Int16List? _preview;
  // samples by id (a sound file never changes)
  final Map<String, Int16List> _pcm = {};
  // the latest rebuild (ui-022 A: the Android engine loads a kit in the
  // background; an older one that ends later changes nothing)
  int _gen = 0;
  // ids a pad asked for that the kit does not hold (said once each)
  final Set<String> _missed = {};

  /// Tests: the kit the engine was last asked to load is in use.
  @visibleForTesting
  Future<void> get debugSettled => _settled;
  Future<void> _settled = Future<void>.value();

  /// Tests / QA: every sound the kit is asked to play (a pad kind, or
  /// "preview"), whether or not a synth plays it.
  @visibleForTesting
  static void Function(String what, int channel, int velocity)? debugOnPlay;

  /// The ids the kit holds, for tests.
  @visibleForTesting
  Set<String> get debugIds => _keys.keys.toSet();

  @visibleForTesting
  void debugReset() {
    _keys = const {};
    _ids = const {};
    _preview = null;
    _pcm.clear();
    _gen++;
    _missed.clear();
    _settled = Future<void>.value();
  }

  /// The kit holds exactly the sounds [ids] (those whose file can be read),
  /// most [kMySoundLibraryMax] + a few: the first 127 by [ids]' order.
  void setSounds(Iterable<String> ids) {
    final next = <String>{...ids};
    if (setEquals(next, _ids)) return;
    _ids = next;
    _rebuild();
  }

  /// The sound being made, on [previewKey] (null: none).
  void setPreview(Int16List? pcm) {
    if (pcm == null && _preview == null) return;
    _preview = pcm == null || pcm.isEmpty ? null : pcm;
    _rebuild();
  }

  void _rebuild() {
    final keys = <String, int>{};
    final sounds = <Sf2Sound>[];
    for (final id in _ids) {
      if (sounds.length >= previewKey) break;
      final pcm = _pcm[id] ??= MySoundLibrary.instance.read(id) ?? Int16List(0);
      if (pcm.isEmpty) {
        _pcm.remove(id); // missing now; it may be there the next time
        continue;
      }
      keys[id] = sounds.length;
      sounds.add(Sf2Sound(name: id, pcm: pcm, key: sounds.length));
    }
    final preview = _preview;
    if (preview != null) sounds.add(Sf2Sound(name: 'preview', pcm: preview, key: previewKey));
    final gen = ++_gen;
    void failed(Object e, StackTrace st) {
      // the previous kit keeps playing with its own keys
      debugPrint('[mysound] kit rebuild failed: $e');
      ObservabilityService.instance.report('audio', e, st, hint: 'pad kit');
    }

    void loaded() {
      if (gen != _gen) return; // a later kit is on its way
      _keys = keys;
      _missed.clear();
      debugPrint('[mysound] kit loaded: ${keys.length} sounds');
    }

    try {
      final swap = _engine.setPadKit(
        sounds.isEmpty ? null : buildSf2Kit(name: 'HumTrack', sounds: sounds),
      );
      if (swap is Future<void>) {
        // (Android: the old kit and its keys play until the new one is in)
        _settled = swap.then((_) => loaded(), onError: failed);
      } else {
        loaded();
      }
    } catch (e, st) {
      failed(e, st);
    }
    _pcm.removeWhere((id, _) => !_ids.contains(id));
  }

  /// Whether the kit can play [kind] right now.
  bool has(String kind) => isMySoundKind(kind) && _keys.containsKey(mySoundIdOf(kind));

  /// Play the recorded sound of pad [kind] on [channel]. False when the kit
  /// does not hold it (its file is gone).
  bool play(String kind, {required int channel, required int velocity}) {
    debugOnPlay?.call(kind, channel, velocity);
    final id = mySoundIdOf(kind);
    final key = _keys[id];
    if (key == null) {
      if (_missed.add(id)) debugPrint('[mysound] not in kit: $id');
      return false;
    }
    _engine.padNoteOn(channel: channel, key: key, velocity: velocity);
    return true;
  }

  /// Play the sound that is being made (on the metronome's channel: no
  /// track's pan applies to it).
  void playPreview({int velocity = 110}) {
    debugOnPlay?.call('preview', SynthEngine.clickChannel, velocity);
    if (_preview == null) return;
    _engine.padNoteOn(channel: SynthEngine.clickChannel, key: previewKey, velocity: velocity);
  }
}
