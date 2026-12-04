// LoopTap — Drums surface (the signature). README §5.
// A center beat-grid (HH/SN/KK × step cells) flanked by symmetric KICK/SNARE/
// HIHAT pads on BOTH left and right for two-thumb play.
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/gestures.dart' show kPrimaryButton, kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../models/loop_models.dart';
import '../../music/drum_note_edit.dart';
import '../../music/pad_sounds.dart';
import '../../music/percussion.dart';
import '../../music/pitch_note_edit.dart' show QuantizeGrid;
import '../../music/theory.dart' show kBeatsPerBar, kStepsPerBeat;
import '../../state/loop_prefs.dart';
import '../../input_kind.dart';
import '../../theme/atoms.dart';
import '../../theme/pad_scale.dart';
import '../../theme/tokens.dart';
import '../sheets/note_tool_sheets.dart';
import '../desktop_instrument.dart';
import 'drum_velocity_lane.dart';
import 'pad_fx.dart';
import '../shortcut_help.dart' show shortcutKey;
import 'grid_chrome.dart';
import 'notes_tab_parts.dart';

class DrumSpec {
  const DrumSpec(this.kind, this.short, this.color, {this.name});
  final String kind;

  /// 2-letter lane/pad code (HH, SN, KK…). A glyph, not prose — never translated.
  final String short;
  final Color color;

  /// ui-010 D: the name of a recorded sound (`my_<id>` kinds). Pads and rows
  /// show it in place of the code, with "my sound" under it.
  final String? name;
}

/// The colour of a recorded sound on pads and rows (the audio track's
/// violet: no new colour).
const Color kMySoundColor = Color(0xFFA78BFA);

/// Localized display name for a drum kind. The specs below are `const` (no
/// BuildContext), so the spoken name lives in the ARB and is resolved here from
/// an [L10n] the widget hands in.
String drumLabel(L10n l, String kind) => switch (kind) {
  'hihat' => l.ltDrumHihat,
  'snare' => l.ltDrumSnare,
  'kick' => l.ltDrumKick,
  'shaker' => l.ltDrumShaker,
  'tambourine' => l.ltDrumTambourine,
  'clap' => l.ltDrumClap,
  'cowbell' => l.ltDrumCowbell,
  'maracas' => l.ltDrumMaracas,
  'claves' => l.ltDrumClaves,
  'rimshot' => l.ltDrumRimshot,
  'woodhi' => l.ltDrumWoodblockHi,
  'woodlo' => l.ltDrumWoodblockLo,
  'ride' => l.ltDrumRide,
  'crash' => l.ltDrumCrash,
  'triangle' => l.ltDrumTriangle,
  kOpenHihatKind => l.drumOpenHihat, // dr-002
  kTomKind => l.drumTomHigh,
  _ when isMySoundKind(kind) => PadSoundNames.of(kind) ?? l.padSoundMine,
  _ =>
    percussionMidi(kind) != null
        ? 'MIDI ${percussionMidi(kind)}'
        : l.ltDrumKick,
};

/// All known drum/percussion kinds → display spec. Main kit (HH/SN/KK) plus the
/// beat-fill decoration kit (shaker/tambourine/clap). A track renders the subset
/// named by its `drumKinds` (TrackMeta), so the surface UI is identical and only
/// the three components differ.
// MIRROR of kDrumNote (loop_audio.dart): every kind here must have a note there
// (and in midi_export _drumNote). See [drum_mirror_test].
const Map<String, DrumSpec> kDrumSpecs = {
  'hihat': DrumSpec('hihat', 'HH', LT.blue),
  'snare': DrumSpec('snare', 'SN', LT.lime),
  'kick': DrumSpec('kick', 'KK', LT.amber),
  'shaker': DrumSpec('shaker', 'SH', LT.blue),
  'tambourine': DrumSpec('tambourine', 'TB', LT.lime),
  'clap': DrumSpec('clap', 'CL', LT.amber),
  'cowbell': DrumSpec('cowbell', 'CB', LT.amber),
  'maracas': DrumSpec('maracas', 'MA', LT.blue),
  'claves': DrumSpec('claves', 'CV', LT.lime),
  'rimshot': DrumSpec('rimshot', 'RS', LT.pink),
  'woodhi': DrumSpec('woodhi', 'WH', LT.lime),
  'woodlo': DrumSpec('woodlo', 'WL', LT.amber),
  'ride': DrumSpec('ride', 'RD', LT.blue),
  'crash': DrumSpec('crash', 'CR', LT.pink),
  'triangle': DrumSpec('triangle', 'TR', LT.lime),
  // dr-002: played through the "midi_<key>" names (percussion.dart), so
  // they are not in kDrumNote
  kOpenHihatKind: DrumSpec(kOpenHihatKind, 'OH', LT.blue),
  kTomKind: DrumSpec(kTomKind, 'TM', LT.amber),
};

/// Default main kit (top→bottom = HH/SN/KK).
const List<DrumSpec> kDrums = [
  DrumSpec('hihat', 'HH', LT.blue),
  DrumSpec('snare', 'SN', LT.lime),
  DrumSpec('kick', 'KK', LT.amber),
];

/// Build the spec list for a track's drum kinds (order = display order).
List<DrumSpec> drumSpecsFor(List<String>? kinds) =>
    (kinds == null || kinds.isEmpty)
        ? kDrums
        : [
          for (final k in kinds)
            kDrumSpecs[k] ??
                (isMySoundKind(k)
                    ? mySoundSpec(k)
                    : DrumSpec(k, '${percussionMidi(k) ?? "?"}', LT.amber)),
        ];

/// The spec of a recorded sound: its name (a sound the screen was never told
/// about reads as "?"), cut to three characters where only a code fits.
DrumSpec mySoundSpec(String kind) {
  final name = PadSoundNames.of(kind) ?? '?';
  final chars = name.characters;
  return DrumSpec(
    kind,
    chars.length > 3 ? chars.take(3).toString() : name,
    kMySoundColor,
    name: name,
  );
}

class DrumSurface extends StatelessWidget {
  const DrumSurface({
    super.key,
    required this.notes, // list of (kind, step)
    required this.onHit,
    required this.playStep,
    required this.steps,
    required this.bars,
    this.specs = kDrums,
    this.absent = const {},
    this.samplePad = false,
    this.onSound,
  });

  /// ui-022 C: the kinds whose recorded sound is not on this device. Their
  /// pads are dimmed and say so (the pad itself stays silent).
  final Set<String> absent;

  /// ui-022 part 2: the track is a sample pad (its sounds are shared out
  /// between the hands from the top, as on the desktop).
  final bool samplePad;

  /// The "sound" button in a pad's corner (kind, 'L' or 'R'). Null: no
  /// button (a drum track's pads).
  final void Function(String kind, String side)? onSound;

  /// The width of a hand's pad column; the beat grid has the rest.
  static const padColumnWidth = 150.0;

  /// kind -> set of active steps.
  final Map<String, Set<int>> notes;
  final ValueChanged<String> onHit;
  final double playStep;
  final int steps;
  final int bars;

  /// The three components shown — main kit or a decoration kit (beat fill).
  final List<DrumSpec> specs;

