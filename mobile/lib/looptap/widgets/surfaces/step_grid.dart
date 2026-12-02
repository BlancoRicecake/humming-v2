import 'dart:async';
// Pitched grid: legacy drawing plus selection-based, atomic MIDI edits.
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../models/loop_models.dart';
import '../desktop_instrument.dart';
import '../../music/arpeggiate.dart';
import '../../music/guitar_articulation.dart';
import '../../music/guitar_stroke.dart';
import '../../music/guitar_strings.dart';
import '../../music/guitar_sustain.dart';
import '../../music/pitch_note_edit.dart';
import '../../music/pitch_clipboard.dart';
import '../../music/theory.dart';
import '../../state/loop_prefs.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../sheets/arp_sheet.dart';
import '../sheets/chord_type_sheet.dart';
import '../sheets/guitar_stroke_panel.dart';
import '../sheets/note_tool_sheets.dart';
import '../shortcut_help.dart' show shortcutKey;
import 'grid_chrome.dart';
import 'notes_tab_parts.dart';
import 'phone_grid_tools.dart';
import 'pitch_grid_surface.dart';
import 'velocity_lane.dart';

class StepGrid extends StatefulWidget {
  const StepGrid({
    super.key,
    required this.ladder,
    required this.notes,
    required this.onPlace,
    required this.onErase,
    required this.playStep,
    required this.accent,
    required this.steps,
    required this.bars,
    this.windowOffset = 0,
    this.maxOffset = 0,
    this.onWindowChanged,
    this.onEdit,
    this.initialEditMode = false,
    this.focusToggle = false,
    this.enabled = true,
    this.clipboard,
    this.focusMidi,
    this.onPreview,
    this.scaleRoot,
    this.scaleName,
    this.guitar = false,
    this.bpm = 120,
    this.grooved = false,
    this.onPreviewNote,
    this.articulationChannel,
    this.articulationShort = const [],
    this.viewLink,
    this.compactVelocityLane = false,
    this.chrome,
    this.keyHighlight,
    this.inKeyDraw = false,
    this.phoneLook,
    this.phoneTools,
    this.growSteps,
    this.onEditGrow,
    this.showChance = true,
    this.velocityLaneFold = false,
    this.phoneSimple = false,
    this.reveal,
  });

  /// Show these notes once if they are off screen (a hum conversion result;
  /// see [GridReveal]).
  final GridReveal? reveal;

  /// ui-001 stage 5 (desktop): the song key on the lane (out-of-key rows
  /// darker, root tinted, in-key names); null = the phone look.
  final PitchKeyHighlight? keyHighlight;

  /// ui-001 stage 5: "키 안의 음만" is on: a drawn note lands in the key (the
  /// Scale snap rule) even with Scale snap itself off.
  final bool inKeyDraw;

  /// ui-021 B (phone): the roll's sizes (taller rows, a wider key column
  /// with the desktop's piano keys, a thinner ruler).
  final PitchGridLook? phoneLook;

  /// ui-021 C (phone): the tool of the editor's tool row (add | pick |
  /// erase) and its single | chord. Null: the add tool.
  final PhoneGridTools? phoneTools;

  /// The width left of the lane: the keys (and the pad-range rail).
  double get _gutterWidth => PitchGridAxis.gutterWidth(
    rail: onWindowChanged != null,
    keys: phoneLook?.keysWidth,
  );

  /// ui-009 G (desktop): a paste or a dragged move / resize may run past the
  /// section's end, up to [growSteps] (the longest section). The edit then
  /// goes to [onEditGrow] with the steps it needs; the editor makes the
  /// section longer in the same undo step. Null: edits stop at the end.
  /// Play chance tools (the velocity lane's switch, the slider). ui-011 D:
  /// the editor turns them off everywhere; the stored chance still plays.
  final bool showChance;
  final int? growSteps;
  final bool Function(List<PitchNote> before, List<PitchNote> after, int needSteps)?
  onEditGrow;

  /// ui-001 stage 5 (desktop): the velocity lane sits under a 24 px
  /// "강약 · 확률" row that folds / unfolds it. Until the user chooses
  /// (LoopPrefs.gridVelocityLaneChosen) it starts folded; the phone keeps
  /// the lane's own default.
  final bool velocityLaneFold;

  /// Phone editing without modes (2026-11-02): tap empty = add a note, tap a
  /// note = select, drag a note = move, drag its end = length, long-press +
  /// drag = select several (a chord column too), long-press a note = add it
  /// to the selection, tap empty while notes are selected = clear. No tool
  /// row: a selection bar (delete, duplicate, octave, length, ⋯) appears only
  /// with a selection, and everything else lives in the ⋯ sheet. The
  /// velocity lane shows only with a selection, chord bars side by side.
  final bool phoneSimple;

  /// ui-001 stage 4 (desktop edit view): the editor draws this grid's tools
  /// (tool row) and selection inspector (Notes tab) from the grid's own item
  /// lists; the grid then shows neither row itself. Null = phone layout.
  final GridChrome? chrome;

  /// ui-001 stage 3: the desktop minimap's handle on this roll's view (the
  /// grid keeps owning it; see [PitchGridViewLink]).
  final PitchGridViewLink? viewLink;

  /// ui-001 stage 3 (desktop edit view): the velocity lane at its smallest
  /// allowed height (38 px) instead of 20% of the editor. Same lane, same
  /// controls; the user's lane on/off setting is untouched.
  final bool compactVelocityLane;
  final List<Rung> ladder;
  final List<PitchNote> notes;
  final void Function(Rung rung, int a, int b) onPlace;
  final void Function(Rung rung, int step) onErase;

  /// Parent validates the source snapshot and records one undo transaction.
  final bool Function(List<PitchNote> before, List<PitchNote> after)? onEdit;
  final double playStep;
  final Color accent;
  final int steps, bars, windowOffset, maxOffset;
  final ValueChanged<int>? onWindowChanged;
  final bool initialEditMode, enabled;

  /// Show the 편집 확대 (LoopPrefs.gridFocus) icon at the front of the tool
  /// row (narrow screens; wide editors put it in their header).
  final bool focusToggle;
  final PitchClipboard? clipboard;
  final int? focusMidi;
  final ValueChanged<Rung>? onPreview;

  /// The song's key root (e.g. 'A') and scale id (a [kScales] key) for the
  /// scale tools. Null or 'chromatic' disables Fit to scale / Scale snap.
  final String? scaleRoot, scaleName;

  /// The track plays a guitar: chord stamps use the pad guitar voicings,
  /// and the guitar stroke control (gt-001) and its ↓/↑ marks show.
  final bool guitar;

  /// Song tempo: converts the stroke spread (ms) into steps.
  final int bpm;

  /// gt-002: the track plays with a groove (the guitar panel shows the
  /// choke-drift hint).
  final bool grooved;

  /// gt-003: audition of an existing articulated note (tapping it), through
  /// the same realize step as playback. Normal notes keep [onPreview].
  final ValueChanged<PitchNote>? onPreviewNote;

  /// gt-003: the articulation channel the song would give [role] on this
  /// track with the tentative notes (null = none left: the apply is
  /// refused). Null callback = no check.
  final int? Function(ArtRole role, List<PitchNote> tentative)?
  articulationChannel;

  /// gt-003: roles this track needs but has no channel for ("채널 부족").
  final List<ArtRole> articulationShort;
  @override
  State<StepGrid> createState() => _StepGridState();
}

class _StepGridState extends State<StepGrid> {
  final _focus = FocusNode(debugLabel: 'MIDI note editor');
  final _toolScroll = ScrollController(), _inspectorScroll = ScrollController();
  late bool _editing = widget.initialEditMode;
  bool _snap = true, _multiple = false, _resizing = false;
  bool _erasing = false;
  bool get _showVelocity {
    final prefs = LoopPrefs.instance;
    if (widget.velocityLaneFold && !prefs.gridVelocityLaneChosen.value) {
      return false; // the desktop's first default: folded
    }
    return prefs.gridVelocityLane.value;
  }

  /// Horizontal zoom/pan shared by the roll, its ruler and the velocity lane.
  late final PitchGridView _view = PitchGridView(widget.steps);
  final PitchClipboard _localClipboard = PitchClipboard();
  PitchClipboard get _clipboard => widget.clipboard ?? _localClipboard;
  int _pasteStep = 0;
  PitchNote? _velocityAnchor;
  Set<PitchNote> _selected = {}, _boxBase = {};
  late List<PitchNote> _known;
  List<PitchNote>? _base, _preview;
  GridPointer? _origin;
  PitchNote? _anchor;
  Rect? _marquee;
  int? _velocityDraft, _deviationDraft;
  double? _chanceDraft;

  /// Velocity lane shows chance instead of velocity.
  bool _chanceLane = false;

  // phoneSimple: a press on a note held still for 400 ms ([_held]) adds it
  // to what was selected before the press ([_preSelection]); on empty space
  // the hold makes the drag-select add to that selection
  Timer? _holdTimer;
  bool _held = false;
  Set<PitchNote> _preSelection = {};

  // phoneSimple: a new selection scrolls into view (device 2026-11-02: the
  // selection bar shrank the roll and the picked note was off screen).
  // Negative serials never collide with the host's own reveals.
  GridReveal? _phoneReveal;
  int _phoneRevealSerial = -1;
  Set<PitchNote> _revealedSelection = {};

  /// The selection last brought out from under the floating note panel.
  Set<PitchNote> _panelShown = {};

