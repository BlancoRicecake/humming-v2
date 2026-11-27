// ui-010 D ("내 소리"): after a take — listen, name it, put it on the pad.
// The quiet before and after the sound is cut off here; what is kept is
// exactly what "listen" plays (through the synth's kit, like the pad will).
//
// D-2 adds the two cut lines and the "change the sound" controls to this
// window.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../audio/my_sound_kit.dart';
import '../../music/pad_sounds.dart';
import '../../state/my_sound_library.dart';
import '../../theme/atoms.dart';
import '../../theme/tokens.dart';
import '../surfaces/drum_surface.dart' show kMySoundColor;
import 'lt_modal.dart';
import 'my_sound_record_dialog.dart';

/// What the review window was closed with.
class MySoundReview {
  const MySoundReview.kept(MySound this.sound) : again = false;
  const MySoundReview.again() : sound = null, again = true;

  /// The sound that was kept in the library.
  final MySound? sound;

  /// "Record again" was pressed.
  final bool again;
}

/// Record → review → keep: the new library sound, or null when the user
/// gave up. [onBeforeRecord] runs before the microphone opens (stop the
/// song).
Future<MySound?> recordMySound(BuildContext context, {VoidCallback? onBeforeRecord}) async {
  for (;;) {
    onBeforeRecord?.call();
    final take = await showMySoundRecorder(context);
    if (take == null || !context.mounted) return null;
    final review = await showLtModal<MySoundReview>(
      context,
      width: 566,
      dismissible: false,
      child: _Review(take: take),
    );
    if (review == null || !context.mounted) return null;
    if (!review.again) return review.sound;
  }
}

class _Review extends StatefulWidget {
  const _Review({required this.take});
  final Int16List take;

  @override
  State<_Review> createState() => _ReviewState();
}

class _ReviewState extends State<_Review> {
  late final ({int start, int end})? _bounds = soundBounds(widget.take);
  late final Int16List? _sound =
      _bounds == null ? null : cutSound(widget.take, _bounds.start, _bounds.end);
  late final List<double> _peaks = _peaksOf(widget.take, 140);
  final TextEditingController _name = TextEditingController();
  bool _named = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    MySoundKit.instance.setPreview(_sound);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_named) {
      _named = true;
      _name.text = MySoundLibrary.instance.nextName(L10n.of(context).mySoundDefaultName);
    }
  }

  @override
  void dispose() {
    MySoundKit.instance.setPreview(null);
    _name.dispose();
    super.dispose();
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
    final sound = _sound;
    if (sound == null) return;
    final l = L10n.of(context);
    final name = _name.text.trim();
    try {
      final kept = MySoundLibrary.instance.add(
        name: name.isEmpty ? MySoundLibrary.instance.nextName(l.mySoundDefaultName) : name,
        pcm: sound,
        source: widget.take,
      );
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

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final sound = _sound, bounds = _bounds;
    final seconds = sound == null ? '' : (sound.length / kMySoundRate).toStringAsFixed(1);
    return Column(
      key: const ValueKey('my-sound-review'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.mySoundReviewTitle,
          style: LTType.inter(size: 17, weight: FontWeight.w800, color: LT.t1),
        ),
        const SizedBox(height: 14),
        Container(
          key: const ValueKey('my-sound-review-wave'),
          height: 90,
          decoration: BoxDecoration(
            color: LT.bg,
            borderRadius: BorderRadius.circular(LTRadius.card),
            border: Border.all(color: LT.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: CustomPaint(
            painter: _WavePainter(
              _peaks,
              bounds == null ? null : bounds.start / widget.take.length,
              bounds == null ? null : bounds.end / widget.take.length,
              kMySoundColor,
            ),
            size: Size.infinite,
          ),
        ),
        const SizedBox(height: 10),
        if (sound == null)
          Text(
            l.mySoundTooQuiet,
            key: const ValueKey('my-sound-too-quiet'),
            style: LTType.inter(size: 13, color: LT.t1, height: 1.4),
          )
        else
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
                child: Text(
                  l.mySoundTrimmed(seconds),
                  key: const ValueKey('my-sound-review-note'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: LTType.inter(size: 12, color: LT.t2),
                ),
              ),
            ],
          ),
        if (sound != null) ...[
          const SizedBox(height: 16),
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
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            key: const ValueKey('my-sound-review-error'),
            style: LTType.inter(size: 12, color: LT.danger),
          ),
        ],
        const SizedBox(height: 16),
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
            OutlinedButton(
              key: const ValueKey('my-sound-review-again'),
              onPressed: () => Navigator.of(context).pop(const MySoundReview.again()),
              style: OutlinedButton.styleFrom(
                foregroundColor: LT.t1,
                minimumSize: const Size(64, 40),
                side: const BorderSide(color: LT.borderStrong),
              ),
              child: Text(l.mySoundAgain),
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
                child: Text(l.mySoundKeep),
              ),
          ],
        ),
      ],
    );
  }
}

/// The take as bars; the part between [from] and [to] (0…1) is the sound
/// that is kept: bright, on a tinted band, between two lines.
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