  Widget _column(String side, List<String> kinds) {
    final pads = [
      for (final kind in kinds) specs.firstWhere((s) => s.kind == kind),
    ];
    return Column(
      children: [
        for (var i = 0; i < pads.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          // Press-only feedback: each pad lights only when YOU tap it (PadFx),
          // never its mirror twin — so two-thumb play stays unambiguous and in sync.
          Expanded(
            child: _DrumPad(
              key: ValueKey('$side${pads[i].kind}'),
              spec: pads[i],
              onHit: onHit,
              absent: absent.contains(pads[i].kind),
              onSound: onSound == null ? null : () => onSound!(pads[i].kind, side),
              soundKey: 'pad-sound-$side-${pads[i].kind}',
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // ui-022 part 2, A: a 150 px pad column for each hand, the beat grid
    // between them. Up to four sounds both hands have every sound; from
    // five on they are shared out (the desktop's rule), so a hand never has
    // more than four pads and every sound has a pad.
    final hands = DrumHands.of([for (final s in specs) s.kind], samplePad: samplePad);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: padColumnWidth, child: _column('L', hands.left)),
        const SizedBox(width: 8),
        Expanded(
          // This read-only beat matrix shares fixed cells with the live pads.
          // Limit only its short timing/lane labels; guidance, settings and
          // recording/retry actions keep the user's full system text size.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: _BeatGrid(
              notes: notes,
              playStep: playStep,
              steps: steps,
              bars: bars,
              specs: specs,
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(width: padColumnWidth, child: _column('R', hands.right)),
      ],
    );
  }
}

class _DrumPad extends StatelessWidget {
  const _DrumPad({
    super.key,
    required this.spec,
    required this.onHit,
    this.absent = false,
    this.onSound,
    this.soundKey,
  });
  final DrumSpec spec;
  final ValueChanged<String> onHit;

  /// ui-022 C: its recorded sound is not on this device.
  final bool absent;

  /// ui-022 part 2, D (a sample pad): the "sound" button in the corner (a
  /// 44 x 44 area; a press there does not play the pad).
  final VoidCallback? onSound;
  final String? soundKey;

  @override
  Widget build(BuildContext context) {
    final onSound = this.onSound;
    if (onSound == null) return _pad(context);
    return Stack(
      children: [
        Positioned.fill(child: _pad(context)),
        Positioned(
          top: 0,
          right: 0,
          child: Tooltip(
            message: L10n.of(context).ltFillPadSound,
            child: Semantics(
              button: true,
              label: L10n.of(context).ltFillPadSound,
              child: GestureDetector(
                key: soundKey == null ? null : ValueKey<String>(soundKey!),
                behavior: HitTestBehavior.opaque,
                onTap: onSound,
                child: const SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(child: Ms(LtIcons.tune, size: 16, color: LT.t3)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pad(BuildContext context) {
    return PadFx(
      accent: spec.color,
      borderRadius: LTRadius.card,
      idle: LT.surface2,
      onDown: () => onHit(spec.kind),
      builder:
          (active) => LayoutBuilder(
            builder: (ctx, c) {
              // Base sizes scale with the pad box (PadScale); FittedBox below still
              // shrinks to fit very short/narrow pads so labels never overflow.
              final sc = PadScale(math.min(c.maxWidth, c.maxHeight));
              // (ui-022 part 2: the code above the name, as the desktop's pads)
              final label = Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          spec.short,
                          maxLines: 1,
                          style: LTType.inter(
                            size: sc.title,
                            weight: FontWeight.w900,
                            color: active ? LT.bg : LT.t1,
                            letterSpacing: 0.5,
                          ),
                        ),
                        SizedBox(height: sc.gap),
                        Text(
                          drumLabel(L10n.of(context), spec.kind),
                          maxLines: 1,
                          style: LTType.inter(
                            size: sc.sub,
                            weight: FontWeight.w800,
                            color:
                                active
                                    ? LT.bg.withValues(alpha: 0.67)
                                    : spec.color,
                          ),
                        ),
                      ],
                    );
              return Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    child:
                        !absent
                            ? label
                            : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Opacity(opacity: .45, child: label),
                                const SizedBox(height: 4),
                                Text(
                                  L10n.of(context).phoneMySoundAbsent,
                                  key: ValueKey('pad-absent-${spec.kind}'),
                                  maxLines: 1,
                                  style: LTType.inter(
                                    size: 11,
                                    weight: FontWeight.w600,
                                    color: active ? LT.bg.withValues(alpha: .67) : LT.t3,
                                  ),
                                ),
                              ],
                            ),
                  ),
                ),
              );
            },
          ),
    );
  }
}

/// A pad of the desktop drum screen: the code large, the sound's name under
/// it in its colour (the play key goes in the top left corner).
class _DeskPad extends StatelessWidget {
  const _DeskPad({super.key, required this.side, required this.spec, required this.onHit, this.keyLabel});
  final String side;
  final DrumSpec spec;
  final ValueChanged<String> onHit;
  final String? keyLabel;

  @override
  Widget build(BuildContext context) => PadFx(
    accent: spec.color,
    borderRadius: LTRadius.card,
    idle: LT.surface2,
    onDown: () => onHit(spec.kind),
    builder:
        (active) => LayoutBuilder(
          builder: (context, c) {
            // short pads (eight rows, a low window): the two lines side by side
            final stacked = c.maxHeight >= 56;
            // a recorded sound: its name large (a long one is cut), "my
            // sound" under it
            final own = spec.name;
            final code = Text(
              own == null
                  ? spec.short
                  : (own.characters.length > 9 ? '${own.characters.take(8)}…' : own),
              maxLines: 1,
              style: LTType.inter(
                size: stacked ? (own == null ? 22 : 18) : 15,
                weight: FontWeight.w900,
                color: active ? LT.bg : LT.t1,
                height: 1.1,
              ),
            );
            final name = Text(
              own == null ? drumLabel(L10n.of(context), spec.kind) : L10n.of(context).padSoundMine,
              maxLines: 1,
              style: LTType.inter(
                size: 11,
                weight: FontWeight.w800,
                color: active ? LT.bg.withValues(alpha: .67) : spec.color,
              ),
            );
            return Stack(
              children: [
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child:
                          stacked
                              ? Column(mainAxisSize: MainAxisSize.min, children: [code, const SizedBox(height: 2), name])
                              : Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [code, const SizedBox(width: 6), name],
                              ),
                    ),
                  ),
                ),
                if (keyLabel != null)
                  Positioned(
                    left: 8,
                    top: 6,
                    child: Container(
                      key: ValueKey('drum-pad-key-$side-${spec.kind}'),
                      constraints: const BoxConstraints(minWidth: 20),
                      height: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active ? LT.bg.withValues(alpha: .2) : LT.bg,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: LT.borderStrong),
                      ),
                      child: Text(
                        keyLabel!,
                        style: LTType.mono(size: 10, weight: FontWeight.w700, color: active ? LT.bg : LT.t2),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
  );
}

class _BeatGrid extends StatelessWidget {
  const _BeatGrid({
    required this.notes,
    required this.playStep,
    required this.steps,
    required this.bars,
    this.specs = kDrums,
  });
  final Map<String, Set<int>> notes;
  final double playStep;
  final int steps;
  final int bars;
  final List<DrumSpec> specs;

  @override
  Widget build(BuildContext context) {
    final cur = playStep.floor() % steps;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: LT.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LT.border),
      ),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 4,
            children: [
              LtLabel(L10n.of(context).ltDrumBeatGrid),
              LtLabel(L10n.of(context).ltDrumGridMeta(bars), color: LT.t3),
            ],
          ),
          const SizedBox(height: 6),
          for (final d in specs)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text(
                        d.short,
                        style: LTType.inter(
                          size: 9,
                          weight: FontWeight.w800,
                          color: d.color,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          for (var s = 0; s < steps; s++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 1,
                                ),
                                child: _Cell(
                                  on: notes[d.kind]?.contains(s) ?? false,
                                  beat: s % 4 == 0,
                                  current: s == cur,
                                  color: d.color,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.on,
    required this.beat,
    required this.current,
    required this.color,
  });
  final bool on;
  final bool beat;
  final bool current;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: on ? color : (beat ? LT.surface2 : LT.surface),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color:
              current
                  ? LT.t1.withValues(alpha: 0.33)
                  : (on ? color : LT.border),
          width: current ? 1.5 : 1,
        ),
        boxShadow:
            on
                ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.67),
                    blurRadius: 8,
                  ),
                ]
                : null,
      ),
    );
  }
}

/// ui-010 B.4: the sounds of the drum kit a drum track can have as rows, in
/// the order the picker lists them. dr-002: the open hi-hat and the tom are
/// two of them (they were listed as "coming later"); nine to choose from,
/// [kDrumRowsMax] rows at most.
const List<String> kDrumKitKinds = [
  'kick',
  'snare',
  'hihat',
  kOpenHihatKind,
  'crash',
  'ride',
  kTomKind,
  'rimshot',
  'cowbell',
];

/// The rows of a drum track, top to bottom: cymbals above, the kick at the
/// bottom, whatever order they were added in.
const List<String> kDrumRowOrder = [
  'crash',
  'ride',
  kOpenHihatKind,
  'hihat',
  kTomKind,
  'rimshot',
  'snare',
  'cowbell',
  'kick',
];

/// The most rows a drum track can have (four pads a hand).
const int kDrumRowsMax = 8;

/// [kinds] in row order. A sound from outside the kit (an old song, a MIDI
/// import) keeps its place above the kit's rows.
List<String> drumRowsSorted(Iterable<String> kinds) {
  final all = kinds.toList();
  return [
    for (final k in all)
      if (!kDrumRowOrder.contains(k)) k,
    for (final k in kDrumRowOrder)
      if (all.contains(k)) k,
  ];
}

/// ui-010 B.3 (desktop drum screen): the pads of the two hands, top to
/// bottom. Up to four rows: both hands have every row's pad, beside its row.
/// From five rows the sounds are shared out: the lower half (the kick's side)
/// to the left hand, the upper half (the cymbals' side) to the right; an odd
/// row goes to the left. Never more than four pads a hand (eight rows).
class DrumHands {
  const DrumHands(this.left, this.right, {this.topFirst = false});
  final List<String> left, right;

  /// ui-010 C (the sample pad): the pads are in the order they were given,
  /// not low to high, so both hands count their keys from the top pad and
  /// from five pads the upper rows are the left hand's.
  final bool topFirst;

