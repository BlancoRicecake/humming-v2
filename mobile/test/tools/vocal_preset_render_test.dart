// A listening tool, not a check: renders every vocal preset over one recording
// so the results can be heard side by side (and prints each file's level).
// Skipped unless both are set:
//   VOCAL_RENDER_IN   a mono WAV (a vocal take)
//   VOCAL_RENDER_OUT  the folder to write into
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/music/vocal_fx_catalog.dart';
import 'package:humming/looptap/music/vocal_fx_local.dart';
import 'package:humming/looptap/music/wav_codec.dart';

String level(Uint8List wav) {
  final y = parseWav(wav)!.samples;
  var peak = 0.0, sum = 0.0, active = 0;
  for (final v in y) {
    peak = math.max(peak, v.abs());
    if (v.abs() > .003) {
      sum += v * v;
      active++;
    }
  }
  String db(double v) => v <= 0 ? '-inf' : (20 * math.log(v) / math.ln10).toStringAsFixed(1);
  return 'peak ${db(peak)} dB, loudness ${db(active == 0 ? 0 : math.sqrt(sum / active))} dB';
}

void main() {
  final input = Platform.environment['VOCAL_RENDER_IN'];
  final out = Platform.environment['VOCAL_RENDER_OUT'];
  test('render every vocal preset over one take', () {
    final source = File(input!).readAsBytesSync();
    Directory(out!).createSync(recursive: true);
    File('$out/00-original.wav').writeAsBytesSync(source);
    final lines = <String>['00-original: ${level(source)}'];
    var n = 1;
    for (final preset in vocalEffectPresets) {
      var bytes = source;
      for (final fx in preset.nodes()) {
        bytes = renderLocalVocalFx({'audio': bytes, 'type': fx.type, 'params': Map<String, dynamic>.from(fx.params)});
      }
      final name = '${n.toString().padLeft(2, '0')}-${preset.id}';
      File('$out/$name.wav').writeAsBytesSync(bytes);
      lines.add('$name: ${level(bytes)}  [${preset.nodes().map((f) => f.type).join(' > ')}]');
      n++;
    }
    File('$out/levels.txt').writeAsStringSync('${lines.join('\n')}\n');
    // ignore: avoid_print
    print(lines.join('\n'));
  }, skip: input == null || out == null ? 'set VOCAL_RENDER_IN and VOCAL_RENDER_OUT' : false);
}
