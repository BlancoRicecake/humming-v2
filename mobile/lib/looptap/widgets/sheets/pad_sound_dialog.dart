// ui-010 C / D (the desktop sample pad screen): the "pad sound" window.
//
// "Built-in sounds": all fifteen, in three columns. "My sounds" (05d): the
// sounds the user recorded, with "record" under the list. A click plays a
// sound and gives it to the pad at once, and the window stays open so
// several can be tried.
import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../music/pad_sounds.dart';
import '../../state/my_sound_library.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../surfaces/drum_surface.dart';
import 'lt_modal.dart';
import 'my_sound_review_dialog.dart';

/// The built-in sounds a pad can have, in the window's order: the kit first,
/// then the percussion.
const List<String> kPadSoundKinds = [
  'kick',
  'snare',
  'hihat',
  'crash',
  'ride',
  'rimshot',
  'clap',
  'shaker',
  'tambourine',
  'cowbell',
  'maracas',
  'claves',
  'woodhi',
  'woodlo',
  'triangle',
];

/// [keyLabel]: the pad's play key ("A"). [current]: its sound. [others]: the
/// sounds the other pads have (not offered: two pads with one sound would be
/// one row). [onPick] gives the pad that sound (the caller plays it).
/// True = "remove this pad" was pressed.
///
/// My sounds: [songSounds] are the recorded sounds this song's pads use (id
/// → name), listed even when the library no longer has them; [onListen]
/// plays a sound without picking it; [onBeforeRecord] runs before the
/// microphone opens.
Future<bool> showPadSoundDialog(
  BuildContext context, {
  required String keyLabel,
  required String current,
  required Set<String> others,
  required bool canRemove,
  required ValueChanged<String> onPick,
  Map<String, String> songSounds = const {},
  ValueChanged<String>? onListen,
  VoidCallback? onBeforeRecord,
}) async {
  final remove = await showLtModal<bool>(
    context,
    width: 460,
    child: _PadSoundDialog(
      keyLabel: keyLabel,
      current: current,
      others: others,
      canRemove: canRemove,
      onPick: onPick,
      songSounds: songSounds,
      onListen: onListen,
      onBeforeRecord: onBeforeRecord,
    ),
  );
  return remove ?? false;
}

class _PadSoundDialog extends StatefulWidget {
  const _PadSoundDialog({
    required this.keyLabel,
    required this.current,
    required this.others,
    required this.canRemove,
    required this.onPick,
    required this.songSounds,
    required this.onListen,
    required this.onBeforeRecord,
  });
  final String keyLabel, current;
  final Set<String> others;
  final bool canRemove;
  final ValueChanged<String> onPick;
  final Map<String, String> songSounds;
  final ValueChanged<String>? onListen;
  final VoidCallback? onBeforeRecord;

  @override
  State<_PadSoundDialog> createState() => _PadSoundDialogState();
}

class _PadSoundDialogState extends State<_PadSoundDialog> {
  late String _current = widget.current;
  late bool _mine = isMySoundKind(widget.current);
  final MySoundLibrary _library = MySoundLibrary.instance;

  @override
  void initState() {
    super.initState();
    _library.addListener(_changed);
  }