  /// [rows] are the drum kinds, top row first.
  factory DrumHands.of(List<String> rows, {bool samplePad = false}) {
    if (rows.length <= 4) return DrumHands(rows, rows, topFirst: samplePad);
    if (samplePad) {
      final upper = (rows.length + 1) ~/ 2;
      return DrumHands(rows.sublist(0, upper), rows.sublist(upper), topFirst: true);
    }
    final upper = rows.length ~/ 2;
    return DrumHands(rows.sublist(upper), rows.sublist(0, upper));
  }

  /// Every hand has the same pads, each beside its row.
  bool get mirrored => identical(left, right);

  /// The sound on each key slot (0..3 the left hand, 4..7 the right; null:
  /// nothing there). Mirrored: the left hand counts from the bottom row
  /// (kick = the first key, A), the right hand from the top row (J). Shared
  /// out: both hands count from their top pad.
  List<String?> get slots {
    final out = List<String?>.filled(8, null);
    for (var i = 0; i < left.length && i < 4; i++) {
      out[mirrored && !topFirst ? left.length - 1 - i : i] = left[i];
    }
    for (var i = 0; i < right.length && i < 4; i++) {
      out[4 + i] = right[i];
    }
    return out;
  }

  /// The slot of [kind] on the left ([leftHand]) or right hand; null: not on
  /// that hand.
  int? slotOf(String kind, {required bool leftHand}) {
    final all = slots;
    for (var i = leftHand ? 0 : 4; i < (leftHand ? 4 : 8); i++) {
      if (all[i] == kind) return i;
    }
    return null;
  }
}

/// ui-010 C (the desktop sample pad screen): what its desk has that the
/// drum desk has not. Every pad has a "sound" button, and "+ pad" stands
/// where the drum desk has its "+ sound" list.
class SamplePads {
  const SamplePads({this.onSound, this.onAdd});

  /// The "sound" button of the pad with [kind], on the left ('L') or right
  /// ('R') hand. Null: locked (recording, song playback).
  final void Function(String kind, String side)? onSound;

  /// "+ pad". Null: eight pads already, or locked.
  final VoidCallback? onAdd;
}

/// Drums Grid mode (README §5 variant): the beat grid ONLY, full-area and
/// editable. Draw mode (default): tap a cell to toggle a hit at (kind, step).
/// Select mode (drums-001): tap / Shift-tap / drag a box to select hits, then
/// move, delete, quantize, humanize, mute and edit velocity / chance in the
/// lane and inspector below. Each edit reaches [onEdit] once (one undo step).
class DrumGrid extends StatefulWidget {
  const DrumGrid({
    super.key,
    required this.notes,
    required this.onToggle,
    required this.playStep,
    required this.steps,
    required this.bars,
    this.specs = kDrums,
    this.onEdit,
    this.enabled = true,
    this.initialSelectMode = false,
    this.chrome,
    this.showChance = true,
    this.showModeButtons = true,
    this.onHit,
    this.onAudition,
    this.onKinds,
    this.pads,
  });

  /// ui-010 C: the desk is a sample pad's (see [SamplePads]); the hands are
  /// shared out from the top. Null: the drum desk.
  final SamplePads? pads;

  /// ui-010 B.4 (the desk): the "+ sound" list. Called with the rows the
  /// track should have (already in row order). Null: no button.
  final ValueChanged<List<String>>? onKinds;

  /// ui-010 B.2: a cell lit while painting sounds (the editor plays the kind
  /// on this track's channel).
  final ValueChanged<String>? onAudition;

  /// ui-010 B.1 (desktop drum screen): the pads of both hands stand left and
  /// right of the grid, on one screen ("치는 패드와 누르는 그리드를 한 화면에").
  /// A pad press plays [onHit] (and records while recording), as the pad
  /// screen's pads do. Null: the grid alone.
  final ValueChanged<String>? onHit;
  bool get desk => onHit != null;

  /// The Draw / Select buttons. The phone has none (2026-11-02): a tap on
  /// the grid toggles the hit there, as it first did.
  final bool showModeButtons;

  /// Play chance tools (lane switch, slider). The phone app has none
  /// (2026-11-02).
  final bool showChance;

  /// ui-001 stage 4 (desktop edit view): Draw / Select go to the editor's
  /// tool row and the selection inspector to the Notes tab (this grid's own
  /// items); the grid then shows neither itself. Null = phone layout.
  final GridChrome? chrome;
  final List<DrumNote> notes;
  final void Function(String kind, int step) onToggle;

  /// Parent validates the source snapshot and records one undo transaction.
  final bool Function(List<DrumNote> before, List<DrumNote> after)? onEdit;
  final double playStep;
  final int steps;
  final int bars;
  final List<DrumSpec> specs;
  final bool enabled, initialSelectMode;

  @override
  State<DrumGrid> createState() => _DrumGridState();
}

class _DrumGridState extends State<DrumGrid> {
  final _focus = FocusNode(debugLabel: 'Drum grid editor');
  final _inspectorScroll = ScrollController();
  late bool _select = widget.initialSelectMode && widget.onEdit != null;
  Set<DrumNote> _selected = {}, _boxBase = {};
  late List<DrumNote> _known;
  List<DrumNote>? _base, _preview;
  Offset? _origin;
  Rect? _marquee;
  DrumNote? _velocityAnchor;
  int? _velocityDraft, _deviationDraft;
  double? _chanceDraft;
  String? _focusKind;
  bool _chanceLane = false;
  Size _area = Size.zero;
  double _rowHeight = 1;

  L10n get _l => L10n.of(context);
  bool get _editable => widget.enabled && widget.onEdit != null;
  List<DrumNote> get _picked => widget.notes.where(_selected.contains).toList();
  bool get _canEdit => _editable && _picked.isNotEmpty;

  /// Whole-track commands (quantize, humanize) act on the selection, or on
  /// every hit of the track when nothing is selected — like the piano roll.
  Set<DrumNote> get _scope =>
      _selected.isEmpty ? widget.notes.toSet() : _selected;
  bool get _canScope => _editable && widget.notes.any(_scope.contains);

  @override
  void initState() {
    super.initState();
    _known = List.of(widget.notes);
    widget.chrome?.attach(_chromeContent);
  }

