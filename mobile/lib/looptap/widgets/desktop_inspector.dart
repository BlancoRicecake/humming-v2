// ui-001 stage 4 (docs/specs/ui/ui-001-desktop-b2-layout.md "오른쪽 인스펙터
// (280, 4단계)"): the desktop editor's right panel.
//
// 280 px from under the minimap (edit view) / the top bar (arrange view) to
// the bottom: a 44 px header with the Track | Notes N tabs and a collapse
// button, then the tab. Collapsed it is a 40 px bar with the two tab icons.
// The arrange view only uses the Track tab.
//
// The Notes tab is the active grid's own inspector (GridChrome); the Track
// tab is [InspectorTrackPanel], wired by the editor to the same state and
// handlers as the mixers, the instrument sheet, the hum modal,
// the MIDI passage import and Clear track. The selected tab lives in the
// editor (so collapsing, docking or overlaying never resets it).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/generated/app_localizations.dart';
import '../music/theory.dart' show TrackMeta;
import '../music/pan.dart' show clampPan;
import '../state/loop_prefs.dart';
import '../theme/atoms.dart';
import '../layout_mode.dart';
import '../theme/tokens.dart';
import 'touch_target.dart';
import 'shortcut_help.dart';
import 'surfaces/grid_chrome.dart';

enum InspectorTab { track, notes }

class DesktopInspector extends StatelessWidget {
  const DesktopInspector({
    super.key,
    required this.tab,
    required this.onTab,
    required this.trackTab,
    required this.chrome,
    required this.notesAvailable,
    this.onInstrument,
    required this.onCollapse,
    this.overlay = false,
  });

  final InspectorTab tab;
  final ValueChanged<InspectorTab> onTab;
  final Widget trackTab;
  final GridChrome chrome;

  /// False in the arrange view (Track tab only).
  final bool notesAvailable;
  final VoidCallback? onInstrument;
  final VoidCallback onCollapse;

  /// Opened over the editor (narrow window): a shadow on its left edge.
  final bool overlay;

  static const double width = 280, barWidth = 40, headerHeight = 44;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final showNotes = notesAvailable && tab == InspectorTab.notes;
    Widget tabButton(String key, String label, InspectorTab t) {
      final on = (t == InspectorTab.notes) == showNotes;
      return GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: () => onTab(t),
        child: Container(
          height: 30,
          // (ui-029 B: a tablet's collapse button is 48 wide: the tabs give
          // the room back, so large English text still fits)
          padding: EdgeInsets.symmetric(horizontal: LayoutMode.touch ? 6 : 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? LT.surface3 : null,
            borderRadius: BorderRadius.circular(LTRadius.chip),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: LTType.inter(size: 12, weight: FontWeight.w800, color: on ? LT.t1 : LT.t3),
          ),
        ),
      );
    }

    return Container(
      key: const ValueKey('desktop-inspector'),
      width: width,
      decoration: BoxDecoration(
        color: LT.surface,
        border: const Border(left: BorderSide(color: LT.border)),
        boxShadow: overlay ? [BoxShadow(color: LT.bg.withValues(alpha: .7), blurRadius: 18)] : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TouchBand(child: SizedBox(
            height: headerHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  tabButton('inspector-tab-track', l.inspectorTrack, InspectorTab.track),
                  // (it gives way first when the three tabs do not fit:
                  // English, a larger text size)
                  if (onInstrument != null)
                    Flexible(
                      child: TextButton(key: const ValueKey('inspector-tab-instrument'), onPressed: onInstrument,
                        child: Text(l.inspectorInstrument, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    ),
                  if (notesAvailable)
                    ListenableBuilder(
                      listenable: chrome,
                      builder:
                          (context, _) => tabButton(
                            'inspector-tab-notes',
                            l.inspectorNotes(chrome.selection.length),
                            InspectorTab.notes,
                          ),
                    ),
                  const Spacer(),
                  IconBtn(
                    key: const ValueKey('inspector-collapse'),
                    icon: Symbols.right_panel_close,
                    size: 36,
                    tooltip: withShortcut(context, l.inspectorCollapse, DesktopShortcutId.inspector),
                    onTap: onCollapse,
                  ),
                ],
              ),
            ),
          )),
          const Divider(height: 1, thickness: 1, color: LT.border),
          Expanded(
            child:
                showNotes
                    ? ListenableBuilder(
                      listenable: chrome,
                      builder: (context, _) {
                        final content = chrome.content;
                        if (content == null) {
                          return Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              l.inspectorNoNotes,
                              key: const ValueKey('inspector-no-notes'),
                              style: LTType.inter(size: 12, color: LT.t3),
                            ),
                          );
                        }
                        // keys its buttons leave unused reach the grid
                        return GridChromeKeys(content: content, child: content.notes());
                      },
                    )
                    : trackTab,
          ),
        ],
      ),
    );
  }
}

