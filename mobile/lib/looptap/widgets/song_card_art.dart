// ui-031 (WO-12): the picture of a song's card. The song's melody as a
// glowing line with a soft fill under it; or, when the song has no melody
// and no bass, its beats as small bars, a take's waveform, or (an empty
// song) a dashed line with "no notes yet". What is drawn is worked out in
// music/song_card_art.dart; this only draws it.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../music/song_card_art.dart';
import '../theme/tokens.dart';
import 'surfaces/drum_surface.dart' show drumSpecsFor;

class SongCardArtView extends StatelessWidget {
  const SongCardArtView({super.key, required this.art, required this.emptyLabel, this.topInset = 32});

  final SongCardArt art;

  /// Said under the dashed line of a song with nothing in it.
  final String emptyLabel;

  /// The chips' room at the top (the picture starts 8 px under it).
  final double topInset;

  @override
  Widget build(BuildContext context) {
    final color = art.color;
    return Stack(
      children: [
        // the track's colour, faint at the top, gone at the bottom
        if (color != null)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [color.withValues(alpha: .08), color.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: CustomPaint(
            key: ValueKey('song-art-${art.kind.name}'),
            painter: _ArtPainter(art, topInset),
          ),
        ),
        if (art.kind == SongCardArtKind.none)
          Positioned(
            left: 8,
            right: 8,
            bottom: 6,
            child: Text(
              emptyLabel,
              key: const ValueKey('song-art-empty'),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LTType.inter(size: 11, color: LT.t3),
            ),
          ),
      ],
    );
  }
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.topInset);
  final SongCardArt art;
  final double topInset;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    // 8 px clear above (under the chips) and below
    final top = math.min(topInset + 8, size.height - 12);
    final area = Rect.fromLTRB(0, top, size.width, math.max(top + 4, size.height - 8));
    switch (art.kind) {
      case SongCardArtKind.line:
        _line(canvas, size, area);
      case SongCardArtKind.beats:
        _beats(canvas, area);
      case SongCardArtKind.wave:
        _wave(canvas, area);
      case SongCardArtKind.none:
        _none(canvas, size, area);
    }
  }

  void _line(Canvas canvas, Size size, Rect area) {
    final color = art.color ?? LT.lime;
    final corners = art.line(size.width);
    if (corners.isEmpty) return;
    Offset at(Offset p) => Offset(p.dx * size.width, area.bottom - p.dy * area.height);
    final path = Path()..moveTo(at(corners.first).dx, at(corners.first).dy);
    for (final p in corners.skip(1)) {
      final o = at(p);
      path.lineTo(o.dx, o.dy);
    }
    // the fill under the line, fading out
    final fill =
        Path.from(path)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .32), color.withValues(alpha: 0)],
        ).createShader(Rect.fromLTRB(0, area.top, size.width, size.height)),
    );
    final stroke =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round;
    // a soft glow of the same colour, then the line
    canvas.drawPath(
      path,
      stroke
        ..color = color.withValues(alpha: .55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(
      path,
      stroke
        ..color = color
        ..maskFilter = null,
    );
  }

  void _beats(Canvas canvas, Rect area) {
    final rows = art.rows;
    if (rows.isEmpty) return;
    const pad = 14.0;
    final rowHeight = math.min(22.0, area.height / rows.length);
    final block = rowHeight * rows.length;
    final top = area.top + (area.height - block) / 2;
    final span = math.max(1.0, area.width - pad * 2);
    final width = (span / 48).clamp(4.0, 8.0);
    for (final (i, row) in rows.indexed) {
      final paint = Paint()..color = drumSpecsFor([row.kind]).single.color;
      final y = top + rowHeight * i + rowHeight * .2;
      var last = double.negativeInfinity;
      for (final at in row.at) {
        final x = pad + at * (span - width);
        // (hits closer than a bar's width are one bar)
        if (x - last < width + 1) continue;
        last = x;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, y, width, rowHeight * .6), const Radius.circular(2)),
          paint,
        );
      }
    }
  }

  void _wave(Canvas canvas, Rect area) {
    final peaks = art.peaks;
    if (peaks.isEmpty) return;
    const pad = 14.0;
    final span = math.max(1.0, area.width - pad * 2);
    final count = math.max(1, math.min(peaks.length, (span / 5).floor()));
    final slot = span / count;
    final paint = Paint()..color = art.color ?? LT.pink;
    for (var i = 0; i < count; i++) {
      final v = peaks[i * peaks.length ~/ count].clamp(0.0, 1.0);
      final h = math.max(2.0, v * area.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(pad + slot * i + slot * .2, area.center.dy - h / 2, slot * .6, h),
          const Radius.circular(1.5),
        ),
        paint,
      );
    }
  }

  void _none(Canvas canvas, Size size, Rect area) {
    // a dashed line half way between the chips and the words under it
    final y = (area.top + size.height - 26) / 2;
    final paint =
        Paint()
          ..color = LT.borderStrong
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round;
    for (var x = 14.0; x < size.width - 14; x += 10) {
      canvas.drawLine(Offset(x, y), Offset(math.min(x + 5, size.width - 14), y), paint);
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => !identical(old.art, art) || old.topInset != topInset;
}
