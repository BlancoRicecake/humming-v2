// Real glyphs for the review pictures (phone_screens_test.dart) and the
// phone sweep (phone_sweep_test.dart): the test font draws every letter as
// a wide box, so a picture taken with it says nothing about the words.
import 'dart:io';

import 'package:flutter/services.dart';

/// Real glyphs for the review screenshots only (Malgun Gothic covers Korean
/// and Latin; the icon fonts from the SDK and pub caches).
Future<void> loadScreenshotFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    var any = false;
    for (final p in paths) {
      final f = File(p);
      if (f.existsSync()) {
        final bytes = await f.readAsBytes();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
        any = true;
      }
    }
    if (any) await loader.load();
  }

  const malgun = ['C:/Windows/Fonts/malgun.ttf', 'C:/Windows/Fonts/malgunbd.ttf'];
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? 'C:/src/flutter';
  for (final family in [
    'Roboto',
    'Inter',
    'JetBrainsMono',
    'FlutterTest',
    'Ahem',
    'monospace',
    'sans-serif',
    for (final family in ['Inter', 'JetBrainsMono'])
      for (final w in [
        'regular',
        'italic',
        for (final x in [100, 200, 300, 400, 500, 600, 700, 800, 900]) ...['$x', '${x}italic'],
      ])
        '${family}_$w',
  ]) {
    await load(family, malgun);
  }
  final pub = '${Platform.environment['LOCALAPPDATA']}/Pub/Cache/hosted/pub.dev';
  final symbols =
      Directory(pub).existsSync()
          ? [
            for (final d in Directory(pub).listSync())
              if (d.path.contains('material_symbols_icons-'))
                '${d.path}/lib/fonts/MaterialSymbolsOutlined.ttf',
          ]
          : <String>[];
  await load('packages/material_symbols_icons/MaterialSymbolsOutlined', symbols);
  await load('MaterialSymbolsOutlined', symbols);
  await load('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}