  late final GridChromeContent _chromeContent = GridChromeContent(
    tools: _desktopToolItems,
    notes: _notesTab,
    selection: () => _selected,
    onKey: (event) => _key(_focus, event),
  );

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    widget.chrome?.changed();
  }

  // Out of the tree (another track / mode took its place): the tool row and
  // the Notes tab drawn outside may still build later in this same frame,
  // and must not build from a grid that is no longer there (ui-011: seen as
  // "deactivated widget's ancestor" in the Notes tab on a track switch).
  @override
  void deactivate() {
    widget.chrome?.detach(_chromeContent);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    widget.chrome?.attach(_chromeContent);
  }

  @override
  void dispose() {
    widget.chrome?.detach(_chromeContent);
    _inspectorScroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(DrumGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(_known, widget.notes) ||
        oldWidget.steps != widget.steps ||
        !widget.enabled) {
      _resetGesture();
      _selected.removeWhere((n) => !widget.notes.contains(n));
    }
    _known = List.of(widget.notes);
    if (oldWidget.chrome != widget.chrome) {
      oldWidget.chrome?.detach(_chromeContent);
      widget.chrome?.attach(_chromeContent);
    }
    widget.chrome?.changed(); // new hits / pruned selection outside too
  }

  void _resetGesture() {
    _stroke = null;
    _strokeCell = null;
    _strokePointer = null;
    _base = null;
    _preview = null;
    _origin = null;
    _marquee = null;
    _velocityAnchor = null;
    _velocityDraft = null;
    _chanceDraft = null;
    _deviationDraft = null;
  }

  void _cancel() => setState(_resetGesture);

  void _setSelectMode(bool on) => setState(() {
    _select = on && widget.onEdit != null;
    _resetGesture();
    if (!_select) _selected.clear();
  });

  void _commit(
    List<DrumNote> before,
    List<DrumNote> after, {
    Set<DrumNote>? selection,
  }) {
    if (identical(before, after) || listEquals(before, after)) {
      _cancel();
      return;
    }
    final next =
        selection ??
        {
          for (var i = 0; i < before.length && i < after.length; i++)
            if (_selected.contains(before[i])) after[i],
        };
    final accepted = widget.onEdit?.call(before, after) ?? false;
    setState(() {
      _resetGesture();
      if (accepted) _selected = next;
    });
  }

  void _apply(List<DrumNote> Function(List<DrumNote> notes) edit) {
    final before = List<DrumNote>.of(widget.notes);
    _commit(before, edit(before));
  }

  // ── pointer: row/position mapping ─────────────────────────────────────
  int _rowAt(double y) =>
      (y / _rowHeight).floor().clamp(0, widget.specs.length - 1);
  double _posAt(double x) =>
      (x / _area.width * widget.steps).clamp(0, widget.steps - 1e-6);
  Rect _hitRect(DrumNote n, int row) {
    final unit = _area.width / widget.steps;
    return Rect.fromLTWH(
      n.startSteps * unit,
      row * _rowHeight,
      unit,
      _rowHeight,
    );
  }

  DrumNote? _hitAt(Offset p) {
    final row = _rowAt(p.dy);
    final kind = widget.specs[row].kind;
    for (final n in widget.notes.reversed) {
      if (n.kind == kind && _hitRect(n, row).contains(p)) return n;
    }
    return null;
  }

  bool get _additive =>
      HardwareKeyboard.instance.isShiftPressed ||
      HardwareKeyboard.instance.isControlPressed ||
      HardwareKeyboard.instance.isMetaPressed;

  void _tap(Offset p) {
    if (!widget.enabled) return;
    _focus.requestFocus();
    if (!_select) {
      widget.onToggle(widget.specs[_rowAt(p.dy)].kind, _posAt(p.dx).floor());
      return;
    }
    final hit = _hitAt(p);
    setState(() {
      _resetGesture();
      if (hit == null) {
        if (!_additive) _selected.clear();
        return;
      }
      _focusKind = hit.kind;
      if (_additive) {
        if (!_selected.remove(hit)) _selected.add(hit);
      } else {
        _selected = {hit};
      }
    });
  }

  // ── ui-010 B.2 (the desk): painting with the mouse ───────────────────
  // Add tool, left button: an empty cell lights (and sounds); dragging lights
  // every cell passed; a click on a lit cell that stays there turns it off.
  // Right button, either tool: the cell (and every cell passed) goes off.
  // One press = one edit ([_commit]: one undo step).
  String? _stroke; // 'on' | 'tap' (pressed a lit cell) | 'off'
  (int, int)? _strokeCell; // (row, step) the pointer was on last
  int? _strokePointer;

  (int, int) _cellAt(Offset p) => (_rowAt(p.dy), _posAt(p.dx).floor());

  bool _lit(List<DrumNote> notes, int row, int step) {
    final kind = widget.specs[row].kind;
    return notes.any((n) => n.kind == kind && n.step == step);
  }

  void _strokeSet(int row, int step, bool on) {
    final notes = _preview;
    if (notes == null) return;
    final kind = widget.specs[row].kind;
    final lit = _lit(notes, row, step);
    if (on && !lit) {
      notes.add(DrumNote(kind: kind, step: step));
      widget.onAudition?.call(kind);
    } else if (!on && lit) {
      notes.removeWhere((n) => n.kind == kind && n.step == step);
    }
  }

  void _strokeDown(PointerDownEvent e) {
    if (!widget.desk || !_editable || _strokePointer != null) return;
    final erase = e.buttons == kSecondaryButton;
    if (!erase && (e.buttons != kPrimaryButton || _select)) return;
    final (row, step) = _cellAt(e.localPosition);
    _focus.requestFocus();
    final before = List<DrumNote>.of(widget.notes);
    setState(() {
      _resetGesture();
      _strokePointer = e.pointer;
      _base = before;
      _preview = List.of(before);
      _strokeCell = (row, step);
      if (erase) {
        _stroke = 'off';
        _strokeSet(row, step, false);
      } else if (_lit(before, row, step)) {
        _stroke = 'tap';
      } else {
        _stroke = 'on';
        _strokeSet(row, step, true);
      }
    });
  }

  void _strokeMove(PointerMoveEvent e) {
    final last = _strokeCell;
    if (e.pointer != _strokePointer || last == null) return;
    final (row, step) = _cellAt(e.localPosition);
    if (row == last.$1 && step == last.$2) return;
    setState(() {
      if (_stroke == 'tap') _stroke = 'on'; // a drag from a lit cell lights
      final on = _stroke == 'on';
      if (row == last.$1) {
        // every cell between, so a fast drag leaves no gaps
        final dir = step > last.$2 ? 1 : -1;
        for (var s = last.$2 + dir; s != step + dir; s += dir) {
          _strokeSet(row, s, on);
        }
      } else {
        _strokeSet(row, step, on);
      }
      _strokeCell = (row, step);
    });
  }

  void _strokeEnd(PointerEvent e) {
    if (e.pointer != _strokePointer) return;
    final base = _base, after = _preview, cell = _strokeCell;
    if (base == null || after == null) {
      _cancel();
      return;
    }
    // a click on a lit cell (no drag): off
    if (_stroke == 'tap' && cell != null) {
      final kind = widget.specs[cell.$1].kind;
      after.removeWhere((n) => n.kind == kind && n.step == cell.$2);
    }
    _commit(base, after, selection: {..._selected}..retainAll(after));
  }

  void _boxStart(DragStartDetails d) {
    if (!_select || !widget.enabled) return;
    _focus.requestFocus();
    setState(() {
      _resetGesture();
      _origin = d.localPosition;
      _boxBase = _additive ? Set.of(_selected) : {};
    });
  }

  void _boxMove(DragUpdateDetails d) {
    final origin = _origin;
    if (origin == null) return;
    final rect = Rect.fromPoints(origin, d.localPosition);
    setState(() {
      _marquee = rect;
      _selected = {
        ..._boxBase,
        for (var r = 0; r < widget.specs.length; r++)
          for (final n in widget.notes)
            if (n.kind == widget.specs[r].kind && rect.overlaps(_hitRect(n, r)))
              n,
      };
    });
  }

  void _boxEnd() => setState(() {
    _origin = null;
    _marquee = null;
  });

  // ── commands ──────────────────────────────────────────────────────────
  void _move(double amount) => _apply(
    (n) => moveDrumNotes(n, _selected, deltaSteps: amount, steps: widget.steps),
  );
  void _shiftVelocity(int delta) =>
      _apply((n) => shiftDrumVelocities(n, _selected, delta));
  void _delete() {
    final before = List<DrumNote>.of(widget.notes);
    _commit(before, deleteDrumNotes(before, _selected), selection: {});
  }

  bool get _allMuted => _picked.isNotEmpty && _picked.every((n) => n.muted);
  void _toggleMute() =>
      _apply((n) => setDrumNotesMuted(n, _selected, !_allMuted));

  void _quantize() {
    final prefs = LoopPrefs.instance;
    final before = List<DrumNote>.of(widget.notes);
    final after = quantizeDrumNotes(
      before,
      _scope,
      grid: QuantizeGrid.byName(prefs.quantizeGrid.value).steps,
      strength: prefs.quantizeStrength.value / 100,
      steps: widget.steps,
    );
    if (identical(after, before)) return;
    final stacked = stackedDrumNoteCount(after) - stackedDrumNoteCount(before);
    _commit(before, after);
    if (stacked > 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            _l.drumStackedHits(stacked),
          ),
        ),
      );
    }
  }

  Future<void> _quantizeSettings() async {
    final apply = await showQuantizeSheet(
      context,
      canApply: _canScope,
      showEnds: false,
    );
    if (!mounted) return;
    setState(() {});
    if (apply) _quantize();
    _focus.requestFocus();
  }

  void _humanize() {
    final prefs = LoopPrefs.instance;
    _apply(
      (n) => humanizeDrumNotes(
        n,
        _scope,
        timingSteps: prefs.humanizeTiming.value,
        velocityRange: prefs.humanizeVelocity.value,
        seed: DateTime.now().microsecondsSinceEpoch & 0xFFFFFFFF,
        steps: widget.steps,
      ),
    );
  }

  Future<void> _humanizeSettings() async {
    final apply = await showHumanizeSheet(context, canApply: _canScope);
    if (!mounted) return;
    if (apply) _humanize();
    _focus.requestFocus();
  }

  // ── velocity lane ─────────────────────────────────────────────────────
  bool _startVelocity(DrumNote note) {
    if (!_editable) return false;
    _focus.requestFocus();
    setState(() {
      _resetGesture();
      if (!_selected.contains(note)) _selected = {note};
      _base = List.of(widget.notes);
      _velocityAnchor = note;
    });
    return true;
  }

  void _moveVelocity(int delta) {
    final base = _base, anchor = _velocityAnchor;
    if (base == null || anchor == null) return;
    setState(() {
      if (_chanceLane) {
        _preview = shiftDrumChance(base, _selected, delta / 127);
        _chanceDraft = (anchor.chance + delta / 127).clamp(0.0, 1.0);
      } else {
        _preview = shiftDrumVelocities(base, _selected, delta);
        _velocityDraft = ((anchor.velocity ?? 100) + delta).clamp(1, 127);
      }
    });
  }

  void _finish() {
    final base = _base, preview = _preview;
    if (base != null && preview != null) {
      _commit(base, preview);
    } else {
      _cancel();
    }
  }

  // ── keyboard ──────────────────────────────────────────────────────────
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final hw = HardwareKeyboard.instance;
    final command = hw.isControlPressed || hw.isMetaPressed;
    if (hw.isAltPressed ||
        !_editable ||
        event is KeyUpEvent ||
        ModalRoute.of(context)?.isCurrent == false) {
      return KeyEventResult.ignored;
    }
    // ui-014 B: a key that plays a pad / piano key right now is the
    // instrument's, also after the user moved the keys around
    if (!command && DesktopInstrument.owns(event.physicalKey)) return KeyEventResult.ignored;
    // letters by key position on a non-Latin layout (Korean input)
    final key = shortcutKey(event);
    // Ctrl/Cmd+B: draw ⇄ select. Plain letters on the home row belong to
    // the desktop drum/piano keys, so the toggle needs a modifier.
    if (command && key == LogicalKeyboardKey.keyB) {
      if (event is KeyDownEvent) _setSelectMode(!_select);
      return KeyEventResult.handled;
    }
    if (!_select) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.escape) {
      setState(() {
        _resetGesture();
        _selected.clear();
      });
      return KeyEventResult.handled;
    }
    if (_base != null) return KeyEventResult.ignored;
    final up = key == LogicalKeyboardKey.arrowUp;
    final vertical = up || key == LogicalKeyboardKey.arrowDown;
    if (command && key == LogicalKeyboardKey.keyA) {
      setState(() => _selected = widget.notes.toSet());
    } else if (command && key == LogicalKeyboardKey.keyU && _canScope) {
      if (event is KeyDownEvent) {
        if (hw.isShiftPressed) {
          _quantizeSettings();
        } else {
          _quantize();
        }
      }
    } else if (command &&
        key == LogicalKeyboardKey.keyH &&
        hw.isShiftPressed &&
        _canScope) {
      if (event is KeyDownEvent) _humanize();
    } else if (command) {
      return KeyEventResult.ignored;
    } else if ((key == LogicalKeyboardKey.delete ||
            key == LogicalKeyboardKey.backspace) &&
        _canEdit) {
      if (event is KeyDownEvent) _delete();
    } else if (key == LogicalKeyboardKey.keyM &&
        !hw.isShiftPressed &&
        _canEdit) {
      if (event is KeyDownEvent) _toggleMute();
    } else if ((key == LogicalKeyboardKey.arrowLeft ||
            key == LogicalKeyboardKey.arrowRight) &&
        _canEdit) {
      final fine = hw.isShiftPressed ? .25 : 1.0;
      _move(key == LogicalKeyboardKey.arrowLeft ? -fine : fine);
    } else if (vertical && _canEdit) {
      final amount = hw.isShiftPressed ? 20 : 5;
      _shiftVelocity(up ? amount : -amount);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ── UI ────────────────────────────────────────────────────────────────
  Widget _button(
    String key,
    String label,
    VoidCallback? action, {
    bool active = false,
    VoidCallback? onLongPress,
    Color? color,
    bool outlined = false,
  }) {
    final desktop = widget.chrome != null; // ui-001 stage 4: 30 px / 12 px
    return TextButton(
      key: ValueKey(key),
      onPressed: widget.enabled ? action : null,
      onLongPress: widget.enabled ? onLongPress : null,
      style: TextButton.styleFrom(
        minimumSize: desktop ? const Size(30, 30) : const Size(32, 32),
        // desktop: really 30 px tall (no padded 48 px tap target)
        maximumSize: desktop ? const Size(double.infinity, 30) : null,
        tapTargetSize: desktop ? MaterialTapTargetSize.shrinkWrap : null,
        // and no compact desktop density shrinking it below 30
        visualDensity: desktop ? VisualDensity.standard : null,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        foregroundColor: active ? LT.bg : (color ?? LT.t2),
        backgroundColor: active ? LT.lime : (outlined ? LT.surface2 : null),
        side: outlined && !active ? const BorderSide(color: LT.border) : null,
        shape:
            outlined
                ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(LTRadius.chip),
                )
                : null,
        textStyle: TextStyle(fontSize: desktop ? 12 : 11),
      ),
      child: Text(label),
    );
  }

  Widget _drawButton() => _button(
    'drum-draw-mode',
    _l.drumToolDraw,
    () => _setSelectMode(false),
    active: !_select,
  );

  Widget _selectButton() => _button(
    'drum-select-mode',
    _l.drumToolSelect,
    () => _setSelectMode(true),
    active: _select,
  );

  // ── ui-001 stage 4: the desktop tool row and Notes tab (same widgets) ──
  List<Widget> _desktopToolItems() {
    if (widget.onEdit == null) return const [];
    if (!widget.desk) return [_drawButton(), _selectButton()];
    // ui-010 B.2: two tools as icons, one on, named by their tooltips
    final l = L10n.of(context);
    Widget tool(String key, IconData icon, String name, bool active, VoidCallback onTap) => Tooltip(
      message: name,
      child: Semantics(
        selected: active,
        child: TextButton(
          key: ValueKey(key),
          onPressed: widget.enabled ? onTap : null,
          style: TextButton.styleFrom(
            fixedSize: const Size(36, 30),
            minimumSize: const Size(36, 30),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.standard,
            padding: EdgeInsets.zero,
            foregroundColor: active ? LT.bg : LT.t2,
            backgroundColor: active ? LT.lime : null,
          ),
          child: Ms(icon, size: 18, color: active ? LT.bg : LT.t2),
        ),
      ),
    );
    return [
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: LT.surface2,
          borderRadius: BorderRadius.circular(LTRadius.pill),
          border: Border.all(color: LT.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            tool('drum-draw-mode', LtIcons.edit, l.drumToolAdd, !_select, () => _setSelectMode(false)),
            tool('drum-select-mode', LtIcons.selectTool, l.drumToolPick, _select, () => _setSelectMode(true)),
          ],
        ),
      ),
      if (_select && _selected.isNotEmpty) ...[
        const SizedBox(width: 10),
        Text(
          l.gridPickedCount(_selected.length),
          key: const ValueKey('grid-picked-count'),
          style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t2),
        ),
      ],
    ];
  }

  /// Notes tab (desktop inspector) for the select mode's hits (ui-011 C):
  /// the title and the drum names, velocity on one line, "fix timing" (left
  /// = do it, right = the value and its settings), the folded "Advanced"
  /// (velocity variation, humanize) and a fixed footer of two icons (mute,
  /// delete). Every control is [_inspectorItems]' own: same key, same
  /// callback. No position buttons (arrow keys, dragging) and no chance.
  Widget _notesTab() {
    final l = L10n.of(context);
    final items = _inspectorItems();
    // a slider's key sits on the Slider inside its fixed-width SizedBox
    bool has(Widget w, String key) =>
        w.key == ValueKey(key) ||
        (w is SizedBox && w.child?.key == ValueKey(key));
    Widget k(String key) => items.firstWhere((w) => has(w, key));
    // the "name value" label the phone row shows just before a slider
    String valueOf(String key) {
      final text =
          (items[items.indexWhere((w) => has(w, key)) - 1] as Text).data ?? '';
      return text.substring(text.lastIndexOf(' ') + 1);
    }

    final prefs = LoopPrefs.instance;
    final quantize = k('drum-quantize') as TextButton;
    final humanize = k('drum-humanize') as TextButton;
    final kinds = {for (final n in _picked) drumLabel(l, n.kind)};
    return Column(
      key: const ValueKey('drum-notes-tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: LT.border)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            l.inspectorSelectedNotes(_selected.length),
                            key: const ValueKey('drum-notes-title'),
                            style: LTType.inter(
                              size: 13,
                              weight: FontWeight.w800,
                              color: LT.t1,
                            ),
                          ),
                          if (kinds.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                kinds.join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: LTType.inter(
                                  size: 11,
                                  weight: FontWeight.w700,
                                  color: LT.lime,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (!_select) ...[
                        const SizedBox(height: 6),
                        Text(
                          l.inspectorDrumSelectHint,
                          style: LTType.inter(size: 11, color: LT.t3),
                        ),
                      ],
                    ],
                  ),
                ),
                NotesLine(
                  key: const ValueKey('notes-line-drum-velocity'),
                  name: l.inspectorVelocity,
                  children: [
                    Expanded(child: (k('drum-velocity') as SizedBox).child!),
                    SizedBox(
                      width: 34,
                      child: Text(
                        valueOf('drum-velocity'),
                        key: const ValueKey('drum-velocity-value'),
                        maxLines: 1,
                        textAlign: TextAlign.right,
                        style: LTType.mono(size: 11, color: LT.t2),
                      ),
                    ),
                  ],
                ),
                NotesActionRow(
                  actionKey: 'drum-quantize',
                  settingsKey: 'drum-quantize-settings',
                  icon: LtIcons.quantize,
                  name: l.noteQuantize,
                  value: QuantizeGrid.byName(prefs.quantizeGrid.value).label,
                  onAction: quantize.onPressed,
                  onLongPress: quantize.onLongPress,
                  onSettings: widget.enabled ? _quantizeSettings : null,
                  settingsTip: l.inspectorSettings,
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: prefs.notesAdvancedOpen,
                  builder:
                      (context, open, _) => NotesAdvancedBox(
                        foldKey: 'drum-more',
                        title: l.inspectorAdvanced,
                        open: open,
                        onToggle: () => prefs.setNotesAdvancedOpen(!open),
                        children: [
                          NotesAdvancedSlider(
                            key: const ValueKey('notes-advanced-variation'),
                            name: l.inspectorVariation,
                            slider:
                                (k('drum-velocity-deviation') as SizedBox)
                                    .child!,
                            value: valueOf('drum-velocity-deviation'),
                            valueKey: 'drum-velocity-deviation-value',
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            // long press or right click: its settings
                            child: Tooltip(
                              message: l.noteHumanizeTip,
                              waitDuration: const Duration(milliseconds: 600),
                              child: GestureDetector(
                                onSecondaryTap:
                                    widget.enabled ? _humanizeSettings : null,
                                child: _button(
                                  'drum-humanize',
                                  l.noteHumanize,
                                  humanize.onPressed,
                                  onLongPress: humanize.onLongPress,
                                  outlined: true,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
        NotesFooter(
          key: const ValueKey('drum-notes-footer'),
          children: [
            NotesFooterIcon(
              buttonKey: 'drum-mute',
              icon: _allMuted ? LtIcons.volumeUp : LtIcons.volumeOff,
              name: _allMuted ? l.noteUnmute : l.noteMute,
              onPressed: (k('drum-mute') as TextButton).onPressed,
            ),
            NotesFooterIcon(
              buttonKey: 'drum-delete',
              icon: LtIcons.delete,
              name: l.noteDelete,
              onPressed: (k('drum-delete') as TextButton).onPressed,
              color: LT.danger,
            ),
          ],
        ),
      ],
    );
  }

  Widget _slider(
    String key,
    double min,
    double max,
    double value,
    void Function(double v) preview,
  ) => SizedBox(
    width: 110,
    child: Slider(
      key: ValueKey(key),
      min: min,
      max: max,
      divisions: (max - min).round(),
      value: value.clamp(min, max),
      onChangeStart: !_canEdit ? null : (_) => _base = List.of(widget.notes),
      onChanged: !_canEdit ? null : (v) => setState(() => preview(v)),
      onChangeEnd: !_canEdit ? null : (_) => _finish(),
    ),
  );

  List<Widget> _inspectorItems() {
    final picked = _picked;
    double mean(num Function(DrumNote n) f, num empty) =>
        picked.isEmpty
            ? empty.toDouble()
            : picked.map(f).reduce((a, b) => a + b) / picked.length;
    final velocity =
        _velocityDraft?.toDouble() ?? mean((n) => n.velocity ?? 100, 100);
    final chance = _chanceDraft ?? mean((n) => n.chance, 1);
    final deviation =
        _deviationDraft ?? mean((n) => n.velocityDeviation, 0).round();
    final quantizeLabel =
        QuantizeGrid.byName(LoopPrefs.instance.quantizeGrid.value).label;
    return [
      _button('drum-time-left', '←', _canEdit ? () => _move(-1) : null),
      _button('drum-time-right', '→', _canEdit ? () => _move(1) : null),
      Text(
        _l.gridVelocityValue('${velocity.round()}'),
        style: const TextStyle(fontSize: 11, color: LT.t2),
      ),
      _slider('drum-velocity', 1, 127, velocity, (v) {
        _velocityDraft = v.round();
        _preview = setDrumVelocity(_base ?? widget.notes, _selected, v.round());
      }),
      _button(
        'drum-quantize',
        _l.noteQuantizeValue(quantizeLabel),
        _canScope ? _quantize : null,
        onLongPress: _quantizeSettings,
      ),
      _button('drum-quantize-settings', '⚙', _quantizeSettings),
      _button(
        'drum-humanize',
        _l.noteHumanize,
        _canScope ? _humanize : null,
        onLongPress: _humanizeSettings,
      ),
      _button('drum-humanize-settings', '⚙', _humanizeSettings),
      if (widget.showChance) ...[
        Text(
          _l.gridChanceValue((chance * 100).round()),
          style: const TextStyle(fontSize: 11, color: LT.t2),
        ),
        _slider('drum-chance', 0, 100, chance * 100, (v) {
          _chanceDraft = v.round() / 100;
          _preview = setDrumChance(
            _base ?? widget.notes,
            _selected,
            v.round() / 100,
          );
        }),
      ],
      Text(
        _l.noteVariationValue('${deviation > 0 ? '+' : ''}$deviation'),
        style: const TextStyle(fontSize: 11, color: LT.t2),
      ),
      _slider('drum-velocity-deviation', -64, 64, deviation.toDouble(), (v) {
        _deviationDraft = v.round();
        _preview = setDrumVelocityDeviation(
          _base ?? widget.notes,
          _selected,
          v.round(),
        );
      }),
      _button(
        'drum-delete',
        _l.delete,
        _canEdit ? _delete : null,
        // the desktop footer marks delete with the danger colour
        color: widget.chrome != null ? LT.danger : null,
      ),
      _button(
        'drum-mute',
        _allMuted ? _l.noteUnmute : _l.noteMute,
        _canEdit ? _toggleMute : null,
      ),
    ];
  }

  String get _laneKind {
    final kinds = widget.specs.map((d) => d.kind).toList();
    if (_focusKind != null && kinds.contains(_focusKind)) return _focusKind!;
    for (final n in widget.notes) {
      if (_selected.contains(n) && kinds.contains(n.kind)) return n.kind;
    }
    return kinds.first;
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.playStep.floor() % widget.steps;
    final display = _preview ?? widget.notes;
    final selected =
        _preview == null
            ? _selected
            : {
              for (
                var i = 0;
                i < (_base?.length ?? 0) && i < display.length;
                i++
              )
                if (_selected.contains(_base![i])) display[i],
            };
    final editable = widget.onEdit != null;
    final body = widget.desk ? _desk(display, selected, cur) : Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LT.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LT.border),
      ),
      child: LayoutBuilder(
        builder: (context, outer) {
          final roomy = outer.maxHeight >= 220;
          final laneKind = _laneKind;
          final laneSpec = widget.specs.firstWhere((d) => d.kind == laneKind);
          return Column(
            children: [
              Row(
                children: [
                  LtLabel(L10n.of(context).ltDrumBeatGrid),
                  const Spacer(),
                  // ui-001 stage 4: on desktop Draw / Select are in the
                  // editor's tool row
                  if (editable &&
                      widget.chrome == null &&
                      widget.showModeButtons) ...[
                    _drawButton(),
                    _selectButton(),
                    const SizedBox(width: 8),
                  ],
                  LtLabel(
                    _select && _selected.isNotEmpty
                        ? _l.gridSelectedCount(_selected.length)
                        : L10n.of(context).ltDrumGridMetaEditable(widget.bars),
                    color: LT.t3,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(child: _lanes(display, selected, cur)),
              if (editable && _select && roomy)
                DrumVelocityLane(
                  height: 64,
                  notes: [
                    for (final n in display)
                      if (n.kind == laneKind) n,
                  ],
                  selected: selected,
                  steps: widget.steps,
                  accent: laneSpec.color,
                  leftInset: 52,
                  rowLabel: drumLabel(L10n.of(context), laneKind),
                  enabled: widget.enabled,
                  chanceMode: _chanceLane,
                  // ui-011 E: the desktop says "강약" (the phone: "세기")
                  heading:
                      widget.chrome != null
                          ? L10n.of(context).inspectorVelocity
                          : null,
                  onModeChanged:
                      !widget.showChance
                          ? null
                          : (chance) => setState(() {
                            _chanceLane = chance;
                            _resetGesture();
                          }),
                  onStart: _startVelocity,
                  onDelta: _moveVelocity,
                  onEnd: _finish,
                  onCancel: _cancel,
                ),
              if (editable && _select && widget.chrome == null)
                SizedBox(
                  height: 40,
                  child: Scrollbar(
                    controller: _inspectorScroll,
                    thumbVisibility: true,
                    scrollbarOrientation: ScrollbarOrientation.bottom,
                    child: SingleChildScrollView(
                      controller: _inspectorScroll,
                      scrollDirection: Axis.horizontal,
                      child: Row(children: _inspectorItems()),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
    if (!editable) return body;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _key,
      child: Listener(onPointerDown: (_) => _focus.requestFocus(), child: body),
    );
  }

  // ── ui-010 B.1: the desktop drum screen ──
  static const double _padColumn = 160, _deskLabel = 64, _deskGap = 8;

  /// Left-hand pads · the grid (ruler, rows, in Select the velocity lane) ·
  /// right-hand pads. The pad columns span the rows only, so with up to four
  /// rows a pad is as tall as the row it stands beside.
  Widget _desk(List<DrumNote> display, Set<DrumNote> selected, int cur) {
    final l = L10n.of(context);
    final samplePads = widget.pads;
    final hands = DrumHands.of([for (final d in widget.specs) d.kind], samplePad: samplePads != null);
    // ui-010 C: the pad's "sound" button. It stands over the pad, not in it,
    // so a click on it does not play the pad.
    Widget soundButton(String side, String kind) {
      final onSound = samplePads?.onSound;
      return Positioned(
        right: 4,
        top: 4,
        child: Tooltip(
          message: l.padSoundOpen,
          child: Opacity(
            opacity: onSound == null ? .4 : 1,
            child: Semantics(
              button: true,
              enabled: onSound != null,
              label: l.padSoundOpen,
              child: GestureDetector(
                key: ValueKey('pad-sound-$side-$kind'),
                behavior: HitTestBehavior.opaque,
                onTap: onSound == null ? null : () => onSound(kind, side),
                child: const SizedBox(
                  width: 28,
                  height: 24,
                  child: Center(child: Ms(LtIcons.tune, size: 15, color: LT.t2)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget caption(String text) => SizedBox(
      width: _padColumn,
      child: Center(
        child: Text(text, style: LTType.inter(size: 10, weight: FontWeight.w700, color: LT.t3)),
      ),
    );
    // ui-010 B.3: each pad shows the key that plays it (the saved keys)
    Widget pads(String side, List<String> kinds) => SizedBox(
      width: _padColumn,
      child: ValueListenableBuilder<Map<String, List<int>>>(
        valueListenable: LoopPrefs.instance.keyboardBindings,
        builder: (context, saved, _) {
          final keys = instrumentKeys(kDrumHandsGroup, saved[kDrumHandsGroup]);
          return Column(
            children: [
              for (final kind in kinds)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: _DeskPad(
                            key: ValueKey('drum-pad-$side-$kind'),
                            side: side,
                            spec: widget.specs.firstWhere((d) => d.kind == kind),
                            onHit: widget.onHit!,
                            // (ui-029 E: the key of a pad goes with a keyboard)
                            keyLabel: switch (hands.slotOf(kind, leftHand: side == 'L')) {
                              final slot? when InputKind.instance.keys => instrumentKeyLabel(keys[slot]),
                              _ => null,
                            },
                          ),
                        ),
                        if (samplePads != null) soundButton(side, kind),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
    final laneKind = _laneKind;
    final laneSpec = widget.specs.firstWhere((d) => d.kind == laneKind);
    return LayoutBuilder(
      builder: (context, outer) {
        final roomy = outer.maxHeight >= 220;
        return Column(
          children: [
            SizedBox(
              height: 22,
              child: Row(
                children: [
                  caption(l.drumHandLeft),
                  const SizedBox(width: _deskGap),
                  SizedBox(width: _deskLabel, child: _soundsButton()),
                  Expanded(
                    child: CustomPaint(
                      key: const ValueKey('drum-grid-ruler'),
                      size: Size.infinite,
                      painter: _DrumRulerPainter(steps: widget.steps),
                    ),
                  ),
                  const SizedBox(width: _deskGap),
                  caption(l.drumHandRight),
                ],
              ),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  pads('L', hands.left),
                  const SizedBox(width: _deskGap),
                  Expanded(
                    child: Container(
                      key: const ValueKey('drum-desk-grid'),
                      decoration: BoxDecoration(
                        color: LT.bg,
                        borderRadius: BorderRadius.circular(LTRadius.chip),
                        border: Border.all(color: LT.border),
                      ),
                      child: _laneRows(display, selected, cur),
                    ),
                  ),
                  const SizedBox(width: _deskGap),
                  pads('R', hands.right),
                ],
              ),
            ),
            if (widget.onEdit != null && _select && roomy)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _padColumn + _deskGap),
                child: DrumVelocityLane(
                  height: 64,
                  notes: [
                    for (final n in display)
                      if (n.kind == laneKind) n,
                  ],
                  selected: selected,
                  steps: widget.steps,
                  accent: laneSpec.color,
                  leftInset: _deskLabel,
                  rowLabel: drumLabel(l, laneKind),
                  enabled: widget.enabled,
                  chanceMode: _chanceLane,
                  heading: l.inspectorVelocity,
                  onModeChanged:
                      !widget.showChance
                          ? null
                          : (chance) => setState(() {
                            _chanceLane = chance;
                            _resetGesture();
                          }),
                  onStart: _startVelocity,
                  onDelta: _moveVelocity,
                  onEnd: _finish,
                  onCancel: _cancel,
                ),
              ),
          ],
        );
      },
    );
  }

  // ── ui-010 B.4: which sounds the track has as rows ──
  final MenuController _soundsMenu = MenuController();

  // ui-010 C: "+ pad" of the sample pad desk, where "+ sound" stands
  Widget _padAddButton(SamplePads pads) {
    final l = L10n.of(context);
    final onAdd = pads.onAdd;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Opacity(
        opacity: onAdd == null ? .4 : 1,
        child: Semantics(
          button: true,
          enabled: onAdd != null,
          child: GestureDetector(
            key: const ValueKey('pad-add'),
            behavior: HitTestBehavior.opaque,
            onTap: onAdd,
            child: Container(
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 7),
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: LT.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add, size: 12, color: LT.t2),
                  const SizedBox(width: 2),
                  Text(l.padAdd, maxLines: 1, style: LTType.inter(size: 10, weight: FontWeight.w700, color: LT.t2)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _soundsButton() {
    final pads = widget.pads;
    if (pads != null) return _padAddButton(pads);
    final onKinds = widget.onKinds;
    if (onKinds == null) return const SizedBox.shrink();
    final l = L10n.of(context);
    final rows = [for (final d in widget.specs) d.kind];
    void toggle(String kind) {
      final next = rows.contains(kind) ? (List.of(rows)..remove(kind)) : [...rows, kind];
      // taking a row away may ask first: the list steps aside for that
      if (rows.contains(kind)) _soundsMenu.close();
      onKinds(drumRowsSorted(next));
    }

    Widget item(String key, String code, Color color, String name, {bool? checked, VoidCallback? onTap}) => Opacity(
      opacity: onTap == null ? .4 : 1,
      child: MergeSemantics(
        child: Semantics(
          checked: checked,
          enabled: onTap != null,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              height: 32,
              child: Row(
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: checked == true ? LT.amber : null,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: checked == true ? LT.amber : LT.borderStrong),
                    ),
                    child: checked == true ? const Icon(Icons.check, size: 14, color: LT.bg) : null,
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 28,
                    child: Text(code, style: LTType.inter(size: 11, weight: FontWeight.w800, color: color)),
                  ),
                  Expanded(
                    child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: LTType.inter(size: 13, color: LT.t1)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    Widget sound(String kind) {
      final on = rows.contains(kind);
      final spec = kDrumSpecs[kind] ?? drumSpecsFor([kind]).single;
      // never fewer than one row, never more than eight
      final can = on ? rows.length > 1 : rows.length < kDrumRowsMax;
      return item('drum-sound-$kind', spec.short, spec.color, drumLabel(l, kind), checked: on, onTap: can ? () => toggle(kind) : null);
    }

    return MenuAnchor(
      controller: _soundsMenu,
      alignmentOffset: const Offset(0, 4),
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(LT.surface),
        side: WidgetStatePropertyAll(BorderSide(color: LT.border)),
        padding: WidgetStatePropertyAll(EdgeInsets.fromLTRB(14, 10, 14, 10)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(LTRadius.card))),
        ),
      ),
      menuChildren: [
        SizedBox(
          key: const ValueKey('drum-sounds-popover'),
          width: 250,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(l.drumSoundsTitle, style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1)),
                  ),
                  Text(
                    '${rows.length} / $kDrumRowsMax',
                    key: const ValueKey('drum-sounds-count'),
                    style: LTType.mono(size: 11, color: LT.t2),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              for (final kind in kDrumKitKinds) sound(kind),
              // rows from outside the kit (an old song): they can go, not come back
              for (final kind in rows)
                if (!kDrumKitKinds.contains(kind)) sound(kind),
            ],
          ),
        ),
      ],
      // (scaled down when a longer word or a larger text size would not fit
      // the 64 px column)
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Semantics(
          button: true,
          child: GestureDetector(
            key: const ValueKey('drum-sounds'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _soundsMenu.isOpen ? _soundsMenu.close() : _soundsMenu.open(),
            child: Container(
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 7),
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: LT.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add, size: 12, color: LT.t2),
                  const SizedBox(width: 2),
                  Text(l.drumSoundsAdd, maxLines: 1, style: LTType.inter(size: 10, weight: FontWeight.w700, color: LT.t2)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // 2026-11-02: a bar ruler over the lanes, like the piano roll's
  Widget _lanes(List<DrumNote> display, Set<DrumNote> selected, int cur) =>
      Column(
        children: [
          SizedBox(
            key: const ValueKey('drum-grid-ruler'),
            height: 18,
            child: Row(
              children: [
                const SizedBox(width: 52),
                Expanded(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _DrumRulerPainter(steps: widget.steps),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _laneRows(display, selected, cur)),
        ],
      );

  Widget _laneRows(List<DrumNote> display, Set<DrumNote> selected, int cur) =>
      LayoutBuilder(
        builder: (context, c) {
          // Rows fill the height when they fit (3-lane main drums); once there
          // are too many lanes to stay legible (6-lane Beat Fill), they take a
          // min height and the grid scrolls instead of squishing the labels.
          final n = widget.specs.length;
          // (the desk: rows down to 18 px before the grid scrolls, so eight
          // rows fit a 1280x720 window)
          final minRow =
              widget.desk
                  ? 18.0
                  : n <= 3
                  ? 24.0
                  : 40.0;
          final fits = n * minRow <= c.maxHeight;
          final rowHeight = fits ? c.maxHeight / n : minRow;
          final grid = SizedBox(
            height: rowHeight * n,
            child: Row(
              children: [
                SizedBox(
                  width: widget.desk ? _deskLabel : 52,
                  child: Column(
                    children: [
                      for (final d in widget.specs)
                        SizedBox(height: rowHeight, child: _label(d)),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, area) {
                      _area = Size(area.maxWidth, rowHeight * n);
                      _rowHeight = rowHeight;
                      // the desk's Add tool paints with the pointer
                      // itself ([_strokeDown]); a tap there is not a toggle
                      final paints = widget.desk && !_select;
                      final lanes = GestureDetector(
                        key: const ValueKey('drum-grid-lanes'),
                        behavior: HitTestBehavior.opaque,
                        onTapUp: paints ? null : (d) => _tap(d.localPosition),
                        onPanStart: _select ? _boxStart : null,
                        onPanUpdate: _select ? _boxMove : null,
                        onPanEnd: _select ? (_) => _boxEnd() : null,
                        onPanCancel: _select ? _boxEnd : null,
                        child: CustomPaint(
                          size: Size(area.maxWidth, rowHeight * n),
                          painter: _DrumGridPainter(
                            specs: widget.specs,
                            notes: List.of(display),
                            selected: Set.of(selected),
                            steps: widget.steps,
                            current: cur,
                            marquee: _marquee,
                          ),
                        ),
                      );
                      if (!widget.desk) return lanes;
                      return Listener(
                        onPointerDown: _strokeDown,
                        onPointerMove: _strokeMove,
                        onPointerUp: _strokeEnd,
                        onPointerCancel: _strokeEnd,
                        child: lanes,
                      );
                    },
                  ),
                ),
              ],
            ),
          );
          if (fits) return grid;
          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: grid,
          );
        },
      );

  // Row label; in select mode a tap focuses that row's velocity lane.
  Widget _label(DrumSpec d) => GestureDetector(
    key: ValueKey('drum-row-${d.kind}'),
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => _focusKind = d.kind),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (context, c) {
          final size = (c.maxHeight * 0.7).clamp(10.0, 18.0);
          final focused = _select && d.kind == _laneKind;
          if (widget.desk) {
            final tall = c.maxHeight >= 34;
            return Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    focused ? '${d.name ?? d.short} •' : d.name ?? d.short,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(
                      size: tall ? (d.name == null ? 15 : 13) : size.clamp(10.0, 13.0),
                      weight: FontWeight.w900,
                      color: d.color,
                      height: 1.1,
                    ),
                  ),
                  if (tall)
                    Text(
                      d.name == null ? drumLabel(L10n.of(context), d.kind) : L10n.of(context).padSoundMine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 10, color: LT.t3, height: 1.2),
                    ),
                ],
              ),
            );
          }
          return Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                focused ? '${d.short} •' : d.short,
                style: LTType.inter(
                  size: size,
                  weight: FontWeight.w900,
                  color: d.color,
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// Cells + hits. Strength = fill opacity, micro timing = position inside the
/// cell, chance < 100% = faded with a % mark, muted = hollow outline,
/// selected = bright border.
class _DrumGridPainter extends CustomPainter {
  _DrumGridPainter({
    required this.specs,
    required this.notes,
    required this.selected,
    required this.steps,
    required this.current,
    required this.marquee,
  });
  final List<DrumSpec> specs;
  final List<DrumNote> notes;
  final Set<DrumNote> selected;
  final int steps, current;
  final Rect? marquee;

  @override
  void paint(Canvas canvas, Size size) {
    if (specs.isEmpty || steps <= 0) return;
    final unit = size.width / steps;
    final rowH = size.height / specs.length;
    for (var r = 0; r < specs.length; r++) {
      final top = r * rowH;
      for (var s = 0; s < steps; s++) {
        final cell = RRect.fromRectAndRadius(
          Rect.fromLTWH(s * unit + 2, top + 4, unit - 4, rowH - 8),
          const Radius.circular(3),
        );
        canvas.drawRRect(
          cell,
          Paint()..color = s % 4 == 0 ? LT.surface2 : LT.surface,
        );
        canvas.drawRRect(
          cell,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = s == current ? 1.5 : 1
            ..color = s == current ? LT.t1.withValues(alpha: 0.33) : LT.border,
        );
      }
      final color = specs[r].color;
      if (r == specs.length - 1) {
        // bar lines over every row (2026-11-02), beat ticks lighter
        const perBar = kBeatsPerBar * kStepsPerBeat;
        for (var s = kStepsPerBeat; s < steps; s += kStepsPerBeat) {
          final bar = s % perBar == 0;
          canvas.drawLine(
            Offset(s * unit, bar ? 0 : 2),
            Offset(s * unit, size.height - (bar ? 0 : 2)),
            Paint()
              ..color = bar ? LT.t3 : LT.border
              ..strokeWidth = bar ? 1.5 : 1,
          );
        }
      }
      for (final n in notes) {
        if (n.kind != specs[r].kind) continue;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(n.startSteps * unit + 2, top + 4, unit - 4, rowH - 8),
          const Radius.circular(3),
        );
        final strength = (n.velocity ?? 100) / 127;
        var alpha = .35 + .65 * strength;
        if (n.chance < 1) alpha *= .5;
        if (n.muted) {
          canvas.drawRRect(
            rect,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = color.withValues(alpha: alpha),
          );
        } else {
          canvas.drawRRect(
            rect,
            Paint()..color = color.withValues(alpha: alpha),
          );
        }
        if (selected.contains(n)) {
          canvas.drawRRect(
            rect.inflate(1),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = LT.t1,
          );
        }
        if (n.chance < 1 && unit >= 18 && rowH >= 18) {
          final tp = TextPainter(
            text: TextSpan(
              text: '${(n.chance * 100).round()}%',
              style: const TextStyle(fontSize: 8, color: LT.t1),
            ),
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: unit);
          tp.paint(
            canvas,
            Offset(
              n.startSteps * unit + (unit - tp.width) / 2,
              top + (rowH - tp.height) / 2,
            ),
          );
        }
      }
    }
    final box = marquee;
    if (box != null) {
      canvas.drawRect(box, Paint()..color = LT.t1.withValues(alpha: .08));
      canvas.drawRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = LT.t1.withValues(alpha: .5),
      );
    }
  }

  @override
  bool shouldRepaint(_DrumGridPainter old) =>
      !listEquals(old.notes, notes) ||
      !setEquals(old.selected, selected) ||
      old.steps != steps ||
      old.current != current ||
      old.marquee != marquee ||
      !listEquals(old.specs, specs);
}

/// The beat grid's ruler: the bar number at each bar, "bar.beat" at beats.
class _DrumRulerPainter extends CustomPainter {
  _DrumRulerPainter({required this.steps});
  final int steps;

  @override
  void paint(Canvas canvas, Size size) {
    if (steps <= 0) return;
    final unit = size.width / steps;
    const perBar = kBeatsPerBar * kStepsPerBeat;
    // fewer labels when beats get narrow
    final beatW = unit * kStepsPerBeat;
    for (var s = 0; s < steps; s += kStepsPerBeat) {
      final bar = s ~/ perBar + 1;
      final beat = (s % perBar) ~/ kStepsPerBeat + 1;
      final isBar = beat == 1;
      if (!isBar && beatW < 34) continue;
      final x = s * unit;
      canvas.drawLine(
        Offset(x, isBar ? 2 : size.height - 6),
        Offset(x, size.height),
        Paint()
          ..color = isBar ? LT.t3 : LT.border
          ..strokeWidth = isBar ? 1.5 : 1,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: isBar ? '$bar' : '$bar.$beat',
          style: TextStyle(
            fontSize: isBar ? 11 : 10,
            fontWeight: isBar ? FontWeight.w700 : FontWeight.w400,
            color: isBar ? LT.t1 : LT.t3,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      if (x + 3 + tp.width <= size.width) {
        tp.paint(canvas, Offset(x + 3, (size.height - tp.height) / 2 - 1));
      }
    }
  }

  @override
  bool shouldRepaint(_DrumRulerPainter old) => old.steps != steps;
}
