// LoopTap settings prefs — haptics / metronome toggles, persisted to a single
// JSON file <Documents>/looptap/prefs.json (mirrors LoopStorage's pattern).
//
// Exposed as a tiny singleton with ValueNotifiers so deep widgets (pad_fx,
// step_grid) can gate haptics without Provider plumbing, and the Settings sheet
// can two-way bind the switches. Bootstrap once in main_looptap.dart's main().
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class LoopPrefs {
  LoopPrefs._();
  static final LoopPrefs instance = LoopPrefs._();

  @visibleForTesting
  static Directory? rootOverride;

  static const guitarMonitorDefaultDb = -18.0;
  static const guitarMonitorMuteDb = -60.0, guitarMonitorMaxDb = 12.0;
  final _guitarMonitorLevels = <String, double>{};

  double guitarMonitorDb(String output) =>
      _guitarMonitorLevels[output] ?? guitarMonitorDefaultDb;

  Future<void> saveGuitarMonitorDb(String output, double db) async {
    if (!db.isFinite) return;
    _guitarMonitorLevels[output] =
        db.clamp(guitarMonitorMuteDb, guitarMonitorMaxDb).toDouble();
    await _persist();
  }

  /// Buzz on pad hits / step edits.
  final ValueNotifier<bool> haptics = ValueNotifier<bool>(true);

  /// Play a click while recording (metronome).
  final ValueNotifier<bool> metro = ValueNotifier<bool>(true);

  /// Anonymous product analytics (Clarity + quantitative funnel sink).
  /// Existing releases already collect Clarity under legitimate interest, so
  /// upgrades preserve that behavior while adding an explicit opt-out.
  final ValueNotifier<bool> analyticsEnabled = ValueNotifier<bool>(true);

  /// The policy notice the user has read; changing the notice ID shows it again.
  final ValueNotifier<String?> acknowledgedPolicyNotice = ValueNotifier(null);

  /// Mic/recorder lead-in compensation used to align vocal takes to the loop.
  final ValueNotifier<int> vocalLatencyMs = ValueNotifier<int>(
    Platform.isIOS ? 40 : 110,
  );

  /// User-starred instrument programs by role: melody / bass / drums.
  final ValueNotifier<Map<String, List<int>>> instrumentFavorites =
      ValueNotifier<Map<String, List<int>>>({});

  final ValueNotifier<Map<String, List<int>>> keyboardBindings = ValueNotifier(
    {},
  );

  /// Piano-roll tool settings (app preferences, not song data).
  /// Scale snap: draw / semitone moves land on the song's scale.
  final ValueNotifier<bool> scaleSnap = ValueNotifier<bool>(false);

  /// Piano-roll layout (UI only, docs/specs/grid-usability.md):
  /// 편집 확대 — the grid takes the timeline's and key hints' space.
  final ValueNotifier<bool> gridFocus = ValueNotifier<bool>(false);

  /// Phone editor: the track list's share of the height it shares with the
  /// editing pad (drag the handle between them; 2026-11-02). Default .4 =
  /// the previous fixed 2:3 split.
  static const double kPhoneTimelineShareDefault = .4;
  static const double kPhoneTimelineShareMin = .15;
  static const double kPhoneTimelineShareMax = .75;
  final ValueNotifier<double> phoneTimelineShare = ValueNotifier<double>(
    kPhoneTimelineShareDefault,
  );

  /// Live while dragging; call [savePhoneTimelineShare] when the drag ends.
  void setPhoneTimelineShare(double v) {
    phoneTimelineShare.value =
        v.clamp(kPhoneTimelineShareMin, kPhoneTimelineShareMax).toDouble();
  }

  Future<void> savePhoneTimelineShare() => _persist();

  /// Secondary note tools on their own row (off = one merged row).
  final ValueNotifier<bool> gridToolsExpanded = ValueNotifier<bool>(false);

  /// Velocity / chance lane under the roll.
  final ValueNotifier<bool> gridVelocityLane = ValueNotifier<bool>(true);

  /// ui-001 stage 5: whether [gridVelocityLane] is a choice the user made
  /// (toggled it, or an older prefs file already holds it). Without one the
  /// desktop editor starts with the lane folded to its 24 px row; the phone
  /// keeps the lane's own default (on).
  final ValueNotifier<bool> gridVelocityLaneChosen = ValueNotifier<bool>(false);

  /// ui-001 stage 5 (desktop piano roll): only the rows in the song's key
  /// (plus rows that already hold notes); new notes land in the key.
  final ValueNotifier<bool> gridInKeyOnly = ValueNotifier<bool>(true);

  Future<void> setGridInKeyOnly(bool v) async {
    gridInKeyOnly.value = v;
    await _persist();
  }

  /// ui-021 B (phone piano roll): the height of a row, one of
  /// [kPhoneGridRows] ("rows larger / smaller" in the grid's "more").
  static const kPhoneGridRows = [28.0, 35.0, 44.0];
  static const kPhoneGridRowDefault = 35.0;
  final ValueNotifier<double> phoneGridRow = ValueNotifier<double>(kPhoneGridRowDefault);

  Future<void> setPhoneGridRow(double v) async {
    phoneGridRow.value = kPhoneGridRows.contains(v) ? v : kPhoneGridRowDefault;
    await _persist();
  }

  /// Desktop timeline (arrangement) collapsed to one row. Phone/tablet only
  /// since ui-001 stage 3: the desktop editor uses [desktopView] instead.
  final ValueNotifier<bool> timelineCollapsed = ValueNotifier<bool>(false);

  /// ui-001 stage 3: the desktop editor's view, 'arrange' (the timeline takes
  /// the window) or 'edit' (a 44 px minimap above the editing surface).
  final ValueNotifier<String> desktopView = ValueNotifier<String>(kDesktopViewEdit);
  static const kDesktopViewEdit = 'edit', kDesktopViewArrange = 'arrange';

  /// ui-001 stage 4: the desktop editor's right inspector open (docked on
  /// windows 1100 px wide or more; narrower windows start with the 40 px bar
  /// and open it over the editor without changing this).
  final ValueNotifier<bool> inspectorOpen = ValueNotifier<bool>(true);

  Future<void> setInspectorOpen(bool open) async {
    inspectorOpen.value = open;
    await _persist();
  }

  /// ui-009 B: the desktop edit view's track list is folded away (only the
  /// minimap row is left).
  final ValueNotifier<bool> editTracksFolded = ValueNotifier<bool>(false);

  Future<void> setEditTracksFolded(bool folded) async {
    editTracksFolded.value = folded;
    await _persist();
  }

  /// ui-009 C: what the desktop editor shows for a pitched track, 'pads' or
  /// 'grid': the side the user chose last, for every pitched track and song.
  final ValueNotifier<String> editSurface = ValueNotifier<String>('pads');

  Future<void> setEditSurface(String surface) async {
    editSurface.value = surface == 'grid' ? 'grid' : 'pads';
    await _persist();
  }

  /// ui-006 D: the "double-click the row" bubble under the first track of an
  /// empty editor was shown once (it never comes back).
  final ValueNotifier<bool> firstTrackHintSeen = ValueNotifier<bool>(false);

  Future<void> setFirstTrackHintSeen() async {
    firstTrackHintSeen.value = true;
    await _persist();
  }

  /// ui-023 C: the phone said once that recording again replaces the take
  /// ("to layer your voice, add another vocal track").
  final ValueNotifier<bool> vocalReplaceTold = ValueNotifier<bool>(false);

  Future<void> setVocalReplaceTold() async {
    vocalReplaceTold.value = true;
    await _persist();
  }

  /// ui-006 B: the microphone chosen for humming (the device id the
  /// recorder lists, and its name). Empty = the system default.
  final ValueNotifier<String> humMicId = ValueNotifier<String>('');
  final ValueNotifier<String> humMicLabel = ValueNotifier<String>('');

  Future<void> setHumMic(String id, String label) async {
    humMicId.value = id;
    humMicLabel.value = id.isEmpty ? '' : label;
    await _persist();
  }

  /// ui-010 E-3: the instrument recording screen's devices, by name (the
  /// last ones chosen; picked again when they are connected).
  String guitarInputName = '', guitarOutputName = '';

  Future<void> setGuitarDevices({String? input, String? output}) async {
    if (input != null) guitarInputName = input;
    if (output != null) guitarOutputName = output;
    await _persist();
  }

  /// ui-012: the desktop export panel's last choices — the format ('audio',
  /// 'midi', 'stems'), WAV or MP3, and the folder the last export went to.
  String exportFormat = 'audio', exportAudioType = 'wav', exportFolder = '';

  Future<void> setExportChoice({String? format, String? audioType, String? folder}) async {
    if (format != null) exportFormat = format;
    if (audioType != null) exportAudioType = audioType;
    if (folder != null) exportFolder = folder;
    await _persist();
  }

  /// biz-001 D: the account window's "automatic cloud backup" switch
  /// (Windows, Pro). On unless the user turned it off.
  final ValueNotifier<bool> cloudAutoBackup = ValueNotifier<bool>(false);

  Future<void> setCloudAutoBackup(bool on) async {
    cloudAutoBackup.value = on;
    await _persist();
  }

  /// ui-026 B (phones): the automatic backup uploads on Wi-Fi only. On
  /// unless the user turned it off.
  final ValueNotifier<bool> cloudWifiOnly = ValueNotifier<bool>(true);

  Future<void> setCloudWifiOnly(bool on) async {
    cloudWifiOnly.value = on;
    await _persist();
  }

  /// ui-026 B (phones): "turn on automatic cloud backup?" was answered
  /// "turn on" once (it is not asked again).
  bool cloudAutoAsked = false;

  Future<void> setCloudAutoAsked() async {
    cloudAutoAsked = true;
    await _persist();
  }

  /// biz-001 C: free exports that were made but could not be recorded on
  /// the server yet (account id → what was made: 'wav', 'mp3', 'midi',
  /// 'stems'). Sent again the next time the export panel asks; until then
  /// this PC treats that account's free export as used.
  Map<String, String> freeExportPending = {};

  Future<void> setFreeExportPending(String userId, String? type) async {
    if (type == null) {
      if (freeExportPending.remove(userId) == null) return;
    } else {
      freeExportPending[userId] = type;
    }
    await _persist();
  }

  /// ui-010 E-2: "I am listening on headphones" (device settings). On: a
  /// vocal take plays the backing and the click also where the program
  /// cannot tell whether headphones are on (Windows).
  final ValueNotifier<bool> vocalBackingOn = ValueNotifier<bool>(false);

  Future<void> setVocalBackingOn(bool on) async {
    vocalBackingOn.value = on;
    await _persist();
  }

  /// Whether the first vocal take's question ("how are you listening?") was
  /// answered, or the switch on the record screen was used.
  final ValueNotifier<bool> vocalBackingAsked = ValueNotifier<bool>(false);

  Future<void> setVocalBackingAsked(bool asked) async {
    vocalBackingAsked.value = asked;
    await _persist();
  }

  /// ui-011 B, C: the Notes tab's "Advanced" fold is open (the piano roll
  /// and the drum grid share it).
  final ValueNotifier<bool> notesAdvancedOpen = ValueNotifier<bool>(false);

  Future<void> setNotesAdvancedOpen(bool open) async {
    notesAdvancedOpen.value = open;
    await _persist();
  }

  /// ui-008 G: the Track tab's "Advanced" fold (left–right balance) is open.
  final ValueNotifier<bool> inspectorAdvancedOpen = ValueNotifier<bool>(false);

  Future<void> setInspectorAdvancedOpen(bool open) async {
    inspectorAdvancedOpen.value = open;
    await _persist();
  }

  Future<void> setDesktopView(String view) async {
    if (view != kDesktopViewEdit && view != kDesktopViewArrange) return;
    desktopView.value = view;
    await _persist();
  }

  /// Quantize: grid id (see `QuantizeGrid.name`), strength 0..100 and
  /// whether note ends are quantized too.
  final ValueNotifier<String> quantizeGrid = ValueNotifier<String>('sixteenth');
  final ValueNotifier<double> quantizeStrength = ValueNotifier<double>(100);
  final ValueNotifier<bool> quantizeEnds = ValueNotifier<bool>(false);

  /// Humanize: timing range as a fraction of a 16th step (0..0.5) and
  /// velocity range (0..40).
  final ValueNotifier<double> humanizeTiming = ValueNotifier<double>(.1);
  final ValueNotifier<int> humanizeVelocity = ValueNotifier<int>(10);

  /// Chord stamp: chord kind (see `ChordType.name`) and inversion 0..2.
  final ValueNotifier<String> chordType = ValueNotifier<String>('diatonic3');
  final ValueNotifier<int> chordInversion = ValueNotifier<int>(0);

  Future<void> setChord({String? type, int? inversion}) async {
    if (type != null) chordType.value = type;
    if (inversion != null) chordInversion.value = inversion.clamp(0, 2).toInt();
    await _persist();
  }

  /// Arpeggiate: style / rate names, gate 10..200 %, octaves 1..4 and
  /// whether the source chord is kept (muted).
  final ValueNotifier<String> arpStyle = ValueNotifier<String>('up');
  final ValueNotifier<String> arpGrid = ValueNotifier<String>('sixteenth');
  final ValueNotifier<int> arpGate = ValueNotifier<int>(90);
  final ValueNotifier<int> arpOctaves = ValueNotifier<int>(1);
  final ValueNotifier<bool> arpKeepOriginal = ValueNotifier<bool>(false);

  Future<void> setArp({
    String? style,
    String? grid,
    int? gate,
    int? octaves,
    bool? keepOriginal,
  }) async {
    if (style != null) arpStyle.value = style;
    if (grid != null) arpGrid.value = grid;
    if (gate != null) arpGate.value = gate.clamp(10, 200).toInt();
    if (octaves != null) arpOctaves.value = octaves.clamp(1, 4).toInt();
    if (keepOriginal != null) arpKeepOriginal.value = keepOriginal;
    await _persist();
  }

  /// gt-001 guitar stroke defaults: the last pattern preset, spread (ms,
  /// 5..60) and accent (%, 50..130) per direction, and falloff (%, 0..40).
  final ValueNotifier<String> strokePattern = ValueNotifier<String>('down');
  final ValueNotifier<int> strokeDownSpread = ValueNotifier<int>(28);
  final ValueNotifier<int> strokeUpSpread = ValueNotifier<int>(18);
  final ValueNotifier<int> strokeFalloff = ValueNotifier<int>(18);
  final ValueNotifier<int> strokeDownAccent = ValueNotifier<int>(100);
  final ValueNotifier<int> strokeUpAccent = ValueNotifier<int>(80);

  Future<void> setStroke({
    String? pattern,
    int? downSpread,
    int? upSpread,
    int? falloff,
    int? downAccent,
    int? upAccent,
  }) async {
    if (pattern != null) strokePattern.value = pattern;
    if (downSpread != null) {
      strokeDownSpread.value = downSpread.clamp(5, 60).toInt();
    }
    if (upSpread != null) strokeUpSpread.value = upSpread.clamp(5, 60).toInt();
    if (falloff != null) strokeFalloff.value = falloff.clamp(0, 40).toInt();
    if (downAccent != null) {
      strokeDownAccent.value = downAccent.clamp(50, 130).toInt();
    }
    if (upAccent != null) {
      strokeUpAccent.value = upAccent.clamp(50, 130).toInt();
    }
    await _persist();
  }

  /// gt-003 articulation defaults for NEW applies only (each note keeps the
  /// snapshot it was given): 짧게 gate (ms), palm-tone gate (ms) and
  /// palm-tone velocity (%).
  final ValueNotifier<int> articulationStaccatoMs = ValueNotifier<int>(120);
  final ValueNotifier<int> articulationPalmMs = ValueNotifier<int>(250);
  final ValueNotifier<int> articulationPalmVelocity = ValueNotifier<int>(85);

  Future<void> setArticulationDefaults({
    int? staccatoMs,
    int? palmMs,
    int? palmVelocity,
  }) async {
    if (staccatoMs != null) {
      articulationStaccatoMs.value = staccatoMs.clamp(30, 1000).toInt();
    }
    if (palmMs != null) {
      articulationPalmMs.value = palmMs.clamp(30, 1000).toInt();
    }
    if (palmVelocity != null) {
      articulationPalmVelocity.value = palmVelocity.clamp(20, 120).toInt();
    }
    await _persist();
  }

  Future<void> setScaleSnap(bool v) async {
    scaleSnap.value = v;
    await _persist();
  }

  Future<void> setGridLayout({
    bool? focus,
    bool? toolsExpanded,
    bool? velocityLane,
    bool? timelineCollapsed,
  }) async {
    if (focus != null) gridFocus.value = focus;
    if (toolsExpanded != null) gridToolsExpanded.value = toolsExpanded;
    if (velocityLane != null) {
      gridVelocityLane.value = velocityLane;
      gridVelocityLaneChosen.value = true;
    }
    if (timelineCollapsed != null) {
      this.timelineCollapsed.value = timelineCollapsed;
    }
    await _persist();
  }

  /// Back to the default grid layout (tests / reset).
  @visibleForTesting
  void resetGridLayout() {
    gridFocus.value = false;
    phoneTimelineShare.value = kPhoneTimelineShareDefault;
    gridToolsExpanded.value = false;
    gridVelocityLane.value = true;
    gridVelocityLaneChosen.value = false;
    gridInKeyOnly.value = true;
    phoneGridRow.value = kPhoneGridRowDefault;
    timelineCollapsed.value = false;
    desktopView.value = kDesktopViewEdit;
    inspectorOpen.value = true;
    inspectorAdvancedOpen.value = false;
    editTracksFolded.value = false;
    editSurface.value = 'pads';
    notesAdvancedOpen.value = false;
    firstTrackHintSeen.value = false;
    vocalReplaceTold.value = false;
  }

  Future<void> setQuantize({String? grid, double? strength, bool? ends}) async {
    if (grid != null) quantizeGrid.value = grid;
    if (strength != null) {
      quantizeStrength.value = strength.clamp(0, 100).toDouble();
    }
    if (ends != null) quantizeEnds.value = ends;
    await _persist();
  }

  Future<void> setHumanize({double? timing, int? velocity}) async {
    if (timing != null) humanizeTiming.value = timing.clamp(0, .5).toDouble();
    if (velocity != null) {
      humanizeVelocity.value = velocity.clamp(0, 40).toInt();
    }
    await _persist();
  }

  Future<void> setKeyboardBindings(String group, List<int> keys) async {
    keyboardBindings.value = {...keyboardBindings.value, group: List.of(keys)};
    await _persist();
  }

  bool _loaded = false;

  /// Lets the next [bootstrap] read the file again (an app restart in tests).
  @visibleForTesting
  void debugAllowReload() => _loaded = false;

  static Future<File> _file() async {
    final dir = rootOverride ?? await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/looptap');
    if (!await folder.exists()) await folder.create(recursive: true);
    return File('${folder.path}/prefs.json');
  }

  /// Load persisted values once at app start.
  Future<void> bootstrap() async {
    if (_loaded) return;
    _loaded = true;
    var migrateView = false;
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final raw = await f.readAsString();
      if (raw.trim().isEmpty) return;
      final m = (jsonDecode(raw) as Map);
      final levels = m['guitarMonitorLevels'];
      _guitarMonitorLevels.clear();
      if (levels is Map) {
        for (final entry in levels.entries) {
          final value = entry.value;
          if (entry.key is String && value is num && value.isFinite) {
            _guitarMonitorLevels[entry.key as String] =
                value.clamp(guitarMonitorMuteDb, guitarMonitorMaxDb).toDouble();
          }
        }
      }
      if (m['keyboardBindings'] is Map) {
        keyboardBindings.value = {
          for (final e in (m['keyboardBindings'] as Map).entries)
            if (e.key is String &&
                e.value is List &&
                (e.value as List).every((v) => v is int))
              e.key as String: List<int>.from(e.value as List),
        };
      }
      if (m['haptics'] is bool) haptics.value = m['haptics'] as bool;
      if (m['scaleSnap'] is bool) scaleSnap.value = m['scaleSnap'] as bool;
      if (m['gridFocus'] is bool) gridFocus.value = m['gridFocus'] as bool;
      if (m['phoneTimelineShare'] is num) {
        setPhoneTimelineShare((m['phoneTimelineShare'] as num).toDouble());
      }
      if (m['gridToolsExpanded'] is bool) {
        gridToolsExpanded.value = m['gridToolsExpanded'] as bool;
      }
      if (m['gridVelocityLane'] is bool) {
        gridVelocityLane.value = m['gridVelocityLane'] as bool;
        gridVelocityLaneChosen.value = true; // a saved choice is kept
      }
      if (m['timelineCollapsed'] is bool) {
        timelineCollapsed.value = m['timelineCollapsed'] as bool;
      }
      // ui-001 stage 3: a saved valid desktopView wins. Missing (older
      // prefs: once, including users whose timeline was collapsed, who were
      // already looking at the editor) or invalid = 'edit', saved right away.
      if (m['gridInKeyOnly'] is bool) {
        gridInKeyOnly.value = m['gridInKeyOnly'] as bool;
      }
      if (m['phoneGridRow'] case final num row
          when kPhoneGridRows.contains(row.toDouble())) {
        phoneGridRow.value = row.toDouble();
      }
      if (m['inspectorOpen'] is bool) {
        inspectorOpen.value = m['inspectorOpen'] as bool;
      }
      if (m['editTracksFolded'] is bool) {
        editTracksFolded.value = m['editTracksFolded'] as bool;
      }
      if (m['inspectorAdvancedOpen'] is bool) {
        inspectorAdvancedOpen.value = m['inspectorAdvancedOpen'] as bool;
      }
      if (m['firstTrackHintSeen'] is bool) {
        firstTrackHintSeen.value = m['firstTrackHintSeen'] as bool;
      }
      if (m['vocalReplaceTold'] is bool) {
        vocalReplaceTold.value = m['vocalReplaceTold'] as bool;
      }
      if (m['exportFormat'] is String) exportFormat = m['exportFormat'] as String;
      if (m['exportAudioType'] is String) exportAudioType = m['exportAudioType'] as String;
      if (m['exportFolder'] is String) exportFolder = m['exportFolder'] as String;
      if (m['cloudAutoBackup'] is bool) cloudAutoBackup.value = m['cloudAutoBackup'] as bool;
      if (m['cloudWifiOnly'] is bool) cloudWifiOnly.value = m['cloudWifiOnly'] as bool;
      if (m['cloudAutoAsked'] == true) cloudAutoAsked = true;
      if (m['freeExportPending'] case final Map<dynamic, dynamic> pending) {
        freeExportPending = {
          for (final e in pending.entries)
            if (e.key is String && e.value is String) e.key as String: e.value as String,
        };
      }
      if (m['guitarInputName'] is String) guitarInputName = m['guitarInputName'] as String;
      if (m['guitarOutputName'] is String) guitarOutputName = m['guitarOutputName'] as String;
      if (m['vocalBackingOn'] is bool) {
        vocalBackingOn.value = m['vocalBackingOn'] as bool;
      }
      if (m['vocalBackingAsked'] is bool) vocalBackingAsked.value = m['vocalBackingAsked'] as bool;
      if (m['humMicId'] is String) {
        humMicId.value = m['humMicId'] as String;
        humMicLabel.value = m['humMicLabel'] is String ? m['humMicLabel'] as String : '';
      }
      if (m['notesAdvancedOpen'] is bool) {
        notesAdvancedOpen.value = m['notesAdvancedOpen'] as bool;
      }
      if (m['editSurface'] case 'pads' || 'grid') {
        editSurface.value = m['editSurface'] as String;
      }
      final view = m['desktopView'];
      if (view == kDesktopViewEdit || view == kDesktopViewArrange) {
        desktopView.value = view as String;
      } else {
        desktopView.value = kDesktopViewEdit;
        migrateView = true;
      }
      if (m['quantizeGrid'] is String) {
        quantizeGrid.value = m['quantizeGrid'] as String;
      }
      if (m['quantizeStrength'] is num) {
        quantizeStrength.value =
            (m['quantizeStrength'] as num).toDouble().clamp(0, 100).toDouble();
      }
      if (m['quantizeEnds'] is bool) {
        quantizeEnds.value = m['quantizeEnds'] as bool;
      }
      if (m['humanizeTiming'] is num) {
        humanizeTiming.value =
            (m['humanizeTiming'] as num).toDouble().clamp(0, .5).toDouble();
      }
      if (m['humanizeVelocity'] is num) {
        humanizeVelocity.value =
            (m['humanizeVelocity'] as num).toInt().clamp(0, 40).toInt();
      }
      if (m['chordType'] is String) chordType.value = m['chordType'] as String;
      if (m['chordInversion'] is num) {
        chordInversion.value =
            (m['chordInversion'] as num).toInt().clamp(0, 2).toInt();
      }
      if (m['arpStyle'] is String) arpStyle.value = m['arpStyle'] as String;
      if (m['arpGrid'] is String) arpGrid.value = m['arpGrid'] as String;
      if (m['arpGate'] is num) {
        arpGate.value = (m['arpGate'] as num).toInt().clamp(10, 200).toInt();
      }
      if (m['arpOctaves'] is num) {
        arpOctaves.value = (m['arpOctaves'] as num).toInt().clamp(1, 4).toInt();
      }
      if (m['arpKeepOriginal'] is bool) {
        arpKeepOriginal.value = m['arpKeepOriginal'] as bool;
      }
      if (m['strokePattern'] is String) {
        strokePattern.value = m['strokePattern'] as String;
      }
      int? pct(String k, int lo, int hi) =>
          m[k] is num ? (m[k] as num).toInt().clamp(lo, hi).toInt() : null;
      strokeDownSpread.value =
          pct('strokeDownSpread', 5, 60) ?? strokeDownSpread.value;
      strokeUpSpread.value = pct('strokeUpSpread', 5, 60) ?? strokeUpSpread.value;
      strokeFalloff.value = pct('strokeFalloff', 0, 40) ?? strokeFalloff.value;
      strokeDownAccent.value =
          pct('strokeDownAccent', 50, 130) ?? strokeDownAccent.value;
      strokeUpAccent.value =
          pct('strokeUpAccent', 50, 130) ?? strokeUpAccent.value;
      articulationStaccatoMs.value =
          pct('articulationStaccatoMs', 30, 1000) ??
          articulationStaccatoMs.value;
      articulationPalmMs.value =
          pct('articulationPalmMs', 30, 1000) ?? articulationPalmMs.value;
      articulationPalmVelocity.value =
          pct('articulationPalmVelocity', 20, 120) ??
          articulationPalmVelocity.value;
      if (m['metro'] is bool) metro.value = m['metro'] as bool;
      if (m['analyticsEnabled'] is bool) {
        analyticsEnabled.value = m['analyticsEnabled'] as bool;
      }
      if (m['acknowledgedPolicyNotice'] is String) {
        acknowledgedPolicyNotice.value =
            m['acknowledgedPolicyNotice'] as String;
      }
      if (m['vocalLatencyMs'] is num) {
        vocalLatencyMs.value =
            (m['vocalLatencyMs'] as num).toInt().clamp(0, 250).toInt();
      }
      if (m['instrumentFavorites'] is Map) {
        final favs = <String, List<int>>{};
        (m['instrumentFavorites'] as Map).forEach((key, value) {
          if (key is! String || value is! List) return;
          favs[key] = [
            for (final v in value)
              if (v is num) v.toInt(),
          ];
        });
        instrumentFavorites.value = favs;
      }
    } catch (e) {
      debugPrint('[looptap] prefs load failed: $e');
    }
    if (migrateView) await _persist();
  }

  Future<void> _persist() async {
    try {
      final f = await _file();
      await f.writeAsString(
        jsonEncode({
          'keyboardBindings': keyboardBindings.value,
          'guitarMonitorLevels': _guitarMonitorLevels,
          'haptics': haptics.value,
          'metro': metro.value,
          'analyticsEnabled': analyticsEnabled.value,
          'acknowledgedPolicyNotice': acknowledgedPolicyNotice.value,
          'vocalLatencyMs': vocalLatencyMs.value,
          'instrumentFavorites': instrumentFavorites.value,
          'scaleSnap': scaleSnap.value,
          'gridFocus': gridFocus.value,
          'phoneTimelineShare': phoneTimelineShare.value,
          'gridToolsExpanded': gridToolsExpanded.value,
          // only a chosen value: an untouched desktop keeps the folded default
          if (gridVelocityLaneChosen.value)
            'gridVelocityLane': gridVelocityLane.value,
          'gridInKeyOnly': gridInKeyOnly.value,
          if (phoneGridRow.value != kPhoneGridRowDefault)
            'phoneGridRow': phoneGridRow.value,
          'timelineCollapsed': timelineCollapsed.value,
          'desktopView': desktopView.value,
          'inspectorOpen': inspectorOpen.value,
          'inspectorAdvancedOpen': inspectorAdvancedOpen.value,
          'editTracksFolded': editTracksFolded.value,
          'editSurface': editSurface.value,
          'notesAdvancedOpen': notesAdvancedOpen.value,
          'firstTrackHintSeen': firstTrackHintSeen.value,
          if (vocalReplaceTold.value) 'vocalReplaceTold': true,
          if (vocalBackingOn.value) 'vocalBackingOn': true,
          if (vocalBackingAsked.value) 'vocalBackingAsked': true,
          if (exportFormat != 'audio') 'exportFormat': exportFormat,
          if (exportAudioType != 'wav') 'exportAudioType': exportAudioType,
          if (exportFolder.isNotEmpty) 'exportFolder': exportFolder,
          if (freeExportPending.isNotEmpty) 'freeExportPending': freeExportPending,
          if (cloudAutoBackup.value) 'cloudAutoBackup': true,
          if (!cloudWifiOnly.value) 'cloudWifiOnly': false,
          if (cloudAutoAsked) 'cloudAutoAsked': true,
          if (guitarInputName.isNotEmpty) 'guitarInputName': guitarInputName,
          if (guitarOutputName.isNotEmpty) 'guitarOutputName': guitarOutputName,
          if (humMicId.value.isNotEmpty) ...{
            'humMicId': humMicId.value,
            'humMicLabel': humMicLabel.value,
          },
          'quantizeGrid': quantizeGrid.value,
          'quantizeStrength': quantizeStrength.value,
          'quantizeEnds': quantizeEnds.value,
          'humanizeTiming': humanizeTiming.value,
          'humanizeVelocity': humanizeVelocity.value,
          'chordType': chordType.value,
          'chordInversion': chordInversion.value,
          'arpStyle': arpStyle.value,
          'arpGrid': arpGrid.value,
          'arpGate': arpGate.value,
          'arpOctaves': arpOctaves.value,
          'arpKeepOriginal': arpKeepOriginal.value,
          'strokePattern': strokePattern.value,
          'strokeDownSpread': strokeDownSpread.value,
          'strokeUpSpread': strokeUpSpread.value,
          'strokeFalloff': strokeFalloff.value,
          'strokeDownAccent': strokeDownAccent.value,
          'strokeUpAccent': strokeUpAccent.value,
          'articulationStaccatoMs': articulationStaccatoMs.value,
          'articulationPalmMs': articulationPalmMs.value,
          'articulationPalmVelocity': articulationPalmVelocity.value,
        }),
      );
    } catch (e) {
      debugPrint('[looptap] prefs save failed: $e');
    }
  }

  Future<void> setHaptics(bool v) async {
    haptics.value = v;
    await _persist();
  }

  Future<void> acknowledgePolicyNotice(String id) async {
    acknowledgedPolicyNotice.value = id;
    await _persist();
  }

  Future<void> setMetro(bool v) async {
    metro.value = v;
    await _persist();
  }

  Future<void> setAnalyticsEnabled(bool v) async {
    analyticsEnabled.value = v;
    await _persist();
  }

  Future<void> setVocalLatencyMs(int v) async {
    vocalLatencyMs.value = v.clamp(0, 250).toInt();
    await _persist();
  }

  List<int> favoritesForInstrumentRole(String role) =>
      List<int>.of(instrumentFavorites.value[role] ?? const []);

  bool isInstrumentFavorite(String role, int program) =>
      instrumentFavorites.value[role]?.contains(program) ?? false;

  Future<void> toggleInstrumentFavorite(String role, int program) async {
    final next = {
      for (final e in instrumentFavorites.value.entries)
        e.key: List<int>.of(e.value),
    };
    final list = next.putIfAbsent(role, () => <int>[]);
    if (list.contains(program)) {
      list.remove(program);
    } else {
      list.add(program);
      list.sort();
    }
    if (list.isEmpty) next.remove(role);
    instrumentFavorites.value = next;
    await _persist();
  }
}
