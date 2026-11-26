// ui-008 F.1 (docs/specs/ui/ui-008-arrange-view.md): the names the desktop
// track rows show. A track the user renamed keeps that name; the others read
// as their kind (Melody, Bass, Drums, Sample Pad, Vocal, Instrument), numbered
// from the second of a kind in track-list order. The saved track ids and
// types are not changed: an old song's Melody Fill reads "Melody 2", an Audio
// lane "Vocal 2".
import 'theory.dart';

enum TrackNameKind { melody, bass, drums, samplePad, vocal, instrument }

/// The kind [m] is named after.
TrackNameKind trackNameKind(TrackMeta m) {
  // a guitar input lane is stored as an audio extra with this id prefix
  if (m.id == kGuitarInputTrack.id ||
      m.id.startsWith('${kGuitarInputTrack.id}_x')) {
    return TrackNameKind.instrument;
  }
  return switch (m.kind) {
    TrackKind.vocal => TrackNameKind.vocal,
    TrackKind.bass => TrackNameKind.bass,
    TrackKind.drums =>
      m.decoration ? TrackNameKind.samplePad : TrackNameKind.drums,
    TrackKind.pitched => TrackNameKind.melody,
  };
}

/// Track id -> shown name for [tracks] (in track-list order). [custom] holds
/// the names the user typed (blank = none); [kindName] is the localized kind.
/// Every track of a kind counts for the numbering, renamed or not, so the
/// other tracks keep their numbers when one is renamed.
Map<String, String> trackDisplayNames(
  List<TrackMeta> tracks,
  Map<String, String> custom,
  String Function(TrackNameKind kind) kindName,
) {
  final seen = <TrackNameKind, int>{};
  final names = <String, String>{};
  for (final m in tracks) {
    final kind = trackNameKind(m);
    final n = seen[kind] = (seen[kind] ?? 0) + 1;
    final own = custom[m.id]?.trim() ?? '';
    names[m.id] =
        own.isNotEmpty
            ? own
            : n == 1
            ? kindName(kind)
            : '${kindName(kind)} $n';
  }
  return names;
}
