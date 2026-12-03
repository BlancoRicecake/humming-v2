// ui-025 E (PWO-06, docs/specs/ui/ui-025-phone-sheets.md): the phone's
// playback settings. A small window right under the top bar's BPM chip:
// the tempo (− number +, "tap tempo"), the metronome, the count-in, and the
// way to the range loop. No title, no close button: a press outside or
// "back" puts it away.
//
// Swing, the bar count and "clear track" are not here: the bar count is on
// the section row and "clear track" in the track's window (ui-020); swing
// has no control on any screen (as on the desktop).
import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import 'transport_bar.dart' show BpmStepper;

/// The tempo from presses on a button: the mean of the last four gaps.
/// More than two seconds without a press starts over.
class TapTempo {
  static const _restart = Duration(seconds: 2);
  static const min = 40, max = 220;
  final _taps = <Duration>[];

  /// A press at [at] (any clock that only goes forward). The tempo, or null
  /// while there is only one press to go by.
  int? tap(Duration at) {
    if (_taps.isNotEmpty && (at - _taps.last > _restart || at < _taps.last)) _taps.clear();
    _taps.add(at);
    if (_taps.length > 5) _taps.removeAt(0);
    if (_taps.length < 2) return null;
    final gap = (_taps.last - _taps.first).inMicroseconds / (_taps.length - 1);
    if (gap <= 0) return null;
    return (60000000 / gap).round().clamp(min, max);
  }
}

/// Open the window under [anchor] (the BPM chip's place on the screen).
Future<void> showPhonePlaybackSettings(
  BuildContext context, {
  required Rect anchor,
  required int bpm,
  required ValueChanged<int> onBpm,
  required bool metro,
  required ValueChanged<bool> onMetro,
  required bool countIn,
  required ValueChanged<bool> onCountIn,
  bool rangeLoop = false,
  VoidCallback? onLoop,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'playback',
    barrierColor: Colors.black.withValues(alpha: .25),
    transitionDuration: const Duration(milliseconds: 120),
    pageBuilder:
        (context, _, _) => _Placed(
          anchor: anchor,
          child: _PlaybackPanel(
            bpm: bpm,
            onBpm: onBpm,
            metro: metro,
            onMetro: onMetro,
            countIn: countIn,
            onCountIn: onCountIn,
            rangeLoop: rangeLoop,
            onLoop: onLoop,
          ),
        ),
    transitionBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
  );
}

/// The window's place: under the chip, centred on it, kept on the screen.
class _Placed extends StatelessWidget {
  const _Placed({required this.anchor, required this.child});
  final Rect anchor;
  final Widget child;
  static const _width = 360.0;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final width = _width.clamp(0.0, box.maxWidth - safe.horizontal - 16);
        final left = (anchor.center.dx - width / 2).clamp(
          safe.left + 8,
          (box.maxWidth - safe.right - 8 - width).clamp(safe.left + 8, double.infinity),
        );
        final top = anchor.bottom + 4;
        return Stack(
          children: [
            Positioned(
              left: left,
              top: top,
              width: width,
              // (never under the home indicator: a small phone scrolls)
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: (box.maxHeight - top - safe.bottom - 8).clamp(120.0, 600.0)),
                child: child,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PlaybackPanel extends StatefulWidget {
  const _PlaybackPanel({
    required this.bpm,
    required this.onBpm,
    required this.metro,
    required this.onMetro,
    required this.countIn,
    required this.onCountIn,
    required this.rangeLoop,
    required this.onLoop,
  });
  final int bpm;
  final ValueChanged<int> onBpm;
  final bool metro, countIn, rangeLoop;
  final ValueChanged<bool> onMetro, onCountIn;
  final VoidCallback? onLoop;

  @override
  State<_PlaybackPanel> createState() => _PlaybackPanelState();
}

class _PlaybackPanelState extends State<_PlaybackPanel> {
  late int _bpm = widget.bpm;
  late bool _metro = widget.metro;
  late bool _countIn = widget.countIn;
  final _tap = TapTempo();

  void _setBpm(int v) {
    if (v == _bpm) return;
    setState(() => _bpm = v);
    widget.onBpm(v);
  }

  Widget _row({
    required String key,
    required IconData icon,
    required String title,
    String? sub,
    required Widget right,
    required VoidCallback onTap,
    bool selected = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Semantics(
        button: true,
        child: InkWell(
          key: ValueKey(key),
          onTap: onTap,
          borderRadius: BorderRadius.circular(LTRadius.control),
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.fromLTRB(12, 1, 8, 1),
            decoration: BoxDecoration(
              color: LT.surface2,
              borderRadius: BorderRadius.circular(LTRadius.control),
              border: Border.all(color: selected ? LT.lime : LT.border),
            ),
            child: Row(
              children: [
                Ms(icon, size: 20, color: selected ? LT.lime : LT.t2),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1),
                      ),
                      if (sub != null)
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: LTType.inter(size: 11, color: LT.t3),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                right,
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    Widget toggle(bool on, ValueChanged<bool> set) =>
        Switch(value: on, onChanged: set, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap);
    return Material(
      key: const ValueKey('playback-settings'),
      color: LT.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LTRadius.card),
        side: const BorderSide(color: LT.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                // − 92 BPM + (hold to run, press the number to type it)
                Flexible(child: BpmStepper(key: const ValueKey('play-bpm'), bpm: _bpm, onBpm: _setBpm)),
                const SizedBox(width: 8),
                // the tempo of the presses (the pointer's own clock: not
                // the frame the press was drawn in)
                Listener(
                  onPointerDown: (e) {
                    final tempo = _tap.tap(e.timeStamp);
                    if (tempo != null) _setBpm(tempo);
                  },
                  child: Semantics(
                    button: true,
                    child: Container(
                      key: const ValueKey('play-tap-tempo'),
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: LT.surface2,
                        borderRadius: BorderRadius.circular(LTRadius.control),
                        border: Border.all(color: LT.border),
                      ),
                      child: Text(
                        l.playTapTempo,
                        maxLines: 1,
                        style: LTType.inter(size: 13, weight: FontWeight.w700, color: LT.t1),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            _row(
              key: 'play-metronome',
              icon: LtIcons.musicNote,
              title: l.metronomeTitle,
              right: toggle(_metro, (v) {
                setState(() => _metro = v);
                widget.onMetro(v);
              }),
              onTap: () {
                setState(() => _metro = !_metro);
                widget.onMetro(_metro);
              },
            ),
            _row(
              key: 'play-count-in',
              icon: LtIcons.timer,
              title: l.playCountIn,
              sub: l.playCountInSub,
              right: toggle(_countIn, (v) {
                setState(() => _countIn = v);
                widget.onCountIn(v);
              }),
              onTap: () {
                setState(() => _countIn = !_countIn);
                widget.onCountIn(_countIn);
              },
            ),
            _row(
              key: 'play-loop',
              icon: LtIcons.repeat,
              title: l.playLoopRange,
              selected: widget.rangeLoop,
              right: const Padding(
                padding: EdgeInsets.only(right: 6),
                child: Ms(LtIcons.chevronRight, size: 18, color: LT.t3),
              ),
              onTap: () {
                Navigator.of(context).pop();
                widget.onLoop?.call();
              },
            ),
          ],
        ),
      ),
    );
  }
}
