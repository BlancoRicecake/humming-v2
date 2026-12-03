// ui-025 E (PWO-06, docs/specs/ui/ui-025-phone-sheets.md): the phone's
// playback settings. A small window right under the top bar's BPM chip:
// the tempo (− number +, "tap tempo"), the metronome, the count-in, and the
// way to the range loop. No title, no close button: a press outside or
// "back" puts it away.
//
// ui-030 C (PWO-10, docs/specs/ui/ui-030-phone-small-sheets.md): the range
// loop is a second page of the same window ("<" goes back): whole section
// or a range, the range's first and last bar (− / +), "from the start",
// and the solo comparison when a track is soloed.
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

/// ui-030 C: what the range-loop page shows. Read again after every press
/// (the values are the editor's).
class PhoneLoopView {
  const PhoneLoopView({
    required this.bars,
    required this.first,
    required this.last,
    required this.ranged,
    this.soloCount = 0,
    this.bypassSolo = false,
    this.enabled = true,
  });

  /// The section's bars; the range's first and last bar (from 1, both in).
  final int bars, first, last;

  /// A range is looped (not the whole section).
  final bool ranged;
  final int soloCount;
  final bool bypassSolo;

  /// Not while a take is recorded or the whole song plays.
  final bool enabled;
}

/// ui-030 C: the range loop's values and what its buttons do.
class PhoneLoop {
  const PhoneLoop({
    required this.view,
    required this.onBars,
    required this.onRanged,
    required this.onRestart,
    required this.onCompare,
    required this.onClearSolo,
  });
  final PhoneLoopView Function() view;
  final void Function(int first, int last) onBars;
  final ValueChanged<bool> onRanged;
  final VoidCallback onRestart, onCompare, onClearSolo;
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
  PhoneLoop? loop,
}) {
  return showGeneralDialog<void>(
    context: context,
    // (the window closes a press outside by itself: "back" on the range
    // page goes to the settings, a press outside closes the window)
    barrierDismissible: false,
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
            loop: loop,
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
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).pop(),
                excludeFromSemantics: true,
              ),
            ),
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
    required this.loop,
  });
  final int bpm;
  final ValueChanged<int> onBpm;
  final bool metro, countIn;
  final ValueChanged<bool> onMetro, onCountIn;
  final PhoneLoop? loop;

  @override
  State<_PlaybackPanel> createState() => _PlaybackPanelState();
}

class _PlaybackPanelState extends State<_PlaybackPanel> {
  late int _bpm = widget.bpm;
  late bool _metro = widget.metro;
  late bool _countIn = widget.countIn;
  final _tap = TapTempo();

  /// ui-030 C: the range-loop page is shown.
  bool _loopPage = false;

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

  /// A press on the range-loop page: the editor does it, the page reads
  /// the values again.
  void _loopDo(VoidCallback f) {
    f();
    if (mounted) setState(() {});
  }

