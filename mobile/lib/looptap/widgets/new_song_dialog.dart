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
Future<NewSongStart?> showNewSongDialog(BuildContext context) => showLtModal<NewSongStart>(
  context,
  width: 860,
  child: const _NewSongDialog(),
);

class _NewSongDialog extends StatelessWidget {
  const _NewSongDialog();

  static const double gap = 14, cardPadding = 20;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    Widget card(String key, NewSongStart start, IconData icon, String title, String text, {bool first = false}) => Expanded(
      child: Material(
        color: LT.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LTRadius.card),
          side: const BorderSide(color: LT.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(key),
          // the first card has the focus to start with: a focus ring, no
          // other emphasis
          autofocus: first,
          focusColor: LT.lime.withValues(alpha: .10),
          onTap: () => Navigator.of(context).pop(start),
          child: Padding(
            padding: const EdgeInsets.all(cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Ms(icon, size: 28, color: LT.lime),
                const SizedBox(height: 14),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1),
                ),
                const SizedBox(height: 6),
                // room for three lines whatever the words: every card is
                // the same size
                SizedBox(
                  height: (MediaQuery.textScalerOf(context).scale(12) * 1.5 * 3).ceilToDouble(),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                      text,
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
      ),
    );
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
