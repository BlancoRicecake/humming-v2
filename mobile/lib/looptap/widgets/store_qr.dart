// biz-001 E: a QR code of one of the phone app's store pages, on the PC
// program's subscription window ("subscribe in the phone app"). The codes are
// made ahead (tools/qr/make_store_qr.py → store_qr_data.dart) and drawn here:
// no network, no picture file, sharp at any size.
import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// The quiet (white) margin around a QR code, in modules: the standard asks
/// for four.
const kQrQuietZone = 4;

/// Draws [rows] (one string a row, '1' = dark) black on white with its quiet
/// margin, [modulePx] logical pixels a module.
class StoreQr extends StatelessWidget {
  const StoreQr({super.key, required this.rows, this.modulePx = 3});
  final List<String> rows;
  final double modulePx;

  /// The side of the drawn square.
  double get side => (rows.length + kQrQuietZone * 2) * modulePx;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: side,
    child: CustomPaint(painter: _QrPainter(rows)),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.rows);
  final List<String> rows;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final cell = size.width / (rows.length + kQrQuietZone * 2);
    final dark =
        Paint()
          ..color = Colors.black
          ..isAntiAlias = false;
    for (var y = 0; y < rows.length; y++) {
      final row = rows[y];
      // one rectangle a run of dark modules: no hairlines between them
      var x = 0;
      while (x < row.length) {
        if (row.codeUnitAt(x) != 0x31) {
          x++;
          continue;
        }
        var end = x;
        while (end < row.length && row.codeUnitAt(end) == 0x31) {
          end++;
        }
        canvas.drawRect(
          Rect.fromLTRB(
            (x + kQrQuietZone) * cell,
            (y + kQrQuietZone) * cell,
            (end + kQrQuietZone) * cell,
            (y + kQrQuietZone + 1) * cell,
          ),
          dark,
        );
        x = end;
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => !identical(old.rows, rows);
}

/// A code with the name of its store under it. A click opens the same page
/// in the browser ([onOpen]).
class StoreQrTile extends StatelessWidget {
  const StoreQrTile({
    super.key,
    required this.rows,
    required this.label,
    required this.semanticLabel,
    required this.tooltip,
    required this.onOpen,
  });
  final List<String> rows;
  final String label, semanticLabel, tooltip;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      label: semanticLabel,
      image: true,
      button: true,
      excludeSemantics: true,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(LTRadius.chip),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(LTRadius.chip),
              child: StoreQr(rows: rows),
            ),
            const SizedBox(height: 6),
            Text(label, style: LTType.inter(size: 11.5, weight: FontWeight.w700, color: LT.t1)),
          ],
        ),
      ),
    ),
  );
}
