// LoopTap — Songs (home). README §1: landscape full-screen, 3-col grid of song
// cards + a dashed "start a new loop" card. Header logo + Settings + My Page + New.
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../services/iap_types.dart' show usesWebCheckout;
import '../input_kind.dart';
import '../layout_mode.dart';
import '../widgets/first_song_card.dart';
import '../widgets/new_song_dialog.dart';
import '../models/loop_models.dart';
import '../state/loop_prefs.dart';
import '../state/loop_store.dart';
import '../theme/atoms.dart';
import '../theme/tokens.dart';
import '../widgets/save_error.dart';
import '../state/cloud_auto_backup.dart';
import '../widgets/cloud_backup_actions.dart';
import '../music/song_card_art.dart';
import '../widgets/song_card_art.dart';
import '../widgets/song_cloud_badge.dart';
import '../announcements/announcement_service.dart';
import '../announcements/announcement_widgets.dart';
import '../widgets/library_notice.dart';
import '../widgets/pro_offline_banner.dart';
import '../widgets/update_notice.dart';
import '../widgets/project_backup_actions.dart';
import '../widgets/policy_notice.dart';
import '../widgets/sheets/account_sheet.dart';
import '../widgets/sheets/key_sheet.dart' show ltScaleLabel;
import '../widgets/sheets/paywall_sheet.dart';
import '../widgets/sheets/settings_sheet.dart';
import '../widgets/sheets/midi_import_sheet.dart';
import 'edit_screen.dart';

/// 비-Pro 사용자가 만들 수 있는 작업물 최대 개수.
const int kFreeSongQuota = 4;

/// Songs that count against the free quota — the bundled demos (ids
/// `seed…`) are not the user's work and don't (C15 / M4).
int userSongCount(Iterable<Song> songs) =>
    songs.where((s) => !s.id.startsWith('seed')).length;

/// True when a non-Pro user is at the free quota (demos excluded).
bool atFreeQuota(LoopStore store) =>
    !store.proActive && userSongCount(store.songs) >= kFreeSongQuota;

class SongsScreen extends StatefulWidget {
  const SongsScreen({super.key});

  /// Tests force the song list's desktop (true) or phone (false) flow; null =
  /// the editor's rule ([LayoutMode.wide]).
  @visibleForTesting
  static bool? debugDesktopOverride;

  /// ui-029: the device is a PC (file windows; the settings window's rows).
  /// Not the layout: a tablet shows the desktop layout and is not a PC.
  static bool get pcDevice => debugDesktopOverride ?? LayoutMode.desktopOs;

  /// Test seam for "start from a MIDI file"; null = the platform picker.
  @visibleForTesting
  static MidiFilePicker? debugMidiPicker;

  /// Test seam for the cards' "edited ... ago"; null = the clock.
  @visibleForTesting
  static DateTime Function()? debugNow;

  @override
  State<SongsScreen> createState() => _SongsScreenState();
}

class _SongsScreenState extends State<SongsScreen> {
  /// Select mode (2026-11-02): the header's check button picks songs to
  /// delete or export (as backups) together.
  bool _selecting = false;
  final Set<String> _picked = {};

  void _startSelect([Song? first]) => setState(() {
    _selecting = true;
    if (first != null) _picked.add(first.id);
  });

  void _endSelect() => setState(() {
    _selecting = false;
    _picked.clear();
  });

  void _toggle(Song song) => setState(() {
    if (!_picked.remove(song.id)) _picked.add(song.id);
  });

  List<Song> _pickedSongs(LoopStore store) => [
    for (final s in store.songs)
      if (_picked.contains(s.id)) s,
  ];

