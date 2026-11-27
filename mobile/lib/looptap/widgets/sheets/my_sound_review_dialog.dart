// ui-010 D ("내 소리"): after a take (or a file) — listen, change it, name
// it, put it on the pad. The same window opens again later on a sound of the
// library ("change it again").
//
// What is kept is exactly what "listen" plays: the recording through the
// values of this window (music/my_sound_edit.dart), played through the
// synth's kit like the pad will.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../audio/my_sound_kit.dart';
import '../../music/my_sound_edit.dart';
import '../../music/my_sound_file.dart';
import '../../music/pad_sounds.dart';
import '../../state/my_sound_library.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../surfaces/drum_surface.dart' show kMySoundColor;
import 'lt_modal.dart';
import 'my_sound_record_dialog.dart';

/// What the window was closed with.
class MySoundReview {
  const MySoundReview.kept(MySound this.sound) : again = false;
  const MySoundReview.again() : sound = null, again = true;

  /// The sound that was kept in the library.
  final MySound? sound;

  /// "Record again" / "another file" was pressed.
  final bool again;
}

/// Where the sound in the window comes from.
enum MySoundSource { take, file, library }

/// Record → review → keep: the new library sound, or null when the user
/// gave up. [onBeforeRecord] runs before the microphone opens (stop the
/// song).
Future<MySound?> recordMySound(BuildContext context, {VoidCallback? onBeforeRecord}) async {
  for (;;) {
    onBeforeRecord?.call();
    final take = await showMySoundRecorder(context);
    if (take == null || !context.mounted) return null;
    final review = await _show(context, _Review(source: take, from: MySoundSource.take));
    if (review == null || !context.mounted) return null;
    if (!review.again) return review.sound;
  }
}

/// A sound file → review → keep: the new library sound, or null. A file
/// that cannot be read is reported by [onUnreadable].
Future<MySound?> importMySound(BuildContext context, {VoidCallback? onUnreadable}) async {
  for (;;) {
    final path = await MySoundHost.pickAudio(L10n.of(context).mySoundFileType);
    if (path == null || !context.mounted) return null;
    final SoundFile file;
    try {
      file = await readSoundFile(path);
    } catch (e) {
      debugPrint('[mysound] file unreadable: $e');
      onUnreadable?.call();
      return null;
    }
    if (!context.mounted) return null;
    final review = await _show(
      context,
      _Review(source: file.pcm, from: MySoundSource.file, cutToFive: file.cut, name: file.name),
    );
    if (review == null || !context.mounted) return null;
    if (!review.again) return review.sound;
  }
}

/// "Change it again" on [sound]: the sound that took its place, or null.
/// [keepOldFile]: a song still plays the sound as it is.
Future<MySound?> changeMySound(
  BuildContext context,
  MySound sound, {
  required bool keepOldFile,
}) async {
  final library = MySoundLibrary.instance;
  // without its recording, the sound as it is becomes the recording
  final recording = library.readSource(sound.id);
  final source = recording ?? library.read(sound.id);
  if (source == null) return null;
  final review = await _show(
    context,
    _Review(
      source: source,
      from: MySoundSource.library,
      editing: sound,
      edit: recording == null ? const MySoundEdit() : MySoundEdit.fromJson(sound.edit),
      keepOldFile: keepOldFile,
    ),
  );
  return review?.sound;
}

Future<MySoundReview?> _show(BuildContext context, Widget child) =>
    showLtModal<MySoundReview>(context, width: 566, dismissible: false, child: child);

class _Review extends StatefulWidget {
  const _Review({
    required this.source,
    required this.from,
    this.editing,
    this.edit,
    this.cutToFive = false,
    this.keepOldFile = true,
    this.name,
  });
  final Int16List source;
  final MySoundSource from;
  final MySound? editing;
  final MySoundEdit? edit;
  final bool cutToFive, keepOldFile;
  final String? name;

  @override
  State<_Review> createState() => _ReviewState();
}

