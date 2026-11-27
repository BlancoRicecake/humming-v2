// ui-010 B.3 (docs/specs/ui/ui-010-track-kinds-and-surfaces.md): the desktop
// drum screen's "play keys" window. Two columns, the left and the right hand;
// each pad in use shows its key box and the sound on it. Pick a box, press
// the new key. The eight keys (four a hand) are saved for the whole program
// (LoopPrefs.keyboardBindings['drumHands']).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../state/loop_prefs.dart';
import '../../theme/tokens.dart';
import '../desktop_instrument.dart';

/// [left] / [right]: for each pad of that hand, top to bottom, its key slot
/// (0..3 left, 4..7 right) and the sound's name.
Future<void> showDrumKeysDialog(
  BuildContext context, {
  required List<(int slot, String name)> left,
  required List<(int slot, String name)> right,
}) => showDialog<void>(
  context: context,
  builder: (_) => _DrumKeysDialog(left: left, right: right),
);

class _DrumKeysDialog extends StatefulWidget {
  const _DrumKeysDialog({required this.left, required this.right});
  final List<(int, String)> left, right;
  @override
  State<_DrumKeysDialog> createState() => _DrumKeysDialogState();
}

class _DrumKeysDialogState extends State<_DrumKeysDialog> {
  late final List<PhysicalKeyboardKey> _keys = List.of(
    instrumentKeys(
      kDrumHandsGroup,
      LoopPrefs.instance.keyboardBindings.value[kDrumHandsGroup],
    ),
  );
  int? _picked;
  String? _error;

  Set<int> get _shown => {
    for (final (slot, _) in widget.left) slot,
    for (final (slot, _) in widget.right) slot,
  };

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final slot = _picked;
    if (slot == null || event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      setState(() {
        _picked = null;
        _error = null;
      });
      return KeyEventResult.handled;
    }
    final key = event.physicalKey;
    final l = L10n.of(context);
    setState(() {
      final other = _keys.indexOf(key);
      if (!allowedInstrumentKeys.contains(key)) {
        _error = l.drumKeysNotAllowed;
      } else if (other >= 0 && other != slot && _shown.contains(other)) {
        _error = l.drumKeysTaken;
      } else {
        // a key held by a pad that is not in use now: the two trade places
        if (other >= 0 && other != slot) _keys[other] = _keys[slot];
        _keys[slot] = key;
        _picked = null;
        _error = null;
      }
    });
    return KeyEventResult.handled;
  }

  Widget _column(String title, List<(int, String)> pads) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: LTType.inter(size: 11, weight: FontWeight.w700, color: LT.t3)),
        const SizedBox(height: 6),
        for (final (slot, name) in pads)
          Container(
            height: 36,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: LT.border)),
            ),
            child: Row(
              children: [
                GestureDetector(
                  key: ValueKey('drum-key-slot-$slot'),
                  behavior: HitTestBehavior.opaque,
                  onTap:
                      () => setState(() {
                        _picked = slot;
                        _error = null;
                      }),
                  child: Container(
                    width: 34,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: LT.bg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: _picked == slot ? LT.amber : LT.borderStrong,
                        width: _picked == slot ? 1.5 : 1,
                      ),
                    ),
                    child: Text(
                      _picked == slot ? '…' : instrumentKeyLabel(_keys[slot]),
                      style: LTType.mono(
                        size: 12,
                        weight: FontWeight.w700,
                        color: _picked == slot ? LT.amber : LT.t1,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(size: 13, color: LT.t1),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Focus(
      autofocus: true,
      onKeyEvent: _key,
      child: Dialog(
        key: const ValueKey('drum-keys-dialog'),
        backgroundColor: LT.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LTRadius.card),
          side: const BorderSide(color: LT.border),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.drumKeysTitle, style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.t1)),
                const SizedBox(height: 8),
                Text(l.drumKeysHint, style: LTType.inter(size: 12, color: LT.t2)),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _column(l.drumHandLeft, widget.left),
                    const SizedBox(width: 16),
                    _column(l.drumHandRight, widget.right),
                  ],
                ),
                SizedBox(
                  height: 22,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child:
                        _error == null
                            ? null
                            : Text(
                              _error!,
                              key: const ValueKey('drum-keys-error'),
                              style: LTType.inter(size: 12, color: LT.danger),
                            ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      key: const ValueKey('drum-keys-reset'),
                      onPressed:
                          () => setState(() {
                            _keys.setAll(0, drumHandKeys);
                            _picked = null;
                            _error = null;
                          }),
                      child: Text(l.drumKeysReset, style: const TextStyle(color: LT.lime)),
                    ),
                    TextButton(
                      key: const ValueKey('drum-keys-cancel'),
                      onPressed: () => Navigator.pop(context),
                      child: Text(l.cancel, style: const TextStyle(color: LT.lime)),
                    ),
                    const SizedBox(width: 4),
                    FilledButton(
                      key: const ValueKey('drum-keys-save'),
                      style: FilledButton.styleFrom(backgroundColor: LT.lime, foregroundColor: LT.bg),
                      // (a box still waiting for its key: finish or Esc first)
                      onPressed:
                          _picked != null
                              ? null
                              : () {
                                LoopPrefs.instance.setKeyboardBindings(
                                  kDrumHandsGroup,
                                  [for (final k in _keys) k.usbHidUsage],
                                );
                                Navigator.pop(context);
                              },
                      child: Text(l.save),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