  /// − number + for one bar of the range (each press area 44).
  Widget _barStepper(String id, String label, int value, int? less, int? more, ValueChanged<int> set) {
    Widget button(String key, IconData icon, int? to, String word) => Semantics(
      button: true,
      enabled: to != null,
      label: '$label $word',
      child: InkWell(
        key: ValueKey(key),
        onTap: to == null ? null : () => set(to),
        borderRadius: BorderRadius.circular(LTRadius.control),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(child: Ms(icon, size: 18, color: to == null ? LT.t3.withValues(alpha: .45) : LT.t1)),
        ),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        color: LT.surface2,
        borderRadius: BorderRadius.circular(LTRadius.control),
        border: Border.all(color: LT.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button('$id-less', LtIcons.remove, less, '−'),
          Semantics(
            label: label,
            child: SizedBox(
              width: 28,
              child: Text(
                '$value',
                key: ValueKey('$id-value'),
                maxLines: 1,
                textAlign: TextAlign.center,
                style: LTType.mono(size: 14, weight: FontWeight.w700, color: LT.t1),
              ),
            ),
          ),
          button('$id-more', LtIcons.add, more, '+'),
        ],
      ),
    );
  }

  /// One of two: the whole section, or the range.
  Widget _loopChoice(String key, String label, bool on, VoidCallback onTap) => Expanded(
    child: Semantics(
      button: true,
      selected: on,
      child: InkWell(
        key: ValueKey(key),
        onTap: onTap,
        borderRadius: BorderRadius.circular(LTRadius.control),
        child: Container(
          height: 44,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: on ? LT.lime.withValues(alpha: .14) : LT.surface2,
            borderRadius: BorderRadius.circular(LTRadius.control),
            border: Border.all(color: on ? LT.lime : LT.border),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LTType.inter(size: 13, weight: FontWeight.w700, color: on ? LT.lime : LT.t1),
          ),
        ),
      ),
    ),
  );

  Widget _loopButton(String key, String label, VoidCallback onTap, {IconData? icon, bool on = false}) => Semantics(
    button: true,
    child: InkWell(
      key: ValueKey(key),
      onTap: onTap,
      borderRadius: BorderRadius.circular(LTRadius.control),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: LT.surface2,
          borderRadius: BorderRadius.circular(LTRadius.control),
          border: Border.all(color: on ? LT.lime : LT.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: LT.t2), const SizedBox(width: 6)],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LTType.inter(size: 13, weight: FontWeight.w700, color: on ? LT.lime : LT.t1),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// ui-030 C: the range-loop page.
  List<Widget> _loopBody(L10n l, PhoneLoop loop) {
    final v = loop.view();
    void bars(int first, int last) => _loopDo(() => loop.onBars(first, last));
    return [
      Row(
        children: [
          Tooltip(
            message: MaterialLocalizations.of(context).backButtonTooltip,
            child: InkWell(
              key: const ValueKey('play-loop-back'),
              onTap: () => setState(() => _loopPage = false),
              borderRadius: BorderRadius.circular(LTRadius.control),
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Center(child: Ms(LtIcons.arrowBack, size: 20, color: LT.t1)),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              l.playLoopRange,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.t1),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      IgnorePointer(
        ignoring: !v.enabled,
        child: Opacity(
          opacity: v.enabled ? 1 : .4,
          child: Column(
            key: const ValueKey('play-loop-page'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _loopChoice('loop-whole', l.auditionFullLoop, !v.ranged, () => _loopDo(() => loop.onRanged(false))),
                  const SizedBox(width: 6),
                  _loopChoice('loop-range', l.phoneLoopRangeOnly, v.ranged, () => _loopDo(() => loop.onRanged(true))),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      l.auditionBarsLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 13, weight: FontWeight.w600, color: LT.t2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // (the first bar pushes the last one along, and the last
                  // one pulls the first: the first never passes the last)
                  _barStepper(
                    'loop-start',
                    l.auditionFirstBar,
                    v.first,
                    v.first > 1 ? v.first - 1 : null,
                    v.first < v.bars ? v.first + 1 : null,
                    (n) => bars(n, n > v.last ? n : v.last),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text('–', style: LTType.inter(size: 13, color: LT.t3)),
                  ),
                  _barStepper(
                    'loop-end',
                    l.auditionLastBar,
                    v.last,
                    v.last > 1 ? v.last - 1 : null,
                    v.last < v.bars ? v.last + 1 : null,
                    (n) => bars(n < v.first ? n : v.first, n),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _loopButton(
                    'loop-restart',
                    l.phoneLoopFromStart,
                    () => _loopDo(loop.onRestart),
                    icon: Icons.first_page,
                  ),
                  // (only once a track is soloed)
                  if (v.soloCount > 0) ...[
                    _loopButton(
                      'loop-compare',
                      v.bypassSolo ? l.soloCompareBack : l.auditionSoloCompare(v.soloCount),
                      () => _loopDo(loop.onCompare),
                      on: !v.bypassSolo,
                    ),
                    _loopButton('loop-clear-solo', l.auditionClearSolo, () => _loopDo(loop.onClearSolo)),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final loop = widget.loop;
    Widget toggle(bool on, ValueChanged<bool> set) =>
        Switch(value: on, onChanged: set, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap);
    final page = _loopPage && loop != null;
    return PopScope(
      // "back" on the range-loop page goes to the settings
      canPop: !page,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && mounted) setState(() => _loopPage = false);
      },
      child: Material(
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
            children:
                page
                    ? _loopBody(l, loop)
                    : [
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
                      if (loop != null)
                        _row(
                          key: 'play-loop',
                          icon: LtIcons.repeat,
                          title: l.playLoopRange,
                          selected: loop.view().ranged,
                          right: const Padding(
                            padding: EdgeInsets.only(right: 6),
                            child: Ms(LtIcons.chevronRight, size: 18, color: LT.t3),
                          ),
                          onTap: () => setState(() => _loopPage = true),
                        ),
                    ],
          ),
        ),
      ),
    );
  }
}
