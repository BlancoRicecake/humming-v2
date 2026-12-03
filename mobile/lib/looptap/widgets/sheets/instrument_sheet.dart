// Instrument picker (melody / bass). Mirrors key_sheet.dart: a centered modal
// with a grid of selectable instruments. Picking is live — the host swaps the
// program + plays a preview note via onPick, so the user can audition several
// before closing. The chosen GM program persists on the song.
//
// ui-030 D (PWO-10): on the phone it is the window frame of the other phone
// windows: the categories in a list on the left, the instruments in a grid
// on the right. What a press does is the same.
import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../layout_mode.dart';
import '../../music/instruments.dart';
import '../../music/soundfont_catalog.dart';
import '../../state/loop_prefs.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import 'lt_modal.dart';
import 'phone_sheet.dart';

Future<void> showInstrumentSheet(
  BuildContext context, {
  required String trackId,
  required String trackLabel,
  required int currentProgram,
  required void Function(int program) onPick,
}) {
  Widget sheet({bool phone = false}) => _InstrumentSheet(
    trackId: trackId,
    trackLabel: trackLabel,
    currentProgram: currentProgram,
    onPick: onPick,
    phone: phone,
  );
  if (!LayoutMode.wide(context)) {
    return showPhoneSheet<void>(context, label: 'instrument', builder: (_) => sheet(phone: true));
  }
  return showLtModal(context, child: sheet());
}

class _InstrumentSheet extends StatefulWidget {
  const _InstrumentSheet({
    required this.trackId,
    required this.trackLabel,
    required this.currentProgram,
    required this.onPick,
    this.phone = false,
  });
  final String trackId;
  final String trackLabel;
  final int currentProgram;
  final void Function(int program) onPick;

  /// ui-030 D: the phone's window frame.
  final bool phone;

  @override
  State<_InstrumentSheet> createState() => _InstrumentSheetState();
}

class _InstrumentSheetState extends State<_InstrumentSheet> {
  late int _program = widget.currentProgram;

  /// null until the first build picks the category holding the current
  /// program (resolved there, not in initState, because the category labels
  /// come from L10n).
  int? _categoryIndex;
  late Set<int> _favorites;

  String get _favoriteKey => instrumentFavoriteKeyForTrack(widget.trackId);

  @override
  void initState() {
    super.initState();
    _favorites =
        LoopPrefs.instance.favoritesForInstrumentRole(_favoriteKey).toSet();
  }

  int _initialCategoryIndex(List<InstrumentCategory> categories) {
    final i = categories.indexWhere(
      (category) => category.instruments.any(
        (inst) => inst.program == widget.currentProgram,
      ),
    );
    return i < 0 ? 0 : i;
  }

  void _pick(int program) {
    // Non-blocking: the host applies immediately for GM / already-downloaded
    // sounds, or kicks off a background download and applies when ready for a
    // not-yet-downloaded catalog sound (progress shows on the cell; the sheet
    // can be closed meanwhile). See edit_screen onPick.
    setState(() => _program = program);
    widget.onPick(program);
  }

  // Catalog `category` values that fold into an existing GM picker group, so a
  // downloaded sound shows up next to its GM siblings (e.g. the FreePats
  // guitars land in the "Guitars" tab) instead of a generic bucket.
  static const Map<String, String> _catalogToGmCategory = {'Guitar': 'Guitars'};

