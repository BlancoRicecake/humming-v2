// ui-006 A (docs/specs/ui/ui-006-new-song-start.md): the desktop "how do you
// want to start the new song?" window. Three ways, three cards of the same
// size and look (none is the highlighted one): humming, a MIDI file, an
// empty editor. Tab moves between the cards, Enter picks, Esc closes.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import 'sheets/lt_modal.dart';

enum NewSongStart { hum, midi, blank }

/// The picked way, or null when the window was closed.
///
/// [phone] (ui-024 C): the same three cards without the keyboard's focus
/// ring (a phone has no Tab key: no card is the marked one).
Future<NewSongStart?> showNewSongDialog(BuildContext context, {bool phone = false}) => showLtModal<NewSongStart>(
  context,
  width: 860,
  child: _NewSongDialog(phone: phone),
);

/// One of the three cards. The same surface, border and type whichever it
/// is; the one with the keyboard focus gets a ring (a neutral line, no
/// accent background) and nothing else.
class _StartCard extends StatefulWidget {
  const _StartCard({
    required this.id,
    required this.start,
    required this.icon,
    required this.title,
    required this.text,
    this.first = false,
    this.phone = false,
  });
  final String id, title, text;
  final NewSongStart start;
  final IconData icon;
  final bool first, phone;

  @override
  State<_StartCard> createState() => _StartCardState();
}

class _StartCardState extends State<_StartCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Material(
    color: LT.surface2,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(LTRadius.card),
      side: _focused && !widget.phone ? const BorderSide(color: LT.t1, width: 2) : const BorderSide(color: LT.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: ValueKey(widget.id),
      // the first card has the focus to start with: the ring, no other
      // emphasis
      autofocus: widget.first && !widget.phone,
      focusColor: Colors.transparent,
      onFocusChange: (on) => setState(() => _focused = on),
      onTap: () => Navigator.of(context).pop(widget.start),
      child: Padding(
        padding: const EdgeInsets.all(_NewSongDialog.cardPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Ms(widget.icon, size: 28, color: LT.lime),
            const SizedBox(height: 14),
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1),
            ),
            const SizedBox(height: 6),
            // room for three lines whatever the words: every card is the
            // same size
            SizedBox(
              height: (MediaQuery.textScalerOf(context).scale(12) * 1.5 * 3).ceilToDouble(),
              child: Align(
                alignment: Alignment.topLeft,
                child: Text(
                  widget.text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 12, color: LT.t2, height: 1.4),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NewSongDialog extends StatelessWidget {
  const _NewSongDialog({this.phone = false});
  final bool phone;

  static const double gap = 14, cardPadding = 20;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    Widget card(String key, NewSongStart start, IconData icon, String title, String text, {bool first = false}) =>
        Expanded(child: _StartCard(id: key, start: start, icon: icon, title: title, text: text, first: first, phone: phone));
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop()},
      child: FocusTraversalGroup(
        child: Column(
          key: const ValueKey('new-song-dialog'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l.newSongTitle, style: LTType.inter(size: 18, weight: FontWeight.w800, color: LT.t1)),
                ),
                ExcludeFocus(
                  child: IconBtn(
                    key: const ValueKey('new-song-close'),
                    icon: LtIcons.close,
                    size: 36,
                    tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  card('new-song-hum', NewSongStart.hum, LtIcons.mic, l.newSongHum, l.newSongHumDesc, first: true),
                  const SizedBox(width: gap),
                  card('new-song-midi', NewSongStart.midi, Symbols.upload_file, l.newSongMidi, l.newSongMidiDesc),
                  const SizedBox(width: gap),
                  card('new-song-blank', NewSongStart.blank, Symbols.add_box, l.newSongBlank, l.newSongBlankDesc),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