  @override
  void dispose() {
    _library.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _pick(String kind) {
    widget.onPick(kind);
    setState(() => _current = kind);
  }

  Widget _tab(String key, String text, {required bool on, required VoidCallback onTap}) => Semantics(
    button: true,
    selected: on,
    child: GestureDetector(
      key: ValueKey(key),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? LT.lime : Colors.transparent,
          borderRadius: BorderRadius.circular(LTRadius.pill),
        ),
        child: Text(
          text,
          style: LTType.inter(
            size: 12,
            weight: FontWeight.w800,
            color: on ? LT.bg : LT.t1,
          ),
        ),
      ),
    ),
  );

  Widget _sound(L10n l, String kind) {
    final spec = kDrumSpecs[kind]!;
    final on = kind == _current;
    final taken = widget.others.contains(kind);
    final body = Semantics(
      button: true,
      selected: on,
      enabled: !taken,
      child: GestureDetector(
        key: ValueKey('pad-sound-$kind'),
        behavior: HitTestBehavior.opaque,
        onTap: taken ? null : () => _pick(kind),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: on ? LT.amber : LT.surface2,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? LT.amber : LT.border),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  spec.short,
                  style: LTType.inter(
                    size: 11,
                    weight: FontWeight.w800,
                    color: on ? LT.bg : spec.color,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  drumLabel(l, kind),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(
                    size: 13,
                    weight: on ? FontWeight.w800 : FontWeight.w500,
                    color: on ? LT.bg : LT.t1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!taken) return body;
    return Tooltip(
      message: l.padSoundUsed,
      child: Opacity(opacity: .35, child: body),
    );
  }

  List<Widget> _builtIn(L10n l) => [
    for (var row = 0; row < kPadSoundKinds.length; row += 3) ...[
      if (row > 0) const SizedBox(height: 6),
      Row(
        children: [
          for (var i = row; i < row + 3; i++) ...[
            if (i > row) const SizedBox(width: 6),
            Expanded(
              child:
                  i < kPadSoundKinds.length
                      ? _sound(l, kPadSoundKinds[i])
                      : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    ],
  ];

  /// One recorded sound: listen, its name and length; a click gives it to
  /// the pad. [inLibrary] false: a sound only this song still has.
  Widget _mySound(L10n l, {required String id, required String name, int? ms, required bool inLibrary}) {
    final kind = mySoundKind(id);
    final on = kind == _current;
    final taken = widget.others.contains(kind);
    final there = _library.hasFile(id);
    final usable = there && !taken;
    final row = Container(
      height: 40,
      padding: const EdgeInsets.only(left: 4, right: 10),
      decoration: BoxDecoration(
        color: on ? kMySoundColor.withValues(alpha: .18) : LT.surface2,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: on ? kMySoundColor : LT.border),
      ),
      child: Row(
        children: [
          IconBtn(
            key: ValueKey('my-sound-play-$id'),
            icon: LtIcons.playArrow,
            size: 32,
            color: kMySoundColor,
            tooltip: l.mySoundPlay,
            onTap: there ? () => widget.onListen?.call(kind) : null,
          ),
          const SizedBox(width: 4),
          Expanded(
            flex: 2,
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LTType.inter(
                size: 13,
                weight: on ? FontWeight.w800 : FontWeight.w600,
                color: LT.t1,
              ),
            ),
          ),
          if (!there)
            Flexible(
              child: Text(
                l.mySoundMissing,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LTType.inter(size: 11, color: LT.t3),
              ),
            )
          else if (!inLibrary) ...[
            Flexible(
              child: Text(
                l.mySoundOnlyInSong,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LTType.inter(size: 11, color: LT.t3),
              ),
            ),
            const SizedBox(width: 6),
            TextButton(
              key: ValueKey('my-sound-adopt-$id'),
              onPressed: _library.full ? null : () => _library.adopt(id, name),
              style: TextButton.styleFrom(
                foregroundColor: LT.lime,
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: LTType.inter(size: 11, weight: FontWeight.w700),
              ),
              child: Text(l.mySoundAdopt),
            ),
          ] else if (ms != null)
            Text(
              l.mySoundSeconds((ms / 1000).toStringAsFixed(1)),
              style: LTType.mono(size: 11, color: LT.t2),
            ),
        ],
      ),
    );
    final body = Semantics(
      button: true,
      selected: on,
      enabled: usable,
      child: GestureDetector(
        key: ValueKey('my-sound-$id'),
        behavior: HitTestBehavior.opaque,
        onTap: usable ? () => _pick(kind) : null,
        child: row,
      ),
    );
    if (usable) return body;
    return Tooltip(
      message: taken ? l.padSoundUsed : l.mySoundMissing,
      child: Opacity(opacity: taken ? .35 : .6, child: body),
    );
  }

  Future<void> _record() async {
    final sound = await recordMySound(context, onBeforeRecord: widget.onBeforeRecord);
    if (sound == null || !mounted) return;
    _pick(sound.kind);
  }

  List<Widget> _mySounds(L10n l) {
    final sounds = _library.sounds;
    final listed = {for (final s in sounds) s.id};
    final songOnly = [
      for (final e in widget.songSounds.entries)
        if (!listed.contains(e.key)) e,
    ];
    final rows = <Widget>[
      for (final s in sounds) _mySound(l, id: s.id, name: s.name, ms: s.ms, inLibrary: true),
      for (final e in songOnly) _mySound(l, id: e.key, name: e.value, inLibrary: false),
    ];
    final full = _library.full;
    Widget soon(Widget child) => Tooltip(message: l.padSoundSoon, child: Opacity(opacity: .45, child: child));
    return [
      if (rows.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Text(
            l.mySoundEmpty,
            key: const ValueKey('my-sound-empty'),
            textAlign: TextAlign.center,
            style: LTType.inter(size: 13, color: LT.t2),
          ),
        )
      else
        ConstrainedBox(
          // five rows; more scroll
          constraints: const BoxConstraints(maxHeight: 5 * 40 + 4 * 6),
          child: ListView.separated(
            key: const ValueKey('my-sound-list'),
            shrinkWrap: true,
            itemCount: rows.length,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (_, i) => rows[i],
          ),
        ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const ValueKey('my-sound-record'),
              onPressed: full ? null : _record,
              style: OutlinedButton.styleFrom(
                foregroundColor: LT.danger,
                disabledForegroundColor: LT.t3,
                minimumSize: const Size(0, 40),
                side: BorderSide(color: full ? LT.border : LT.danger),
              ),
              icon: Ms(LtIcons.mic, size: 16, color: full ? LT.t3 : LT.danger),
              label: Text(l.mySoundRecord),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: soon(
              OutlinedButton.icon(
                key: const ValueKey('my-sound-file'),
                onPressed: null,
                style: OutlinedButton.styleFrom(
                  disabledForegroundColor: LT.t1,
                  minimumSize: const Size(0, 40),
                  side: const BorderSide(color: LT.borderStrong),
                ),
                icon: const Ms(LtIcons.description, size: 16, color: LT.t1),
                label: Text(l.mySoundFromFile),
              ),
            ),
          ),
        ],
      ),
      if (full) ...[
        const SizedBox(height: 8),
        Text(
          l.mySoundFull(kMySoundLibraryMax),
          key: const ValueKey('my-sound-full'),
          style: LTType.inter(size: 12, color: LT.t2),
        ),
      ],
      const SizedBox(height: 10),
      const Divider(height: 1, color: LT.border),
      const SizedBox(height: 6),
      Align(
        alignment: Alignment.centerLeft,
        child: soon(
          TextButton.icon(
            key: const ValueKey('my-sound-export'),
            onPressed: null,
            style: TextButton.styleFrom(
              disabledForegroundColor: LT.t1,
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            icon: const Ms(LtIcons.iosShare, size: 16, color: LT.t1),
            label: Text(l.mySoundExportKit),
          ),
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Column(
      key: const ValueKey('pad-sound-dialog'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.padSoundTitle(widget.keyLabel),
                key: const ValueKey('pad-sound-title'),
                style: LTType.inter(
                  size: 15,
                  weight: FontWeight.w800,
                  color: LT.t1,
                ),
              ),
            ),
            IconBtn(
              key: const ValueKey('pad-sound-close'),
              icon: LtIcons.close,
              size: 28,
              tooltip: l.close,
              onTap: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          // longer words or a larger text size: scaled down, never cut
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.pill),
                border: Border.all(color: LT.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _tab(
                    'pad-sound-basic',
                    l.padSoundBasic,
                    on: !_mine,
                    onTap: () => setState(() => _mine = false),
                  ),
                  _tab(
                    'pad-sound-mine',
                    l.padSoundMine,
                    on: _mine,
                    onTap: () => setState(() => _mine = true),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_mine) ..._mySounds(l) else ..._builtIn(l),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('pad-remove'),
            onPressed:
                widget.canRemove ? () => Navigator.of(context).pop(true) : null,
            style: TextButton.styleFrom(
              foregroundColor: LT.danger,
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            icon: const Ms(LtIcons.delete, size: 16, color: LT.danger),
            label: Text(l.padRemove),
          ),
        ),
      ],
    );
  }
}