class _ReviewState extends State<_Review> {
  /// The cut lines around the sound, everything else untouched; null when
  /// the source holds nothing loud enough to be a sound.
  late final MySoundEdit? _auto = firstEditOf(widget.source);
  late MySoundEdit? _edit = widget.edit ?? _auto;
  late final List<double> _peaks = _peaksOf(widget.source, 140);
  final TextEditingController _name = TextEditingController();
  Int16List? _sound;
  bool _named = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _render();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_named) {
      _named = true;
      _name.text =
          widget.editing?.name ??
          (widget.name != null && widget.name!.trim().isNotEmpty
              ? widget.name!.trim()
              : MySoundLibrary.instance.nextName(L10n.of(context).mySoundDefaultName));
    }
  }

  @override
  void dispose() {
    MySoundKit.instance.setPreview(null);
    _name.dispose();
    super.dispose();
  }

  /// The sound of the values as they are now, into the kit for "listen".
  void _render() {
    final edit = _edit;
    _sound = edit == null ? null : renderMySound(widget.source, edit);
    MySoundKit.instance.setPreview(_sound);
  }

  void _change(MySoundEdit next, {bool render = true}) {
    setState(() {
      _edit = next;
      if (render) _render();
    });
  }

  static List<double> _peaksOf(Int16List pcm, int buckets) {
    final out = List<double>.filled(buckets, 0);
    if (pcm.isEmpty) return out;
    for (var b = 0; b < buckets; b++) {
      final from = pcm.length * b ~/ buckets, to = math.max(from + 1, pcm.length * (b + 1) ~/ buckets);
      var peak = 0;
      for (var i = from; i < to && i < pcm.length; i++) {
        final a = pcm[i].abs();
        if (a > peak) peak = a;
      }
      out[b] = peak / 32768;
    }
    return out;
  }

  void _keep() {
    final sound = _sound, edit = _edit;
    if (sound == null || edit == null || sound.isEmpty) return;
    final l = L10n.of(context);
    final library = MySoundLibrary.instance;
    try {
      final editing = widget.editing;
      final MySound kept;
      if (editing != null) {
        kept = library.replace(
          editing.id,
          pcm: sound,
          edit: edit.toJson(),
          keepOldFile: widget.keepOldFile,
        );
      } else {
        final name = _name.text.trim();
        kept = library.add(
          name: name.isEmpty ? library.nextName(l.mySoundDefaultName) : name,
          pcm: sound,
          source: widget.source,
          edit: edit.toJson(),
        );
      }
      Navigator.of(context).pop(MySoundReview.kept(kept));
    } on MySoundException catch (e) {
      setState(
        () =>
            _error =
                e.problem == MySoundProblem.full
                    ? l.mySoundFull(kMySoundLibraryMax)
                    : l.mySoundSaveFailed,
      );
    }
  }

  // ── the cut lines ─────────────────────────────────────────────────
  /// The smallest distance of the lines, as a fraction of the source.
  double get _minGap =>
      math.min(1.0, kMySoundRate * kMySoundMinMs / 1000 / math.max(1, widget.source.length));

  void _dragLine(bool start, double deltaFraction) {
    final edit = _edit;
    if (edit == null) return;
    if (start) {
      final next = (edit.start + deltaFraction).clamp(0.0, math.max(0.0, edit.end - _minGap));
      _change(edit.copyWith(start: next.toDouble()), render: false);
    } else {
      final next = (edit.end + deltaFraction).clamp(math.min(1.0, edit.start + _minGap), 1.0);
      _change(edit.copyWith(end: next.toDouble()), render: false);
    }
  }

  Widget _wave() {
    final edit = _edit;
    return SizedBox(
      height: 90,
      child: LayoutBuilder(
        builder: (context, c) {
          const inset = 12.0;
          final width = c.maxWidth - inset * 2;
          Widget handle(String key, bool start, double at) => Positioned(
            left: inset + width * at - 14,
            top: 0,
            bottom: 0,
            width: 28,
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeLeftRight,
              child: GestureDetector(
                key: ValueKey(key),
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (d) => _dragLine(start, d.delta.dx / width),
                onHorizontalDragEnd: (_) => setState(_render),
              ),
            ),
          );
          return Stack(
            children: [
              Positioned.fill(
                child: Container(
                  key: const ValueKey('my-sound-review-wave'),
                  decoration: BoxDecoration(
                    color: LT.bg,
                    borderRadius: BorderRadius.circular(LTRadius.card),
                    border: Border.all(color: LT.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: CustomPaint(
                    painter: _WavePainter(_peaks, edit?.start, edit?.end, kMySoundColor),
                    size: Size.infinite,
                  ),
                ),
              ),
              if (edit != null) ...[
                handle('my-sound-cut-start', true, edit.start),
                handle('my-sound-cut-end', false, edit.end),
              ],
            ],
          );
        },
      ),
    );
  }

  // ── "change the sound" ────────────────────────────────────────────
  static double _speedAt(double i) => i <= 10 ? .5 + i * .05 : 1 + (i - 10) * .1;
  static double _speedIndex(double speed) =>
      speed <= 1 ? ((speed - .5) / .05).roundToDouble() : (10 + (speed - 1) / .1).roundToDouble();

  static String _signed(double v) {
    final n = v.round();
    return n > 0 ? '+$n' : (n < 0 ? '−${-n}' : '0');
  }

  static String _speedText(double speed) {
    final twoDecimals = ((speed * 100).round() % 10) != 0;
    return '×${speed.toStringAsFixed(twoDecimals ? 2 : 1)}';
  }

  Widget _slider(
    String key,
    String label,
    String value, {
    required double at,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) => SizedBox(
    height: 30,
    child: Row(
    children: [
      SizedBox(
        width: 48,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(label, style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t1)),
        ),
      ),
      Expanded(
        child: SliderTheme(
          data: SliderThemeData(
            trackHeight: 3,
            activeTrackColor: kMySoundColor,
            inactiveTrackColor: LT.borderStrong,
            thumbColor: kMySoundColor,
            overlayShape: SliderComponentShape.noOverlay,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            tickMarkShape: SliderTickMarkShape.noTickMark,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Slider(
              key: ValueKey(key),
              value: at.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
              onChangeEnd: (_) => setState(_render),
            ),
          ),
        ),
      ),
      SizedBox(
        width: 58,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            value,
            key: ValueKey('$key-value'),
            style: LTType.mono(size: 11, color: LT.t2),
          ),
        ),
      ),
    ],
    ),
  );

  Widget _toggle(String key, IconData icon, String label, bool on, VoidCallback onTap) =>
      OutlinedButton.icon(
        key: ValueKey(key),
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: LT.t1,
          backgroundColor: on ? kMySoundColor.withValues(alpha: .18) : Colors.transparent,
          minimumSize: const Size(0, 34),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          side: BorderSide(color: on ? kMySoundColor : LT.borderStrong),
        ),
        icon: Ms(icon, size: 16, color: on ? kMySoundColor : LT.t2),
        label: Text(label),
      );

  Widget _changeBox(L10n l, MySoundEdit edit) {
    final first = _auto ?? const MySoundEdit();
    return Container(
      key: const ValueKey('my-sound-change'),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      decoration: BoxDecoration(
        color: LT.surface2.withValues(alpha: .5),
        borderRadius: BorderRadius.circular(LTRadius.card),
        border: Border.all(color: LT.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.mySoundChange,
                  style: LTType.inter(size: 13, weight: FontWeight.w800, color: LT.t1),
                ),
              ),
              TextButton(
                key: const ValueKey('my-sound-reset'),
                onPressed: edit == first ? null : () => _change(first),
                style: TextButton.styleFrom(
                  foregroundColor: LT.lime,
                  minimumSize: const Size(0, 28),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: LTType.inter(size: 12, weight: FontWeight.w700),
                ),
                child: Text(l.mySoundReset),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: _slider(
                  'my-sound-pitch',
                  l.mySoundPitch,
                  _signed(edit.pitch),
                  at: edit.pitch,
                  min: -12,
                  max: 12,
                  divisions: 24,
                  onChanged: (v) => _change(edit.copyWith(pitch: v.roundToDouble()), render: false),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _slider(
                  'my-sound-speed',
                  l.mySoundSpeed,
                  _speedText(edit.speed),
                  at: _speedIndex(edit.speed),
                  min: 0,
                  max: 20,
                  divisions: 20,
                  onChanged:
                      (v) => _change(
                        edit.copyWith(
                          speed: double.parse(_speedAt(v.roundToDouble()).toStringAsFixed(2)),
                        ),
                        render: false,
                      ),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: _slider(
                  'my-sound-tone',
                  l.mySoundTone,
                  edit.tone < -.05
                      ? l.mySoundToneMuffled
                      : (edit.tone > .05 ? l.mySoundToneClear : l.mySoundToneNormal),
                  at: edit.tone,
                  min: -1,
                  max: 1,
                  divisions: 20,
                  onChanged:
                      (v) => _change(
                        edit.copyWith(tone: (v * 10).roundToDouble() / 10),
                        render: false,
                      ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _slider(
                  'my-sound-level',
                  l.mySoundLevel,
                  '${_signed(edit.gainDb)}dB',
                  at: edit.gainDb,
                  min: -12,
                  max: 12,
                  divisions: 24,
                  onChanged: (v) => _change(edit.copyWith(gainDb: v.roundToDouble()), render: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _toggle(
                'my-sound-reverse',
                LtIcons.swapHoriz,
                l.mySoundReverse,
                edit.reverse,
                () => _change(edit.copyWith(reverse: !edit.reverse)),
              ),
              _toggle(
                'my-sound-fade-out',
                LtIcons.trendingDown,
                l.mySoundFadeOut,
                edit.fadeOut,
                () => _change(edit.copyWith(fadeOut: !edit.fadeOut)),
              ),
              _toggle(
                'my-sound-reverb',
                LtIcons.graphicEq,
                l.mySoundReverb,
                edit.reverb,
                () => _change(edit.copyWith(reverb: !edit.reverb)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final sound = _sound, edit = _edit;
    final editing = widget.editing != null;
    final seconds = sound == null ? '' : (sound.length / kMySoundRate).toStringAsFixed(1);
    final untouched = edit != null && edit == _auto;
    return Column(
      key: const ValueKey('my-sound-review'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          editing ? l.mySoundAgainTitle : l.mySoundReviewTitle,
          key: const ValueKey('my-sound-review-title'),
          style: LTType.inter(size: 17, weight: FontWeight.w800, color: LT.t1),
        ),
        const SizedBox(height: 12),
        _wave(),
        const SizedBox(height: 10),
        if (sound == null || edit == null)
          Text(
            l.mySoundTooQuiet,
            key: const ValueKey('my-sound-too-quiet'),
            style: LTType.inter(size: 13, color: LT.t1, height: 1.4),
          )
        else ...[
          Row(
            children: [
              OutlinedButton.icon(
                key: const ValueKey('my-sound-review-play'),
                onPressed: () => MySoundKit.instance.playPreview(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: LT.t1,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  side: const BorderSide(color: LT.borderStrong),
                ),
                icon: const Ms(LtIcons.playArrow, size: 16, color: LT.t1),
                label: Text(l.mySoundPlay),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: Text(
                  widget.cutToFive && untouched
                      ? l.mySoundFileCut
                      : (untouched && !editing ? l.mySoundTrimmed(seconds) : l.mySoundLength(seconds)),
                  key: const ValueKey('my-sound-review-note'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 12, color: LT.t2),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 2,
                child: Text(
                  l.mySoundDragHint,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: LTType.inter(size: 12, color: LT.t3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _changeBox(l, edit),
          if (!editing) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  width: 46,
                  child: Text(
                    l.mySoundName,
                    style: LTType.inter(size: 12, weight: FontWeight.w700, color: LT.t2),
                  ),
                ),
                Expanded(
                  child: TextField(
                    key: const ValueKey('my-sound-review-name'),
                    controller: _name,
                    maxLength: 24,
                    onSubmitted: (_) => _keep(),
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
                ),
              ],
            ),
          ],
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            key: const ValueKey('my-sound-review-error'),
            style: LTType.inter(size: 12, color: LT.danger),
          ),
        ],
        const SizedBox(height: 14),
        // longer words (other languages, a larger text size) wrap to a
        // second line instead of running out of the window
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            TextButton(
              key: const ValueKey('my-sound-review-cancel'),
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(foregroundColor: LT.t2, minimumSize: const Size(64, 40)),
              child: Text(l.cancel),
            ),
            if (!editing)
              OutlinedButton(
                key: const ValueKey('my-sound-review-again'),
                onPressed: () => Navigator.of(context).pop(const MySoundReview.again()),
                style: OutlinedButton.styleFrom(
                  foregroundColor: LT.t1,
                  minimumSize: const Size(64, 40),
                  side: const BorderSide(color: LT.borderStrong),
                ),
                child: Text(widget.from == MySoundSource.file ? l.mySoundOtherFile : l.mySoundAgain),
              ),
            if (sound != null)
              FilledButton(
                key: const ValueKey('my-sound-review-keep'),
                onPressed: _keep,
                style: FilledButton.styleFrom(
                  backgroundColor: LT.lime,
                  foregroundColor: LT.bg,
                  minimumSize: const Size(64, 40),
                ),
                child: Text(editing ? l.mySoundReplace : l.mySoundKeep),
              ),
          ],
        ),
      ],
    );
  }
}

/// The recording as bars; the part between [from] and [to] (0…1) is what is
/// kept: bright, on a tinted band, between two lines.
class _WavePainter extends CustomPainter {
  _WavePainter(this.peaks, this.from, this.to, this.color);
  final List<double> peaks;
  final double? from, to;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 12.0;
    final width = size.width - inset * 2;
    final mid = size.height / 2;
    final a = from, b = to;
    if (a != null && b != null) {
      final left = inset + width * a, right = inset + width * b;
      canvas.drawRect(
        Rect.fromLTRB(left, 0, right, size.height),
        Paint()..color = color.withValues(alpha: .12),
      );
      final line =
          Paint()
            ..color = color
            ..strokeWidth = 2;
      canvas.drawLine(Offset(left, 0), Offset(left, size.height), line);
      canvas.drawLine(Offset(right, 0), Offset(right, size.height), line);
    }
    final step = width / peaks.length;
    for (var i = 0; i < peaks.length; i++) {
      final at = (i + .5) / peaks.length;
      final inside = a != null && b != null && at >= a && at <= b;
      final paint =
          Paint()
            ..color = inside ? color : LT.t3.withValues(alpha: .5)
            ..strokeCap = StrokeCap.round
            ..strokeWidth = (step * .55).clamp(1.5, 3.0);
      final h = math.max(1.0, (size.height - 24) * peaks[i] / 2);
      final x = inset + step * (i + .5);
      canvas.drawLine(Offset(x, mid - h), Offset(x, mid + h), paint);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.from != from || old.to != to || old.peaks != peaks;
}
