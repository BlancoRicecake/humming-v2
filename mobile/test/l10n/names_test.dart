// ui-027 F (docs/specs/ui/ui-027-phone-names.md, PWO-08): the names the
// phone used to have ("퀀타이즈", "펼치기", "코드 깔기", "세기", "피아노롤",
// "카운트인", "허밍 to MIDI", "chromatic") do not come back into the text
// files. A text that has such a word for another meaning is let through by
// its key, with the reason next to it.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The words that are not to be on a screen, each with the keys that may
/// have it.
const _korean = <String, Set<String>>{
  '퀀타이즈': {},
  '코드 깔기': {},
  '피아노롤': {},
  '허밍 to MIDI': {},
  // (the scale's id picks 로 / 으로 in that text: it is not shown)
  'chromatic': {'keyApply'},
  '세기': {},
  // "fold / unfold" (a list, a panel): not the arpeggio
  '펼치기': {'editTracksUnfold', 'shortcutInspector', 'inspectorExpand', 'velocityLaneUnfold'},
  // the old transport row: the app does not draw it (three hand-run tools
  // under test/ still build it, so its code and texts stay: ui-025)
  '카운트인': {'ltTransportCountIn'},
};
const _english = <String, Set<String>>{
  'Quantize': {},
  'Arpeggiate': {},
  'Hum to MIDI': {},
  'Piano roll': {},
  'Chord below': {},
};

/// "key: text" of every text of [arb] that has a word of [banned] and is
/// not one of that word's keys.
List<String> oldNames(Map<String, dynamic> arb, Map<String, Set<String>> banned) => [
  for (final e in arb.entries)
    if (!e.key.startsWith('@') && e.value is String)
      for (final b in banned.entries)
        if ((e.value as String).contains(b.key) && !b.value.contains(e.key)) '${e.key}: ${e.value} (${b.key})',
];

Map<String, dynamic> _read(String name) =>
    jsonDecode(File('lib/l10n/$name').readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('the check finds a word, and lets a key through', () {
    final arb = <String, dynamic>{
      '@@locale': 'ko',
      'a': '퀀타이즈 1/16',
      'editTracksUnfold': '트랙 목록 펼치기',
      'b': '펼치기 (아르페지오)',
      '@b': {'description': '펼치기'},
      'c': '박자 맞추기',
    };
    expect(oldNames(arb, _korean), ['a: 퀀타이즈 1/16 (퀀타이즈)', 'b: 펼치기 (아르페지오) (펼치기)']);
    expect(oldNames({'x': 'Quantize ends', 'y': 'Fix timing'}, _english), ['x: Quantize ends (Quantize)']);
  });

  test('9. no Korean text has an old name', () {
    expect(oldNames(_read('app_ko.arb'), _korean), isEmpty);
  });

  test('9. no English text has an old name', () {
    expect(oldNames(_read('app_en.arb'), _english), isEmpty);
  });

  test('the keys that are let through are still there (a key that is gone is taken off the list)', () {
    final ko = _read('app_ko.arb');
    for (final keys in _korean.values) {
      for (final key in keys) {
        expect(ko.containsKey(key), isTrue, reason: key);
      }
    }
  });
}
