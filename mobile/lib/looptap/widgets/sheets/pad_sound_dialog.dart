// ui-010 C / D (the desktop sample pad screen): the "pad sound" window.
//
// "Built-in sounds": all fifteen, in three columns. "My sounds" (05d): the
// sounds the user recorded, with "record" and "from a file" under the list
// and a menu on every sound (change it again, rename, delete). A click
// plays a sound and gives it to the pad at once, and the window stays open
// so several can be tried.
//
// ui-022 part 2, E (the phone): the same window, wider and lower. The
// title names the pad by its hand ("left 1"), the built-in sounds are five
// to a row, and nothing makes or manages a sound (no record, no file, no
// export, no menu): a phone only listens and picks.
import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import 'dart:io';

import '../../layout_mode.dart';
import '../../music/my_sound_export.dart';
import '../../music/pad_sounds.dart';
import '../../state/loop_prefs.dart';
import '../../state/my_sound_library.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../surfaces/drum_surface.dart';
import 'desktop_export_drawer.dart' show ExportHost;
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
/// microphone opens. [soundInUse]: a song still plays that sound (its audio
/// is kept when it is deleted or changed). [onReplaced]: "change it again"
/// put a new sound in the old one's place (the caller moves the song's pads
/// over).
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
  bool Function(String id)? soundInUse,
  void Function(String oldKind, String newKind)? onReplaced,
  bool phone = false,
}) async {
  final remove = await showLtModal<bool>(
    context,
    width: phone ? 640 : 460,
    child: _PadSoundDialog(
      phone: phone,
      keyLabel: keyLabel,
      current: current,
      others: others,
      canRemove: canRemove,
      onPick: onPick,
      songSounds: songSounds,
      onListen: onListen,
      onBeforeRecord: onBeforeRecord,
      soundInUse: soundInUse,
      onReplaced: onReplaced,
    ),
  );
  return remove ?? false;
}

/// ui-010 D-3: the "my sounds" library window (the Track tab's row). The
/// same list, menu, "record", "from a file" and export as the pad sound
/// window's tab, without a pad: a click on a sound only plays it, and a new
/// sound only goes into the library.
Future<void> showMySoundLibraryDialog(
  BuildContext context, {
  Map<String, String> songSounds = const {},
  ValueChanged<String>? onListen,
  VoidCallback? onBeforeRecord,
  bool Function(String id)? soundInUse,
  void Function(String oldKind, String newKind)? onReplaced,
  bool phone = false,
}) => showLtModal<bool>(
  context,
  width: phone ? 520 : 460,
  child: _PadSoundDialog(
    phone: phone,
    keyLabel: '',
    current: '',
    others: const {},
    canRemove: false,
    onPick: (_) {},
    songSounds: songSounds,
    onListen: onListen,
    onBeforeRecord: onBeforeRecord,
    soundInUse: soundInUse,
    onReplaced: onReplaced,
    library: true,
  ),
);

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
    required this.soundInUse,
    required this.onReplaced,
    this.library = false,
    this.phone = false,
  });

  /// The library window: no pad to give a sound to.
  final bool library;

  /// ui-022 part 2, E: the phone's look (listen and pick only).
  final bool phone;
  final String keyLabel, current;
  final Set<String> others;
  final bool canRemove;
  final ValueChanged<String> onPick;
  final Map<String, String> songSounds;
  final ValueChanged<String>? onListen;
  final VoidCallback? onBeforeRecord;
  final bool Function(String id)? soundInUse;
  final void Function(String oldKind, String newKind)? onReplaced;

  @override
  State<_PadSoundDialog> createState() => _PadSoundDialogState();
}