  Future<void> _deletePicked(BuildContext context) async {
    final store = context.read<LoopStore>();
    final songs = _pickedSongs(store);
    if (songs.isEmpty) return;
    final l = L10n.of(context);
    // ui-026 D: songs with a cloud copy ask about the copy too
    final copies = await cloudCopiesOf(songs);
    if (!context.mounted) return;
    if (copies.isNotEmpty) {
      final choice = await askDeleteWithCloud(
        context,
        title: _desktop ? l.ltSongsDeletePickedTitle(songs.length) : l.phoneSongsDeleteTitle(songs.length),
      );
      if (choice == null) return;
      try {
        for (final song in songs) {
          await store.delete(song.id);
        }
      } catch (_) {
        if (context.mounted) showSongSaveError(context);
      }
      // (the picking ends with the songs; the cloud's answer is not waited for)
      if (mounted) _endSelect();
      if (choice == DeleteWithCloud.both && context.mounted) await deleteCloudCopies(context, copies.values);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (dctx) => AlertDialog(
            backgroundColor: LT.surface,
            title: Text(
              _desktop ? l.ltSongsDeletePickedTitle(songs.length) : l.phoneSongsDeleteTitle(songs.length),
              style: LTType.inter(size: 16, weight: FontWeight.w800, color: LT.danger),
            ),
            content: Text(
              l.projectDeleteBody,
              style: LTType.inter(size: 13, color: LT.t1),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dctx).pop(false),
                child: Text(
                  l.cancel,
                  style: LTType.inter(size: 14, weight: FontWeight.w700, color: LT.t3),
                ),
              ),
              TextButton(
                key: const ValueKey('songs-delete-confirm'),
                onPressed: () => Navigator.of(dctx).pop(true),
                child: Text(
                  l.delete,
                  style: LTType.inter(size: 14, weight: FontWeight.w800, color: LT.danger),
                ),
              ),
            ],
          ),
    );
    if (ok != true) return;
    try {
      for (final song in songs) {
        await store.delete(song.id);
      }
    } catch (_) {
      if (context.mounted) showSongSaveError(context);
    }
    if (mounted) _endSelect();
  }

  Future<void> _exportPicked(BuildContext context) async {
    final songs = _pickedSongs(context.read<LoopStore>());
    if (songs.isEmpty) return;
    final made = await backupSongs(context, songs, desktop: SongsScreen.pcDevice);
    if (made > 0 && mounted) _endSelect();
  }

  /// Card ⋯ → Export: the editor's export drawer for this song; the list
  /// comes back when it closes.
  void _exportSong(BuildContext context, Song song) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EditScreen(song: song, exportOnOpen: true)),
    );
  }

  void _open(BuildContext context, Song song) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => EditScreen(song: song)));
  }

  /// The desktop UI (the editor's own rule; tests set the override).
  bool get _desktop => SongsScreen.debugDesktopOverride ?? LayoutMode.wide(context);

  /// A new song. A free account at its quota (4 songs) sees the paywall
  /// first. Then the three ways of the same weight (ui-006 A; ui-024 C: on a
  /// phone too). [firstCard]: the phone's "first song" card, whose button
  /// says "start with a hum": no window, straight to humming.
  Future<void> _new(BuildContext context, {bool firstCard = false}) async {
    final store = context.read<LoopStore>();
    if (atFreeQuota(store)) {
      await showPaywallSheet(context, trigger: PaywallTrigger.songQuota);
      if (!context.mounted) return;
      // the paywall closed and the account is still free: nothing more
      if (!context.read<LoopStore>().proActive) return;
    }
    if (!context.mounted) return;
    final l = L10n.of(context);
    final firstSong = userSongCount(store.songs) == 0;
    final start =
        firstCard && !_desktop ? NewSongStart.hum : await showNewSongDialog(context, phone: !_desktop || !InputKind.instance.keys);
    if (!context.mounted || start == null) return;
    switch (start) {
      case NewSongStart.hum:
        // ui-006 B (ui-024 E: on a phone too): record, listen, editor; a song
        // with the melody only, made when "add this melody" is pressed
        final song = store.createHumStart();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder:
                (_) => EditScreen(
                  song: song,
                  humStart: true,
                  guidedEntrySource: firstSong ? 'first_song' : 'new_song',
                ),
          ),
        );
      case NewSongStart.midi:
        // ui-006 C: the whole file, no passage window; the editor opens
        // in the arrange view and says what it opened
        final picked = await pickMidiSong(context, picker: SongsScreen.debugMidiPicker);
        if (picked == null || !context.mounted) return;
        final song = picked.song;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder:
                (_) => EditScreen(
                  song: song,
                  midiOpenedNote: l.midiOpenedToast(
                    picked.fileName,
                    song.sections.first.trackMetas.length,
                    song.sections.fold(0, (n, s) => n + s.bars),
                  ),
                ),
          ),
        );
      case NewSongStart.blank:
        _open(context, store.createBlank());
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LoopStore>();
    // ui-024 A: a phone's list has small margins and one top row, so that
    // two rows of cards show. (Enlarged text keeps the roomy layout.)
    final phone = !_desktop && MediaQuery.textScalerOf(context).scale(14) <= 19;
    // ui-024 B: the system's back ends the picking (it used to leave the app)
    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _selecting) _endSelect();
      },
      child: Scaffold(
      backgroundColor: LT.bg,
      body: SafeArea(
        child: Padding(
          padding: phone ? const EdgeInsets.fromLTRB(12, 0, 12, 8) : const EdgeInsets.fromLTRB(28, 20, 28, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_selecting)
                _SelectBar(
                  desktop: _desktop,
                  count: _picked.length,
                  allPicked:
                      store.songs.isNotEmpty &&
                      store.songs.every((s) => _picked.contains(s.id)),
                  onSelectAll:
                      () => setState(() {
                        if (store.songs.every((s) => _picked.contains(s.id))) {
                          _picked.clear();
                        } else {
                          _picked.addAll(store.songs.map((s) => s.id));
                        }
                      }),
                  onExport: () => _exportPicked(context),
                  onDelete: () => _deletePicked(context),
                  onDone: _endSelect,
                )
              else
                _Header(
                  desktop: _desktop,
                  // ui-013 B: the one place a backup file is opened (desktop)
                  // (ui-024 A: on a phone too; it stays in Settings as well)
                  onOpenBackup: () => openBackupAsNewSong(context),
                  onNew: () => _new(context),
                  // ui-006 A, ui-024 F: the MIDI file is one of the three
                  // ways in the "new song" window (a phone's row had a
                  // button that made a song of a passage)
                  onImportMidi: null,
                  // ui-024 B: a phone picks with a long press or the card's
                  // menu; its row has no "select" button
                  onSelect:
                      !_desktop || store.songs.isEmpty ? null : () => _startSelect(),
                ),
              if (store.loaded) const LibraryNoticeBanner(),
              // biz-001 A.4: Pro could not be checked (Windows)
              if (store.loaded) const ProOfflineBanner(),
              // ops-002: a new version is out (Windows)
              if (store.loaded) const UpdateBanner(),
              // remote announcements (one banner; critical popup gate)
              // popup only (critical); no banners over the songs
              if (store.loaded) const AnnouncementHomeBanner(showBanner: false),
              SizedBox(height: phone ? 6 : 18),
              Expanded(
                child:
                    !store.loaded
                        ? const Center(
                          child: CircularProgressIndicator(color: LT.lime),
                        )
                        : _Grid(
                          songs: store.songs,
                          onOpen:
                              (s) =>
                                  _selecting ? _toggle(s) : _open(context, s),
                          onNew: () => _new(context),
                          onFirst: () => _new(context, firstCard: true),
                          desktop: _desktop,
                          selecting: _selecting,
                          picked: _picked,
                          onLongPress: (s) => _selecting ? _toggle(s) : _startSelect(s),
                          onExport: (s) => _exportSong(context, s),
                        ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.desktop,
    required this.onOpenBackup,
    required this.onNew,
    required this.onImportMidi,
    required this.onSelect,
  });

  /// ui-013 B: desktop wording for the tooltips, and the desktop Settings.
  final bool desktop;

  /// "Open a backup file" (desktop; null on phones, where it is in Settings).
  final VoidCallback? onOpenBackup;
  final VoidCallback onNew;

  /// Null: no import button (desktop).
  final VoidCallback? onImportMidi;

  /// Select mode; null with no songs.
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) => _row(context);

  Widget _row(BuildContext context) {
    final l = L10n.of(context);
    // ui-024 A: a phone's row is 44 px: the logo's words, then the buttons
    final phone = !desktop && MediaQuery.textScalerOf(context).scale(14) <= 19;
    final double size = phone ? 36 : 40;
    Widget logo(double fontSize) => Text.rich(
      TextSpan(
        style: LTType.inter(
          size: fontSize,
          weight: FontWeight.w800,
          color: LT.t1,
          letterSpacing: -0.4,
        ),
        children: [
          const TextSpan(text: 'Hum'),
          TextSpan(
            text: 'Track',
            style: const TextStyle(color: LT.lime),
          ),
        ],
      ),
      maxLines: 1,
    );
    return LayoutBuilder(builder: (context, constraints) {
      final brand = Row(children: [
        // logo — HumTrack app icon (lime hummingbird), rounded to match the badge
        ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: Image.asset(
            'assets/icon/app_icon.png',
            width: 34,
            height: 34,
            fit: BoxFit.cover,
            cacheWidth: 96,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            logo(20),
            LtLabel(l.ltSongsTagline, color: LT.t3),
          ],
        )),
      ]);
      final items = <Widget>[
        // 2026-11-02: our announcements, with a dot while some are unread
        ListenableBuilder(
          listenable: Listenable.merge([
            AnnouncementService.instance,
            LoopPrefs.instance.acknowledgedPolicyNotice,
          ]),
          builder: (context, _) {
            final unread =
                AnnouncementService.instance.unreadCount +
                (policyNoticePending ? 1 : 0);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                IconBtn(
                  key: const ValueKey('songs-announcements'),
                  icon: Symbols.campaign,
                  size: size,
                  tooltip: l.annTitle,
                  onTap: () => AnnouncementCenterScreen.open(context),
                ),
                if (unread > 0)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: IgnorePointer(
                      child: Container(
                        key: const ValueKey('songs-announcements-dot'),
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: LT.danger,
                          shape: BoxShape.circle,
                          border: Border.all(color: LT.bg, width: 2),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (onOpenBackup != null)
          IconBtn(
            key: const ValueKey('songs-open-backup'),
            icon: desktop ? LtIcons.download : LtIcons.openBackup,
            size: size,
            tooltip: l.backupOpen,
            onTap: onOpenBackup!,
          ),
        // 2026-11-02: import (MIDI) as an icon; the check icon selects songs
        // (delete / export together). Opening a backup is in Settings (phones).
        if (onImportMidi != null)
          IconBtn(
            key: const ValueKey('songs-import-midi'),
            icon: LtIcons.download,
            size: size,
            tooltip: l.ltSongsImportMidi,
            onTap: onImportMidi!,
          ),
        if (onSelect != null) ...[
          IconBtn(
            key: const ValueKey('songs-select'),
            icon: Symbols.checklist,
            size: size,
            tooltip: l.songsSelectTip,
            onTap: onSelect!,
          ),
        ],
        // biz-001 A.2: on Windows the PRO button is always there — the
        // subscription window for a free account, the account window for Pro.
        // Elsewhere it shows only when Pro (and opens the account).
        if (context.watch<LoopStore>().proActive)
          _ProBadge(height: phone ? 32 : 40, onTap: () => showAccountSheet(context))
        else if (usesWebCheckout(defaultTargetPlatform))
          _ProBadge(height: phone ? 32 : 40, onTap: () => showPaywallSheet(context)),
        IconBtn(
          key: const ValueKey('songs-settings'),
          icon: LtIcons.settings,
          size: size,
          tooltip: l.ltSettingsTitle,
          onTap: () => showSettingsSheet(context, desktop: SongsScreen.pcDevice),
        ),
        _MyPageButton(desktop: desktop, size: size),
        Pill(
          key: const ValueKey('songs-new'),
          label: l.ltSongsNewSong,
          icon: LtIcons.add,
          tone: PillTone.lime,
          height: size,
          fontSize: phone ? 13 : 14,
          horizontalPadding: phone ? 14 : 18,
          onTap: onNew,
        ),
      ];
      if (phone) {
        return SizedBox(
          key: const ValueKey('songs-header'),
          height: 44,
          child: Row(
            children: [
              logo(18),
              const SizedBox(width: 12),
              // (a narrow phone, long words: the buttons scroll, "new" first)
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (final (i, item) in items.indexed) ...[if (i > 0) const SizedBox(width: 4), item],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }
      final controls = Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center, children: items);
      if (constraints.maxWidth < 1000 || MediaQuery.textScalerOf(context).scale(14) > 19) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [brand, const SizedBox(height: 8), controls]);
      }
      return Row(children: [Expanded(child: brand), const SizedBox(width: 16), controls]);
    });
  }
}

/// Select mode header: done · "N selected" · select all · export · delete.
class _SelectBar extends StatelessWidget {
  const _SelectBar({
    required this.desktop,
    required this.count,
    required this.allPicked,
    required this.onSelectAll,
    required this.onExport,
    required this.onDelete,
    required this.onDone,
  });
  /// ui-013 B: on desktop a backup has one name ("Make a backup file").
  final bool desktop;
  final int count;
  final bool allPicked;
  final VoidCallback onSelectAll, onExport, onDelete, onDone;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    Widget action(String key, IconData icon, String label, VoidCallback? onTap, {Color color = LT.t1}) =>
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: TextButton.icon(
            key: ValueKey(key),
            onPressed: onTap,
            style: TextButton.styleFrom(
              foregroundColor: color,
              disabledForegroundColor: LT.t3,
              backgroundColor: LT.surface2,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LTRadius.pill),
                side: const BorderSide(color: LT.border),
              ),
            ),
            icon: Icon(icon, size: 18),
            label: Text(label, style: LTType.inter(size: 13, weight: FontWeight.w700, color: onTap == null ? LT.t3 : color)),
          ),
        );
    return SizedBox(
      key: const ValueKey('songs-select-bar'),
      height: 44,
      child: Row(
        children: [
          IconBtn(
            key: const ValueKey('songs-select-done'),
            icon: LtIcons.close,
            size: 40,
            tooltip: l.ltSongsSelectCancel,
            onTap: onDone,
          ),
          const SizedBox(width: 12),
          Text(
            // ui-024 B: the phone's words ("2 songs picked")
            desktop ? l.ltSongsSelected(count) : l.phoneSongsPicked(count),
            key: const ValueKey('songs-select-count'),
            maxLines: 1,
            style: LTType.inter(size: desktop ? 18 : 15, weight: FontWeight.w800, color: LT.t1),
          ),
          const SizedBox(width: 12),
          // (the buttons have all the width the count leaves; with a spacer
          // beside them they had half of it and were cut on a phone)
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Row(
                children: [
                  action(
                    'songs-select-all',
                    allPicked ? Symbols.remove_done : Symbols.done_all,
                    l.ltSongsSelectAll,
                    onSelectAll,
                  ),
                  action(
                    'songs-export-picked',
                    Icons.archive_outlined,
                    desktop ? l.backupMake : l.ltBackupMake,
                    count == 0 ? null : onExport,
                  ),
                  action(
                    'songs-delete-picked',
                    Icons.delete_outline,
                    l.ltSongsDeletePicked,
                    count == 0 ? null : onDelete,
                    color: LT.danger,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pro 활성 시 헤더에 노출되는 lime pill — 시각적 active 피드백.
/// 탭하면 account sheet 로 이동 (구독 관리 진입점).
class _ProBadge extends StatelessWidget {
  const _ProBadge({required this.onTap, this.height = 40});
  final VoidCallback onTap;

  /// (ui-024 A: 32 in a phone's 44 px row; the press takes the row's height)
  final double height;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('songs-pro'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: height >= 40 ? _chip() : SizedBox(height: 44, child: Center(widthFactor: 1, child: _chip())),
    );
  }

  Widget _chip() {
    return Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: LT.lime,
          borderRadius: BorderRadius.circular(LTRadius.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Ms(LtIcons.workspacePremium, size: 18, color: LT.bg),
            const SizedBox(width: 6),
            Text(
              'PRO',
              style: LTType.inter(
                size: 13,
                weight: FontWeight.w900,
                color: LT.bg,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
    );
  }
}

class _MyPageButton extends StatelessWidget {
  const _MyPageButton({required this.desktop, this.size = 40});

  /// ui-013 B: on desktop the button says what it is (a tooltip).
  final bool desktop;

  /// (ui-024 A: 36 in a phone's row, with a 44 px press and its name on a
  /// long press)
  final double size;

  @override
  Widget build(BuildContext context) {
    final button = _button(context);
    if (!desktop) {
      if (size >= 40) return button;
      final tip = L10n.of(context).songsAccountTip;
      return Tooltip(message: tip, child: Semantics(button: true, label: tip, child: button));
    }
    final tip = L10n.of(context).songsAccountTip;
    return Tooltip(
      message: tip,
      child: Semantics(
        button: true,
        label: tip,
        child: MouseRegion(cursor: SystemMouseCursors.click, child: button),
      ),
    );
  }

  Widget _button(BuildContext context) {
    final user = context.watch<LoopStore>().user;
    final initial =
        user == null
            ? null
            : ((user['name'] ?? 'U').isNotEmpty
                ? user['name']![0].toUpperCase()
                : 'U');
    final circle = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: user != null ? LT.lime : LT.surface2,
          shape: BoxShape.circle,
          border: Border.all(
            color: user != null ? Colors.transparent : LT.border,
          ),
        ),
        child: Center(
          child:
              user != null
                  ? Text(
                    initial!,
                    style: LTType.inter(
                      size: 16,
                      weight: FontWeight.w900,
                      color: LT.bg,
                    ),
                  )
                  : const Ms(LtIcons.person, size: 20, color: LT.t1),
        ),
    );
    return GestureDetector(
      key: const ValueKey('songs-account'),
      behavior: HitTestBehavior.opaque,
      onTap: () => showAccountSheet(context),
      child: size >= 40 ? circle : SizedBox(width: 44, height: 44, child: Center(child: circle)),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.songs,
    required this.onOpen,
    required this.onNew,
    required this.onFirst,
    required this.selecting,
    required this.picked,
    required this.onLongPress,
    required this.onExport,
    this.desktop = false,
  });
  final bool desktop;
  final List<Song> songs;
  final void Function(Song) onOpen;
  final VoidCallback onNew;

  /// The "first song" card's button.
  final VoidCallback onFirst;
  final bool selecting;
  final Set<String> picked;
  final void Function(Song) onLongPress, onExport;

  @override
  Widget build(BuildContext context) {
    final firstSong = userSongCount(songs) == 0;
    final scaler = MediaQuery.textScalerOf(context);
    final enlarged = scaler.scale(14) > 19;
    return LayoutBuilder(builder: (context, constraints) {
      // ui-024 A: a phone has four cards a row (three when it is narrower
      // than 800), 150 high: two rows show on 844 x 390
      final phone = !desktop && !enlarged;
      final columns =
          enlarged
              ? (constraints.maxWidth < 760 ? 1 : 2)
              : phone
              ? (constraints.maxWidth >= 776 ? 4 : 3)
              : (constraints.maxWidth < 700 ? 2 : 3);
      final gap = phone ? 12.0 : 14.0;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      double textHeight(String text, double size, double lineHeight, {FontWeight weight = FontWeight.w400, double inset = 28}) {
        final painter = TextPainter(text: TextSpan(text: text,
          style: DefaultTextStyle.of(context).style.copyWith(fontSize: size, height: lineHeight, fontWeight: weight)),
          textScaler: scaler, textDirection: Directionality.of(context))..layout(maxWidth: (width - inset).clamp(1, double.infinity));
        return painter.height;
      }
      final l = L10n.of(context);
      final buttonHeight = (textHeight(l.ltGuidedStart, 12, 1.4, inset: 78) + 24).clamp(48.0, double.infinity);
      final needed = 28 + textHeight(l.ltFirstSongTitle, 16, 1.4, weight: FontWeight.w800) +
          8 + textHeight(firstSongHint(l), 11, 1.4) + 12 + buttonHeight;
      return GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: gap,
        crossAxisSpacing: gap,
        mainAxisExtent:
            phone
                ? 150
                : firstSong
                ? needed.clamp(210.0, double.infinity)
                // (ui-031: the desktop's card is 158 high)
                : 158 * (scaler.scale(14) / 14).clamp(1.0, double.infinity),
      ),
      itemCount: songs.length + 1,
      itemBuilder: (context, i) {
        if (firstSong && i == 0) return FirstSongCard(onStart: onFirst, desktop: desktop, compact: phone);
        if (!firstSong && i == songs.length) {
          // no "new" card while picking songs
          return selecting ? const SizedBox.shrink() : _NewCard(onTap: onNew, phone: !desktop);
        }
        final song = songs[firstSong ? i - 1 : i];
        return _SongCard(
          desktop: desktop,
          song: song,
          selecting: selecting,
          picked: picked.contains(song.id),
          onTap: () => onOpen(song),
          onLongPress: () => onLongPress(song),
          onExport: () => onExport(song),
          onRename: () => _renameSong(context, song),
          onDuplicate: () => _duplicateSong(context, song),
          onBackup: () => backupSong(context, song, desktop: SongsScreen.pcDevice),
          onCloud: () => backupSongToCloud(context, song),
          onDelete: () => _deleteSong(context, song),
        );
      },
    );
    });
  }

  Future<void> _renameSong(BuildContext context, Song song) async {
    final store = context.read<LoopStore>();
    // The dialog owns (and disposes) its controller: disposing it here right
    // after showDialog returns would race the route's exit animation.
    final newTitle = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(initial: song.title),
    );
    if (newTitle != null &&
        newTitle.trim().isNotEmpty &&
        newTitle != song.title) {
      try {
        await store.rename(song.id, newTitle);
      } catch (_) {
        if (context.mounted) showSongSaveError(context);
      }
    }
  }

  Future<void> _duplicateSong(BuildContext context, Song song) async {
    final store = context.read<LoopStore>();
    // a duplicate is a new song — same free-quota gate as "New song".
    if (atFreeQuota(store)) {
      await showPaywallSheet(context, trigger: PaywallTrigger.songQuota);
      if (!context.mounted) return;
      if (!context.read<LoopStore>().proActive) return;
    }
    try {
      await store.duplicate(song);
    } catch (_) {
      if (context.mounted) showSongSaveError(context);
    }
  }

  Future<void> _deleteSong(BuildContext context, Song song) async {
    final store = context.read<LoopStore>();
    final l = L10n.of(context);
    // ui-026 D: a song with a cloud copy asks about the copy too
    final copies = await cloudCopiesOf([song]);
    if (!context.mounted) return;
    if (copies.isNotEmpty) {
      final choice = await askDeleteWithCloud(context, title: l.projectDeleteTitle(song.title));
      if (choice == null) return;
      try {
        await store.delete(song.id);
      } catch (_) {
        if (context.mounted) showSongSaveError(context);
      }
      if (choice == DeleteWithCloud.both && context.mounted) await deleteCloudCopies(context, copies.values);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (dctx) => AlertDialog(
            backgroundColor: LT.surface,
            title: Text(
              l.projectDeleteTitle(song.title),
              style: LTType.inter(
                size: 16,
                weight: FontWeight.w800,
                color: LT.danger,
              ),
            ),
            content: Text(
              l.projectDeleteBody,
              style: LTType.inter(size: 13, color: LT.t1),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dctx).pop(false),
                child: Text(
                  l.cancel,
                  style: LTType.inter(
                    size: 14,
                    weight: FontWeight.w700,
                    color: LT.t3,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(dctx).pop(true),
                child: Text(
                  l.delete,
                  style: LTType.inter(
                    size: 14,
                    weight: FontWeight.w800,
                    color: LT.danger,
                  ),
                ),
              ),
            ],
          ),
    );
    if (ok == true) {
      try {
        await store.delete(song.id);
      } catch (_) {
        if (context.mounted) showSongSaveError(context);
      }
    }
  }
}

/// ui-031 (WO-12): a song's card. The upper 60 % is the song's picture (its
/// melody as a line; see SongCardArt) with the key chip (and the BPM chip
/// on the desktop) at the top left and the cloud mark at the top right.
/// Under it the title and a small line: the length, the number of tracks
/// (desktop), when it was edited.
class _SongCard extends StatefulWidget {
  const _SongCard({
    required this.desktop,
    required this.song,
    required this.selecting,
    required this.picked,
    required this.onLongPress,
    required this.onExport,
    required this.onTap,
    required this.onRename,
    required this.onDuplicate,
    required this.onBackup,
    required this.onCloud,
    required this.onDelete,
  });
  final bool desktop;
  final Song song;
  final bool selecting, picked;
  final VoidCallback onLongPress, onExport;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDuplicate;
  final VoidCallback onBackup;
  final VoidCallback onCloud;
  final VoidCallback onDelete;

  @override
  State<_SongCard> createState() => _SongCardState();
}

class _SongCardState extends State<_SongCard> {
  // (the desktop: the pointer is over the card)
  bool _hover = false;

  /// "Yesterday", "5 min ago", "Nov 20".
  String _edited(BuildContext context, L10n l, DateTime at) {
    final now = (SongsScreen.debugNow ?? DateTime.now)();
    final ago = songEditedAgo(at, now);
    return switch (ago.unit) {
      SongEditedUnit.now => l.songEditedNow,
      SongEditedUnit.minutes => l.songEditedMinutes(ago.n),
      SongEditedUnit.hours => l.songEditedHours(ago.n),
      SongEditedUnit.yesterday => l.songEditedYesterday,
      SongEditedUnit.days => l.songEditedDays(ago.n),
      SongEditedUnit.date =>
        at.year == now.year
            ? MaterialLocalizations.of(context).formatShortMonthDay(at)
            : MaterialLocalizations.of(context).formatShortDate(at),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final song = widget.song;
    final desktop = widget.desktop;
    final picked = widget.picked;
    final art = SongCardArt.of(song);
    final color = art.color ?? LT.t2;
    final at = song.updatedAt;
    final meta = [
      songCardLength(art.seconds),
      if (desktop) l.songCardTracks(art.tracks),
      if (at != null) _edited(context, l, at),
    ].join(' · ');
    Widget chip(String key, String text, {required Color fg, required Color bg}) => Container(
      key: ValueKey('$key-${song.id}'),
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(LTRadius.pill)),
      // (as wide as its words, no wider)
      child: Center(
        widthFactor: 1,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: LTType.inter(size: 11, weight: FontWeight.w800, color: fg),
        ),
      ),
    );
    final card = AnimatedContainer(
      duration: LTMotion.state,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color:
            picked
                ? LT.lime.withValues(alpha: .08)
                : _hover
                ? LT.surface2
                : LT.surface,
        borderRadius: BorderRadius.circular(LTRadius.card),
        border: Border.all(
          color:
              picked
                  ? LT.lime
                  : _hover
                  ? LT.borderStrong
                  : LT.border,
          width: picked ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 60,
            child: Stack(
              key: ValueKey('song-card-art-${song.id}'),
              children: [
                Positioned.fill(
                  child: SongCardArtView(art: art, emptyLabel: l.songCardEmpty),
                ),
                // the key (and the tempo on the desktop); the top right
                // corner is the cloud mark's
                Positioned(
                  left: 10,
                  top: 10,
                  right: 44,
                  child: Row(
                    children: [
                      Flexible(
                        child: chip(
                          'song-card-key',
                          '${song.key} ${ltScaleLabel(l, song.scale)}',
                          fg: color,
                          bg: color.withValues(alpha: .13),
                        ),
                      ),
                      if (desktop) ...[
                        const SizedBox(width: 6),
                        chip('song-card-bpm', '${song.bpm} BPM', fg: LT.t2, bg: LT.surface3),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 40,
            child: Padding(
              // (the menu's dots are at the right end)
              padding: EdgeInsets.fromLTRB(desktop ? 14 : 12, 0, 44, 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    key: ValueKey('song-card-title-${song.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.inter(size: 14, weight: FontWeight.w700, color: LT.t1),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    key: ValueKey('song-card-meta-${song.id}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LTType.mono(size: 10, color: LT.t3),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    final tap = GestureDetector(
      key: ValueKey('song-card-${song.id}'),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: card,
    );
    return Stack(
      children: [
        Positioned.fill(
          child:
              desktop
                  ? MouseRegion(
                    cursor: SystemMouseCursors.click,
                    onEnter: (_) => setState(() => _hover = true),
                    onExit: (_) => setState(() => _hover = false),
                    child: tap,
                  )
                  : tap,
        ),
        // select mode: a check mark instead of the cloud mark and the menu
        if (widget.selecting)
          Positioned(
            top: 8,
            right: 8,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: LTMotion.state,
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: picked ? LT.lime : LT.bg.withValues(alpha: .7),
                  border: Border.all(color: picked ? LT.lime : LT.borderStrong, width: 1.5),
                ),
                child:
                    picked
                        ? const Icon(Icons.check_rounded, size: 16, color: LT.bg)
                        : null,
              ),
            ),
          )
        else ...[
          // biz-001 D: the automatic cloud backup's mark (ui-031: top right)
          Positioned(top: 8, right: 8, child: SongCloudBadge(songId: song.id)),
          // the three dots: export, backup, rename, duplicate, delete
          Positioned(
            bottom: desktop ? 6 : 0,
            right: desktop ? 6 : 0,
            child: _CardMenu(
              desktop: desktop,
              // ui-024 B: "select several" starts the picking with this song
              onSelectMany: desktop ? null : widget.onLongPress,
              onExport: widget.onExport,
              onRename: widget.onRename,
              onDuplicate: widget.onDuplicate,
              onBackup: widget.onBackup,
              onCloud: widget.onCloud,
              onDelete: widget.onDelete,
              songId: song.id,
            ),
          ),
        ],
      ],
    );
  }
}

class _CardMenu extends StatelessWidget {
  const _CardMenu({
    required this.desktop,
    required this.onExport,
    required this.onRename,
    required this.onDuplicate,
    required this.onBackup,
    required this.onCloud,
    required this.onDelete,
    required this.songId,
    this.onSelectMany,
  });

  /// ui-026 D: the song (is it "not kept in the cloud"?).
  final String songId;

  /// "Select several" (the phone; null: no such item).
  final VoidCallback? onSelectMany;

  /// ui-013 B: on desktop "Export" and "Make a backup file" come first, each
  /// with a line that says what it makes.
  final bool desktop;
  final VoidCallback onExport;
  final VoidCallback onRename;
  final VoidCallback onDuplicate;
  final VoidCallback onBackup;
  final VoidCallback onCloud;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    PopupMenuItem<String> item(
      String value,
      Widget icon,
      String label, {
      String? hint,
      Color color = LT.t1,
      Key? key,
    }) {
      final name = Text(label, style: LTType.inter(size: 13, weight: FontWeight.w600, color: color));
      return PopupMenuItem(
        key: key,
        value: value,
        child: Row(
          children: [
            icon,
            const SizedBox(width: 10),
            Flexible(
              child:
                  hint == null
                      ? name
                      : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          name,
                          const SizedBox(height: 2),
                          Text(
                            hint,
                            key: ValueKey('card-$value-hint'),
                            style: LTType.inter(size: 11, color: LT.t2),
                          ),
                        ],
                      ),
            ),
          ],
        ),
      );
    }

    final export = item(
      'export',
      const Icon(Icons.ios_share_rounded, size: 16, color: LT.t1),
      l.ltCardExport,
      hint: desktop ? l.cardExportHint : null,
      key: const ValueKey('card-export'),
    );
    final rename = item('rename', const Ms(LtIcons.edit, size: 16, color: LT.t1), l.projectOptionRename);
    final duplicate = item('duplicate', const Ms(LtIcons.layers, size: 16, color: LT.t1), l.projectOptionDuplicate);
    final backup = item(
      'backup',
      const Icon(Icons.archive_outlined, size: 16, color: LT.t1),
      desktop ? l.backupMake : l.ltBackupMake,
      hint: desktop ? l.backupMakeHint : null,
      key: const ValueKey('card-backup'),
    );
    // cloud backup: built only with HUMTRACK_CLOUD_BACKUP (default off)
    final cloudItem = item(
      'cloud',
      const Icon(Icons.cloud_upload_outlined, size: 16, color: LT.t1),
      l.ltCloudMenu,
      key: const ValueKey('card-cloud'),
    );
    final delete = item(
      'delete',
      const Ms(LtIcons.delete, size: 16, color: LT.danger),
      l.projectOptionDelete,
      color: LT.danger,
    );
    final select = item(
      'select',
      const Ms(Symbols.checklist, size: 16, color: LT.t1),
      l.songsSelectTip,
      key: const ValueKey('card-select'),
    );
    final dots = Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: LT.surface2.withValues(alpha: 0.85),
        shape: BoxShape.circle,
      ),
      child: const Ms(LtIcons.moreHoriz, size: 16, color: LT.t2),
    );
    return PopupMenuButton<String>(
      tooltip: l.ltCardMore,
      color: LT.surface2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LTRadius.control),
        side: const BorderSide(color: LT.border),
      ),
      padding: EdgeInsets.zero,
      // ui-024 A: on a phone the dots take a 44 px press
      icon: desktop ? dots : null,
      child: desktop ? null : SizedBox(width: 44, height: 44, child: Center(child: dots)),
      onSelected: (v) {
        switch (v) {
          case 'export':
            onExport();
            break;
          case 'rename':
            onRename();
            break;
          case 'duplicate':
            onDuplicate();
            break;
          case 'backup':
            onBackup();
            break;
          case 'cloud':
            onCloud();
            break;
          case 'keep':
            CloudAutoBackup.instance.keep(songId);
            break;
          case 'delete':
            onDelete();
            break;
          case 'select':
            onSelectMany?.call();
            break;
        }
      },
      itemBuilder: (_) {
        // biz-001 D: while songs go up by themselves there is nothing to
        // back up by hand
        // ui-026 D: except on a song whose cloud copy was deleted: "upload
        // to cloud" keeps it there again
        final auto = CloudAutoBackup.instance;
        final cloud =
            !cloudBackupBuilt
                ? null
                : !auto.active
                ? cloudItem
                : auto.stateOf(songId) == CloudAutoState.notKept
                ? item(
                  'keep',
                  const Icon(Icons.cloud_upload_outlined, size: 16, color: LT.t1),
                  l.cloudKeep,
                  key: const ValueKey('card-cloud-keep'),
                )
                : null;
        // ui-024 B: the phone's order is the desktop's, with the cloud
        // backup and "select several" before delete
        return desktop
            ? [export, backup, if (cloud != null) cloud, rename, duplicate, delete]
            : [export, backup, rename, duplicate, if (cloud != null) cloud, if (onSelectMany != null) select, delete];
      },
    );
  }
}

class _NewCard extends StatelessWidget {
  const _NewCard({required this.onTap, this.phone = false});
  final VoidCallback onTap;

  /// ui-024: the phone's tile says "new song" (the desktop's words stay).
  final bool phone;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: DottedBorderBox(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Ms(LtIcons.add, size: 28, color: LT.t2),
            const SizedBox(height: 8),
            Text(
              phone ? L10n.of(context).phoneSongsNewCard : L10n.of(context).ltSongsNewCard,
              style: LTType.inter(
                size: 13,
                weight: FontWeight.w700,
                color: LT.t2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A 1.5px dashed rounded rectangle (the "new loop" card border).
class DottedBorderBox extends StatelessWidget {
  const DottedBorderBox({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRectPainter(),
      child: Center(child: child),
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint =
        Paint()
          ..color = LT.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(LTRadius.card),
    );
    final path = Path()..addRRect(rrect);
    const dash = 6.0, gap = 5.0;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Rename prompt; pops the edited title (or null on cancel).
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});
  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return AlertDialog(
      backgroundColor: LT.surface,
      title: Text(
        l.projectOptionRename,
        style: LTType.inter(
          size: 16,
          weight: FontWeight.w800,
          color: LT.t1,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        style: LTType.inter(
          size: 14,
          weight: FontWeight.w600,
          color: LT.t1,
        ),
        cursorColor: LT.lime,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(context).pop(v),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: LT.surface2,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(LTRadius.control),
            borderSide: const BorderSide(color: LT.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(LTRadius.control),
            borderSide: const BorderSide(color: LT.lime),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            l.cancel,
            style: LTType.inter(
              size: 14,
              weight: FontWeight.w700,
              color: LT.t3,
            ),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(
            l.save,
            style: LTType.inter(
              size: 14,
              weight: FontWeight.w800,
              color: LT.lime,
            ),
          ),
        ),
      ],
    );
  }
}
