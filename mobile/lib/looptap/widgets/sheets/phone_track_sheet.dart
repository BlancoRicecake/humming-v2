// ui-020 F (docs/specs/ui/ui-020-phone-editor-skeleton.md "F. 트랙 창"): the
// phone's track window, opened by a long press on a track's name in the
// arrange view. The desktop track menu's entries with the same names and
// handlers (rename, instrument, duplicate, clear, delete), plus what the
// phone has nowhere else: Pan (it left the mixer) and move up / down (the
// long press no longer starts a reorder drag).
//
// (2026-12-03, the owner: what the desktop no longer has keeps no button on
// the phone. "Turn groove off" was here; a track's groove stays in the song
// and plays, as on the desktop, with no control on either.)
//
// The window only shows; the editor owns the values and the handlers.
// [read] is asked again after every change made while the window is open.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';

class PhoneTrackSheetData {
  const PhoneTrackSheetData({
    required this.name,
    required this.summary,
    required this.icon,
    required this.color,
    required this.instrument,
    required this.pan,
    required this.canMoveUp,
    required this.canMoveDown,
    this.locked = false,
  });

  final String name;

  /// "13 notes · 2 bars" (blank = nothing to say).
  final String summary;
  final IconData icon;
  final Color color;

  /// The instrument's name; null = no "change instrument" row (vocal).
  final String? instrument;

  /// -1 (left) .. 1 (right).
  final double pan;
  final bool canMoveUp, canMoveDown;

  /// Song preview / recording: nothing changes.
  final bool locked;
}

/// Opens the track window. The entries that lead somewhere else (rename,
/// instrument, duplicate, clear, delete) close it first; Pan and move up /
/// down act in place.
Future<void> showPhoneTrackSheet(
  BuildContext context, {
  required PhoneTrackSheetData Function() read,
  required VoidCallback onRename,
  required VoidCallback onInstrument,
  required ValueChanged<double> onPan,
  required VoidCallback onPanReset,
  required VoidCallback onDuplicate,
  required VoidCallback onClear,
  required VoidCallback onDelete,
  required VoidCallback onMoveUp,
  required VoidCallback onMoveDown,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: .65),
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder:
        (context, _, _) => SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 724),
                child: _PhoneTrackSheet(
                  read: read,
                  onRename: onRename,
                  onInstrument: onInstrument,
                  onPan: onPan,
                  onPanReset: onPanReset,
                  onDuplicate: onDuplicate,
                  onClear: onClear,
                  onDelete: onDelete,
                  onMoveUp: onMoveUp,
                  onMoveDown: onMoveDown,
                ),
              ),
            ),
          ),
        ),
    transitionBuilder:
        (_, anim, _, child) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween(begin: .97, end: 1.0).animate(anim),
            child: child,
          ),
        ),
  );
}