class _PadSoundDialogState extends State<_PadSoundDialog> {
  late String _current = widget.current;
  late bool _mine = widget.library || isMySoundKind(widget.current);
  // the kit that was just exported (its path), or that it failed
  String? _exported;
  bool _exportFailed = false;
  // the sounds the other pads have (a changed sound moves in here)
  late final Set<String> _others = {...widget.others};
  // the song's own sounds (one that was changed is no longer the song's)
  late final Map<String, String> _songSounds = {...widget.songSounds};
  bool _fileUnreadable = false;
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
    if (widget.library) {
      // no pad here: a click plays it
      widget.onListen?.call(kind);
      return;
    }
    widget.onPick(kind);
    setState(() => _current = kind);
  }

  /// "Export my sounds (.sf2)": the whole library as one SoundFont, where
  /// the save window says.
  Future<void> _exportKit() async {
    final l = L10n.of(context);
    setState(() {
      _exported = null;
      _exportFailed = false;
    });
    final target = await ExportHost.pickFile(
      suggestedName: l.mySoundKitName,
      typeLabel: l.mySoundKitType,
      extension: 'sf2',
      initialDirectory: LoopPrefs.instance.exportFolder,
    );
    if (target == null || !mounted) return;
    final part = File('$target.part');
    try {
      final kit = buildLibraryKit();
      if (kit == null) throw const FileSystemException('no sound to export');
      await part.writeAsBytes(kit, flush: true);
      await part.rename(target);
      if (mounted) setState(() => _exported = target);
    } catch (e) {
      debugPrint('[mysound] kit export failed: ${e.runtimeType}');
      try {
        if (part.existsSync()) part.deleteSync();
      } catch (_) {}
      if (mounted) setState(() => _exportFailed = true);
    }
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
    final taken = _others.contains(kind);
    final name = LTType.inter(
      size: 13,
      weight: on ? FontWeight.w800 : FontWeight.w500,
      color: on ? LT.bg : LT.t1,
    );
    final body = Semantics(
      button: true,
      selected: on,
      enabled: !taken,
      child: GestureDetector(
        key: ValueKey('pad-sound-$kind'),
        behavior: HitTestBehavior.opaque,
        onTap: taken ? null : () => _pick(kind),
        child: Container(
          height: widget.phone ? 44 : 36,
          // (five to a row on the phone: a little more room for the name)
          padding: EdgeInsets.symmetric(horizontal: widget.phone ? 8 : 10),
          decoration: BoxDecoration(
            color: on ? LT.amber : LT.surface2,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? LT.amber : LT.border),
          ),
          child: Row(
            children: [
              SizedBox(
                width: widget.phone ? 24 : 28,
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
                child:
                    widget.phone
                        // a narrow tile: a long name is made smaller, not cut
                        // (two names may differ only at their end)
                        ? FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(drumLabel(l, kind), maxLines: 1, style: name),
                        )
                        : Text(
                          drumLabel(l, kind),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: name,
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

  /// Three to a row; five on the phone (three rows: the window stays low).
  int get _columns => widget.phone ? 5 : 3;

  List<Widget> _builtIn(L10n l) => [
    for (var row = 0; row < kPadSoundKinds.length; row += _columns) ...[
      if (row > 0) const SizedBox(height: 6),
      Row(
        children: [
          for (var i = row; i < row + _columns; i++) ...[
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
    final on = !widget.library && kind == _current;
    final taken = !widget.library && _others.contains(kind);
    final there = _library.hasFile(id);
    final usable = there && !taken;
    final phone = widget.phone;
    final row = Container(
      height: phone ? 44 : 40,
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
            // (the phone only listens and picks: nothing goes into the library)
            if (!phone) const SizedBox(width: 6),
            if (!phone)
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
          if (inLibrary && !phone) _menu(l, id),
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

  /// The menu of a library sound: change it again, rename, delete.
  Widget _menu(L10n l, String id) {
    PopupMenuItem<String> item(String value, IconData icon, String text, {Color color = LT.t1}) =>
        PopupMenuItem<String>(
          key: ValueKey('my-sound-menu-$value'),
          value: value,
          height: 40,
          child: Row(
            children: [
              Ms(icon, size: 16, color: color),
              const SizedBox(width: 10),
              Text(text, style: LTType.inter(size: 13, weight: FontWeight.w600, color: color)),
            ],
          ),
        );
    return PopupMenuButton<String>(
      key: ValueKey('my-sound-more-$id'),
      tooltip: l.mySoundMore,
      color: LT.surface2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LTRadius.control),
        side: const BorderSide(color: LT.border),
      ),
      padding: EdgeInsets.zero,
      icon: const Ms(LtIcons.moreVert, size: 16, color: LT.t2),
      onSelected: (value) {
        final sound = _library.byId(id);
        if (sound == null) return;
        switch (value) {
          case 'again':
            _again(sound);
          case 'rename':
            _rename(sound);
          case 'delete':
            _delete(sound);
        }
      },
      itemBuilder:
          (_) => [
            item('again', LtIcons.tune, l.mySoundEditAgain),
            item('rename', LtIcons.edit, l.rename),
            item('delete', LtIcons.delete, l.mySoundDelete, color: LT.danger),
          ],
    );
  }

  bool _inUse(String id) => widget.soundInUse?.call(id) ?? true;

  Future<void> _again(MySound sound) async {
    final next = await changeMySound(context, sound, keepOldFile: _inUse(sound.id));
    if (next == null || !mounted) return;
    widget.onReplaced?.call(sound.kind, next.kind);
    setState(() {
      if (_others.remove(sound.kind)) _others.add(next.kind);
      _songSounds.remove(sound.id);
      if (_current == sound.kind) _current = next.kind;
    });
  }

  Future<void> _rename(MySound sound) async {
    final l = L10n.of(context);
    final name = TextEditingController(text: sound.name);
    final next = await showLtModal<String>(
      context,
      width: 380,
      child: Builder(
        builder:
            (context) => Column(
              key: const ValueKey('my-sound-rename'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.rename, style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1)),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('my-sound-rename-name'),
                  controller: name,
                  autofocus: true,
                  maxLength: 24,
                  onSubmitted: (v) => Navigator.of(context).pop(v),
                  style: LTType.inter(size: 14, weight: FontWeight.w700, color: LT.t1),
                  cursorColor: LT.lime,
                  decoration: InputDecoration(
                    isDense: true,
                    counterText: '',
                    filled: true,
                    fillColor: LT.bg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: LT.borderStrong),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: LT.lime),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      key: const ValueKey('my-sound-rename-cancel'),
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(foregroundColor: LT.t2, minimumSize: const Size(64, 40)),
                      child: Text(l.cancel),
                    ),
                    FilledButton(
                      key: const ValueKey('my-sound-rename-save'),
                      onPressed: () => Navigator.of(context).pop(name.text),
                      style: FilledButton.styleFrom(
                        backgroundColor: LT.lime,
                        foregroundColor: LT.bg,
                        minimumSize: const Size(64, 40),
                      ),
                      child: Text(l.save),
                    ),
                  ],
                ),
              ],
            ),
      ),
    );
    if (next == null || next.trim().isEmpty) return;
    try {
      _library.rename(sound.id, next);
    } on MySoundException catch (e) {
      debugPrint('[mysound] rename failed: $e');
    }
  }

  Future<void> _delete(MySound sound) async {
    final l = L10n.of(context);
    final ok = await showLtModal<bool>(
      context,
      width: 380,
      child: Builder(
        builder:
            (context) => Column(
              key: const ValueKey('my-sound-delete'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l.mySoundDeleteAsk(sound.name),
                  style: LTType.inter(size: 14, weight: FontWeight.w600, color: LT.t1, height: 1.4),
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      key: const ValueKey('my-sound-delete-cancel'),
                      onPressed: () => Navigator.of(context).pop(false),
                      style: TextButton.styleFrom(minimumSize: const Size(64, 40)),
                      child: Text(l.cancel),
                    ),
                    FilledButton(
                      key: const ValueKey('my-sound-delete-ok'),
                      onPressed: () => Navigator.of(context).pop(true),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 40),
                        backgroundColor: LT.danger,
                        foregroundColor: LT.t1,
                      ),
                      child: Text(l.mySoundDelete),
                    ),
                  ],
                ),
              ],
            ),
      ),
    );
    if (ok != true) return;
    try {
      // a pad of this song that has it keeps it: listed as the song's own
      if (widget.songSounds.containsKey(sound.id) ||
          _current == sound.kind ||
          _others.contains(sound.kind)) {
        _songSounds[sound.id] = sound.name;
      }
      _library.remove(sound.id, keepFile: _inUse(sound.id));
    } on MySoundException catch (e) {
      debugPrint('[mysound] delete failed: $e');
    }
  }

  Future<void> _record() async {
    setState(() => _fileUnreadable = false);
    final sound = await recordMySound(context, onBeforeRecord: widget.onBeforeRecord);
    if (sound == null || !mounted) return;
    _pick(sound.kind);
  }

  Future<void> _fromFile() async {
    setState(() => _fileUnreadable = false);
    final sound = await importMySound(
      context,
      onUnreadable: () {
        if (mounted) setState(() => _fileUnreadable = true);
      },
    );
    if (sound == null || !mounted) return;
    _pick(sound.kind);
  }

  List<Widget> _mySounds(L10n l) {
    final sounds = _library.sounds;
    final listed = {for (final s in sounds) s.id};
    final songOnly = [
      for (final e in _songSounds.entries)
        if (!listed.contains(e.key)) e,
    ];
    final rows = <Widget>[
      for (final s in sounds) _mySound(l, id: s.id, name: s.name, ms: s.ms, inLibrary: true),
      for (final e in songOnly) _mySound(l, id: e.key, name: e.value, inLibrary: false),
    ];
    if (widget.phone) {
      // ui-022 part 2, E: the list alone (made and managed on the desktop)
      const rowHeight = 44.0, gap = 6.0;
      final shown = widget.library ? 4 : 3;
      return [
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text(
              l.phoneMySoundEmpty,
              key: const ValueKey('my-sound-empty'),
              textAlign: TextAlign.center,
              style: LTType.inter(size: 13, color: LT.t2),
            ),
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: shown * rowHeight + (shown - 1) * gap),
            child: ListView.separated(
              key: const ValueKey('my-sound-list'),
              shrinkWrap: true,
              itemCount: rows.length,
              separatorBuilder: (_, __) => const SizedBox(height: gap),
              itemBuilder: (_, i) => rows[i],
            ),
          ),
      ];
    }
    final full = _library.full;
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
            child: OutlinedButton.icon(
              key: const ValueKey('my-sound-file'),
              onPressed: full ? null : _fromFile,
              style: OutlinedButton.styleFrom(
                foregroundColor: LT.t1,
                disabledForegroundColor: LT.t3,
                minimumSize: const Size(0, 40),
                side: BorderSide(color: full ? LT.border : LT.borderStrong),
              ),
              icon: Ms(LtIcons.description, size: 16, color: full ? LT.t3 : LT.t1),
              label: Text(l.mySoundFromFile),
            ),
          ),
        ],
      ),
      if (_fileUnreadable) ...[
        const SizedBox(height: 8),
        Text(
          l.mySoundFileBad,
          key: const ValueKey('my-sound-file-bad'),
          style: LTType.inter(size: 12, color: LT.danger),
        ),
      ],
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
      // (ui-029 G: a save window is a PC's; a tablet makes and picks sounds
      // but has no kit file to save)
      if (LayoutMode.desktopOs)
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const ValueKey('my-sound-export'),
          onPressed: sounds.isEmpty ? null : _exportKit,
          style: TextButton.styleFrom(
            foregroundColor: LT.t1,
            disabledForegroundColor: LT.t3,
            minimumSize: const Size(0, 36),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          icon: Ms(LtIcons.iosShare, size: 16, color: sounds.isEmpty ? LT.t3 : LT.t1),
          label: Text(l.mySoundExportKit),
        ),
      ),
      if (_exported != null)
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 2),
          child: Row(
            key: const ValueKey('my-sound-export-done'),
            children: [
              Expanded(
                child: Text(
                  l.exportDone(_exported!.substring(_exported!.lastIndexOf(RegExp(r'[\\/]')) + 1)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 12, color: LT.t2),
                ),
              ),
              TextButton(
                key: const ValueKey('my-sound-export-open'),
                onPressed: () => ExportHost.reveal(_exported!, isFolder: false),
                style: TextButton.styleFrom(
                  foregroundColor: LT.lime,
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: LTType.inter(size: 12, weight: FontWeight.w700),
                ),
                child: Text(l.exportOpenFolder),
              ),
            ],
          ),
        ),
      if (_exportFailed)
        Padding(
          padding: const EdgeInsets.only(left: 8, top: 2),
          child: Text(
            l.mySoundKitFailed,
            key: const ValueKey('my-sound-export-failed'),
            style: LTType.inter(size: 12, color: LT.danger),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final phone = widget.phone;
    final title = Text(
      widget.library
          ? (phone ? l.padSoundMine : l.mySoundLibrary)
          : l.padSoundTitle(widget.keyLabel),
      key: const ValueKey('pad-sound-title'),
      maxLines: phone ? 1 : null,
      overflow: phone ? TextOverflow.ellipsis : null,
      style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1),
    );
    final close = IconBtn(
      key: const ValueKey('pad-sound-close'),
      icon: LtIcons.close,
      size: phone ? 32 : 28,
      tooltip: l.close,
      onTap: () => Navigator.of(context).pop(false),
    );
    // the phone says how many recorded sounds there are
    final mine = {
      for (final s in _library.sounds) s.id,
      ..._songSounds.keys,
    }.length;
    // longer words or a larger text size: scaled down, never cut
    final tabs = FittedBox(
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
              phone && mine > 0 ? '${l.padSoundMine} $mine' : l.padSoundMine,
              on: _mine,
              onTap: () => setState(() => _mine = true),
            ),
          ],
        ),
      ),
    );
    final remove = TextButton.icon(
      key: const ValueKey('pad-remove'),
      onPressed: widget.canRemove ? () => Navigator.of(context).pop(true) : null,
      style: TextButton.styleFrom(
        foregroundColor: LT.danger,
        minimumSize: Size(0, phone ? 44 : 36),
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      icon: const Ms(LtIcons.delete, size: 16, color: LT.danger),
      label: Text(l.padRemove),
    );
    return Column(
      key: ValueKey(widget.library ? 'my-sound-library' : 'pad-sound-dialog'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (phone)
          // one line: the title, the two tabs, close
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(child: title),
                    if (!widget.library) ...[
                      const SizedBox(width: 12),
                      Flexible(child: tabs),
                    ],
                  ],
                ),
              ),
              close,
            ],
          )
        else ...[
          Row(children: [Expanded(child: title), close]),
          const SizedBox(height: 10),
          if (!widget.library) Align(alignment: Alignment.centerLeft, child: tabs),
        ],
        if (phone || !widget.library) const SizedBox(height: 12),
        if (_mine) ..._mySounds(l) else ..._builtIn(l),
        if (!widget.library) SizedBox(height: phone ? 8 : 12),
        if (!widget.library)
          Align(
            alignment: phone ? Alignment.centerRight : Alignment.centerLeft,
            child: remove,
          ),
      ],
    );
  }
}
