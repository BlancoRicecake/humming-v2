// harmony-001: chord stamp kind + inversion picker. The choice is saved in
// LoopPrefs (app preference, not song data).
import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';

import '../../music/theory.dart';
import '../../state/loop_prefs.dart';

/// Opens the picker. [chromatic] = the song has no 7-note scale, so the
/// Diatonic kinds are disabled (the stamp then uses Major).
Future<void> showChordTypeSheet(
  BuildContext context, {
  required bool chromatic,
}) async {
  final prefs = LoopPrefs.instance;
  await showModalBottomSheet<void>(
    context: context,
    // (ui-021: scrolls when the screen is short: on a landscape phone the
    // inversions were cut off)
    isScrollControlled: true,
    builder:
        (context) => StatefulBuilder(
          builder: (context, setSheet) {
            final current = ChordType.byName(prefs.chordType.value);
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(L10n.of(context).chordSheetTitle),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in ChordType.values)
                        ChoiceChip(
                          key: ValueKey('chord-type-${t.name}'),
                          label: Text(t.label(L10n.of(context))),
                          selected:
                              effectiveChordType(
                                current,
                                chromatic ? 'chromatic' : 'major',
                              ) ==
                              t,
                          onSelected:
                              chromatic && t.diatonic
                                  ? null
                                  : (_) {
                                    prefs.setChord(type: t.name);
                                    setSheet(() {});
                                  },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(L10n.of(context).chordSheetInversion),
                  const SizedBox(height: 6),
                  SegmentedButton<int>(
                    key: const ValueKey('chord-inversion'),
                    segments: const [
                      ButtonSegment(value: 0, label: Text('0')),
                      ButtonSegment(value: 1, label: Text('1')),
                      ButtonSegment(value: 2, label: Text('2')),
                    ],
                    selected: {prefs.chordInversion.value},
                    onSelectionChanged: (v) {
                      prefs.setChord(inversion: v.first);
                      setSheet(() {});
                    },
                  ),
                ],
              ),
            );
          },
        ),
  );
}
