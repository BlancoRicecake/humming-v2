import '../widgets/desktop_workspace.dart';
import '../widgets/desktop_top_bar.dart';
import '../widgets/desktop_section_band.dart';
import '../widgets/timeline_minimap.dart';
import '../widgets/touch_target.dart';
import '../widgets/surfaces/pitch_grid_surface.dart'
    show PitchGridLook, GridReveal, PitchGridViewLink, PitchKeyHighlight;
import '../widgets/surfaces/grid_chrome.dart';
import '../widgets/surfaces/phone_drum_grid.dart';
import '../widgets/surfaces/phone_grid_tools.dart';
import '../widgets/surfaces/phone_vocal_sound_surface.dart';
import '../widgets/desktop_inspector.dart';
import '../widgets/desktop_mixer_panel.dart';
import '../widgets/desktop_song_sections.dart';
import '../widgets/track_kind_cards.dart';
import '../widgets/sheets/drum_keys_dialog.dart';
import '../widgets/sheets/pad_sound_dialog.dart';
import '../widgets/surfaces/vocal_record_surface.dart';
import '../widgets/surfaces/vocal_sound_surface.dart';
import '../widgets/beat_flash.dart';
import '../widgets/listen_mode_switch.dart';
import '../widgets/sheets/vocal_device_dialog.dart';
import '../music/vocal_fx.dart' show VocalFxRenderer;
import '../music/track_names.dart';
import '../widgets/shortcut_help.dart';
import '../widgets/desktop_instrument.dart';
import '../widgets/sheets/sample_workbench.dart';
import '../widgets/sheets/guitar_board.dart';
import '../../audio/guitar_engine.dart';

// LoopTap — Editor (the core screen). README §4.
// A Ticker-driven transport clock sweeps a loop (16 steps/bar), with swing on
// odd 16ths.
//
// Desktop (ui-001 ...): one top bar with the transport, then the arrange or
// the edit view. Phone (ui-020): its own one-row top bar with the transport,
// then the arrange view (section row + track rows) or the edit view (tool
// row + the track's surface). The phone's old stack (top bar · SONG section
// bar · arrangement strip · surface header · surface · transport bar) is
// gone.
//
// M1: shell + clock + sections + transport wired. Track surfaces land in M2–M4
// (a placeholder fills the surface area for now).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart' show AudioPlayer, DeviceFileSource;
import 'dart:typed_data';

import 'package:dio/dio.dart' show DioException, DioExceptionType;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter/foundation.dart'
    show listEquals, mapEquals, setEquals, visibleForTesting;
import 'package:flutter/scheduler.dart';
import 'dart:ui' show AppExitResponse;
import 'package:provider/provider.dart';

import '../../api/engine_api.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/models.dart' as eng;
import '../audio/loop_audio.dart';
import '../input_kind.dart';
import '../layout_mode.dart';
import '../audio/my_sound_kit.dart';
import '../audio/vocal_fx_processor.dart';
import '../models/loop_models.dart';
import '../music/hum_map.dart';
import '../music/vocal_fx_catalog.dart';
import '../music/vocal_midi.dart';
import '../music/midi_section_import.dart';
import '../music/drum_note_edit.dart';
import '../music/groove.dart';
import '../music/guitar_stroke.dart';
import '../music/note_random.dart';
import '../music/pad_sounds.dart';
import '../music/pan.dart';
import '../music/section_links.dart';
import '../music/section_names.dart';
import '../music/pitch_note_edit.dart';
import '../music/pitch_clipboard.dart';
import '../music/audition.dart';
import '../music/guitar_articulation.dart';
import '../music/solo_status.dart';
import '../widgets/solo_status_notice.dart';
import '../music/timeline_view.dart';
import '../music/instruments.dart';
import '../music/song_util.dart';
import '../music/soundfont_catalog.dart';
import '../music/theory.dart';
import '../music/wav_codec.dart';
import '../music/wav_export.dart' show bounceVocalClipsStereo, vocalTrackIds;
import '../state/loop_prefs.dart';
import '../state/loop_storage.dart';
import '../state/loop_store.dart';
import '../state/my_sound_library.dart';
import '../theme/atoms.dart';
import '../theme/pad_scale.dart';
import '../theme/tokens.dart';
import '../widgets/arrangement.dart';
import '../widgets/save_error.dart';
import '../widgets/guided_hum_panel.dart';
import '../widgets/hum_start_screen.dart';
import '../widgets/track_clear_notice.dart';
import '../widgets/phone_section_row.dart';
import '../widgets/sheets/phone_track_sheet.dart';
import '../widgets/sheets/hum_modal.dart';
import '../widgets/sheets/desktop_export_drawer.dart';
import '../widgets/sheets/phone_export_sheet.dart';
import '../widgets/sheets/phone_hum_window.dart';
import '../widgets/sheets/instrument_sheet.dart';
import '../widgets/sheets/key_sheet.dart';
import '../widgets/sheets/lt_modal.dart';
import '../../audio/headset.dart';
import '../../audio/synth.dart' show SynthEngine;
import '../widgets/sheets/phone_drum_sounds.dart';
import '../widgets/sheets/phone_mixer_panel.dart';
import '../widgets/sheets/midi_import_sheet.dart';
import '../widgets/sheets/vocal_record_modal.dart';
import '../widgets/sheets/vocal_editor.dart';
import '../widgets/sheets/vocal_midi_sheet.dart';
import '../widgets/surfaces/drum_surface.dart';
import '../widgets/surfaces/live_pads.dart';
import '../widgets/surfaces/step_grid.dart';
import '../widgets/surfaces/vocal_surface.dart';
import '../widgets/phone_playback_settings.dart';
import '../widgets/phone_tool_row.dart';
import '../widgets/phone_vocal_row.dart';
import '../widgets/phone_top_bar.dart';
import '../widgets/phone_track_chip.dart';
import '../../services/product_analytics.dart';


/// Longest guided hum take (2026-11-02: the user stops it; 20 s at most).
const kGuidedHumMaxMs = 20000;
class EditScreen extends StatefulWidget {
  const EditScreen({
    super.key,
    required this.song,
    this.guidedStart = false,
    this.humStart = false,
    this.guidedEntrySource = 'new_song',
    this.midiFilePicker,
    this.humEngine,
    this.exportOnOpen = false,
    this.midiOpenedNote,
  });

  /// ui-006 C: the song was just made from a MIDI file. The desktop editor
  /// opens in the arrange view and shows this line under the top bar for a
  /// few seconds ("opened song.mid · 3 tracks · 16 bars").
  final String? midiOpenedNote;
  final String guidedEntrySource;

  /// The song list's card "Export" (2026-11-02): open the export drawer at
  /// once and go back to the list when it closes (saving only if changed).
  final bool exportOnOpen;

  /// Test seam for "MIDI passage as new section"; null = the platform picker.
  @visibleForTesting
  final MidiFilePicker? midiFilePicker;
  /// Test seam for conversion responses; normal recording uses EngineApi.
  @visibleForTesting
  final EngineApi? humEngine;
  final bool guidedStart;

  /// ui-006 B (desktop): "start with a hum" as three steps on the whole
  /// screen (record, listen, editor). Nothing is saved until "add this
  /// melody"; leaving any other way leaves no song. Phones and tablets get
  /// the guided start instead.
  final bool humStart;
  final Song song;

  /// Tests force the desktop (true) or phone (false) layout; null = platform.
  @visibleForTesting
  static bool? get debugDesktopOverride => LayoutMode.debugDesktopOverride;
  static set debugDesktopOverride(bool? value) => LayoutMode.debugDesktopOverride = value;

  /// Test seam for the instrument recording screen's audio engine (ui-010
  /// E-3); null = the real one (humtrack_guitar.dll).
  @visibleForTesting
  static GuitarEngine Function()? debugGuitarEngine;

  /// Test seam for the vocal sound screen's rendering (ui-010 E-2); null =
  /// the real renderer (local effects, the server for autotune).
  @visibleForTesting
  static VocalFxRenderer Function(String songId, String sectionId)? debugVocalFxRenderer;

  /// Test seam (ui-020 D): forget the view each song was last shown in on
  /// the phone, as an app restart does.
  @visibleForTesting
  static void debugForgetPhoneViews() => _EditScreenState._phoneViewOf.clear();

  @override
  State<EditScreen> createState() => _EditScreenState();
}

/// Test seam: the editor's sections, and notes put on the active track as a
/// converted hum would (`tester.state(...) as EditScreenDebug`).
@visibleForTesting
abstract interface class EditScreenDebug {
  List<Section> get debugSections;
  void debugAddNotesToActive(List<PitchNote> notes);
}

// TickerProviderStateMixin (not Single*) — the transport clock disposes and
// re-creates its Ticker on every play/stop, which Single* would assert against.
class _EditScreenState extends State<EditScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver
    implements EditScreenDebug {
  @override
  List<Section> get debugSections => _sections;

  @override
  void debugAddNotesToActive(List<PitchNote> notes) => setState(() {
    _tracks[_activeId]?.pitchNotes.addAll(notes);
  });

  final _guitarSettingsRequest = ValueNotifier<int>(0);

  // ── ui-010 E-3: the desktop instrument recording screen ──
  bool get _guitarDesk => _desktop && _guitarInput;
  final _guitarRecordRequest = ValueNotifier<int>(0);
  final _guitarListenRequest = ValueNotifier<int>(0);
  final _guitarStatus = ValueNotifier<GuitarStatus>(const GuitarStatus());

  /// 'sound' | 'record': the side that is up (for as long as the song is
  /// open). The board comes first, as it always did.
  String _guitarView = 'sound';

  /// A take is running on the board (count-in to saved).
  bool _guitarTaking = false;
  bool get _guitarSoundView =>
      _guitarDesk && _guitarView == 'sound' && !_guitarTaking;

  /// A take (vocal or instrument) is running: Space, undo and the play
  /// buttons leave it alone.
  bool get _takeRunning => _vocalTake != null || _guitarTaking;
  late final _guitarPedals = {
    for (final e in widget.song.guitarBoards.entries)
      e.key: GuitarPedalSettings.fromJson(e.value),
  };
  final _editedGuitarTracks = <String>{};
  bool get _guitarInput => Platform.isWindows && _activeId.startsWith('${kGuitarInputTrack.id}_x');

  final LoopAudio _audio = LoopAudio.instance;
  final PitchClipboard _noteClipboard = PitchClipboard();
  bool _desktopClosing = false;

  /// ui-029: the desktop LAYOUT is in use (a PC; a tablet whose window is
  /// large enough). What the device can do is [_pc].
  bool get _desktop => _wideNow;
  bool _wideNow = false;
  bool _syncingLayout = false;

  /// ui-029 A: the window became large enough for the desktop layout, or too
  /// small for it (a tablet's split view, a window being resized, a turn to
  /// portrait). Called at the start of every build. The song, what was
  /// changed, undo, the track and the section stay, and what plays goes on;
  /// the view goes to the same side (arrange / edit). Not during a take: the
  /// layout waits until the take has ended.
  void _syncLayout() {
    final wide = LayoutMode.wide(context);
    if (wide == _wideNow || _layoutLocked) return;
    final arrange = _wideNow ? _arrangeView : _phoneView == 'arrange';
    _wideNow = wide;
    // (what only one of the layouts has is put away)
    _mixerOpen = false;
    _inspectorOverlay = false;
    _phoneSectionTools = false;
    if (wide) {
      _syncingLayout = true;
      LoopPrefs.instance.setDesktopView(arrange ? LoopPrefs.kDesktopViewArrange : LoopPrefs.kDesktopViewEdit);
      _syncingLayout = false;
    } else {
      _phoneView = arrange ? 'arrange' : 'edit';
    }
  }

  /// A take is being recorded or counted in (a vocal take, a hum take, the
  /// record button): the layout does not change under it.
  bool get _layoutLocked => _viewLocked || _humTakeOf != null || _phoneHumWindow;

  /// ui-029: the device is a PC: it has file windows and a web checkout, and
  /// cannot say whether a headset is on.
  bool get _pc => LayoutMode.desktopOs;

  // ── ui-020: the phone editor's two views ──
  /// 'arrange' = the section row and the track rows; 'edit' = the tool row
  /// and the editing surface (ui-020 B, C). The track list / pad split and
  /// its handle are gone from the phone (the saved share is left alone).
  ///
  /// ui-020 D: a song opened for the first time shows the edit view when it
  /// has one track or none, or nothing in it yet (a new song), and the
  /// arrange view otherwise. Opened again while the app runs, it shows the
  /// view it was last in. (The phone's own memory: the desktop keeps one
  /// view for every song, also across restarts.)
  static final Map<String, String> _phoneViewOf = {};
  String _phoneViewNow = 'edit';
  String get _phoneView => _phoneViewNow;
  set _phoneView(String view) {
    _phoneViewNow = view;
    _phoneViewOf[widget.song.id] = view;
  }

  bool get _phoneArrange => !_desktop && _phoneView == 'arrange';

  /// ui-020 C: the selected section's tools are out in the section row (a
  /// press on a section shows them; the same chip again or a track puts
  /// them away).
  bool _phoneSectionTools = false;

  /// No switch while recording / counting in, as on the desktop.
  void _setPhoneView(String view) {
    if (_desktop || _viewLocked || _guided || view == _phoneView) return;
    setState(() {
      _phoneView = view;
      _phoneSectionTools = false;
    });
  }

  /// ui-001 stage 3 (desktop): 'arrange' = the timeline takes the window,
  /// 'edit' = a 44 px minimap above the editing surface.
  bool get _arrangeView =>
      _desktop &&
      (LoopPrefs.instance.desktopView.value == LoopPrefs.kDesktopViewArrange ||
          _noTracks);

  /// ui-006 D: the song has no tracks (it was started as an empty editor, or
  /// its last track was deleted). The desktop then shows the arrange view
  /// with the "no tracks yet" cards; nothing plays, records or is edited.
  bool get _noTracks => _sec.trackMetas.isEmpty;
  bool get _editView => _desktop && !_arrangeView;

  /// No view switch while recording / counting in.
  bool get _viewLocked =>
      _recording || _countDown > 0 || _vocalTake != null || _guitarTaking;

  // ── ui-010 E-1: the desktop vocal screen records in place ──
  /// A vocal track (an old song's Audio track too) on desktop; the
  /// instrument recording track keeps its board until its turn (E-3).
  bool get _vocalDesk => _desktop && _vocalScreen;

  /// ui-023 (PWO-04): a phone's vocal track records in place too, on the
  /// same parts in a phone's layout. The instrument recording track keeps
  /// its old screen there (whatever the platform: [_guitarInput] is true on
  /// Windows only).
  bool get _vocalScreen =>
      _meta.kind == TrackKind.vocal &&
      (_desktop ? !_guitarInput : !_activeId.startsWith('${kGuitarInputTrack.id}_x'));

  /// 'section' | 'song': which take the screen shows and records.
  String _vocalRange = 'section';

  /// The whole-song take needs more than one section instance.
  bool get _songRangeOk =>
      _sections.fold<int>(0, (a, s) => a + s.repeats) > 1;
  bool get _vocalSong => _vocalRange == 'song' && _songRangeOk;

  /// The take that is running on the vocal screen (count-in to commit).
  ({bool song, HeadsetRoute route})? _vocalTake;
  bool _vocalStarting = false;
  final _vocalTakeKey = GlobalKey<VocalTakeState>();

  /// Whether headphones are on (asked when the vocal screen first shows and
  /// with every take): without them a take has no backing and no click, and
  /// the empty box says so. Null: not known yet.
  HeadsetRoute? _vocalRoute;
  bool _vocalRouteAsked = false;

  // ── ui-023 B: how the singer listens, on a phone ──
  /// The device could not be asked: the saved answer (the desktop's) says.
  bool _vocalRouteUnknown = false;
  Timer? _vocalRouteTimer;

  /// A take plays the backing and the click.
  bool get _vocalEarphones =>
      _vocalRouteUnknown
          ? LoopPrefs.instance.vocalBackingOn.value
          : (_vocalRoute ?? HeadsetRoute.none) != HeadsetRoute.none;

  /// What the desktop record screen says: a take is recorded with the
  /// backing and the click. (A PC: the switch's value; a tablet: its
  /// headset, and the switch only where the device cannot be asked.)
  bool get _vocalHeard =>
      _pc
          ? _vocalRoute != HeadsetRoute.none || LoopPrefs.instance.vocalBackingOn.value
          : _vocalEarphones;

  /// The beats of a take that has no click (shown on the record screen).
  final BeatSignal _vocalBeat = BeatSignal();

  Future<void> _refreshVocalRoute() async {
    final known = await headsetRouteKnown();
    if (!mounted) return;
    final route = known ?? HeadsetRoute.none;
    if (route != _vocalRoute || (known == null) != _vocalRouteUnknown) {
      setState(() {
        _vocalRoute = route;
        _vocalRouteUnknown = known == null;
      });
    }
    // ui-030 A: the hum window's line and border follow the headset
    _phoneHumHeard.value = _vocalEarphones;
  }

  /// The device does not say when a headset goes on or off: while the
  /// phone's record screen is up and no take runs, it is asked again every
  /// two seconds.
  void _watchVocalRoute() {
    if (_vocalRouteTimer != null) return;
    _refreshVocalRoute();
    _vocalRouteTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      final watched = _humStart || _phoneHumWindow || (_vocalScreen && !_phoneArrange && !_vocalSoundView);
      if (!mounted || _pc || !watched) {
        timer.cancel();
        _vocalRouteTimer = null;
        return;
      }
      if (_vocalTake == null && !_vocalStarting && !_vocalAsking && _humTakeOf == null && !_humAsking) {
        _refreshVocalRoute();
      }
    });
  }

  /// The chip, where the device cannot say: the question of the first take.
  Future<void> _askVocalListening() async {
    if (_vocalTake != null || _vocalStarting || _vocalAsking) return;
    _vocalAsking = true;
    try {
      await askListenMode(context, phone: true);
    } finally {
      _vocalAsking = false;
    }
    if (mounted) setState(() {});
  }

  // ── ui-010 E-2: "Sound | Record" ──
  /// 'record' | 'sound': the side of the vocal screen that is up (for as
  /// long as the song is open).
  String _vocalView = 'record';
  bool get _vocalSoundView =>
      _vocalScreen && _vocalView == 'sound' && _vocalTake == null;

  /// The sound screen folds the track list; its own fold, not the saved one.
  bool _soundTracksFolded = true;
  bool get _tracksFolded =>
      _vocalSoundView || _guitarSoundView ? _soundTracksFolded : LoopPrefs.instance.editTracksFolded.value;
  void _setTracksFolded(bool folded) {
    if (_vocalSoundView || _guitarSoundView) {
      setState(() => _soundTracksFolded = folded);
    } else {
      LoopPrefs.instance.setEditTracksFolded(folded);
    }
  }

  /// The sound picked on a vocal track with nothing recorded yet (by track
  /// id): the next take gets it. Not saved with the song.
  final Map<String, List<FxNode>> _vocalSoundPending = {};
  bool _vocalFxBusy = false;
  double _vocalFxAmount = .7;
  bool _vocalPreviewOn = false, _vocalPreviewDry = false;
  StreamSubscription<bool>? _vocalPreviewSub;

  void _layoutPrefsChanged() {
    if (mounted && !_syncingLayout) setState(() {});
  }

  // (ui-029 B: a tablet's row buttons are 44 wide each: the names keep
  // their room)
  double _trackLabelWidth = LayoutMode.touch ? 300 : 220;

  // ui-001 stage 3: the roll view the minimap follows (owned by the StepGrid),
  // the arrange view's timeline zoom/scroll while the edit view is shown, the
  // editor commands' focus (Tab / Enter after a view switch) and which
  // instance of a repeated section the minimap marks.
  final PitchGridViewLink _rollView = PitchGridViewLink();

  /// ui-021 C (phone): the grid's tool and single | chord, shared by the
  /// tool row and the roll.
  final PhoneGridTools _phoneGrid = PhoneGridTools();

  /// ui-022 B (phone): the drum grid's tool is "erase" (else "add").
  bool _phoneDrumErase = false;
  final DesktopTimelineMemory _timelineMemory = DesktopTimelineMemory();
  final FocusNode _commandsFocus = FocusNode(debugLabel: 'editor commands');
  int _minimapRepeat = 0;
  /// Desktop edit view: the timeline's share of the room below the minimap,
  /// as the pre-ui-003 Windows editor had it (10/23 build: timeline and grid
  /// together, 0.4 by default, 0.25..0.70, double-click = 0.4). Kept while
  /// this editor is open (section / view switches), reset when it reopens.
  /// 2026-11-12 QA: the timeline and the grid share one boundary that follows
  /// the drag 1:1 in px between the window's limits ([editTimelineLimits]),
  /// turns back at once from a limit, and never folds or jumps. A larger
  /// grid comes from dragging up to the limit or the arrange/edit switch.
  /// Null = not dragged yet: every track in view ([editTimelineDefault]).
  /// ui-009 A: the rows are a fixed 26 px now.
  double? _editTimelineShare;
  /// The tool rows + grid viewport keep at least this much,
  static const double _kEditGridMinPx = 200;
  /// and at least this share of the window's height.
  static const double _kEditGridMinShare = .25;

  // QA 2026-10-30: the last hum conversion's notes, for that track and
  // section only — the piano roll shows them once if they landed off screen
  // (desktop; the phone keeps its behaviour).
  ({String track, int section, GridReveal reveal})? _humReveal;
  int _humRevealSerial = 0;

  // ui-001 stage 4: the active grid's tools / Notes tab (owned by the grid),
  // the inspector's tab (kept here so collapsing, docking or overlaying never
  // resets it), the narrow-window overlay and the last selection seen (the
  // auto tab switch compares the selected SET, not its size).
  final GridChrome _gridChrome = GridChrome();
  InspectorTab _inspectorTab = InspectorTab.track;
  bool _inspectorOverlay = false;
  Set<Object> _lastSelection = const {};
  Widget _timelineViewport(Widget Function(TimelineView view) builder) =>
      // ui-009 A: the edit view's thin track list has no timeline header, zoom
      // or scroll bar: the selected section over the whole width
      _desktop && !_editView
          ? DesktopTimeline(
            // one section in the edit view, the whole song in the arrange view
            key: ValueKey(_wholeSong ? 'timeline-song' : 'timeline-section'),
            steps: _wholeSong ? _wholeSteps : _steps,
            labelWidth: _trackLabelWidth,
            memory: _wholeSong ? _arrangeMemory : _timelineMemory,
            loopRange: _timelineLoopRange,
            toolbar: _wholeSong ? (context, zoom) => _sectionTools(zoom) : null,
            // ui-008 H: 100 % = the whole song (a bar at least 24 px), zoom
            // around the selected section, the scroll bar under the rows
            minBarWidth: _wholeSong ? 24 : null,
            focus:
                _wholeSong
                    ? (_activeSongStart, _activeSongStart + stepsForBars(_bars))
                    : null,
            contentHeight:
                _wholeSong
                    ? Arrangement.bandHeaderHeight +
                        Arrangement.lanesHeightFor(
                          _orderedMetas(_sec).length,
                          Arrangement.fixedRowHeightFor(
                            MediaQuery.textScalerOf(context),
                            64,
                          ),
                          addTrack: _songSection == null,
                        ) +
                        6
                    : null,
            builder: builder,
          )
          : builder(TimelineView(0, _steps.toDouble()));

  // ── ui-008 A: the arrange view's whole-song timeline ──────────────
  /// The arrange view draws every section in song order (the edit view's
  /// track list and phones keep one section).
  bool get _wholeSong => _arrangeView && !_guided;
  final DesktopTimelineMemory _arrangeMemory = DesktopTimelineMemory();

  int get _wholeSteps => stepsForBars(_songTotalBars);

  /// Every section instance in song order, in song steps.
  List<SongSpan> get _songSpans {
    final spans = <SongSpan>[];
    var at = 0;
    for (final (i, s) in _sections.indexed) {
      final steps = stepsForBars(s.bars);
      for (var r = 0; r < s.repeats; r++) {
        spans.add(
          SongSpan(
            section: s,
            index: i,
            repeat: r,
            start: at,
            steps: steps,
            active: i == _activeIdx,
          ),
        );
        at += steps;
      }
    }
    return spans;
  }

  /// Song step where the edited section's shown instance starts: section
  /// play, seeking and the loop range happen there.
  int get _activeSongStart {
    var at = 0;
    for (var i = 0; i < _activeIdx; i++) {
      at += stepsForBars(_sections[i].bars) * _sections[i].repeats;
    }
    return at +
        stepsForBars(_bars) *
            _minimapRepeat.clamp(0, math.max(0, _sec.repeats - 1));
  }

  /// The loop range as the timeline shows it (song steps in the arrange view).
  PlaybackRange? get _timelineLoopRange {
    if (!_rangeLoop || _songSection != null) return null;
    final r = _playRange;
    if (!_wholeSong) return r;
    final at = _activeSongStart;
    return PlaybackRange(at + r.start, at + r.end);
  }

  /// The step of the last press on the arrange view's lanes (null = on a
  /// track's name): the click that follows selects that section too.
  double? _lanePress;

  /// A click on song step [step]: its section becomes the edited one.
  void _selectSectionAt(double step) {
    final span = SongSpan.at(_songSpans, step);
    if (span == null || span.index == _activeIdx || _viewLocked) return;
    _switchSection(span.index);
  }

  /// A seek on the whole-song timeline: the section instance under [step],
  /// then the step inside it.
  void _seekSong(double step) {
    final span = SongSpan.at(_songSpans, step);
    if (span == null) return;
    _minimapSeek(span.index, span.repeat, step - span.start);
  }

  /// A loop range dragged on the whole-song ruler: the part inside the
  /// edited section's shown instance (nothing when it misses it).
  void _loopRangeFromSong(PlaybackRange r) {
    final at = _activeSongStart, steps = stepsForBars(_bars);
    final start = math.max(0, r.start - at), end = math.min(steps, r.end - at);
    if (end <= start) return;
    _changeLoop(range: PlaybackRange(start, end));
  }

  // ── persisted-ish song state ──
  late String _title = widget.song.title;
  // One controller for the title field, owned by the State (C21) — rebuilding
  // it per build reset the cursor on every keystroke.
  late final TextEditingController _titleCtl = TextEditingController(
    text: widget.song.title,
  );
  late String _keyRoot = widget.song.key;
  // unknown scale names (old builds / hand-edited saves) fall back to minor —
  // every kScales lookup below would otherwise `!`-crash (C5).
  late String _scale =
      kScales.containsKey(widget.song.scale) ? widget.song.scale : 'minor';
  late int _bpm = widget.song.bpm;
  late double _swing = widget.song.swing;
  late final Map<String, double> _vol = Map.of(widget.song.vol);
  // mixer-001: track id -> pan p in [-1, 1]; missing = centre.
  late final Map<String, double> _pan = Map.of(widget.song.pan);
  late final Map<String, bool> _mutes = Map.of(widget.song.mutes);
  late final Map<String, bool> _generationLocks = Map.of(
    widget.song.generationLocks,
  );

  // ── sections (each an independent loop × repeats) ──
  // Linked sections (AR-001) share content again after loading.
  late final List<Section> _sections = relinkSections(
    widget.song.sections.map((s) => s.deepCopy()).toList(),
  );
  int _activeIdx = 0;
  // a section played instead of the song while previewing in the guided
  // flow (none since the backing step was removed, 2026-11-02)
  Section? _guidedPreviewSection;

  // ── editor runtime ──
  late String _activeId =
      widget.guidedStart || widget.humStart ? 'melody' : 'drums';
  late bool _guided = widget.guidedStart || widget.humStart;

  // ── ui-006 B: "start with a hum" (desktop) ──
  /// The three-step screen is up. Nothing is saved while it is.
  // (ui-024 E: on a phone too)
  late bool _humStart = widget.humStart;
  final _humStartKey = GlobalKey<HumStartScreenState>();

  /// The take clicks on every beat ("sing along with the metronome"),
  /// whatever the metronome setting.
  bool _humTakeClick = false;

  // ── ui-028 (WO-11, desktop): a hum take through speakers is shown, not
  // heard. Where the program cannot tell, "listening on headphones"
  // (LoopPrefs.vocalBackingOn, the vocal screen's value) says which. ──
  /// The beats of a hum take that is not heard (null otherwise).
  final BeatSignal _humBeat = BeatSignal();

  bool _humAsking = false;

  /// The rule holds on a PC's screens: "start with a hum" and the editor's
  /// hum window. (A PC cannot tell whether headphones are on: the saved
  /// value alone decides.) The phone's guided panel is as it was: always
  /// heard.
  bool get _humListenRule => _pc && (!_guided || _humStart);

  /// ui-024 E: "start with a hum" on a phone or a tablet (ui-029 H: a
  /// tablet shows the desktop screen). The device knows whether a headset
  /// is on (the vocal screen's watch, ui-023 B).
  bool get _phoneHumStart => !_pc && _humStart;

  /// ui-030 A: the phone's hum window inside the editor is open. The same
  /// rule as "start with a hum": the phone says whether a headset is on.
  bool _phoneHumWindow = false;

  /// The phone's hum takes (the start screen, the editor's window).
  bool get _phoneHum => _phoneHumStart || _phoneHumWindow;

  /// ui-030 A: whether the take in the phone's hum window is heard (the
  /// window's line and border follow it).
  final ValueNotifier<bool> _phoneHumHeard = ValueNotifier<bool>(true);

  /// A hum take's clock is running: 'window' (the editor's hum window,
  /// which plays the section) or 'start' ("start with a hum": clicks only).
  String? _humTakeOf;
  int _humCountBeat = 0;

  /// The take's click and backing are heard.
  bool get _humHeard =>
      _phoneHum ? _vocalEarphones : !_humListenRule || LoopPrefs.instance.vocalBackingOn.value;

  /// The take's beat goes to the screen instead of the speakers.
  bool get _humShown => _humTakeOf != null && !_humHeard;

  /// A count-in beat of a hum take.
  void _humCountClick(bool accent) {
    if (!mounted) return;
    if (_humHeard) {
      _audio.click(accent);
      return;
    }
    _humCountBeat = accent ? 1 : _humCountBeat + 1;
    _humBeat.tick(beat: _humCountBeat, accent: accent, countIn: true);
  }

  /// Before a hum take (desktop): how the singer listens, asked once (the
  /// vocal screen's question and answer). false: closed without an answer,
  /// no take.
  Future<bool> _askHumListening() async {
    if (_phoneHum) {
      // (the route as it is now; the question only where the device cannot
      // be asked)
      await _refreshVocalRoute();
      if (!mounted) return false;
      if (!_vocalRouteUnknown || LoopPrefs.instance.vocalBackingAsked.value) return true;
    } else if (!_humListenRule || LoopPrefs.instance.vocalBackingAsked.value) {
      return true;
    }
    if (_humAsking) return false;
    _humAsking = true;
    try {
      final answer = await askListenMode(context, phone: !_desktop);
      return answer != null && mounted;
    } finally {
      _humAsking = false;
    }
  }

  /// No beat on the screen any more. (A take's end may be told while the
  /// tree is being taken down: no rebuild then.)
  void _clearHumBeat() {
    if (!mounted || _humBeat.value == null) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _humTakeOf == null) _humBeat.clear();
      });
    } else {
      _humBeat.clear();
    }
  }

  static const _humQuietSection = 'hum_take';

  /// The hum window's take: the section plays along (headphones), or
  /// nothing sounds and the beat is shown (speakers).
  void _startHumWindowBacking() {
    _humTakeOf = 'window';
    if (!_humHeard) {
      _guidedPreviewSection = Section(id: _humQuietSection, name: '');
    }
    _startHumBacking();
  }

  void _stopHumWindowBacking() {
    _humTakeOf = null;
    if (_guidedPreviewSection?.id == _humQuietSection) {
      _guidedPreviewSection = null;
    }
    _clearHumBeat();
    _stopHumBacking();
  }

  /// "Listening on headphones" changed (a switch on any screen). A hum
  /// window's take that is running follows from the next beat.
  void _onListenMode() {
    if (!mounted) return;
    if (_humTakeOf == 'window') {
      if (_humHeard) {
        if (_guidedPreviewSection?.id == _humQuietSection) {
          _guidedPreviewSection = null;
        }
      } else {
        _guidedPreviewSection = Section(id: _humQuietSection, name: '');
        _silenceTracks(); // what is ringing stops now
      }
    }
    if (_humHeard) _clearHumBeat();
    setState(() {});
  }

  /// "Melody added · Undo" under the top bar, for a few seconds.
  bool _humApplied = false;
  Timer? _humAppliedTimer;
  bool _playingFlag = false;
  bool get _playing => _playingFlag;
  set _playing(bool v) {
    if (_playingFlag == v) return;
    _playingFlag = v;
    SynthEngine().setTransportPlaying(v); // iOS: playback buffer (2026-11-02)
  }
  // raw (uncorrected) pitch preview: no longer offered (guided compare
  // plays the hummed take instead, 2026-11-02)
  final bool _previewRawMelody = false;
  final Set<String> _solos = {};
  bool _bypassSolo = false;
  bool _rangeLoop = false;
  final Map<String, PlaybackRange> _loopRanges = {};
  int _vocalRevision = 0;
  int _vocalRequest = 0;
  // Bumped by every Play-song start and by _stopAll, so a Play-song whose
  // vocal bounce is still pending can tell it was cancelled / superseded.
  int _songPlayRequest = 0;

  PlaybackRange get _selectedRange {
    final total = stepsForBars(_bars);
    final raw = _loopRanges[_sec.id] ?? PlaybackRange(0, total);
    final start = raw.start.clamp(0, total - 16) ~/ 16 * 16;
    final end = ((raw.end / 16).ceil() * 16).clamp(start + 16, total);
    return PlaybackRange(start, end);
  }

  PlaybackRange get _playRange =>
      _rangeLoop && _songSection == null && !_recording
          ? _selectedRange
          : PlaybackRange(0, _steps);
  bool _audible(String id) =>
      trackIsAudible(id, _mutes, _solos, bypassSolo: _bypassSolo);

  void _silenceTracks() {
    for (final t in _metasFor(_songSection ?? _sec)) {
      if (t.kind == TrackKind.vocal) continue;
      for (final ch in _channelsOf(t)) {
        _audio.stopChannel(ch);
      }
    }
  }

  /// gt-003: stop (and epoch-reset) only the articulation channels of the
  /// playing tracks — every loop wrap does this.
  void _silenceArticulationChannels() {
    for (final t in _metasFor(_songSection ?? _sec)) {
      if (t.kind == TrackKind.vocal) continue;
      for (final ch in _artPlan.channelsOf(t.id)) {
        _audio.stopChannel(ch);
      }
    }
  }

  // ── gt-003 articulations ───────────────────────────────────────────
  /// The song's articulation routing (review ③): recomputed by
  /// [_syncChannelRoles] before playback/audition/export use it, so live,
  /// audition and every export read the same plan.
  ArticulationPlan _artPlan = ArticulationPlan.empty;

  /// Every track's program (base tracks default when unset).
  Map<String, int> get _programMap => {
    for (final t in kPitchedTracks) t.id: _instruments[t.id] ?? t.defaultProgram,
    ..._instruments,
  };

  ArticulationPlan _planFor(List<Section> sections) =>
      ArticulationPlan.build(sections: sections, instruments: _programMap);

  /// A track's own channel plus the articulation channels it owns.
  List<int> _channelsOf(TrackMeta t) => [
    t.channel,
    ..._artPlan.channelsOf(t.id),
  ];

  /// Recompute the plan and give every pooled channel its role (an added
  /// track, an articulation voice, or free). A channel whose role changed is
  /// released (kit/program/pan caches cleared, voices cut) and set up again
  /// for its new owner — drum kit, program, and the owner's pan (CC10).
  void _syncChannelRoles() {
    final plan = _artPlan = _planFor(_sections);
    final roles = <int, String>{};
    final owner = <int, String>{};
    final seen = <String>{};
    for (final sec in _sections) {
      for (final m in _metasFor(sec)) {
        if (m.kind == TrackKind.vocal ||
            !kExtraPitchChannels.contains(m.channel) ||
            !seen.add(m.id)) {
          continue;
        }
        roles[m.channel] =
            '${m.kind == TrackKind.drums ? 'drums' : 'pitched'}:${m.id}';
        owner[m.channel] = m.id;
      }
    }
    for (final r in plan.routes) {
      roles[r.channel] = 'art:${r.trackId}:${r.role.name}';
      owner[r.channel] = r.trackId;
    }
    for (final ch in kExtraPitchChannels) {
      final role = roles[ch] ?? 'free';
      if (!_audio.assignChannelRole(ch, role)) continue;
      final id = owner[ch];
      if (id == null) continue;
      if (role.startsWith('drums:')) {
        _audio.setDrumKitOn(ch, _instruments[id] ?? kDefaultDrumKit);
      } else if (role.startsWith('pitched:')) {
        _audio.setProgram(
          ch,
          _instruments[id] ?? trackById(_typeOf(id)).defaultProgram,
        );
      }
      _audio.setPan(ch, clampPan(_pan[id]));
    }
  }

  /// gt-003: the channel the song would give [role] on the active track if
  /// its notes were [tentative] (apply-time refusal check).
  int? _articulationChannelFor(ArtRole role, List<PitchNote> tentative) {
    final notes = _activeTrack.pitchNotes;
    final saved = List.of(notes);
    try {
      notes
        ..clear()
        ..addAll(tentative);
      return _planFor(_sections).channelFor(_activeId, role);
    } finally {
      notes
        ..clear()
        ..addAll(saved);
    }
  }

  /// One pitched note of track [tk] through the shared realize step
  /// (gt-003). [durSec] is the gate a normal note would get from its start;
  /// [elapsedSteps] (chase / late start) is how much of the note already
  /// passed: the articulation gate counts from the ORIGINAL start, so a
  /// palm/staccato note whose gate already ended stays silent and a running
  /// one plays only its remaining gate. Notes without an articulation take
  /// the pre-G3 call exactly.
  void _playNote(
    TrackMeta tk,
    PitchNote n,
    int midi, {
    required int prog,
    required double vol,
    int? velocity,
    required double durSec,
    double elapsedSteps = 0,
  }) {
    final sps = 60 / _bpm / kStepsPerBeat;
    if (n.articulation == null) {
      _audio.playPitch(
        tk.channel,
        midi,
        program: prog,
        vol: vol,
        velocity: velocity,
        durSec: durSec - elapsedSteps * sps,
      );
      return;
    }
    final ev = realizeArticulation(
      n,
      _artPlan.contextFor(tk.id, _bpm),
      velocity: velocity,
      gateSteps: durSec / sps,
      soundingMidi: midi,
    );
    final gate = (ev.gateSteps - elapsedSteps) * sps;
    if (gate <= 0) return;
    if (ev.channel == null) {
      _audio.playPitch(
        tk.channel,
        ev.key,
        program: prog,
        vol: vol,
        velocity: ev.velocity,
        durSec: gate,
      );
      return;
    }
    _audio.playArticulation(
      channel: ev.channel!,
      program: ev.program!,
      key: ev.key,
      trackChannel: tk.channel,
      soundingMidi: midi,
      trackProgram: prog,
      vol: vol,
      velocity: ev.velocity,
      durSec: gate,
    );
  }

  void _changeLoop({PlaybackRange? range, bool? enabled}) {
    if (_songSection != null || _recording || _countDown > 0) return;
    setState(() {
      if (range != null) _loopRanges[_sec.id] = range.bounded(_steps);
      _rangeLoop = enabled ?? true;
    });
    _restartPhrase();
  }

  void _restartPhrase() {
    if (_songSection != null || _recording || _countDown > 0) return;
    _silenceTracks();
    _stopVocal();
    _freshThisLoop.clear();
    _playStep.value = _playRange.start.toDouble();
    if (_playing) {
      _startClock();
      _startVocalIfAny();
    }
  }

  void _toggleSolo(String id) {
    setState(() {
      if (!_solos.add(id)) _solos.remove(id);
      _bypassSolo = false;
    });
    _refreshAudition();
  }

  void _compareSolo() {
    setState(() => _bypassSolo = !_bypassSolo);
    _refreshAudition(restartPhrase: true);
  }

  void _clearSolo() {
    setState(() {
      _solos.clear();
      _bypassSolo = false;
    });
    _refreshAudition();
  }

  // Pending fractional attacks re-check audibility. Silence sustained notes
  // immediately without interrupting the other tracks or changing saved mutes.
  void _invalidateVocalMix() {
    _vocalRevision++;
    _vocalMix.clear();
  }

  void _refreshAudition({bool restartPhrase = false}) {
    for (final t in _metasFor(_songSection ?? _sec)) {
      if (!_audible(t.id) && t.kind != TrackKind.vocal) {
        for (final ch in _channelsOf(t)) {
          _audio.stopChannel(ch);
        }
      }
    }
    _invalidateVocalMix();
    if (restartPhrase) {
      _restartPhrase();
      return;
    }
    _stopVocal();
    if (!_playing) return;
    if (_songSection == null) {
      _startVocalIfAny();
    } else {
      _refreshSongVocals();
    }
  }

  bool _recording = false;
  bool _metro = LoopPrefs.instance.metro.value; // shared with Settings sheet
  bool _countIn = true; // count-in on by default
  // Octave shift, tracked PER REGISTER (melody group + bass) — mirrors the
  // per-register windows below. A single global octave made changing one track's
  // octave move every other pitched track; scoping it per register fixes that.
  // melody + melody-fill share the melody register (same ladder/window/octave).
  int _melodyOctave = 0;
  int _bassOctave = 0;
  int get _octave => _isBass ? _bassOctave : _melodyOctave; // active-track view
  void _setOctave(int v) => setState(() {
    final c = v.clamp(-2, 2);
    if (_isBass) {
      _bassOctave = c;
    } else {
      _melodyOctave = c;
    }
  });
  // Pitched pads (melody / fill / bass): an 8-pad window that slides across a
  // wider in-key ladder via a horizontal swipe. The offset (in scale degrees)
  // is tracked per register — melody group and bass have separate ladders.
  int _melodyWindow = 7; // ~oct4 (one octave up from the melody ladder base)
  int _bassWindow = 7; // ~oct2 (one octave up from the bass ladder base)
  // input mode per track id ('pads' | 'grid') — defaults to 'pads' when unset
  final Map<String, String> _inputModes = {};
  // chord mode per track id: a pad tap places a key-based diatonic triad, not a
  // single note. Available on the melody group (melody + melody-fill).
  final Map<String, bool> _chordMode = {};
  bool get _chordOn => _chordMode[_activeId] ?? false;
  // power-chord mode per track id: a pad tap places a root + 5th + octave power
  // chord (no third). Mutually exclusive with chord mode — enabling one clears
  // the other. Also melody-group pads only.
  final Map<String, bool> _powerMode = {};
  bool get _powerOn => _powerMode[_activeId] ?? false;
  // per-track GM instrument (program number) — drives live sound + MIDI export
  late final Map<String, int> _instruments = Map.of(widget.song.instruments);
  int _countDown = 0; // count-in overlay (0 = none)

  /// ui-010 B.1: on desktop a drum track is one screen (pads · the editing
  /// grid · pads), with no Pads | Grid switch. The sample pad (Beat Fill)
  /// keeps its own screens until its turn.
  bool get _drumDesk =>
      _desktop &&
      _meta.kind == TrackKind.drums &&
      trackNameKind(_meta) == TrackNameKind.drums;

  /// ui-010 C: the sample pad has the same one screen (its pads have a
  /// "sound" button, and there is no beatbox).
  bool get _padDesk => _desktop && _padTrack;

  /// The active track is a sample pad. (ui-022 part 2, D: the phone has its
  /// pads' "sound" buttons, "+ pad" and no hum too.)
  bool get _padTrack =>
      _meta.kind == TrackKind.drums && trackNameKind(_meta) == TrackNameKind.samplePad;
  bool get _beatDesk => _drumDesk || _padDesk;
  bool get _hasInputToggle => _meta.kind != TrackKind.vocal && !_beatDesk;
  // ui-009 C: on desktop every pitched track opens on the side the user
  // chose last (LoopPrefs.editSurface). A track keeps a side of its own only
  // while the program opened its grid by itself (after humming, "see the
  // velocity"); the toggle drops that and the track follows the saved side.
  // Drums keep their own side. (ui-021 A: the phone's melody / bass tracks
  // follow the saved side too; before, each kept its own, for one visit.)
  bool get _sharedSurface => _isPitched;
  String get _inputMode {
    if (_beatDesk) return 'grid'; // the grid is always there (ui-010 B.1)
    final own = _inputModes[_activeId];
    if (_sharedSurface) {
      return own == 'grid' ? 'grid' : LoopPrefs.instance.editSurface.value;
    }
    return own ?? 'pads';
  }

  void _setInputMode(String v) {
    if (_sharedSurface) {
      setState(() => _inputModes.remove(_activeId));
      unawaited(LoopPrefs.instance.setEditSurface(v));
      return;
    }
    setState(() => _inputModes[_activeId] = v);
  }

  // Active-track kind helpers.
  bool get _isBass => _meta.kind == TrackKind.bass;
  bool get _isPitched =>
      _meta.kind == TrackKind.pitched || _meta.kind == TrackKind.bass;

  // glow: currently-sounding pitched notes (drums use press-only feedback)
  /// Pads currently lit by playback. A ValueNotifier, not State: it changes
  /// on nearly every 16th step and only NotePads reads it, so a setState here
  /// rebuilt the whole editor several times a second (audit C22).
  final ValueNotifier<Set<int>> _litMidis = ValueNotifier(const {});

  // notes recorded during the current loop pass — the clock skips replaying them
  // until the loop wraps, so a freshly-tapped note isn't heard twice (live tap +
  // scheduled playback) in the same pass.
  final Set<String> _freshThisLoop = {};

  // playhead (driven every frame — kept off setState to avoid full rebuilds)
  final ValueNotifier<double> _playStep = ValueNotifier(0);

  // whole-song preview (non-null while "Play song" is active)
  Section? _songSection;
  int? _songSteps;

  // recorded-vocal playback state
  bool _vocalPlaying = false;
  // True while the live vocal is a loop-length file looping natively in the
  // player (a padded section mix, or an aligned single take) — the wrap-time
  // re-sync in _onTick is then skipped (it would only add a glitch).
  bool _vocalLoopNative = false;
  // Play song: section-instance start step -> that section's vocalPath (or null).
  // The current section's vocal switches in as the playhead crosses each boundary.
  Map<int, String?>? _songVocalSched;
  // Per-section bounced vocal mix: all vocal-kind lanes' clips → one loop-length
  // WAV basename, so multiple takes / Audio lanes / trims play live. Key = section
  // id; '' = "computed, just use the raw single take". Cleared on record/edit.
  final Map<String, String> _vocalMix = {};
  // True while the live vocal is a bounced section MIX (lane levels baked in,
  // played at unity) rather than a raw single take (played at vol['vocal']).
  bool _vocalIsMix = false;
  // A vocal-lane level changed while a mix was playing: rebounce + restart it
  // at the next loop start so the change is heard in sync (C8).
  bool _vocalRestartAtWrap = false;

  // ── song-level continuous vocal take (recorded over the WHOLE song) ──
  // Local mirror of widget.song.songVocal*; written back in _snapshot. Plays
  // from step 0 during Play Song, replacing the per-section vocal schedule.
  late String? _songVocalPath = widget.song.songVocalPath;
  late List<double>? _songVocalPeaks = widget.song.songVocalPeaks;
  late int? _songVocalBpm = widget.song.songVocalBpm;
  late int? _songVocalBars = widget.song.songVocalBars;

  // Per-note chance / velocity variation: the song's seed (null = derived
  // from the id) and the live loop pass the rolls are keyed by.
  late int? _variationSeed = widget.song.variationSeed;
  int get _seed => _variationSeed ?? fnv1a32(widget.song.id);

  // groove-001: the song's own templates, track assignments and Amount.
  late final List<GrooveTemplate> _grooves = List.of(widget.song.grooves);
  late final Map<String, GrooveAssign> _trackGrooves = Map.of(
    widget.song.trackGrooves,
  );
  late double _grooveAmount = widget.song.grooveAmount;
  GrooveContext get _grooveCtx => GrooveContext(
    grooves: List.of(_grooves),
    trackGrooves: Map.of(_trackGrooves),
    amount: _grooveAmount,
    swing: _swing,
  );

  /// Play Song: lanes whose flattened notes already carry groove/Swing.
  Set<String> _songSelfTimed = const {};

  /// Beats (sixteenth steps, velocity) of the last hum/beatbox take, kept in
  /// memory only for "make a groove from the last take".
  List<({double steps, int velocity})>? _lastTakeOnsets;
  int _loopPass = 0;
  bool _skipPassBump = false;
  bool _songVocalActive =
      false; // the live vocal currently IS the song-level take

  // undo / redo — snapshots of the editable song state
  final List<_EditSnapshot> _undo = [];
  final List<_EditSnapshot> _redo = [];
  int _lastUndoMs = 0;

  // transport clock
  Ticker? _ticker;
  double _startStep = 0;
  int _nextAbs = 0;
  final Set<Timer> _playbackTimers = {};

  void _cancelPlaybackTimers() {
    for (final timer in _playbackTimers) {
      timer.cancel();
    }
    _playbackTimers.clear();
  }

  void _playAfter(double seconds, void Function() hit) {
    if (seconds <= 0) {
      hit();
      return;
    }
    late Timer timer;
    timer = Timer(Duration(microseconds: (seconds * 1000000).round()), () {
      _playbackTimers.remove(timer);
      if (mounted && (_playing || _songSection != null)) hit();
    });
    _playbackTimers.add(timer);
  }

  Section get _sec => _sections[_activeIdx];
  Map<String, TrackData> get _tracks => _sec.tracks;

  /// [tracks][id], falling back to the drums lane when [id] is dangling (e.g.
  /// an added track that an undo removed, or a section without it) — never a
  /// `!` crash (C2).
  TrackData _trackIn(Map<String, TrackData> tracks, String id) =>
      tracks[id] ?? tracks['drums'] ?? tracks.values.firstOrNull ?? TrackData();
  TrackData get _activeTrack => _trackIn(_tracks, _activeId);

  /// Keep selection on a surviving lane after restoring or switching sections.
  void _ensureActiveIdValid() {
    final lanes = _orderedMetas(_sec);
    if (lanes.any((m) => m.id == _activeId)) return;
    _activeId = lanes.any((m) => m.id == 'drums')
        ? 'drums'
        : (lanes.firstOrNull?.id ?? '');
  }

  /// The Beat-Fill launchpad's 6 pad sounds for the rendered section (preview
  /// section when previewing the song, else the editing section).
  List<String> get _fillKinds => (_songSection ?? _sec).fillKinds;
  int get _bars => _sec.bars;
  int get _steps => _songSteps ?? stepsForBars(_bars);

  // Total bars across the whole arrangement (every section instance) — the
  // song-level vocal is recorded as one continuous "loop" this long.
  int get _songTotalBars {
    var b = 0;
    for (final sec in _sections) {
      b += sec.bars * sec.repeats;
    }
    return b;
  }

  // The full track-meta list (base 6 + added instances) for a section, and for
  // the active editing section. _meta resolves the active track from it so added
  // instances get their own channel/label/instrument like the base tracks.
  List<TrackMeta> _metasFor(Section s) => [
    for (final m in s.trackMetas)
      m.copyWith(
        label: s.tracks[m.id]?.label,
        drumKinds: s.tracks[m.id]?.drumKinds,
        // ui-010 A: one icon per track kind (drums, sample pad and the
        // instrument recording had another kind's), the instrument
        // recording in violet. The phone too since ui-020 (decision 25,
        // 2026-12-02).
        icon: trackKindIcon(trackNameKind(m)),
        color: trackKindColor(trackNameKind(m)),
      ),
  ];
  List<TrackMeta> get _editMetas => _metasFor(_sec);
  TrackMeta get _meta => _editMetas.firstWhere(
    (t) => t.id == _activeId,
    orElse: () => _editMetas.firstOrNull ?? kTracks.first,
  );

  /// Base track type of the active track — an added instance's type, or the id
  /// itself for a base track. Used for type-keyed lookups (instrument list etc.).
  String get _activeType {
    for (final e in _sec.extras) {
      if (e.id == _activeId) return e.type;
    }
    // (ui-006 D: with no tracks there is no active id; lookups by type read
    // a melody track then, as [_meta] does)
    return _activeId.isEmpty ? kTracks.first.id : _activeId;
  }

  // Each track — including every drum track (base drums, beat-fill, and added
  // instances) — owns its own instrument/kit, keyed by its own id.
  String get _instrumentTargetId => _activeId;

  // The vocal-kind track currently being edited — the base 'vocal' lane or an
  // added "Audio" lane. Vocal record/edit/autotune handlers operate on THIS id
  // (they're only reachable while a vocal-kind surface is active); falls back to
  // 'vocal' otherwise.
  String get _vocalId => _meta.kind == TrackKind.vocal ? _activeId : 'vocal';

  /// Track metas in the section's display order (drag-reordered). Ids not listed
  /// in [Section.order] fall back to natural order at the end.
  List<TrackMeta> _orderedMetas(Section s) {
    final byId = {for (final m in _metasFor(s)) m.id: m};
    final out = <TrackMeta>[];
    for (final id in s.order) {
      final m = byId.remove(id);
      if (m != null) out.add(m);
    }
    out.addAll(byId.values);
    return out;
  }

  /// Apply a drag-reorder of the arrangement rows. Display-only; written to every
  /// section so the order stays consistent across the song.
  void _reorderTracks(int oldIndex, int newIndex) {
    final ids = _orderedMetas(_sec).map((m) => m.id).toList();
    if (oldIndex < 0 || oldIndex >= ids.length) return;
    final id = ids.removeAt(oldIndex);
    ids.insert(newIndex.clamp(0, ids.length), id);
    setState(() {
      _dirty = true;
      for (final s in _sections) {
        s.order
          ..clear()
          ..addAll(ids);
      }
    });
  }

  List<Rung> get _ladder => buildLadder(_keyRoot, _scale, 4 + _melodyOctave, 8);

  // Wide in-key ladders (~3 octaves) the pad window slides across — melody
  // group sits mid-register, bass low.
  // Visible pad count adapts to width: narrow phones keep 8, wide phones/tablets
  // fan out to up to 12 so each pad stays a comfortable size (PadScale band).
  // Clamped to the ladder length as a safety bound.
  int get _padCount {
    final w =
        (MediaQuery.maybeOf(context)?.size.width ?? 0) -
        32; // surface h-padding
    return math.min(padCountForWidth(w), _activeFullLadder.length);
  }

  /// Active pitched track's program + whether it's a guitar (drives guitar
  /// chord voicing, strum and the lower guitar register).
  int get _activeProgram => _instruments[_activeId] ?? _meta.defaultProgram;
  bool get _activeIsGuitar => isGuitarProgram(_activeProgram);

  // Guitars sit an octave lower than the generic melody register so the pads
  // land in a real guitar's playing range (≈E2–E6).
  List<Rung> get _melodyFullLadder => buildLadder(
    _keyRoot,
    _scale,
    (_activeIsGuitar ? 2 : 3) + _melodyOctave,
    22,
  );
  List<Rung> get _bassFullLadder =>
      buildLadder(_keyRoot, _scale, 1 + _bassOctave, 22);
  List<Rung> get _activeFullLadder =>
      _isBass ? _bassFullLadder : _melodyFullLadder;
  int get _windowOffset => _isBass ? _bassWindow : _melodyWindow;
  int get _maxWindow =>
      (_activeFullLadder.length - _padCount).clamp(0, _activeFullLadder.length);

  /// The 8 pads currently shown for the active pitched track.
  List<Rung> get _padWindow {
    final full = _activeFullLadder;
    final off = _windowOffset.clamp(0, _maxWindow);
    return full.sublist(off, off + _padCount);
  }

  // Called when a pad swipe begins: release the note that started the gesture so
  // it doesn't drone or get recorded. The strip's glide/snap is owned by NotePads.
  void _padSlideStart(Rung n) {
    final ch = _meta.channel;
    for (final m in _chordMidis(n.midi)) {
      _audio.noteOffLive(ch, m);
    }
    _pending.remove(n.midi);
  }

  List<Rung> get _bassLadder {
    final full = buildLadder(_keyRoot, _scale, 2, 8);
    return const [0, 3, 4, 5, 7].map((i) => full[i]).toList();
  }

  /// Keep every existing pitch reachable in the grid, including notes moved
  /// outside the pad window or scale. The grid scrolls its own pitch rows.
  // Fixed chromatic rows: recording/pasting a new pitch never remaps a cell.
  List<Rung> get _gridLadder => _gridPitchRows;
  static final List<Rung> _gridPitchRows = [
    for (var midi = 0; midi <= 127; midi++)
      Rung(
        midi: midi,
        name: '${kNoteNames[midi % 12]}${midi ~/ 12 - 1}',
        degree: midi % 12,
        freq: midiToFreq(midi),
        index: midi,
      ),
  ];

  /// Move the pitched pad/grid window (shared by pads + grid). Clamped.
  void _setWindowOffset(int o) {
    final c = o.clamp(0, _maxWindow);
    setState(() {
      if (_isBass) {
        _bassWindow = c;
      } else {
        _melodyWindow = c;
      }
    });
  }

  Map<String, PitchRange> get _ranges {
    final mfull = _melodyFullLadder, bfull = _bassFullLadder;
    // ranges span the whole slide ladders so the arrangement preview shows notes
    // placed anywhere in the window.
    final mel = PitchRange(mfull.first.midi - 2, mfull.last.midi + 2);
    final bass = PitchRange(bfull.first.midi - 2, bfull.last.midi + 2);
    final r = {
      'melody': mel,
      'melodyDec': mel, // melody-fill shares the melody register
      'bass': bass,
    };
    // added pitched instances reuse their base type's range for the lane preview.
    for (final e in _sec.extras) {
      r[e.id] = e.type == 'bass' ? bass : mel;
    }
    return r;
  }

  /// Fetch the catalog sounds this song needs. Small ones silently; large
  /// ones only after the user agrees, since the GM fallback keeps playing
  /// either way (audit C19b).
  void _prefetchInstruments() {
    final cat = SoundfontCatalog.instance;
    final big = <int>{};
    for (final p in _instruments.values.toSet()) {
      if (!isDynamicSlot(p) || cat.isDownloaded(p)) continue;
      if (cat.mayAutoDownload(p)) {
        cat.ensureDownloaded(p); // fire-and-forget
      } else {
        big.add(p);
      }
    }
    if (big.isEmpty) return;
    // Ask once, after the first frame so a snack bar has a Scaffold.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final l = L10n.of(context);
      final label =
          big.length == 1
              ? (cat.bySlot(big.first)?.label ?? '')
              : '${big.length}';
      final size = big.length == 1 ? cat.sizeLabel(big.first) : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(
            size == null
                ? l.ltEditorSoundDownloadAsk(label)
                : l.ltEditorSoundDownloadAskSized(label, size),
          ),
          action: SnackBarAction(
            label: l.ltEditorSoundDownloadNow,
            onPressed: () {
              for (final p in big) {
                SoundfontCatalog.instance.ensureDownloaded(p);
              }
            },
          ),
        ),
      );
    });
  }

  // ── auto-save 상태 ────────────────────────────────────────────────
  // 12초마다 silent autosave (LoopStore.upsert 가 idempotent — dirty 추적 정밀도
  // 가 낮은 데이터플로우 회피용 always-save 패턴).
  // _savedAt: 가장 최근 저장 시각 (UI 표시용).
  // _dirty: 명시적 Save / autosave 이후 추가 입력 여부 — 모든 편집은 _pushUndo
  // 를 지나므로 거기서 true, 저장 시 false (C24).
  Timer? _autosaveTimer;
  // Storage audit 2026-10-30: every edit bumps [_editRev]; a save clears the
  // dirty flag only if nothing changed since its snapshot, so an older save
  // finishing late can't mark newer edits as saved.
  bool _dirtyFlag = false;
  int _editRev = 0;
  bool get _dirty => _dirtyFlag;
  set _dirty(bool v) {
    if (v) _editRev++;
    _dirtyFlag = v;
  }

  /// Clear the dirty flag after a save that snapshotted at [rev].
  void _markSavedAt(int rev) {
    if (_editRev == rev) _dirtyFlag = false;
  }
  DateTime? _savedAt;
  // ui-013 A: the top bar tells a Ctrl+S save ("Saved") from the 12 s /
  // on-leave one ("Auto-saved"), and shows a failed attempt in red until a
  // save lands.
  bool _savedByHand = false;
  bool _saveFailed = false;

  /// A save landed at [rev]: the time for the top bar, and how it was made.
  void _markSaved(int rev, {bool byHand = false}) {
    _markSavedAt(rev);
    _savedAt = DateTime.now();
    _savedByHand = byHand;
    _saveFailed = false;
  }
  bool _guidedSaveTracked = false;
  bool _guidedExitTracked = false;
  late String _guidedEntrySource = widget.guidedEntrySource;

  bool get _hasSongContent =>
      _songVocalPath != null ||
      _sections.any(
        (section) => section.tracks.values.any(
          (track) =>
              track.pitchNotes.isNotEmpty ||
              track.drumNotes.isNotEmpty ||
              track.effectiveClips.isNotEmpty,
        ),
      );

  void _trackGuidedStart(String source) {
    _guidedEntrySource = source;
    _guidedExitTracked = false;
    _guidedSaveTracked = false;
    ProductAnalytics.instance.track(
      ProductEvent.guidedStarted,
      properties: {'feature': 'guided_creation', 'entry_source': source},
    );
  }

  // Only a successful durable save of actual music completes the funnel.
  // Include automatic/back saves so a user who never taps Save is not lost.
  void _trackGuidedSave(String method) {
    if (!_guided || _guidedSaveTracked || !_hasSongContent) return;
    _guidedSaveTracked = true;
    ProductAnalytics.instance.track(
      ProductEvent.guidedSongSaved,
      properties: {
        'feature': 'guided_creation',
        'entry_source': _guidedEntrySource,
        'save_method': method,
      },
    );
  }

  void _trackGuidedExit(String reason) {
    if (!_guided || _guidedExitTracked) return;
    _guidedExitTracked = true;
    ProductAnalytics.instance.track(
      ProductEvent.guidedExited,
      properties: {
        'feature': 'guided_creation',
        'entry_source': _guidedEntrySource,
        'stage':
            _guidedSaveTracked
                ? 'saved'
                : _hasSongContent
                ? 'music'
                : 'empty',
        'exit_reason': reason,
      },
    );
  }


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    InputKind.instance.start();
    // (ui-029 E: a keyboard seen for the first time: the key names appear)
    InputKind.instance.keysSeen.addListener(_layoutPrefsChanged);
    _wideNow = LayoutMode.wideNow(context);
    LoopPrefs.instance.gridFocus.addListener(_layoutPrefsChanged);
    LoopPrefs.instance.timelineCollapsed.addListener(_layoutPrefsChanged);
    LoopPrefs.instance.desktopView.addListener(_layoutPrefsChanged);
    LoopPrefs.instance.inspectorOpen.addListener(_layoutPrefsChanged);
    LoopPrefs.instance.gridInKeyOnly.addListener(_layoutPrefsChanged);
    LoopPrefs.instance.phoneGridRow.addListener(_layoutPrefsChanged);
    _phoneGrid.addListener(_layoutPrefsChanged);
    LoopPrefs.instance.editTracksFolded.addListener(_layoutPrefsChanged);
    _gridChrome.addListener(_gridChromeChanged);
    MySoundLibrary.instance.addListener(_padLibraryChanged);
    LoopPrefs.instance.vocalBackingOn.addListener(_onListenMode);
    _syncPadSounds();
    _ensureActiveIdValid();
    // ui-020 D: the view this song was last in, or its first view
    // (ui-024 F: a song just made of a MIDI file opens in the arrange view)
    _phoneViewNow =
        _phoneViewOf[widget.song.id] ??
        (widget.midiOpenedNote != null
            ? 'arrange'
            : _sec.trackMetas.length <= 1 || !_hasSongContent
            ? 'edit'
            : 'arrange');
    // ui-006 D: a song without tracks opens in the arrange view (and stays
    // there when its first track is made)
    if (_desktop && (_noTracks || widget.midiOpenedNote != null) && !widget.guidedStart) {
      LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewArrange;
    }
    if (_midiNote != null) {
      _midiNoteTimer = Timer(const Duration(seconds: 5), _dismissMidiNote);
    }
    if (widget.guidedStart || widget.humStart) {
      _trackGuidedStart(widget.guidedEntrySource);
    }
    // apply this song's chosen instruments (per pitched channel), then warm the synth
    _audio.setPrograms({
      for (final t in kPitchedTracks)
        t.channel: _instruments[t.id] ?? t.defaultProgram,
    });
    _applyDrumKits();
    _applyPans();
    _audio.prewarm();
    // Pre-download the runtime-catalog instruments this song uses so live
    // playback + export resolve the real SF2 (else they fall back to GM until
    // fetched). Small fonts go in the background; a large one (200-400MB) asks
    // first rather than spending the user's data plan silently (audit C19b).
    _prefetchInstruments();
    // pre-load the section's vocal so the first ▶ starts it without the
    // source-load latency
    final vp = _tracks['vocal']?.vocalPath;
    if (vp != null) _audio.prepareVocal(LoopStorage.resolveVocal(vp));
    // 12초마다 dirty 면 silent autosave — 사용자 명시적 Save 와 충돌 없음.
    _autosaveTimer = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _autoSaveTick(),
    );
    // ui-022 C: once per opening of the song
    WidgetsBinding.instance.addPostFrameCallback((_) => _noticeAbsentPadSounds());
    if (widget.exportOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _exportOrPaywall();
        if (!mounted) return;
        if (_dirty) {
          await _backWithSave();
        } else {
          Navigator.of(context).pop(); // unchanged: no save, the list order stays
        }
      });
    }
  }

  @override
  void dispose() {
    _guitarSettingsRequest.dispose();
    _guitarRecordRequest.dispose();
    _guitarListenRequest.dispose();
    _guitarStatus.dispose();
    _desktopClosing = true;
    _takePlayer?.dispose();
    for (final take in _guidedTakeFiles) {
      _deleteQuietly(take);
    }
    WidgetsBinding.instance.removeObserver(this);
    MySoundLibrary.instance.removeListener(_padLibraryChanged);
    LoopPrefs.instance.vocalBackingOn.removeListener(_onListenMode);
    _humBeat.dispose();
    _vocalBeat.dispose();
    _vocalRouteTimer?.cancel();
    LoopPrefs.instance.gridFocus.removeListener(_layoutPrefsChanged);
    LoopPrefs.instance.timelineCollapsed.removeListener(_layoutPrefsChanged);
    LoopPrefs.instance.desktopView.removeListener(_layoutPrefsChanged);
    InputKind.instance.keysSeen.removeListener(_layoutPrefsChanged);
    LoopPrefs.instance.inspectorOpen.removeListener(_layoutPrefsChanged);
    LoopPrefs.instance.gridInKeyOnly.removeListener(_layoutPrefsChanged);
    LoopPrefs.instance.phoneGridRow.removeListener(_layoutPrefsChanged);
    _phoneGrid.dispose();
    LoopPrefs.instance.editTracksFolded.removeListener(_layoutPrefsChanged);
    _gridChrome.removeListener(_gridChromeChanged);
    _gridChrome.dispose();
    _sectionRenaming.dispose();
    _trackRenaming.dispose();
    _rollView.dispose();
    _commandsFocus.dispose();
    _titleCtl.dispose();
    _autosaveTimer?.cancel();
    for (final t in _strumTimers) {
      t.cancel();
    }
    _noteClipboard.dispose();
    // (ui-028: forgotten too. A hum window that outlives this screen tells
    // "stop the backing" from its own dispose, and the clock's stop would
    // dispose the ticker a second time)
    _ticker?.dispose();
    _ticker = null;
    _cancelPlaybackTimers();
    _vocalRequest++;
    _playStep.dispose();
    _litMidis.dispose();
    _midiNoteTimer?.cancel();
    _humAppliedTimer?.cancel();
    _vocalPreviewSub?.cancel();
    HardwareKeyboard.instance.removeHandler(_firstTrackHintKey);
    _audio.stopAll();
    super.dispose();
  }

  /// 12초마다 호출. 변경 사항이 없어 보여도 일단 저장 — upsert 는 idempotent
  /// 하고, 자잘한 미반영 mutation 도 모두 잡힌다 (dirty 추적 정밀도가 낮은
  /// 데이터플로우 회피). UI 갱신은 setState 로 saved indicator 만.
  // Backgrounded (or hidden) → stop the transport like the user pressed stop.
  // A clock left running would only pile up a catch-up burst on resume (A7),
  // and a pending count-in must not start recording into the void (C25).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused &&
        state != AppLifecycleState.hidden) {
      return;
    }
    if (_playing || _songSection != null || _countDown > 0) _stopAll();
    // The OS may kill a backgrounded app without warning — don't wait for the
    // next 12s autosave tick to persist the latest edits.
    if (_dirty) _autoSaveTick();
  }

  // Storage audit 2026-10-30: closing the desktop window (title-bar X) asks
  // the app first (System.requestAppExit). Without an answer here the edits
  // since the last 12 s autosave were lost. The window closes only once they
  // are saved — a leave already in flight is awaited, not raced — or when the
  // user explicitly picks "quit without saving" after a failure. Repeated
  // close requests share one answer; a retry never discards anything.
  Future<AppExitResponse>? _exitRequest;
  Future<bool>? _leaveDone;

  @override
  Future<AppExitResponse> didRequestAppExit() {
    if (!mounted) return Future.value(AppExitResponse.exit);
    return _exitRequest ??= _answerExit().whenComplete(
      () => _exitRequest = null,
    );
  }

  Future<AppExitResponse> _answerExit() async {
    if (_playing || _songSection != null || _countDown > 0) _stopAll();
    // ui-006 B: no song before "add this melody", the window just closes
    if (_humStart) return AppExitResponse.exit;
    final store = context.read<LoopStore>();
    final leaving = _leaveDone;
    if (_leaving && leaving != null && await leaving) {
      return AppExitResponse.exit; // the back-save landed
    }
    while (mounted && _dirty) {
      if (_isPristineNew(store)) return AppExitResponse.exit;
      final rev = _editRev;
      try {
        await store.upsert(_snapshot());
        if (!mounted) return AppExitResponse.exit;
        setState(() => _markSaved(rev));
        _saveErrorShown = false;
        continue; // edits made while saving get their own pass
      } catch (e) {
        debugPrint('[edit] save on window close failed: ${e.runtimeType}');
        if (!mounted) return AppExitResponse.cancel;
        setState(() => _saveFailed = true);
        switch (await _askExitAfterSaveFailure()) {
          case _ExitChoice.retry:
            continue;
          case _ExitChoice.discard:
            debugPrint('[edit] quitting without saving (user choice)');
            return AppExitResponse.exit;
          case _ExitChoice.keepEditing:
            return AppExitResponse.cancel;
        }
      }
    }
    return AppExitResponse.exit;
  }

  /// Save failed on window close: keep editing is the default (Esc, tapping
  /// outside, Enter); quitting without saving is a separate, explicit button.
  Future<_ExitChoice> _askExitAfterSaveFailure() async {
    final l = L10n.of(context);
    final choice = await showDialog<_ExitChoice>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('exit-save-failed'),
        title: Text(l.ltExitSaveFailedTitle),
        content: Text(l.ltExitSaveFailed),
        actions: [
          TextButton(
            key: const ValueKey('exit-discard'),
            style: TextButton.styleFrom(foregroundColor: LT.danger),
            onPressed: () => Navigator.of(ctx).pop(_ExitChoice.discard),
            child: Text(l.ltExitDiscardQuit),
          ),
          TextButton(
            key: const ValueKey('exit-retry'),
            onPressed: () => Navigator.of(ctx).pop(_ExitChoice.retry),
            child: Text(l.ltExitRetrySave),
          ),
          FilledButton(
            key: const ValueKey('exit-keep'),
            autofocus: true,
            onPressed: () => Navigator.of(ctx).pop(_ExitChoice.keepEditing),
            child: Text(l.ltExitKeepEditing),
          ),
        ],
      ),
    );
    return choice ?? _ExitChoice.keepEditing;
  }

  Future<void> _autoSaveTick() async {
    // nothing changed since the last save of a song already in the library:
    // skip (the whole library used to be re-encoded and written every 12 s,
    // also during playback — an audible hitch on phones, 2026-11-02)
    // ui-006 B: the hum start saves nothing before "add this melody"
    if (!mounted || _leaving || _humStart) return;
    try {
      final store = context.read<LoopStore>();
      if (!_dirty && store.songs.any((s) => s.id == widget.song.id)) return;
      // an untouched brand-new song doesn't earn a library slot yet (C15)
      if (_isPristineNew(store)) return;
      final rev = _editRev;
      await store.upsert(_snapshot());
      _trackGuidedSave('autosave');
      if (!mounted) return;
      _saveErrorShown = false;
      setState(() => _markSaved(rev));
    } catch (_) {
      _handleSaveFailure(); // Keep edits for the next save attempt.
    }
  }

  // ── transport clock ───────────────────────────────────────────────
  double _swFrac(int a) {
    final s = _playRange.position(a).toInt();
    return (s % 2 == 1) ? _swing * 0.5 : 0;
  }

  void _onTick(Duration elapsed) {
    final range = _playRange;
    final abs =
        _startStep + elapsed.inMicroseconds / 1e6 * (_bpm / 60) * kStepsPerBeat;
    if (abs - _nextAbs > range.length) {
      _nextAbs = abs.ceil();
      _freshThisLoop.clear();
      _cancelPlaybackTimers();
      _silenceTracks();
      _playStep.value = range.position(abs);
      if (_songSection == null) {
        _stopVocal();
        _startVocalIfAny();
      }
    }
    while (abs >= _nextAbs + _swFrac(_nextAbs)) {
      final st = range.position(_nextAbs).toInt();
      if (st == range.start) {
        // a new loop pass (not the very first step when starting at the top)
        if (_skipPassBump) {
          _skipPassBump = false;
        } else {
          _loopPass++;
        }
        _freshThisLoop.clear();
        _cancelPlaybackTimers();
        // Cleanup first, then plan sync, P1 onsets and chase, then the
        // trigger below: a voice started at the wrap is never cut by it.
        // A range loop silences every channel of its tracks; a plain wrap
        // only the gt-003 articulation channels (G0–G2 tracks unchanged).
        final rangeWrap = _rangeLoop && _songSection == null && !_recording;
        if (rangeWrap) {
          _silenceTracks();
        } else {
          _silenceArticulationChannels();
        }
        _syncChannelRoles();
        // P1: strings of a converted hit stored before the range start but
        // sounding inside it (once per pass, after the timer reset above)
        _scheduleLaterCellOnsets(
          from: range.start.toDouble(),
          firstCell: range.start,
          now: range.position(abs),
        );
        if (rangeWrap) {
          _chasePitched(range.position(abs), before: range.start.toDouble());
        }
        if (_vocalRestartAtWrap && _songSection == null) {
          _vocalRestartAtWrap = false;
          _stopVocal();
          _startVocalIfAny(atStep: range.position(abs));
        } else if (_vocalPlaying &&
            !_vocalLoopNative &&
            (_songSection == null || _songVocalActive)) {
          _audio.seekVocal(
            Duration(
              microseconds:
                  (range.position(abs) * 60 / _bpm / kStepsPerBeat * 1e6)
                      .round(),
            ),
          );
        }
      }
      _trigger(st, lateSteps: abs - _nextAbs - _swFrac(_nextAbs));
      _nextAbs++;
    }
    _playStep.value = range.position(abs);
  }

  Map<String, TrackData> get _effectiveTracks =>
      _songSection?.tracks ?? _guidedPreviewSection?.tracks ?? _tracks;

  void _trigger(int step, {double lateSteps = 0}) {
    _syncChannelRoles();
    final T = _effectiveTracks;
    final sps = 60 / _bpm / kStepsPerBeat;
    double dsec(int dur) => (dur * sps * 0.95).clamp(0.12, 8);
    // Play song: switch the recorded vocal in at each section boundary
    final sched = _songVocalSched;
    if (sched != null && sched.containsKey(step)) {
      // The scheduled file is the section's pre-bounced vocal mix (null when the
      // section has no audible vocal lane) — muting was already applied at the
      // bounce, so no live mute re-check here.
      final path = sched[step];
      if (path != null) {
        _vocalPlaying = true;
        _vocalIsMix = _isMixFile(path);
        _audio.playVocal(
          LoopStorage.resolveVocal(path),
          vol: _vocalFileVol(path),
        );
      } else {
        _vocalPlaying = false;
        _audio.stopVocal();
      }
    }
    // Iterate every track (main + decoration). Pitched voices play on their own
    // MIDI channel/program; percussion tracks (drums + beat-fill) share ch9 but
    // keep independent mute/volume. Drums don't drive pad lighting.
    final litM = <int>{};
    final playing = _songSection ?? _guidedPreviewSection ?? _sec;
    final grooves = _grooveCtx;
    for (final tk in _metasFor(playing)) {
      if (!_audible(tk.id)) continue;
      final data = T[tk.id];
      if (data == null) continue;
      // groove-001: a grooved lane schedules each note at its grooved time
      // instead of following the clock's Swing.
      final timing = _liveTiming(playing, tk.id, grooves);
      if (timing != null && tk.kind != TrackKind.vocal) {
        _triggerGrooved(tk, data, step, lateSteps, timing, litM);
        continue;
      }
      if (tk.kind == TrackKind.pitched || tk.kind == TrackKind.bass) {
        final prog = _instruments[tk.id] ?? tk.defaultProgram;
        final vol = _vol[tk.id] ?? 0.85;
        // chance / velocity variation for this pass (Play Song notes arrive
        // already rolled, so this is a no-op for them)
        PitchNote? realize(PitchNote n) => _realize(n, tk.id);
        final due = [
          for (final n in data.pitchNotes.where((n) => n.step == step))
            if (!_freshThisLoop.contains('${tk.id}:${n.midi}:$step') &&
                realize(n) != null)
              n,
        ];
        int previewMidi(PitchNote n) =>
            _previewRawMelody && tk.id == 'melody'
                ? (n.sourceMidi ?? n.midi)
                : n.midi;
        // gt-001: hits holding converted (stroke-tagged) notes never take
        // the legacy strum; strum pairs are index-stable (no pitch-keyed map).
        final strum = liveLegacyStrum(
          due,
          guitar: isGuitarProgram(prog),
          midiOf: previewMidi,
        );
        if (strum != null) {
          // strum the chord on playback the same way the live pad does
          for (final s in strum) {
            final note = s.note;
            void hit() {
              // A note muted/edited after scheduling is a new object, so the
              // identity check also drops it right before it would sound.
              if (!_audible(tk.id) ||
                  realize(note) == null ||
                  _effectiveTracks[tk.id]?.pitchNotes.contains(note) != true) {
                return;
              }
              _playNote(
                tk,
                note,
                s.midi,
                prog: prog,
                vol: vol * s.velScale,
                durSec: _playRange.gateSeconds(
                  step + s.delayMs / 1000 / sps,
                  dsec(note.dur),
                  sps,
                ),
              );
            }

            if (s.delayMs / 1000 >= (_playRange.end - step - lateSteps) * sps) {
              continue;
            }
            // Validate scheduled strum notes again after a possible grid edit.
            if (s.delayMs <= 0) {
              hit();
            } else {
              _playAfter(s.delayMs / 1000, hit);
            }
          }
        } else {
          for (final n in due) {
            _playAfter(math.max(0, n.offsetSteps - lateSteps) * sps, () {
              // A note moved/deleted/muted after scheduling must not sound at
              // its old time while the loop is running.
              // Re-roll right before sounding: a chance/variation edit made
              // after scheduling is honored.
              final played = realize(n);
              if (!_audible(tk.id) ||
                  played == null ||
                  _effectiveTracks[tk.id]?.pitchNotes.contains(n) != true) {
                return;
              }
              final gate = _playRange.gateSeconds(
                math.max(n.startSteps, step + lateSteps),
                // gt-003: an articulated note gates from its own length
                // (as the export), never the legacy pad gate
                n.durationSteps == null && n.articulation == null
                    ? dsec(n.dur)
                    : n.soundingSteps * sps,
                sps,
              );
              if (gate <= 0) return;
              _playNote(
                tk,
                n,
                previewMidi(n),
                prog: prog,
                vol: vol,
                velocity: played.velocity,
                durSec: gate,
              );
            });
          }
        }
        // glow only the ACTIVE track's pads — otherwise a melody note would
        // light a same-pitch pad on melody-fill/bass while they're showing.
        if (tk.id == _activeId) {
          for (final n in due) {
            litM.add(previewMidi(n));
          }
        }
      } else if (tk.kind == TrackKind.drums) {
        // muted hits and failed chance rolls never reach the synth
        for (final hit in soundingDrumHits(
          data.drumNotes,
          step,
          seed: _seed,
          sectionId: (_songSection ?? _guidedPreviewSection ?? _sec).id,
          trackId: tk.id,
          pass: _loopPass,
        )) {
          final n = hit.note;
          if (_freshThisLoop.contains('${tk.id}:${n.kind}:$step')) continue;
          _playAfter(math.max(0, n.offsetSteps - lateSteps) * sps, () {
            // re-roll right before sounding: a later chance/mute edit is a
            // new object and drops out through the identity check
            final played = _realizeDrum(n, tk.id);
            if (!_audible(tk.id) ||
                played == null ||
                _effectiveTracks[tk.id]?.drumNotes.contains(n) != true ||
                !_playRange.contains(step + lateSteps)) {
              return;
            }
            _audio.playDrum(
              n.kind,
              channel: tk.channel,
              vol: _vol[tk.id] ?? 1,
              velocity: played.velocity,
            );
          });
        }
      }
    }
    if (step % kStepsPerBeat == 0) {
      final accent = step % (kStepsPerBeat * kBeatsPerBar) == 0;
      if (_humShown) {
        // ui-028: through speakers the click would be recorded
        _humBeat.tick(
          beat: step ~/ kStepsPerBeat % kBeatsPerBar + 1,
          accent: accent,
        );
      } else if (_metro || _humTakeClick) {
        _audio.click(accent);
      }
    }
    if (litM.isNotEmpty || _litMidis.value.isNotEmpty) {
      _litMidis.value = litM;
    }
  }

  /// What [n] on track [trackId] plays this pass (null = silent this pass).
  PitchNote? _realize(PitchNote n, String trackId) => realizePitchNote(
    n,
    seed: _seed,
    sectionId: (_songSection ?? _guidedPreviewSection ?? _sec).id,
    trackId: trackId,
    pass: _loopPass,
  );

  /// Live groove timing for [trackId] while [playing] sounds: the note's
  /// effective start (loop steps) and velocity, or null when the clock's
  /// Swing applies. Play Song notes arrive with their groove already baked.
  ({double start, int? velocity}) Function(double start, int? velocity)?
  _liveTiming(Section playing, String trackId, GrooveContext grooves) {
    if (_songSection != null) {
      if (!_songSelfTimed.contains(trackId)) return null;
      return (start, velocity) => (start: start, velocity: velocity);
    }
    final g = grooves.resolve(playing, trackId);
    if (g == null) return null;
    return (start, velocity) => applyGroove(
      start,
      velocity,
      g.template,
      g.assign,
      amount: grooves.amount,
    );
  }

  /// Trigger step [step] of a grooved lane: every note whose grooved start
  /// falls in this step's slot (see [liveGrooveSlot] — notes pulled early are
  /// picked up one step ahead) is scheduled after the trigger.
  void _triggerGrooved(
    TrackMeta tk,
    TrackData data,
    int step,
    double lateSteps,
    ({double start, int? velocity}) Function(double start, int? velocity)
    timing,
    Set<int> lit,
  ) {
    final sps = 60 / _bpm / kStepsPerBeat;
    final trig = step + swingOffset(step, _swing);
    // a note pulled ahead of a loop range's first step fires at that step
    bool due(int cell, double start) {
      var k = liveGrooveSlot(start, _swing, _steps).trigger;
      if (k < _playRange.start && cell >= _playRange.start) {
        k = _playRange.start;
      }
      return k == step;
    }
    if (tk.kind == TrackKind.drums) {
      for (final n in data.drumNotes) {
        final g = timing(n.startSteps, n.velocity);
        if (!due(n.step, g.start) ||
            _freshThisLoop.contains('${tk.id}:${n.kind}:${n.step}')) {
          continue;
        }
        final base =
            g.velocity == n.velocity ? n : n.copyWith(velocity: g.velocity);
        if (_realizeDrum(base, tk.id) == null) continue;
        _playAfter(math.max(0, g.start - trig - lateSteps) * sps, () {
          final played = _realizeDrum(base, tk.id);
          if (!_audible(tk.id) ||
              played == null ||
              _effectiveTracks[tk.id]?.drumNotes.contains(n) != true ||
              !_playRange.contains(n.step)) {
            return;
          }
          _audio.playDrum(
            n.kind,
            channel: tk.channel,
            vol: _vol[tk.id] ?? 1,
            velocity: played.velocity,
          );
        });
      }
      return;
    }
    final prog = _instruments[tk.id] ?? tk.defaultProgram;
    final vol = _vol[tk.id] ?? 0.85;
    for (final n in data.pitchNotes) {
      final g = timing(n.startSteps, n.velocity);
      if (!due(n.step, g.start) ||
          _freshThisLoop.contains('${tk.id}:${n.midi}:${n.step}')) {
        continue;
      }
      final base =
          g.velocity == n.velocity ? n : n.copyWith(velocity: g.velocity);
      if (_realize(base, tk.id) == null) continue;
      final midi =
          _previewRawMelody && tk.id == 'melody'
              ? (n.sourceMidi ?? n.midi)
              : n.midi;
      if (tk.id == _activeId) lit.add(midi);
      _playAfter(math.max(0, g.start - trig - lateSteps) * sps, () {
        final played = _realize(base, tk.id);
        if (!_audible(tk.id) ||
            played == null ||
            _effectiveTracks[tk.id]?.pitchNotes.contains(n) != true ||
            // P1: a later-cell string counts where it sounds, not its cell
            !_playRange.contains(onsetInLaterCell(n) ? g.start : n.step)) {
          return;
        }
        final gate = _playRange.gateSeconds(
          math.max(g.start, step + lateSteps),
          n.durationSteps == null && n.articulation == null
              ? (n.dur * sps * 0.95).clamp(0.12, 8)
              : n.soundingSteps * sps,
          sps,
        );
        if (gate <= 0) return;
        _playNote(
          tk,
          n,
          midi,
          prog: prog,
          vol: vol,
          velocity: played.velocity,
          durSec: gate,
        );
      });
    }
  }

  DrumNote? _realizeDrum(DrumNote n, String trackId) => realizeDrumNote(
    n,
    seed: _seed,
    sectionId: (_songSection ?? _guidedPreviewSection ?? _sec).id,
    trackId: trackId,
    pass: _loopPass,
  );

  /// P1 (gt-001): play-start / loop-wrap scheduling for converted strings
  /// whose actual onset lies in a later cell than their stored step
  /// ([onsetInLaterCell]) when this pass starts after that cell. The pass
  /// triggers cells [firstCell].. only, so these notes would otherwise be
  /// skipped; [laterCellOnsets] lists each once, never a note the pass's
  /// own cell triggers reach. [now] is the current play position. Stop and
  /// the next wrap cancel the timers like every other scheduled note.
  void _scheduleLaterCellOnsets({
    required double from,
    required int firstCell,
    required double now,
  }) {
    final sps = 60 / _bpm / kStepsPerBeat;
    final range = _playRange;
    final playing = _songSection ?? _guidedPreviewSection ?? _sec;
    final grooves = _grooveCtx;
    final T = _effectiveTracks;
    for (final tk in _metasFor(playing)) {
      if (tk.kind != TrackKind.pitched && tk.kind != TrackKind.bass) continue;
      final data = T[tk.id];
      if (data == null || !_audible(tk.id)) continue;
      final timing = _liveTiming(playing, tk.id, grooves);
      ({double start, int? velocity}) grooved(PitchNote n) =>
          timing!(n.startSteps, n.velocity);
      final pending = laterCellOnsets(
        data.pitchNotes,
        range,
        from: from,
        firstCell: firstCell,
        cellOf:
            timing == null
                ? null
                : (n) {
                  var k =
                      liveGrooveSlot(grooved(n).start, _swing, _steps).trigger;
                  if (k < range.start && n.step >= range.start) k = range.start;
                  return k;
                },
        onsetOf: timing == null ? null : (n) => grooved(n).start,
      );
      final prog = _instruments[tk.id] ?? tk.defaultProgram;
      final vol = _vol[tk.id] ?? 0.85;
      for (final p in pending) {
        final n = p.note;
        if (_freshThisLoop.contains('${tk.id}:${n.midi}:${n.step}')) continue;
        final g = timing == null ? null : grooved(n);
        final base =
            g == null || g.velocity == n.velocity
                ? n
                : n.copyWith(velocity: g.velocity);
        if (_realize(base, tk.id) == null) continue;
        // a plain lane's cell fires on the clock's Swing, then the offset
        final at = g == null ? p.onset + swingOffset(n.step, _swing) : p.onset;
        _playAfter(math.max(0, at - now) * sps, () {
          final played = _realize(base, tk.id);
          if (!_audible(tk.id) ||
              played == null ||
              _effectiveTracks[tk.id]?.pitchNotes.contains(n) != true) {
            return;
          }
          final gate = _playRange.gateSeconds(
            p.onset,
            n.durationSteps == null && n.articulation == null
                ? (n.dur * sps * 0.95).clamp(0.12, 8)
                : n.soundingSteps * sps,
            sps,
          );
          if (gate <= 0) return;
          _playNote(
            tk,
            n,
            _previewRawMelody && tk.id == 'melody'
                ? (n.sourceMidi ?? n.midi)
                : n.midi,
            prog: prog,
            vol: vol,
            velocity: played.velocity,
            durSec: gate,
            // gt-003: an onset already behind the play position plays only
            // what is left of its articulation gate
            elapsedSteps: n.articulation == null ? 0 : math.max(0, now - at),
          );
        });
      }
    }
  }

  // Chase held notes when a phrase begins in the middle of a sustained chord.
  // This is only a playback gate; the imported notes are never split/rewritten.
  void _chasePitched(double position, {double? before}) {
    final sps = 60 / _bpm / kStepsPerBeat;
    for (final tk in _metasFor(_songSection ?? _guidedPreviewSection ?? _sec)) {
      if (!_audible(tk.id) ||
          (tk.kind != TrackKind.pitched && tk.kind != TrackKind.bass)) {
        continue;
      }
      for (final gate in chasedPitchGates(
        [
          for (final n in _effectiveTracks[tk.id]?.pitchNotes ?? <PitchNote>[])
            if (_realize(n, tk.id) case final played?) played,
        ],
        _playRange,
        position,
        before: before,
      )) {
        final n = gate.note;
        // gt-003: the articulation gate counts from the note's original
        // start; [_playNote] subtracts what already passed (silent when the
        // gate already ended). A normal note keeps its pre-G3 gate exactly.
        final elapsed = n.articulation == null ? 0.0 : position - n.startSteps;
        _playNote(
          tk,
          n,
          _previewRawMelody && tk.id == 'melody'
              ? (n.sourceMidi ?? n.midi)
              : n.midi,
          prog: _instruments[tk.id] ?? tk.defaultProgram,
          vol: _vol[tk.id] ?? .85,
          velocity: n.velocity,
          durSec: (gate.steps + elapsed) * sps,
          elapsedSteps: elapsed,
        );
      }
    }
  }

  void _startClock() {
    // gt-003: the latest plan before the chase and the first trigger
    _syncChannelRoles();
    _cancelPlaybackTimers();
    _ticker?.dispose();
    final range = _playRange;
    if (!range.contains(_playStep.value)) {
      _playStep.value = range.start.toDouble();
    }
    _freshThisLoop.clear();
    _startStep = _playStep.value;
    _nextAbs = _startStep.ceil();
    _loopPass = 0;
    _skipPassBump = range.position(_nextAbs).toInt() == range.start;
    _chasePitched(_startStep);
    // P1: a pass starting at the range start schedules these in the wrap
    // branch of _onTick (which resets the timers first)
    if (!_skipPassBump) {
      _scheduleLaterCellOnsets(
        from: _startStep,
        firstCell: range.position(_nextAbs).toInt(),
        now: _startStep,
      );
    }
    // Ticker.elapsed starts at ~0 on start(), so it doubles as our clock base.
    _ticker = createTicker(_onTick)..start();
  }

  void _stopClock() {
    _cancelPlaybackTimers();
    _ticker?.dispose();
    _ticker = null;
  }

  /// Scrub the playhead to [step] (arrangement drag). While playing, rebase the
  /// clock so playback continues from the new position; song-preview is read-only.
  void _seekTo(double step) {
    if (_songSection != null) return;
    final s = step.clamp(_playRange.start.toDouble(), _playRange.end - .000001);
    _playStep.value = s;
    if (_playing) {
      _silenceTracks();
      _stopVocal();
      _startVocalIfAny(atStep: s);
      _freshThisLoop.clear();
      _startClock(); // rebase elapsed to the new position
    }
  }

  // ── add-track ─────────────────────────────────────────────────────
  /// Append a new instance of [type] (one of the base track ids) to EVERY
  /// section so the track set stays consistent across the song, then select it.
  // ui-006 C.3: "opened song.mid · 3 tracks · 16 bars" under the top bar,
  // for a few seconds (a click on it puts it away sooner).
  late String? _midiNote = widget.midiOpenedNote;
  Timer? _midiNoteTimer;
  void _dismissMidiNote() {
    _midiNoteTimer?.cancel();
    _midiNoteTimer = null;
    if (_midiNote != null && mounted) setState(() => _midiNote = null);
  }

  Widget _midiNoteBar() => Semantics(
    liveRegion: true,
    child: Material(
      key: const ValueKey('midi-opened'),
      color: LT.surface3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LTRadius.control),
        side: const BorderSide(color: LT.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _dismissMidiNote,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Ms(LtIcons.checkCircle, size: 16, color: LT.lime),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _midiNote ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 13, weight: FontWeight.w600, color: LT.t1),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  // ui-006 D: the bubble under the first track of an empty editor (once).
  bool _firstTrackHint = false;
  void _dismissFirstTrackHint() {
    HardwareKeyboard.instance.removeHandler(_firstTrackHintKey);
    if (_firstTrackHint && mounted) setState(() => _firstTrackHint = false);
  }

  /// Any key puts the bubble away too; the key still does what it does.
  bool _firstTrackHintKey(KeyEvent event) {
    if (event is KeyDownEvent) _dismissFirstTrackHint();
    return false;
  }

  void _addTrack(String type) {
    // ui-006 D: this is the first track of an empty editor
    final first = _noTracks;
    final restoreBase = _sec.removedBaseTracks.contains(type);
    if (!restoreBase && trackById(type).kind != TrackKind.vocal &&
        _sec.extras
                .where((e) => trackById(e.type).kind != TrackKind.vocal)
                .length >=
            kExtraPitchChannels.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L10n.of(context).editInstrumentLimit)),
      );
      return;
    }
    _pushUndo();
    final id = restoreBase ? type : '${type}_x${DateTime.now().microsecondsSinceEpoch}';
    setState(() {
      for (final s in _sections) {
        // Guitar takes remain ordinary audio clips in backup files and older clients.
        if (restoreBase) {
          s.removedBaseTracks.remove(id);
        } else {
          s.extras.add(TrackRef(id, type == kGuitarInputTrack.id ? kAudioTrack.id : type));
        }
        // linked sections share one map: never overwrite a lane already added
        s.tracks.putIfAbsent(id, TrackData.new);
      }
      _instruments[id] = trackById(type).defaultProgram;
      _activeId = id;
      // ui-006 D: the first track of an empty editor opens on its grid (the
      // program's own choice: the saved pads / grid side is not changed,
      // ui-009 C.3). The bubble says how to get there, once ever.
      _inputModes[id] = first && _desktop ? 'grid' : 'pads';
      _firstTrackHint =
          first && _desktop && !LoopPrefs.instance.firstTrackHintSeen.value;
    });
    if (_firstTrackHint) {
      HardwareKeyboard.instance.addHandler(_firstTrackHintKey);
      LoopPrefs.instance.setFirstTrackHintSeen();
    }
    // gt-003: the new track may take a channel an articulation voice used
    _syncChannelRoles();
    // a new drum track needs its kit selected on its freshly-allocated channel
    if (trackById(type).kind == TrackKind.drums) {
      final m = _editMetas.firstWhere((t) => t.id == id);
      _audio.setDrumKitOn(m.channel, _instruments[id] ?? kDefaultDrumKit);
    }
    _applyPans(); // the new track's channel starts centred
  }

  Future<void> _openAddTrack() async {
    // ui-008 F.7: desktop = the track kind cards (no Melody Fill / Audio)
    if (_desktop) {
      final type = await showAddTrackCards(context);
      if (type == null || !mounted) return;
      _addTrack(type);
      if (type == kGuitarInputTrack.id) await _openGuitarBoard();
      return;
    }
    final l = L10n.of(context);
    final type = await showDialog<String>(
      context: context,
      builder:
          (ctx) => Dialog(
            backgroundColor: LT.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: SingleChildScrollView(child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        l.addTrackTitle,
                        style: LTType.inter(
                          size: 16,
                          weight: FontWeight.w800,
                          color: LT.t1,
                        ),
                      ),
                    ),
                  ),
                  // base instanceable tracks + the addable "Audio" lane (a
                  // second vocal-kind lane for overlapping/layered takes).
                  for (final t in [...kAddableTracks, if (Platform.isWindows) kGuitarInputTrack])
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(ctx).pop(t.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Ms(t.icon, size: 18, color: t.color),
                            const SizedBox(width: 12),
                            Text(
                              t == kGuitarInputTrack ? L10n.of(ctx).editGuitarInputLabel : t.label,
                              style: LTType.inter(
                                size: 14,
                                weight: FontWeight.w700,
                                color: LT.t1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                ],
              )),
            ),
          ),
    );
    if (type == null || !mounted) return;
    _addTrack(type);
    if (type == kGuitarInputTrack.id) await _openGuitarBoard();
  }

  // ── transport actions ─────────────────────────────────────────────
  void _togglePlay() {
    if (_noTracks) return; // ui-006 D: nothing to play
    _audio.ensure();
    setState(() {
      _playing = !_playing;
      if (_playing) {
        _applyPans();
        _startClock();
        if (_songSection == null) {
          _startVocalIfAny();
        } else {
          _refreshSongVocals();
        }
      } else {
        _stopClock();
        _silenceTracks();
        _stopVocal();
      }
    });
  }

  /// ui-007 B: the desktop ▶ button and Space always mean "this section".
  /// During a whole-song preview they leave it and start the section, so the
  /// two play buttons never show playing together.
  void _desktopPlaySection() {
    if (_noTracks) return; // ui-006 D
    if (_songSection != null) _stopAll();
    _togglePlay();
  }

  void _stopAll() {
    _stopClock();
    _audio.stopAll();
    _vocalRequest++;
    _songPlayRequest++;
    _vocalPlaying = false;
    _songVocalActive = false;
    _playStep.value = 0;
    _countInGen++; // abandon any pending count-in
    setState(() {
      _playing = false;
      _recording = false;
      _countDown = 0;
      _litMidis.value = const {};
      if (_songSection != null) {
        _songSection = null;
        _songSteps = null;
        _songVocalSched = null;
      }
      _playStep.value = _playRange.start.toDouble();
    });
  }

  void _armRecord() {
    if (_noTracks) return; // ui-006 D: nothing to record on
    _audio.ensure();
    // Rec tapped again DURING the count-in → cancel the pending start (C25).
    if (_countDown > 0) {
      _countInGen++;
      setState(() => _countDown = 0);
      return;
    }
    if (_recording) {
      setState(() => _recording = false);
      return;
    }
    void begin() {
      if (_rangeLoop && _songSection == null) {
        _toast(
          L10n.of(context).editRecordFullSection,
        );
      }
      if (_rangeLoop && _songSection == null) {
        _changeLoop(enabled: false);
      }
      setState(() {
        _recording = true;
        if (!_playing) {
          _playStep.value = 0;
          _playing = true;
          _startClock();
          _startVocalIfAny();
        }
      });
    }

    if (_countIn && !_playing) {
      _doCountIn(begin);
    } else {
      begin();
    }
  }

  // Bumped to abandon an in-flight count-in (Rec toggled off, stop, background).
  int _countInGen = 0;

  void _doCountIn(VoidCallback then) {
    _audio.ensure();
    final gen = ++_countInGen;
    final beatMs = (60 / _bpm * 1000).round();
    var n = 4;
    setState(() => _countDown = 4);
    _audio.click(true);
    void step() {
      Future.delayed(Duration(milliseconds: beatMs), () {
        if (!mounted || gen != _countInGen) return; // cancelled
        n -= 1;
        if (n <= 0) {
          setState(() => _countDown = 0);
          then();
        } else {
          setState(() => _countDown = n);
          _audio.click(false);
          step();
        }
      });
    }

    step();
  }

  // ── section management ────────────────────────────────────────────
  void _switchSection(int idx) {
    if (idx == _activeIdx) return;
    if (_playing || _songSection != null || _countDown > 0) _stopAll();
    setState(() {
      _activeIdx = idx;
      _minimapRepeat = 0;
      _ensureActiveIdValid();
      _playStep.value = _playRange.start.toDouble();
    });
  }

  /// The timeline (DesktopTimeline + Arrangement; phone: Arrangement).
  Widget _timelinePanel() => Padding(
      padding:
          _desktop
              ? const EdgeInsets.fromLTRB(16, 4, 16, 2)
              : const EdgeInsets.fromLTRB(12, 4, 12, 2),
      // Arrangement owns a listenable playhead. Rebuilding
      // every lane for each clock tick wastes input frames.
      child: _timelineViewport(
        (view) => Arrangement(
          view: view,
          // ui-020 C (phone): 170 px names, 40 px rows, no header row
          labelWidth: _desktop ? _trackLabelWidth : 170,
          showHeader: _desktop,
          touchRows: !_desktop,
          addTrackHeight: _desktop ? touchSize(30) : 40,
          // ui-020 G: the desktop's track names; C: a long press on a name
          // opens the track window (the rows are no longer dragged: the
          // window moves a track up / down)
          phoneNames: _desktop ? null : _trackDisplayNames,
          onLabelLongPress:
              _desktop || _songSection != null ? null : _openPhoneTrackSheet,
          onLabelWidthChanged:
              _desktop
                  ? (width) => setState(() {
                    _trackLabelWidth = width.clamp(
                      180.0,
                      360.0,
                    );
                  })
                  : null,
          instrumentNames: {
            for (final m in _metasFor(_songSection ?? _sec))
              m.id:
                  m.kind == TrackKind.vocal
                      ? 'Audio'
                      : instrumentLabel(
                        m.kind == TrackKind.drums
                            ? 'drums'
                            : 'melody',
                        _instruments[m.id] ??
                            m.defaultProgram,
                      ),
          },
          // ui-008 A: the arrange view always shows the real sections in
          // song order; the flattened preview copy is for the edit view
          section: _wholeSong ? _sec : _songSection ?? _sec,
          tracks: _orderedMetas(_wholeSong ? _sec : _songSection ?? _sec),
          song: _wholeSong ? _songSpans : null,
          playOffset:
              _wholeSong && _songSection == null
                  ? _activeSongStart.toDouble()
                  : 0,
          onLanePress: _wholeSong ? (step) => _lanePress = step : null,
          activeId: _activeId,
          mutes: _mutes,
          solos: _solos,
          bypassSolo: _bypassSolo,
          onToggleSolo: _toggleSolo,
          loopRange: _timelineLoopRange,
          onSelect: (id) {
            // ui-008 A: a click on another section's part of a lane selects
            // that section as well
            final press = _lanePress;
            _lanePress = null;
            if (_wholeSong && press != null) _selectSectionAt(press);
            // ui-020 C (phone): a press on the selected track opens its edit
            // view; any press on a track puts the section tools away
            if (!_desktop && id == _activeId && !_viewLocked) {
              setState(() {
                _phoneView = 'edit';
                _phoneSectionTools = false;
              });
              return;
            }
            // ui-029 C: a tablet's desktop layout: the same press (a PC
            // double-clicks the row)
            if (_desktop && LayoutMode.touch && _arrangeView && id == _activeId && !_viewLocked && !_guided) {
              _openTrackEditor(id);
              return;
            }
            setState(() {
              _activeId = id;
              _phoneSectionTools = false;
            });
            // ui-001 stage 3: a track click hands the
            // keyboard back to the editor commands, so
            // Enter edits this track (not a button that
            // held the focus before)
            if (_arrangeView) _commandsFocus.requestFocus();
          },
          onToggleMute: _toggleMute,
          // editing only (song-preview is read-only)
          // (ui-009 A: the edit view's add button is in the list's header)
          onAddTrack:
              _songSection == null && !_editView ? _openAddTrack : null,
          onDeleteTrack:
              _desktop && !_guided && _songSection == null && !_viewLocked
                  ? _deleteTrack
                  : null,
          onReorder:
              _songSection == null && _desktop ? _reorderTracks : null,
          onMoveClip:
              _songSection == null ? _moveVocalClip : null,
          onConvertClip:
              _desktop && _songSection == null
                  ? _convertDroppedClip
                  : null,
          playing: _playing,
          playStep: _playStep,
          steps: _wholeSong ? _wholeSteps : _steps,
          ranges: _ranges,
          // song-preview is read-only → no scrubbing there
          // (ui-020 C: nor in the phone arrange view, which has no ruler;
          // the playhead is moved in the edit view's grid)
          onSeek:
              _songSection != null || !_desktop
                  ? null
                  : _wholeSong
                  ? _seekSong
                  : _seekTo,
          // ui-001 stage 2 (desktop): section band, Solo
          // controls and the ruler's loop-range drag.
          sectionBand: _wholeSong ? _songSectionBand(view) : null,
          bandLeading: _wholeSong ? _sectionAddButton() : null,
          // ui-009 A: the edit view's thin list
          firstRowNote: _firstTrackHint && _arrangeView ? _firstTrackBubble() : null,
          thinHeader: _editView ? _editSectionChip() : null,
          thinLabel: _editView ? _editTracksLabel() : null,
          soloHeader:
              _desktop && _solos.isNotEmpty
                  ? _soloHeader()
                  : null,
          headerActions:
              _desktop ? [_restartButton()] : const [],
          onLoopRange: _wholeSong ? _loopRangeFromSong : null,
          // AuditionBar's enabled rule
          loopRangeEnabled:
              _songSection == null &&
              !_recording &&
              _countDown == 0,
          // ui-001 stage 3 (arrange view): 64 px rows,
          // double-click edits the track
          // 2026-11-12 (desktop edit view): the rows share the
          // timeline's height
          rowHeight: _arrangeView ? 64 : (_desktop ? 44 : 40),
          onOpenTrack:
              _arrangeView ? _openTrackEditor : null,
          // ui-008 F (desktop): track names, the row menu, the muted look
          tools: _desktop && !_guided ? _trackRowTools() : null,
        ),
      ),
    );

  /// The editing surface (pads / grids / vocal) in its card.
  Widget _surfacePanel() => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(
            LTRadius.card,
          ),
          gradient: RadialGradient(
            center: const Alignment(0, 1.3),
            radius: 1.0,
            colors: [
              _meta.color.withValues(alpha: 0.08),
              Colors.transparent,
            ],
            stops: const [0, 0.6],
          ),
        ),
        child: _desktopSurface(),
      ),
    );

  // ── ui-001 stage 5: the key in the piano roll (desktop) ──

  /// The song key's pitch classes and root (null: chromatic / unknown).
  PitchKeyHighlight? get _keyHighlight {
    final steps = kScales[_scale]?.steps;
    final root = kNoteNames.indexOf(_keyRoot);
    if (steps == null || root < 0 || steps.toSet().length >= 12) return null;
    return PitchKeyHighlight(
      pitchClasses: {for (final s in steps) (root + s) % 12},
      root: root,
    );
  }

  /// "키 안의 음만" in effect (a real key). ui-021 B: the phone follows the
  /// same saved value (before, the phone always showed all 128 rows).
  bool get _inKeyOnly =>
      LoopPrefs.instance.gridInKeyOnly.value && _keyHighlight != null;

  /// The piano-roll rows: every pitch, or (in-key only) the key's pitches
  /// plus any pitch that already holds a note (never hidden, never changed).
  List<Rung> _gridLadderFor(List<PitchNote> notes) {
    final key = _keyHighlight;
    if (!_inKeyOnly || key == null) return _gridLadder;
    final used = {for (final n in notes) n.midi};
    return [
      for (final r in _gridLadder)
        if (key.pitchClasses.contains(r.midi % 12) || used.contains(r.midi)) r,
    ];
  }

  /// Notes of the active track outside the key.
  int get _outOfKeyCount {
    final key = _keyHighlight;
    if (key == null) return 0;
    return _trackIn((_songSection ?? _sec).tracks, _activeId)
        .pitchNotes
        .where((n) => !key.pitchClasses.contains(n.midi % 12))
        .length;
  }

  final MenuController _gridKeyMenu = MenuController();

  /// ui-009 E: one row of the "Key" popover, a title, what it does and a
  /// switch. The whole row is the button; the popover stays open.
  Widget _gridKeySwitch(String key, String title, String hint, bool on, ValueChanged<bool> onChanged) {
    return MergeSemantics(
      child: GestureDetector(
        key: ValueKey(key),
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!on),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t1)),
                    const SizedBox(height: 2),
                    Text(hint, style: LTType.inter(size: 11, color: LT.t2)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // a small switch (24 px tall) beside two lines of 11 / 12 px text
              SizedBox(
                height: 24,
                child: FittedBox(
                  child: Switch(
                    value: on,
                    onChanged: onChanged,
                    activeThumbColor: LT.bg,
                    activeTrackColor: LT.lime,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// ui-010 B.4: the rows of the active drum track, in every section. A row
  /// taken away that holds notes asks first; its notes go with it. One undo
  /// step.
  Future<void> _setDrumKinds(List<String> next) async {
    if (_songSection != null || _viewLocked || next.isEmpty) return;
    final id = _activeId;
    final now = _beatKinds;
    if (listEquals(now, next)) return;
    final gone = {
      for (final k in now)
        if (!next.contains(k)) k,
    };
    // linked sections share one track: count each list of notes once
    final lists = <List<DrumNote>>{};
    for (final s in _sections) {
      final notes = s.tracks[id]?.drumNotes;
      if (notes != null && !lists.any((l) => identical(l, notes))) lists.add(notes);
    }
    final lost = [
      for (final notes in lists)
        for (final n in notes)
          if (gone.contains(n.kind)) n,
    ].length;
    if (lost > 0 && !await _confirmDelete(L10n.of(context).drumSoundsRemoveAsk(lost))) {
      return;
    }
    if (!mounted) return;
    _pushUndo();
    setState(() {
      for (final s in _sections) {
        final t = s.tracks[id];
        if (t == null) continue;
        t.drumKinds = List.of(next);
        t.drumNotes.removeWhere((n) => gone.contains(n.kind));
      }
    });
  }

  /// The rows of the active drum / sample pad track, top first. A sample
  /// pad track that was never given rows of its own has its section's six
  /// pads.
  List<String> get _beatKinds => [
    for (final s in drumSpecsFor(
      _activeTrack.drumKinds ??
          (_activeType == 'beatDec' ? _fillKinds : _meta.drumKinds),
    ))
      s.kind,
  ];

  // ── ui-010 C: the sample pad's pads ──
  /// [next], and after it every sound that has notes somewhere in the song
  /// but no pad (an old song whose sections had different pads): its row
  /// stays, so no note goes out of sight.
  List<String> _withStrayPadKinds(List<String> next, {Set<String> gone = const {}}) {
    final out = List.of(next);
    for (final s in _sections) {
      for (final n in s.tracks[_activeId]?.drumNotes ?? const <DrumNote>[]) {
        if (!out.contains(n.kind) && !gone.contains(n.kind)) out.add(n.kind);
      }
    }
    return out;
  }

  /// The pad with [from] gets the sound [to], in every section; the notes
  /// put in with that pad follow. Called inside the window's one undo step.
  void _swapPadKind(String from, String to) {
    final id = _activeId;
    final next = _withStrayPadKinds(
      [for (final k in _beatKinds) k == from ? to : k],
      gone: {from},
    );
    setState(() {
      // linked sections share one track: remap each list of notes once
      final done = <List<DrumNote>>[];
      for (final s in _sections) {
        final t = s.tracks[id];
        if (t == null) continue;
        t.drumKinds = List.of(next);
        if (done.any((l) => identical(l, t.drumNotes))) continue;
        done.add(t.drumNotes);
        final remapped = remapDrumKind(t.drumNotes, from, to);
        t.drumNotes
          ..clear()
          ..addAll(remapped);
      }
    });
    if (_songSection != null) _reflattenSong();
  }

  /// The "sound" button of a pad: the pad sound window. Every sound picked
  /// while it is open is ONE undo step.
  Future<void> _openPadSound(String kind, String side) async {
    if (_songSection != null || _viewLocked || !_padTrack) return;
    final rows = _beatKinds;
    if (!rows.contains(kind)) return;
    final hands = DrumHands.of(rows, samplePad: true);
    final slot = hands.slotOf(kind, leftHand: side == 'L');
    // ui-022 part 2, E: a phone has no play keys: the pad's hand and place
    String phoneName() {
      final l = L10n.of(context);
      final left = side == 'L';
      final n = (left ? hands.left : hands.right).indexOf(kind) + 1;
      return left ? l.phonePadLeft(n) : l.phonePadRight(n);
    }

    final keys = instrumentKeys(
      kDrumHandsGroup,
      LoopPrefs.instance.keyboardBindings.value[kDrumHandsGroup],
    );
    final track = _activeId;
    var now = kind;
    var pushed = false;
    final remove = await showPadSoundDialog(
      context,
      phone: !_desktop,
      keyLabel:
          !_desktop || !InputKind.instance.keys
              ? phoneName()
              : slot == null
              ? ''
              : instrumentKeyLabel(keys[slot]),
      current: kind,
      others: {
        for (final k in rows)
          if (k != kind) k,
      },
      canRemove: rows.length > 1,
      songSounds: _usedPadSounds,
      onListen: (sound) {
        if (!mounted || track != _activeId) return;
        _audio.playDrum(sound, channel: _meta.channel, vol: _vol[_activeId] ?? 1);
      },
      onBeforeRecord: () {
        if (_playing) _stopAll();
      },
      soundInUse: _padSoundInUse,
      onReplaced: (from, to) {
        if (!mounted) return;
        final id = mySoundIdOf(to);
        _padSounds[id] = MySoundLibrary.instance.byId(id)?.name ?? '?';
        if (_usesPadSound(mySoundIdOf(from))) {
          if (!pushed) {
            _pushUndo();
            pushed = true;
          }
          _replacePadSound(from, to);
          if (now == from) now = to;
        }
        _syncPadSounds();
      },
      onPick: (next) {
        if (!mounted || track != _activeId || _viewLocked) return;
        if (isMySoundKind(next)) {
          // the song remembers the sound by name, whatever the library does
          final id = mySoundIdOf(next);
          _padSounds[id] = MySoundLibrary.instance.byId(id)?.name ?? _padSounds[id] ?? '?';
          _syncPadSounds();
        }
        _audio.playDrum(next, channel: _meta.channel, vol: _vol[_activeId] ?? 1);
        if (next == now) return;
        if (!pushed) {
          _pushUndo();
          pushed = true;
        }
        _swapPadKind(now, next);
        now = next;
      },
    );
    if (!remove || !mounted || track != _activeId) return;
    await _setDrumKinds(
      _withStrayPadKinds(
        [
          for (final k in _beatKinds)
            if (k != now) k,
        ],
        gone: {now},
      ),
    );
  }

  /// "+ pad": one more pad, with the first built-in sound no pad has yet;
  /// its sound window opens so another can be picked.
  Future<void> _addPad() async {
    if (_songSection != null || _viewLocked || !_padTrack) return;
    final rows = _beatKinds;
    if (rows.length >= kDrumRowsMax) return;
    final kind = kPadSoundKinds.where((k) => !rows.contains(k)).firstOrNull;
    if (kind == null) return;
    await _setDrumKinds(_withStrayPadKinds([...rows, kind]));
    if (!mounted || !_beatKinds.contains(kind)) return;
    final hands = DrumHands.of(_beatKinds, samplePad: true);
    await _openPadSound(kind, hands.left.contains(kind) ? 'L' : 'R');
  }

  /// ui-010 B.3: the drum screen's play keys, for the pads that are there.
  void _openDrumKeys() {
    final l = L10n.of(context);
    final hands = DrumHands.of(_beatKinds, samplePad: _padDesk);
    List<(int, String)> pads(List<String> kinds, bool left) => [
      for (final kind in kinds)
        if (hands.slotOf(kind, leftHand: left) case final slot?) (slot, drumLabel(l, kind)),
    ];
    showDrumKeysDialog(context, left: pads(hands.left, true), right: pads(hands.right, false));
  }

  /// The tool row's right end (ui-009 D, E): for a pitched grid "키 밖 음
  /// N개" and the "Key" button (its popover holds "only notes in the key" and
  /// "snap to the key"), then the primary "허밍".
  List<Widget> _toolRowEnd() {
    final l = L10n.of(context);
    final prefs = LoopPrefs.instance;
    final pitchedGrid = _isPitched && _inputMode == 'grid';
    final hasKey = _keyHighlight != null;
    final outside = pitchedGrid && hasKey && prefs.gridInKeyOnly.value ? _outOfKeyCount : 0;
    if (_guitarDesk) {
      // ui-010 E-3: the device settings on the sound side, "delete" on the
      // record side
      if (_guitarSoundView) {
        return [
          const SizedBox(width: 8),
          _vocalTool('guitar-device', LtIcons.settings, l.guitarDevice, () => _guitarSettingsRequest.value++),
        ];
      }
      final can = _activeTrack.effectiveClips.isNotEmpty && !_guitarTaking && _songSection == null;
      return [
        const SizedBox(width: 8),
        _vocalTool('guitar-clear', LtIcons.delete, l.ltVocalClear, can ? _clearVocalTake : null, color: LT.danger),
      ];
    }
    if (_vocalSoundView) {
      // ui-010 E-2: the device settings (the microphone, the backing)
      return [
        const SizedBox(width: 8),
        _vocalTool('vocal-device', LtIcons.settings, l.vocalDevice, _vocalFxBusy ? null : () async {
          await showVocalDeviceDialog(context);
          if (mounted) setState(() {});
        }),
      ];
    }
    if (_vocalDesk) {
      // ui-010 E-1: "delete" of the take shown, at the right end
      final has = _vocalSong ? _songVocalPath != null : _activeTrack.effectiveClips.isNotEmpty;
      final can = has && _vocalTake == null && !_vocalStarting && _songSection == null;
      return [
        const SizedBox(width: 8),
        _vocalTool('vocal-clear', LtIcons.delete, l.ltVocalClear, can ? _clearVocalTake : null, color: LT.danger),
      ];
    }
    return [
      if (pitchedGrid) ...[
        const SizedBox(width: 8),
        if (outside > 0) ...[
          Text(
            l.gridOutOfKeyCount(outside),
            key: const ValueKey('grid-out-of-key-count'),
            style: LTType.inter(size: 11, weight: FontWeight.w700, color: LT.amber),
          ),
          const SizedBox(width: 6),
        ],
        ListenableBuilder(
          listenable: Listenable.merge([prefs.gridInKeyOnly, prefs.scaleSnap]),
          builder: (context, _) {
            final only = prefs.gridInKeyOnly.value, snap = prefs.scaleSnap.value;
            // chromatic: every note is in the key, nothing to switch
            final on = hasKey && (only || snap);
            final color = !hasKey ? LT.t3 : (on ? LT.lime : LT.t2);
            return MenuAnchor(
              controller: _gridKeyMenu,
              alignmentOffset: const Offset(-190, 6),
              style: const MenuStyle(
                backgroundColor: WidgetStatePropertyAll(LT.surface),
                side: WidgetStatePropertyAll(BorderSide(color: LT.border)),
                padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(LTRadius.card))),
                ),
              ),
              menuChildren: [
                SizedBox(
                  key: const ValueKey('grid-key-popover'),
                  width: 268,
                  child: Focus(
                    autofocus: true,
                    onKeyEvent: (_, event) {
                      if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
                        _gridKeyMenu.close();
                        return KeyEventResult.handled;
                      }
                      return KeyEventResult.ignored;
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _gridKeySwitch(
                          'grid-in-key-only',
                          l.gridKeyOnlyTitle,
                          l.gridKeyOnlyHint('$_keyRoot ${ltScaleLabel(l, _scale)}'),
                          only,
                          (v) => prefs.setGridInKeyOnly(v),
                        ),
                        _gridKeySwitch(
                          'grid-scale-snap',
                          l.gridKeySnapTitle,
                          l.gridKeySnapHint,
                          snap,
                          (v) => prefs.setScaleSnap(v),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              child: Tooltip(
                message: hasKey ? '' : l.gridKeyChromatic,
                child: Semantics(
                  button: true,
                  enabled: hasKey,
                  child: GestureDetector(
                    key: const ValueKey('grid-key'),
                    behavior: HitTestBehavior.opaque,
                    onTap:
                        !hasKey
                            ? null
                            : () => _gridKeyMenu.isOpen ? _gridKeyMenu.close() : _gridKeyMenu.open(),
                    child: Container(
                      height: 30,
                      padding: const EdgeInsets.only(left: 12, right: 6),
                      decoration: BoxDecoration(
                        color: LT.surface2,
                        borderRadius: BorderRadius.circular(LTRadius.pill),
                        border: Border.all(color: on ? LT.lime : LT.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l.gridKeyButton,
                            maxLines: 1,
                            style: LTType.inter(size: 12, weight: FontWeight.w700, color: color),
                          ),
                          Icon(Icons.expand_more, size: 16, color: color),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
      // (ui-029 E: with a keyboard)
      if (_beatDesk && InputKind.instance.keys) ...[
        const SizedBox(width: 8),
        // ui-010 B.3: the play keys window
        Opacity(
          opacity: _viewLocked ? .4 : 1,
          child: Semantics(
            button: true,
            enabled: !_viewLocked,
            child: GestureDetector(
              key: const ValueKey('drum-keys'),
              behavior: HitTestBehavior.opaque,
              onTap: _viewLocked ? null : _openDrumKeys,
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: LT.surface2,
                  borderRadius: BorderRadius.circular(LTRadius.pill),
                  border: Border.all(color: LT.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Ms(LtIcons.keyboard, size: 16, color: LT.t2),
                    const SizedBox(width: 6),
                    Text(
                      l.drumKeys,
                      maxLines: 1,
                      style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
      // ui-010 C: no hum / beatbox on the sample pad
      if (trackById(_activeType).kind != TrackKind.vocal && !_padDesk) ...[
        const SizedBox(width: 8),
        Tooltip(
          message: withShortcut(context, _drumDesk ? l.beatboxTitle : l.humPrimary, DesktopShortcutId.hum),
          child: GestureDetector(
            key: const ValueKey('desktop-hum'),
            behavior: HitTestBehavior.opaque,
            onTap: _openHum,
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: LT.lime,
                borderRadius: BorderRadius.circular(LTRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Ms(LtIcons.mic, size: 16, color: LT.bg),
                  const SizedBox(width: 6),
                  // ui-009 D: "허밍" (the tooltip keeps the full name);
                  // ui-010 B.5: "비트박스" on the drum screen
                  Text(
                    _drumDesk ? l.beatbox : l.gridHum,
                    maxLines: 1,
                    style: LTType.inter(size: 12, weight: FontWeight.w800, color: LT.bg),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ];
  }

  // ── ui-001 stage 4: inspector and tool row (desktop) ──

  /// Selection changed (another set, not only another size): Notes tab for a
  /// new selection, Track tab when it is gone. A tab the user picked stays
  /// until the next such change; playback / rebuilds change nothing.
  void _gridChromeChanged() {
    final now = _gridChrome.selection;
    if (setEquals(now, _lastSelection)) return;
    _lastSelection = now;
    final next = now.isEmpty ? InspectorTab.track : InspectorTab.notes;
    if (mounted && next != _inspectorTab) setState(() => _inspectorTab = next);
  }

  bool get _wideInspector => MediaQuery.sizeOf(context).width >= 1100;

  /// Ctrl/Cmd+I, the collapse button, the 40 px bar. Wide windows dock it
  /// (saved in LoopPrefs); narrow ones open it over the editor for now.
  void _toggleInspector({bool? open}) {
    if (!_desktop) return;
    if (_wideInspector) {
      final v = open ?? !LoopPrefs.instance.inspectorOpen.value;
      if (v != LoopPrefs.instance.inspectorOpen.value) {
        LoopPrefs.instance.setInspectorOpen(v);
      }
    } else {
      setState(() => _inspectorOverlay = open ?? !_inspectorOverlay);
    }
  }

  /// Below the top bar and optional edit timeline: the body and inspector.
  /// The body
  /// always stays the Stack > Row > Expanded > Column > Expanded child, so
  /// docking, collapsing or overlaying the inspector, or opening the mixer
  /// panel, never rebuilds the grid (selection, zoom, pan).
  Widget _firstTrackBubble() => Container(
    key: const ValueKey('first-track-hint'),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: LT.t1,
      borderRadius: BorderRadius.circular(LTRadius.chip),
    ),
    child: Text(
      LayoutMode.touch ? L10n.of(context).firstTrackHintTouch : L10n.of(context).firstTrackHint,
      style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.bg),
    ),
  );

  /// ui-006 D: "no tracks yet" in the middle of the arrange view: the same
  /// cards as the add-track window, and a way in by humming.
  Widget _noTracksBody() {
    final l = L10n.of(context);
    final locked = _viewLocked || _songSection != null;
    return Center(
      key: const ValueKey('no-tracks'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 660),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.noTracksTitle, textAlign: TextAlign.center, style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.t1)),
              const SizedBox(height: 6),
              Text(l.noTracksHint, textAlign: TextAlign.center, style: LTType.inter(size: 12, color: LT.t2)),
              const SizedBox(height: 18),
              IgnorePointer(
                ignoring: locked,
                child: TrackKindCards(onPick: _addTrack),
              ),
              const SizedBox(height: 10),
              TextButton(
                key: const ValueKey('no-tracks-hum'),
                onPressed:
                    locked
                        ? null
                        : () {
                          _addTrack('melody');
                          _openHum();
                        },
                child: Text(l.noTracksHum, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.lime)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _desktopWorkspace(bool pitched) {
    final body =
        _noTracks
            ? _noTracksBody()
            : _arrangeView
            // ui-008 F.6: the hint line is the track rows' tooltip now
            ? _timelinePanel()
            : Column(
              children: [
                _desktopToolRow(pitched),
                Expanded(child: _surfacePanel()),
              ],
            );
    final wide = _wideInspector;
    final docked = wide && LoopPrefs.instance.inspectorOpen.value;
    final overlay = !wide && _inspectorOverlay;
    return Stack(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ui-007 G: the mixer panel docks under the work area, left of
            // the inspector. [body] keeps its place in the Column, so opening
            // the panel never rebuilds the grid's state.
            Expanded(
              child: Column(
                children: [
                  Expanded(child: body),
                  if (_mixerOpen) _mixerPanel(),
                ],
              ),
            ),
            if (docked) _inspectorPanel(overlay: false) else _inspectorBar(),
          ],
        ),
        if (overlay)
          Positioned(
            top: 0,
            right: 0,
            bottom: 0,
            child: _inspectorPanel(overlay: true),
          ),
      ],
    );
  }

  /// The track list's height range (px) over [base] px of room shared with
  /// the editor: from one track row up to every track in view (ui-009 A: the
  /// rows are 26 px, so more room would only be empty), but never into the
  /// editor's share: a quarter of the [window]'s height (and
  /// [_kEditGridMinPx]). [docked] px under the editor (ui-007: the open mixer
  /// panel) are kept on top of that, so the list gives way first.
  static ({double lo, double hi}) editTimelineLimits(
    double base, {
    required double window,
    required int tracks,
    TextScaler scaler = TextScaler.noScaling,
    double docked = 0,
  }) {
    final editor =
        math.max(_kEditGridMinPx, window * _kEditGridMinShare) + docked;
    final room = math.max(0.0, base - editor);
    final hi = math.min(room, editTrackListHeight(math.max(1, tracks), scaler));
    return (lo: math.min(editTrackListHeight(1, scaler), hi), hi: hi);
  }

  /// The track list's height before the first drag: every track in view.
  static double editTimelineDefault(
    double base, {
    required int tracks,
    TextScaler scaler = TextScaler.noScaling,
  }) => editTrackListHeight(math.max(1, tracks), scaler);

  Widget _desktopEditWorkspace(bool pitched) => LayoutBuilder(
    builder: (context, constraints) {
      final base = math.max(
        1.0,
        constraints.maxHeight -
            TimelineMinimap.height -
            DesktopSplitHandle.height,
      );
      final scaler = MediaQuery.textScalerOf(context);
      final limits = editTimelineLimits(
        base,
        window: MediaQuery.sizeOf(context).height,
        tracks: _orderedMetas(_songSection ?? _sec).length,
        scaler: scaler,
        docked: _mixerOpen ? DesktopMixerPanel.height : 0,
      );
      final initial = editTimelineDefault(
        base,
        tracks: _orderedMetas(_songSection ?? _sec).length,
        scaler: scaler,
      );
      final share = _editTimelineShare;
      // ui-009 B: folded = only the minimap row and the handle
      final folded = _tracksFolded;
      final timelineHeight =
          folded
              ? 0.0
              : (share == null ? initial : share * base).clamp(
                limits.lo,
                limits.hi,
              );
      final l = L10n.of(context);
      return Column(
        children: [
          // ui-009 A: the thin list's header has no room for the Solo
          // controls, so the minimap row carries them
          _minimap(soloHeader: true),
          if (timelineHeight > 0)
            SizedBox(
              key: const ValueKey('edit-timeline'),
              height: timelineHeight,
              child: ClipAtMinHeight(
                minHeight: editTrackListHeight(1, scaler),
                child: _timelinePanel(),
              ),
            ),
          DesktopSplitHandle(
            folded: folded,
            // (folded, a drag opens the list; open, it needs room to move)
            resizable: folded || limits.hi - limits.lo >= 1,
            foldTooltip: folded ? l.editTracksUnfold : l.editTracksFold,
            onFold:
                _viewLocked
                    ? null
                    : () => _setTracksFolded(!folded),
            // Each move adds to the shown height (so the boundary moves
            // 1:1 with the pointer and, at a limit, turns back with the
            // first move the other way); the timeline gains what the grid
            // loses.
            onDelta: (dy) => setState(() {
              if (folded) {
                // dragging the handle down opens the list again
                if (dy > 0) {
                  _editTimelineShare = limits.lo / base;
                  _setTracksFolded(false);
                }
                return;
              }
              // from the live value: several moves can arrive in one frame
              final from = ((_editTimelineShare ?? initial / base) * base)
                  .clamp(limits.lo, limits.hi);
              final next = (from + dy).clamp(limits.lo, limits.hi);
              _editTimelineShare = next / base;
            }),
            onReset: () => setState(() => _editTimelineShare = null),
          ),
          Expanded(child: _desktopWorkspace(pitched)),
        ],
      );
    },
  );

  Widget _inspectorPanel({required bool overlay}) => DesktopInspector(
    tab: _inspectorTab,
    onTab: (t) => setState(() => _inspectorTab = t),
    trackTab: _trackTab(),
    chrome: _gridChrome,
    notesAvailable: _editView && !_guitarInput,
    onInstrument: _guitarInput && _songSection == null ? _openGuitarBoard : null,
    onCollapse: () => _toggleInspector(open: false),
    overlay: overlay,
  );

  Widget _inspectorBar() => ListenableBuilder(
    listenable: _gridChrome,
    builder:
        (context, _) => InspectorBar(
          notesAvailable: _editView && !_guitarInput,
    onInstrument: _guitarInput && _songSection == null ? _openGuitarBoard : null,
          notesCount: _gridChrome.selection.length,
          onOpen: (t) {
            setState(() => _inspectorTab = t);
            _toggleInspector(open: true);
          },
        ),
  );

  /// Track tab: the same state and handlers as the mixers (volume, Pan,
  /// Solo, mute), the instrument / groove sheets, the hum modal, the section
  /// MIDI import and Clear track; the octave stepper of the old header.
  Widget _trackTab() {
    final l = L10n.of(context);
    // ui-006 D: no track to show the settings of
    if (_noTracks) {
      return Padding(
        key: const ValueKey('inspector-no-tracks'),
        padding: const EdgeInsets.all(16),
        child: Text(l.noTracksInspector, style: LTType.inter(size: 12, color: LT.t3)),
      );
    }
    final meta = _meta;
    final id = _activeId;
    final data = _activeTrack;
    final count = switch (meta.kind) {
      TrackKind.drums => data.drumNotes.length,
      TrackKind.vocal => data.effectiveClips.length,
      _ => data.pitchNotes.length,
    };
    final hasInstrument =
        meta.kind == TrackKind.pitched ||
        meta.kind == TrackKind.bass ||
        meta.kind == TrackKind.drums;
    final editing = _songSection == null;
    // a recorded track (vocal, instrument recording): a take, not notes
    final recorded = meta.kind == TrackKind.vocal;
    return InspectorTrackPanel(
      key: ValueKey('inspector-track-$id'),
      meta: meta,
      name: _trackDisplayNames[id] ?? data.label ?? meta.label,
      // ui-011 A: the pencil renames in place (the track row's rule and lock)
      onRename: _songSection != null || _viewLocked || _guided ? null : (name) => _renameTrack(id, name),
      summary:
          !recorded
              ? l.inspectorSummary(count, _bars)
              : count > 0
              ? l.inspectorHasTake(_bars)
              : l.inspectorNoTake,
      // ui-010 D-3: a sample pad track's "my sounds" library
      mySounds: _padDesk ? l.mySoundCount(MySoundLibrary.instance.sounds.length) : null,
      onMySounds: _padDesk && _songSection == null && !_viewLocked ? _openMySounds : null,
      instrumentLabel: meta.kind == TrackKind.drums ? l.inspectorDrumKit : null,
      instrument:
          hasInstrument
              ? instrumentLabel(
                _activeType,
                _instruments[_instrumentTargetId] ?? meta.defaultProgram,
              )
              : null,
      onInstrument: hasInstrument ? _openInstrument : null,
      octave: _isPitched ? _octaveStepper() : null,
      volume: _vol[id] ?? 0.85,
      onVolume: _setVol,
      pan: _pan[id] ?? 0,
      onPan: _setPan,
      onPanReset: _resetPan,
      muted: _mutes[id] ?? false,
      // a recorded track has no notes to import
      onMidiImport: editing && !recorded ? () => _importMidiSection(_activeIdx) : null,
      onClear: _clearTrack,
      clearLabel: recorded ? l.inspectorClearTake : null,
    );
  }

  /// The desktop edit view's 40 px tool row: Pads | Grid, then the grid's own
  /// tools (or the pad-mode chord / power toggles and note range), and (stage
  /// 5) "키 안의 음만" and the primary "허밍으로 넣기" at the end. Instrument and
  /// octave moved to the Track tab.
  Widget _desktopToolRow(bool pitched) {
    return SizedBox(
      key: const ValueKey('desktop-tool-row'),
      // (ui-029 B: 44 on a tablet; a press anywhere in the row's height
      // reaches the tool at that place)
      height: touchSize(40),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: TouchBand(child: Row(
          children: [
            if (_hasInputToggle) ...[
              _inputToggle(),
              Container(
                width: 1,
                height: 20,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: LT.border,
              ),
            ],
            Expanded(
              child: ListenableBuilder(
                listenable: _gridChrome,
                builder: (context, _) {
                  final grid =
                      _inputMode == 'grid' ? _gridChrome.content : null;
                  final items = <Widget>[
                    if (_vocalDesk)
                      ..._vocalTools()
                    else if (_guitarDesk)
                      ..._guitarTools()
                    else if (grid != null)
                      ...grid.tools()
                    else ...[
                      if (_meta.group == 'melody' && _inputMode == 'pads') ...[
                        _chordToggle(),
                        const SizedBox(width: 6),
                        _powerToggle(),
                        const SizedBox(width: 6),
                      ],
                      if (pitched && _inputMode == 'pads') _rangeReadout(),
                    ],
                  ];
                  // keys a focused grid tool leaves unused reach the grid
                  return GridChromeKeys(
                    content: grid,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: items),
                    ),
                  );
                },
              ),
            ),
            // ui-001 stage 5: in-key toggle and the primary hum button
            ..._toolRowEnd(),
          ],
        )),
      ),
    );
  }

  // ── ui-001 stage 3: arrange / edit view (desktop) ──

  void _setDesktopView(String view) {
    if (!_desktop || _viewLocked || _guided) return;
    // ui-006 D: nothing to edit while the song has no tracks
    if (_noTracks && view == LoopPrefs.kDesktopViewEdit) return;
    if (LoopPrefs.instance.desktopView.value == view) return;
    // The focused surface (piano roll, drum grid) is about to go: keep Tab /
    // Enter / Space with the editor's commands, never a hidden widget.
    _commandsFocus.requestFocus();
    LoopPrefs.instance.setDesktopView(view);
  }

  void _toggleDesktopView() => _setDesktopView(
    _arrangeView ? LoopPrefs.kDesktopViewEdit : LoopPrefs.kDesktopViewArrange,
  );

  /// Arrange view: double-click / Enter on a track = edit that track.
  void _openTrackEditor(String id) {
    if (!_desktop || _viewLocked || _guided) return;
    HardwareKeyboard.instance.removeHandler(_firstTrackHintKey);
    setState(() {
      _activeId = id;
      _firstTrackHint = false;
    });
    _setDesktopView(LoopPrefs.kDesktopViewEdit);
  }

  /// Minimap click: the clicked section instance (switching section first
  /// when needed), then the step inside it.
  void _minimapSeek(int section, int repeat, double local) {
    if (section != _activeIdx) {
      if (_viewLocked) return;
      _switchSection(section);
    }
    setState(() => _minimapRepeat = repeat);
    _seekTo(local);
  }

  /// Note / clip spans of track [m] in section [s] (section steps).
  List<(double, double)> _minimapSpans(Section s, TrackMeta m) {
    final data = s.tracks[m.id];
    if (data == null) return const [];
    final steps = stepsForBars(s.bars);
    return switch (m.kind) {
      TrackKind.drums => [
        for (final n in data.drumNotes)
          (
            n.step + n.offsetSteps,
            n.step + n.offsetSteps + (n.durationSteps ?? 1),
          ),
      ],
      TrackKind.vocal => [
        for (final c in data.effectiveClips)
          (
            c.startStep.toDouble(),
            (c.durSteps > 0 ? c.startStep + c.durSteps : steps).toDouble(),
          ),
      ],
      _ => [
        for (final n in data.pitchNotes) (n.startSteps, n.endSteps),
      ],
    };
  }

  final GlobalKey _minimapKey = GlobalKey(debugLabel: 'minimap');

  /// ui-009 B.4: with the track list folded away, the "editing ..." chip
  /// opens the tracks to choose from, under the chip.
  Future<void> _pickTrack() async {
    final box = _minimapKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final at = box.localToGlobal(Offset(16, box.size.height), ancestor: overlay);
    final names = _trackDisplayNames;
    final metas = _orderedMetas(_sec);
    final id = await showMenu<String>(
      context: context,
      color: LT.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LTRadius.control),
        side: const BorderSide(color: LT.border),
      ),
      position: RelativeRect.fromLTRB(at.dx, at.dy, overlay.size.width - at.dx, 0),
      constraints: const BoxConstraints(minWidth: 232, maxWidth: 300),
      items: [
        for (final m in metas)
          PopupMenuItem<String>(
            key: ValueKey('edit-track-pick-${m.id}'),
            value: m.id,
            height: 36,
            child: Row(
              children: [
                Ms(m.icon, size: 16, color: m.color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    names[m.id] ?? m.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(
                      size: 13,
                      weight: m.id == _activeId ? FontWeight.w800 : FontWeight.w600,
                      color: m.id == _activeId ? LT.lime : LT.t1,
                    ),
                  ),
                ),
                if (m.kind != TrackKind.vocal)
                  Text(
                    instrumentLabel(
                      m.kind == TrackKind.drums ? 'drums' : 'melody',
                      _instruments[m.id] ?? m.defaultProgram,
                    ),
                    maxLines: 1,
                    style: LTType.inter(size: 11, color: LT.t3),
                  ),
              ],
            ),
          ),
      ],
    );
    if (id == null || !mounted || id == _activeId) return;
    setState(() => _activeId = id);
  }

  Widget _minimap({bool soloHeader = true}) {
    final l = L10n.of(context);
    final tracks = _orderedMetas(_sec);
    // ui-008 F: the same name as the track's row
    final name = _trackDisplayNames[_activeId] ?? _activeTrack.label ?? _meta.label;
    // ui-009 B.4: folded = the chip chooses the track instead of leaving
    final folded = _editView && _tracksFolded;
    return Padding(
      key: _minimapKey,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TimelineMinimap(
        sections: [
          for (final s in _sections)
            MinimapSection(
              name: s.name,
              steps: stepsForBars(s.bars),
              repeats: s.repeats,
              rows: [for (final m in tracks) _minimapSpans(s, m)],
            ),
        ],
        rowColors: [for (final m in tracks) m.color],
        activeIdx: _activeIdx,
        activeRepeat: _minimapRepeat.clamp(0, math.max(0, _sec.repeats - 1)),
        songMode: _songSection != null,
        playStep: _playStep,
        link: _rollView,
        label: l.minimapEditing(name),
        tooltip:
            _viewLocked
                ? l.viewLocked
                : folded
                ? l.editTrackPick
                : withShortcut(context, l.minimapToArrange, DesktopShortcutId.viewToggle),
        overviewTooltip: LayoutMode.touch ? l.minimapOverviewTooltipTouch : l.minimapOverviewTooltip,
        icon: _meta.icon,
        color: _meta.color,
        onArrange:
            _viewLocked
                ? null
                : folded
                ? _pickTrack
                : () => _setDesktopView(LoopPrefs.kDesktopViewArrange),
        onSeek: _songSection != null ? null : _minimapSeek,
        canSwitch: !_viewLocked,
        // ui-001 stage 2's Solo controls stay reachable in the edit view
        soloHeader: soloHeader && _solos.isNotEmpty ? _soloHeader() : null,
      ),
    );
  }

  // ── ui-008 F: track names and the track row menu (desktop) ────────
  /// Track id -> the name the user typed (song-wide; saved as
  /// `Song.trackNames`). A track without one reads as its kind.
  late final Map<String, String> _trackNames = Map.of(widget.song.trackNames);

  /// The track being renamed in place on its row.
  final ValueNotifier<String?> _trackRenaming = ValueNotifier<String?>(null);

  // ── ui-010 D: the recorded sounds this song's sample pads play ────
  /// Sound id -> name (saved as `Song.padSounds`). An entry stays for the
  /// whole editing session (an undo may bring its pad back); only the
  /// sounds a track still uses are saved.
  late final Map<String, String> _padSounds = Map.of(widget.song.padSounds);

  bool _usesPadSound(String id) {
    final kind = mySoundKind(id);
    for (final s in _sections) {
      for (final t in s.tracks.values) {
        if ((t.drumKinds?.contains(kind) ?? false) || t.drumNotes.any((n) => n.kind == kind)) {
          return true;
        }
      }
    }
    return false;
  }

  /// The recorded sounds this song uses (id -> name).
  Map<String, String> get _usedPadSounds => {
    for (final e in _padSounds.entries)
      if (_usesPadSound(e.key)) e.key: e.value,
  };

  /// ui-022 C: pad [kind] plays a recorded sound whose file is not on this
  /// device (the song came without it): the pad stays silent.
  bool _padSoundAbsent(String kind) =>
      isMySoundKind(kind) && !MySoundLibrary.instance.hasFile(mySoundIdOf(kind));

  /// ui-022 C (phone): said once when the song opens, when some of the
  /// recorded sounds its pads use are not on this device.
  void _noticeAbsentPadSounds() {
    if (!mounted || _desktop) return;
    final n = _usedPadSounds.keys.where((id) => _padSoundAbsent(mySoundKind(id))).length;
    if (n == 0) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const ValueKey('pad-sounds-absent-notice'),
        content: Text(L10n.of(context).phoneMySoundAbsentCount(n)),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  /// Tell the screen the names and the live kit the sounds it may have to
  /// play: this song's and the library's.
  void _syncPadSounds() {
    PadSoundNames.learn({
      for (final e in _padSounds.entries) mySoundKind(e.key): e.value,
    });
    MySoundKit.instance.setSounds([
      ..._padSounds.keys,
      for (final s in MySoundLibrary.instance.sounds) s.id,
    ]);
  }

  void _padLibraryChanged() {
    // a sound the library lists reads by the library's name (it may have
    // been renamed there)
    for (final s in MySoundLibrary.instance.sounds) {
      if (_padSounds.containsKey(s.id)) _padSounds[s.id] = s.name;
    }
    _syncPadSounds();
    if (mounted) setState(() {});
  }

  /// ui-010 D-3: the "my sounds" library window (the Track tab's row).
  Future<void> _openMySounds() async {
    if (_songSection != null || _viewLocked || !_padTrack) return;
    final track = _activeId;
    var pushed = false;
    await showMySoundLibraryDialog(
      context,
      phone: !_desktop,
      songSounds: _usedPadSounds,
      onListen: (sound) {
        if (!mounted || track != _activeId) return;
        _audio.playDrum(sound, channel: _meta.channel, vol: _vol[_activeId] ?? 1);
      },
      onBeforeRecord: () {
        if (_playing) _stopAll();
      },
      soundInUse: _padSoundInUse,
      onReplaced: (from, to) {
        if (!mounted) return;
        final id = mySoundIdOf(to);
        _padSounds[id] = MySoundLibrary.instance.byId(id)?.name ?? '?';
        if (_usesPadSound(mySoundIdOf(from))) {
          if (!pushed) {
            _pushUndo();
            pushed = true;
          }
          _replacePadSound(from, to);
        }
        _syncPadSounds();
      },
    );
  }

  /// A song still plays recorded sound [id]: this one (even if only its
  /// undo history: an entry stays for the session) or another in the library.
  bool _padSoundInUse(String id) =>
      _padSounds.containsKey(id) ||
      context.read<LoopStore>().songs.any(
        (s) => s.id != widget.song.id && s.padSounds.containsKey(id),
      );

  /// Every pad and note of this song that has the sound [from] gets [to]
  /// ("change it again" made a new sound of it), on every track.
  void _replacePadSound(String from, String to) {
    setState(() {
      final done = <List<DrumNote>>[];
      for (final s in _sections) {
        for (final t in s.tracks.values) {
          final kinds = t.drumKinds;
          if (kinds != null && kinds.contains(from)) {
            t.drumKinds = [for (final k in kinds) k == from ? to : k];
          }
          if (done.any((l) => identical(l, t.drumNotes))) continue;
          done.add(t.drumNotes);
          if (!t.drumNotes.any((n) => n.kind == from)) continue;
          final remapped = remapDrumKind(t.drumNotes, from, to);
          t.drumNotes
            ..clear()
            ..addAll(remapped);
        }
      }
    });
    if (_songSection != null) _reflattenSong();
  }

  /// Track id -> the shown name, numbered in track-list order.
  Map<String, String> get _trackDisplayNames {
    final l = L10n.of(context);
    return trackDisplayNames(
      _orderedMetas(_sec),
      _trackNames,
      (kind) => trackKindLabel(l, kind),
    );
  }

  bool _isGuitarTrack(String id) =>
      id.startsWith('${kGuitarInputTrack.id}_x');

  TrackRowTools _trackRowTools() => TrackRowTools(
    names: _trackDisplayNames,
    renaming: _trackRenaming,
    hint: LayoutMode.touch ? L10n.of(context).trackRowHintTouch : L10n.of(context).trackRowHint,
    locked: _songSection != null || _viewLocked,
    onRename: _renameTrack,
    hasInstrument:
        (id) =>
            trackById(_typeOf(id)).kind != TrackKind.vocal ||
            (Platform.isWindows && _isGuitarTrack(id)),
    onInstrument: (id) {
      setState(() => _activeId = id);
      if (_isGuitarTrack(id)) {
        _openGuitarBoard();
      } else {
        _openInstrument();
      }
    },
    onDuplicate: _duplicateTrack,
    onClear: (id) {
      setState(() => _activeId = id);
      _clearTrack();
    },
    onDelete: _deleteTrackAsk,
  );

  /// A blank [name] removes the custom name (the kind's name shows again).
  void _renameTrack(String id, String name) {
    // (the inspector's name field hands its text over a frame after it goes:
    // by then the editor itself may have been closed)
    if (!mounted) return;
    final next = name.trim();
    if ((_trackNames[id] ?? '') == next) return;
    _pushUndo();
    setState(() {
      if (next.isEmpty) {
        _trackNames.remove(id);
      } else {
        _trackNames[id] = next;
      }
    });
  }

  /// F2: rename the selected track on its row.
  void _renameActiveTrack() {
    if (_guided || _viewLocked || _songSection != null) return;
    if (_orderedMetas(_sec).any((m) => m.id == _activeId)) {
      _trackRenaming.value = _activeId;
    }
  }

  bool _trackHasContent(String id) => _sections.any((s) {
    final t = s.tracks[id];
    return t != null &&
        (t.pitchNotes.isNotEmpty ||
            t.drumNotes.isNotEmpty ||
            t.effectiveClips.isNotEmpty);
  });

  /// ui-008 F.4: a track with notes or clips is deleted only after a
  /// confirmation; an empty one at once. Undo brings either back.
  Future<void> _deleteTrackAsk(String id) async {
    if (_trackHasContent(id)) {
      final ok = await _confirmDelete(
        L10n.of(context).trackDeleteConfirm(_trackDisplayNames[id] ?? id),
      );
      if (!ok || !mounted) return;
    }
    _deleteTrack(id);
  }

  /// A new track of [type] would exceed the instrument channels.
  bool _extraLimitReached(String type) =>
      trackById(type).kind != TrackKind.vocal &&
      _sec.extras
              .where((e) => trackById(e.type).kind != TrackKind.vocal)
              .length >=
          kExtraPitchChannels.length;

  /// ui-008 F.4: a copy of track [id] right under it: every section's notes
  /// and clips (clips keep pointing at the same sound files), instrument,
  /// volume and pan. One undo step.
  void _duplicateTrack(String id) {
    if (_songSection != null || _viewLocked) return;
    final rows = _orderedMetas(_sec).map((m) => m.id).toList();
    final at = rows.indexOf(id);
    if (at < 0) return;
    final guitar = _isGuitarTrack(id);
    final type = guitar ? kGuitarInputTrack.id : _typeOf(id);
    if (_extraLimitReached(guitar ? kAudioTrack.id : type)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L10n.of(context).trackLimitReached)),
      );
      return;
    }
    _pushUndo();
    final copy = '${type}_x${DateTime.now().microsecondsSinceEpoch}';
    final custom = _trackNames[id];
    rows.insert(at + 1, copy);
    setState(() {
      // linked sections share one track map: copy into it once
      final done = Set<Map<String, TrackData>>.identity();
      for (final s in _sections) {
        s.extras.add(TrackRef(copy, guitar ? kAudioTrack.id : type));
        if (done.add(s.tracks)) {
          s.tracks[copy] = s.tracks[id]?.deepCopy() ?? TrackData();
        }
        s.order
          ..clear()
          ..addAll(rows);
      }
      if (_instruments[id] case final program?) _instruments[copy] = program;
      if (_vol[id] case final v?) _vol[copy] = v;
      if (_pan[id] case final p?) _pan[copy] = p;
      if (_trackGrooves[id] case final g?) _trackGrooves[copy] = g;
      if (_guitarPedals[id] case final pedals?) {
        _guitarPedals[copy] = GuitarPedalSettings.fromJson(pedals.toJson());
      }
      // a renamed track's copy says so; a default name is numbered by itself
      if (custom != null && custom.trim().isNotEmpty) {
        _trackNames[copy] = '${custom.trim()} 2';
      }
      _inputModes[copy] = _inputModes[id] ?? 'pads';
      _activeId = copy;
    });
    _invalidateVocalMix();
    _syncChannelRoles();
    _applyDrumKits();
    _applyPans();
  }

  String _nextSectionName() => String.fromCharCode(65 + _sections.length % 26);

  // Re-letter auto-named sections by position so the chips read A, B, C… left to
  // right after any add / duplicate / move / delete. Custom-renamed sections
  // (autoName == false) keep their name; their position letter is just skipped.
  // 2026-11-02: duplicates read "A #2" (section_names.dart).
  void _relabelSections() => relabelSections(_sections);

  // "+" → a brand-new EMPTY section (not a copy of the current one).
  // ui-008 B.5 (desktop): [afterActive] puts it right after the selected
  // section; phones append it, as before.
  void _addSection({bool afterActive = false}) {
    _pushUndo();
    if (_playing) _stopAll();
    final ns = Section(
      id: 'sec${DateTime.now().millisecondsSinceEpoch}',
      name: _nextSectionName(),
      bars: _bars,
      // the track set is song-wide (see _addTrack) — a new section gets every
      // added track too, so switching to it never dangles the active id.
      extras: [for (final e in _sec.extras) TrackRef(e.id, e.type)],
      order: [..._sec.order],
      removedBaseTracks: _sec.removedBaseTracks,
    );
    for (final e in ns.extras) {
      ns.tracks[e.id] = TrackData();
    }
    final at = afterActive ? _activeIdx + 1 : _sections.length;
    setState(() {
      _sections.insert(at, ns);
      _relabelSections();
      _activeIdx = at;
      _minimapRepeat = 0;
      _playStep.value = 0;
    });
  }

  // long-press → Duplicate: deep-copy a section in place (the old "+" behavior).
  // The copy keeps the name with " #2" (its family, section_names.dart).
  void _duplicateSection(int idx) {
    _pushUndo();
    if (_playing) _stopAll();
    final src = _sections[idx];
    src.family ??= src.id;
    final copy =
        src.deepCopy()
          ..id = 'sec${DateTime.now().millisecondsSinceEpoch}'
          ..linkId =
              null; // plain Duplicate is independent (AR-001)
    setState(() {
      _sections.insert(idx + 1, copy);
      _relabelSections();
      _activeIdx = idx + 1;
      _playStep.value = 0;
    });
  }

  /// AR-001 linked duplicate: a new section after [idx] sharing its content.
  void _duplicateSectionLinked(int idx) {
    if (_songSection != null) return;
    _pushUndo();
    if (_playing) _stopAll();
    final src = _sections[idx];
    src.family ??= src.id;
    final copy = duplicateLinked(
      src,
      'sec${DateTime.now().millisecondsSinceEpoch}',
    )..family = src.family;
    setState(() {
      _sections.insert(idx + 1, copy);
      _relink();
      _relabelSections();
      _activeIdx = idx + 1;
      _playStep.value = 0;
    });
  }

  /// AR-001 Make unique: [idx] keeps a copy of the current content and
  /// leaves its link group (its vocal clips still point at the same files).
  /// MIDI passage → a new unlinked section right after [idx]
  /// (docs/specs/midi-section-import.md). Tempo, key/scale, swing, existing
  /// instruments and mix stay as they are; one undo step covers the section
  /// and any new track (refs, empty lanes, program).
  Future<void> _importMidiSection(int idx) async {
    if (_songSection != null) return;
    final result = await pickMidiSection(
      context,
      target: MidiSectionTarget(
        sections: _sections,
        currentIdx: idx,
        instruments: _programMap,
        keyRoot: _keyRoot,
        scale: _scale,
        bpm: _bpm,
      ),
      picker: widget.midiFilePicker,
    );
    if (result == null || !mounted || _songSection != null) return;
    _pushUndo();
    if (_playing) _stopAll();
    setState(() {
      applyMidiSection(_sections, idx, result, _instruments);
      for (final e in result.newTracks) {
        _inputModes[e.id] = 'pads';
      }
      _activeIdx = idx + 1;
      _ensureActiveIdValid();
      _playStep.value = 0;
    });
    // new tracks take free channels (never an articulation voice's)
    _syncChannelRoles();
    if (result.newTracks.isNotEmpty) {
      _applyDrumKits();
      _applyPans();
    }
    _toast(
      L10n.of(context).midiSectionAdded(result.section.name, result.notes, result.skipped, result.outOfScale),
    );
  }

  void _makeUnique(int idx) {
    if (_sections[idx].linkId == null || _songSection != null) return;
    _pushUndo();
    if (_playing) _stopAll();
    setState(() {
      _sections[idx] = makeUnique(_sections[idx]);
      _relink();
      _relabelSections();
    });
  }

  void _relink() {
    final next = relinkSections(_sections);
    _sections
      ..clear()
      ..addAll(next);
  }

  // long-press → Move left/right (reorder); active follows the moved chip.
  void _moveSection(int idx, int dir) => _moveSectionTo(idx, idx + dir);

  /// Section [from] to position [to] (a chip dragged and dropped, or the
  /// menu's move left / right). Names follow the new order on the drop.
  void _moveSectionTo(int from, int to) {
    if (from == to || to < 0 || to >= _sections.length) return;
    _pushUndo();
    if (_playing) _stopAll();
    setState(() {
      final active = _sections[_activeIdx];
      final s = _sections.removeAt(from);
      _sections.insert(to, s);
      _relabelSections();
      _activeIdx = _sections.indexOf(active);
      _playStep.value = 0;
    });
  }

  void _deleteSection(int idx) {
    if (_sections.length <= 1) return;
    _pushUndo();
    if (_playing) _stopAll();
    setState(() {
      _sections.removeAt(idx);
      _relink(); // a group left with one section is no longer linked
      _relabelSections();
      _activeIdx = _activeIdx.clamp(0, _sections.length - 1);
      if (idx < _activeIdx || _activeIdx >= _sections.length) {
        _activeIdx = (_activeIdx - 1).clamp(0, _sections.length - 1);
      }
      _playStep.value = 0;
    });
  }

  // User typed a name → it's custom now, so _relabelSections leaves it alone.
  void _renameSection(int idx, String name) {
    _pushUndo(coalesce: true); // one undo entry per typing burst
    setState(() {
      _sections[idx]
        ..name = name
        ..autoName = false
        ..family = null; // a renamed copy is its own section now
    });
  }

  // long-press a section chip → Duplicate / Move left / Move right
  Future<void> _openSectionMenu(int idx) async {
    final l = L10n.of(context);
    await showLtModal(
      context,
      // desktop: the right-click menu is the main path and its English rows
      // (e.g. 'MIDI passage as new section') need a little more room
      width: _desktop ? 320 : 300,
      child: StatefulBuilder(
        builder:
            (context, setMenu) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l.ltEditorSectionMenuTitle(_sections[idx].name),
                  style: LTType.inter(
                    size: 15,
                    weight: FontWeight.w800,
                    color: LT.t1,
                  ),
                ),
                const SizedBox(height: 14),
                // ui-008 E: the arrange view's menu starts with Rename (in
                // place on the band) and has no move / repeat rows (the band
                // is dragged, the tools row repeats)
                if (_wholeSong)
                  _menuRow(
                    Icons.edit_outlined,
                    l.sectionMenuRename,
                    _viewLocked
                        ? null
                        : () {
                          Navigator.of(context).pop();
                          if (idx != _activeIdx) _switchSection(idx);
                          _sectionRenaming.value = idx;
                        },
                    key: const ValueKey('section-menu-rename'),
                  ),
                _menuRow(LtIcons.layers, l.projectOptionDuplicate, () {
                  Navigator.of(context).pop();
                  _duplicateSection(idx);
                }),
                _menuRow(
                  Icons.link,
                  L10n.of(context).sectionDuplicateLinked,
                  () {
                    Navigator.of(context).pop();
                    _duplicateSectionLinked(idx);
                  },
                  key: const ValueKey('section-dup-linked'),
                ),
                _menuRow(
                  Icons.library_music,
                  L10n.of(context).ltSongsImportMidi,
                  _songSection == null
                      ? () {
                        Navigator.of(context).pop();
                        _importMidiSection(idx);
                      }
                      : null,
                  key: const ValueKey('section-midi-import'),
                ),
                if (_sections[idx].linkId != null)
                  _menuRow(
                    Icons.link_off,
                    L10n.of(context).sectionMakeUnique,
                    () {
                      Navigator.of(context).pop();
                      _makeUnique(idx);
                    },
                    key: const ValueKey('section-make-unique'),
                  ),
                if (!_wholeSong)
                _menuRow(
                  LtIcons.arrowBack,
                  l.ltEditorMoveLeft,
                  idx > 0
                      ? () {
                        Navigator.of(context).pop();
                        _moveSection(idx, -1);
                      }
                      : null,
                ),
                if (!_wholeSong)
                _menuRow(
                  LtIcons.playArrow,
                  l.ltEditorMoveRight,
                  idx < _sections.length - 1
                      ? () {
                        Navigator.of(context).pop();
                        _moveSection(idx, 1);
                      }
                      : null,
                ),
                // ui-001 stage 2: the desktop section band has no inline
                // repeat stepper / delete ×, so they live here (and the wheel).
                if (_desktop) ...[
                  if (!_wholeSong) _menuRepeats(idx, setMenu),
                  _menuRow(
                    LtIcons.close,
                    l.bandDeleteSection,
                    _sections.length > 1
                        ? () {
                          Navigator.of(context).pop();
                          // ui-008 C.6: asks first when the section has notes
                          _deleteSectionAsk(idx);
                        }
                        : null,
                    key: const ValueKey('section-menu-delete'),
                  ),
                ],
              ],
            ),
      ),
    );
  }

  /// Section menu row (desktop): repeats − ×N + with the band's handler.
  Widget _menuRepeats(int idx, StateSetter setMenu) {
    final l = L10n.of(context);
    Widget step(String key, String glyph, int delta) => GestureDetector(
      key: ValueKey(key),
      onTap: () {
        _setRepeats(idx, _sections[idx].repeats + delta);
        setMenu(() {});
      },
      child: SizedBox(
        width: 36,
        height: 36,
        child: Center(
          child: Text(
            glyph,
            style: LTType.inter(size: 18, weight: FontWeight.w700),
          ),
        ),
      ),
    );
    return Container(
      height: 48,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: LT.surface2,
        borderRadius: BorderRadius.circular(LTRadius.control),
        border: Border.all(color: LT.border),
      ),
      child: Row(
        children: [
          const Ms(LtIcons.repeat, size: 18, color: LT.t2),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l.bandRepeats,
              style: LTType.inter(size: 14, weight: FontWeight.w600),
            ),
          ),
          step('section-menu-repeats-minus', '−', -1),
          SizedBox(
            width: 32,
            child: Text(
              '×${_sections[idx].repeats}',
              key: const ValueKey('section-menu-repeats'),
              textAlign: TextAlign.center,
              style: LTType.mono(size: 13, weight: FontWeight.w700, color: LT.t1),
            ),
          ),
          step('section-menu-repeats-plus', '+', 1),
        ],
      ),
    );
  }

  // ── ui-008 B, C: the arrange view's section band and tools ────────
  /// The section being renamed in place on the band (the tools' Name button
  /// and the section menu start it).
  final ValueNotifier<int?> _sectionRenaming = ValueNotifier<int?>(null);

  /// A structural section change in the arrange view leaves the whole-song
  /// preview first (the preview plays a flattened copy).
  void _leaveSongPreview() {
    if (_songSection != null) _stopAll();
  }

  Widget _songSectionBand(TimelineView view) => SongSectionBand(
    sections: _sections,
    spans: _songSpans,
    view: view,
    activeIdx: _activeIdx,
    locked: _viewLocked,
    renaming: _sectionRenaming,
    onSwitch: _switchSection,
    onRename: _renameSection,
    onMenu: _openSectionMenu,
    onRepeats: (i, r) {
      _leaveSongPreview();
      _setRepeats(i, r);
    },
    onMove: (from, to) {
      _leaveSongPreview();
      _moveSectionTo(from, to);
    },
    onBars: (b) {
      _leaveSongPreview();
      _setBars(b);
    },
  );

  /// Fixed in front of the first chip: a new empty section right after the
  /// selected one.
  Widget _sectionAddButton() {
    final l = L10n.of(context);
    return Tooltip(
      message: l.sectionAddAfter,
      child: Semantics(
        button: true,
        label: l.sectionAddAfter,
        child: InkWell(
          key: const ValueKey('section-add'),
          onTap: _viewLocked ? null : () => _addSection(afterActive: true),
          borderRadius: BorderRadius.circular(LTRadius.chip),
          child: Container(
            width: 32,
            height: 28,
            decoration: BoxDecoration(
              color: LT.surface2,
              borderRadius: BorderRadius.circular(LTRadius.chip),
              border: Border.all(color: LT.lime.withValues(alpha: .6)),
            ),
            child: const Center(child: Ms(LtIcons.add, size: 16, color: LT.lime)),
          ),
        ),
      ),
    );
  }

  Widget _sectionTools(TimelineZoom zoom) => DesktopSectionTools(
    name: _sec.name,
    bars: _bars,
    repeats: _sec.repeats,
    canDelete: _sections.length > 1,
    locked: _viewLocked,
    linkedNotice: () {
      final link = _sec.linkId;
      if (link == null) return null;
      final n = _sections.where((s) => s.linkId == link).length;
      return n > 1 ? L10n.of(context).bandLinkedNotice(n) : null;
    }(),
    zoom: zoom,
    onRename: () => _sectionRenaming.value = _activeIdx,
    onBars: (b) {
      _leaveSongPreview();
      _setBars(b);
    },
    onRepeats: (r) {
      _leaveSongPreview();
      _setRepeats(_activeIdx, r);
    },
    onDuplicate: () => _duplicateSection(_activeIdx),
    onDelete: () => _deleteSectionAsk(_activeIdx),
  );

  bool _sectionHasContent(Section s) => s.tracks.values.any(
    (t) =>
        t.pitchNotes.isNotEmpty ||
        t.drumNotes.isNotEmpty ||
        t.effectiveClips.isNotEmpty,
  );

  /// Cancel / Delete under [message]. True = delete.
  Future<bool> _confirmDelete(String message) async {
    final l = L10n.of(context);
    final ok = await showLtModal<bool>(
      context,
      width: 380,
      child: Builder(
        builder:
            (context) => Column(
              key: const ValueKey('confirm-delete'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  message,
                  style: LTType.inter(size: 14, weight: FontWeight.w600, color: LT.t1),
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      key: const ValueKey('confirm-delete-cancel'),
                      onPressed: () => Navigator.of(context).pop(false),
                      style: TextButton.styleFrom(minimumSize: const Size(64, 40)),
                      child: Text(l.cancel),
                    ),
                    FilledButton(
                      key: const ValueKey('confirm-delete-ok'),
                      onPressed: () => Navigator.of(context).pop(true),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(64, 40),
                        backgroundColor: LT.danger,
                        foregroundColor: LT.t1,
                      ),
                      child: Text(l.sectionToolDelete),
                    ),
                  ],
                ),
              ],
            ),
      ),
    );
    return ok ?? false;
  }

  /// ui-008 C.6: a section with notes or clips is deleted only after a
  /// confirmation; an empty one at once. Undo brings either back.
  Future<void> _deleteSectionAsk(int idx) async {
    if (_sections.length <= 1 || idx < 0 || idx >= _sections.length) return;
    final section = _sections[idx];
    if (_sectionHasContent(section)) {
      final ok = await _confirmDelete(
        L10n.of(context).sectionDeleteConfirm(section.name),
      );
      if (!ok || !mounted) return;
    }
    // the song may have changed while the question was up
    final at = _sections.indexOf(section);
    if (at >= 0) _deleteSection(at);
  }

  // ── ui-009 A: the edit view's thin track list ─────────────────────
  /// Over the names: "Tracks", restart, and the add-track button.
  Widget _editTracksLabel() {
    final l = L10n.of(context);
    final canAdd = _songSection == null && !_viewLocked;
    return Row(
      children: [
        Expanded(
          child: Text(
            l.editTracksLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LTType.inter(size: 11, color: LT.t2),
          ),
        ),
        _restartButton(),
        Tooltip(
          message: l.addTrackTitle,
          child: InkWell(
            key: const ValueKey('edit-add-track'),
            onTap: canAdd ? _openAddTrack : null,
            borderRadius: BorderRadius.circular(LTRadius.chip),
            child: Container(
              width: 36,
              height: 24,
              decoration: BoxDecoration(
                color: LT.surface2,
                borderRadius: BorderRadius.circular(LTRadius.chip),
                border: Border.all(color: LT.border),
              ),
              child: Center(
                child: Ms(LtIcons.add, size: 14, color: canAdd ? LT.t1 : LT.t3),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Over the lanes: the section being edited, "A · 2 bars" (and its
  /// repeats). Not a button: sections are chosen on the minimap or in the
  /// arrange view.
  Widget _editSectionChip() {
    final l = L10n.of(context);
    final bars = l.sectionChipBars(_bars);
    return Container(
      key: const ValueKey('edit-section-chip'),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: LT.lime,
        borderRadius: BorderRadius.circular(6),
      ),
      // as wide as its text (an `alignment` here would stretch the chip over
      // the whole lane width)
      child: Center(
        widthFactor: 1,
        child: Text(
          l.editSectionChip(
            _sec.name,
            _sec.repeats > 1 ? '$bars ×${_sec.repeats}' : bars,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: LTType.inter(size: 11, weight: FontWeight.w800, color: LT.bg, height: 1),
        ),
      ),
    );
  }

  /// The thin list's height with every track in view: the header and one
  /// row per track (plus the panel's own padding).
  static double editTrackListHeight(int tracks, TextScaler scaler) =>
      6 +
      Arrangement.thinHeaderHeight +
      Arrangement.lanesHeightFor(
        tracks,
        Arrangement.thinRowHeightFor(scaler),
        addTrack: false,
      );

  /// ui-001 stage 2: AuditionBar's Solo part + SoloStatusNotice on desktop.
  Widget _soloHeader() => DesktopSoloHeader(
    soloCount: _solos.length,
    bypassSolo: _bypassSolo,
    enabled: _songSection == null && !_recording && _countDown == 0,
    issues: soloIssues(
      tracks: _effectiveTracks,
      metas: _metasFor(_songSection ?? _sec),
      solos: _solos,
      mutes: _mutes,
      volumes: _vol,
      range: _playRange,
      steps: _steps,
      bypass: _bypassSolo,
      names: _trackDisplayNames,
    ),
    onCompare: _compareSolo,
    onClear: _clearSolo,
    onOpenVelocity:
        _songSection == null
            ? (id) {
              setState(() {
                _activeId = id;
                _inputModes[id] = 'grid';
              });
              // ui-001 stage 3: the arrange view hides the surface; the
              // velocity lane lives in the edit view
              _setDesktopView(LoopPrefs.kDesktopViewEdit);
              // ui-001 stage 5: and the (desktop-folded) lane really opens
              if (_desktop) {
                LoopPrefs.instance.setGridLayout(velocityLane: true);
              }
            }
            : null,
  );

  /// ui-001 stage 2: AuditionBar's "처음부터 듣기" on desktop.
  Widget _restartButton() {
    final enabled = _songSection == null && !_recording && _countDown == 0;
    return Tooltip(
      message: L10n.of(context).auditionRestart,
      child: GestureDetector(
        key: const ValueKey('audition-restart'),
        onTap: enabled ? _restartPhrase : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Icon(Icons.first_page, size: 16, color: enabled ? LT.t2 : LT.t3),
        ),
      ),
    );
  }

  Widget _menuRow(
    IconData icon,
    String label,
    VoidCallback? onTap, {
    Key? key,
  }) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: GestureDetector(
        key: key,
        onTap: onTap,
        child: Container(
          height: 48,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: LT.surface2,
            borderRadius: BorderRadius.circular(LTRadius.control),
            border: Border.all(color: LT.border),
          ),
          child: Row(
            children: [
              Ms(icon, size: 18, color: LT.t2),
              const SizedBox(width: 12),
              Text(
                label,
                style: LTType.inter(
                  size: 13,
                  weight: FontWeight.w700,
                  color: LT.t1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _setRepeats(int idx, int r) {
    _pushUndo(coalesce: true);
    setState(() => _sections[idx].repeats = r.clamp(1, 8));
  }

  Future<void> _playSong() async {
    if (_noTracks) return; // ui-006 D
    _audio.ensure();
    if (_songSection != null) {
      _stopAll();
      return;
    }
    // Leaving single-section play: stop its clock + section vocal first so the
    // two never overlap (and so the `_playing` check below means "restarted").
    if (_playing || _countDown > 0) _stopAll();
    // Stop / another Play / Play-song during the bounce supersedes this start.
    final request = ++_songPlayRequest;
    bool superseded() =>
        !mounted ||
        request != _songPlayRequest ||
        _playing ||
        _countDown > 0 ||
        _songSection != null;
    // Bounce each section's vocal lanes once (cached), then schedule that mix at
    // every section instance — so the full-song preview hears all takes/Audio
    // lanes/trims, matching export (not just the first raw take). Re-run
    // (cached sections return at once) if a vocal edit or a new section landed
    // during the awaits, so the schedule matches what's on screen.
    final mixBySec = <String, String?>{};
    var revision = -1;
    while (revision != _vocalRevision ||
        _sections.any((s) => !mixBySec.containsKey(s.id))) {
      revision = _vocalRevision;
      mixBySec.clear();
      for (final sec in List.of(_sections)) {
        final file = await _sectionVocalFile(sec);
        if (superseded()) return;
        mixBySec[sec.id] = file;
      }
    }
    // Flatten AFTER the awaits so edits made meanwhile are what plays. The
    // song's variation seed makes Play Song sound exactly like the export.
    final flat = flattenSong(
      _sections,
      variationSeed: _seed,
      groove: _grooveCtx,
    );
    _songSelfTimed = flat.selfTimed;
    final disp = _songDisplay(flat);
    final sched = <int, String?>{};
    var off = 0;
    for (final sec in _sections) {
      final st = stepsForBars(sec.bars);
      for (var r = 0; r < sec.repeats; r++) {
        sched[off] = mixBySec[sec.id];
        off += st;
      }
    }
    setState(() {
      _songSection = disp;
      _songSteps = flat.steps;
      _playStep.value = 0;
      _playing = true;
    });
    _applyPans(); // song display may allocate added tracks' channels anew
    // A song-level take plays from step 0 and REPLACES the per-section vocals;
    // otherwise fall back to the per-section schedule.
    if (_songVocalPath != null) {
      _songVocalSched = null;
      final native = _songVocalBpm == _bpm && _songVocalBars == _songTotalBars;
      _vocalLoopNative = native;
      _vocalPlaying = _audible('vocal');
      _vocalIsMix = false;
      _songVocalActive = true;
      if (_vocalPlaying) {
        _audio.playVocal(
          LoopStorage.resolveVocal(_songVocalPath!),
          vol: _vol['vocal'] ?? 0.85,
          loop: native,
          balance: _pan['vocal'] ?? 0,
        );
      }
    } else {
      _songVocalSched = sched;
      _songVocalActive = false;
    }
    _startClock();
  }

  // ── editing ───────────────────────────────────────────────────────
  int _quantStep() => _playStep.value.round() % _steps;

  // ── overdub while playing the whole song ──────────────────────────────
  // The full-song playhead step (0.._songSteps) maps back to ONE real section
  // instance + the local step inside it. Repeats of a section share its data,
  // so recording into the section affects every repeat (consistent with play).
  ({Section section, int localStep})? _songStepToSection(int globalStep) {
    var off = 0;
    for (final sec in _sections) {
      final st = stepsForBars(sec.bars);
      for (var r = 0; r < sec.repeats; r++) {
        if (globalStep >= off && globalStep < off + st) {
          return (section: sec, localStep: globalStep - off);
        }
        off += st;
      }
    }
    return null;
  }

  // Where a just-played note should be recorded. Single-section mode: the active
  // section at the (already local) step. Song mode: the section under the
  // playhead at the local step — null if the playhead/active track can't resolve.
  ({Map<String, TrackData> tracks, int step})? _recTarget(int globalStep) {
    if (_songSection == null) return (tracks: _tracks, step: globalStep);
    final m = _songStepToSection(globalStep);
    if (m == null || m.section.tracks[_activeId] == null) return null;
    return (tracks: m.section.tracks, step: m.localStep);
  }

  // Rebuild the flattened SONG display from the real sections so an overdubbed
  // note plays on the next loop pass. Mirrors the track assignment in _playSong.
  void _reflattenSong() {
    final s = _songSection;
    if (s == null) return;
    final flat = flattenSong(
      _sections,
      variationSeed: _seed,
      groove: _grooveCtx,
    );
    _songSelfTimed = flat.selfTimed;
    _fillSongTracks(s, flat);
  }

  /// The flattened whole-song display section: every base lane PLUS every
  /// added track (so Play song hears them and the surface can show the active
  /// one — C3), carrying the editing section's pad layout / row order.
  Section _songDisplay(FlatSong flat) {
    final extras = <TrackRef>[];
    final seen = <String>{};
    for (final s in _sections) {
      for (final e in s.extras) {
        if (seen.add(e.id)) extras.add(TrackRef(e.id, e.type));
      }
    }
    final disp = Section(
      id: 'song',
      name: 'SONG',
      bars: _bars,
      extras: extras,
      order: [..._sec.order],
      removedBaseTracks: _sec.removedBaseTracks,
      fillKinds: [..._sec.fillKinds],
    );
    _fillSongTracks(disp, flat);
    return disp;
  }

  void _fillSongTracks(Section disp, FlatSong flat) {
    disp.tracks['melody'] = TrackData(notes: flat.melody);
    disp.tracks['melodyDec'] = TrackData(notes: flat.melodyDec);
    disp.tracks['bass'] = TrackData(notes: flat.bass);
    disp.tracks['drums'] = TrackData(drums: flat.drums);
    disp.tracks['beatDec'] = TrackData(drums: flat.beatDec);
    for (final e in disp.extras) {
      disp.tracks[e.id] = switch (trackById(e.type).kind) {
        TrackKind.drums => TrackData(drums: flat.extraDrums[e.id] ?? []),
        // audio lanes are display-only here (vocals play via the schedule)
        TrackKind.vocal => _sec.tracks[e.id]?.deepCopy() ?? TrackData(),
        _ => TrackData(notes: flat.extraPitched[e.id] ?? []),
      };
    }
    // cosmetic (C32): the song-level take's waveform when there is one, else
    // the editing section's vocal lane.
    disp.tracks['vocal'] =
        _songVocalPeaks != null
            ? TrackData(clip: _songVocalPeaks)
            : (_sec.tracks['vocal']?.deepCopy() ?? TrackData());
  }

  // Re-assert every drum track's kit on its channel: base drums on ch9, beat-fill
  // on ch10, and each added drum track on its own channel — every drum track owns
  // an independent kit. The drum kit is a sticky synth-side selection, so this
  // runs on open / undo-restore / after adding a track.
  void _applyDrumKits() {
    _audio.setDrumKitOn(
      LoopAudio.drumChannel,
      _instruments['drums'] ?? kDefaultDrumKit,
    );
    for (final m in _editMetas) {
      if (m.kind == TrackKind.drums && m.channel != LoopAudio.drumChannel) {
        _audio.setDrumKitOn(m.channel, _instruments[m.id] ?? kDefaultDrumKit);
      }
    }
  }

  void _hitDrum(String kind) {
    _audio.playDrum(kind, channel: _meta.channel, vol: _vol[_activeId] ?? 1);
    if (!(_recording && _playing)) return;
    final g = _quantStep(); // global step in song mode, local step otherwise
    final tgt = _recTarget(g);
    if (tgt == null) return;
    _pushUndo(coalesce: true);
    final dn = _trackIn(tgt.tracks, _activeId).drumNotes;
    if (!dn.any((x) => x.kind == kind && x.step == tgt.step)) {
      setState(() => dn.add(DrumNote(kind: kind, step: tgt.step)));
    }
    // heard live now → don't let the clock replay it this loop pass. The clock
    // checks the PLAYED step (global in song mode), so key fresh on `g`.
    _freshThisLoop.add('$_activeId:$kind:$g');
    if (_songSection != null) _reflattenSong(); // so it plays on the next pass
  }

  // drums Grid mode: tap a cell to toggle a hit at (kind, step) on the active
  // percussion track (main drums or beat-fill).
  void _toggleDrumCell(String kind, int step) {
    if (_songSection != null) {
      return; // editing disabled while previewing the song
    }
    _pushUndo(coalesce: true);
    final dn = _activeTrack.drumNotes;
    final i = dn.indexWhere((x) => x.kind == kind && x.step == step);
    setState(() {
      if (i >= 0) {
        dn.removeAt(i);
      } else {
        dn.add(DrumNote(kind: kind, step: step));
        _audio.playDrum(
          kind,
          channel: _meta.channel,
          vol: _vol[_activeId] ?? 1,
        );
      }
    });
  }

  // pending hold timing per midi (live pads): midi -> (step, pressedAtMs)
  final Map<int, ({int step, int t})> _pending = {};

  int _durFromHold(int ms) =>
      (ms / 1000 * (_bpm / 60) * kStepsPerBeat).round().clamp(1, _steps);

  /// The midis a pad press produces: a diatonic triad in melody chord mode,
  /// otherwise just the pressed note.
  List<int> _chordMidis(int rootMidi) => padChordMidis(
    rootMidi,
    melodyGroup: _meta.group == 'melody',
    chordOn: _chordOn,
    powerOn: _powerOn,
    // Guitar gets the spread barre/open (or low power) voicing; either way
    // the voiced notes are what gets stored on release, so playback/export
    // stay in sync.
    guitar: _activeIsGuitar,
    key: _keyRoot,
    scale: _scale,
  );

  /// A Rung for an arbitrary chord-member midi (the root reuses the real Rung).
  Rung _rungFor(int midi, Rung root) =>
      midi == root.midi
          ? root
          : Rung(
            midi: midi,
            name: kNoteNames[((midi % 12) + 12) % 12],
            degree: root.degree,
            freq: midiToFreq(midi),
            index: root.index,
          );

  // Pending strum note-ons (a guitar chord sweeps over a few ms); cancelled on
  // release so a quick tap never leaves a late string ringing.
  final List<Timer> _strumTimers = [];

  void _pitchDown(Rung n) {
    // held note(s): they sound while pressed, so what you hear == what's recorded
    final ch = _meta.channel;
    final prog = _instruments[_activeId] ?? _meta.defaultProgram;
    final vol = _vol[_activeId] ?? 0.85;
    final midis = _chordMidis(n.midi);
    if (_activeIsGuitar && midis.length > 1) {
      // strum the chord: each string a little after the previous, slightly softer
      for (final s in strumPlan(midis)) {
        void hit() =>
            _audio.noteOnLive(ch, s.midi, program: prog, vol: vol * s.velScale);
        if (s.delayMs <= 0) {
          hit();
        } else {
          _strumTimers.add(Timer(Duration(milliseconds: s.delayMs), hit));
        }
      }
    } else {
      for (final m in midis) {
        _audio.noteOnLive(ch, m, program: prog, vol: vol);
      }
    }
    if (_recording && _playing) {
      // Song-mode overdub records the global step; _pitchUp maps it to the
      // section under the playhead. Single-section mode records the local step.
      _pending[n.midi] = (
        step: _quantStep(),
        t: DateTime.now().millisecondsSinceEpoch,
      );
    }
  }

  void _pitchUp(Rung n) {
    final ch = _meta.channel;
    final midis = _chordMidis(n.midi);
    // drop any not-yet-struck strum strings so a fast tap doesn't leave one on
    if (_strumTimers.isNotEmpty) {
      for (final t in _strumTimers) {
        t.cancel();
      }
      _strumTimers.clear();
    }
    for (final m in midis) {
      _audio.noteOffLive(ch, m);
    }
    final p = _pending.remove(n.midi);
    if (p == null) return;
    final dur = _durFromHold(DateTime.now().millisecondsSinceEpoch - p.t);
    final tgt = _recTarget(
      p.step,
    ); // p.step is the played step (global in song mode)
    if (tgt == null) return; // song-mode playhead/active track didn't resolve
    _pushUndo(coalesce: true);
    for (final m in midis) {
      _placePitched(
        tgt.tracks,
        _activeId,
        _rungFor(m, n),
        tgt.step,
        tgt.step + dur - 1,
      );
      // heard live now → don't let the clock replay it this loop pass (the clock
      // checks the played/global step).
      _freshThisLoop.add('$_activeId:$m:${p.step}');
    }
    if (_songSection != null) _reflattenSong(); // so it plays on the next pass
  }

  /// Place [a,b] without replacing the expression of existing MIDI notes.
  /// [tracks] is the active section or the section under a song-mode overdub.
  void _placePitched(
    Map<String, TrackData> tracks,
    String id,
    Rung n,
    int a,
    int b,
  ) {
    final notes = _trackIn(tracks, id).pitchNotes;
    final edited = paintPitchSpan(
      notes,
      PitchNote(
        midi: n.midi,
        freq: n.freq,
        step: math.min(a, b),
        dur: (a - b).abs() + 1,
      ),
    );
    if (identical(edited, notes)) return;
    setState(() {
      notes
        ..clear()
        ..addAll(edited);
    });
  }

  void _previewGridNote(Rung n, {double duration = .25}) {
    // The transport owns scheduled voices while playing; auditioning the same
    // channel/key here would replace its release timer and truncate the loop.
    if (_playing) return;
    _audio.playPitch(
      _meta.channel,
      n.midi,
      program: _instruments[_activeId] ?? _meta.defaultProgram,
      vol: _vol[_activeId] ?? .85,
      durSec: duration,
    );
  }

  /// gt-003 grid audition of an existing articulated note: the same realize
  /// step and plan as playback (palm/harmonic tone on its channel).
  void _previewGridPitchNote(PitchNote n) {
    if (_playing) return;
    _syncChannelRoles();
    _playNote(
      _meta,
      n,
      n.midi,
      prog: _instruments[_activeId] ?? _meta.defaultProgram,
      vol: _vol[_activeId] ?? .85,
      velocity: n.velocity,
      // the note's own length, then the articulation cap (as playback)
      durSec: n.soundingSteps * 60 / _bpm / kStepsPerBeat,
    );
  }

  // grid place/erase work on the active pitched track (melody / melody-fill / bass)
  void _gridPlace(Rung n, int a, int b) {
    if (_songSection != null) return;
    _pushUndo(coalesce: true);
    // preview sound length matches the drawn note length
    final sps = 60 / _bpm / kStepsPerBeat;
    final durSec = (((a - b).abs() + 1) * sps * 0.95).clamp(0.12, 8.0);
    _previewGridNote(n, duration: durSec);
    _placePitched(_tracks, _activeId, n, a, b);
  }

  // Erase only the touched CELL (one step), not the whole note: split the note
  // into its before/after remainders so a long note keeps its other steps.
  void _gridErase(Rung n, int step) {
    if (_songSection != null) return;
    final notes = _activeTrack.pitchNotes;
    final edited = erasePitchCell(notes, n.midi, step);
    if (identical(edited, notes)) return;
    _pushUndo(coalesce: true);
    setState(() {
      notes
        ..clear()
        ..addAll(edited);
    });
  }

  /// Drum-grid selection edits (drums-001): same contract as
  /// [_gridEditNotes] — one completed gesture/command = one undo step.
  bool _drumEditNotes(List<DrumNote> before, List<DrumNote> after) {
    if (_songSection != null) return false;
    final notes = _activeTrack.drumNotes;
    if (!listEquals(notes, before) || listEquals(before, after)) return false;
    _pushUndo();
    _lastUndoMs = 0;
    setState(() {
      notes
        ..clear()
        ..addAll(after);
    });
    return true;
  }

  bool _gridEditNotes(List<PitchNote> before, List<PitchNote> after) {
    if (_songSection != null) return false;
    final notes = _activeTrack.pitchNotes;
    if (!listEquals(notes, before) || listEquals(before, after)) return false;
    _pushUndo(); // one completed drag/slider gesture = one undo transaction
    _lastUndoMs = 0;
    setState(() {
      notes
        ..clear()
        ..addAll(after);
    });
    return true;
  }

  /// ui-009 G (WO-03 D): a paste / drag that runs past the section's end.
  /// The section (and the ones linked to it) grows to the smallest length
  /// that holds [needSteps], in the same undo step as the notes, and a
  /// notice offers the undo. Refused when no length up to 16 bars holds it.
  bool _gridEditNotesGrow(List<PitchNote> before, List<PitchNote> after, int needSteps) {
    if (_songSection != null || _recording || _countDown > 0) return false;
    final notes = _activeTrack.pitchNotes;
    if (!listEquals(notes, before) || listEquals(before, after)) return false;
    final bars = kSectionBarChoices.where((b) => b > _bars && stepsForBars(b) >= needSteps).firstOrNull;
    if (bars == null) {
      _toast(L10n.of(context).sectionGrowMax);
      return false;
    }
    _pushUndo(); // the notes and the length: one step
    _lastUndoMs = 0;
    final group = linkedIndices(_sections, _activeIdx).toList();
    setState(() {
      notes
        ..clear()
        ..addAll(after);
      for (final i in group) {
        _sections[i].bars = bars;
      }
    });
    for (final i in group) {
      _loopRanges.remove(_sections[i].id);
    }
    _loopRanges[_sec.id] = _selectedRange;
    _restartPhrase();
    final l = L10n.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('section-grew'),
          duration: const Duration(seconds: 6),
          content: Text(l.sectionGrew(bars)),
          action: SnackBarAction(label: l.ltEditorUndo, onPressed: _undoAction),
        ),
      );
    return true;
  }

  void _deleteTrack(String id) {
    if (_songSection != null || _viewLocked) return;
    final rows = _orderedMetas(_sec);
    final index = rows.indexWhere((m) => m.id == id);
    if (index < 0) return;
    _pushUndo();
    if (_playing) _stopAll();
    _silenceTracks();
    _stopVocal();
    if (_playingTake && id == _activeId) {
      _takePlayer?.stop();
      _playingTake = false;
    }
    setState(() {
      for (final section in _sections) {
        section.removeTrack(id);
      }
      _vol.remove(id);
      _pan.remove(id);
      _mutes.remove(id);
      _instruments.remove(id);
      _generationLocks.remove(id);
      _trackGrooves.remove(id);
      _solos.remove(id);
      if (id == 'vocal') {
        _songVocalPath = null;
        _songVocalPeaks = null;
        _songVocalBpm = null;
        _songVocalBars = null;
      }
      if (_activeId == id) {
        _pending.clear();
        rows.removeAt(index);
        _activeId = rows.isEmpty ? '' : rows[index.clamp(0, rows.length - 1)].id;
      }
    });
    _invalidateVocalMix();
    _syncChannelRoles();
    _applyDrumKits();
    _applyPans();
    // ui-006 D: the last track gone = the "no tracks yet" cards, in the
    // arrange view (where the next first track stays)
    if (_desktop && _noTracks) {
      LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
    }
  }

  void _clearTrack() {
    _pushUndo();
    setState(() {
      final t = _activeTrack;
      t.pitchNotes.clear();
      t.drumNotes.clear();
      t.clip = null;
      if (trackById(_activeType).kind == TrackKind.vocal) {
        t.clips = null;
        t.vocalPath = null;
        t.vocalOrigPath = null;
        t.vocalBpm = null;
        t.vocalBars = null;
        _stopVocal();
        _invalidateVocalMix();
      }
    });
    // Offer an immediate undo — clearing has no confirm dialog (keeps the flow
    // fast), so a one-tap recovery path catches accidental clears.
    final l = L10n.of(context);
    showTrackClearNotice(
      context,
      // ui-011 A: the desktop says what went (the buttons' own words)
      message:
          !_desktop
              ? l.ltEditorTrackCleared
              : trackById(_activeType).kind == TrackKind.vocal
              ? l.inspectorTakeCleared
              : l.inspectorNotesCleared,
      undoLabel: L10n.of(context).ltEditorUndo,
      onUndo: _undoAction,
    );
  }

  // ── vocal playback (item 7) ───────────────────────────────────────
  /// Returns true when the take was persisted and committed to the track.
  Future<bool> _commitVocal(
    List<double> wf,
    String? path, {
    bool aligned = false,
    int? durationSteps,
    bool replace = false,
  }) async {
    if (path == null) return false;
    // persisted is a BASENAME under Documents/looptap/vocals (durable across
    // iOS container moves). No temp-path fallback: the OS reclaims temp files,
    // so a failed copy must surface instead of silently rotting.
    // Copy FIRST — only a successful copy snapshots undo + mutates state, so a
    // failure can't pop someone else's undo entry or clear the redo stack.
    final persisted = await LoopStorage.copyVocal(
      path,
      widget.song.id,
      _sec.id,
    );
    if (!mounted) return false;
    if (persisted == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(L10n.of(context).ltRecSaveFailed),
          duration: const Duration(milliseconds: 1600),
        ),
      );
      return false;
    }
    _appendAudioTake(persisted, wf, aligned: aligned, durationSteps: durationSteps, replace: replace);
    return true;
  }

  void _appendAudioTake(
    String persisted,
    List<double> wf, {
    bool aligned = false,
    int? durationSteps,
    String? dryTake,
    bool replace = false,
  }) {
    _pushUndo();
    var laneWasFull = false;
    setState(() {
      final t = _trackIn(_tracks, _vocalId);
      // Multi-take: APPEND a new clip to the lane instead of replacing. The
      // first recording seeds the lane (migrating any legacy single take).
      // ui-010 E-1 ("record again" on the desktop vocal screen, [replace]):
      // the new take is the lane.
      final lane =
          replace
              ? <VocalClip>[]
              : t.clips ??
                  (t.vocalPath != null ? List.of(t.effectiveClips) : <VocalClip>[]);
      // Place each new take to the RIGHT of the rightmost existing chunk so they
      // never stack on top of each other (drag it on the strip to reposition).
      final secSteps = stepsForBars(_bars);
      var startStep = 0;
      for (final c in lane) {
        final dur = c.durSteps > 0 ? c.durSteps : secSteps;
        final end = c.startStep + dur;
        if (end > startStep) startStep = end;
      }
      // Lane already full → start over at step 0 (overlapping the first take)
      // rather than a 1-step sliver at the loop end (C9). Told below.
      if (startStep >= secSteps ||
          (durationSteps != null && startStep + durationSteps > secSteps)) {
        startStep = 0;
        laneWasFull = true;
      }
      final clip = VocalClip(
        path: persisted,
        origPath: dryTake,
        startStep: startStep,
        durSteps: durationSteps ?? (aligned ? secSteps : -1),
        peaks: wf,
      );
      lane.add(clip);
      t.clips = lane;
      // legacy mirror = first clip (surface waveform + back-compat / export).
      final first = lane.first;
      t.clip = first.peaks.isNotEmpty ? first.peaks : wf;
      t.vocalPath = first.path;
      t.vocalOrigPath = first.origPath;
      t.vocalAligned = aligned;
      t.vocalBpm = _bpm;
      t.vocalBars = _bars;
    });
    _invalidateVocalMix(); // section mix is stale → rebounce on next play
    if (laneWasFull) {
      _toast(L10n.of(context).ltEditorLaneFull);
    }
  }

  /// Start the recorded vocal for single-section loop play. Plays a per-section
  /// MIX of every vocal-kind lane's clips (multiple takes / Audio lanes / trims
  /// all audible), padded to the loop so it loops natively. A single untouched
  /// take skips the mix and plays its own file. (Play song handles per-section
  /// vocals via the schedule in _trigger.)
  Future<void> _startVocalIfAny({double? atStep}) async {
    if (_songSection != null || !_playing) return;
    final request = ++_vocalRequest;
    final sec = _sec;
    final file = await _sectionVocalFile(sec);
    if (!mounted ||
        !_playing ||
        request != _vocalRequest ||
        !identical(_sec, sec) ||
        file == null) {
      return;
    }
    _vocalIsMix = _isMixFile(file);
    _vocalLoopNative =
        !(_rangeLoop && !_recording) &&
        (_vocalIsMix ||
            (_tracks['vocal']?.vocalIsAligned(_bpm, _bars) ?? false));
    _vocalPlaying = true;
    // Re-read the clock after bouncing, rather than playing a stale t=0 take.
    final step =
        atStep == null
            ? _playStep.value
            : _playRange.position(math.max(atStep, _playStep.value));
    _audio.playVocal(
      LoopStorage.resolveVocal(file),
      vol: _vocalFileVol(file),
      loop: _vocalLoopNative,
      position: _stepTime(step),
    );
  }

  Duration _stepTime(double step) =>
      Duration(microseconds: (step * 60 / _bpm / kStepsPerBeat * 1e6).round());

  Future<void> _refreshSongVocals() async {
    final request = ++_vocalRequest;
    if (_songVocalActive) {
      if (_songVocalPath != null && _audible('vocal')) {
        _vocalPlaying = true;
        _vocalLoopNative =
            _songVocalBpm == _bpm && _songVocalBars == _songTotalBars;
        _audio.playVocal(
          LoopStorage.resolveVocal(_songVocalPath!),
          vol: _vol['vocal'] ?? .85,
          loop: _vocalLoopNative,
          position: _stepTime(_playStep.value),
          balance: _pan['vocal'] ?? 0,
        );
      }
      return;
    }
    // Remove the old schedule immediately; it contains the previous mix.
    _songVocalSched = {};
    final schedule = <int, String?>{};
    var offset = 0;
    for (final sec in _sections) {
      final file = await _sectionVocalFile(sec);
      if (!mounted ||
          !_playing ||
          _songSection == null ||
          request != _vocalRequest) {
        return;
      }
      for (var r = 0; r < sec.repeats; r++) {
        schedule[offset] = file;
        offset += stepsForBars(sec.bars);
      }
    }
    _songVocalSched = schedule;
    final step = _playStep.value;
    final boundary = schedule.keys.where((k) => k <= step).last;
    final file = schedule[boundary];
    if (file != null) {
      _vocalPlaying = true;
      _vocalIsMix = _isMixFile(file);
      _audio.playVocal(
        LoopStorage.resolveVocal(file),
        vol: _vocalFileVol(file),
        position: _stepTime(step - boundary),
      );
    }
  }

  static bool _isMixFile(String name) => name.startsWith('_mix_');

  /// Player volume for a vocal file: a bounced section mix already has every
  /// lane's mixer level baked in (unity here); a raw single take is the base
  /// Vocal lane, so its level is applied by the player.
  double _vocalFileVol(String name) =>
      _isMixFile(name) ? 1.0 : (_vol['vocal'] ?? 0.85);

  /// The cached playable vocal basename for [sec] (the lane mix, or a raw single
  /// take). '' is cached for "nothing to play". Cleared on record/edit/mute.
  final Map<String, Future<String?>> _vocalMixPending = {};

  Future<String?> _sectionVocalFile(Section sec) async {
    final cached = _vocalMix[sec.id];
    if (cached != null) return cached.isEmpty ? null : cached;
    final revision = _vocalRevision;
    final key = '${sec.id}:$revision';
    final pending = _vocalMixPending[key];
    if (pending != null) return pending;
    Future<String?> bounce() async {
      final f = (await _bounceSectionVocal(sec)) ?? '';
      if (revision != _vocalRevision) return null;
      _vocalMix[sec.id] = f;
      return f.isEmpty ? null : f;
    }

    final operation = _vocalMixPending[key] = bounce();
    try {
      return await operation;
    } finally {
      _vocalMixPending.remove(key);
    }
  }

  /// Bounce all of [sec]'s vocal-kind lanes (base Vocal + added Audio lanes,
  /// skipping muted ones) into one loop-length WAV and return its basename, so
  /// multiple takes / lanes / trims play live. Returns null when there's nothing
  /// to play; a single untouched take returns its own path (no mix written).
  Future<String?> _bounceSectionVocal(Section sec) async {
    // Each lane's mixer level is baked into its clips' gain so added Audio
    // lanes get their own volume (C8); muted / zero lanes are left out — so
    // muting the base Vocal never silences the other lanes.
    final revision = _vocalRevision;
    final clips = <VocalClip>[];
    final pans = <double>[]; // mixer-001: each clip's lane pan
    var baseLaneOnly = true;
    var anyPanned = false;
    for (final vid in vocalTrackIds(sec)) {
      if (!_audible(vid)) continue;
      final laneVol = _vol[vid] ?? 0.85;
      if (laneVol <= 0) continue;
      final lane = sec.tracks[vid]?.effectiveClips ?? const <VocalClip>[];
      if (lane.isEmpty) continue;
      if (vid != 'vocal') baseLaneOnly = false;
      final p = clampPan(_pan[vid]);
      if (p != 0) anyPanned = true;
      for (final c in lane) {
        clips.add(c.copy()..gain = c.gain * laneVol);
        pans.add(p);
      }
    }
    if (clips.isEmpty) return null;
    // A panned lane always bounces (the raw file can't carry the pan).
    if (clips.length == 1 && baseLaneOnly && !anyPanned) {
      final c = sec.tracks['vocal']!.effectiveClips.first;
      final untouched =
          c.startStep == 0 &&
          c.trimStart == 0 &&
          c.trimEnd == -1 &&
          c.fadeInMs == 0 &&
          c.fadeOutMs == 0 &&
          c.gain == 1.0;
      if (untouched) {
        return c.path; // play the raw take directly (level via the player)
      }
    }
    final sources = <String, ({Float32List pcm, int sampleRate})>{};
    for (final c in clips) {
      if (sources.containsKey(c.path)) continue;
      try {
        final wav = parseWav(
          await File(LoopStorage.resolveVocal(c.path)).readAsBytes(),
        );
        if (wav != null) {
          sources[c.path] = (pcm: wav.samples, sampleRate: wav.sampleRate);
        }
      } catch (_) {}
    }
    if (sources.isEmpty) return null;
    final minLen =
        (stepsForBars(sec.bars) * 60 / _bpm / kStepsPerBeat * 44100).round();
    final lane = bounceVocalClipsStereo(
      clips,
      sec.bars,
      _bpm,
      sources,
      minLen: minLen,
      pans: pans,
    );
    if (lane.left.isEmpty) return null;
    // Version the file so an obsolete asynchronous bounce cannot overwrite
    // the mix currently being auditioned. Unreferenced WAVs are storage-swept.
    final name = '_mix_${widget.song.id}_${sec.id}_$revision.wav';
    // Overlapping lanes/takes can sum past full scale: the stereo encoder
    // pulls a peak above the export headroom back down instead of
    // hard-clipping, like the full mix. Stereo so lane pans are heard.
    await File(
      LoopStorage.resolveVocal(name),
    ).writeAsBytes(encodeWavStereo16(lane.left, lane.right, 44100));
    return name;
  }

  void _stopVocal() {
    _vocalRequest++;
    _vocalPlaying = false;
    _vocalLoopNative = false;
    _audio.stopVocal();
  }

  // mute/volume go through here so the live vocal player follows the mixer
  void _toggleMute(String id) {
    _pushUndo();
    setState(() => _mutes[id] = !(_mutes[id] ?? false));
    _refreshAudition();
  }

  // The base track type backing a track id (extra ids resolve via the section's
  // TrackRefs; base ids are their own type).
  String _typeOf(String id) {
    for (final e in _sec.extras) {
      if (e.id == id) return e.type;
    }
    return id;
  }

  // Hold-and-drag retime of a vocal/audio chunk on the arrangement strip. Moving
  // a legacy single take materializes the clip lane first.
  void _moveVocalClip(String trackId, int clipIndex, int newStartStep) {
    final t = _tracks[trackId];
    if (t == null) return;
    final lane = t.clips ?? List.of(t.effectiveClips);
    if (clipIndex < 0 || clipIndex >= lane.length) return;
    if (lane[clipIndex].startStep == newStartStep) return;
    _pushUndo(coalesce: true); // one undo entry per drag gesture
    setState(() {
      lane[clipIndex].startStep = newStartStep;
      t.clips = lane;
    });
    _invalidateVocalMix(); // position changed → rebounce on next play
  }

  void _setVol(String id, double v) {
    // Coalesce the drag stream into one undo entry per gesture (500ms window).
    _pushUndo(coalesce: true);
    setState(() => _vol[id] = v);
    if (trackById(_typeOf(id)).kind != TrackKind.vocal) return;
    // Lane levels are baked into all section mixes.
    _vocalRevision++;
    _vocalMix.clear();
    if (!_vocalPlaying) return;
    if (id == 'vocal' && (!_vocalIsMix || _songVocalActive)) {
      _audio.setVocalVolume(v); // raw take / song-level take: live
    } else if (_songSection == null) {
      _vocalRestartAtWrap = true; // mix: swap in the rebounce at the loop start
    }
  }

  // ── pan (mixer-001) ──────────────────────────────────────────────
  /// Drag stream from the mixer: one undo entry per gesture (coalesced).
  void _setPan(String id, double p) {
    _pushUndo(coalesce: true);
    _changePan(id, p);
  }

  /// Double-tap / Alt+click: back to centre as its own undo step.
  void _resetPan(String id) {
    if (clampPan(_pan[id]) == 0) return;
    _pushUndo();
    _changePan(id, 0);
  }

  void _changePan(String id, double p) {
    final v = clampPan(p);
    setState(() {
      if (v == 0) {
        _pan.remove(id);
      } else {
        _pan[id] = v;
      }
    });
    if (trackById(_typeOf(id)).kind != TrackKind.vocal) {
      _applyPans();
      return;
    }
    // Vocal lanes: the pan is baked into the section mix → rebounce.
    _vocalRevision++;
    _vocalMix.clear();
    if (!_vocalPlaying) return;
    if (id == 'vocal' && _songVocalActive) {
      _audio.setVocalBalance(v); // song-level take: player balance, live
    } else if (_songSection == null) {
      _vocalRestartAtWrap = true; // swap in the rebounce at the loop start
    }
  }

  /// Send every synth track's pan to its channel (tracks share no channels:
  /// drums ch9, Beat-Fill ch10, added tracks their own). Channels no track
  /// uses go back to centre; the metronome channel is never panned.
  void _applyPans() {
    _syncChannelRoles();
    final byChannel = <int, double>{
      for (var ch = 0; ch < 16; ch++)
        if (ch != LoopAudio.clickChannel) ch: 0,
    };
    for (final m in _metasFor(_songSection ?? _sec)) {
      if (m.kind == TrackKind.vocal) continue;
      byChannel[m.channel] = clampPan(_pan[m.id]);
    }
    // gt-003: an articulation channel mirrors its owner track's pan; only
    // channels nobody uses go back to centre
    for (final r in _artPlan.routes) {
      byChannel[r.channel] = clampPan(_pan[r.trackId]);
    }
    for (final e in byChannel.entries) {
      _audio.setPan(e.key, e.value);
    }
  }

  // ── sheets ────────────────────────────────────────────────────────
  /// ui-007 E.5: every pitched and bass track's notes, in every section,
  /// moved from the current key to [root] / [scale]. Drums, vocal, audio and
  /// guitar input lanes stay. Linked sections share one `tracks` map: it is
  /// moved once. Called inside setState, before the key itself changes.
  void _moveAllToKey(String root, String scale) {
    final done = Set<List<PitchNote>>.identity();
    for (final sec in _sections) {
      for (final meta in sec.trackMetas) {
        if (meta.kind != TrackKind.pitched && meta.kind != TrackKind.bass) {
          continue;
        }
        final notes = sec.tracks[meta.id]?.pitchNotes;
        if (notes == null || notes.isEmpty || !done.add(notes)) continue;
        final moved = [
          for (final n in notes)
            () {
              final m = moveToKey(n.midi, _keyRoot, _scale, root, scale);
              return m == n.midi ? n : n.copyWith(midi: m, freq: midiToFreq(m));
            }(),
        ];
        notes
          ..clear()
          ..addAll(moved);
      }
    }
  }

  /// ui-007 E: the desktop key window's main button. The key and (when
  /// [moveNotes]) the notes change as ONE undo step.
  void _applyKey(String root, String scale, bool moveNotes) {
    if (root == _keyRoot && scale == _scale) return;
    _pushUndo();
    setState(() {
      if (moveNotes) _moveAllToKey(root, scale);
      _keyRoot = root;
      _scale = scale;
    });
    if (!moveNotes) return;
    // cut what is still sounding in the old key; the new notes play on
    if (_playing) _silenceTracks();
    if (_songSection != null) _reflattenSong();
  }

  void _openKey() {
    // ui-007 E: the desktop editor picks first and applies with a button. The
    // guided start and phones / tablets keep the instant pick below.
    if (_desktop && !_guided) {
      showKeySheet(
        context,
        root: _keyRoot,
        scale: _scale,
        onPick: (_, _) {},
        onApply: _applyKey,
      );
      return;
    }
    showKeySheet(
      context,
      root: _keyRoot,
      scale: _scale,
      onPick: (r, s) {
        _pushUndo(coalesce: true);
        setState(() {
          if (_guided) _moveGuidedMelody(r, s);
          _keyRoot = r;
          _scale = s;
        });
      },
    );
  }

  /// The guided melody as converted, with its key: a guided key pick moves
  /// THIS to the new key (never the last move again, so picks don't drift).
  /// Cleared by a new hum.
  ({List<PitchNote> notes, String root, String scale})? _guidedKeyBase;

  bool get _guidedKeyChanged {
    final base = _guidedKeyBase;
    return base != null && (base.root != _keyRoot || base.scale != _scale);
  }

  /// In the guided start a key pick is heard: the melody moves to the key
  /// (2026-11-02). Called inside setState.
  void _moveGuidedMelody(String root, String scale) {
    final track = _tracks['melody'];
    if (track == null || track.pitchNotes.isEmpty) return;
    final base = _guidedKeyBase ??= (
      notes: track.pitchNotes.map((n) => n.copyWith()).toList(),
      root: _keyRoot,
      scale: _scale,
    );
    final moved = [
      for (final n in base.notes)
        () {
          final m = moveToKey(n.midi, base.root, base.scale, root, scale);
          return n.copyWith(midi: m, freq: midiToFreq(m));
        }(),
    ];
    track.pitchNotes
      ..clear()
      ..addAll(moved);
    _dirty = true;
  }

  void _openInstrument() {
    final id = _instrumentTargetId;
    final ch = _meta.channel;
    showInstrumentSheet(
      context,
      trackId: _activeType, // base type drives the instrument list
      // the track's name as the track list shows it ("멜로디", "베이스 2",
      // a name the user gave). ui-027 B: on the desktop too (it said
      // "Melody" there)
      trackLabel: _trackDisplayNames[id] ?? _meta.label,
      currentProgram: _instruments[id] ?? _meta.defaultProgram,
      onPick: (program) {
        // A not-yet-downloaded catalog sound (200–400MB): keep the current
        // instrument, download in the BACKGROUND (progress shows in the picker,
        // which can be closed), and apply only when ready — so the user is never
        // blocked nor hears the piano fallback. GM / already-downloaded / drums
        // apply immediately as before.
        if (_meta.kind != TrackKind.drums &&
            isDynamicSlot(program) &&
            !SoundfontCatalog.instance.isDownloaded(program)) {
          SoundfontCatalog.instance.ensureDownloaded(program).then((path) {
            if (!mounted) return;
            if (path == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(L10n.of(context).ltEditorSoundDownloadFailed),
                  duration: const Duration(milliseconds: 1800),
                ),
              );
              return;
            }
            _applyInstrument(id, ch, program);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(L10n.of(context).ltEditorSoundReady),
                duration: const Duration(milliseconds: 1300),
              ),
            );
          });
          return;
        }
        if (_meta.kind == TrackKind.drums) {
          // Drums pick a KIT (bank-128 program / kit soundfont) on the track's
          // own channel, so each drum track sounds independently.
          _pushUndo(coalesce: true);
          setState(() => _instruments[id] = program);
          _audio.setDrumKitOn(ch, program);
          _audio.playDrum('kick', channel: ch, vol: _vol[_activeId] ?? 1);
          return;
        }
        _applyInstrument(id, ch, program);
      },
    );
  }

  /// Apply a pitched instrument to track [id] on [ch] + preview it. Used both
  /// for immediate picks and when a background catalog download completes.
  void _applyInstrument(String id, int ch, int program) {
    _pushUndo(coalesce: true);
    setState(() => _instruments[id] = program); // each track stores its own
    _audio.setProgram(ch, program);
    // preview the new timbre — only when the picked track is still the target,
    // in its own register (bass uses the low ladder root, melody an in-key mid).
    if (id == _instrumentTargetId) {
      final isBass = _isBass;
      final ladder = isBass ? _bassLadder : _ladder;
      final preview = ladder.isNotEmpty ? ladder[isBass ? 0 : 2].midi : 60;
      _audio.playPitch(
        ch,
        preview,
        program: program,
        vol: _vol[id] ?? 0.85,
        durSec: 0.5,
      );
    }
  }

  /// ui-007 G / ui-020 E: the mixer panel is open (desktop: docked under
  /// the work area; phone: over everything under the top bar). Screen state
  /// only: every song opens with it closed.
  bool _mixerOpen = false;

  void _closeMixerPanel() {
    if (!_mixerOpen) return;
    setState(() => _mixerOpen = false);
    // the focus may have been inside the panel that just went away
    _commandsFocus.requestFocus();
  }

  /// ui-007 G: one strip per track of the track list, with the same values
  /// and handlers as the inspector's Track tab (volume, Solo, mute).
  Widget _mixerPanel() {
    final sec = _songSection ?? _sec;
    final metas = _orderedMetas(sec);
    return DesktopMixerPanel(
      tracks: metas,
      // the same names as the track rows (ui-008 F)
      names: _trackDisplayNames,
      vol: _vol,
      mutes: _mutes,
      solos: _solos,
      onVol: _setVol,
      onToggleSolo: _toggleSolo,
      onToggleMute: _toggleMute,
      onClose: _closeMixerPanel,
    );
  }

  void _openMixer() {
    // ui-007 G: desktop = the docked panel (the button and Ctrl/Cmd+M open
    // and close it). ui-020 E: the phone = a panel over everything under
    // its top bar (the mixer button opens and closes it). The phone's mixer
    // sheet with Pan and the groove button is gone: Pan is in the track
    // window; a groove has no control on the phone (as on the desktop).
    if (_guided) return; // the guided start covers the work area
    if (!_desktop && _noTracks) return; // ui-024 D: nothing to mix
    if (_mixerOpen) {
      _closeMixerPanel();
    } else {
      setState(() => _mixerOpen = true);
    }
  }

  Future<void> _openHum() async {
    if (_noTracks) return; // ui-006 D: no track to put the notes on
    // (ui-029 H: a tablet too: the window follows the device's headset)
    if (!_pc && !_guided) {
      await _openPhoneHum();
      return;
    }
    // ui-028 (desktop): the first take asks how the singer listens; closed
    // without an answer, no window
    if (_humListenRule && !LoopPrefs.instance.vocalBackingAsked.value) {
      if (!await _askHumListening() || !mounted || _noTracks) return;
    }
    _audio.ensure();
    if (_playing) _stopAll();
    _takePlayer?.stop();
    if (_playingTake) setState(() => _playingTake = false);
    showHumModal(
      context,
      // (ui-027 B: the name of the track list on the desktop too)
      trackLabel: _trackDisplayNames[_activeId] ?? _meta.label,
      accent: _meta.color,
      onConvert: _humConvert,
      bpm: _bpm,
      bars: _bars,
      onClick: _humCountClick,
      startBacking: _startHumWindowBacking,
      stopBacking: _stopHumWindowBacking,
      // ui-028 (desktop): the beat for the eye, and the switch
      beat: _humListenRule ? _humBeat : null,
      listenSwitch: _humListenRule,
      // guided start: the user stops the take (at most 20 s); the song grows
      // to fit it (2026-11-02)
      maxMs: _guided ? kGuidedHumMaxMs : null,
      onRecordedMs: (ms) => _humRecordedMs = ms,
      // ui-010 B.5: on the desktop drum screen this is "beatbox"; ui-022
      // part 2: on the phone's drum track too (the window says which three
      // sounds are understood)
      beatbox: _drumDesk || _phoneDrumTrack,
    );
  }

  /// ui-030 A: the phone's hum window (the small frame). It opens on a
  /// "ready" step; the take's click and the section are heard with a
  /// headset, and through the speaker nothing sounds and the window's
  /// border shows the beat.
  Future<void> _openPhoneHum() async {
    if (_phoneHumWindow) return;
    _audio.ensure();
    if (_playing) _stopAll();
    _takePlayer?.stop();
    if (_playingTake) setState(() => _playingTake = false);
    final l = L10n.of(context);
    final beatbox = _phoneDrumTrack || _drumDesk;
    _phoneHumWindow = true;
    _watchVocalRoute();
    try {
      await showPhoneHumWindow(
        context,
        title: beatbox ? l.beatboxTitle : l.humWindowTitle(_trackDisplayNames[_activeId] ?? _meta.label),
        sub: l.phoneHumMeta(_sec.name, _bars, _bpm),
        accent: _meta.color,
        onConvert: _humConvert,
        bpm: _bpm,
        bars: _bars,
        beat: _humBeat,
        heard: _phoneHumHeard,
        beforeStart: () async {
          final go = await _askHumListening();
          _phoneHumHeard.value = _vocalEarphones;
          return go;
        },
        onClick: _humCountClick,
        startBacking: _startHumWindowBacking,
        stopBacking: _stopHumWindowBacking,
        onRecordedMs: (ms) => _humRecordedMs = ms,
        beatbox: beatbox,
      );
    } finally {
      _phoneHumWindow = false;
      _clearHumBeat();
    }
  }

  // ── loop-aligned vocal recording ──────────────────────────────────
  Future<void> _openGuitarBoard() async {
    if (!_guitarInput || _songSection != null) return;
    final track = _activeId;
    if (_playing || _recording || _countDown > 0) _stopAll();
    await _takePlayer?.stop();
    if (!mounted || track != _activeId) return;
    if (_playingTake) setState(() => _playingTake = false);
    if (_inspectorOverlay) setState(() => _inspectorOverlay = false);
    if (_arrangeView) _openTrackEditor(track);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && track == _activeId) _guitarSettingsRequest.value++;
  }

  Widget _guitarEditor(Widget? clipEditor) {
    final section = _sec;
    final track = _activeId;
    final bpm = _bpm;
    final maxFrames = (GuitarEngine.rate * 60 * 4 * _bars / bpm)
        .round().clamp(1, GuitarEngine.rate * 240);
    return GuitarBoard(
        key: ValueKey((track, section.id)),
        createEngine: EditScreen.debugGuitarEngine ?? GuitarEngine.new,
        // ui-010 E-3: two sides, the take from the record side
        desk:
            !_guitarDesk
                ? null
                : GuitarDesk(
                  view: _guitarView,
                  status: _guitarStatus,
                  recordSurface: _guitarRecordSurface,
                  onGoRecord: () => setState(() => _guitarView = 'record'),
                  recordRequest: _guitarRecordRequest,
                  listenRequest: _guitarListenRequest,
                  beatMs: (60000 / bpm).round(),
                  onClick: (accent) => _audio.click(accent),
                  startBacking: _startHumBacking,
                  stopBacking: _stopHumBacking,
                  onTaking: (on) {
                    if (!mounted) return;
                    if (on && (_playing || _songSection != null)) _stopAll();
                    setState(() {
                      _guitarTaking = on;
                      if (on) _guitarView = 'record';
                    });
                  },
                ),
        pedals: _guitarPedals.putIfAbsent(track, GuitarPedalSettings.new),
        onBoardChanged: () {
          _editedGuitarTracks.add(track);
          _dirty = true;
        },
        settingsRequest: _guitarSettingsRequest,
        onInstrument: _openGuitarBoard,
        clipEditor: clipEditor,
        maxFrames: maxFrames,
        save: (dry, wet) async {
          final original = await LoopStorage.saveVocalBytes(
            encodeWavMono16(dry, GuitarEngine.rate), widget.song.id, section.id,
            suffix: '_guitar_dry',
          );
          if (original == null || !mounted) return false;
          final processed = await LoopStorage.saveVocalBytes(
            encodeWavMono16(wet, GuitarEngine.rate), widget.song.id, section.id,
            suffix: '_guitar_fx',
          );
          if (processed == null || !mounted || section != _sec || track != _activeId) {
            return false;
          }
          final steps = wet.length * bpm * kStepsPerBeat / (60 * GuitarEngine.rate);
          // (the desk: "record again" replaces the take, as on the vocal
          // screen; the board as it was stacks them)
          _appendAudioTake(processed, peaksFromPcm(wet), dryTake: original,
              durationSteps: steps.ceil().clamp(1, stepsForBars(_bars)), replace: _guitarDesk);
          return true;
        },
    );
  }

  // ── ui-010 E-1: the take of the desktop vocal screen ──
  /// The record button (the screen's and the top bar's): start a take of
  /// the range shown. Recording again replaces the take once the new one is
  /// in; leaving it half way keeps the old one.
  bool _vocalAsking = false;

  Future<void> _startVocalTake() async {
    if (!_vocalScreen || _vocalTake != null || _vocalStarting || _vocalAsking) return;
    _vocalStarting = true;
    _audio.ensure();
    if (_playing || _songSection != null || _countDown > 0) _stopAll();
    _stopVocalPreview();
    // from the sound side: over to the record side, the section's take
    final song = _vocalView == 'record' && _vocalSong;
    HeadsetRoute route;
    // The program cannot tell whether headphones are on: a desktop never
    // can; a phone (ui-023 B) only when the device cannot be asked.
    bool unknown;
    try {
      if (_pc) {
        route = await headsetRoute();
        unknown = route == HeadsetRoute.none;
      } else {
        final known = await headsetRouteKnown();
        route = known ?? HeadsetRoute.none;
        unknown = known == null;
      }
    } finally {
      _vocalStarting = false;
    }
    if (!mounted || !_vocalScreen || _vocalTake != null || _vocalFxBusy) return;
    // (2026-12-01) then the first take asks how the singer listens; closed
    // without an answer, nothing is recorded
    if (unknown && !LoopPrefs.instance.vocalBackingAsked.value) {
      if (_vocalAsking) return;
      _vocalAsking = true;
      bool? earphones;
      try {
        // (ui-028: the same question as a hum take's; the answer is kept)
        earphones = await askListenMode(context, phone: !_desktop);
      } finally {
        _vocalAsking = false;
      }
      if (earphones == null || !mounted || !_vocalScreen || _vocalTake != null || _vocalFxBusy) return;
    }
    // ui-010 E-2: "I am listening on headphones" (the device settings)
    final backing = unknown && LoopPrefs.instance.vocalBackingOn.value;
    _vocalBeat.clear();
    setState(() {
      _vocalRoute = route;
      _vocalRouteUnknown = !_pc && unknown;
      if (!song) _vocalRange = 'section';
      _vocalView = 'record';
      // (the conservative type: the backing plays, no live monitoring)
      _vocalTake = (song: song, route: backing ? HeadsetRoute.bluetooth : route);
    });
  }

  /// The top bar's record button and R on a vocal track: what the screen's
  /// own button does now.
  void _toggleVocalTake() {
    if (_vocalTake == null) {
      _startVocalTake();
      return;
    }
    final take = _vocalTakeKey.currentState;
    switch (take?.phase) {
      case 'countin':
        take!.leave();
      case 'listen':
        take!.stop();
      case 'error':
        take!.retry();
    }
  }

  /// The top bar's stop during a take: the count-in is given up, a take
  /// that is being recorded ends here.
  void _stopVocalTake() {
    final take = _vocalTakeKey.currentState;
    switch (take?.phase) {
      case 'listen':
        take!.stop();
      case 'countin' || 'error':
        take!.leave();
    }
  }

  void _vocalTakeOver() {
    _vocalBeat.clear();
    if (mounted && _vocalTake != null) setState(() => _vocalTake = null);
  }

  void _clearVocalTake() {
    if (_vocalSong) {
      _clearSongVocal();
      return;
    }
    if (_activeTrack.effectiveClips.isEmpty) return;
    _pushUndo();
    _stopVocal();
    setState(() {
      final t = _activeTrack;
      t.clip = null;
      t.clips = null;
      t.vocalPath = null;
      t.vocalOrigPath = null;
      t.vocalAligned = false;
      t.vocalBpm = null;
      t.vocalBars = null;
    });
    _invalidateVocalMix();
  }

  /// "Warm vocal · Autotune": what is on the section's take now.
  String _vocalSoundLabel(L10n l) {
    final clips = _activeTrack.effectiveClips;
    if (clips.isEmpty) return l.vocalSoundNone;
    final fx = clips.first.fx.where((f) => f.enabled).toList();
    final effects = fx.where((f) => f.type != 'autotune').toList();
    final preset = _vocalPresetOf(effects);
    final parts = [
      if (preset != null) preset.label(l) else if (effects.isNotEmpty) l.vocalSoundEffects(effects.length),
      if (fx.length != effects.length) l.ltEditorAutotuneTitle,
    ];
    return parts.isEmpty ? l.vocalSoundNone : parts.join(' · ');
  }

  // ── ui-010 E-2: the sound of the vocal take ──
  /// The preset [effects] (no autotune among them) are, or null.
  static VocalEffectPreset? _vocalPresetOf(List<FxNode> effects) {
    for (final preset in vocalEffectPresets) {
      final target = preset.nodes();
      if (target.length != effects.length) continue;
      var same = true;
      for (var i = 0; i < target.length && same; i++) {
        same = target[i].type == effects[i].type && mapEquals(target[i].params, effects[i].params);
      }
      if (same) return preset;
    }
    return null;
  }

  /// The sound of the active vocal track in this section: what is on its
  /// take, or (nothing recorded) what was picked for the next take.
  List<FxNode> get _vocalChain {
    final clips = _trackIn(_sec.tracks, _activeId).effectiveClips;
    final from = clips.isNotEmpty ? clips.first.fx.where((f) => f.enabled) : (_vocalSoundPending[_activeId] ?? const <FxNode>[]);
    return [for (final f in from) f.copy()];
  }

  VocalFxRenderer _vocalRenderer(String sectionId) =>
      (EditScreen.debugVocalFxRenderer ?? vocalFxRenderer)(widget.song.id, sectionId);

  FxNode _autotuneNode(String level, {required bool aligned}) => FxNode(
    type: 'autotune',
    params: {
      'keyTonic': _keyRoot,
      'scale': _engineScale[_scale] ?? _scale,
      'strength': level == 'strong' ? 1.0 : 0.7,
      'retuneMs': level == 'strong' ? 40.0 : 120.0,
      'preserveLength': aligned,
    },
  );

  /// Give the section's vocal take [chain] (autotune first, then the
  /// effects): every clip of the lane is rendered again, then ONE undo step.
  /// Nothing recorded: the choice is kept for the next take.
  Future<void> _setVocalChain(List<FxNode> chain) async {
    if (_vocalFxBusy || !_vocalScreen) return;
    final section = _sec;
    final vid = _activeId;
    final t = _trackIn(_tracks, vid);
    final clips = t.effectiveClips;
    if (clips.isEmpty) {
      setState(() => _vocalSoundPending[vid] = chain);
      return;
    }
    final before = jsonEncode(t.toJson());
    final bpm = _bpm;
    _stopVocalPreview();
    if (_playing || _songSection != null) _stopAll();
    setState(() => _vocalFxBusy = true);
    try {
      final renderer = _vocalRenderer(section.id);
      final out = <VocalClip>[];
      for (final clip in clips) {
        out.add(await renderer.render(clip, chain, bpm: bpm, bars: section.bars));
      }
      // the song moved on meanwhile: the result is for something else
      if (!mounted || !identical(section, _sec) || !identical(t, _tracks[vid]) || _bpm != bpm || jsonEncode(t.toJson()) != before) {
        return;
      }
      _pushUndo();
      setState(() {
        t.clips = out;
        t.vocalPath = out.first.path;
        t.vocalOrigPath = out.first.origPath;
        t.clip = out.first.peaks;
      });
      _invalidateVocalMix();
      _audio.prepareVocal(LoopStorage.resolveVocal(out.first.path));
    } catch (e) {
      debugPrint('[vocal sound] failed: ${e.runtimeType}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e is EngineApiException ? e.message : L10n.of(context).vocalSoundFailed),
            duration: const Duration(milliseconds: 1800),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _vocalFxBusy = false);
    }
  }

  List<FxNode> _vocalTune(List<FxNode> chain) => [for (final f in chain) if (f.type == 'autotune') f];
  List<FxNode> _vocalEffects(List<FxNode> chain) => [for (final f in chain) if (f.type != 'autotune') f];

  void _pickVocalPreset(VocalEffectPreset preset) {
    final chain = _vocalChain;
    _setVocalChain([..._vocalTune(chain), ...preset.nodes()]);
  }

  void _pickVocalAutotune(String level) {
    final chain = _vocalChain;
    final aligned = _trackIn(_sec.tracks, _activeId).vocalAligned;
    _setVocalChain([
      if (level != 'off') _autotuneNode(level, aligned: aligned),
      ..._vocalEffects(chain),
    ]);
  }

  void _addVocalEffect(VocalEffectChoice fx) {
    final chain = _vocalChain;
    if (chain.any((f) => f.type == fx.type)) return;
    _setVocalChain([...chain, fx.node(mix: _vocalFxAmount)]);
  }

  void _removeVocalEffect(int index) {
    final chain = _vocalChain;
    final effects = _vocalEffects(chain);
    if (index < 0 || index >= effects.length) return;
    effects.removeAt(index);
    _setVocalChain([..._vocalTune(chain), ...effects]);
  }

  /// "Back to the original take": the take as it was recorded (the old
  /// "original" button). With nothing recorded: no sound picked.
  void _resetVocalSound() {
    if (_activeTrack.effectiveClips.isEmpty) {
      setState(() => _vocalSoundPending.remove(_activeId));
      return;
    }
    _stopVocalPreview();
    _revertAutotune();
  }

  // The preview of the sound screen: the first clip alone, processed or as
  // it was recorded.
  void _stopVocalPreview() {
    _vocalPreviewSub?.cancel();
    _vocalPreviewSub = null;
    if (!_vocalPreviewOn) return;
    _audio.stopVocal();
    if (mounted) setState(() => _vocalPreviewOn = false);
  }

  void _toggleVocalPreview() {
    if (_vocalPreviewOn) {
      _stopVocalPreview();
      return;
    }
    final clips = _activeTrack.effectiveClips;
    if (clips.isEmpty) return;
    final clip = clips.first;
    final dry = clip.origPath ?? clip.fxSourcePath;
    final path = _vocalPreviewDry && dry != null ? dry : clip.path;
    if (_playing || _songSection != null) _stopAll();
    setState(() => _vocalPreviewOn = true);
    var started = false;
    _vocalPreviewSub?.cancel();
    _vocalPreviewSub = _audio.vocalPlaying.listen((on) {
      if (on) {
        started = true;
      } else if (started) {
        _vocalPreviewSub?.cancel();
        _vocalPreviewSub = null;
        if (mounted && _vocalPreviewOn) setState(() => _vocalPreviewOn = false);
      }
    });
    _audio.playVocal(LoopStorage.resolveVocal(path), vol: 1);
  }

  void _setVocalPreviewDry(bool dry) {
    final was = _vocalPreviewOn;
    if (was) _stopVocalPreview();
    setState(() => _vocalPreviewDry = dry);
    if (was) _toggleVocalPreview();
  }

  void _setVocalView(String view) {
    if (_vocalTake != null || _vocalStarting || _vocalFxBusy || _vocalView == view) return;
    _stopVocalPreview();
    setState(() => _vocalView = view);
  }

  Widget _vocalSoundSurface() {
    final vt = _trackIn(_sec.tracks, _activeId);
    final clips = vt.effectiveClips;
    final chain = _vocalChain;
    final effects = _vocalEffects(chain);
    final tune = _vocalTune(chain).firstOrNull;
    final clip = clips.firstOrNull;
    final canDry = clip != null && (clip.origPath ?? clip.fxSourcePath) != null && (clip.origPath ?? clip.fxSourcePath) != clip.path;
    final desk = VocalSoundSurface(
      accent: _meta.color,
      presetId: _vocalPresetOf(effects)?.id,
      autotune: tune == null ? 'off' : ((tune.params['strength'] as num?) ?? 0) >= 1 ? 'strong' : 'natural',
      // (ui-023 E: never an effect's code: the server's six have their
      // names, one this version does not know is "unknown effect")
      effects: [for (final f in effects) (type: f.type, label: vocalEffectLabel(L10n.of(context), f.type))],
      amount: _vocalFxAmount,
      hasTake: clips.isNotEmpty,
      busy: _vocalFxBusy || _vocalRestoreBusy,
      peaks: vt.clip,
      previewing: _vocalPreviewOn,
      previewDry: _vocalPreviewDry,
      canPreviewDry: canDry,
      onPreset: _pickVocalPreset,
      onAutotune: _pickVocalAutotune,
      onAddEffect: _addVocalEffect,
      onRemoveEffect: _removeVocalEffect,
      onAmount: (v) => setState(() => _vocalFxAmount = v),
      onReset:
          clips.any((c) => c.origPath != null || c.fxSourcePath != null) || (clips.isEmpty && chain.isNotEmpty)
              ? _resetVocalSound
              : null,
      onPreview: _toggleVocalPreview,
      onPreviewDry: _setVocalPreviewDry,
      onGoRecord: () => _setVocalView('record'),
    );
    // ui-023 D: the same values and presses in a phone's layout
    return _desktop ? desk : PhoneVocalSoundSurface(data: desk);
  }

  /// The desktop take is in: the section's lane is this take, with the
  /// sound that was on the take before (or was picked for it) put on.
  Future<bool> _commitVocalDeskTake(List<double> peaks, String? path) async {
    if (path == null) return false;
    // (the take is aligned to the section: autotune must keep its length)
    final chain = [
      for (final f in _vocalChain)
        if (f.type == 'autotune') (f..params['preserveLength'] = true) else f,
    ];
    final section = _sec;
    final persisted = await LoopStorage.copyVocal(path, widget.song.id, section.id);
    if (!mounted) return false;
    if (persisted == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L10n.of(context).ltRecSaveFailed), duration: const Duration(milliseconds: 1600)),
      );
      return false;
    }
    VocalClip? sounded;
    if (chain.isNotEmpty) {
      try {
        sounded = await _vocalRenderer(section.id).render(
          VocalClip(path: persisted, startStep: 0, durSteps: stepsForBars(section.bars), peaks: peaks),
          chain,
          bpm: _bpm,
          bars: section.bars,
        );
      } catch (e) {
        debugPrint('[vocal sound] not put on the new take: ${e.runtimeType}');
      }
      if (!mounted) return false;
      if (sounded == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(L10n.of(context).vocalSoundNotApplied), duration: const Duration(milliseconds: 2200)),
        );
      }
    }
    if (!identical(section, _sec)) return false;
    final replaced = _trackIn(_tracks, _vocalId).effectiveClips.isNotEmpty;
    _appendAudioTake(persisted, peaks, aligned: true, replace: true);
    if (replaced) _tellVocalReplaced();
    final done = sounded;
    if (done != null) {
      // the same undo step as the take itself
      setState(() {
        final t = _trackIn(_tracks, _vocalId);
        t.clips = [done];
        t.vocalPath = done.path;
        t.vocalOrigPath = done.origPath;
        t.clip = done.peaks;
      });
      _invalidateVocalMix();
    }
    _vocalSoundPending.remove(_activeId);
    return true;
  }

  /// ui-023 C: the first time a phone's take replaces one that was there,
  /// it says how to layer voices instead. Once per device.
  void _tellVocalReplaced() {
    final prefs = LoopPrefs.instance;
    if (_desktop || prefs.vocalReplaceTold.value || !mounted) return;
    prefs.setVocalReplaceTold();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const ValueKey('vocal-replace-notice'),
        content: Text(L10n.of(context).phoneVocalOverdubTip),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  /// The lines of the waveform box: beats and bars of the section, or the
  /// sections of the song.
  List<VocalRulerMark> _vocalRulerMarks(bool song) {
    if (!song) {
      final beats = _bars * kBeatsPerBar;
      return [
        for (var i = 0; i < beats; i++)
          (
            at: i / beats,
            label: i % kBeatsPerBar == 0 ? '${i ~/ kBeatsPerBar + 1}' : '${i ~/ kBeatsPerBar + 1}.${i % kBeatsPerBar + 1}',
            strong: i % kBeatsPerBar == 0,
          ),
      ];
    }
    final l = L10n.of(context);
    final total = math.max(1, _songTotalBars);
    var at = 0;
    final marks = <VocalRulerMark>[];
    for (var i = 0; i < _sections.length; i++) {
      final s = _sections[i];
      final bars = s.bars * s.repeats;
      marks.add((at: at / total, label: l.vocalSongBars(s.name, bars), strong: true));
      at += bars;
    }
    return marks;
  }

  Widget _vocalDeskSurface() {
    final l = L10n.of(context);
    final take = _vocalTake;
    final song = take?.song ?? _vocalSong;
    final clip = song ? _songVocalPeaks : _trackIn(_sec.tracks, _activeId).clip;
    final peaks = clip != null && clip.isNotEmpty ? clip : null;
    final marks = _vocalRulerMarks(song);
    final accent = _meta.color;
    if (!_pc) {
      _watchVocalRoute();
    } else if (!_vocalRouteAsked) {
      _vocalRouteAsked = true;
      headsetRoute().then((route) {
        if (mounted && route != _vocalRoute) setState(() => _vocalRoute = route);
      });
    }
    // ui-023 A: a phone's (ui-029: a tablet's) take without the click shows
    // the beat
    final silent = !_pc && take != null && take.route == HeadsetRoute.none;
    Widget surface(RecordTakeView? state) => ValueListenableBuilder<double>(
      valueListenable: _playStep,
      builder: (context, step, _) {
        // the line follows playback of what the box shows
        final playingSong = _songSection != null;
        final at =
            state != null || !_playing || playingSong != song
                ? null
                : step / math.max(1, song ? (_songSteps ?? 1) : _steps);
        return VocalRecordSurface(
          accent: accent,
          peaks: peaks,
          marks: marks,
          take: state,
          onRecord: _startVocalTake,
          playhead: at,
          phone: !_desktop,
          beat: silent ? _vocalBeat : null,
          bpm: _bpm,
          note: _vocalHeard ? null : l.vocalRecNoBacking,
        );
      },
    );
    if (take == null) return surface(null);
    final backing = take.route != HeadsetRoute.none;
    return VocalTake(
      key: _vocalTakeKey,
      accent: accent,
      bpm: _bpm,
      bars: take.song ? _songTotalBars : _bars,
      headset: take.route,
      keyTonic: _keyRoot,
      scale: _engineScale[_scale] ?? _scale,
      latencyMs: LoopPrefs.instance.vocalLatencyMs.value,
      onClick: backing ? (accent) => _audio.click(accent) : null,
      startBacking: backing ? (take.song ? _startSongBacking : _startHumBacking) : null,
      stopBacking: backing ? (take.song ? _stopSongBacking : _stopHumBacking) : null,
      onDone: take.song ? _commitSongVocal : _commitVocalDeskTake,
      onBeat:
          silent
              ? (beat, countIn) => _vocalBeat.tick(
                beat: beat % kBeatsPerBar + 1,
                accent: beat % kBeatsPerBar == 0,
                countIn: countIn,
              )
              : null,
      screen: (context, state) => surface(RecordTakeView.vocal(state, L10n.of(context))),
      onExit: _vocalTakeOver,
    );
  }

  /// ui-023 A: the phone's record side: the button and the waveform box,
  /// and under them (when something is recorded) the row of what can be
  /// done with the take.
  Widget _phoneVocalSurface() {
    final song = _vocalTake?.song ?? _vocalSong;
    final has = song ? _songVocalPath != null : _trackIn(_sec.tracks, _activeId).effectiveClips.isNotEmpty;
    final free = _vocalTake == null && !_vocalStarting && !_vocalFxBusy && _songSection == null;
    // (a whole-song take has no place for a sound, a trim or notes)
    final section = !song && free;
    return Column(
      children: [
        Expanded(child: _vocalDeskSurface()),
        if (has) ...[
          const SizedBox(height: 4),
          PhoneVocalActions(
            accent: _meta.color,
            onAgain: free ? _startVocalTake : null,
            onCut: section ? _openVocalEditor : null,
            onConvert: section ? () => _openVocalEditor(convertImmediately: true) : null,
            onDelete: free ? _clearVocalTake : null,
            soundLabel: _vocalSoundLabel(L10n.of(context)),
            onSound: section ? () => _setVocalView('sound') : null,
          ),
        ],
      ],
    );
  }

  /// A button of the vocal tool row (off when [onTap] is null).
  Widget _vocalTool(String key, IconData icon, String label, VoidCallback? onTap, {Color? color, String? tooltip}) {
    final fg = color ?? LT.t1;
    final button = Opacity(
      opacity: onTap == null ? .4 : 1,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        child: GestureDetector(
          key: ValueKey(key),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: LT.surface2,
              borderRadius: BorderRadius.circular(LTRadius.pill),
              border: Border.all(color: color == null ? LT.border : color.withValues(alpha: .5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Ms(icon, size: 16, color: color ?? LT.t2),
                const SizedBox(width: 6),
                Text(label, maxLines: 1, style: LTType.inter(size: 12, weight: FontWeight.w700, color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }

  /// The vocal screen's tools: the range, edit, to MIDI, what is on the
  /// take, (until the sound screen, E-2) autotune and "original".
  List<Widget> _vocalTools() {
    final l = L10n.of(context);
    final locked = _vocalTake != null || _vocalStarting;
    final song = _vocalSong;
    final vt = _activeTrack;
    final has = vt.effectiveClips.isNotEmpty;
    final section = !song && has && !locked && _songSection == null;
    Widget range(String value, String label, {required bool enabled}) {
      final on = (song ? 'song' : 'section') == value;
      final chip = Opacity(
        opacity: enabled ? 1 : .4,
        child: Semantics(
          button: true,
          selected: on,
          enabled: enabled,
          child: GestureDetector(
            key: ValueKey('vocal-range-$value'),
            behavior: HitTestBehavior.opaque,
            onTap: enabled ? () => setState(() => _vocalRange = value) : null,
            child: Container(
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? LT.lime : Colors.transparent,
                borderRadius: BorderRadius.circular(LTRadius.pill),
              ),
              child: Text(label, style: LTType.inter(size: 11, weight: FontWeight.w700, color: on ? LT.bg : LT.t2)),
            ),
          ),
        ),
      );
      return value == 'song' && !_songRangeOk ? Tooltip(message: l.vocalRangeSongOff, child: chip) : chip;
    }

    Widget view(String value, String label) {
      final on = _vocalView == value;
      return Semantics(
        button: true,
        selected: on,
        enabled: !locked,
        child: GestureDetector(
          key: ValueKey('vocal-view-$value'),
          behavior: HitTestBehavior.opaque,
          onTap: locked ? null : () => _setVocalView(value),
          child: Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? LT.lime : Colors.transparent,
              borderRadius: BorderRadius.circular(LTRadius.pill),
            ),
            child: Text(label, style: LTType.inter(size: 11, weight: FontWeight.w700, color: on ? LT.bg : LT.t2)),
          ),
        ),
      );
    }

    Widget pill(List<Widget> children) => Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: LT.surface2,
        borderRadius: BorderRadius.circular(LTRadius.pill),
        border: Border.all(color: LT.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
    final divider = Container(width: 1, height: 20, margin: const EdgeInsets.symmetric(horizontal: 8), color: LT.border);
    // ui-010 E-2: "Sound | Record", where the melody has "Pads | Grid"
    final views = Opacity(
      opacity: locked ? .5 : 1,
      child: pill([view('sound', l.vocalViewSound), view('record', l.vocalViewRecord)]),
    );
    if (_vocalSoundView) return [views];
    return [
      views,
      divider,
      pill([
        range('section', l.vocalRangeSection, enabled: !locked),
        range('song', l.vocalRangeSong, enabled: !locked && _songRangeOk),
      ]),
      divider,
      _vocalTool('vocal-edit', LtIcons.cut, l.ltVocalEdit, section ? _openVocalEditor : null),
      const SizedBox(width: 6),
      _vocalTool('vocal-convert', LtIcons.piano, l.ltMidiTitle, section ? () => _openVocalEditor(convertImmediately: true) : null),
      const SizedBox(width: 6),
      // what is on the take: a click goes to the sound side
      _vocalTool('vocal-sound-chip', LtIcons.graphicEq, _vocalSoundLabel(l), !song && !locked ? () => _setVocalView('sound') : null, color: _meta.color),
      // (2026-12-01) how the singer listens, where the program cannot tell
      // (ui-029 H: a tablet knows; it says how the take will be recorded,
      // and has the switch only where the device cannot be asked)
      if (_pc ? _vocalRoute == HeadsetRoute.none : _vocalRouteUnknown) ...[
        const SizedBox(width: 6),
        // (ui-028: one switch with the hum screens; on, a take plays the
        // backing and the click)
        ListenModeSwitch(id: 'vocal-backing-toggle', enabled: !locked),
      ] else if (!_pc) ...[
        const SizedBox(width: 6),
        ListenModeStatus(earphones: _vocalEarphones),
      ],
    ];
  }

  // ── ui-010 E-3: the instrument recording screen's record side and tools ──
  Widget _guitarRecordSurface(BuildContext context, RecordTakeView? take, VoidCallback onRecord) {
    final track = _trackIn(_sec.tracks, _activeId);
    final clip = track.clip;
    final accent = _meta.color;
    final marks = _vocalRulerMarks(false);
    // a take stopped before the section's end is that much of the box
    final first = track.effectiveClips.firstOrNull;
    final span = first == null || first.durSteps <= 0 ? 1.0 : first.durSteps / math.max(1, _steps);
    return ValueListenableBuilder<double>(
      valueListenable: _playStep,
      builder:
          (context, step, _) => VocalRecordSurface(
            accent: accent,
            peaks: clip != null && clip.isNotEmpty ? clip : null,
            marks: marks,
            take: take,
            onRecord: onRecord,
            span: span,
            playhead: take != null || !_playing || _songSection != null ? null : step / math.max(1, _steps),
          ),
    );
  }

  /// A two-part switch of the tool row (the lime one is on).
  Widget _toolSwitch(List<({String key, String label, bool on, VoidCallback? onTap, String? tooltip})> parts) => Container(
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      color: LT.surface2,
      borderRadius: BorderRadius.circular(LTRadius.pill),
      border: Border.all(color: LT.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final p in parts)
          () {
            final chip = Opacity(
              opacity: p.onTap == null && !p.on ? .4 : 1,
              child: Semantics(
                button: true,
                selected: p.on,
                enabled: p.onTap != null,
                child: GestureDetector(
                  key: ValueKey(p.key),
                  behavior: HitTestBehavior.opaque,
                  onTap: p.onTap,
                  child: Container(
                    height: 24,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: p.on ? LT.lime : Colors.transparent,
                      borderRadius: BorderRadius.circular(LTRadius.pill),
                    ),
                    child: Text(p.label, style: LTType.inter(size: 11, weight: FontWeight.w700, color: p.on ? LT.bg : LT.t2)),
                  ),
                ),
              ),
            );
            return p.tooltip == null ? chip : Tooltip(message: p.tooltip!, child: chip);
          }(),
      ],
    ),
  );

  List<Widget> _guitarTools() {
    final l = L10n.of(context);
    final locked = _guitarTaking;
    final sound = _guitarSoundView;
    final divider = Container(width: 1, height: 20, margin: const EdgeInsets.symmetric(horizontal: 8), color: LT.border);
    final views = _toolSwitch([
      (key: 'guitar-view-sound', label: l.guitarViewSound, on: sound, onTap: locked ? null : () => setState(() => _guitarView = 'sound'), tooltip: null),
      (key: 'guitar-view-record', label: l.guitarViewRecord, on: !sound, onTap: locked ? null : () => setState(() => _guitarView = 'record'), tooltip: null),
    ]);
    if (sound) {
      return [
        views,
        divider,
        Text(l.guitarConnected, style: LTType.inter(size: 11, color: LT.t3)),
        const SizedBox(width: 8),
        ValueListenableBuilder<GuitarStatus>(
          valueListenable: _guitarStatus,
          builder:
              (context, status, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 30,
                    constraints: const BoxConstraints(maxWidth: 240),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: LT.surface2,
                      borderRadius: BorderRadius.circular(LTRadius.pill),
                      border: Border.all(color: LT.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Ms(LtIcons.cable, size: 16, color: _meta.color),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            status.input ?? l.guitarNoDevice,
                            key: const ValueKey('guitar-device-name'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LTType.inter(size: 12, weight: FontWeight.w700, color: status.input == null ? LT.t2 : LT.t1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // the input level: it moves while the engine listens
                  ExcludeSemantics(
                    child: Container(
                      key: const ValueKey('guitar-input-level'),
                      width: 96,
                      height: 8,
                      alignment: Alignment.centerLeft,
                      decoration: BoxDecoration(color: LT.surface3, borderRadius: BorderRadius.circular(4)),
                      child: FractionallySizedBox(
                        widthFactor: status.active ? math.sqrt(status.peak.clamp(0.0, 1.0)) : 0,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: status.peak >= .99 ? LT.danger : LT.lime,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _vocalTool(
                    'guitar-listen',
                    status.active ? LtIcons.volumeUp : LtIcons.volumeOff,
                    status.active ? l.guitarListenOn : l.guitarListen,
                    () => _guitarListenRequest.value++,
                    color: status.active ? LT.lime : null,
                  ),
                ],
              ),
        ),
      ];
    }
    final has = _activeTrack.effectiveClips.isNotEmpty;
    final pedals = _guitarPedals[_activeId]?.enabled.where((e) => e != GuitarEffect.amp).length ?? 0;
    return [
      views,
      divider,
      _toolSwitch([
        (key: 'guitar-range-section', label: l.vocalRangeSection, on: true, onTap: null, tooltip: null),
        (key: 'guitar-range-song', label: l.vocalRangeSong, on: false, onTap: null, tooltip: l.guitarSongRangeOff),
      ]),
      divider,
      _vocalTool('guitar-edit', LtIcons.cut, l.ltVocalEdit, has && !locked && _songSection == null ? _openVocalEditor : null),
      const SizedBox(width: 6),
      _vocalTool('guitar-sound-chip', LtIcons.graphicEq, l.guitarSoundChip(pedals), locked ? null : () => setState(() => _guitarView = 'sound'), color: _meta.color),
    ];
  }

  Future<void> _openVocalRecord() async {
    if (Platform.isWindows && _activeId.startsWith('${kGuitarInputTrack.id}_x')) {
      await _openGuitarBoard();
      return;
    }
    _audio.ensure();
    if (_playing) _stopAll();
    final route = await headsetRoute();
    final canMonitorBacking = route != HeadsetRoute.none;
    if (!mounted) return;
    showVocalRecordModal(
      context,
      accent: _meta.color,
      bpm: _bpm,
      bars: _bars,
      headset: route,
      keyTonic: _keyRoot,
      scale: _engineScale[_scale] ?? _scale,
      latencyMs: LoopPrefs.instance.vocalLatencyMs.value,
      onClick: canMonitorBacking ? (accent) => _audio.click(accent) : null,
      startBacking: canMonitorBacking ? _startHumBacking : null,
      stopBacking: canMonitorBacking ? _stopHumBacking : null,
      onDone: (peaks, path) => _commitVocal(peaks, path, aligned: true),
    );
  }

  // ── song-level vocal: one continuous take over the WHOLE song ─────────
  Future<void> _openSongVocalRecord() async {
    _audio.ensure();
    if (_playing) _stopAll();
    final route = await headsetRoute();
    final canMonitorBacking = route != HeadsetRoute.none;
    if (!mounted) return;
    showVocalRecordModal(
      context,
      accent: LT.pink,
      bpm: _bpm,
      bars: _songTotalBars, // record the whole arrangement as one long "loop"
      headset: route,
      keyTonic: _keyRoot,
      scale: _engineScale[_scale] ?? _scale,
      latencyMs: LoopPrefs.instance.vocalLatencyMs.value,
      onClick: canMonitorBacking ? (accent) => _audio.click(accent) : null,
      startBacking: canMonitorBacking ? _startSongBacking : null,
      stopBacking: canMonitorBacking ? _stopSongBacking : null,
      onDone: _commitSongVocal,
    );
  }

  // Full-song backing while recording the song vocal: play every section's
  // instrument lanes from step 0 (no vocals — they'd bleed into the take).
  void _startSongBacking() {
    _audio.ensure();
    _stopClock();
    final flat = flattenSong(
      _sections,
      variationSeed: _seed,
      groove: _grooveCtx,
    );
    _songSelfTimed = flat.selfTimed;
    final disp = _songDisplay(flat);
    _playStep.value = 0;
    _freshThisLoop.clear();
    setState(() {
      _songSection = disp;
      _songSteps = flat.steps;
      _songVocalSched = null;
      _playing = true;
    });
    _startClock();
  }

  void _stopSongBacking() {
    _stopClock();
    _audio.stopAll();
    _playStep.value = 0;
    if (mounted) {
      setState(() {
        _playing = false;
        _songSection = null;
        _songSteps = null;
        _litMidis.value = const {};
      });
    }
  }

  Future<bool> _commitSongVocal(List<double> peaks, String? path) async {
    if (path == null) return false;
    final persisted = await LoopStorage.copyVocal(path, widget.song.id, 'song');
    if (!mounted) return false;
    if (persisted == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(L10n.of(context).ltRecSaveFailed),
          duration: const Duration(milliseconds: 1600),
        ),
      );
      return false;
    }
    _pushUndo();
    setState(() {
      _songVocalPath = persisted;
      _songVocalPeaks = peaks;
      _songVocalBpm = _bpm;
      _songVocalBars = _songTotalBars;
    });
    return true;
  }

  void _clearSongVocal() {
    if (_songVocalPath == null) return;
    if (_songVocalActive) _stopVocal();
    _pushUndo();
    setState(() {
      _songVocalActive = false;
      _songVocalPath = null;
      _songVocalPeaks = null;
      _songVocalBpm = null;
      _songVocalBars = null;
    });
  }

  // ── autotune (server-side WORLD vocoder; non-destructive) ─────────
  void _openAutotune() {
    if (_playing) _stopAll();
    final l = L10n.of(context);
    showLtModal(
      context,
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Ms(LtIcons.autoFix, size: 18, color: LT.pink),
              const SizedBox(width: 8),
              Text(
                l.ltEditorAutotuneTitle,
                style: LTType.inter(
                  size: 16,
                  weight: FontWeight.w800,
                  color: LT.t1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            l.ltEditorAutotuneSub(_keyRoot, ltScaleLabel(l, _scale)),
            textAlign: TextAlign.center,
            style: LTType.inter(size: 12, color: LT.t2),
          ),
          const SizedBox(height: 18),
          _autotunePresetRow(
            l.ltEditorAutotuneNatural,
            l.ltEditorAutotuneNaturalSub,
            () => _applyAutotune(strength: 0.7, retuneMs: 120),
          ),
          const SizedBox(height: 10),
          _autotunePresetRow(
            l.ltEditorAutotuneStrong,
            l.ltEditorAutotuneStrongSub,
            () => _applyAutotune(strength: 1.0, retuneMs: 40),
          ),
        ],
      ),
    );
  }

  Widget _autotunePresetRow(String title, String sub, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.of(context).pop();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: LT.surface2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: LT.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: LTType.inter(
                      size: 14,
                      weight: FontWeight.w700,
                      color: LT.t1,
                    ),
                  ),
                  Text(sub, style: LTType.inter(size: 11, color: LT.t2)),
                ],
              ),
            ),
            const Ms(LtIcons.chevronRight, size: 18, color: LT.t3),
          ],
        ),
      ),
    );
  }

  /// Autotune EVERY take on the vocal lane, not just the first one.
  ///
  /// A lane can hold several clips (one per overdub) and each is a separate
  /// file. Tuning only `vocalPath` left the other takes dry with no indication
  /// that they had been skipped (audit C16). Each clip keeps its own dry
  /// original so Revert restores the whole lane.
  Future<void> _applyAutotune({
    required double strength,
    required double retuneMs,
  }) async {
    final vid = _vocalId;
    final t = _trackIn(_tracks, vid);
    final clips = t.effectiveClips;
    if (clips.isEmpty) return;
    // blocking progress dialog for the server round-trip. Capture the root
    // navigator BEFORE any await — if this State unmounts mid-flight the
    // barrier dialog must still be popped or the app stays blocked forever.
    final nav = Navigator.of(context, rootNavigator: true);
    var dialogOpen = true;
    final progress = ValueNotifier<int>(0);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: LT.pink),
                if (clips.length > 1) ...[
                  const SizedBox(height: 12),
                  ValueListenableBuilder<int>(
                    valueListenable: progress,
                    builder:
                        (c, done, _) => Text(
                          L10n.of(
                            c,
                          ).ltEditorAutotuneProgress(done + 1, clips.length),
                          style: const TextStyle(color: LT.t2, fontSize: 12),
                        ),
                  ),
                ],
              ],
            ),
          ),
    );
    try {
      final renderer = vocalFxRenderer(widget.song.id, _sec.id);
      final tuned = <VocalClip>[];
      for (final clip in clips) {
        tuned.add(
          await renderer.render(
            clip,
            [
              ...clip.fx,
              FxNode(
                type: 'autotune',
                params: {
                  'keyTonic': _keyRoot,
                  'scale': _engineScale[_scale] ?? _scale,
                  'strength': strength,
                  'retuneMs': retuneMs,
                  'preserveLength': t.vocalAligned,
                },
              ),
            ],
            bpm: _bpm,
            bars: _bars,
          ),
        );
        progress.value = tuned.length;
      }
      if (!mounted) return;
      _pushUndo();
      setState(() {
        t.clips = tuned;
        t.vocalOrigPath = tuned.first.origPath;
        t.vocalPath = tuned.first.path;
        t.clip = tuned.first.peaks;
      });
      _invalidateVocalMix();
      _audio.prepareVocal(LoopStorage.resolveVocal(tuned.first.path));
    } catch (e) {
      debugPrint('[autotune] failed: $e');
      if (mounted) {
        final message =
            e is EngineApiException
                ? e.message
                : L10n.of(context).ltEditorAutotuneFailed;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            duration: Duration(milliseconds: 1600),
          ),
        );
      }
    } finally {
      // pop unconditionally via the captured navigator — the `!mounted` early
      // return above also exits through here, so the dialog always closes.
      if (dialogOpen) {
        dialogOpen = false;
        nav.pop(); // progress dialog
      }
      progress.dispose();
    }
  }

  bool _vocalConversionOpen = false;

  Future<void> _convertDroppedClip(
    VocalClipDrag source,
    String targetId,
  ) async {
    if (_vocalConversionOpen || _songSection != null) return;
    final section = _sec;
    final clips = section.tracks[source.trackId]?.effectiveClips;
    if (clips == null ||
        source.clipIndex >= clips.length ||
        clips[source.clipIndex].path != source.clip.path) {
      return;
    }
    final target = _editMetas.where((m) => m.id == targetId).firstOrNull;
    if (target == null || target.kind != TrackKind.pitched) return;
    _vocalConversionOpen = true;
    _stopAll();
    try {
      final conversion = await showVocalMidiSheet(
        context,
        clip: clips[source.clipIndex],
        bpm: _bpm,
        bars: section.bars,
        keyRoot: _keyRoot,
        scale: _scale,
        swing: _swing,
        initialProgram: _instruments[targetId] ?? target.defaultProgram,
      );
      if (!mounted || conversion == null || !identical(section, _sec)) return;
      _pushUndo();
      setState(() {
        final id = 'melody_x${DateTime.now().microsecondsSinceEpoch}';
        addVocalMidiTrack(_sections, section.id, id, conversion);
        _instruments[id] = conversion.program;
        _activeId = id;
        _inputModes[id] = 'grid';
      });
    } finally {
      _vocalConversionOpen = false;
    }
  }

  // Open the clip editor (trim/fade/gain + sound processing). Returns the
  // edited vocal TrackData; we swap it in, push undo, and re-prepare playback.
  Future<void> _openVocalEditor({bool convertImmediately = false}) async {
    _stopAll();
    final section = _sec;
    final vid = _vocalId;
    final t = _trackIn(_tracks, vid);
    if (t.effectiveClips.isEmpty) return;
    final edited = await openVocalEditor(
      context,
      vocal: t,
      bpm: _bpm,
      bars: _sec.bars,
      songId: widget.song.id,
      sectionId: section.id,
      keyRoot: _keyRoot,
      scale: _scale,
      swing: _swing,
      convertImmediately: convertImmediately,
    );
    if (edited == null || !mounted || !identical(section, _sec)) return;
    _pushUndo();
    _stopVocal();
    setState(() {
      _tracks[vid] = edited.vocal;
      final conversion = edited.converted;
      if (conversion != null) {
        final id = addVocalMidiTrack(
          _sections,
          section.id,
          'melody_x${DateTime.now().microsecondsSinceEpoch}',
          conversion,
          useEmptyMelodyLane: _guided,
        );
        _instruments[id] = conversion.program;
        _activeId = id;
        _inputModes[id] = 'grid';
        if (_guided && id != 'melody') {
          _trackGuidedExit('editor');
          _guided = false;
        }
      }
    });
    _invalidateVocalMix(); // edits change the lane → rebounce
    final first = edited.vocal.vocalPath;
    if (first != null) _audio.prepareVocal(LoopStorage.resolveVocal(first));
  }

  /// Restore the dry take on every clip that has one (audit C16 — the whole
  /// lane is tuned, so the whole lane reverts).
  bool _vocalRestoreBusy = false;
  Future<void> _revertAutotune() async {
    if (_vocalRestoreBusy) return;
    final section = _sec;
    final vid = _vocalId;
    final t = _trackIn(_tracks, vid);
    final clips = t.effectiveClips;
    if (!clips.any((c) => c.origPath != null || c.fxSourcePath != null)) return;
    final before = jsonEncode(t.toJson());
    final bpm = _bpm;
    // (the sound screen shows "changing the sound" while this runs)
    setState(() => _vocalRestoreBusy = true);
    _stopAll();
    try {
      final renderer = vocalFxRenderer(widget.song.id, section.id);
      final restored = <VocalClip>[];
      // Load every original before the single undoable commit. One missing
      // file must not leave a half-restored lane or erase its history.
      for (final c in clips) {
        restored.add(
          c.origPath != null || c.fxSourcePath != null
              ? await renderer.restoreOriginal(c, bpm: bpm, bars: section.bars)
              : c.copy(),
        );
      }
      if (!mounted ||
          !identical(section, _sec) ||
          !identical(t, _tracks[vid]) ||
          _bpm != bpm ||
          jsonEncode(t.toJson()) != before) {
        return;
      }
      _pushUndo();
      setState(() {
        t.clips = restored;
        t.vocalPath = restored.first.path;
        t.vocalOrigPath = restored.first.origPath;
        t.clip = restored.first.peaks;
      });
      _invalidateVocalMix();
      _audio.prepareVocal(LoopStorage.resolveVocal(restored.first.path));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(L10n.of(context).ltVocalEditorProcessFailed)),
        );
      }
    } finally {
      _vocalRestoreBusy = false;
      if (mounted) setState(() {});
    }
  }

  // Play the loop (clock + clicks) from the downbeat so the user hums in time.
  // Starts at step 0 so the recording's t=0 aligns with the grid.
  void _startHumBacking() {
    _audio.ensure();
    _stopClock();
    _playStep.value = 0;
    _freshThisLoop.clear();
    setState(() => _playing = true);
    _startClock();
  }

  void _stopHumBacking() {
    _stopClock();
    _audio.stopAll();
    // The hum modal calls this from its dispose: the editor may already be
    // gone (its notifiers disposed), or the tree is being finalized (no
    // setState now). ui-001 stage 5 makes humming the primary button.
    if (!mounted) return;
    _playStep.value = 0;
    void reset() {
      if (!mounted) return;
      setState(() {
        _playing = false;
        _litMidis.value = const {};
      });
    }

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => reset());
    } else {
      reset();
    }
  }

  // Send the hum recording to the FastAPI humming→MIDI engine, map its notes
  // (seconds → steps) into the active track. Failures keep the recording for retry.
  // LoopTap scale name -> backend Scale literal (schemas.py). Only 'pentatonic'
  // differs; minor/major/dorian match.
  static const _engineScale = {'pentatonic': 'minor_pentatonic'};

  // ── guided: the hummed take, kept to compare with the melody ─────────
  int? _humRecordedMs;
  String? _guidedTakePath;
  // Older successful takes may still be referenced by undo/redo snapshots.
  final Set<String> _guidedTakeFiles = {};
  AudioPlayer? _takePlayer;
  bool _playingTake = false;

  Future<String?> _copyGuidedTake(String audioPath) async {
    try {
      final src = File(audioPath);
      if (!await src.exists()) return null;
      final ext = audioPath.contains('.') ? audioPath.substring(audioPath.lastIndexOf('.')) : '.wav';
      final dest = '${src.parent.path}/humtrack_guided_take_${widget.song.id}_${DateTime.now().microsecondsSinceEpoch}$ext';
      await src.copy(dest);
      return dest;
    } catch (_) {
      // comparison just isn't offered
      return null;
    }
  }

  void _deleteQuietly(String path) {
    try {
      File(path).deleteSync();
    } catch (_) {}
  }

  Future<void> _toggleTake() async {
    final path = _guidedTakePath;
    if (path == null) return;
    if (_playingTake) {
      await _takePlayer?.stop();
      if (mounted) setState(() => _playingTake = false);
      return;
    }
    _stopAll();
    final player = _takePlayer ??= AudioPlayer()
      ..onPlayerComplete.listen((_) {
        if (mounted) setState(() => _playingTake = false);
      });
    setState(() => _playingTake = true);
    try {
      await player.play(DeviceFileSource(path));
    } catch (_) {
      if (mounted) setState(() => _playingTake = false);
    }
  }

  void _listenMelody() {
    if (_playingTake) {
      _takePlayer?.stop();
      setState(() => _playingTake = false);
    }
    _listenGuided();
  }

  Future<HumConversionResult> _humConvert(HumConversionRequest request) async {
    if (!mounted || request.cancelled) {
      return const HumConversionResult.cancelled();
    }
    final audioPath = request.audioPath;
    final drums = _meta.kind == TrackKind.drums;
    final guidedMelody = _guided && !drums;
    // Analyze for the required length without changing the current song. The
    // new length, notes and comparison take commit together after success.
    var conversionBars = _bars;
    if (guidedMelody) {
      final ms = _humRecordedMs;
      if (ms != null) {
        final barMs = kBeatsPerBar * 60000 / _bpm;
        final need = (ms / barMs).ceil();
        final fit = const [1, 2, 4, 8, 16].firstWhere(
          (b) => b >= need,
          orElse: () => 16,
        );
        if (fit > conversionBars) conversionBars = fit;
      }
    }
    // The request is built for THIS section/lane/tempo/key; if any of them
    // changes during the network wait, the result no longer fits — offer a
    // retry (against the new target) instead of writing it somewhere else.
    final section = _sec;
    final activeId = _activeId;
    final track = _activeTrack;
    final bpm = _bpm;
    final bars = _bars;
    final keyRoot = _keyRoot;
    final scale = _scale;
    bool targetChanged() =>
        !identical(_sec, section) ||
        _activeId != activeId ||
        !identical(_activeTrack, track) ||
        _bpm != bpm ||
        _bars != bars ||
        _keyRoot != keyRoot ||
        _scale != scale ||
        _songSection != null;
    final opts = eng.AnalyzeOptions(
      // snap to the song's chosen key/scale (LoopTap's in-key guarantee)
      autoKey: false,
      pitchAssistant: true,
      assistAggressive: true,
      keyTonic: _keyRoot,
      scale: _engineScale[_scale] ?? _scale,
      asDrums: drums,
      tempoBpm: _bpm,
      quantizeGrid: 16,
      // loop-grid mode: backend hard-snaps to the fixed grid and returns integer
      // step/dur_steps (de-swung, deduped, loop-bounded) — no client re-rounding.
      loopQuantize: true,
      loopBars: conversionBars,
      stepsPerBar: kStepsPerBeat * kBeatsPerBar,
      swing: _swing,
    );
    // Nothing is mutated (and no undo entry pushed) until the engine has
    // answered AND produced notes — a failure leaves the track exactly as it
    // was and offers a retry; no silent generated filler (C12).
    try {
      final res = await (widget.humEngine ?? EngineApi()).analyze(
        audioPath,
        opts,
        cancelToken: request.cancelToken,
      );
      if (!mounted || request.cancelled) {
        return const HumConversionResult.cancelled();
      }
      if (targetChanged()) throw const _HumTargetChanged();
      final sps = 60 / bpm / kStepsPerBeat;
      final steps = conversionBars * kStepsPerBeat * kBeatsPerBar;
      final t = track;
      var count = 0;
      if (drums) {
        final out = <DrumNote>[];
        for (final n in res.notes) {
          // backend loop mode stamps integer step; fall back to seconds→step.
          final step = n.step ?? (n.start / sps).round();
          if (step < 0 || step >= steps) continue;
          final kind = _drumKind(n);
          if (kind == null) continue;
          if (t.drumNotes.any((x) => x.kind == kind && x.step == step)) {
            continue;
          }
          if (out.any((x) => x.kind == kind && x.step == step)) continue;
          out.add(DrumNote(kind: kind, step: step));
        }
        if (out.isEmpty) throw StateError('no drums');
        _pushUndo();
        setState(() {
          t.drumNotes.addAll(out);
          // ui-010 B.5: a sound that landed on a row the track no longer
          // shows (the hi-hat row was taken away ...) gets its row back, in
          // every section, so the new notes are on screen
          if (trackNameKind(_meta) == TrackNameKind.drums) {
            final rows = [
              for (final s in drumSpecsFor(t.drumKinds ?? _meta.drumKinds)) s.kind,
            ];
            final back = {for (final n in out) n.kind}.difference(rows.toSet());
            if (back.isNotEmpty) {
              final next = drumRowsSorted([...rows, ...back]);
              for (final s in _sections) {
                s.tracks[_activeId]?.drumKinds = List.of(next);
              }
            }
          }
        });
        count = out.length;
      } else {
        // snap each note onto the active grid's in-key rows so it always lands
        // on a visible row (and stays in-key)
        final ladder = _padWindow;
        final pitched = res.notes.where((n) => n.kind != 'percussive').toList();
        // shift the whole phrase into the grid's octave first (keeps contour,
        // avoids octave wrap when the hum is sung above/below the grid range)
        final shift = _phraseOctaveShift(pitched.map((n) => n.pitch), ladder);
        final out = <PitchNote>[];
        for (final n in pitched) {
          // backend loop mode stamps integer step/dur_steps; fall back to seconds.
          final step = n.step ?? (n.start / sps).round();
          if (step < 0 || step >= steps) continue;
          final dur = (n.durSteps ?? math.max(1, (n.duration / sps).round()))
              .clamp(1, steps - step);
          final r = _snapToLadder(n.pitch + shift, ladder);
          var sourceMidi = n.pitchOriginal + shift;
          while (sourceMidi < ladder.first.midi - 6) {
            sourceMidi += 12;
          }
          while (sourceMidi > ladder.last.midi + 6) {
            sourceMidi -= 12;
          }
          out.add(
            PitchNote(
              midi: r.midi,
              freq: r.freq,
              step: step,
              dur: dur,
              sourceMidi: sourceMidi,
              confidence: n.confidence.clamp(0, 1),
              assisted: n.assisted || sourceMidi != r.midi,
              locked:
                  _activeId == 'melody' && (_generationLocks['melody'] ?? true),
            ),
          );
        }
        if (out.isEmpty) throw StateError('no notes');
        // Copy only a valid new melody; don't overwrite the previous original
        // while a retry can still fail or be discarded.
        final take = guidedMelody ? await _copyGuidedTake(audioPath) : null;
        if (!mounted || request.cancelled || targetChanged()) {
          if (take != null) _deleteQuietly(take);
          if (!mounted || request.cancelled) {
            return const HumConversionResult.cancelled();
          }
          throw const _HumTargetChanged();
        }
        _pushUndo();
        setState(() {
          if (guidedMelody) {
            t.pitchNotes.clear();
            _guidedKeyBase = null;
            _guidedTakePath = take;
            if (take != null) _guidedTakeFiles.add(take);
            for (final i in linkedIndices(_sections, _activeIdx)) {
              _sections[i].bars = conversionBars;
              _loopRanges.remove(_sections[i].id);
            }
          }
          t.pitchNotes.addAll(out);
          if (_desktop) {
            _humReveal = (
              track: activeId,
              section: _activeIdx,
              reveal: GridReveal(++_humRevealSerial, List.of(out)),
            );
          }
        });
        count = out.length;
      }
      // Only successful conversions replace the remembered groove source.
      _lastTakeOnsets = [
        for (final n in res.notes) (steps: n.start / sps, velocity: n.velocity),
      ];
      // the hum start shows the melody itself (its listen screen)
      if (!_humStart) _toast(L10n.of(context).ltEditorHumAdded(count));
      // Clarity: 분석 성공 + 분기(드럼/멜로딕) 태깅. noteCount 는 이벤트로 분포 확인.
      ProductAnalytics.instance.track(
        ProductEvent.analyzeCompleted,
        properties: {
          'feature': _guided ? 'guided_creation' : 'editor',
          'role': drums ? 'drum' : 'melodic',
        },
      );
      if (_guided) {
        ProductAnalytics.instance.track(
          ProductEvent.guidedConversionCompleted,
          properties: const {'feature': 'guided_creation'},
        );
      }
      return const HumConversionResult.success();
    } catch (e) {
      if (!mounted || request.cancelled) {
        return const HumConversionResult.cancelled();
      }
      // a moved target isn't an engine failure — keep it out of the metric.
      if (e is! _HumTargetChanged) _trackAnalyzeFailure(e);
      debugPrint('[hum] convert failed: $e');
      // The modal owns the take and keeps a persistent retry action. Returning
      // failure must never be mistaken for successfully inserting notes.
      return HumConversionResult.failure(_humErrorMessage(L10n.of(context), e));
    }
  }

  void _trackAnalyzeFailure(Object e) {
    var reason = 'unknown';
    if (e is StateError) {
      reason = 'no_notes';
    } else if (e is DioException) {
      final code = e.response?.statusCode;
      if (code == 413) {
        reason = 'too_long';
      } else if (code == 429) {
        reason = 'busy';
      } else if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        reason = 'connection';
      } else {
        reason = 'server';
      }
    }
    ProductAnalytics.instance.track(
      ProductEvent.analyzeFailed,
      properties: {
        'feature': _guided ? 'guided_creation' : 'editor',
        'error_code': reason,
      },
    );
  }

  /// User-facing reason a hum conversion failed. DioException → status-aware
  /// hints (413 too long, 429 busy, connect timeout = cold server); a run that
  /// simply found no notes says so; anything else is generic.
  String _humErrorMessage(L10n l, Object e) {
    if (e is DioException) {
      final code = e.response?.statusCode;
      if (code == 413) return l.ltEditorHumErrTooLong;
      if (code == 429) return l.ltEditorHumErrBusy;
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.sendTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        return l.ltEditorHumErrWaking;
      }
      return l.ltEditorHumErrGeneric;
    }
    if (e is StateError) return l.ltEditorHumErrNoNotes;
    return l.ltEditorHumErrGeneric;
  }

  // Fit an engine MIDI note onto the grid's in-key rows. The grid spans ~1
  // octave, so a hum sung higher/lower than the grid would otherwise clamp to
  // the top/bottom row. Instead we FOLD the note by whole octaves into the
  // grid's range first (preserving the melodic shape — a phrase sung an octave
  // up shifts down as a unit), then snap to the nearest in-key rung.
  // whole-octave shift to center the hummed phrase on the grid's range
  // Pure mapping helpers live in music/hum_map.dart (shared with the Python eval
  // mirror). These thin wrappers keep the call sites unchanged.
  int _phraseOctaveShift(Iterable<int> midis, List<Rung> ladder) =>
      phraseOctaveShift(midis, ladder);

  Rung _snapToLadder(int midi, List<Rung> ladder) => snapToLadder(midi, ladder);

  String? _drumKind(eng.Note n) => drumKind(n.drum, n.drumName, n.pitch);

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: const Duration(milliseconds: 1400),
      ),
    );
  }

  void _setBars(int b) {
    if (_songSection != null || _recording || _countDown > 0) return;
    _pushUndo();
    // linked sections keep one length (their notes are shared)
    final group = linkedIndices(_sections, _activeIdx).toList();
    setState(() {
      for (final i in group) {
        _sections[i].bars = b;
      }
    });
    for (final i in group) {
      _loopRanges.remove(_sections[i].id);
    }
    _loopRanges[_sec.id] = _selectedRange;
    _restartPhrase();
  }

  /// Tempo change. While playing, the clock is rebased at the current
  /// playhead so the new tempo takes over smoothly — recomputing elapsed
  /// beats at a new BPM would otherwise jump the playhead (a burst of missed
  /// triggers, or a stall) (C6).
  void _setBpm(int v) {
    if (v == _bpm) return;
    _pushUndo(coalesce: true); // one undo entry per ± hold / drag
    setState(() {
      _bpm = v;
      _dirty = true;
    });
    _vocalRevision++;
    _vocalMix.clear();
    if (_playing) {
      _silenceTracks();
      _startClock();
      _stopVocal();
      if (_songSection == null) {
        _startVocalIfAny();
      } else {
        _refreshSongVocals();
      }
    }
  }

  // ── ui-006 B: "start with a hum" (desktop) ────────────────────────
  /// The take's backing: clicks only. A melody that is being recorded again
  /// stays quiet (an empty section plays instead of the song).
  void _startHumStartBacking() {
    _humTakeClick = true;
    _humTakeOf = 'start'; // ui-028: through speakers the beat is shown
    _guidedPreviewSection = Section(id: _humQuietSection, name: '');
    _startHumBacking();
  }

  void _stopHumStartBacking() {
    _humTakeClick = false;
    _humTakeOf = null;
    _guidedPreviewSection = null;
    _clearHumBeat();
    _stopHumBacking();
  }

  void _stopHumStartSound() {
    if (_playing) _stopAll();
    _takePlayer?.stop();
    if (_playingTake && mounted) setState(() => _playingTake = false);
  }

  /// A chip of the listen screen: the melody's sound, at once. While the
  /// melody plays the next note has it; otherwise one note is heard.
  void _pickHumInstrument(int program) {
    final meta = trackById('melody');
    setState(() {
      _instruments['melody'] = program;
      _dirty = true;
    });
    _audio.setProgram(meta.channel, program);
    if (_playing || _playingTake) return;
    final notes = _tracks['melody']?.pitchNotes ?? const <PitchNote>[];
    _audio.playPitch(
      meta.channel,
      notes.isEmpty ? 60 : notes.first.midi,
      program: program,
      vol: _vol['melody'] ?? 0.85,
      durSec: 0.5,
    );
  }

  /// ← / "don't add" (already confirmed): no song is made.
  void _leaveHumStart() {
    if (_leaving) return;
    _leaving = true;
    _stopHumStartSound();
    _trackGuidedExit('back');
    Navigator.of(context).pop();
  }

  /// "Add this melody": the editor takes over, in the edit view, on the
  /// grid, with the notes on screen. ONE step can be taken back: the same
  /// song without the melody's notes (what was tried on the listen screen
  /// is not history). The song is saved now.
  void _applyHumStart() {
    final melody = _tracks['melody'];
    if (!_humStart || melody == null || melody.pitchNotes.isEmpty) return;
    _stopHumStartSound();
    final before = _capture();
    for (final s in before.sections) {
      s.tracks['melody']?.pitchNotes.clear();
    }
    _undo
      ..clear()
      ..add(before);
    _redo.clear();
    _lastUndoMs = 0;
    _trackGuidedExit('editor');
    setState(() {
      _playingTake = false;
      _guided = false;
      _humStart = false;
      _activeId = 'melody';
      _inputModes['melody'] = 'grid';
      // ui-024 E: the phone's edit view of the melody
      if (!_desktop) _phoneView = 'edit';
      _dirty = true;
      _humReveal = (
        track: 'melody',
        section: _activeIdx,
        reveal: GridReveal(++_humRevealSerial, List.of(melody.pitchNotes)),
      );
      _humApplied = true;
    });
    LoopPrefs.instance.desktopView.value = LoopPrefs.kDesktopViewEdit;
    _humAppliedTimer?.cancel();
    _humAppliedTimer = Timer(const Duration(seconds: 6), _dismissHumApplied);
    _commandsFocus.requestFocus();
    unawaited(_saveHumStart());
  }

  Future<void> _saveHumStart() async {
    final store = context.read<LoopStore>();
    final rev = _editRev;
    try {
      await store.upsert(_snapshot());
      ProductAnalytics.instance.track(
        ProductEvent.guidedSongSaved,
        properties: {
          'feature': 'guided_creation',
          'entry_source': _guidedEntrySource,
          'save_method': 'apply',
        },
      );
      if (!mounted) return;
      _saveErrorShown = false;
      setState(() => _markSaved(rev));
    } catch (_) {
      _handleSaveFailure();
    }
  }

  void _dismissHumApplied() {
    _humAppliedTimer?.cancel();
    _humAppliedTimer = null;
    if (_humApplied && mounted) setState(() => _humApplied = false);
  }

  Widget _humAppliedBar() {
    final l = L10n.of(context);
    return Semantics(
      liveRegion: true,
      child: Material(
        key: const ValueKey('hum-applied'),
        color: LT.surface3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LTRadius.control),
          side: const BorderSide(color: LT.borderStrong),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 10, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Ms(LtIcons.checkCircle, size: 16, color: LT.lime),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  l.humAppliedToast,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 13, weight: FontWeight.w600, color: LT.t1),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                key: const ValueKey('hum-applied-undo'),
                onPressed: _undoAction,
                style: TextButton.styleFrom(
                  foregroundColor: LT.lime,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(
                  l.humAppliedUndo,
                  style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.lime),
                ),
              ),
              const SizedBox(width: 2),
              if (InputKind.instance.keys)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: LT.borderStrong),
                ),
                child: Text(
                  desktopShortcutKeys(context, DesktopShortcutId.undo),
                  style: LTType.mono(size: 11, weight: FontWeight.w700, color: LT.t2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _listenGuided() {
    if (_playing) {
      _stopAll();
      setState(() => _guidedPreviewSection = null);
      return;
    }
    setState(() => _guidedPreviewSection = null);
    _togglePlay();
  }

  // ── persistence ───────────────────────────────────────────────────
  Song _snapshot() {
    final flat = flattenSong(_sections);
    return Song(
      id: widget.song.id,
      title: _title.trim().isEmpty ? 'Untitled loop' : _title.trim(),
      key: _keyRoot,
      scale: _scale,
      bpm: _bpm,
      swing: _swing,
      bars: _bars,
      vol: Map.of(_vol),
      pan: _savedPan(),
      mutes: Map.of(_mutes),
      instruments: Map.of(_instruments),
      generationLocks: Map.of(_generationLocks),
      trackNames: {
        // only tracks the song still has
        for (final e in _trackNames.entries)
          if (_sections.any((s) => s.tracks.containsKey(e.key))) e.key: e.value,
      },
      padSounds: _usedPadSounds,
      guitarBoards: {
        for (final e in _guitarPedals.entries)
          if (_sections.any((s) => s.extras.any((t) => t.id == e.key)))
            e.key: e.value.toJson(),
      },
      sections: _sections.map((s) => s.deepCopy()).toList(),
      updatedAt: DateTime.now(),
      wave: buildWave(flat),
      songVocalPath: _songVocalPath,
      songVocalPeaks: _songVocalPeaks,
      songVocalBpm: _songVocalBpm,
      songVocalBars: _songVocalBars,
      variationSeed: _variationSeed,
      grooves: List.of(_grooves),
      trackGrooves: Map.of(_trackGrooves),
      grooveAmount: _grooveAmount,
    );
  }

  /// Pans of tracks that still exist (a removed track's key is dropped).
  Map<String, double> _savedPan() {
    final ids = <String>{
      for (final t in kTracks) t.id,
      for (final s in _sections) ...s.extras.map((e) => e.id),
    };
    return {
      for (final e in _pan.entries)
        if (ids.contains(e.key) && e.value != 0) e.key: e.value,
    };
  }

  Future<void> _saveNow() async {
    if (_humStart) return; // ui-006 B: no song yet
    final rev = _editRev;
    try {
      await context.read<LoopStore>().upsert(_snapshot());
      _trackGuidedSave('manual');
    } catch (_) {
      ProductAnalytics.instance.track(
        _guided ? ProductEvent.guidedSongFailed : ProductEvent.songSaveFailed,
        properties: {
          'feature': _guided ? 'guided_creation' : 'editor',
          'error_code': 'local_save',
        },
      );
      _handleSaveFailure();
      return;
    }
    if (!mounted) return;
    _saveErrorShown = false;
    setState(() => _markSaved(rev, byHand: true));
  }

  /// A brand-new song the user never touched — not in the library yet, no
  /// notes / clips / takes, default title — doesn't earn a library slot (nor
  /// count against the free quota) just for being opened (C15).
  bool _isPristineNew(LoopStore store) {
    if (store.songs.any((s) => s.id == widget.song.id)) return false;
    final title = _title.trim();
    if (title.isNotEmpty && !LoopStore.kUntitledTitle.hasMatch(title)) return false;
    if (_songVocalPath != null) return false;
    for (final sec in _sections) {
      if (sec.extras.any((track) => _editedGuitarTracks.contains(track.id))) return false;
      for (final t in sec.tracks.values) {
        if (t.pitchNotes.isNotEmpty ||
            t.drumNotes.isNotEmpty ||
            t.effectiveClips.isNotEmpty) {
          return false;
        }
      }
    }
    return true;
  }

  // Leaving is in flight (back arrow / system back / edge swipe) — a second
  // request must not save + sweep + pop twice (C4).
  bool _leaving = false;
  bool _saveErrorShown = false;

  void _handleSaveFailure() {
    if (!mounted) return;
    setState(() {
      _dirty = true;
      _saveFailed = true;
    });
    if (!_saveErrorShown) showSongSaveError(context);
    _saveErrorShown = true;
  }

  // ui-007 F: the editor no longer opens the guided start (the top bar's
  // more menu is gone), so back always leaves through the save below. The
  // old "opened from the editor" flag was never set anywhere.
  void _guidedBack() {
    // ui-006 B: "back" on the hum start is its own ← (it asks before a
    // recording or a melody is thrown away, and saves nothing)
    if (_humStart) {
      _humStartKey.currentState?.back();
      return;
    }
    _backWithSave();
  }

  Future<void> _backWithSave() async {
    if (_leaving) return;
    _leaving = true;
    final done = Completer<bool>();
    _leaveDone = done.future;
    final store = context.read<LoopStore>();
    try {
      if (!_isPristineNew(store)) {
        final rev = _editRev;
        await store.upsert(_snapshot());
        _markSavedAt(rev);
        _trackGuidedSave('back');
      }
      // editor session over → undo stack (the last holder of replaced takes) is
      // gone, so unreferenced vocal files are safe to drop.
      await store.sweepVocals();
    } catch (e) {
      debugPrint('[edit] save on leave failed: $e');
      _leaving = false;
      done.complete(false);
      _handleSaveFailure();
      return; // Keep the editor and its undo history available for retry.
    }
    done.complete(true);
    if (mounted) {
      _trackGuidedExit('back');
      Navigator.of(context).pop();
    }
  }

  /// ui-012 (desktop), ui-025 B (phone): the export window opens for
  /// everyone; a free user meets the subscription window only on the
  /// window's button.
  Future<void> _exportOrPaywall() async {
    if (!mounted) return;
    // union of added instances across sections (kept consistent by _addTrack).
    final extras = <TrackRef>[];
    final seen = <String>{};
    for (final s in _sections) {
      for (final e in s.extras) {
        if (seen.add(e.id)) extras.add(e);
      }
    }
    // Fold mutes into the export volume map — the render's only per-lane level
    // control is CC7 from this map (buildMidi has no mute concept), and the
    // vocal mix gain comes from vol['vocal'] too. Muted = volume 0.
    final exportVol = Map.of(_vol);
    for (final e in _mutes.entries) {
      if (e.value) exportVol[e.key] = 0.0;
    }
    _syncChannelRoles(); // gt-003: the plan live playback uses
    final song = ExportSong(
      title: _title,
      songId: widget.song.id,
      sections: _sections,
      activeSection: _activeIdx,
      bpm: _bpm,
      swing: _swing,
      vol: exportVol,
      pan: _savedPan(),
      melodyProgram: _instruments['melody'] ?? 0,
      bassProgram: _instruments['bass'] ?? 33,
      melodyDecProgram: _instruments['melodyDec'] ?? 48,
      drumProgram: _instruments['drums'] ?? kDefaultDrumKit,
      extras: extras,
      instruments: Map.of(_instruments),
      trackNames: _trackDisplayNames,
      songVocalPath: _songVocalPath,
      variationSeed: _seed,
      groove: _grooveCtx,
      articulations: _artPlan,
    );
    // (the PC's drawer starts with a save window; a phone and a tablet make
    // the file in the app's folder and hand it to the share sheet)
    if (_pc) {
      await showDesktopExportDrawer(context, song);
    } else {
      await showPhoneExportSheet(context, song);
    }
  }

  // ── build ─────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    _syncLayout();
    // No tracks (ui-006 D; ui-024 D on a phone): the editor itself, with
    // the "no tracks yet" cards.
    final pitched = _isPitched;
    // ui-024 E: the phone's "start with a hum" follows the headset
    if (_phoneHumStart) _watchVocalRoute();
    // System back / edge-swipe goes through the same save + sweep as the back
    // arrow (C4) — the route never pops on its own.
    return DesktopCommands(
      enabled: _desktop,
      focusNode: _commandsFocus,
      viewToggle: _guided ? null : _toggleDesktopView,
      openEditor: _arrangeView && !_guided ? () => _openTrackEditor(_activeId) : null,
      renameTrack: _guided ? null : _renameActiveTrack,
      inspector: _guided ? null : () => _toggleInspector(),
      // ui-001 stage 5: never while recording / counting in, nor for a
      // vocal track (no hum to MIDI there)
      hum: () {
        if (_guided || _recording || _countDown > 0) return;
        if (trackById(_activeType).kind == TrackKind.vocal) return;
        if (_padTrack) return; // ui-010 C: no hum on the sample pad
        _openHum();
      },
      // ui-006 B: Space on the hum start = its own main button
      play: _humStart
          ? () {
            _humStartKey.currentState?.space();
          }
          : _takeRunning
          ? () {} // a take is running: Space does not stop its backing
          : _desktopPlaySection,
      playAll: _guided || _takeRunning ? null : _playSong,
      record: () {
        if (_guided) return;
        if (_vocalDesk) {
          _toggleVocalTake(); // ui-010 E-1
        } else if (_guitarDesk) {
          _guitarRecordRequest.value++; // ui-010 E-3
        } else if (_meta.kind != TrackKind.vocal) {
          _armRecord();
        }
      },
      save: _saveNow,
      undo: _undoAction,
      redo: _redoAction,
      // ui-001 stage 1. Not while recording / counting in (the audition bar's
      // range controls are locked then too), nor during a song preview.
      rangeLoop: () {
        if (_recording || _countDown > 0 || _songSection != null) return;
        _changeLoop(enabled: !_rangeLoop);
      },
      mixer: () {
        if (_recording || _countDown > 0) return;
        _openMixer();
      },
      help: () {
        if (_recording || _countDown > 0) return;
        showShortcutHelp(context);
      },
      duplicateLinked: () {
        final focused = FocusManager.instance.primaryFocus?.context;
        if (focused?.findAncestorWidgetOfExactType<EditableText>() != null) {
          return; // typing in a text field
        }
        if (_humStart) return;
        _duplicateSectionLinked(_activeIdx);
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          // ui-020 E (phone): back puts the open mixer away first
          if (!_desktop && _mixerOpen) {
            _closeMixerPanel();
            return;
          }
          _guidedBack();
        },
        child: Scaffold(
          backgroundColor: LT.bg,
          body: SafeArea(
            child: Stack(
              children: [
                if (_guided && _humStart)
                  Positioned.fill(
                    child: HumStartScreen(
                      key: _humStartKey,
                      phone: !_desktop,
                      bpm: _bpm,
                      bars: _bars,
                      notes: _tracks['melody']?.pitchNotes ?? const [],
                      steps: _steps,
                      playhead: _playStep,
                      playing: _playing,
                      playingTake: _playingTake,
                      hasTake: _guidedTakePath != null,
                      keyLabel:
                          '$_keyRoot ${ltScaleLabel(L10n.of(context), _scale)}',
                      program:
                          _instruments['melody'] ??
                          trackById('melody').defaultProgram,
                      onConvert: _humConvert,
                      onClick: _humCountClick,
                      startBacking: _startHumStartBacking,
                      stopBacking: _stopHumStartBacking,
                      // ui-028: through speakers the beat is shown
                      beat: _humBeat,
                      heard: _humHeard,
                      // (a phone and a tablet know how the singer listens: no
                      // switch; and they record with their own microphone)
                      listenSwitch: _pc,
                      micList: _pc,
                      beforeTake: _askHumListening,
                      onRecordedMs: (ms) => _humRecordedMs = ms,
                      maxMs: kGuidedHumMaxMs,
                      onListen: _listenMelody,
                      onPlayTake: _toggleTake,
                      onKey: _openKey,
                      onInstrument: _pickHumInstrument,
                      onApply: _applyHumStart,
                      onLeave: _leaveHumStart,
                      onStopSound: _stopHumStartSound,
                    ),
                  )
                else if (_guided)
                  Positioned.fill(
                    child: GuidedHumPanel(
                      hasNotes: _tracks.values.any(
                        (t) =>
                            t.pitchNotes.isNotEmpty ||
                            t.drumNotes.isNotEmpty ||
                            t.effectiveClips.isNotEmpty,
                      ),
                      hasMelody:
                          _tracks['melody']?.pitchNotes.isNotEmpty ?? false,
                      notes: _tracks['melody']?.pitchNotes ?? const [],
                      steps: _steps,
                      playhead: _playStep,
                      keyLabel: '$_keyRoot ${ltScaleLabel(L10n.of(context), _scale)}',
                      keyChanged: _guidedKeyChanged,
                      instrumentName: instrumentLabel(
                        'melody',
                        _instruments['melody'] ??
                            trackById('melody').defaultProgram,
                      ),
                      playing: _playing,
                      playingTake: _playingTake,
                      onBack: _guidedBack,
                      onRecord: () {
                        setState(() => _activeId = 'melody');
                        _openHum();
                      },
                      onRecordVocal: () {
                        setState(() => _activeId = 'vocal');
                        _openVocalRecord();
                      },
                      onSample: _openSampleWorkbench,
                      onPlayTake: _guidedTakePath == null ? null : _toggleTake,
                      onListen: _listenMelody,
                      onInstrument: _openInstrument,
                      onKey: _openKey,
                      onEdit: () {
                        _stopAll();
                        _takePlayer?.stop();
                        _trackGuidedExit('editor');
                        setState(() {
                          _playingTake = false;
                          _guided = false;
                        });
                      },
                    ),
                  )
                else
                  Column(
                    children: [
                      // ui-001 stage 1: desktop = one 52 px top bar with the
                      // transport. ui-020 A: the phone has its own one-row
                      // top bar with the transport, too.
                      if (_desktop) _desktopTopBar() else _phoneTopBar(),
                      // ui-001 stage 2: on desktop the sections live in the
                      // track header's section band (Arrangement.sectionBand).
                      if (_desktop)
                        Expanded(
                          // ui-006 D: a click anywhere puts the first-track
                          // bubble away (it never takes the click itself)
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: Listener(
                                  behavior: HitTestBehavior.translucent,
                                  onPointerDown: _firstTrackHint ? (_) => _dismissFirstTrackHint() : null,
                                  child: _editView
                                      ? _desktopEditWorkspace(pitched)
                                      : _desktopWorkspace(pitched),
                                ),
                              ),
                              // ui-006 C.3: what the MIDI file gave, for a
                              // few seconds, under the top bar
                              if (_midiNote != null)
                                Positioned(
                                  top: 10,
                                  left: 16,
                                  right: 16,
                                  child: Center(child: _midiNoteBar()),
                                ),
                              // ui-006 B.7: "melody added · undo"
                              if (_humApplied)
                                Positioned(
                                  top: 10,
                                  left: 16,
                                  right: 16,
                                  child: Center(child: _humAppliedBar()),
                                ),
                            ],
                          ),
                        )
                      else
                        // ui-020: the phone's arrange / edit view
                        Expanded(child: _phoneBody(pitched)),
                    ],
                  ),
                // Hide the overlay on the final "1" beat (not at 0) so the input
                // surface is already exposed one beat before recording starts —
                // the user can see the pads and play right on the downbeat.
                // ui-020 A: on the phone the count covers what is under the
                // top bar only (see _phoneBody), so stop and record still
                // take a press during the count-in.
                if (_countDown > 1 && (_desktop || _guided)) _countInOverlay(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// ui-013 A: a song that is not in the library yet and has something in it
  /// (opened from a MIDI file, or named in the new-song window) is "not
  /// saved" until its first save lands, even before the first edit. An
  /// untouched blank one has nothing to save ("Saved").
  bool _unsavedNewSong() {
    final store = context.read<LoopStore>();
    if (store.songs.any((s) => s.id == widget.song.id)) return false;
    return !_isPristineNew(store);
  }

  /// ui-001 stage 1: the desktop top bar. Same handlers as [_topBar] and the
  /// phone [TransportBar]; the save button is gone (12 s autosave + Ctrl+S),
  /// mixer and guided start moved to the more menu.
  Widget _desktopTopBar() {
    final l = L10n.of(context);
    return DesktopTopBar(
      titleController: _titleCtl,
      onTitleChanged: (v) {
        final wasDirty = _dirty;
        _pushUndo(coalesce: true); // one undo entry per typing burst
        _title = v;
        if (!wasDirty) setState(() {});
      },
      dirty: _dirty || _unsavedNewSong(),
      savedAt: _savedAt,
      savedByHand: _savedByHand,
      saveFailed: _saveFailed,
      onRetrySave: _saveNow,
      onBack: _backWithSave,
      metro: _metro,
      onMetro: (v) {
        setState(() => _metro = v);
        LoopPrefs.instance.setMetro(v); // keep Settings in sync + persist
      },
      countIn: _countIn,
      onCountIn: (v) => setState(() => _countIn = v),
      rangeLoop: _rangeLoop && _songSection == null,
      onLoop: () => _changeLoop(enabled: !_rangeLoop),
      playing: _playing && _songSection == null,
      songPlaying: _songSection != null,
      recording: _recording || _takeRunning,
      // ui-010 E-1, E-3: on a vocal / instrument track the button is the
      // screen's own record
      showRecord: trackById(_activeType).kind != TrackKind.vocal || _vocalDesk || _guitarDesk,
      onPlay: _takeRunning ? () {} : _desktopPlaySection,
      onPlayAll: _takeRunning ? () {} : _playSong,
      onStop:
          _vocalTake != null
              ? _stopVocalTake
              : _guitarTaking
              ? () => _guitarRecordRequest.value++
              : _stopAll,
      onRec:
          _vocalDesk
              ? _toggleVocalTake
              : _guitarDesk
              ? () => _guitarRecordRequest.value++
              : _armRecord,
      bpm: _bpm,
      onBpm: _setBpm,
      keyLabel: '$_keyRoot ${ltScaleLabel(l, _scale)}',
      onKey: _openKey,
      canUndo: _undo.isNotEmpty,
      canRedo: _redo.isNotEmpty,
      onUndo: _undoAction,
      onRedo: _redoAction,
      mixerOpen: _mixerOpen,
      onMixer: _openMixer,
      onShortcuts: () => showShortcutHelp(context),
      onExport: _exportOrPaywall,
      pro: context.select<LoopStore, bool>((s) => s.proActive),
      view: _noTracks ? LoopPrefs.kDesktopViewArrange : LoopPrefs.instance.desktopView.value,
      onView: _viewLocked || _guided ? null : _setDesktopView,
      noTracks: _noTracks,
    );
  }

  // ── ui-020: the phone editor ──────────────────────────────────────
  /// ui-020 A: the phone top bar (one row: back, title + save state,
  /// stop / play / record, the BPM and key chips, undo, redo, mixer,
  /// export). The bottom transport row is gone from the phone.
  Widget _phoneTopBar() {
    final l = L10n.of(context);
    final vocal = _meta.kind == TrackKind.vocal;
    return PhoneTopBar(
      title: _title,
      onTitle: _renameSongAsk,
      dirty: _dirty || _unsavedNewSong(),
      saveFailed: _saveFailed,
      onRetrySave: _saveNow,
      onBack: _backWithSave,
      view: _phoneView,
      onView: _viewLocked ? null : _setPhoneView,
      playing: _playing,
      recording: _recording || _vocalTake != null,
      // ui-023: a vocal track's record is its screen's own button (the
      // arrange view's record goes to the selected track's edit view
      // first). The instrument recording track has its window.
      canRecord: _phoneArrange || !vocal || _vocalScreen,
      playTip: _phoneArrange ? l.ltSectionPlaySong : l.topPlaySection,
      onPlay: _vocalTake != null ? () {} : _phonePlay,
      onStop: _vocalTake != null ? _stopVocalTake : _stopAll,
      onRec: _phoneRecord,
      bpm: _bpm,
      onBpm: _openPlaybackSettings,
      keyRoot: _keyRoot,
      keyScale: ltScaleLabel(l, _scale),
      onKey: _openKey,
      canUndo: _undo.isNotEmpty,
      canRedo: _redo.isNotEmpty,
      onUndo: _undoAction,
      onRedo: _redoAction,
      mixerOpen: _mixerOpen,
      onMixer: _openMixer,
      onExport: _exportOrPaywall,
    );
  }

  /// ui-025 E: the BPM chip opens the playback settings right under it
  /// (the tempo with "tap tempo", the metronome, the count-in, and the
  /// range loop on a second page: ui-030 C). The bar count is on the section row and "clear track"
  /// in the track's window; swing has no control (as on the desktop).
  void _openPlaybackSettings(Rect chip) {
    showPhonePlaybackSettings(
      context,
      anchor: chip,
      bpm: _bpm,
      onBpm: _setBpm,
      metro: _metro,
      onMetro: (v) {
        setState(() => _metro = v);
        LoopPrefs.instance.setMetro(v); // keep Settings in sync + persist
      },
      countIn: _countIn,
      onCountIn: (v) => setState(() => _countIn = v),
      // ui-030 C: the range loop is a page of the same window
      loop: PhoneLoop(
        view: () {
          final range = _selectedRange;
          return PhoneLoopView(
            bars: _bars,
            first: range.start ~/ 16 + 1,
            last: (range.end / 16).ceil(),
            ranged: _rangeLoop && _songSection == null,
            soloCount: _solos.length,
            bypassSolo: _bypassSolo,
            enabled: _songSection == null && !_recording && _countDown == 0,
          );
        },
        onBars: (first, last) => _changeLoop(range: PlaybackRange((first - 1) * 16, last * 16)),
        onRanged: (on) => _changeLoop(enabled: on),
        onRestart: _restartPhrase,
        onCompare: _compareSolo,
        onClearSolo: _clearSolo,
      ),
    );
  }

  /// A small window with one text field: the typed text, or null when it
  /// was put away. [key] names the field and the OK button for tests.
  Future<String?> _askName(String initial, {required String key}) async {
    final l = L10n.of(context);
    final field = TextEditingController(text: initial)
      ..selection = TextSelection(baseOffset: 0, extentOffset: initial.length);
    final typed = await showLtModal<String>(
      context,
      width: 380,
      child: Builder(
        builder:
            (context) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: ValueKey('$key-field'),
                  controller: field,
                  autofocus: true,
                  maxLines: 1,
                  cursorColor: LT.lime,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (v) => Navigator.of(context).pop(v),
                  style: LTType.inter(size: 15, weight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(minimumSize: const Size(64, 44)),
                      child: Text(l.cancel),
                    ),
                    FilledButton(
                      key: ValueKey('$key-ok'),
                      onPressed: () => Navigator.of(context).pop(field.text),
                      style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
                      child: Text(l.ok),
                    ),
                  ],
                ),
              ],
            ),
      ),
    );
    // (the window's closing animation still shows the field)
    WidgetsBinding.instance.addPostFrameCallback((_) => field.dispose());
    return typed;
  }

  /// ui-020 F: the track window (a long press on a track's name in the
  /// arrange view). The desktop track menu's handlers; Pan as the mixer
  /// sheet had it; move up / down and "turn groove off" are the phone's own.
  void _openPhoneTrackSheet(String id) {
    if (_desktop || _guided) return;
    if (!_orderedMetas(_sec).any((m) => m.id == id)) return;
    showPhoneTrackSheet(
      context,
      read: () {
        final l = L10n.of(context);
        final rows = _orderedMetas(_sec);
        final at = rows.indexWhere((m) => m.id == id);
        final meta = at < 0 ? _meta : rows[at];
        final data = _sec.tracks[id] ?? TrackData();
        final vocal = meta.kind == TrackKind.vocal;
        final count = switch (meta.kind) {
          TrackKind.drums => data.drumNotes.length,
          TrackKind.vocal => data.effectiveClips.length,
          _ => data.pitchNotes.length,
        };
        return PhoneTrackSheetData(
          name: _trackDisplayNames[id] ?? meta.label,
          // the desktop inspector's words
          summary:
              !vocal
                  ? l.inspectorSummary(count, _bars)
                  : count > 0
                  ? l.inspectorHasTake(_bars)
                  : l.inspectorNoTake,
          icon: meta.icon,
          color: meta.color,
          instrument:
              vocal
                  ? null
                  : instrumentLabel(
                    meta.kind == TrackKind.drums ? 'drums' : 'melody',
                    _instruments[id] ?? meta.defaultProgram,
                  ),
          pan: clampPan(_pan[id]),
          canMoveUp: at > 0,
          canMoveDown: at >= 0 && at < rows.length - 1,
          locked: _songSection != null || _viewLocked,
        );
      },
      onRename: () => _renameTrackAsk(id),
      onInstrument: () {
        setState(() => _activeId = id);
        _openInstrument();
      },
      onPan: (p) => _setPan(id, p),
      onPanReset: () => _resetPan(id),
      onDuplicate: () => _duplicateTrack(id),
      onClear: () {
        setState(() => _activeId = id);
        _clearTrack();
      },
      onDelete: () => _deleteTrackAsk(id),
      onMoveUp: () => _moveTrack(id, -1),
      onMoveDown: () => _moveTrack(id, 1),
    );
  }

  /// ui-020 F: a blank name goes back to the kind's name (as on the desktop).
  Future<void> _renameTrackAsk(String id) async {
    final typed = await _askName(_trackDisplayNames[id] ?? '', key: 'phone-track-name');
    if (typed == null || !mounted) return;
    if (typed.trim() == (_trackDisplayNames[id] ?? '')) return;
    _renameTrack(id, typed);
  }

  /// ui-020 F: track [id] one row up (-1) or down (1), in every section.
  void _moveTrack(String id, int dir) {
    final ids = _orderedMetas(_sec).map((m) => m.id).toList();
    final at = ids.indexOf(id);
    final to = at + dir;
    if (at < 0 || to < 0 || to >= ids.length) return;
    _reorderTracks(at, to);
  }

  /// ui-020 C: the section tools' "Name" (one undo step; a blank name is
  /// not taken).
  Future<void> _renameSectionAsk(int idx) async {
    if (idx < 0 || idx >= _sections.length) return;
    final section = _sections[idx];
    final typed = await _askName(section.name, key: 'phone-section-name');
    if (typed == null || !mounted) return;
    final next = typed.trim();
    final at = _sections.indexOf(section);
    if (next.isEmpty || at < 0 || next == section.name) return;
    _renameSection(at, next);
  }

  /// ui-020 A: a press on the title renames the song (one undo step).
  Future<void> _renameSongAsk() async {
    final typed = await _askName(_title, key: 'phone-title');
    if (typed == null || !mounted) return;
    final next = typed.trim();
    if (next == _title) return;
    _pushUndo();
    setState(() {
      _title = next;
      _titleCtl.text = next;
    });
  }

  /// ui-020 A: one play button. Playing = pause (a whole-song preview
  /// stops); stopped = this section in the edit view, the whole song in the
  /// arrange view. (The desktop has two buttons and no such rule.)
  void _phonePlay() {
    if (_noTracks || _takeRunning) return;
    if (_songSection != null) {
      _stopAll();
    } else if (_playing || !_phoneArrange) {
      _togglePlay();
    } else {
      _playSong();
    }
  }

  /// ui-020 A: record. From the arrange view it first shows the selected
  /// track's edit view (the pads have to be on screen); a vocal track only
  /// gets its screen, where it records.
  void _phoneRecord() {
    if (_noTracks) return;
    final away = _phoneArrange || _mixerOpen;
    if (away && !_recording && _countDown == 0 && _vocalTake == null) {
      setState(() {
        _phoneView = 'edit';
        _mixerOpen = false; // the pads have to show
      });
    }
    if (_meta.kind == TrackKind.vocal) {
      // ui-023 A: on its screen the button does what the screen's does
      if (_vocalScreen && (!away || _vocalTake != null)) _toggleVocalTake();
      return;
    }
    _armRecord();
  }

  /// The track chip's list: every track with the names the desktop shows.
  List<PhoneTrackEntry> _phoneTrackEntries() {
    final names = _trackDisplayNames;
    return [
      for (final m in _orderedMetas(_sec))
        PhoneTrackEntry(
          id: m.id,
          name: names[m.id] ?? m.label,
          detail:
              m.kind == TrackKind.vocal
                  ? ''
                  : instrumentLabel(
                    m.kind == TrackKind.drums ? 'drums' : 'melody',
                    _instruments[m.id] ?? m.defaultProgram,
                  ),
          icon: m.icon,
          color: m.color,
        ),
    ];
  }

  /// ui-020 B, C: everything under the phone top bar.
  Widget _phoneBody(bool pitched) {
    final solo = SoloStatusNotice(
      issues: soloIssues(
        tracks: _effectiveTracks,
        metas: _metasFor(_songSection ?? _sec),
        solos: _solos,
        mutes: _mutes,
        volumes: _vol,
        range: _playRange,
        steps: _steps,
        bypass: _bypassSolo,
        names: _trackDisplayNames,
      ),
      onOpenVelocity:
          _songSection == null
              ? (id) => setState(() {
                _activeId = id;
                _inputModes[id] = 'grid';
                _phoneView = 'edit';
              })
              : null,
    );
    return Stack(
      children: [
        Positioned.fill(child: _phoneViewBody(pitched, solo)),
        // ui-024 F: what the MIDI file gave, for a few seconds
        if (_midiNote != null)
          Positioned(top: 6, left: 16, right: 16, child: Center(child: _midiNoteBar())),
        // ui-020 E: the mixer covers the view, never the top bar
        if (_mixerOpen)
          Positioned.fill(
            child: PhoneMixerPanel(
              tracks: _orderedMetas(_songSection ?? _sec),
              names: _trackDisplayNames,
              vol: _vol,
              mutes: _mutes,
              solos: _solos,
              onVol: _setVol,
              onToggleSolo: _toggleSolo,
              onToggleMute: _toggleMute,
              onClose: _closeMixerPanel,
            ),
          ),
        // (hidden on the final "1" beat, so the pads show one beat early)
        if (_countDown > 1) _countInOverlay(),
      ],
    );
  }

  /// ui-024 D: the phone's editor with no tracks, in either view: the track
  /// kind cards in one row, and "you can make a track by humming".
  Widget _phoneNoTracks() {
    final l = L10n.of(context);
    final locked = _viewLocked || _songSection != null;
    return Center(
      key: const ValueKey('phone-no-tracks'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l.noTracksTitle,
              textAlign: TextAlign.center,
              style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.t1),
            ),
            const SizedBox(height: 14),
            IgnorePointer(
              ignoring: locked,
              child: TrackKindCards(
                singleRow: true,
                // (the instrument recording is the desktop's)
                instrument: false,
                onPick: (type) {
                  _addTrack(type);
                  // the new track's edit view
                  if (!_noTracks) setState(() => _phoneView = 'edit');
                },
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              key: const ValueKey('no-tracks-hum'),
              style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed:
                  locked
                      ? null
                      : () {
                        _addTrack('melody');
                        if (_noTracks) return;
                        setState(() => _phoneView = 'edit');
                        _openHum();
                      },
              child: Text(l.noTracksHum, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.lime)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _phoneViewBody(bool pitched, Widget solo) {
    if (_noTracks) return _phoneNoTracks();
    if (_phoneArrange) {
      return Column(
        children: [
          PhoneSectionRow(
            sections: _sections,
            activeIdx: _activeIdx,
            toolsOpen: _phoneSectionTools && _songSection == null,
            locked: _viewLocked || _songSection != null,
            onTap: (i) {
              if (i == _activeIdx) {
                setState(() => _phoneSectionTools = !_phoneSectionTools);
              } else {
                _switchSection(i);
                setState(() => _phoneSectionTools = true);
              }
            },
            onAdd: _addSection,
            onMove: _moveSectionTo,
            onMenu: _openSectionMenu,
            onRename: () => _renameSectionAsk(_activeIdx),
            onBars: _setBars,
            onRepeats: (r) => _setRepeats(_activeIdx, r),
            onDuplicate: () => _duplicateSection(_activeIdx),
            onDelete: () => _deleteSectionAsk(_activeIdx),
          ),
          solo,
          Expanded(child: ClipAtMinHeight(minHeight: 72, child: _timelinePanel())),
        ],
      );
    }
    return Column(
      children: [
        solo,
        _phoneToolRow(pitched),
        Expanded(child: ClipAtMinHeight(minHeight: 64, child: _surfacePanel())),
      ],
    );
  }

  /// ui-020 B, ui-021 A: the edit view's tool row (40 px). The track chip and
  /// the section being edited scroll with the buttons of the surface when the
  /// screen is narrow; "hum" and "more" stay at the right end.
  ///
  /// A melody / bass track on its pads: pads | grid, single | chord | power
  /// (melody only), the octave. Its "more": the pad range, the instrument,
  /// notes from a MIDI file. A drum track keeps what it had (PWO-03).
  Widget _phoneToolRow(bool pitched) {
    final l = L10n.of(context);
    final height =
        MediaQuery.textScalerOf(context).scale(13) > 18 ? 48.0 : 40.0;
    final pads = _inputMode == 'pads';
    final left = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PhoneTrackChip(
          tracks: _phoneTrackEntries(),
          activeId: _activeId,
          height: height,
          // the same as a press on a track row: playback goes on
          onPick: (id) => setState(() => _activeId = id),
          onAdd: _songSection == null && !_viewLocked ? _openAddTrack : null,
        ),
        PhoneSectionPick(
          names: [for (final s in _sections) s.name],
          details: [for (final s in _sections) l.sectionChipBars(s.bars)],
          activeIdx: _activeIdx,
          height: height,
          onPick: _viewLocked ? null : _switchSection,
        ),
        // (the instrument, and a drum track's kit, are in "more")
        if (_hasInputToggle) ...[
          const SizedBox(width: 6),
          PhoneSegments<String>(
            id: 'phone-surface',
            height: height,
            value: _inputMode,
            onChanged: _setInputMode,
            options: [
              PhoneSegment('pads', 'pads', label: l.ltEditorModePads),
              PhoneSegment('grid', 'grid', label: l.ltEditorModeGrid),
            ],
          ),
        ],
        // ui-023 D: sound | record, where a melody has pads | grid
        if (_vocalScreen) ...[
          const SizedBox(width: 6),
          PhoneSegments<String>(
            id: 'phone-vocal-view',
            height: height,
            enabled: _vocalTake == null && !_vocalStarting && !_vocalFxBusy,
            value: _vocalSoundView ? 'sound' : 'record',
            onChanged: _setVocalView,
            options: [
              PhoneSegment('sound', 'sound', label: l.vocalViewSound),
              PhoneSegment('record', 'record', label: l.vocalViewRecord),
            ],
          ),
        ],
        // ui-023 A: which take the vocal screen shows and records
        if (_vocalScreen && !_vocalSoundView) ...[
          const SizedBox(width: 6),
          PhoneSegments<String>(
            id: 'phone-vocal-range',
            height: height,
            enabled: _vocalTake == null && !_vocalStarting,
            value: _vocalSong ? 'song' : 'section',
            onChanged: (v) => setState(() => _vocalRange = v),
            options: [
              PhoneSegment('section', 'section', label: l.vocalRangeSection),
              PhoneSegment(
                'song',
                'song',
                label: l.vocalRangeSong,
                enabled: _songRangeOk,
                tooltip: _songRangeOk ? null : l.vocalRangeSongOff,
              ),
            ],
          ),
        ],
        // ui-022 B: the drum grid's two tools
        if (_meta.kind == TrackKind.drums && !pads) ...[
          const SizedBox(width: 6),
          PhoneSegments<bool>(
            id: 'phone-drum-tool',
            height: height,
            value: _phoneDrumErase,
            onChanged: (v) => setState(() => _phoneDrumErase = v),
            options: [
              PhoneSegment(false, 'add', icon: LtIcons.edit, tooltip: l.drumToolAdd),
              PhoneSegment(true, 'erase', icon: LtIcons.eraser, tooltip: l.gridToolErase),
            ],
          ),
        ],
        // ui-022 part 2, C: the drum track's sounds ("3/8": rows of eight)
        if (_phoneDrumTrack) ...[
          const SizedBox(width: 6),
          Pill(
            key: const ValueKey('phone-drum-sounds'),
            label: l.phoneDrumSounds(_beatKinds.length, kDrumRowsMax),
            icon: LtIcons.add,
            onTap: _songSection != null || _viewLocked ? null : _openPhoneDrumSounds,
          ),
        ],
        // ui-022 part 2, D: the recorded sounds (a phone listens to them)
        if (_padTrack) ...[
          const SizedBox(width: 6),
          Pill(
            key: const ValueKey('phone-my-sounds'),
            label: l.padSoundMine,
            icon: LtIcons.graphicEq,
            onTap: _songSection != null || _viewLocked ? null : _openMySounds,
          ),
        ],
        // melody pads: what a pad plays (one note, the key's triad, a power
        // chord). The bass always plays one note.
        if (_meta.group == 'melody' && pads) ...[
          const SizedBox(width: 6),
          PhoneSegments<String>(
            id: 'phone-pad-mode',
            height: height,
            value:
                _powerOn
                    ? 'power'
                    : _chordOn
                    ? 'chord'
                    : 'single',
            onChanged:
                (v) => setState(() {
                  _chordMode[_activeId] = v == 'chord';
                  _powerMode[_activeId] = v == 'power';
                }),
            options: [
              PhoneSegment('single', 'single', label: l.gridAddSingle),
              PhoneSegment('chord', 'chord', label: l.gridAddChord),
              PhoneSegment('power', 'power', label: l.ltEditorPowerChord),
            ],
          ),
        ],
        // ui-021 B, C: the grid's three tools, and what the add tool puts
        // in (one note, or the chord on it: a long press picks its kind)
        if (pitched && !pads) ...[
          const SizedBox(width: 6),
          PhoneSegments<PhoneGridTool>(
            id: 'phone-tool',
            height: height,
            value: _phoneGrid.tool,
            onChanged: (v) => _phoneGrid.tool = v,
            options: [
              PhoneSegment(PhoneGridTool.add, 'add', icon: LtIcons.edit, tooltip: l.gridToolAdd),
              PhoneSegment(PhoneGridTool.pick, 'pick', icon: LtIcons.selectTool, tooltip: l.gridToolPick),
              PhoneSegment(PhoneGridTool.erase, 'erase', icon: LtIcons.eraser, tooltip: l.gridToolErase),
            ],
          ),
          const SizedBox(width: 6),
          PhoneSegments<bool>(
            id: 'phone-add',
            height: height,
            enabled: _phoneGrid.tool == PhoneGridTool.add,
            value: _phoneGrid.chord,
            onChanged: (v) => _phoneGrid.chord = v,
            options: [
              PhoneSegment(false, 'single', label: l.gridAddSingle),
              PhoneSegment(
                true,
                'chord',
                label: l.gridAddChord,
                onLongPress: () => _phoneGrid.chordSettings?.call(),
              ),
            ],
          ),
        ],
        if (pitched && pads) ...[
          const SizedBox(width: 6),
          PhoneOctave(
            label: l.inspectorOctave,
            value: _octave,
            height: height,
            onChanged: _setOctave,
            downTooltip: l.ltEditorOctaveDown,
            upTooltip: l.ltEditorOctaveUp,
          ),
        ],
      ],
    );
    return SizedBox(
      key: const ValueKey('phone-tool-row'),
      height: height,
      child: LayoutBuilder(
        builder:
            (context, box) => Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(left: 12, right: 6),
                    child: left,
                  ),
                ),
                // ui-023 B: how the singer listens (a phone knows: the
                // chip only says so)
                if (_vocalScreen && !_vocalSoundView)
                  PhoneListenChip(
                    earphones: _vocalEarphones,
                    height: height,
                    compact: box.maxWidth < 700,
                    onTap: _vocalRouteUnknown && _vocalTake == null && !_vocalStarting ? _askVocalListening : null,
                  ),
                // (no hum on the sample pad: a hum gives kick, snare and
                // hi-hat, which its pads may not have)
                if (_meta.kind != TrackKind.vocal && !_padTrack)
                  PhoneHumButton(
                    label: l.gridHum,
                    height: height,
                    // a narrow phone: the icon alone
                    compact: box.maxWidth < 700,
                    onTap: _openHum,
                  ),
                if (pitched || _meta.kind == TrackKind.drums || (_vocalScreen && !_vocalSoundView))
                  PhoneMoreButton(
                    tooltip: l.topBarMore,
                    height: height,
                    onTap: _openPhoneMore,
                  ),
                SizedBox(width: _meta.kind == TrackKind.vocal && !(_vocalScreen && !_vocalSoundView) ? 12 : 4),
              ],
            ),
      ),
    );
  }

  /// ui-022 part 2: the active track is a drum track on the phone (not a
  /// sample pad).
  bool get _phoneDrumTrack =>
      !_desktop &&
      _meta.kind == TrackKind.drums &&
      trackNameKind(_meta) == TrackNameKind.drums;

  /// ui-022 part 2, C: the "sounds n/8" chip.
  void _openPhoneDrumSounds() {
    showPhoneDrumSounds(
      context,
      rows: () => _beatKinds,
      onKinds: _setDrumKinds,
    );
  }

  /// "My sound sample": a sound that was recorded or brought from a file goes
  /// on the active vocal track, after what is there. (The old guide's
  /// button; ui-024 H: the phone's vocal screen has it in "more".)
  Future<void> _openSampleWorkbench() async {
    _stopAll();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => SampleWorkbench(
              bpm: _bpm,
              bars: _bars,
              onAdd: (peaks, path, steps) => _commitVocal(peaks, path, durationSteps: steps),
            ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// ui-021 A, F: "more" of a melody / bass track, on its pads or its grid.
  void _openPhoneMore(Rect anchor) {
    final l = L10n.of(context);
    if (_vocalScreen) {
      // ui-024 H: the one way to "my sound sample" now
      final free = _vocalTake == null && !_vocalStarting && !_vocalFxBusy && _songSection == null;
      showPhoneMoreMenu(
        context,
        anchor: anchor,
        items: [
          PhoneMoreAction('sample', LtIcons.graphicEq, l.ltSampleTitle, onTap: free ? _openSampleWorkbench : null),
        ],
      );
      return;
    }
    String range() {
      final w = _padWindow;
      return w.isEmpty ? '' : '${w.first.name}–${w.last.name}';
    }

    final track = _activeTrack;
    final recorded = track.effectiveClips.isNotEmpty;
    if (_meta.kind == TrackKind.drums) {
      // ui-022 part 2: the kit left the row; notes from a MIDI file
      showPhoneMoreMenu(
        context,
        anchor: anchor,
        items: [
          // a sample pad: one more pad (eight at most)
          if (_padTrack)
            PhoneMoreAction(
              'pad-add',
              LtIcons.add,
              l.phonePadAdd,
              onTap:
                  _songSection != null || _viewLocked || _beatKinds.length >= kDrumRowsMax
                      ? null
                      : _addPad,
            ),
          PhoneMoreAction(
            'kit',
            LtIcons.drums,
            l.phoneKitChange,
            onTap: _openInstrument,
          ),
          PhoneMoreAction(
            'midi',
            LtIcons.description,
            l.inspectorMidiImport,
            onTap:
                _songSection == null && !_viewLocked
                    ? () => _importMidiSection(_activeIdx)
                    : null,
          ),
        ],
      );
      return;
    }
    final prefs = LoopPrefs.instance;
    const rows = LoopPrefs.kPhoneGridRows;
    int rowIdx() => rows.indexOf(prefs.phoneGridRow.value).clamp(0, rows.length - 1);
    final view = _rollView.view;
    showPhoneMoreMenu(
      context,
      anchor: anchor,
      items: [
        if (_inputMode == 'pads')
          // (the pads are swiped to move the range too)
          PhoneMoreStepper(
            'range',
            LtIcons.swapHoriz,
            l.phonePadRange,
            value: range,
            canMinus: () => _windowOffset > 0,
            canPlus: () => _windowOffset < _maxWindow,
            onMinus: () => _setWindowOffset(_windowOffset - 1),
            onPlus: () => _setWindowOffset(_windowOffset + 1),
            minusTooltip: l.phonePadRangeDown,
            plusTooltip: l.phonePadRangeUp,
          )
        else ...[
          // ui-021 F: the grid's
          PhoneMoreAction(
            'paste',
            LtIcons.copy,
            l.gridPaste,
            onTap:
                _songSection == null && (_phoneGrid.canPaste?.call() ?? false)
                    ? () => _phoneGrid.paste?.call()
                    : null,
          ),
          PhoneMoreAction(
            'select-all',
            LtIcons.selectTool,
            l.ltSongsSelectAll,
            onTap:
                track.pitchNotes.isNotEmpty
                    ? () => _phoneGrid.selectAll?.call()
                    : null,
          ),
          PhoneMoreSwitch(
            'in-key',
            LtIcons.piano,
            l.gridKeyOnlyTitle,
            // (a song without a key has every row)
            enabled: () => _keyHighlight != null,
            value: () => _inKeyOnly,
            onChanged: (v) => unawaited(prefs.setGridInKeyOnly(v)),
          ),
          // (the saved value the old "scale snap" was: a new note off the
          // key goes to the nearest note of the key)
          PhoneMoreSwitch(
            'key-snap',
            LtIcons.autoFix,
            l.gridKeySnapTitle,
            enabled: () => _keyHighlight != null,
            value: () => _keyHighlight != null && prefs.scaleSnap.value,
            onChanged: (v) {
              unawaited(prefs.setScaleSnap(v));
              setState(() {});
            },
          ),
          PhoneMoreStepper(
            'rows',
            LtIcons.straighten,
            l.phoneRowSize,
            canMinus: () => rowIdx() > 0,
            canPlus: () => rowIdx() < rows.length - 1,
            onMinus: () => unawaited(prefs.setPhoneGridRow(rows[rowIdx() - 1])),
            onPlus: () => unawaited(prefs.setPhoneGridRow(rows[rowIdx() + 1])),
            minusTooltip: l.phoneRowSmaller,
            plusTooltip: l.phoneRowLarger,
          ),
          if (view != null)
            PhoneMoreStepper(
              'zoom',
              LtIcons.swapHoriz,
              l.phoneZoom,
              canMinus: () => view.zoom > 1,
              canPlus: () => view.zoom < view.maxZoom,
              onMinus: () => view.setZoom(view.zoom / 2),
              onPlus: () => view.setZoom(view.zoom * 2),
              minusTooltip: l.timelineZoomOut,
              plusTooltip: l.timelineZoomIn,
            ),
        ],
        PhoneMoreAction(
          'instrument',
          LtIcons.piano,
          l.trackMenuInstrument,
          onTap: _openInstrument,
        ),
        PhoneMoreAction(
          'midi',
          LtIcons.description,
          l.inspectorMidiImport,
          onTap:
              _songSection == null && !_viewLocked && !recorded
                  ? () => _importMidiSection(_activeIdx)
                  : null,
        ),
      ],
    );
  }

  Widget _inputToggle() {
    // ui-001 stage 4: 30 px tall in the desktop tool row
    return Container(
      padding: EdgeInsets.all(_desktop ? 2 : 3),
      decoration: BoxDecoration(
        color: LT.surface2,
        borderRadius: BorderRadius.circular(LTRadius.pill),
        border: Border.all(color: LT.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final v in const ['pads', 'grid'])
            GestureDetector(
              onTap: () => _setInputMode(v),
              child: Container(
                height: _desktop ? 24 : 26,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _inputMode == v ? LT.lime : Colors.transparent,
                  borderRadius: BorderRadius.circular(LTRadius.pill),
                ),
                child: Text(
                  v == 'pads'
                      ? L10n.of(context).ltEditorModePads
                      : L10n.of(context).ltEditorModeGrid,
                  style: LTType.inter(
                    size: 11,
                    weight: FontWeight.w700,
                    color: _inputMode == v ? LT.bg : LT.t2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Chord-mode toggle (melody-group pads only): pad tap places a diatonic triad.
  // Independent per track so melody and melody-fill can differ. Enabling chord
  // mode clears power mode (the two are mutually exclusive).
  Widget _chordToggle() => _chordKindToggle(
    label: L10n.of(context).chordModeChord,
    on: _chordOn,
    onTap:
        () => setState(() {
          final next = !_chordOn;
          _chordMode[_activeId] = next;
          if (next) _powerMode[_activeId] = false;
        }),
  );

  // Power-chord toggle (root + 5th + octave, no third). Mutually exclusive with
  // the chord toggle — enabling it clears chord mode.
  Widget _powerToggle() => _chordKindToggle(
    label: L10n.of(context).ltEditorPowerChord,
    on: _powerOn,
    onTap:
        () => setState(() {
          final next = !_powerOn;
          _powerMode[_activeId] = next;
          if (next) _chordMode[_activeId] = false;
        }),
  );

  Widget _chordKindToggle({
    required String label,
    required bool on,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: _desktop ? 30 : 32, // ui-001 stage 4: desktop tool row
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? LT.lime : LT.surface2,
          borderRadius: BorderRadius.circular(LTRadius.pill),
          border: Border.all(color: on ? LT.lime : LT.border),
        ),
        child: Text(
          label,
          style: LTType.inter(
            size: 11,
            weight: FontWeight.w700,
            color: on ? LT.bg : LT.t2,
          ),
        ),
      ),
    );
  }

  Widget _octaveStepper() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconBtn(
          icon: LtIcons.remove,
          size: 30,
          tooltip: L10n.of(context).ltEditorOctaveDown,
          onTap: () => _setOctave(_octave - 1),
        ),
        SizedBox(
          width: 46,
          child: Text(
            'Oct ${_octave > 0 ? '+' : ''}$_octave',
            textAlign: TextAlign.center,
            style: LTType.mono(size: 11, color: LT.t2),
          ),
        ),
        IconBtn(
          icon: LtIcons.add,
          size: 30,
          tooltip: L10n.of(context).ltEditorOctaveUp,
          onTap: () => _setOctave(_octave + 1),
        ),
      ],
    );
  }

  // Passive status chip showing the current pad range (melody/fill/bass). NOT a
  // control — the pads themselves are swiped to move the range.
  Widget _rangeReadout() {
    final w = _padWindow;
    if (w.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: LT.surface2,
          borderRadius: BorderRadius.circular(LTRadius.pill),
          border: Border.all(color: LT.border),
        ),
        child: Text(
          '${w.first.name}–${w.last.name}',
          style: LTType.mono(size: 11, weight: FontWeight.w700, color: LT.t2),
        ),
      ),
    );
  }

  Widget _desktopSurface() {
    final surface = _surface();
    if (!_desktop || _meta.kind == TrackKind.vocal) {
      return surface;
    }
    final pitched = _isPitched;
    final rungs = pitched ? _padWindow : <Rung>[];
    final specs =
        pitched
            ? <DrumSpec>[]
            : drumSpecsFor(
              _activeTrack.drumKinds ??
                  (_activeType == 'beatDec' ? _fillKinds : _meta.drumKinds),
            );
    final identity =
        '$_activeId:$_activeIdx:$_keyRoot:$_scale:$_octave:$_windowOffset:$_activeProgram:$_chordOn:$_powerOn';
    if (_beatDesk) {
      // ui-010 B.3: two hands, four keys each (A S D F / J K L ;), by pad
      // slot. The keys are written in the pads; no hint row.
      final slots = DrumHands.of([for (final s in specs) s.kind], samplePad: _padDesk).slots;
      return DesktopInstrument(
        capturePointerFocus: false,
        showKeyHints: false,
        group: kDrumHandsGroup,
        identity: '$identity:${slots.join(',')}',
        labels: [
          for (final kind in slots)
            kind == null ? '' : drumLabel(L10n.of(context), kind),
        ],
        onDown: (index) {
          final kind = slots[index];
          if (kind != null) _hitDrum(kind);
          return () {};
        },
        child: surface,
      );
    }
    return DesktopInstrument(
      // grid editors own their keyboard focus (selection shortcuts)
      capturePointerFocus: _inputMode != 'grid',
      // 편집 확대 and (ui-001 stage 2) the grid mode give the roll the
      // key-hint row's space; pad mode keeps it. Keys still play either way.
      showKeyHints: _inputMode != 'grid' && InputKind.instance.keys,
      group: pitched ? 'piano' : 'drums',
      identity: identity,
      labels:
          pitched
              ? rungs.map((r) => r.name).toList()
              : specs.map((s) => drumLabel(L10n.of(context), s.kind)).toList(),
      onDown: (index) {
        if (!pitched) {
          _hitDrum(specs[index].kind);
          return () {};
        }
        final rung = rungs[index];
        final track = _activeId;
        final section = _activeIdx;
        final ch = _meta.channel;
        final midis = _chordMidis(rung.midi);
        _pitchDown(rung);
        return () {
          for (final timer in _strumTimers) {
            timer.cancel();
          }
          _strumTimers.clear();
          for (final midi in midis) {
            _audio.noteOffLive(ch, midi);
          }
          if (mounted &&
              !_desktopClosing &&
              track == _activeId &&
              section == _activeIdx &&
              identity ==
                  '$_activeId:$_activeIdx:$_keyRoot:$_scale:$_octave:$_windowOffset:$_activeProgram:$_chordOn:$_powerOn') {
            _pitchUp(rung);
          } else {
            _pending.remove(rung.midi);
          }
        };
      },
      child: surface,
    );
  }

  Widget _surface() {
    final kind = _meta.kind;
    final src = _trackIn((_songSection ?? _sec).tracks, _activeId);
    if (kind == TrackKind.drums) {
      // Beat-Fill's pad sounds are user-assignable (per section); the main drums
      // use their fixed kinds. Match by TYPE, not id, so ADDED beat-fill
      // instances (TrackRef type 'beatDec', a distinct id) also get the
      // launchpad UI instead of falling back to the plain drum surface.
      final isFill = _activeType == 'beatDec' && src.drumKinds == null;
      final kinds = isFill ? _fillKinds : _meta.drumKinds;
      final specs = drumSpecsFor(kinds);
      final map = <String, Set<int>>{};
      for (final n in src.drumNotes) {
        (map[n.kind] ??= <int>{}).add(n.step);
      }
      if (_inputMode == 'grid' && !_desktop) {
        // ui-022 B: the phone's own grid (the whole width, cells a finger
        // can press, add | erase)
        return ValueListenableBuilder<double>(
          valueListenable: _playStep,
          builder:
              (_, ps, __) => ClipAtMinHeight(
                minHeight: 64,
                child: PhoneDrumGrid(
                  key: ValueKey('phone-drum-grid-$_activeId-$_activeIdx'),
                  specs: specs,
                  notes: src.drumNotes,
                  steps: _steps,
                  playStep: ps,
                  erase: _phoneDrumErase,
                  onToggle: _toggleDrumCell,
                  onEdit: _drumEditNotes,
                  enabled: _songSection == null,
                  // two fingers change the cell width and move the grid
                  twoFinger: true,
                ),
              ),
        );
      }
      if (_inputMode == 'grid') {
        return ValueListenableBuilder<double>(
          valueListenable: _playStep,
          builder:
              // its header / tool row need ~150 px (phone landscape is short)
              (_, ps, __) => ClipAtMinHeight(
                minHeight: 150,
                child: DrumGrid(
                key: ValueKey('drum-grid-$_activeId-$_activeIdx'),
                chrome: _desktop ? _gridChrome : null,
                // ui-011 D: no play-chance tools on any screen (the stored
                // chance still plays)
                showChance: false,
                showModeButtons: _desktop,
                // ui-010 B.1: the pads of both hands beside the grid
                onHit: _beatDesk ? _hitDrum : null,
                // ui-010 B.4: "+ sound" (not while recording)
                onKinds: _drumDesk && !_viewLocked ? _setDrumKinds : null,
                // ui-010 C: the sample pad's "sound" buttons and "+ pad"
                pads:
                    !_padDesk
                        ? null
                        : SamplePads(
                          onSound: _viewLocked || _songSection != null ? null : _openPadSound,
                          onAdd:
                              _viewLocked || _songSection != null || specs.length >= kDrumRowsMax
                                  ? null
                                  : _addPad,
                        ),
                // ui-010 B.2: a cell lit while painting sounds
                onAudition:
                    (kind) => _audio.playDrum(
                      kind,
                      channel: _meta.channel,
                      vol: _vol[_activeId] ?? 1,
                    ),
                notes: src.drumNotes,
                onToggle: _toggleDrumCell,
                onEdit: _drumEditNotes,
                enabled: _songSection == null,
                playStep: ps,
                steps: _steps,
                bars: _bars,
                specs: specs,
              ),
              ),
        );
      }
      // Pads: the pads of both hands with the beat grid between them. (ui-022
      // part 2, D: the sample pad too, with a "sound" button on every pad.)
      return ValueListenableBuilder<double>(
        valueListenable: _playStep,
        builder:
            (_, ps, __) => DrumSurface(
              notes: map,
              onHit: _hitDrum,
              playStep: ps,
              steps: _steps,
              bars: _bars,
              specs: specs,
              samplePad: _padTrack,
              onSound:
                  !_padTrack || _viewLocked || _songSection != null ? null : _openPadSound,
              // ui-022 C: a recorded sound whose file is not on this device
              absent: {
                for (final spec in specs)
                  if (_padSoundAbsent(spec.kind)) spec.kind,
              },
            ),
      );
    }
    if (kind == TrackKind.pitched || kind == TrackKind.bass) {
      final notes = src.pitchNotes;
      if (_inputMode == 'grid') {
        return ValueListenableBuilder<double>(
          valueListenable: _playStep,
          builder:
              (_, ps, __) => StepGrid(
                key: ValueKey('grid-$_activeId-$_activeIdx'),
                // ui-001 stage 5: in-key rows only (+ rows holding notes)
                ladder: _gridLadderFor(notes),
                focusMidi: (_padWindow.first.midi + 5).clamp(0, 127),
                clipboard: _noteClipboard,
                onPreview: _previewGridNote,
                onPreviewNote: _previewGridPitchNote,
                articulationChannel: _articulationChannelFor,
                articulationShort: _planFor(_sections).shortRoles(_activeId),
                notes: notes,
                onPlace: _gridPlace,
                onErase: _gridErase,
                onEdit: _gridEditNotes,
                scaleRoot: _keyRoot,
                scaleName: _scale,
                guitar: _activeIsGuitar,
                bpm: _bpm,
                // gt-002: the hint about choke drift under a groove
                grooved: _grooveCtx.resolve(_sec, _activeId) != null,
                initialEditMode: src.label != null,
                // narrow screens: 편집 확대 lives in the tool row (the header
                // has no room for it)
                focusToggle: false, // 편집 확대 removed (2026-11-02)
                // phone: no modes / tool row, selection bar + ⋯ sheet
                phoneSimple: !_desktop,
                // ui-029 D: a tablet's desktop look takes a finger
                fingers: _desktop && LayoutMode.touch,
                // ui-001 stage 3: the minimap follows this roll's view; the
                // edit view keeps the velocity lane at its 38 px minimum
                // (ui-021 F: the phone's "more" zooms through it)
                viewLink: _rollView,
                compactVelocityLane: _editView,
                // ui-001 stage 4: tools in the tool row, the selection
                // inspector in the Notes tab
                chrome: _desktop ? _gridChrome : null,
                // ui-001 stage 5 (desktop): the key on the lane, drawing in
                // the key, the folded velocity lane row
                // ui-021 B: the phone too, with its own sizes
                keyHighlight: _keyHighlight,
                inKeyDraw: _inKeyOnly,
                phoneLook:
                    _desktop
                        ? null
                        : PitchGridLook(
                          rowHeight: LoopPrefs.instance.phoneGridRow.value,
                        ),
                phoneTools: _desktop ? null : _phoneGrid,
                // ui-009 G: past the section's end = a longer section
                // (ui-021 C: on the phone too)
                growSteps: stepsForBars(kSectionBarChoices.last),
                showChance: false, // ui-011 D
                onEditGrow: _gridEditNotesGrow,
                velocityLaneFold: _desktop,
                // a hum result off screen is shown once (this track only)
                reveal:
                    _humReveal != null &&
                            _humReveal!.track == _activeId &&
                            _humReveal!.section == _activeIdx
                        ? _humReveal!.reveal
                        : null,
                enabled: _songSection == null,
                playStep: ps,
                accent: _meta.color,
                steps: _steps,
                bars: _bars,
                // vertical drag on the row labels moves the pitch window (same
                // window the pads slide), so the grid reaches the full range.
                // (ui-021 B: the phone's roll has no pad-range rail; the
                // range is the pads' and their "more"'s)
                windowOffset: _windowOffset.clamp(0, _maxWindow),
                maxOffset: _maxWindow,
                onWindowChanged: _desktop ? _setWindowOffset : null,
              ),
        );
      }
      // melody / melody-fill / bass: a horizontal strip of the whole in-key
      // ladder; swipe to glide the strip and snap to a pad.
      // Only the pads care which notes are lit, so they subscribe directly
      // instead of the whole editor rebuilding on every 16th (audit C22).
      return ValueListenableBuilder<Set<int>>(
        valueListenable: _litMidis,
        builder:
            (context, lit, _) => NotePads(
              key: ValueKey('pads-$_activeId'),
              ladder: _activeFullLadder,
              visibleCount: _padCount,
              offset: _windowOffset.clamp(0, _maxWindow),
              litMidis: lit,
              accent: _meta.color,
              onDown: _pitchDown,
              onUp: _pitchUp,
              onSlideStart: _padSlideStart,
              onOffsetChanged: _setWindowOffset,
            ),
      );
    }
    if (kind == TrackKind.vocal) {
      // Base 'vocal' OR an added 'Audio' lane — the surface edits the ACTIVE id.
      final vt = _activeTrack;
      // ui-010 E-1: the desktop vocal screen records in place; E-2: its
      // sound side
      if (_vocalSoundView) return _vocalSoundSurface();
      if (_vocalDesk) return _vocalDeskSurface();
      // ui-023: the phone's vocal screen (the same take, a phone's layout)
      if (_vocalScreen) return _phoneVocalSurface();
      // (the desk keeps its board, and the engine with it, through a song
      // preview too)
      final guitar = _guitarInput && (_songSection == null || _guitarDesk);
      if (_guitarDesk) return _guitarEditor(null);
      final clips = VocalSurface(
        clip: vt.clip,
        onRecord: _openVocalRecord,
        recordLabel: guitar ? L10n.of(context).editRecordGuitar : null,
        // "Rec over song" only when the arrangement spans >1 section instance.
        onRecordSong:
            !guitar && _sections.fold<int>(0, (a, s) => a + s.repeats) > 1
                ? _openSongVocalRecord
                : null,
        onClearSong: _songVocalPath != null ? _clearSongVocal : null,
        onEdit: vt.effectiveClips.isNotEmpty ? _openVocalEditor : null,
        onConvert:
            vt.effectiveClips.isNotEmpty
                ? () => _openVocalEditor(convertImmediately: true)
                : null,
        onAutotune: _openAutotune,
        onRevert:
            vt.effectiveClips.any(
                  (c) => c.origPath != null || c.fxSourcePath != null,
                )
                ? _revertAutotune
                : null,
        onClear: () {
          _pushUndo();
          _stopVocal();
          setState(() {
            final t = _activeTrack;
            t.clip = null;
            t.clips = null;
            t.vocalPath = null;
            t.vocalOrigPath = null;
            t.vocalAligned = false;
            t.vocalBpm = null;
            t.vocalBars = null;
          });
          _invalidateVocalMix();
        },
      );
      return guitar ? _guitarEditor(vt.effectiveClips.isEmpty ? null : clips) : clips;
    }
    return _surfacePlaceholder();
  }

  Widget _surfacePlaceholder() {
    return Container(
      decoration: BoxDecoration(
        color: LT.surface,
        borderRadius: BorderRadius.circular(LTRadius.card),
        border: Border.all(color: LT.border),
      ),
      child: Center(
        child: Text(
          '${_meta.label} surface — M3–M4',
          style: LTType.inter(size: 13, color: LT.t3),
        ),
      ),
    );
  }

  Widget _countInOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.6),
        alignment: Alignment.center,
        child: Text(
          '$_countDown',
          style: LTType.inter(
            size: 96,
            weight: FontWeight.w900,
            color: LT.lime,
          ),
        ),
      ),
    );
  }

  // ── undo / redo ───────────────────────────────────────────────────
  _EditSnapshot _capture() => _EditSnapshot(
    sections: _sections.map((s) => s.deepCopy()).toList(),
    activeIdx: _activeIdx,
    activeId: _activeId,
    keyRoot: _keyRoot,
    scale: _scale,
    bpm: _bpm,
    swing: _swing,
    vol: Map.of(_vol),
    pan: Map.of(_pan),
    mutes: Map.of(_mutes),
    instruments: Map.of(_instruments),
    generationLocks: Map.of(_generationLocks),
    title: _title,
    songVocalPath: _songVocalPath,
    songVocalPeaks: _songVocalPeaks,
    songVocalBpm: _songVocalBpm,
    songVocalBars: _songVocalBars,
    variationSeed: _variationSeed,
    grooves: List.of(_grooves),
    trackGrooves: Map.of(_trackGrooves),
    grooveAmount: _grooveAmount,
    guidedTakePath: _guidedTakePath,
    guidedKeyBase: _guidedKeyBase,
    lastTakeOnsets: _lastTakeOnsets,
    trackNames: Map.of(_trackNames),
  );

  /// Snapshot current state before a mutation. [coalesce] merges rapid bursts
  /// (drag-erase, live recording taps) into a single undo step.
  void _pushUndo({bool coalesce = false}) {
    _dirty = true; // every edit passes through here (C24)
    // ui-006 B: after another edit "undo" is not about the melody any more
    if (_humApplied) {
      _humApplied = false;
      _humAppliedTimer?.cancel();
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (coalesce && now - _lastUndoMs < 500) {
      _lastUndoMs = now;
      return;
    }
    _lastUndoMs = now;
    _undo.add(_capture());
    if (_undo.length > 60) _undo.removeAt(0);
    _redo.clear();
  }

  void _restore(_EditSnapshot s) {
    _takePlayer?.stop();
    // When the undo/redo only changes note content (same arrangement shape) and
    // we're mid-playback, keep the clock running and the playhead where it is —
    // so undo/redo while recording feels seamless instead of jolting to a stop.
    // A structural change (section added/removed, bars/repeats changed) shifts
    // the timeline, so fall back to the safe full stop there.
    final keepPlaying = _playing && _sameArrangement(s);
    final bpmChanged = s.bpm != _bpm;
    if (!keepPlaying && (_playing || _songSection != null)) _stopAll();
    setState(() {
      _sections
        ..clear()
        // snapshots are deep copies: re-share linked sections' content
        ..addAll(relinkSections(s.sections.map((x) => x.deepCopy()).toList()));
      _activeIdx = s.activeIdx.clamp(0, _sections.length - 1);
      // the restored arrangement may not have the track that was active
      // (undoing "add track") — never leave _activeId dangling (C2).
      _activeId = s.activeId;
      _ensureActiveIdValid();
      _keyRoot = s.keyRoot;
      _scale = kScales.containsKey(s.scale) ? s.scale : 'minor';
      _bpm = s.bpm;
      _swing = s.swing;
      _vol
        ..clear()
        ..addAll(s.vol);
      _pan
        ..clear()
        ..addAll(s.pan);
      _mutes
        ..clear()
        ..addAll(s.mutes);
      _instruments
        ..clear()
        ..addAll(s.instruments);
      _generationLocks
        ..clear()
        ..addAll(s.generationLocks);
      _title = s.title;
      if (_titleCtl.text != s.title) _titleCtl.text = s.title;
      _songVocalPath = s.songVocalPath;
      _songVocalPeaks = s.songVocalPeaks;
      _songVocalBpm = s.songVocalBpm;
      _songVocalBars = s.songVocalBars;
      _variationSeed = s.variationSeed;
      _grooves
        ..clear()
        ..addAll(s.grooves);
      _trackGrooves
        ..clear()
        ..addAll(s.trackGrooves);
      _grooveAmount = s.grooveAmount;
      _playingTake = false;
      _guidedTakePath = s.guidedTakePath;
      _guidedKeyBase = s.guidedKeyBase;
      _lastTakeOnsets = s.lastTakeOnsets;
      _trackNames
        ..clear()
        ..addAll(s.trackNames);
      if (!keepPlaying) _playStep.value = 0;
    });
    // Play-song preview reads from the flattened display section — rebuild it
    // from the restored arrangement so the running clock plays the right notes.
    if (keepPlaying && _songSection != null) _reflattenSong();
    if (bpmChanged) {
      // Same as _setBpm: the running clock must be rebased on the new tempo,
      // or _onTick scales the old elapsed time and the playhead jumps.
      _vocalRevision++;
      _vocalMix.clear();
      if (keepPlaying) {
        _silenceTracks();
        _startClock();
        _stopVocal();
        if (_songSection == null) {
          _startVocalIfAny();
        } else {
          _refreshSongVocals();
        }
      }
    }
    _solos.removeWhere((id) => !_editMetas.any((t) => t.id == id));
    _refreshAudition();
    // re-assert each drum track's kit — pitched programs ride along on every
    // playPitch call, but the drum kit is a sticky synth-side setting.
    _applyDrumKits();
    _applyPans(); // pan is sticky synth-side too (CC10)
  }

  // True when [s] has the same section/bars/repeats layout as the live song —
  // i.e. only note content differs. Used to decide whether undo/redo can keep
  // playing from the current spot or must stop and reset.
  bool _sameArrangement(_EditSnapshot s) {
    if (s.sections.length != _sections.length) return false;
    for (var i = 0; i < _sections.length; i++) {
      if (s.sections[i].bars != _sections[i].bars ||
          s.sections[i].repeats != _sections[i].repeats ||
          !setEquals(s.sections[i].tracks.keys.toSet(), _sections[i].tracks.keys.toSet())) {
        return false;
      }
    }
    return true;
  }

  void _undoAction() {
    if (_humStart) return; // the listen screen has no history
    if (_takeRunning) return; // not under a running take
    if (_humApplied) _dismissHumApplied();
    if (_undo.isEmpty) return;
    // A new gesture after undo must not coalesce into the preceding edit.
    _lastUndoMs = 0;
    _redo.add(_capture());
    _restore(_undo.removeLast());
  }

  void _redoAction() {
    if (_humStart || _takeRunning) return;
    if (_redo.isEmpty) return;
    _lastUndoMs = 0;
    _undo.add(_capture());
    _restore(_redo.removeLast());
  }
}

/// The editor behind the groove sheet: every change is an undo step.
/// Immutable snapshot of the editable song state for undo/redo.
class _EditSnapshot {
  _EditSnapshot({
    required this.sections,
    required this.activeIdx,
    required this.activeId,
    required this.keyRoot,
    required this.scale,
    required this.bpm,
    required this.swing,
    required this.vol,
    this.pan = const {},
    required this.mutes,
    required this.instruments,
    required this.generationLocks,
    required this.title,
    this.songVocalPath,
    this.songVocalPeaks,
    this.songVocalBpm,
    this.songVocalBars,
    this.variationSeed,
    this.grooves = const [],
    this.trackGrooves = const {},
    this.grooveAmount = 1.0,
    this.guidedTakePath,
    this.guidedKeyBase,
    this.lastTakeOnsets,
    this.trackNames = const {},
  });
  final List<Section> sections;
  final int activeIdx;
  final String activeId;
  final String keyRoot, scale, title;
  final int bpm;
  final double swing;
  final Map<String, double> vol;
  final Map<String, double> pan;
  final Map<String, bool> generationLocks;
  final Map<String, bool> mutes;
  final Map<String, int> instruments;
  final String? songVocalPath;
  final List<double>? songVocalPeaks;
  final int? songVocalBpm;
  final int? songVocalBars;
  final int? variationSeed;
  final List<GrooveTemplate> grooves;
  final Map<String, GrooveAssign> trackGrooves;
  final double grooveAmount;
  final String? guidedTakePath;
  final ({List<PitchNote> notes, String root, String scale})? guidedKeyBase;
  final List<({double steps, int velocity})>? lastTakeOnsets;
  final Map<String, String> trackNames;
}

/// Thrown inside _humConvert when the section/lane/tempo/key the hum was
/// analysed for changed during the engine call; surfaces as a retryable miss.
class _HumTargetChanged implements Exception {
  const _HumTargetChanged();
  @override
  String toString() => 'hum target changed during analysis';
}

/// What the user picked after a failed save on window close.
enum _ExitChoice { keepEditing, retry, discard }

/// Phone landscape leaves the two split panels very little height (device,
/// 2026-11-02: the track list header and the drum grid overflowed). Below
/// [minHeight] the child is laid out at [minHeight] and clipped from the top
/// instead — drag the split handle to see the rest.
class ClipAtMinHeight extends StatelessWidget {
  const ClipAtMinHeight({super.key, required this.minHeight, required this.child});
  final double minHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder:
        (context, c) =>
            c.maxHeight >= minHeight
                ? child
                : ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: minHeight,
                    maxHeight: minHeight,
                    child: child,
                  ),
                ),
  );
}