/// The collapsed inspector: a 40 px bar with the two tab icons.
class InspectorBar extends StatelessWidget {
  const InspectorBar({
    super.key,
    required this.onOpen,
    required this.notesAvailable,
    this.onInstrument,
    this.notesCount = 0,
  });
  final ValueChanged<InspectorTab> onOpen;
  final bool notesAvailable;
  final VoidCallback? onInstrument;
  final int notesCount;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final expand = withShortcut(context, l.inspectorExpand, DesktopShortcutId.inspector);
    return Container(
      key: const ValueKey('inspector-bar'),
      width: DesktopInspector.barWidth,
      decoration: const BoxDecoration(
        color: LT.surface,
        border: Border(left: BorderSide(color: LT.border)),
      ),
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        children: [
          IconBtn(
            key: const ValueKey('inspector-bar-track'),
            icon: Symbols.tune,
            size: 36,
            tooltip: '${l.inspectorTrack} · $expand',
            onTap: () => onOpen(InspectorTab.track),
          ),
          if (onInstrument != null)
            IconBtn(key: const ValueKey('inspector-bar-instrument'), icon: Symbols.piano,
              size: 36, tooltip: l.inspectorInstrument, onTap: onInstrument),
          if (notesAvailable)
            IconBtn(
              key: const ValueKey('inspector-bar-notes'),
              icon: Symbols.music_note,
              size: 36,
              tooltip: '${l.inspectorNotes(notesCount)} · $expand',
              onTap: () => onOpen(InspectorTab.notes),
            ),
        ],
      ),
    );
  }
}

/// The Track tab (ui-011 A): the name (a pencil renames it in place), the
/// instrument, octave and volume one line each, the folded "Advanced"
/// (left–right), then the MIDI file import and "delete all notes". Every
/// control calls the editor's existing handler. Solo, mute and humming live
/// on the track row, the mixer and the tool row.
class InspectorTrackPanel extends StatefulWidget {
  const InspectorTrackPanel({
    super.key,
    required this.meta,
    required this.name,
    required this.summary,
    required this.volume,
    required this.onVolume,
    required this.pan,
    required this.onPan,
    required this.onPanReset,
    required this.muted,
    this.onRename,
    this.instrument,
    this.instrumentLabel,
    this.onInstrument,
    this.octave,
    this.onMidiImport,
    this.onClear,
    this.clearLabel,
    this.mySounds,
    this.onMySounds,
  });

  /// ui-010 D-3 (a sample pad track): how many sounds the "my sounds"
  /// library has, as shown on its row ("2"); null = no row. [onMySounds]
  /// opens the library (null: locked).
  final String? mySounds;
  final VoidCallback? onMySounds;

  final TrackMeta meta;
  final String name, summary;
  final double volume, pan;
  final void Function(String id, double v) onVolume, onPan;
  final ValueChanged<String> onPanReset;

  /// The mixer's rule: no volume drag while the track is muted.
  final bool muted;

  /// The pencil beside the name: the new name (blank = the kind's own name
  /// again). Null: no pencil (locked while recording / playing the song).
  final ValueChanged<String>? onRename;
  final String? instrument;

  /// The instrument line's name ("Instrument", a drum track: "Drum kit").
  final String? instrumentLabel;
  final VoidCallback? onInstrument, onMidiImport, onClear;

  /// "Delete all notes" (a recorded track: "Delete the recording").
  final String? clearLabel;

  /// The editor's octave stepper (pitched tracks).
  final Widget? octave;

  static const double lineHeight = 40;

  @override
  State<InspectorTrackPanel> createState() => _InspectorTrackPanelState();
}

class _InspectorTrackPanelState extends State<InspectorTrackPanel> {
  // Alt+click reset in progress: swallow the slider's own value jump (the
  // mixers' rule)
  bool _altReset = false;
  bool _renaming = false;