  List<InstrumentCategory> _categories(L10n l) {
    final gm = instrumentCategoriesForTrack(widget.trackId);
    final gmNames = {for (final c in gm) c.label};
    // Group catalog instruments: those whose category maps onto a GM group name
    // merge into it; the rest collect into a single "Cloud sounds" group.
    final merged = <String, List<InstrumentDef>>{};
    final cloud = <InstrumentDef>[];
    for (final inst in _catalogInstruments()) {
      final e = SoundfontCatalog.instance.bySlot(inst.program);
      final target = _catalogToGmCategory[e?.category] ?? e?.category ?? '';
      if (gmNames.contains(target)) {
        (merged[target] ??= <InstrumentDef>[]).add(inst);
      } else {
        cloud.add(inst);
      }
    }
    final base = <InstrumentCategory>[
      for (final c in gm)
        if (merged.containsKey(c.label))
          InstrumentCategory(c.label, [...c.instruments, ...merged[c.label]!])
        else
          c,
      if (cloud.isNotEmpty)
        InstrumentCategory(l.ltInstrumentCloudSounds, cloud),
    ];
    if (_favorites.isEmpty) return base;
    final favorites = [
      for (final inst in instrumentsForTrack(widget.trackId))
        if (_favorites.contains(inst.program)) inst,
      for (final inst in _catalogInstruments())
        if (_favorites.contains(inst.program)) inst,
    ];
    if (favorites.isEmpty) return base;
    return [InstrumentCategory(l.ltInstrumentFavorites, favorites), ...base];
  }

  // Runtime-catalog instruments matching this track's role.
  List<InstrumentDef> _catalogInstruments() {
    final role = instrumentFavoriteKeyForTrack(
      widget.trackId,
    ); // melody|bass|drums
    return [
      for (final e in SoundfontCatalog.instance.all)
        if (e.role == role) InstrumentDef(e.id, e.label, e.slot),
    ];
  }

  void _toggleFavorite(int program) {
    setState(() {
      if (_favorites.contains(program)) {
        _favorites.remove(program);
        if (_categoryIndex == 0 && _favorites.isEmpty) _categoryIndex = 0;
      } else {
        _favorites.add(program);
      }
    });
    LoopPrefs.instance.toggleInstrumentFavorite(_favoriteKey, program);
  }

  /// ui-030 D: the phone's window. The categories on the left, the chosen
  /// category's instruments on the right (three in a row; two on a narrow
  /// phone, one with large text).
  Widget _phone(L10n l, List<InstrumentCategory> categories, int categoryIndex) {
    final category = categories[categoryIndex];
    return PhoneSheet(
      key: const ValueKey('instrument-window'),
      title: l.ltInstrumentSheetTitle(widget.trackLabel),
      leftFlex: 1,
      rightFlex: 3,
      left: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < categories.length; i++)
            _CategoryRow(
              key: ValueKey('instrument-category-$i'),
              label: categories[i].label,
              selected: i == categoryIndex,
              onTap: () => setState(() => _categoryIndex = i),
            ),
        ],
      ),
      right: ValueListenableBuilder<Map<int, double>>(
        valueListenable: SoundfontCatalog.instance.downloadProgress,
        builder:
            (context, prog, _) => LayoutBuilder(
              builder: (context, constraints) {
                final columns =
                    MediaQuery.textScalerOf(context).scale(13) > 18
                        ? 1
                        : constraints.maxWidth < 480
                        ? 2
                        : 3;
                final width = (constraints.maxWidth - 6 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final inst in category.instruments)
                      SizedBox(
                        width: width,
                        child: _PickButton(
                          key: ValueKey('instrument-${inst.program}'),
                          label: inst.label,
                          favorite: _favorites.contains(inst.program),
                          selected: inst.program == _program,
                          onTap: () => _pick(inst.program),
                          onFavorite: () => _toggleFavorite(inst.program),
                          cloud: isDynamicSlot(inst.program),
                          progress: prog[inst.program],
                          downloaded: SoundfontCatalog.instance.isDownloaded(inst.program),
                        ),
                      ),
                  ],
                );
              },
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final categories = _categories(l);
    final categoryIndex =
        (_categoryIndex ?? _initialCategoryIndex(categories))
            .clamp(0, categories.length - 1)
            .toInt();
    final category = categories[categoryIndex];
    if (widget.phone) return _phone(l, categories, categoryIndex);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.ltInstrumentSheetTitle(widget.trackLabel),
          style: LTType.inter(size: 15, weight: FontWeight.w800, color: LT.t1),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height:
              48 +
              (MediaQuery.textScalerOf(context).scale(12) - 12).clamp(
                    0,
                    double.infinity,
                  ) *
                  2,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder:
                (context, i) => _CategoryChip(
                  label: categories[i].label,
                  selected: i == categoryIndex,
                  onTap: () => setState(() => _categoryIndex = i),
                ),
          ),
        ),
        const SizedBox(height: 12),
        // Non-scrolling grid: the modal's own SingleChildScrollView (lt_modal)
        // handles scrolling, so every item in the category renders — otherwise
        // a nested scroll clipped tall categories (16 items) in landscape.
        ValueListenableBuilder<Map<int, double>>(
          valueListenable: SoundfontCatalog.instance.downloadProgress,
          builder:
              (context, prog, _) => LayoutBuilder(
                builder: (context, constraints) {
                  final columns =
                      constraints.maxWidth < 360 ||
                              MediaQuery.textScalerOf(context).scale(13) > 18
                          ? 1
                          : 2;
                  final width =
                      (constraints.maxWidth - 6 * (columns - 1)) / columns;
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final inst in category.instruments)
                        SizedBox(
                          width: width,
                          child: _PickButton(
                            label: inst.label,
                            favorite: _favorites.contains(inst.program),
                            selected: inst.program == _program,
                            onTap: () => _pick(inst.program),
                            onFavorite: () => _toggleFavorite(inst.program),
                            cloud: isDynamicSlot(inst.program),
                            progress: prog[inst.program],
                            downloaded: SoundfontCatalog.instance.isDownloaded(
                              inst.program,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
        ),
      ],
    );
  }
}

