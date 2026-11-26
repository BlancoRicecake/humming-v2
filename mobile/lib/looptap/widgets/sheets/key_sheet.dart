// LoopTap — Key & scale sheet (README §6). 12 root buttons + 4 scales.
// "Only in-key notes show on the pads — you can't play a wrong note."
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../music/theory.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import 'lt_modal.dart';

/// Localized display name for a `kScales` id. The scale table lives in
/// music/theory.dart (no BuildContext there), so the label is resolved here and
/// shared by the key sheet, the editor's key pill and the song cards.
String ltScaleLabel(L10n l, String scale) => switch (scale) {
      'minor' => l.keyPickerMinor,
      'major' => l.keyPickerMajor,
      'pentatonic' => l.ltScalePenta,
      'dorian' => l.ltScaleDorian,
      _ => scale,
    };

/// ui-007 E: the scale name in the desktop editor (key window, top bar):
/// `chromatic` reads "크로매틱" there. Phones, tablets and the song cards keep
/// [ltScaleLabel] as it is (Heo, 2026-11-26).
String ltScaleLabelDesktop(L10n l, String scale) =>
    scale == 'chromatic' ? l.scaleChromatic : ltScaleLabel(l, scale);

/// [onPick]: every tap on a root / scale applies at once (phones, tablets, the
/// guided start).
///
/// [onApply] (ui-007 E, the desktop editor): taps only change the choice in
/// the window; the main button applies it, with whether the notes move to the
/// new key too. Cancel, Esc or a click outside change nothing. [onPick] is
/// not called then.
Future<void> showKeySheet(
  BuildContext context, {
  required String root,
  required String scale,
  required void Function(String root, String scale) onPick,
  void Function(String root, String scale, bool moveNotes)? onApply,
}) {
  return showLtModal(
    context,
    width: onApply == null ? 420 : 452,
    child: _KeySheet(
      initialRoot: root,
      initialScale: scale,
      onPick: onPick,
      onApply: onApply,
    ),
  );
}

class _KeySheet extends StatefulWidget {
  const _KeySheet({
    required this.initialRoot,
    required this.initialScale,
    required this.onPick,
    this.onApply,
  });
  final String initialRoot;
  final String initialScale;
  final void Function(String, String) onPick;
  final void Function(String, String, bool)? onApply;

  @override
  State<_KeySheet> createState() => _KeySheetState();
}

class _KeySheetState extends State<_KeySheet> {
  late String _root = widget.initialRoot;
  late String _scale = widget.initialScale;

  /// ui-007 E.3: on every time the window opens.
  bool _moveNotes = true;

  bool get _confirm => widget.onApply != null;

  void _pick(String r, String s) {
    setState(() {
      _root = r;
      _scale = s;
    });
    if (!_confirm) widget.onPick(r, s);
  }

  void _apply() {
    widget.onApply!(_root, _scale, _moveNotes);
    Navigator.of(context).pop();
  }

  /// ui-007 E.3–E.4: the "move my notes" check and Cancel / "A minor → C
  /// major" below the scale grid.
  List<Widget> _confirmFooter(L10n l) {
    final changed = _root != widget.initialRoot || _scale != widget.initialScale;
    String name(String root, String scale) =>
        '$root ${ltScaleLabelDesktop(l, scale)}';
    return [
      const SizedBox(height: 16),
      Semantics(
        checked: _moveNotes,
        child: InkWell(
          key: const ValueKey('key-move-notes'),
          onTap: () => setState(() => _moveNotes = !_moveNotes),
          borderRadius: BorderRadius.circular(LTRadius.control),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _moveNotes ? LT.lime.withValues(alpha: 0.08) : LT.surface2,
              borderRadius: BorderRadius.circular(LTRadius.control),
              border: Border.all(color: _moveNotes ? LT.lime : LT.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Ms(
                  _moveNotes
                      ? Symbols.check_box
                      : Symbols.check_box_outline_blank,
                  size: 20,
                  color: _moveNotes ? LT.lime : LT.t2,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.keyMoveNotes,
                        style: LTType.inter(
                          size: 13,
                          weight: FontWeight.w700,
                          color: LT.t1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l.keyMoveNotesHint,
                        style: LTType.inter(size: 12, color: LT.t2),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      // right-aligned; the long main button wraps under Cancel when it must
      SizedBox(
        width: double.infinity,
        child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 10,
        runSpacing: 8,
        children: [
          TextButton(
            key: const ValueKey('key-cancel'),
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              minimumSize: const Size(64, 40),
              foregroundColor: LT.t1,
              backgroundColor: LT.surface2,
              shape: const StadiumBorder(side: BorderSide(color: LT.border)),
            ),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const ValueKey('key-apply'),
            onPressed: changed ? _apply : null,
            style: FilledButton.styleFrom(minimumSize: const Size(48, 40)),
            child: Text(
              l.keyApply(
                name(widget.initialRoot, widget.initialScale),
                name(_root, _scale),
                _scale,
              ),
            ),
          ),
        ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l.ltKeySheetTitle, style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1)),
        const SizedBox(height: 14),
        LtLabel(l.ltKeyRoot),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 6,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          // the confirm window also holds the check and the buttons: slightly
          // shorter cells keep it inside a 960x600 window without scrolling
          childAspectRatio: _confirm ? 1.75 : 1.6,
          children: [
            for (final r in kNoteNames)
              _PickButton(
                label: r,
                selected: r == _root,
                onTap: () => _pick(r, _scale),
              ),
          ],
        ),
        const SizedBox(height: 16),
        LtLabel(l.ltKeyScale),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: _confirm ? 5.2 : 4.2,
          children: [
            for (final s in kScales.keys)
              _PickButton(
                label: _confirm ? ltScaleLabelDesktop(l, s) : ltScaleLabel(l, s),
                selected: s == _scale,
                tinted: true,
                onTap: () => _pick(_root, s),
              ),
          ],
        ),
        if (_confirm)
          ..._confirmFooter(l)
        else ...[
          const SizedBox(height: 14),
          Text(l.ltKeyHint, style: LTType.inter(size: 11, color: LT.t3)),
        ],
      ],
    );
  }
}

class _PickButton extends StatelessWidget {
  const _PickButton({required this.label, required this.selected, required this.onTap, this.tinted = false});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? (tinted ? LT.lime.withValues(alpha: 0.12) : LT.lime) : LT.surface2;
    final fg = selected ? (tinted ? LT.lime : LT.bg) : LT.t1;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? LT.lime : LT.border),
        ),
        child: Text(label, style: LTType.inter(size: 13, weight: FontWeight.w700, color: fg)),
      ),
    );
  }
}
