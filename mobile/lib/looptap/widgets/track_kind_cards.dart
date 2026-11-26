// ui-008 F.7 (docs/specs/ui/ui-008-arrange-view.md): the desktop "which track
// do you want to add?" window: one card per track kind, with an icon, the
// name and one line about it. Melody Fill and Audio are not offered any more
// (existing ones still open). The cards are their own widget so the empty
// editor (WO-01) can show the same ones.
import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../music/theory.dart';
import '../music/track_names.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import 'sheets/lt_modal.dart';

/// The localized name of a track kind.
String trackKindLabel(L10n l, TrackNameKind kind) => switch (kind) {
  TrackNameKind.melody => l.trackKindMelody,
  TrackNameKind.bass => l.trackKindBass,
  TrackNameKind.drums => l.trackKindDrums,
  TrackNameKind.samplePad => l.trackKindSamplePad,
  TrackNameKind.vocal => l.trackKindVocal,
  TrackNameKind.instrument => l.trackKindInstrument,
};

/// One card: [type] is what the editor's add-track takes.
class TrackKindChoice {
  const TrackKindChoice(this.kind, this.type, this.icon, this.color, this.description);
  final TrackNameKind kind;
  final String type;
  final IconData icon;
  final Color color;
  final String description;
}

/// The kinds that can be added. Instrument recording is Windows-only for now
/// (the guitar input engine).
List<TrackKindChoice> trackKindChoices(L10n l, {bool? instrument}) {
  TrackMeta base(String id) => kTracks.firstWhere((t) => t.id == id);
  return [
    TrackKindChoice(TrackNameKind.melody, 'melody', base('melody').icon, base('melody').color, l.addTrackDescMelody),
    TrackKindChoice(TrackNameKind.bass, 'bass', base('bass').icon, base('bass').color, l.addTrackDescBass),
    TrackKindChoice(TrackNameKind.drums, 'drums', base('drums').icon, base('drums').color, l.addTrackDescDrums),
    TrackKindChoice(TrackNameKind.samplePad, 'beatDec', Icons.apps, base('beatDec').color, l.addTrackDescSamplePad),
    TrackKindChoice(TrackNameKind.vocal, 'vocal', base('vocal').icon, base('vocal').color, l.addTrackDescVocal),
    if (instrument ?? Platform.isWindows)
      TrackKindChoice(TrackNameKind.instrument, kGuitarInputTrack.id, Icons.cable, kAudioTrack.color, l.addTrackDescInstrument),
  ];
}

/// The cards, three to a row (two when narrow). [onPick] gets the type.
class TrackKindCards extends StatelessWidget {
  const TrackKindCards({super.key, required this.onPick, this.instrument});
  final ValueChanged<String> onPick;

  /// Null = by platform.
  final bool? instrument;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final choices = trackKindChoices(l, instrument: instrument);
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 10.0;
        final columns = c.maxWidth >= 520 ? 3 : 2;
        final width = (c.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final choice in choices)
              SizedBox(
                width: width,
                child: Material(
                  color: LT.surface2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(LTRadius.card),
                    side: const BorderSide(color: LT.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('add-track-${choice.type}'),
                    onTap: () => onPick(choice.type),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Ms(choice.icon, size: 26, color: choice.color),
                          const SizedBox(height: 10),
                          Text(
                            trackKindLabel(l, choice.kind),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            choice.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.inter(size: 12, color: LT.t2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The add-track window. Returns the picked type, or null when closed.
Future<String?> showAddTrackCards(BuildContext context) {
  return showLtModal<String>(
    context,
    width: 660,
    child: Builder(
      builder: (context) {
        final l = L10n.of(context);
        return Column(
          key: const ValueKey('add-track-cards'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.addTrackTitleDesktop,
                    style: LTType.inter(size: 18, weight: FontWeight.w800, color: LT.t1),
                  ),
                ),
                IconBtn(
                  key: const ValueKey('add-track-close'),
                  icon: LtIcons.close,
                  tooltip: l.close,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TrackKindCards(onPick: (type) => Navigator.of(context).pop(type)),
          ],
        );
      },
    ),
  );
}