/// ui-030 D: a category in the phone window's list.
class _CategoryRow extends StatelessWidget {
  const _CategoryRow({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? LT.lime : Colors.transparent,
          borderRadius: BorderRadius.circular(LTRadius.control),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(LTRadius.control),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: LTType.inter(size: 13, weight: FontWeight.w700, color: selected ? LT.bg : LT.t2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? LT.lime : LT.surface2;
    final fg = selected ? LT.bg : LT.t2;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: bg,
      backgroundColor: LT.surface2,
      labelStyle: LTType.inter(size: 12, weight: FontWeight.w800, color: fg),
    );
  }
}

class _PickButton extends StatelessWidget {
  const _PickButton({
    super.key,
    required this.label,
    required this.favorite,
    required this.selected,
    required this.onTap,
    required this.onFavorite,
    this.cloud = false,
    this.progress,
    this.downloaded = false,
  });
  final String label;
  final bool favorite;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onFavorite;
  // Runtime-catalog ("cloud") sound state for the leading status glyph.
  final bool cloud;
  // 0..1 while downloading (progress ring), null otherwise.
  final double? progress;
  final bool downloaded;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? LT.lime : LT.surface2;
    final fg = selected ? LT.bg : LT.t1;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            alignment: Alignment.center,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: selected ? LT.lime : LT.border),
            ),
            child: Row(
              children: [
                if (cloud) ...[
                  progress != null
                      ? SizedBox(
                        width: 14,
                        height: 14,
                        // determinate ring so a 200–400MB download reads as real
                        // progress, not a stuck spinner
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 2,
                          color: selected ? LT.bg : LT.t3,
                        ),
                      )
                      : Ms(
                        downloaded ? LtIcons.checkCircle : LtIcons.download,
                        size: 15,
                        color:
                            downloaded
                                ? (selected ? LT.bg : LT.lime)
                                : (selected ? LT.bg : LT.t3),
                      ),
                  const SizedBox(width: 5),
                ],
                Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: LTType.inter(
                      size: 13,
                      weight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onFavorite,
                  tooltip:
                      '${favorite ? L10n.of(context).ltInstrumentFavoriteRemove : L10n.of(context).ltInstrumentFavoriteAdd} · $label',
                  style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
                  icon: Ms(
                    favorite ? LtIcons.star : LtIcons.starBorder,
                    size: 17,
                    color: favorite ? LT.amber : (selected ? LT.bg : LT.t3),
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