  @override
  void didUpdateWidget(InspectorTrackPanel old) {
    super.didUpdateWidget(old);
    // locked while it was open (recording started ...): the field goes
    if (widget.onRename == null) _renaming = false;
  }

  void _renamed(String? name) {
    // (also reached after this panel is gone: another track was selected
    // while the field was open, and what was typed is kept)
    final rename = widget.onRename;
    if (mounted) setState(() => _renaming = false);
    if (name != null) rename?.call(name);
  }

  /// One 40 px line: its name at the left, the control right of it.
  Widget _line(String key, String name, List<Widget> children) => SizedBox(
    key: ValueKey(key),
    height: InspectorTrackPanel.lineHeight,
    child: Row(
      children: [
        SizedBox(
          width: 52,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(name, maxLines: 1, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t1)),
          ),
        ),
        const SizedBox(width: 6),
        ...children,
      ],
    ),
  );

  Widget _menuRow(String key, IconData icon, String label, VoidCallback? onTap, {String? value, Color? color, bool chevron = false}) =>
      Opacity(
        opacity: onTap == null ? .4 : 1,
        child: Semantics(
          button: true,
          enabled: onTap != null,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              height: 34,
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.chip),
                border: Border.all(color: LT.border),
              ),
              child: Row(
                children: [
                  Ms(icon, size: 16, color: color ?? LT.t2),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 12, weight: FontWeight.w700, color: color ?? LT.t1),
                    ),
                  ),
                  if (value != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 110),
                      child: Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LTType.inter(size: 11, color: LT.t3),
                      ),
                    ),
                  if (chevron) const Ms(Symbols.chevron_right, size: 16, color: LT.t3),
                ],
              ),
            ),
          ),
        ),
      );

  /// ui-008 G: "Left 12" / "Center" / "Right 30" for a pan in [-1, 1].
  static String balanceLabel(L10n l, double pan) {
    final n = (clampPan(pan).abs() * 100).round();
    if (n == 0) return l.balanceCenter;
    return pan < 0 ? l.balanceLeft(n) : l.balanceRight(n);
  }

  /// ui-008 G: the folded "Advanced" row at the bottom of the tab. Folded it
  /// names what is inside ("Left–right"); open it holds the balance slider
  /// (the old Pan row). The fold is remembered in LoopPrefs.
  Widget _advanced(L10n l, String id, double p) => ValueListenableBuilder<bool>(
    valueListenable: LoopPrefs.instance.inspectorAdvancedOpen,
    builder:
        (context, open, _) => Container(
          key: const ValueKey('inspector-advanced-box'),
          margin: const EdgeInsets.only(top: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(LTRadius.chip),
            border: Border.all(color: LT.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                button: true,
                expanded: open,
                child: GestureDetector(
                  key: const ValueKey('inspector-advanced'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => LoopPrefs.instance.setInspectorAdvancedOpen(!open),
                  child: SizedBox(
                    height: 34,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          Ms(open ? Symbols.expand_more : Symbols.chevron_right, size: 16, color: LT.t2),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l.inspectorAdvanced,
                              style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t1),
                            ),
                          ),
                          if (!open) Text(l.inspectorBalance, style: LTType.inter(size: 11, color: LT.t3)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (open)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(l.inspectorBalance, style: LTType.inter(size: 11, weight: FontWeight.w700, color: LT.t2)),
                          const Spacer(),
                          Text(
                            balanceLabel(l, p),
                            key: const ValueKey('inspector-pan-label'),
                            style: LTType.inter(size: 11, color: LT.t2),
                          ),
                        ],
                      ),
                      Tooltip(
                        message: LayoutMode.touch ? l.inspectorBalanceHintTouch : l.inspectorBalanceHint,
                        waitDuration: const Duration(milliseconds: 700),
                        child: GestureDetector(
                          key: const ValueKey('inspector-pan'),
                          onDoubleTap: () => widget.onPanReset(id),
                          child: Slider(
                            min: -100,
                            max: 100,
                            value: p * 100,
                            activeColor: widget.meta.color,
                            onChangeStart: (_) {
                              if (HardwareKeyboard.instance.isAltPressed) {
                                _altReset = true;
                                widget.onPanReset(id);
                              }
                            },
                            onChanged: (v) {
                              if (_altReset) return;
                              widget.onPan(id, v.round() / 100);
                            },
                            onChangeEnd: (_) => _altReset = false,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Text(l.balanceLeftEnd, style: LTType.inter(size: 10, color: LT.t3)),
                          const Spacer(),
                          Text(l.balanceRightEnd, style: LTType.inter(size: 10, color: LT.t3)),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
  );

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final w = widget;
    final id = w.meta.id;
    final p = clampPan(w.pan);
    return SingleChildScrollView(
      key: const ValueKey('inspector-track-tab'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: w.meta.color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(LTRadius.chip),
                ),
                child: Center(child: Ms(w.meta.icon, size: 20, color: w.meta.color)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 24,
                      child:
                          _renaming
                              ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: LT.lime),
                                ),
                                alignment: Alignment.centerLeft,
                                child: _NameField(initial: w.name, onDone: _renamed),
                              )
                              : Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      w.name,
                                      key: const ValueKey('inspector-track-name'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.t1),
                                    ),
                                  ),
                                  if (w.onRename != null)
                                    Tooltip(
                                      message: l.inspectorRename,
                                      child: Semantics(
                                        button: true,
                                        label: l.inspectorRename,
                                        child: GestureDetector(
                                          key: const ValueKey('inspector-rename'),
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => setState(() => _renaming = true),
                                          // 36 px wide, as tall as the name line
                                          child: const TouchTarget(
                                            child: SizedBox(
                                              width: 36,
                                              height: 24,
                                              child: Center(child: Ms(LtIcons.edit, size: 15, color: LT.t3)),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                    ),
                    Text(
                      w.summary,
                      key: const ValueKey('inspector-track-summary'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LTType.inter(size: 11, color: LT.t3),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (w.mySounds != null)
            _menuRow(
              'inspector-my-sounds',
              LtIcons.layers,
              l.mySoundLibrary,
              w.onMySounds,
              value: w.mySounds,
              chevron: true,
            ),
          if (w.instrument != null)
            _menuRow(
              'inspector-instrument',
              w.meta.icon,
              w.instrumentLabel ?? l.inspectorInstrument,
              w.onInstrument,
              value: w.instrument,
              chevron: true,
            ),
          const SizedBox(height: 4),
          if (w.octave != null) _line('inspector-octave-line', l.inspectorOctave, [w.octave!]),
          _line('inspector-volume-line', l.inspectorVolume, [
            Expanded(
              child: Slider(
                key: const ValueKey('inspector-volume'),
                min: 0,
                max: 100,
                value: (w.volume * 100).clamp(0, 100).toDouble(),
                activeColor: w.meta.color,
                // the mixer's rule: no volume drag while muted
                onChanged: w.muted ? null : (v) => w.onVolume(id, v / 100),
              ),
            ),
            SizedBox(
              width: 28,
              child: Text(
                '${(w.volume * 100).round()}',
                key: const ValueKey('inspector-volume-label'),
                textAlign: TextAlign.right,
                style: LTType.mono(size: 11, color: LT.t2),
              ),
            ),
          ]),
          _advanced(l, id, p),
          if (w.onMidiImport != null)
            _menuRow('inspector-midi-import', Symbols.upload_file, l.inspectorMidiImport, w.onMidiImport),
          if (w.onClear != null)
            _menuRow('inspector-clear', LtIcons.delete, w.clearLabel ?? l.inspectorClear, w.onClear, color: LT.danger),
        ],
      ),
    );
  }
}

/// The name being changed in place: all of it selected to start with, Enter
/// or leaving the field = done, Esc = as it was.
class _NameField extends StatefulWidget {
  const _NameField({required this.initial, required this.onDone});
  final String initial;
  final ValueChanged<String?> onDone;
  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final _text = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);
  final _focus = FocusNode(debugLabel: 'inspector track name');
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _end(_text.text);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _end(String? name) {
    if (_done) return;
    _done = true;
    widget.onDone(name);
  }

  @override
  void dispose() {
    // taken away while open (another track selected): what was typed is
    // kept, once this frame is done (never a setState while the tree builds)
    if (!_done) {
      _done = true;
      final done = widget.onDone, name = _text.text;
      WidgetsBinding.instance.addPostFrameCallback((_) => done(name));
    }
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => _end(null)},
    child: TextField(
      key: const ValueKey('inspector-name-field'),
      controller: _text,
      focusNode: _focus,
      maxLines: 1,
      cursorColor: LT.lime,
      onSubmitted: _end,
      style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.t1),
      decoration: const InputDecoration(isDense: true, border: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 2)),
    ),
  );
}
