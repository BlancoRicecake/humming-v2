// biz-001 E: the QR codes of the phone app's store pages, drawn on the PC
// subscription window. The codes themselves are made and checked by
// tools/qr/make_store_qr.py (a published example, a separate reader); here:
// the generated data is whole and has the shape of a QR code, and the widget
// draws it with its quiet margin, dark on white.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/widgets/store_qr.dart';
import 'package:humming/looptap/widgets/store_qr_data.dart';

void main() {
  test('the addresses are the two store pages of the HumTrack app', () {
    expect(kAppStoreUrl, 'https://apps.apple.com/app/id6775845423');
    expect(kPlayStoreUrl, 'https://play.google.com/store/apps/details?id=com.humtrack.app');
  });

  for (final (name, rows) in [('App Store', kAppStoreQr), ('Play Store', kPlayStoreQr)]) {
    test('$name: a square of 0 and 1 with the three corner squares and the timing lines', () {
      final n = rows.length;
      expect((n - 17) % 4, 0, reason: 'a QR size');
      for (final row in rows) {
        expect(row.length, n);
        expect(RegExp(r'^[01]+$').hasMatch(row), isTrue);
      }
      bool dark(int x, int y) => rows[y][x] == '1';
      for (final (cx, cy) in [(3, 3), (n - 4, 3), (3, n - 4)]) {
        for (var dy = -3; dy <= 3; dy++) {
          for (var dx = -3; dx <= 3; dx++) {
            final ring = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
            expect(dark(cx + dx, cy + dy), ring != 2, reason: 'corner square at $cx,$cy');
          }
        }
      }
      for (var i = 8; i < n - 8; i++) {
        expect(dark(i, 6), i.isEven);
        expect(dark(6, i), i.isEven);
      }
      expect(dark(8, n - 8), isTrue, reason: 'the module that is always dark');
    });
  }

  test('the two codes differ and are the same size', () {
    expect(kAppStoreQr.length, kPlayStoreQr.length);
    expect(kAppStoreQr.join(), isNot(kPlayStoreQr.join()));
  });

  testWidgets('drawn black on white, three pixels a module, four modules of margin', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(key: key, child: const StoreQr(rows: kAppStoreQr)),
        ),
      ),
    );
    final n = kAppStoreQr.length;
    expect(tester.getSize(find.byType(StoreQr)), Size.square((n + 8) * 3.0));
    late ui.Image image;
    await tester.runAsync(() async {
      image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
    });
    final data = (await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    int red(int x, int y) => data.getUint8((y * image.width + x) * 4);
    // the middle pixel of every module is its colour
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        expect(red((x + 4) * 3 + 1, (y + 4) * 3 + 1), kAppStoreQr[y][x] == '1' ? 0 : 255, reason: 'module $x,$y');
      }
    }
    // the margin is white all round
    for (var i = 0; i < image.width; i++) {
      for (final edge in [0, 11, image.width - 1, image.width - 12]) {
        expect(red(i, edge), 255);
        expect(red(edge, i), 255);
      }
    }
  });
}