class _PhoneTrackSheet extends StatefulWidget {
  const _PhoneTrackSheet({
    required this.read,
    required this.onRename,
    required this.onInstrument,
    required this.onPan,
    required this.onPanReset,
    required this.onDuplicate,
    required this.onClear,
    required this.onDelete,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final PhoneTrackSheetData Function() read;
  final VoidCallback onRename, onInstrument, onPanReset, onDuplicate, onClear, onDelete;
  final VoidCallback onMoveUp, onMoveDown;
  final ValueChanged<double> onPan;

  @override
  State<_PhoneTrackSheet> createState() => _PhoneTrackSheetState();
}

class _PhoneTrackSheetState extends State<_PhoneTrackSheet> {
  /// Close, then do [action] (it opens the next window or changes the song).
  void _leave(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  /// Do [action] and show the new values.
  void _stay(VoidCallback action) {
    action();
    setState(() {});
  }

  String _panText(L10n l, double pan) {
    final n = (pan.abs() * 100).round();
    if (n == 0) return l.balanceCenter;
    return pan < 0 ? l.balanceLeft(n) : l.balanceRight(n);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final d = widget.read();
    final locked = d.locked;
    VoidCallback? unlessLocked(VoidCallback f) => locked ? null : f;

    final left = <Widget>[
      _row('track-sheet-rename', LtIcons.edit, l.trackMenuRename, unlessLocked(() => _leave(widget.onRename))),
      if (d.instrument != null)
        _row(
          'track-sheet-instrument',
          LtIcons.piano,
          l.trackMenuInstrument,
          unlessLocked(() => _leave(widget.onInstrument)),
          detail: d.instrument,
          chevron: true,
        ),
      _panRow(l, d),
      Row(
        children: [
          Expanded(
            child: _row(
              'track-sheet-up',
              Symbols.arrow_upward,
              l.phoneTrackMoveUp,
              locked || !d.canMoveUp ? null : () => _stay(widget.onMoveUp),
              shrink: true,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _row(
              'track-sheet-down',
              Symbols.arrow_downward,
              l.phoneTrackMoveDown,
              locked || !d.canMoveDown ? null : () => _stay(widget.onMoveDown),
              shrink: true,
            ),
          ),
        ],
      ),
    ];
    final right = <Widget>[
      _row('track-sheet-duplicate', LtIcons.copy, l.trackMenuDuplicate, unlessLocked(() => _leave(widget.onDuplicate))),
      _row('track-sheet-clear', LtIcons.backspace, l.trackMenuClear, unlessLocked(() => _leave(widget.onClear))),
      _row(
        'track-sheet-delete',
        LtIcons.delete,
        l.trackMenuDelete,
        unlessLocked(() => _leave(widget.onDelete)),
        color: LT.danger,
      ),
    ];
    Widget column(List<Widget> rows) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: 8),
          row,
        ],
      ],
    );

    return Material(
      key: const ValueKey('phone-track-sheet'),
      color: LT.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LTRadius.card),
        side: const BorderSide(color: LT.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 46,
            child: Row(
              children: [
                const SizedBox(width: 16),
                Ms(d.icon, size: 18, color: d.color),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          d.name,
                          key: const ValueKey('track-sheet-name'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: LTType.inter(size: 15, weight: FontWeight.w800),
                        ),
                      ),
                      if (d.summary.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            d.summary,
                            key: const ValueKey('track-sheet-summary'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.inter(size: 12, color: LT.t3),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Tooltip(
                  message: l.close,
                  child: Semantics(
                    button: true,
                    label: l.close,
                    excludeSemantics: true,
                    child: GestureDetector(
                      key: const ValueKey('track-sheet-close'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(context).pop(),
                      child: const SizedBox(
                        width: 48,
                        height: 46,
                        child: Center(child: Ms(LtIcons.close, size: 20, color: LT.t2)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: column(left)),
                  const SizedBox(width: 10),
                  Expanded(child: column(right)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration get _box => BoxDecoration(
    color: LT.surface2,
    borderRadius: BorderRadius.circular(LTRadius.control),
    border: Border.all(color: LT.border),
  );

  Widget _row(
    String key,
    IconData icon,
    String label,
    VoidCallback? onTap, {
    String? detail,
    bool chevron = false,
    Color? color,
    bool shrink = false,
  }) {
    final ink = onTap == null ? LT.t3 : color ?? LT.t1;
    final style = LTType.inter(size: 13, weight: FontWeight.w700, color: ink);
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: _box,
          child: Row(
            children: [
              Ms(icon, size: 18, color: onTap == null ? LT.t3 : color ?? LT.t2),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // (the two half-width buttons: the words get smaller
                    // where they would be cut to the same "Move …")
                    if (shrink)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(label, maxLines: 1, softWrap: false, style: style),
                      )
                    else
                      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
                    if (detail != null && detail.isNotEmpty)
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LTType.inter(size: 11, color: LT.t3),
                      ),
                  ],
                ),
              ),
              if (chevron) Ms(LtIcons.chevronRight, size: 18, color: LT.t3),
            ],
          ),
        ),
      ),
    );
  }

  /// Pan: a slider (left .. right), what it reads, and a double tap for the
  /// centre.
  Widget _panRow(L10n l, PhoneTrackSheetData d) {
    final pan = d.pan.clamp(-1.0, 1.0).toDouble();
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.only(left: 12, right: 12),
      decoration: _box,
      child: LayoutBuilder(
        builder: (context, box) {
          // (wide words, large text: the name and the value get smaller,
          // the slider keeps at least three tenths of the row)
          final room = math.max(0.0, box.maxWidth - 28);
          return Row(
            children: [
              const Ms(Symbols.sync_alt, size: 18, color: LT.t2),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: room * .4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l.inspectorBalance,
                    maxLines: 1,
                    softWrap: false,
                    style: LTType.inter(size: 13, weight: FontWeight.w700),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  key: const ValueKey('track-sheet-pan-reset'),
                  onDoubleTap: d.locked ? null : () => _stay(widget.onPanReset),
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                    ),
                    child: Slider(
                      key: const ValueKey('track-sheet-pan'),
                      min: -1,
                      max: 1,
                      value: pan,
                      activeColor: d.color,
                      semanticFormatterCallback: (v) => '${l.inspectorBalance} ${_panText(l, v)}',
                      onChanged: d.locked ? null : (v) => _stay(() => widget.onPan(v)),
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: 44, maxWidth: math.max(44, room * .3)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    _panText(l, pan),
                    key: const ValueKey('track-sheet-pan-label'),
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    softWrap: false,
                    style: LTType.inter(size: 12, color: LT.t2),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
