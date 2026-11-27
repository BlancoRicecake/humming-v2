// ui-010 D-3 ("내 소리", 내보내기): the recorded sounds as a SoundFont for
// another program. One instrument (bank 0, program 0), every sound on its
// own key from C1 up, at its own pitch and length.
import 'dart:typed_data';

import '../state/my_sound_library.dart';
import 'pad_sounds.dart';
import 'sf2_writer.dart';

/// The name of the kit's one instrument inside the file. Plain ASCII on
/// purpose: SoundFont names are single-byte text, and most programs show
/// anything else as broken characters. (A sound keeps the name the user gave
/// it; a name in Korean may read wrong elsewhere.)
const String kExportKitName = 'HumTrack My Sounds';

/// The kit of [keys] (pad kind → key): each sound read from the library and
/// named [nameOf] its kind. Kinds whose audio is gone are left out; null
/// when none is left.
Uint8List? buildExportKit(
  Map<String, int> keys, {
  required String Function(String kind) nameOf,
  String name = kExportKitName,
}) {
  final sounds = <Sf2Sound>[];
  for (final e in keys.entries) {
    final pcm = MySoundLibrary.instance.read(mySoundIdOf(e.key));
    if (pcm == null) continue;
    sounds.add(Sf2Sound(name: nameOf(e.key), pcm: pcm, key: e.value));
  }
  if (sounds.isEmpty) return null;
  return buildSf2Kit(name: name, sounds: sounds, bank: 0, program: 0);
}

/// The whole library as a kit, in the list's order.
Uint8List? buildLibraryKit() {
  final sounds = MySoundLibrary.instance.sounds;
  final names = {for (final s in sounds) s.kind: s.name};
  return buildExportKit(
    exportPadKeys([for (final s in sounds) s.kind]),
    nameOf: (kind) => names[kind] ?? kind,
  );
}