  /// phoneSimple (2026-11-02): with the note panel open the view may pan
  /// [panelW] past the end; a picked note under the panel slides out to the
  /// panel's left edge (the roll itself never resizes). Closed: back to the
  /// usual range.
  void _keepPickedBesidePanel(double width, double panelW) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_selected.isEmpty) {
        _panelShown = {};
        _view.tail = 0;
        return;
      }
      if (_origin != null || setEquals(_selected, _panelShown)) return;
      _panelShown = Set.of(_selected);
      final laneW = width - widget._gutterWidth;
      if (laneW <= panelW) return;
      final pxPerStep = laneW / _view.length;
      _view.tail = panelW / pxPerStep;
      final v = _view.view;
      final end = _selected.map((n) => n.endSteps).reduce(math.max);
      final start = _selected.map((n) => n.startSteps).reduce(math.min);
      final visibleRight = v.start + (laneW - panelW) / pxPerStep;
      if (end <= visibleRight) return; // already clear of the panel
      // the picked note's end right at the panel's left edge (its start
      // stays on screen)
      final target = math.min(end - (laneW - panelW) / pxPerStep + .25, start);
      _view.panTo(target);
    });
  }

  /// Bumped on every setState: the ⋯ sheet (another route) follows along.
  final ValueNotifier<int> _sheetRev = ValueNotifier<int>(0);

  /// Chord stamp mode (harmony-001): drawing places a chord, not one note.
  bool _chordStamp = false;

  // ── ui-021 C: the phone's tools ──
  /// The phone's tool (null on the desktop).
  PhoneGridTool? get _tool =>
      widget.phoneSimple
          ? (widget.phoneTools?.tool ?? PhoneGridTool.add)
          : null;

  /// The pick tool: the picked note pressed now; let go without a drag, it
  /// leaves the selection (a drag moves everything picked).
  PitchNote? _toggleOff;

  void _attachTools(PhoneGridTools? tools) {
    if (tools == null) return;
    tools
      ..addListener(_toolsChanged)
      ..claim(this)
      ..paste = _paste
      ..selectAll = (() {
        if (mounted) setState(() => _selected = widget.notes.toSet());
      })
      ..chordSettings = _chordSheet
      ..canPaste = () => !_clipboard.isEmpty;
    _chordStamp = tools.chord;
  }

  void _detachTools(PhoneGridTools? tools) {
    tools
      ?..removeListener(_toolsChanged)
      ..release(this);
  }

  void _toolsChanged() {
    if (!mounted) return;
    setState(() {
      _chordStamp = widget.phoneTools?.chord ?? false;
      _resetGesture();
      // the erase tool has nothing picked (a tap there takes a note away)
      if (_tool == PhoneGridTool.erase) _selected.clear();
    });
  }

  /// gt-002: show string numbers and flag notes without a string (turned
  /// on by an assignment, toggled in the expanded guitar panel).
  bool _stringView = false;
  bool get _showStrings => widget.guitar && _stringView;

  /// Sounding notes without a string while the string view is on (an
  /// unassignable note, or one a pitch edit made unplayable on its string).
  Set<PitchNote> get _unassigned =>
      _showStrings
          ? {
            for (final n in widget.notes)
              if (!n.muted && n.guitarString == null) n,
          }
          : const {};
  L10n get _l => L10n.of(context);
  List<PitchNote> get _editable =>
      widget.notes.where((n) => _selected.contains(n) && !n.locked).toList();
  bool get _canEdit => widget.enabled && _editable.isNotEmpty;
  double get _nudge => _snap ? 1 : .1;

  /// Whole-track commands (fit, quantize, legato, humanize) act on the
  /// selection, or on every note of the track when nothing is selected.
  Set<PitchNote> get _scope =>
      _selected.isEmpty ? widget.notes.toSet() : _selected;
  bool get _canScope =>
      widget.enabled &&
      widget.notes.any((n) => _scope.contains(n) && !n.locked);

  /// A real (non-chromatic) song scale the scale tools can use.
  bool get _hasScale =>
      widget.scaleRoot != null &&
      kNoteNames.contains(widget.scaleRoot) &&
      widget.scaleName != 'chromatic' &&
      kScales.containsKey(widget.scaleName);
  bool get _scaleSnap => _hasScale && LoopPrefs.instance.scaleSnap.value;

  @override
  void initState() {
    super.initState();
    _known = List.of(widget.notes);
    _clipboard.addListener(_clipboardChanged);
    widget.viewLink?.attach(_view);
    widget.chrome?.attach(_chromeContent);
    _attachTools(widget.phoneTools);
  }

  // ui-001 stage 4: what the desktop tool row / Notes tab draw (this state's
  // own item lists, keys and callbacks)
  late final GridChromeContent _chromeContent = GridChromeContent(
    tools: _desktopToolItems,
    notes: _notesTab,
    selection: () => _selected,
    onKey: (event) => _key(_focus, event),
  );

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _sheetRev.value++;
    // the tool row and the inspector outside follow in the same frame
    widget.chrome?.changed();
  }

  void _clipboardChanged() {
    if (mounted) setState(() {});
  }

  // Out of the tree (another track / mode took its place): the tool row and
  // the Notes tab drawn outside may still build later in this same frame,
  // and must not build from a grid that is no longer there (ui-011: seen as
  // "deactivated widget's ancestor" in the Notes tab on a track switch).
  @override
  void deactivate() {
    widget.chrome?.detach(_chromeContent);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    widget.chrome?.attach(_chromeContent);
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _sheetRev.dispose();
    _clipboard.removeListener(_clipboardChanged);
    _localClipboard.dispose();
    widget.chrome?.detach(_chromeContent);
    widget.viewLink?.detach(_view);
    _detachTools(widget.phoneTools);
    _view.dispose();
    _toolScroll.dispose();
    _inspectorScroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(StepGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reveal?.serial != widget.reveal?.serial) _phoneReveal = null;
    if (oldWidget.clipboard != widget.clipboard) {
      (oldWidget.clipboard ?? _localClipboard).removeListener(
        _clipboardChanged,
      );
      _clipboard.addListener(_clipboardChanged);
    }
    if (oldWidget.viewLink != widget.viewLink) {
      oldWidget.viewLink?.detach(_view);
      widget.viewLink?.attach(_view);
    }
    if (oldWidget.chrome != widget.chrome) {
      oldWidget.chrome?.detach(_chromeContent);
      widget.chrome?.attach(_chromeContent);
    }
    if (oldWidget.phoneTools != widget.phoneTools) {
      _detachTools(oldWidget.phoneTools);
      _attachTools(widget.phoneTools);
    }
    _view.steps = widget.steps;
    if (!listEquals(_known, widget.notes) ||
        oldWidget.steps != widget.steps ||
        !listEquals(
          oldWidget.ladder.map((r) => r.midi).toList(),
          widget.ladder.map((r) => r.midi).toList(),
        ) ||
        !widget.enabled) {
      _resetGesture();
      _selected.removeWhere((n) => !widget.notes.contains(n));
    }
    _pickPlaced();
    _placedOver = null; // a refused place never picks a later edit
    _known = List.of(widget.notes);
    widget.chrome?.changed(); // new notes / pruned selection outside too
  }

  void _resetGesture() {
    _origin = null;
    _anchor = null;
    _base = null;
    _preview = null;
    _marquee = null;
    _velocityDraft = null;
    _chanceDraft = null;
    _deviationDraft = null;
    _velocityAnchor = null;
  }

  void _cancel() => setState(_resetGesture);

  /// ui-021 C (phone): the press is given up (a second finger landed: two
  /// fingers move and zoom the roll). What the press picked is undone too.
  void _cancelPress() {
    _holdTimer?.cancel();
    setState(() {
      _toggleOff = null;
      _selected = Set.of(_preSelection);
      _resetGesture();
    });
  }

  /// The note under [p]. [beyondEnd]: a picked note is also hit up to 8 px
  /// past its end (Select's length handle). The desktop Add tool passes
  /// false: there the cell right after a note has to stay a place to draw.
  PitchNote? _at(GridPointer p, {bool beyondEnd = true}) {
    final row =
        widget.notes.where((n) => n.midi == p.rung.midi).toList().reversed;
    for (final n in row) {
      if (p.position >= n.startSteps && p.position < n.endSteps) return n;
    }
    // Short imported notes still have a usable pointer target.
    final unit = p.unitFor(widget.steps);
    for (final n in row) {
      if (beyondEnd &&
          _selected.contains(n) &&
          (p.position - n.endSteps).abs() * unit <= 8) {
        return n;
      }
      if (n.soundingSteps * unit < 10 &&
          (p.position - (n.startSteps + n.endSteps) / 2).abs() * unit <= 5) {
        return n;
      }
    }
    return null;
  }

  void _start(GridPointer p) {
    if (!widget.enabled) return;
    if (widget.phoneSimple) {
      _preSelection = Set.of(_selected);
      _held = false;
      _holdTimer?.cancel();
    }
    // (the hold that adds a note to the selection is the add tool's: in the
    // pick tool a tap does that)
    if (_tool == PhoneGridTool.add) {
      _holdTimer = Timer(const Duration(milliseconds: 400), () {
        if (!mounted ||
            _origin == null ||
            _preview != null ||
            _marquee != null) {
          return;
        }
        _held = true;
        // held on empty space: the drag-select adds to the selection
        if (_anchor == null) {
          setState(() {
            _boxBase = Set.of(_preSelection);
            _selected = Set.of(_preSelection);
          });
        }
        if (LoopPrefs.instance.haptics.value) HapticFeedback.mediumImpact();
      });
    }
    _focus.requestFocus();
    final picking = _tool == PhoneGridTool.pick;
    final additive =
        _multiple ||
        picking ||
        HardwareKeyboard.instance.isShiftPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final note = _at(p, beyondEnd: !_addEdits);
    _pasteStep = p.position.floor().clamp(0, widget.steps - 1);
    if (note != null) {
      if (note.articulation != null && widget.onPreviewNote != null) {
        widget.onPreviewNote!(note);
      } else {
        widget.onPreview?.call(p.rung);
      }
    }
    setState(() {
      _resetGesture();
      _base = List.of(widget.notes);
      _origin = p;
      _boxBase = additive ? Set.of(_selected) : {};
      if (note == null) {
        if (!additive) _selected.clear();
        return;
      }
      final already = _selected.contains(note);
      if (picking && already) {
        // ui-021 C (the pick tool): let go without a drag, the note leaves
        // the selection; a drag moves everything picked
        _toggleOff = note;
        _anchor = note;
        _resizing = _onEnd(note, p);
        return;
      }
      if (additive && already) {
        _selected.remove(note);
        _resetGesture();
        return;
      }
      if (!already && !additive) _selected.clear();
      _selected.add(note);
      _anchor = note;
      // ui-009 F.5: on desktop a note that was not picked resizes from its
      // end too; ui-021 C: on the phone as well (before: only a picked one)
      _resizing =
          (already || widget.chrome != null || widget.phoneSimple) &&
          _onEnd(note, p);
    });
  }

  /// [p] is on [note]'s length handle: within 8 px of its end, and the note
  /// is longer than 12 px on screen (a shorter one only moves).
  ///
  /// ui-021 C (phone, a finger): the last 16 px of the note, at most half of
  /// it (so a one-step note keeps a half to move it by), and up to 8 px past
  /// its end; a note shorter than 20 px only moves.
  bool _onEnd(PitchNote note, GridPointer p) {
    final unit = p.unitFor(widget.steps);
    if (widget.phoneSimple) {
      final width = note.soundingSteps * unit;
      if (width < 20) return false;
      final fromEnd = (note.endSteps - p.position) * unit;
      return fromEnd >= -8 && fromEnd <= math.min(16.0, width / 2);
    }
    return note.soundingSteps * unit > 12 &&
        (p.position - note.endSteps).abs() * unit <= 8;
  }

  /// ui-009 F.5 (desktop): left-right arrows over a note's length handle.
  MouseCursor _cursorAt(GridPointer p) {
    if (!widget.enabled || widget.onEdit == null || !_gestures) {
      return MouseCursor.defer;
    }
    final note = _at(p, beyondEnd: !_addEdits);
    return note != null && !note.locked && _onEnd(note, p)
        ? SystemMouseCursors.resizeLeftRight
        : MouseCursor.defer;
  }

  /// phoneSimple, the add tool: a tap on empty space adds a one-step note.
  /// ui-021 C: always (before, with notes selected the first tap only
  /// cleared the selection); what was picked is let go. The erase tool:
  /// nothing.
  void _emptyTap(GridPointer p) {
    if (!widget.enabled || _tool == PhoneGridTool.erase) return;
    if (_selected.isNotEmpty) {
      setState(() {
        _resetGesture();
        _selected.clear();
      });
    }
    final step = p.position.floor().clamp(0, widget.steps - 1);
    _place(p.rung, step, step);
  }

  /// phoneSimple: held 1 s on empty space — the drag that follows selects
  /// an area, adding to the current selection.
  void _startMarquee(GridPointer p) {
    if (!widget.enabled) return;
    setState(() {
      _resetGesture();
      _base = List.of(widget.notes);
      _origin = p;
      _anchor = null;
      _boxBase = Set.of(_selected);
      // a hold let go without a drag keeps the selection and adds nothing
      _preSelection = Set.of(_selected);
      _held = true;
    });
  }

  /// phoneSimple: the bar shown while notes are selected.
  Widget _phoneSelectionBar() => _scrollRow(_toolScroll, [
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        key: const ValueKey('phone-selection-count'),
        _editable.isEmpty
            ? _l.gridLockedNotes
            : _l.gridSelectedCount(_selected.length),
        style: const TextStyle(
          fontSize: 11,
          color: LT.t1,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    // hum notes come locked: unlocking is right here, not in ⋯ (2026-11-02)
    if (widget.enabled && _selected.any((n) => n.locked))
      _button(
        'phone-unlock',
        _l.noteUnlock,
        () => _commit(
          List.of(widget.notes),
          setPitchNotesLocked(widget.notes, _selected, false),
        ),
        color: widget.accent,
      ),
    _button(
      'phone-delete',
      _l.delete,
      _canEdit ? _delete : null,
      color: LT.danger,
    ),
    _button(
      'phone-duplicate',
      _l.projectOptionDuplicate,
      _canEdit ? _duplicate : null,
    ),
    _button(
      'phone-octave-down',
      _l.gridOctaveDown,
      _canEdit ? () => _shift(0, -12) : null,
    ),
    _button(
      'phone-octave-up',
      _l.gridOctaveUp,
      _canEdit ? () => _shift(0, 12) : null,
    ),
    _button(
      'phone-length-down',
      _l.gridLengthShorter,
      _canEdit ? () => _length(-_nudge) : null,
    ),
    _button(
      'phone-length-up',
      _l.gridLengthLonger,
      _canEdit ? () => _length(_nudge) : null,
    ),
  ]);

  /// phoneSimple: the selected notes' sound, on the right of the roll
  /// (2026-11-02): velocity (one value for every selected note), pitch by
  /// a semitone, mute, the guitar's palm / harmonic tones, and the rest of
  /// the tools ("more"). A tall roll stacks it in one narrow column; a short
  /// one (phone landscape) puts the velocity beside the buttons.
  Widget _phoneNotePanel() {
    final can = _canEdit;
    final values = _editable.map((n) => n.velocity ?? 100).toList();
    final velocity =
        _velocityDraft ??
        (values.isEmpty
            ? 100
            : (values.reduce((a, b) => a + b) / values.length).round());
    final velocityLabel =
        _velocityDraft != null || values.toSet().length <= 1
            ? '$velocity'
            : _l.gridMixedValues;
    bool allArt(ArticulationKind k) =>
        _editable.isNotEmpty &&
        _editable.every((n) => n.articulation?.kind == k);

    Widget caption(String text) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: LT.t3,
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    );

    Widget tile(
      String key,
      IconData icon,
      String label,
      VoidCallback? onTap, {
      bool on = false,
    }) {
      final color = onTap == null ? LT.t3 : (on ? widget.accent : LT.t1);
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Material(
          color: on ? widget.accent.withValues(alpha: .14) : LT.surface2,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            key: ValueKey(key),
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: on ? widget.accent : LT.border),
              ),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget step(String key, IconData icon, VoidCallback? onTap) => Expanded(
      child: Material(
        color: LT.surface2,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: ValueKey(key),
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: LT.border),
            ),
            child: Icon(icon, size: 20, color: onTap == null ? LT.t3 : LT.t1),
          ),
        ),
      ),
    );

    final buttons = <Widget>[
      caption(_l.gridPitch),
      const SizedBox(height: 4),
      Row(
        children: [
          step(
            'phone-pitch-down',
            Icons.keyboard_arrow_down_rounded,
            can ? () => _semitone(-1) : null,
          ),
          const SizedBox(width: 6),
          step(
            'phone-pitch-up',
            Icons.keyboard_arrow_up_rounded,
            can ? () => _semitone(1) : null,
          ),
        ],
      ),
      const SizedBox(height: 4),
      tile(
        'phone-mute',
        _allMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
        _l.noteMute,
        can ? _toggleMute : null,
        on: _allMuted,
      ),
      if (widget.guitar) ...[
        tile(
          'phone-palm',
          Icons.back_hand_outlined,
          _l.gridPalmMute,
          _canScope
              ? () => _articulate(
                allArt(ArticulationKind.palmTone)
                    ? null
                    : ArticulationKind.palmTone,
              )
              : null,
          on: allArt(ArticulationKind.palmTone),
        ),
        tile(
          'phone-harmonic',
          Icons.auto_awesome_outlined,
          _l.gridHarmonics,
          _canScope
              ? () => _articulate(
                allArt(ArticulationKind.harmonicTone)
                    ? null
                    : ArticulationKind.harmonicTone,
              )
              : null,
          on: allArt(ArticulationKind.harmonicTone),
        ),
      ],
      // 2026-11-02: no "more" here for now (too many tools behind it)
    ];

    Widget velocitySlider() => Column(
      children: [
        caption(_l.gridVelocity),
        const SizedBox(height: 2),
        Text(
          velocityLabel,
          key: const ValueKey('phone-velocity-value'),
          maxLines: 1,
          style: TextStyle(
            color: can ? widget.accent : LT.t3,
            fontSize: velocityLabel.length > 3 ? 10 : 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        Expanded(
          child: RotatedBox(
            quarterTurns: 3,
            child: SliderTheme(
              // a thin track and a thin, long fader cap (2026-11-02)
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                activeTrackColor: widget.accent,
                inactiveTrackColor: LT.surface3,
                thumbColor: widget.accent,
                overlayColor: widget.accent.withValues(alpha: .12),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                thumbShape: const _FaderCapShape(),
              ),
              child: Slider(
                key: const ValueKey('phone-velocity'),
                min: 1,
                max: 127,
                value: velocity.toDouble().clamp(1, 127),
                onChangeStart:
                    !can ? null : (_) => _base = List.of(widget.notes),
                onChanged:
                    !can
                        ? null
                        : (v) => setState(() {
                          _velocityDraft = v.round();
                          _preview = setPitchVelocity(
                            _base ?? widget.notes,
                            _selected,
                            v.round(),
                          );
                        }),
                onChangeEnd: !can ? null : (_) => _finish(),
              ),
            ),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, c) {
        // a tall roll: one narrow column; a short one: velocity beside
        final tall = c.maxHeight >= 320;
        return Container(
          key: const ValueKey('phone-note-panel'),
          width: tall ? 92 : 160,
          padding: const EdgeInsets.all(8),
          decoration: const BoxDecoration(
            color: LT.surface,
            border: Border(left: BorderSide(color: LT.border)),
          ),
          child:
              tall
                  ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: velocitySlider()),
                      const SizedBox(height: 8),
                      ...buttons,
                    ],
                  )
                  : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(width: 46, child: velocitySlider()),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: buttons,
                          ),
                        ),
                      ),
                    ],
                  ),
        );
      },
    );
  }

  /// phoneSimple: the one control shown with nothing selected.
  Widget _phoneMoreButton() => Material(
    color: LT.surface2.withValues(alpha: .92),
    shape: const CircleBorder(side: BorderSide(color: LT.border)),
    child: IconButton(
      key: const ValueKey('phone-more-idle'),
      tooltip: _l.gridEditingTools,
      iconSize: 18,
      visualDensity: VisualDensity.compact,
      onPressed: widget.enabled ? _openPhoneMore : null,
      icon: const Icon(Icons.more_horiz, color: LT.t1),
    ),
  );

  /// phoneSimple: every other tool, in a sheet (follows this grid's state).
  void _openPhoneMore() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LT.surface,
      builder:
          (ctx) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * .7,
              ),
              child: ValueListenableBuilder<int>(
                valueListenable: _sheetRev,
                builder:
                    (ctx, _, _) => SingleChildScrollView(
                      key: const ValueKey('phone-more-sheet'),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _l.gridEditingTools,
                            style: const TextStyle(
                              color: LT.t1,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              if (_selected.isNotEmpty)
                                _button(
                                  'note-copy',
                                  _l.ctxActionCopy,
                                  _copy,
                                ),
                              _button(
                                'note-paste',
                                _l.gridPaste,
                                _clipboard.isEmpty ? null : _paste,
                              ),
                              _button(
                                'note-select-all',
                                _l.ltSongsSelectAll,
                                widget.notes.isEmpty
                                    ? null
                                    : () => setState(
                                      () => _selected = widget.notes.toSet(),
                                    ),
                              ),
                              _button(
                                'note-scale-snap',
                                _l.gridScaleSnap,
                                _hasScale
                                    ? () {
                                      final prefs = LoopPrefs.instance;
                                      prefs.setScaleSnap(
                                        !prefs.scaleSnap.value,
                                      );
                                      setState(() {});
                                    }
                                    : null,
                                active: _scaleSnap,
                              ),
                              _button(
                                'grid-chord-stamp',
                                _l.gridChordStamp,
                                _toggleChordStamp,
                                active: _chordStamp,
                                onLongPress: _chordSheet,
                              ),
                              _button(
                                'note-snap',
                                _snap
                                    ? _l.gridMoveOnTheGrid
                                    : _l.gridMoveFreely,
                                () => setState(() => _snap = !_snap),
                                active: _snap,
                              ),
                              // 2026-11-02: no play chance on the phone
                              // (the desktop keeps it)
                            ],
                          ),
                          if (_selected.isNotEmpty) ...[
                            const Divider(height: 24),
                            Text(
                              _l.gridSelectedNotes,
                              style: const TextStyle(
                                color: LT.t1,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: _inspectorItems(),
                            ),
                          ],
                        ],
                      ),
                    ),
              ),
            ),
          ),
    );
  }

  void _move(GridPointer p) {
    final origin = _origin, base = _base;
    if (origin == null || base == null) return;
    if ((p.local - origin.local).distance < 4 &&
        _preview == null &&
        _marquee == null) {
      return;
    }
    _holdTimer?.cancel(); // a drag, not a hold
    setState(() {
      if (_anchor == null) {
        final rect = Rect.fromPoints(origin.local, p.local);
        _marquee = rect;
        final rows = widget.ladder.reversed.toList();
        // the roll's own axis: zoom/pan and the gutter never skew selection
        final axis =
            p.axis ??
            PitchGridAxis(steps: widget.steps, rows: rows.length, size: p.size);
        final rowOf = {for (var r = 0; r < rows.length; r++) rows[r].midi: r};
        _selected = {
          ..._boxBase,
          for (final n in base)
            if (rowOf[n.midi] case final row?)
              if (rect.overlaps(
                Rect.fromLTWH(
                  axis.x(n.startSteps),
                  axis.y(row),
                  n.soundingSteps * axis.pxPerStep,
                  axis.rowHeight,
                ),
              ))
                n,
        };
      } else {
        final raw = p.position - origin.position;
        final delta = _snap ? raw.roundToDouble() : raw;
        _preview =
            _resizing
                ? resizePitchNotes(
                  base,
                  _selected,
                  deltaSteps: delta,
                  steps: _reach,
                )
                : movePitchNotes(
                  base,
                  _selected,
                  deltaSteps: delta,
                  semitones: p.rung.midi - origin.rung.midi,
                  steps: _reach,
                );
      }
    });
  }

  /// How far a paste or a dragged move / resize may reach: the section's
  /// end, or (ui-009 G) the longest section when the editor can grow it.
  int get _reach =>
      widget.onEditGrow == null
          ? widget.steps
          : math.max(widget.steps, widget.growSteps ?? widget.steps);

  void _finish() {
    final base = _base, preview = _preview;
    // phoneSimple: a long press on a note (no movement) adds it to — or
    // removes it from — the selection held before the press
    _holdTimer?.cancel();
    final held = _held;
    _held = false;
    // phoneSimple (option A, 2026-11-02): a TAP on empty space adds a note
    // when nothing was selected (with a selection it only clears it); a
    // drag there selected an area instead
    final origin = _origin;
    final toggleOff = _toggleOff;
    _toggleOff = null;
    // ui-021 C (the pick tool): a tap on empty space lets everything go
    if (_tool == PhoneGridTool.pick &&
        origin != null &&
        _anchor == null &&
        _marquee == null &&
        preview == null) {
      setState(() {
        _resetGesture();
        _selected.clear();
      });
      return;
    }
    // … and a tap on a picked note takes it out of the selection
    if (_tool == PhoneGridTool.pick && toggleOff != null && preview == null) {
      setState(() {
        _resetGesture();
        _selected.remove(toggleOff);
      });
      return;
    }
    if (widget.phoneSimple &&
        origin != null &&
        _anchor == null &&
        _marquee == null &&
        preview == null) {
      final add = !held && _preSelection.isEmpty;
      if (held) _selected = Set.of(_preSelection);
      _cancel();
      if (add) {
        final step = origin.position.floor().clamp(0, widget.steps - 1);
        _place(origin.rung, step, step);
      }
      return;
    }
    if (widget.phoneSimple && held && preview == null && _anchor != null) {
      final note = _anchor!;
      final next = Set.of(_preSelection);
      if (!next.remove(note)) next.add(note);
      setState(() {
        _resetGesture();
        _selected = next;
      });
      return;
    }
    if (base != null && preview != null) {
      _commit(base, preview);
    } else {
      _cancel();
    }
  }

  void _commit(
    List<PitchNote> before,
    List<PitchNote> after, {
    Set<PitchNote>? selection,
  }) {
    if (listEquals(before, after)) {
      _cancel();
      return;
    }
    final next =
        selection ??
        {
          for (var i = 0; i < before.length && i < after.length; i++)
            if (_selected.contains(before[i])) after[i],
        };
    // ui-009 G: an edit that now runs past the section's end makes the
    // section longer (only edits made with [_reach] can)
    double end(List<PitchNote> notes) =>
        notes.fold(0.0, (m, n) => math.max(m, n.endSteps));
    final need = end(after);
    final grows =
        widget.onEditGrow != null &&
        need > widget.steps &&
        need > end(before);
    final accepted =
        grows
            ? widget.onEditGrow!(before, after, need.ceil())
            : (widget.onEdit?.call(before, after) ?? false);
    setState(() {
      _resetGesture();
      if (accepted) _selected = next;
    });
    // gt-003: a pitch edit that left a tone approximation's range cleared
    // it (the note is normal now) — say so
    if (accepted && before.length == after.length) {
      var cleared = 0;
      for (var i = 0; i < before.length; i++) {
        if (before[i].articulation != null &&
            after[i].articulation == null &&
            before[i].midi != after[i].midi) {
          cleared++;
        }
      }
      if (cleared > 0) {
        _snack(_l.gridTechniqueCleared(cleared));
      }
    }
  }

  bool _startVelocity(PitchNote note) {
    if (!widget.enabled || widget.onEdit == null) return false;
    _focus.requestFocus();
    setState(() {
      _resetGesture();
      if (!_selected.contains(note)) _selected = {note};
      if (!note.locked) {
        _base = List.of(widget.notes);
        _velocityAnchor = note;
      }
    });
    return !note.locked;
  }

  void _moveVelocity(int delta) {
    final base = _base, anchor = _velocityAnchor;
    if (base == null || anchor == null) return;
    setState(() {
      // phone: only the dragged bar's note (chord bars sit side by side)
      final targets = widget.phoneSimple ? {anchor} : _selected;
      if (_chanceLane) {
        _preview = shiftPitchChance(base, targets, delta / 127);
        _chanceDraft = (anchor.chance + delta / 127).clamp(0.0, 1.0);
        return;
      }
      _preview = shiftPitchVelocities(base, targets, delta);
      _velocityDraft = ((anchor.velocity ?? 100) + delta).clamp(1, 127);
    });
  }

  void _shift(double time, int pitch) => _commit(
    List.of(widget.notes),
    movePitchNotes(
      widget.notes,
      _selected,
      deltaSteps: time,
      semitones: pitch,
      steps: widget.steps,
    ),
  );

  /// Semitone move; with Scale snap on, each note steps to its next scale
  /// pitch instead.
  void _semitone(int dir) {
    if (!_scaleSnap) {
      _shift(0, dir);
      return;
    }
    _commit(
      List.of(widget.notes),
      movePitchNotesInScale(
        widget.notes,
        _selected,
        root: widget.scaleRoot!,
        scale: widget.scaleName!,
        dir: dir,
      ),
    );
  }

  void _fitScale() {
    if (!_hasScale) return;
    _commit(
      List.of(widget.notes),
      fitPitchNotesToScale(
        widget.notes,
        _scope,
        widget.scaleRoot!,
        widget.scaleName!,
      ),
    );
  }

  /// The chord stamp's scale (pentatonic → natural minor; null = none).
  String? get _chordScale => chordScaleFor(widget.scaleName);
  ChordType get _chordType => effectiveChordType(
    ChordType.byName(LoopPrefs.instance.chordType.value),
    widget.scaleName,
  );

  Rung _rungFor(int midi) => widget.ladder.firstWhere(
    (r) => r.midi == midi,
    orElse:
        () => Rung(
          midi: midi,
          name: '${kNoteNames[midi % 12]}${midi ~/ 12 - 1}',
          degree: midi % 12,
          freq: midiToFreq(midi),
          index: midi,
        ),
  );

  /// Bottom-up chord stamp: the drawn span becomes a chord rooted on [rung]
  /// (one edit, one undo step), auditioned once.
  void _stampAt(Rung rung, int a, int b) {
    final midis = chordMidis(
      _chordType,
      rung.midi,
      key: widget.scaleRoot ?? 'C',
      scale: _chordScale ?? 'major',
      inversion: LoopPrefs.instance.chordInversion.value,
      guitar: widget.guitar,
    );
    final edit = stampChordAt(
      widget.notes,
      PitchNote(
        midi: rung.midi,
        freq: rung.freq,
        step: math.min(a, b),
        dur: (a - b).abs() + 1,
      ),
      midis,
    );
    if (identical(edit.notes, widget.notes)) return;
    for (final m in midis) {
      if (m >= 0 && m <= 127) widget.onPreview?.call(_rungFor(m));
    }
    _commit(List.of(widget.notes), edit.notes, selection: edit.selection);
  }

  /// Top-down chord stamp under the selected melody notes.
  void _stampBelow() {
    final edit = stampChordsBelow(
      widget.notes,
      _selected,
      _chordType,
      key: widget.scaleRoot ?? 'C',
      scale: _chordScale,
    );
    if (!identical(edit.notes, widget.notes) && edit.selection.isNotEmpty) {
      final first = edit.selection.map((n) => n.startSteps).reduce(math.min);
      for (final n in edit.selection) {
        if (n.startSteps == first) widget.onPreview?.call(_rungFor(n.midi));
      }
    }
    _commitEdit(edit, _l.gridNoNotesToAdd);
  }

  Future<void> _chordSheet() async {
    await showChordTypeSheet(context, chromatic: _chordScale == null);
    if (!mounted) return;
    setState(() {});
    _focus.requestFocus();
  }

  void _toggleChordStamp() => setState(() {
    _chordStamp = !_chordStamp;
    if (_chordStamp) {
      _editing = false;
      _erasing = false;
      _resetGesture();
    }
  });

  // The three tools (ui-009 D: Add / Select / Erase).
  void _useDraw() => setState(() {
    _editing = false;
    _erasing = false;
    _resetGesture();
    _selected.clear();
  });
  void _useSelect() => setState(() {
    _editing = true;
    _erasing = false;
    _resetGesture();
  });
  void _useErase() => setState(() {
    _editing = false;
    _erasing = true;
    _resetGesture();
    _selected.clear();
  });

  /// Drawing with Scale snap on lands an out-of-scale row on the nearest
  /// scale pitch (ties go down).
  void _place(Rung rung, int a, int b) {
    if ((_scaleSnap || (widget.inKeyDraw && _hasScale)) &&
        !inScale(rung.midi, widget.scaleRoot!, widget.scaleName!)) {
      final m = nearestInScale(rung.midi, widget.scaleRoot!, widget.scaleName!);
      rung = widget.ladder.firstWhere(
        (r) => r.midi == m,
        orElse:
            () => Rung(
              midi: m,
              name: '${kNoteNames[m % 12]}${m ~/ 12 - 1}',
              degree: m % 12,
              freq: midiToFreq(m),
              index: m,
            ),
      );
    }
    if (_chordStamp && widget.onEdit != null) {
      _stampAt(rung, a, b);
      return;
    }
    // ui-009 F.4 (desktop): the note just placed is the picked one
    if (widget.chrome != null && widget.onEdit != null) {
      _placedOver = List.of(widget.notes);
    }
    widget.onPlace(rung, a, b);
    if (_placedOver != null && _pickPlaced()) setState(() {});
  }

  /// The notes as they were just before a note was placed (null: nothing
  /// waiting to be picked).
  List<PitchNote>? _placedOver;

  /// Picks what the last place added (the editor may hand the new notes over
  /// at once or with its next build). True when the selection changed.
  bool _pickPlaced() {
    final before = _placedOver;
    if (before == null || listEquals(before, widget.notes)) return false;
    _placedOver = null;
    final added = {
      for (final n in widget.notes)
        if (!before.contains(n)) n,
    };
    if (added.isEmpty || setEquals(added, _selected)) return false;
    _selected = added;
    return true;
  }

  /// One commit; warns (without merging) when same-pitch notes now stack on
  /// the same start.
  void _commitWarnStacks(List<PitchNote> after) {
    final before = List<PitchNote>.of(widget.notes);
    if (identical(after, widget.notes)) {
      _cancel();
      return;
    }
    final stacked =
        stackedPitchNoteCount(after) - stackedPitchNoteCount(before);
    _commit(before, after);
    if (stacked > 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(_l.gridStackedNotes(stacked)),
        ),
      );
    }
  }

  void _quantize() {
    final prefs = LoopPrefs.instance;
    _commitWarnStacks(
      quantizePitchNotes(
        widget.notes,
        _scope,
        grid: QuantizeGrid.byName(prefs.quantizeGrid.value).steps,
        strength: prefs.quantizeStrength.value / 100,
        ends: prefs.quantizeEnds.value,
        steps: widget.steps,
      ),
    );
  }

  Future<void> _quantizeSettings() async {
    final apply = await showQuantizeSheet(context, canApply: _canScope, desktop: widget.chrome != null);
    if (!mounted) return;
    setState(() {});
    if (apply) _quantize();
    _focus.requestFocus();
  }

  /// Commit a note-count-changing edit with its explicit selection; tell the
  /// user when there was nothing to do.
  void _commitEdit(PitchNoteEdit edit, String nothing) {
    if (identical(edit.notes, widget.notes)) {
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(nothing)));
      return;
    }
    _commit(List.of(widget.notes), edit.notes, selection: edit.selection);
  }

  String get _noSplit => _l.gridNoNotesToSplit;

  void _splitAtPlayhead() {
    final at = _snap ? widget.playStep.roundToDouble() : widget.playStep;
    _commitEdit(splitPitchNotesAt(widget.notes, _selected, at), _noSplit);
  }

  void _splitMiddle() => _commitEdit(
    splitPitchNotesEach(widget.notes, _selected, (n) {
      final mid = (n.startSteps + n.endSteps) / 2;
      return _snap ? mid.roundToDouble() : mid;
    }),
    _noSplit,
  );

  void _chop({int? parts, double? grid}) => _commitEdit(
    chopPitchNotes(widget.notes, _selected, parts: parts, grid: grid),
    _noSplit,
  );

  void _glue() => _commitEdit(
    gluePitchNotes(widget.notes, _selected),
    _l.gridNoNotesToGlue,
  );

  /// Split / Chop sheet: playhead, middle, N equal parts or a grid.
  Future<void> _splitSheet() async {
    var parts = 2;
    final action = await showModalBottomSheet<VoidCallback>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder: (context, setSheet) {
              Widget choice(String key, String label, VoidCallback run) =>
                  OutlinedButton(
                    key: ValueKey(key),
                    onPressed: () => Navigator.of(context).pop(run),
                    child: Text(label),
                  );
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_l.gridSplit),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        choice(
                          'split-playhead',
                          _l.gridAtPlayhead,
                          _splitAtPlayhead,
                        ),
                        choice(
                          'split-middle',
                          _l.gridAtMiddle,
                          _splitMiddle,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Text(_l.gridSplitParts(parts)),
                        Expanded(
                          child: Slider(
                            key: const ValueKey('chop-parts'),
                            min: 2,
                            max: 16,
                            divisions: 14,
                            value: parts.toDouble(),
                            onChanged: (v) => setSheet(() => parts = v.round()),
                          ),
                        ),
                        choice(
                          'chop-parts-apply',
                          _l.gridChop,
                          () => _chop(parts: parts),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final g in const [
                          QuantizeGrid.quarter,
                          QuantizeGrid.eighth,
                          QuantizeGrid.sixteenth,
                          QuantizeGrid.thirtySecond,
                        ])
                          choice(
                            'chop-grid-${g.name}',
                            g.label,
                            () => _chop(grid: g.steps),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
    );
    if (!mounted) return;
    action?.call();
    _focus.requestFocus();
  }

  /// Humanize once with the saved settings and a fresh seed. The result is
  /// stored, so undo/redo replay exactly this roll.
  void _humanize() {
    final prefs = LoopPrefs.instance;
    _commit(
      List.of(widget.notes),
      humanizePitchNotes(
        widget.notes,
        _scope,
        timingSteps: prefs.humanizeTiming.value,
        velocityRange: prefs.humanizeVelocity.value,
        seed: DateTime.now().microsecondsSinceEpoch & 0xFFFFFFFF,
        steps: widget.steps,
      ),
    );
  }

  Future<void> _humanizeSettings() async {
    final apply = await showHumanizeSheet(context, canApply: _canScope);
    if (!mounted) return;
    if (apply) _humanize();
    _focus.requestFocus();
  }

  /// Arpeggiate the selected chords with the saved settings (one undo step).
  void _arpeggiate() => _commitEdit(
    arpeggiatePitchNotes(
      widget.notes,
      _selected,
      currentArpSettings(),
      seed: DateTime.now().microsecondsSinceEpoch & 0xFFFFFFFF,
      steps: widget.steps,
    ),
    _l.gridNoChordsToArpeggiate,
  );

  Future<void> _arpSettings() async {
    final apply = await showArpSheet(context, canApply: _canEdit, desktop: widget.chrome != null);
    if (!mounted) return;
    setState(() {});
    if (apply) _arpeggiate();
    _focus.requestFocus();
  }

  void _legato() => _commit(
    List.of(widget.notes),
    legatoPitchNotes(widget.notes, _scope, steps: widget.steps),
  );

  /// gt-001 guitar stroke: one conversion = one undo step.
  void _commitStroke(GuitarStrokeEdit edit) {
    if (identical(edit.notes, widget.notes)) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(_l.gridNoChordsToConvert),
        ),
      );
      return;
    }
    _commit(List.of(widget.notes), edit.notes, selection: edit.selection);
    _focus.requestFocus();
  }

  void _stroke(StrokeDir dir) => _commitStroke(
    applyGuitarStroke(
      widget.notes,
      _selected,
      currentStrokeSpec(dir),
      bpm: widget.bpm,
    ),
  );

  void _strokePattern(StrokePattern pattern) {
    if (LoopPrefs.instance.strokePattern.value != pattern.id) {
      LoopPrefs.instance.setStroke(pattern: pattern.id);
    }
    _commitStroke(
      applyStrokePattern(
        widget.notes,
        _selected,
        pattern,
        down: currentStrokeSpec(StrokeDir.down),
        up: currentStrokeSpec(StrokeDir.up),
        bpm: widget.bpm,
      ),
    );
  }

  bool get _canRevertStroke =>
      widget.enabled &&
      widget.notes.any(
        (n) => n.stroke != null && !n.locked && _scope.contains(n),
      );

  void _revertStroke() =>
      _commitStroke(revertGuitarStroke(widget.notes, _selected));

  Future<void> _strokePanel() async {
    final result = await showGuitarStrokePanel(
      context,
      desktop: widget.chrome != null,
      canApply: _canScope,
      canRevert: _canRevertStroke,
      canAssign: _canScope,
      canRing: _canRing,
      canRevertRing: _canRevertRing,
      canChooseString: _canEdit,
      playableStrings: playableStringsFor(_editable),
      stringView: _stringView,
      grooved: widget.grooved,
      selectedCount: _selected.length,
      canArticulate: _canScope,
      articulationResult: _articulationResult,
      articulationShort: widget.articulationShort,
      naturalHarmonicInfo: _naturalHarmonicInfo,
      canSustain: _canScope,
      sustainResult: _sustainResult,
    );
    if (!mounted) return;
    setState(() {});
    switch (result?.action) {
      case GuitarStrokeAction.down:
        _stroke(StrokeDir.down);
      case GuitarStrokeAction.up:
        _stroke(StrokeDir.up);
      case GuitarStrokeAction.pattern:
        _strokePattern(
          strokePatternById(LoopPrefs.instance.strokePattern.value),
        );
      case GuitarStrokeAction.revert:
        _revertStroke();
      case GuitarStrokeAction.assignStrings:
        _assignStrings();
      case GuitarStrokeAction.ring:
        _ring();
      case GuitarStrokeAction.revertRing:
        _revertRing();
      case GuitarStrokeAction.toggleStringView:
        setState(() => _stringView = !_stringView);
      case GuitarStrokeAction.setString:
        _setString(result!.string);
      case GuitarStrokeAction.autoString:
        _setString(null);
      case GuitarStrokeAction.articulation:
        _articulate(result!.kind);
      case GuitarStrokeAction.sustain:
        _sustain();
      case null:
        break;
    }
    _focus.requestFocus();
  }

  void _snack(String text) => ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(text)));

  /// gt-003: the last 연주법 apply's counts (shown in the panel).
  String? _articulationResult;

  /// gt-003 "연주법": one apply = one undo. New applies snapshot the
  /// LoopPrefs defaults; refused notes are counted, never changed.
  void _articulate(ArticulationKind? kind) {
    final prefs = LoopPrefs.instance;
    final value =
        kind == null
            ? null
            : newArticulation(
              kind,
              staccatoMs: prefs.articulationStaccatoMs.value,
              palmMs: prefs.articulationPalmMs.value,
              palmVelScale: prefs.articulationPalmVelocity.value / 100,
            );
    final edit = applyArticulation(
      widget.notes,
      _selected,
      value,
      channelFor: widget.articulationChannel,
    );
    final line = _l.gridArticulationResult(edit.applied, edit.outOfRange, edit.noChannel);
    setState(() => _articulationResult = line);
    if (!identical(edit.notes, widget.notes)) {
      _commit(List.of(widget.notes), edit.notes, selection: edit.selection);
    }
    // the phone panel's toggles only speak up when a note was refused
    if (!widget.phoneSimple || edit.outOfRange > 0 || edit.noChannel > 0) {
      _snack(line);
    }
  }

  /// gt-003 display-only natural-harmonic info for the notes in scope that
  /// carry (or could carry) the harmonic tone, from their G2 strings.
  String? get _naturalHarmonicInfo {
    final notes = [
      for (final n in widget.notes)
        if (_scope.contains(n) &&
            (n.articulation?.kind == ArticulationKind.harmonicTone ||
                articulationFits(ArticulationKind.harmonicTone, n.midi)))
          n,
    ];
    if (notes.isEmpty) return null;
    final spots = <String>{
      for (final n in notes)
        if (naturalHarmonicPosition(n) case final p?)
          _l.gridHarmonicSpot(p.string, p.fret),
    };
    if (spots.isEmpty) {
      return _l.gridHarmonicNotNatural;
    }
    final list = spots.take(3).join(', ');
    return _l.gridHarmonicSpots(list);
  }

  /// gt-002 "줄 배정": one edit = one undo; reports the unassignable count
  /// (those notes are flagged on the grid, never moved).
  void _assignStrings() {
    final edit = assignStrings(widget.notes, _selected);
    setState(() => _stringView = true);
    final bad = edit.unassignable.length;
    if (!identical(edit.notes, widget.notes)) {
      _commit(List.of(widget.notes), edit.notes, selection: edit.selection);
    }
    _snack(
      bad == 0
          ? _l.gridStringsAssigned
          : _l.gridStringsUnassigned(bad),
    );
    _focus.requestFocus();
  }

  bool get _canRing =>
      widget.enabled &&
      widget.notes.any(
        (n) =>
            _scope.contains(n) &&
            !n.locked &&
            !n.muted &&
            n.guitarString != null,
      );

  bool get _canRevertRing =>
      widget.enabled &&
      widget.notes.any(
        (n) => _scope.contains(n) && !n.locked && n.ringBaseDur != null,
      );

  /// gt-002 "울림 아르페지오" over the selection (or the whole track up to
  /// the section end): one edit = one undo.
  void _ring() {
    final edit = applyRing(
      widget.notes,
      _selected,
      rangeEnd: ringRangeEnd(widget.notes, _selected, widget.steps),
    );
    if (identical(edit.notes, widget.notes)) {
      _snack(
        _l.gridNothingToRing,
      );
      return;
    }
    _commit(List.of(widget.notes), edit.notes, selection: edit.selection);
    _focus.requestFocus();
  }

  /// gt-004: the last "줄별 울림 유지" result (shown in the panel).
  String? _sustainResult;

  /// gt-004 "줄별 울림 유지" over the selection (or the whole track): one
  /// edit = one undo, including the automatic strings it writes. Nothing
  /// extended = a hint and no edit.
  void _sustain() {
    final r = applyStrokeSustain(
      widget.notes,
      _selected,
      sectionSteps: widget.steps,
    );
    final summary = r.summary(_l);
    final line =
        r.extended > 0
            ? summary
            : _l.gridSustainNothing(summary);
    setState(() => _sustainResult = line);
    if (r.extended > 0) {
      _commit(List.of(widget.notes), r.notes, selection: r.selection);
    }
    _snack(line);
    _focus.requestFocus();
  }

  void _revertRing() {
    final edit = revertRing(widget.notes, _selected);
    if (identical(edit.notes, widget.notes)) return;
    _commit(List.of(widget.notes), edit.notes, selection: edit.selection);
    _focus.requestFocus();
  }

  /// Manual string choice (null = back to automatic); refused notes are
  /// reported.
  void _setString(int? string) {
    final edit = setGuitarString(widget.notes, _selected, string);
    if (!identical(edit.notes, widget.notes)) {
      setState(() => _stringView = true);
      _commit(List.of(widget.notes), edit.notes, selection: edit.selection);
    }
    if (edit.refused > 0) {
      _snack(_l.gridStringRefused(string ?? 0, edit.refused));
    }
  }

  void _length(double amount) => _commit(
    List.of(widget.notes),
    resizePitchNotes(
      widget.notes,
      _selected,
      deltaSteps: amount,
      steps: widget.steps,
    ),
  );
  void _delete() => _commit(
    List.of(widget.notes),
    deletePitchNotes(widget.notes, _selected),
    selection: {},
  );

  /// ui-009 F.2 (desktop): a right click on a note deletes that one note,
  /// with any tool. Empty space: nothing. A locked note stays (the delete
  /// rule); the other picked notes stay picked. One undo step.
  void _deleteAt(GridPointer p) {
    if (!widget.enabled || widget.onEdit == null || _origin != null) return;
    final note = _at(p, beyondEnd: false);
    if (note == null) return;
    final before = List.of(widget.notes);
    final after = deletePitchNotes(before, {note});
    if (identical(after, before)) return;
    _commit(before, after, selection: {..._selected}..remove(note));
  }

  /// Mute unless every editable selected note is already muted (then unmute).
  bool get _allMuted => _editable.isNotEmpty && _editable.every((n) => n.muted);
  void _toggleMute() => _commit(
    List.of(widget.notes),
    setPitchNotesMuted(widget.notes, _selected, !_allMuted),
  );
  void _duplicate() {
    final before = List<PitchNote>.of(widget.notes);
    final after = duplicatePitchNotes(before, _selected, widget.steps);
    if (identical(after, before)) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            _l.gridNoRoomToDuplicate,
          ),
        ),
      );
      return;
    }
    _commit(before, after, selection: after.skip(before.length).toSet());
  }

  void _copy() {
    final selected = widget.notes.where(_selected.contains).toList();
    _clipboard.copy(selected);
    if (selected.isNotEmpty) {
      setState(
        () =>
            _pasteStep = selected
                .map((n) => n.endSteps.ceil())
                .reduce((a, b) => a > b ? a : b),
      );
    }
    _focus.requestFocus();
  }

  void _paste() {
    final before = List<PitchNote>.of(widget.notes);
    final copies = _clipboard.paste(atStep: _pasteStep, steps: _reach);
    if (copies.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            // ui-009 G: with a section that grows, no room = past 16 bars
            widget.onEditGrow != null
                ? L10n.of(context).sectionGrowMax
                : _l.gridNoRoomToPaste,
          ),
        ),
      );
      return;
    }
    // desktop (ui-009 F.3): the tool stays; the pasted notes are picked
    if (widget.chrome == null) {
      setState(() {
        _editing = true;
        _erasing = false;
      });
    }
    _commit(before, [...before, ...copies], selection: copies.toSet());
    _focus.requestFocus();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final command =
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    // ui-014 B: a key that plays a pad / piano key right now is the
    // instrument's, also after the user moved the keys around
    if (!command && DesktopInstrument.owns(event.physicalKey)) return KeyEventResult.ignored;
    // Ctrl/Cmd+Shift+C toggles chord stamp mode in any tool.
    // letters by key position on a non-Latin layout (Korean input)
    final key = shortcutKey(event);
    if (command &&
        shift &&
        key == LogicalKeyboardKey.keyC &&
        widget.enabled &&
        !HardwareKeyboard.instance.isAltPressed &&
        event is KeyDownEvent &&
        ModalRoute.of(context)?.isCurrent != false) {
      _toggleChordStamp();
      return KeyEventResult.handled;
    }
    // Outside Select the phone / legacy rows take paste only. ui-009 F.3:
    // on desktop the grid's shortcuts work with every tool once notes are
    // picked (and Ctrl/Cmd+A picks them); with nothing picked the key goes
    // on to the editor as before (Ctrl+L = loop, Ctrl+Shift+H = hum ...).
    final anyTool =
        widget.chrome != null &&
        (_selected.isNotEmpty || (command && key == LogicalKeyboardKey.keyA));
    if (HardwareKeyboard.instance.isAltPressed ||
        (!_editing &&
            !anyTool &&
            !(command && key == LogicalKeyboardKey.keyV)) ||
        !widget.enabled ||
        event is KeyUpEvent ||
        ModalRoute.of(context)?.isCurrent == false) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.escape) {
      setState(() {
        _resetGesture();
        _selected.clear();
      });
      return KeyEventResult.handled;
    }
    if (_base != null) return KeyEventResult.ignored;
    if (command && shift && key == LogicalKeyboardKey.keyA) {
      // Ctrl/Cmd+Shift+A: arpeggiate (plain A is a desktop piano key)
      if (event is KeyDownEvent && _canEdit) _arpeggiate();
    } else if (command && key == LogicalKeyboardKey.keyA) {
      setState(() => _selected = widget.notes.toSet());
    } else if (command &&
        key == LogicalKeyboardKey.keyC &&
        _selected.isNotEmpty) {
      if (event is KeyDownEvent) _copy();
    } else if (command &&
        key == LogicalKeyboardKey.keyV &&
        !_clipboard.isEmpty) {
      if (event is KeyDownEvent) _paste();
    } else if (command &&
        !shift &&
        key == LogicalKeyboardKey.keyD &&
        _canEdit) {
      // (Ctrl/Cmd+Shift+D is the editor's linked section duplicate)
      if (event is KeyDownEvent) _duplicate();
    } else if (command && key == LogicalKeyboardKey.keyE && _canEdit) {
      if (event is KeyDownEvent) {
        if (HardwareKeyboard.instance.isShiftPressed) {
          _splitSheet();
        } else {
          _splitAtPlayhead();
        }
      }
    } else if (command && key == LogicalKeyboardKey.keyJ && _canEdit) {
      if (event is KeyDownEvent) _glue();
    } else if (command &&
        shift &&
        widget.guitar &&
        (key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowDown)) {
      // gt-001: Ctrl/Cmd+Shift+↓/↑ = down/up stroke on guitar tracks
      // (arrows are never desktop instrument keys).
      if (event is KeyDownEvent && _canScope) {
        _stroke(
          key == LogicalKeyboardKey.arrowDown ? StrokeDir.down : StrokeDir.up,
        );
      }
    } else if (command &&
        shift &&
        widget.guitar &&
        key == LogicalKeyboardKey.keyG) {
      // gt-002: Ctrl/Cmd+Shift+G = assign strings
      if (event is KeyDownEvent && _canScope) _assignStrings();
    } else if (command &&
        shift &&
        widget.guitar &&
        key == LogicalKeyboardKey.keyI) {
      // gt-002: Ctrl/Cmd+Shift+I = ringing arpeggio (I is not bound
      // elsewhere; Ctrl/Cmd keeps it off the desktop instrument)
      if (event is KeyDownEvent && _canRing) _ring();
    } else if (command && key == LogicalKeyboardKey.keyL && _canScope) {
      if (event is KeyDownEvent) _legato();
    } else if (command && key == LogicalKeyboardKey.keyU && _canScope) {
      if (event is KeyDownEvent) {
        if (HardwareKeyboard.instance.isShiftPressed) {
          _quantizeSettings();
        } else {
          _quantize();
        }
      }
    } else if (command &&
        key == LogicalKeyboardKey.keyH &&
        HardwareKeyboard.instance.isShiftPressed &&
        _canScope) {
      // Ctrl/Cmd+Shift+H: plain H/K belong to the desktop QWERTY piano, whose
      // global handler only steps aside for Ctrl/Cmd (and Cmd+H hides macOS apps).
      if (event is KeyDownEvent) _humanize();
    } else if (command &&
        key == LogicalKeyboardKey.keyK &&
        _hasScale &&
        _canScope) {
      if (event is KeyDownEvent) _fitScale();
    } else if (command) {
      return KeyEventResult.ignored;
    } else if ((key == LogicalKeyboardKey.delete ||
            key == LogicalKeyboardKey.backspace) &&
        _canEdit) {
      _delete();
    } else if (key == LogicalKeyboardKey.keyM &&
        !HardwareKeyboard.instance.isShiftPressed &&
        _canEdit) {
      if (event is KeyDownEvent) _toggleMute();
    } else if (key == LogicalKeyboardKey.keyC && shift) {
      // C stamps a chord under the selection, Shift+C picks the kind (C is
      // outside the desktop QWERTY piano row).
      if (event is KeyDownEvent) _chordSheet();
    } else if (key == LogicalKeyboardKey.keyC &&
        widget.enabled &&
        _selected.isNotEmpty) {
      if (event is KeyDownEvent) _stampBelow();
    } else if ((key == LogicalKeyboardKey.arrowLeft ||
            key == LogicalKeyboardKey.arrowRight) &&
        _canEdit) {
      final amount = key == LogicalKeyboardKey.arrowLeft ? -_nudge : _nudge;
      if (HardwareKeyboard.instance.isShiftPressed) {
        _length(amount);
      } else {
        _shift(amount, 0);
      }
    } else if ((key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowDown) &&
        _canEdit) {
      final dir = key == LogicalKeyboardKey.arrowUp ? 1 : -1;
      if (HardwareKeyboard.instance.isShiftPressed) {
        _shift(0, 12 * dir);
      } else {
        _semitone(dir);
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget _button(
    String key,
    String label,
    VoidCallback? action, {
    bool active = false,
    VoidCallback? onLongPress,
    Color? color,
    bool outlined = false,
  }) {
    // ui-001 stage 4: the desktop tool row / inspector use 30 px buttons,
    // 12 px text and lime for "on" (the phone keeps its rows as they were)
    final desktop = widget.chrome != null;
    return TextButton(
      key: ValueKey(key),
      onPressed: widget.enabled ? action : null,
      onLongPress: widget.enabled ? onLongPress : null,
      style: TextButton.styleFrom(
        minimumSize: desktop ? const Size(30, 30) : const Size(32, 32),
        // desktop: really 30 px tall (no padded 48 px tap target)
        maximumSize: desktop ? const Size(double.infinity, 30) : null,
        tapTargetSize: desktop ? MaterialTapTargetSize.shrinkWrap : null,
        // and no compact desktop density shrinking it below 30
        visualDensity: desktop ? VisualDensity.standard : null,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        foregroundColor: active ? LT.bg : (color ?? LT.t2),
        backgroundColor:
            active
                ? (desktop ? LT.lime : widget.accent)
                : (outlined ? LT.surface2 : null),
        // ui-009 I: the Notes tab's row buttons
        side: outlined && !active ? const BorderSide(color: LT.border) : null,
        shape:
            outlined
                ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(LTRadius.chip),
                )
                : null,
        // the app font (styleFrom replaces, not merges, the label style)
        textStyle: TextStyle(
          fontSize: desktop ? 12 : 11,
          fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
        ),
      ),
      child: Text(label),
    );
  }

  Widget _scrollRow(ScrollController controller, List<Widget> children) =>
      SizedBox(
        height: 40,
        child: Scrollbar(
          controller: controller,
          thumbVisibility: true,
          scrollbarOrientation: ScrollbarOrientation.bottom,
          child: SingleChildScrollView(
            controller: controller,
            scrollDirection: Axis.horizontal,
            child: Row(children: children),
          ),
        ),
      );

  List<Widget> _toolItems() => [
    if (widget.focusToggle)
      Tooltip(
        message: _l.gridEnlargeEditor,
        child: IconButton(
          key: const ValueKey('grid-focus'),
          visualDensity: VisualDensity.compact,
          isSelected: LoopPrefs.instance.gridFocus.value,
          color: LT.t2,
          selectedIcon: Icon(Icons.close_fullscreen, color: widget.accent),
          onPressed: () {
            final prefs = LoopPrefs.instance;
            prefs.setGridLayout(focus: !prefs.gridFocus.value);
          },
          icon: const Icon(Icons.open_in_full, size: 18),
        ),
      ),
    // Beginners find the guitar tools here in both Draw and Select modes; it
    // opens the same panel as the inspector's ▸ (nothing selected = whole track).
    if (widget.guitar)
      _button(
        'note-guitar-tools',
        _l.gridGuitarTool,
        widget.enabled ? _strokePanel : null,
      ),
    _button(
      'note-draw',
      _l.gridDrawTool,
      _useDraw,
      active: !_editing && !_erasing,
    ),
    _button(
      'note-select',
      _l.gridSelectTool,
      _useSelect,
      active: _editing,
    ),
    // ui-009 D: no "area select" (dragging empty space in Select is the box)
    _button(
      'note-erase',
      _l.gridEraserTool,
      _useErase,
      active: _erasing,
    ),
    _button('note-copy', _l.ctxActionCopy, _selected.isEmpty ? null : _copy),
    _button(
      'note-paste',
      _l.gridPaste,
      _clipboard.isEmpty
          ? null
          : () {
            if (widget.chrome == null) {
              setState(() {
                _editing = true;
                _erasing = false;
              });
            }
            _paste();
          },
    ),

    if (_editing) ...[
      _snapButton(),
      _button(
        'note-multiple',
        _l.gridMultiSelect,
        () => setState(() => _multiple = !_multiple),
        active: _multiple,
      ),
      _button(
        'note-select-all',
        _l.ltSongsSelectAll,
        () => setState(() => _selected = widget.notes.toSet()),
      ),
      const SizedBox(width: 8),
      Text(
        key: const ValueKey('note-selection-status'),
        _selected.isEmpty
            ? _l.gridSelectHint
            : _editable.isEmpty
            ? _l.gridLockedNotes
            : _l.gridSelectedCount(_selected.length),
        style: const TextStyle(fontSize: 11, color: LT.t2),
      ),
    ],
    _button(
      'note-scale-snap',
      _l.gridScaleSnap,
      _hasScale
          ? () {
            final prefs = LoopPrefs.instance;
            prefs.setScaleSnap(!prefs.scaleSnap.value);
            setState(() {});
          }
          : null,
      active: _scaleSnap,
    ),
    _button(
      'grid-chord-stamp',
      _l.gridChordStamp,
      _toggleChordStamp,
      active: _chordStamp,
      onLongPress: _chordSheet,
    ),
    // Layout toggles (UI prefs only, docs/specs/grid-usability.md). 편집 확대
    // itself sits in the editor header next to Pads/Grid.
    _button('note-velocity-toggle', _l.gridVelocityLane, () {
      setState(_resetGesture);
      LoopPrefs.instance.setGridLayout(velocityLane: !_showVelocity);
    }, active: _showVelocity),
    if (_editing)
      _button(
        'note-tools-more',
        LoopPrefs.instance.gridToolsExpanded.value
            ? _l.gridToolsOneRow
            : _l.gridToolsTwoRows,
        () {
          final prefs = LoopPrefs.instance;
          prefs.setGridLayout(toolsExpanded: !prefs.gridToolsExpanded.value);
        },
        active: LoopPrefs.instance.gridToolsExpanded.value,
      ),
    _divider(),
  ];
  /// "격자 맞춤": a dragged / nudged note moves by whole steps (off: freely).
  Widget _snapButton() => _button(
    'note-snap',
    _snap ? _l.gridGridSnap : _l.gridFreeMove,
    () => setState(() => _snap = !_snap),
    active: _snap,
  );
  Widget _divider() => Container(
    width: 1,
    height: 20,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    color: LT.border,
  );
  Widget _tools() => _scrollRow(_toolScroll, _toolItems());

  List<Widget> _inspectorItems() {
    final values = _editable.map((n) => n.velocity).toSet();
    final strength =
        _velocityDraft ??
        (_editable.isEmpty
            ? 100
            : (_editable.map((n) => n.velocity ?? 100).reduce((a, b) => a + b) /
                    _editable.length)
                .round());
    final valueLabel =
        _velocityDraft?.toString() ??
        (values.length == 1
            ? values.single?.toString() ?? _l.gridDefaultValue
            : '—');
    final allLocked = _selected.isNotEmpty && _selected.every((n) => n.locked);
    final quantizeLabel =
        QuantizeGrid.byName(LoopPrefs.instance.quantizeGrid.value).label;
    final chance =
        _chanceDraft ??
        (_editable.isEmpty
            ? 1.0
            : _editable.map((n) => n.chance).reduce((a, b) => a + b) /
                _editable.length);
    final deviation =
        _deviationDraft ??
        (_editable.isEmpty
            ? 0
            : (_editable
                        .map((n) => n.velocityDeviation)
                        .reduce((a, b) => a + b) /
                    _editable.length)
                .round());
    return [
      _button(
        'note-time-left',
        '←',
        _canEdit ? () => _shift(-_nudge, 0) : null,
      ),
      _button(
        'note-time-right',
        '→',
        _canEdit ? () => _shift(_nudge, 0) : null,
      ),
      _button('note-pitch-down', '♭', _canEdit ? () => _semitone(-1) : null),
      _button('note-pitch-up', '♯', _canEdit ? () => _semitone(1) : null),
      _button(
        'note-octave-down',
        _l.gridOctaveDown,
        _canEdit ? () => _shift(0, -12) : null,
      ),
      _button(
        'note-octave-up',
        _l.gridOctaveUp,
        _canEdit ? () => _shift(0, 12) : null,
      ),
      _button(
        'note-length-down',
        _l.gridLengthShorter,
        _canEdit ? () => _length(-_nudge) : null,
      ),
      _button(
        'note-length-up',
        _l.gridLengthLonger,
        _canEdit ? () => _length(_nudge) : null,
      ),
      Text(
        _l.gridVelocityValue(valueLabel),
        style: const TextStyle(fontSize: 11, color: LT.t2),
      ),
      SizedBox(
        width: 130,
        child: Slider(
          key: const ValueKey('note-velocity'),
          min: 1,
          max: 127,
          divisions: 126,
          value: strength.toDouble().clamp(1, 127),
          activeColor: widget.accent,
          onChangeStart:
              !_canEdit ? null : (_) => _base = List.of(widget.notes),
          onChanged:
              !_canEdit
                  ? null
                  : (value) => setState(() {
                    _velocityDraft = value.round();
                    _preview = setPitchVelocity(
                      _base ?? widget.notes,
                      _selected,
                      value.round(),
                    );
                  }),
          onChangeEnd: !_canEdit ? null : (_) => _finish(),
        ),
      ),
      _button(
        'note-fit-scale',
        _l.noteFitScale,
        _hasScale && _canScope ? _fitScale : null,
      ),
      _button(
        'note-quantize',
        _l.gridQuantizeValue(quantizeLabel),
        _canScope ? _quantize : null,
        onLongPress: _quantizeSettings,
      ),
      _button('note-quantize-settings', '⚙', _quantizeSettings),
      _button(
        'note-split',
        _l.gridSplit,
        _canEdit ? _splitSheet : null,
      ),
      _button('note-glue', _l.noteGlue, _canEdit ? _glue : null),
      _button(
        'note-humanize',
        _l.noteHumanize,
        _canScope ? _humanize : null,
        onLongPress: _humanizeSettings,
      ),
      _button('note-humanize-settings', '⚙', _humanizeSettings),
      _button(
        'note-chord-stamp',
        _l.gridChordBelowType(_chordType.label(_l)),
        widget.enabled && _selected.isNotEmpty ? _stampBelow : null,
        onLongPress: _chordSheet,
      ),
      if (widget.guitar) ...[
        Text(
          _l.gridGuitarStroke,
          style: const TextStyle(fontSize: 11, color: LT.t2),
        ),
        _button(
          'stroke-down',
          '↓',
          _canScope ? () => _stroke(StrokeDir.down) : null,
        ),
        _button(
          'stroke-up',
          '↑',
          _canScope ? () => _stroke(StrokeDir.up) : null,
        ),
        for (final p in kStrokePatterns.skip(1))
          _button(
            'stroke-pattern-${p.id}',
            p.label,
            _canScope ? () => _strokePattern(p) : null,
            active: LoopPrefs.instance.strokePattern.value == p.id,
          ),
        _button('stroke-more', '▸', _strokePanel),
        if (_unassigned.isNotEmpty)
          _button(
            'guitar-unassigned-count',
            _l.gridNoString(_unassigned.length),
            () => setState(() => _selected = Set.of(_unassigned)),
          ),
      ],
      _button(
        'note-arpeggiate',
        _l.gridArpeggiate,
        _canEdit ? _arpeggiate : null,
        onLongPress: _arpSettings,
      ),
      _button('note-arpeggiate-settings', '⚙', _arpSettings),
      _button(
        'note-legato',
        _l.gridLegato,
        _canScope ? _legato : null,
      ),
      // the phone has no play chance (2026-11-02): desktop only
      if (!widget.phoneSimple && widget.showChance)
        Text(
          _l.gridChanceValue((chance * 100).round()),
          style: const TextStyle(fontSize: 11, color: LT.t2),
        ),
      if (!widget.phoneSimple && widget.showChance)
        SizedBox(
          width: 110,
          child: Slider(
            key: const ValueKey('note-chance'),
            min: 0,
            max: 100,
            divisions: 100,
            value: (chance * 100).clamp(0, 100).toDouble(),
            activeColor: widget.accent,
            onChangeStart:
                !_canEdit ? null : (_) => _base = List.of(widget.notes),
            onChanged:
                !_canEdit
                    ? null
                    : (value) => setState(() {
                      _chanceDraft = value.round() / 100;
                      _preview = setPitchChance(
                        _base ?? widget.notes,
                        _selected,
                        value.round() / 100,
                      );
                    }),
            onChangeEnd: !_canEdit ? null : (_) => _finish(),
          ),
        ),
      Text(
        _l.gridVariationValue('${deviation > 0 ? '+' : ''}$deviation'),
        style: const TextStyle(fontSize: 11, color: LT.t2),
      ),
      SizedBox(
        width: 110,
        child: Slider(
          key: const ValueKey('note-velocity-deviation'),
          min: -64,
          max: 64,
          divisions: 128,
          value: deviation.toDouble().clamp(-64, 64),
          activeColor: widget.accent,
          onChangeStart:
              !_canEdit ? null : (_) => _base = List.of(widget.notes),
          onChanged:
              !_canEdit
                  ? null
                  : (value) => setState(() {
                    _deviationDraft = value.round();
                    _preview = setPitchVelocityDeviation(
                      _base ?? widget.notes,
                      _selected,
                      value.round(),
                    );
                  }),
          onChangeEnd: !_canEdit ? null : (_) => _finish(),
        ),
      ),
      _button(
        'note-duplicate',
        _l.projectOptionDuplicate,
        _canEdit ? _duplicate : null,
      ),
      _button(
        'note-delete',
        _l.delete,
        _canEdit ? _delete : null,
        // the desktop footer marks delete with the danger colour
        color: widget.chrome != null ? LT.danger : null,
      ),
      _button(
        'note-mute',
        _allMuted ? _l.noteUnmute : _l.noteMute,
        _canEdit ? _toggleMute : null,
      ),
      _button(
        'note-lock',
        allLocked ? _l.gridUnlockNotes : _l.noteLock,
        _selected.isEmpty
            ? null
            : () => _commit(
              List.of(widget.notes),
              setPitchNotesLocked(widget.notes, _selected, !allLocked),
            ),
      ),
    ];
  }

  Widget _inspector() => _scrollRow(_inspectorScroll, _inspectorItems());

  // ── ui-001 stage 4: the desktop tool row and Notes tab ──
  // The same item widgets as the phone rows (keys, callbacks, selection);
  // only where they are drawn changes.

  /// Tool row (ui-009 D): the three tools as icons, one on (add · select ·
  /// erase); with Add, "one note | chord"; with notes picked, their count
  /// and copy; paste while something is copied; then guitar and the
  /// velocity lane where they were. Scale snap is in the editor's "Key"
  /// popover; grid snap, multi and select all are in the Notes tab.
  List<Widget> _desktopToolItems() {
    final l = L10n.of(context);
    Widget byKey(List<Widget> items, String key) =>
        items.firstWhere((w) => w.key == ValueKey(key));
    final items = _toolItems();
    final adding = !_editing && !_erasing;
    return [
      _toolGroup([
        _toolIcon('note-draw', LtIcons.edit, l.gridToolAdd, adding, _useDraw),
        _toolIcon(
          'note-select',
          LtIcons.selectTool,
          l.gridToolPick,
          _editing,
          _useSelect,
        ),
        _toolIcon(
          'note-erase',
          LtIcons.eraser,
          l.gridToolErase,
          _erasing,
          _useErase,
        ),
      ]),
      if (adding) ...[
        const SizedBox(width: 8),
        _toolGroup([
          _button(
            'grid-add-single',
            l.gridAddSingle,
            () => setState(() => _chordStamp = false),
            active: !_chordStamp,
          ),
          // long press or right click: the chord type
          GestureDetector(
            onSecondaryTap: widget.enabled ? _chordSheet : null,
            child: _button(
              'grid-chord-stamp',
              l.gridAddChord,
              () => setState(() => _chordStamp = true),
              active: _chordStamp,
              onLongPress: _chordSheet,
            ),
          ),
        ]),
      ],
      if (_selected.isNotEmpty) ...[
        const SizedBox(width: 10),
        Text(
          l.gridPickedCount(_selected.length),
          key: const ValueKey('grid-picked-count'),
          style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t2),
        ),
        const SizedBox(width: 4),
        byKey(items, 'note-copy'),
      ],
      if (!_clipboard.isEmpty) byKey(items, 'note-paste'),
      if (widget.guitar) ...[_divider(), byKey(items, 'note-guitar-tools')],
      if (!widget.velocityLaneFold) byKey(items, 'note-velocity-toggle'),
      // Select with nothing picked: the hint; only locked notes: says so
      if (_editing && (_selected.isEmpty || _editable.isEmpty)) ...[
        const SizedBox(width: 8),
        byKey(items, 'note-selection-status'),
      ],
    ];
  }

  /// One rounded group of 30 px buttons in the desktop tool row.
  Widget _toolGroup(List<Widget> children) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: LT.surface2,
      borderRadius: BorderRadius.circular(LTRadius.pill),
      border: Border.all(color: LT.border),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: children),
  );

  /// A tool of the desktop row: an icon, its name as the tooltip.
  Widget _toolIcon(
    String key,
    IconData icon,
    String name,
    bool active,
    VoidCallback onTap,
  ) => Tooltip(
    message: name,
    child: Semantics(
      selected: active,
      child: TextButton(
        key: ValueKey(key),
        onPressed: widget.enabled ? onTap : null,
        style: TextButton.styleFrom(
          fixedSize: const Size(36, 30),
          minimumSize: const Size(36, 30),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.standard,
          padding: EdgeInsets.zero,
          foregroundColor: active ? LT.bg : LT.t2,
          backgroundColor: active ? LT.lime : null,
        ),
        child: Ms(icon, size: 18, color: active ? LT.bg : LT.t2),
      ),
    ),
  );

  /// Notes tab (desktop inspector), the design's layout over the grid's own
  /// widgets: title + note names · position ← → ♭ ♯ · octave · length ·
  /// velocity / chance / variation · snap / multi / select all · sheet rows
  /// (quantize, chord below, arpeggiate, guitar, more: split / glue / legato /
  /// humanize / fit to scale) · a fixed footer (duplicate · mute · lock ·
  /// delete). Every button and slider is the one [_inspectorItems] /
  /// [_toolItems] build for the phone rows: same key, same callback.
  Widget _notesTab() {
    final l = L10n.of(context);
    final items = _inspectorItems();
    // a slider's key sits on the Slider inside its fixed-width SizedBox
    bool has(Widget w, String key) =>
        w.key == ValueKey(key) ||
        (w is SizedBox && w.child?.key == ValueKey(key));
    Widget k(String key) => items.firstWhere((w) => has(w, key));
    // the value label the phone row shows just before a slider
    Widget labelOf(String key) =>
        items[items.indexWhere((w) => has(w, key)) - 1];
    // ui-009 I: one 40 px line per item, its name in the left 52 px
    Widget line(String key, String name, List<Widget> children) =>
        NotesLine(key: ValueKey(key), name: name, children: children);
    // the grid's own button (key, callbacks), outlined, with a short label:
    // the line already says what it changes
    Widget small(String key, String label) {
      final own = k(key) as TextButton;
      return Padding(
        padding: const EdgeInsets.only(right: 4),
        child: _button(
          key,
          label,
          own.onPressed,
          onLongPress: own.onLongPress,
          outlined: true,
        ),
      );
    }

    // a slider line: the grid's own Slider, its value at the right end
    Widget sliderLine(String key, String name) {
      final text = (labelOf(key) as Text).data ?? '';
      return line('notes-line-$key', name, [
        Expanded(child: (k(key) as SizedBox).child!),
        SizedBox(
          width: 34,
          child: Text(
            text.substring(text.lastIndexOf(' ') + 1),
            key: ValueKey('$key-value'),
            maxLines: 1,
            textAlign: TextAlign.right,
            style: LTType.mono(size: 11, color: LT.t2),
          ),
        ),
      ]);
    }

    // ui-011 B: an action row. Left = the grid's own button (do it now),
    // right = the value now and its settings sheet.
    Widget action(
      String key,
      IconData icon,
      String name,
      String value,
      String settingsKey,
      VoidCallback onSettings,
    ) {
      final own = k(key) as TextButton;
      return NotesActionRow(
        actionKey: key,
        settingsKey: settingsKey,
        icon: icon,
        name: name,
        value: value,
        onAction: own.onPressed,
        onLongPress: own.onLongPress,
        onSettings: widget.enabled ? onSettings : null,
        settingsTip: l.inspectorSettings,
      );
    }

    // a button inside "Advanced": the grid's own, with the tab's wording
    Widget chip(String key, String label) {
      final own = k(key) as TextButton;
      return _button(
        key,
        label,
        own.onPressed,
        onLongPress: own.onLongPress,
        outlined: true,
      );
    }

    Widget footer(String key, IconData icon, String name, {Color? color}) =>
        NotesFooterIcon(
          buttonKey: key,
          icon: icon,
          name: name,
          onPressed: (k(key) as TextButton).onPressed,
          color: color,
        );
    final prefs = LoopPrefs.instance;
    final arpStyle = ArpStyle.values.firstWhere(
      (s) => s.name == prefs.arpStyle.value,
      orElse: () => ArpStyle.up,
    );
    final variation = (labelOf('note-velocity-deviation') as Text).data ?? '';
    final allLocked = _selected.isNotEmpty && _selected.every((n) => n.locked);
    final picked =
        _selected.toList()
          ..sort((a, b) => a.startSteps.compareTo(b.startSteps));
    final names = [
      for (final n in picked.take(12))
        '${kNoteNames[n.midi % 12]}${n.midi ~/ 12 - 1}',
    ];
    final lengths = _editable.map((n) => n.soundingSteps).toSet();
    final lengthValue =
        lengths.length == 1
            ? lengths.single
                .toStringAsFixed(2)
                .replaceFirst(RegExp(r'\.?0+$'), '')
            : '—';
    return Column(
      key: const ValueKey('grid-notes-tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // "고른 노트 n개" and the note names on one line
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: LT.border)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        l.inspectorSelectedNotes(_selected.length),
                        key: const ValueKey('grid-notes-title'),
                        style: LTType.inter(
                          size: 13,
                          weight: FontWeight.w800,
                          color: LT.t1,
                        ),
                      ),
                      if (names.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            names.join(' ') +
                                (picked.length > names.length ? ' …' : ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.mono(
                              size: 11,
                              weight: FontWeight.w700,
                              color: LT.lime,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                line('notes-line-position', l.inspectorPosition, [
                  small('note-time-left', '←'),
                  small('note-time-right', '→'),
                  // "격자 맞춤": the drag / nudge step, at the right end
                  // (every tool drags notes now: not only with Select)
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _snapButton(),
                      ),
                    ),
                  ),
                ]),
                line('notes-line-octave', l.inspectorOctave, [
                  small('note-octave-down', '−'),
                  small('note-octave-up', '+'),
                ]),
                line('notes-line-length', l.inspectorLength, [
                  small('note-length-down', '−'),
                  SizedBox(
                    width: 36,
                    child: Text(
                      lengthValue,
                      key: const ValueKey('note-length-value'),
                      textAlign: TextAlign.center,
                      style: LTType.mono(size: 11, color: LT.t2),
                    ),
                  ),
                  const SizedBox(width: 4),
                  small('note-length-up', '+'),
                ]),
                sliderLine('note-velocity', l.inspectorVelocity),
                // ui-011 B: three actions, then the folded "Advanced". (No
                // semitone, chance, multi or select-all lines: arrow keys,
                // Shift / Ctrl click and Ctrl+A do those.)
                action(
                  'note-quantize',
                  LtIcons.quantize,
                  l.noteQuantize,
                  QuantizeGrid.byName(prefs.quantizeGrid.value).label,
                  'note-quantize-settings',
                  _quantizeSettings,
                ),
                action(
                  'note-chord-stamp',
                  LtIcons.chord,
                  l.noteAddChord,
                  _chordType.label(l),
                  'note-chord-settings',
                  _chordSheet,
                ),
                action(
                  'note-arpeggiate',
                  LtIcons.arpeggio,
                  l.noteArpeggio,
                  arpStyle.label(l),
                  'note-arpeggiate-settings',
                  _arpSettings,
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: prefs.notesAdvancedOpen,
                  builder:
                      (context, open, _) => NotesAdvancedBox(
                        foldKey: 'note-more',
                        title: l.inspectorAdvanced,
                        open: open,
                        onToggle: () => prefs.setNotesAdvancedOpen(!open),
                        children: [
                          NotesAdvancedSlider(
                            key: const ValueKey('notes-advanced-variation'),
                            name: l.inspectorVariation,
                            slider:
                                (k('note-velocity-deviation') as SizedBox)
                                    .child!,
                            value: variation.substring(
                              variation.lastIndexOf(' ') + 1,
                            ),
                            valueKey: 'note-velocity-deviation-value',
                          ),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              chip('note-split', l.noteSplit),
                              chip('note-glue', l.noteGlue),
                              chip('note-legato', l.noteLegato),
                              chip('note-fit-scale', l.noteFitScale),
                              // long press or right click: its settings
                              Tooltip(
                                message: l.noteHumanizeTip,
                                waitDuration: const Duration(milliseconds: 600),
                                child: GestureDetector(
                                  onSecondaryTap:
                                      widget.enabled ? _humanizeSettings : null,
                                  child: chip('note-humanize', l.noteHumanize),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                ),
                // a guitar track's playing tools: as they were, under it
                if (widget.guitar)
                  _sheetRow(
                    Text(
                      l.inspectorGuitar,
                      style: LTType.inter(
                        size: 12,
                        weight: FontWeight.w700,
                        color: LT.t1,
                      ),
                    ),
                    'stroke-more',
                    _strokePanel,
                    below: [
                      k('stroke-down'),
                      k('stroke-up'),
                      for (final p in kStrokePatterns.skip(1))
                        k('stroke-pattern-${p.id}'),
                      if (_unassigned.isNotEmpty) k('guitar-unassigned-count'),
                    ],
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
        // ui-011 B: icons, each named by its tooltip; only delete is red
        NotesFooter(
          key: const ValueKey('grid-notes-footer'),
          children: [
            footer('note-duplicate', LtIcons.copy, l.noteDuplicate),
            footer(
              'note-mute',
              _allMuted ? LtIcons.volumeUp : LtIcons.volumeOff,
              _allMuted ? l.noteUnmute : l.noteMute,
            ),
            footer(
              'note-lock',
              allLocked ? LtIcons.lockOpen : LtIcons.lock,
              allLocked ? l.noteUnlock : l.noteLock,
            ),
            footer('note-delete', LtIcons.delete, l.noteDelete, color: LT.danger),
          ],
        ),
      ],
    );
  }

  /// ui-001 stage 5: the 24 px "강약" row above the velocity lane (the
  /// desktop's fold / unfold; the same LoopPrefs value as the phone toggle).
  Widget _velocityFoldRow() {
    final l = L10n.of(context);
    final open = _showVelocity;
    return Tooltip(
      message: open ? l.velocityLaneFold : l.velocityLaneUnfold,
      waitDuration: const Duration(milliseconds: 600),
      child: GestureDetector(
        key: const ValueKey('velocity-lane-fold'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          setState(_resetGesture);
          LoopPrefs.instance.setGridLayout(velocityLane: !open);
        },
        child: Container(
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: LT.border)),
          ),
          child: Row(
            children: [
              Icon(
                open ? Icons.expand_more : Icons.expand_less,
                size: 16,
                color: LT.t2,
              ),
              const SizedBox(width: 6),
              Text(
                l.velocityLaneRow,
                style: LTType.inter(
                  size: 11,
                  weight: FontWeight.w600,
                  color: LT.t2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A 34 px Notes-tab row: [main] (the existing action button, or a title)
  /// and a chevron that opens the existing settings sheet / panel ([onMore]);
  /// [below] = buttons shown under the row.
  Widget _sheetRow(
    Widget main,
    String moreKey,
    VoidCallback onMore, {
    List<Widget> below = const [],
    bool open = false,
  }) => Padding(
    // (ui-009 I: the lines above run edge to edge; these keep their inset)
    padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 34,
          padding: const EdgeInsets.only(left: 2),
          decoration: BoxDecoration(
            color: LT.surface2,
            borderRadius: BorderRadius.circular(LTRadius.chip),
            border: Border.all(color: LT.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: main),
              ),
              Tooltip(
                message: L10n.of(context).inspectorSettings,
                child: InkResponse(
                  key: ValueKey(moreKey),
                  radius: 16,
                  onTap: widget.enabled ? onMore : null,
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: Icon(
                      open ? Icons.expand_more : Icons.chevron_right,
                      size: 16,
                      color: LT.t2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (below.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(spacing: 4, runSpacing: 4, children: below),
          ),
      ],
    ),
  );

  /// ui-009 F.1: the desktop Add tool also edits what is there. A press on
  /// a note is that note (click = hear and pick it, drag = move, its right
  /// end = length); a press on empty space draws.
  bool get _addEdits =>
      widget.chrome != null && !_editing && !_erasing && widget.onEdit != null;
  bool get _gestures =>
      (widget.phoneSimple || _editing || _addEdits) && widget.onEdit != null;

  /// The roll itself (the keys, the lane with its notes).
  Widget _roll(List<PitchNote> display, Set<PitchNote> selected) => AbsorbPointer(
      absorbing: !widget.enabled,
      child: PitchGridSurface(
        ladder: widget.ladder,
        focusMidi: widget.focusMidi,
        eraseMode: widget.onEdit == null || (!widget.phoneSimple && _erasing),
        onPreview: widget.onPreview,
        notes: display,
        onPlace: _place,
        onErase: widget.onErase,
        playStep: widget.playStep,
        accent: widget.accent,
        steps: widget.steps,
        bars: widget.bars,
        windowOffset: widget.windowOffset,
        maxOffset: widget.maxOffset,
        onWindowChanged: widget.onWindowChanged,
        view: _view,
        onGestureStart: _gestures ? _start : null,
        onGestureMove: _gestures ? _move : null,
        onGestureEnd: _gestures ? _finish : null,
        onGestureCancel:
            !_gestures
                ? null
                : widget.phoneSimple
                ? _cancelPress
                : _cancel,
        twoFinger: widget.phoneSimple,
        // phone (2026-11-02): a note drags / selects; empty space MOVES the
        // roll (sideways, up / down); a tap there adds a note (or clears a
        // selection); held 1 s there, a drag selects an area
        // ui-021 C: the pick tool takes every press (a drag on empty space
        // picks an area); the erase tool none (a tap on a note takes it
        // away, a drag moves the roll)
        claimGesture:
            widget.phoneSimple && widget.onEdit != null
                ? (p) => switch (_tool) {
                  PhoneGridTool.pick => true,
                  PhoneGridTool.erase => false,
                  _ => _at(p) != null,
                }
                : _addEdits
                ? (p) => _at(p, beyondEnd: false) != null
                : null,
        onSecondaryDown: widget.chrome != null ? _deleteAt : null,
        cursorAt: widget.chrome != null ? _cursorAt : null,
        panEmpty: widget.phoneSimple && widget.onEdit != null,
        onEmptyTap: widget.phoneSimple && widget.onEdit != null ? _emptyTap : null,
        onNoteTap:
            widget.onEdit != null && _tool == PhoneGridTool.erase
                ? _deleteAt
                : null,
        onLongPressGesture:
            widget.onEdit != null && _tool == PhoneGridTool.add
                ? _startMarquee
                : null,
        longPressDelay: const Duration(milliseconds: 1000),
        // desktop edit view (chrome): the overlay scrollbar, full lane width
        scrollRail: widget.chrome == null,
        // ui-009 H: piano-style keys (and 20 px rows) on desktop; ui-021 B:
        // the phone has them too, with its own sizes
        pianoKeys: widget.chrome != null || widget.phoneLook != null,
        look: widget.phoneLook,
        selected: selected,
        marquee: _marquee,
        strokeMarks: widget.guitar,
        stringMarks: _showStrings,
        warnNotes: _unassigned,
        keyHighlight: widget.keyHighlight,
        reveal: _phoneReveal ?? widget.reveal,
      ),
    );

  /// ui-006 D: "shall we put the first note in?"
  Widget _emptyGuide() {
    final l = L10n.of(context);
    Widget tip(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Ms(icon, size: 14, color: LT.lime),
          ),
          const SizedBox(width: 8),
          Flexible(child: Text(text, style: LTType.inter(size: 12, color: LT.t2))),
        ],
      ),
    );
    return Container(
      key: const ValueKey('empty-grid-guide'),
      margin: const EdgeInsets.all(12),
      constraints: const BoxConstraints(maxWidth: 360),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: LT.surface.withValues(alpha: .94),
        borderRadius: BorderRadius.circular(LTRadius.card),
        border: Border.all(color: LT.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.emptyGridTitle, style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.t1)),
          tip(LtIcons.edit, l.emptyGridTip1),
          tip(LtIcons.checkCircle, l.emptyGridTip2),
          tip(LtIcons.mic, l.emptyGridTip3),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.phoneSimple &&
        _origin == null &&
        _selected.isNotEmpty &&
        !setEquals(_selected, _revealedSelection)) {
      _revealedSelection = Set.of(_selected);
      _phoneReveal = GridReveal(_phoneRevealSerial--, _selected.toList());
    }
    final display = _preview ?? widget.notes;
    final selected =
        _preview == null
            ? _selected
            : {
              for (
                var i = 0;
                i < (_base?.length ?? 0) && i < display.length;
                i++
              )
                if (_selected.contains(_base![i])) display[i],
            };
    // ui-006 D (desktop): while the roll is empty, a card in its middle
    // says how to start. It takes no clicks (the cells behind it do).
    final guide = widget.chrome != null && widget.onEdit != null && display.isEmpty;
    final surface = Stack(
      children: [
        Positioned.fill(child: _roll(display, selected)),
        if (guide)
          Positioned.fill(
            child: IgnorePointer(child: Center(child: _emptyGuide())),
          ),
      ],
    );
    if (widget.onEdit == null) return surface;
    final prefs = LoopPrefs.instance;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _key,
      child: Listener(
        onPointerDown: (_) {
          if (!_editing) _focus.requestFocus();
        },
        child: ListenableBuilder(
          listenable: Listenable.merge([
            prefs.gridFocus,
            prefs.gridToolsExpanded,
            prefs.gridVelocityLane,
            prefs.gridVelocityLaneChosen,
          ]),
          builder:
              (context, _) => LayoutBuilder(
                builder: (context, constraints) {
                  final laneHeight =
                      widget.compactVelocityLane
                          ? 38.0
                          : (constraints.maxHeight * .2).clamp(38.0, 64.0);
                  // Secondary tools get their own row only when asked for and
                  // there is room; otherwise one scrollable row (primary first).
                  final twoRows =
                      _editing &&
                      prefs.gridToolsExpanded.value &&
                      !prefs.gridFocus.value &&
                      constraints.maxHeight >= 200;
                  // ui-001 stage 4: the desktop editor draws the tools and the
                  // inspector outside (GridChrome)
                  final external = widget.chrome != null;
                  if (widget.phoneSimple) {
                    // 2026-11-02: no velocity lane under the roll — the
                    // selected notes' sound is set in a panel on the right.
                    // The selection bar and that panel FLOAT over the roll:
                    // selecting never resizes it, so no note moves on screen
                    // (device: tapping a note seemed to shift it).
                    final panelW = constraints.maxHeight >= 320 ? 92.0 : 160.0;
                    final picked = _selected.isNotEmpty;
                    if (picked || _view.tail > 0) {
                      _keepPickedBesidePanel(constraints.maxWidth, panelW);
                    }
                    return Stack(
                      key: const ValueKey('phone-grid-body'),
                      children: [
                        Positioned.fill(child: surface),
                        if (!picked)
                          Positioned(
                            top: 2,
                            right: 16, // clear of the scroll rail
                            child: _phoneMoreButton(),
                          ),
                        if (picked)
                          Positioned(
                            top: 0,
                            left: 0,
                            right: panelW,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: LT.surface.withValues(alpha: .96),
                                border: const Border(
                                  bottom: BorderSide(color: LT.border),
                                ),
                              ),
                              child: _phoneSelectionBar(),
                            ),
                          ),
                        if (picked)
                          Positioned(
                            top: 0,
                            right: 0,
                            bottom: 0,
                            child: _phoneNotePanel(),
                          ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      if (external)
                        const SizedBox.shrink()
                      else if (_editing && !twoRows)
                        _scrollRow(_toolScroll, [
                          ..._toolItems(),
                          const SizedBox(width: 8),
                          ..._inspectorItems(),
                        ])
                      else
                        _tools(),
                      Expanded(child: surface),
                      if (widget.velocityLaneFold) _velocityFoldRow(),
                      if (_showVelocity && constraints.maxHeight >= 96)
                        AnimatedBuilder(
                          animation: _view,
                          builder:
                              (context, _) => VelocityLane(
                                desktop: widget.chrome != null,
                                height: laneHeight,
                                notes: display,
                                selected: selected,
                                steps: widget.steps,
                                accent: widget.accent,
                                leftInset: PitchGridAxis.gutterWidth(
                                  rail: widget.onWindowChanged != null,
                                  keys: widget.phoneLook?.keysWidth,
                                  piano: widget.chrome != null,
                                ),
                                rightInset:
                                    widget.chrome == null
                                        ? PitchGridAxis.scrollRailWidth
                                        : 0,
                                view: _view.view,
                                enabled: widget.enabled,
                                chanceMode: _chanceLane,
                                onModeChanged:
                                    !widget.showChance
                                        ? null
                                        : (chance) => setState(() {
                                          _chanceLane = chance;
                                          _resetGesture();
                                        }),
                                onStart: _startVelocity,
                                onDelta: _moveVelocity,
                                onEnd: _finish,
                                onCancel: _cancel,
                              ),
                        ),
                      if (twoRows && !external) _inspector(),
                    ],
                  );
                },
              ),
        ),
      ),
    );
  }
}

/// A fader cap for the phone velocity slider: thin along the track, long
/// across it (the slider is turned upright, so it reads as a flat bar).
class _FaderCapShape extends SliderComponentShape {
  const _FaderCapShape();

  static const _along = 4.0, _across = 28.0;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size(_along, _across);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: _along, height: _across),
      const Radius.circular(2),
    );
    canvas.drawRRect(
      r.shift(const Offset(1, 0)),
      Paint()..color = Colors.black.withValues(alpha: .45),
    );
    // solid, no groove (2026-11-02)
    canvas.drawRRect(r, Paint()..color = sliderTheme.thumbColor ?? LT.lime);
  }
}
