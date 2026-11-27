// ui-014 (docs/specs/ui/ui-014-l10n-and-shortcuts.md): the stand-in
// translation used to see whether a longer language would fit
// (test/support/long_l10n.dart, made by artifacts/ui-014/make_long_l10n.py)
// covers every text of the ARB file and really is about 1.5 times as long.
// The screens themselves are walked with it, with the real fonts, by
// test/ui014_long_text_verify_app.dart.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';

import '../support/long_l10n.dart';

void main() {
  test('the stand-in covers every text of the ARB file (regenerate it after an ARB change)', () {
    final arb = jsonDecode(File('lib/l10n/app_ko.arb').readAsStringSync()) as Map<String, dynamic>;
    final keys = arb.keys.where((k) => !k.startsWith('@')).length;
    expect(kLongL10nTexts, keys, reason: 'run: python artifacts/ui-014/make_long_l10n.py');
  });

  test('every text is about 1.5 times as long; values keep their place', () {
    final ko = lookupL10n(const Locale('ko'));
    final long = LongL10n();
    expect(long.delete, '${ko.delete} ${ko.delete.substring(0, (ko.delete.length / 2).ceil())}');
    for (final (a, b) in [
      (ko.exportGo, long.exportGo),
      (ko.gridSelectedCount(3), long.gridSelectedCount(3)),
      (ko.proOfflineLeft(5), long.proOfflineLeft(5)),
    ]) {
      expect(b.startsWith(a), isTrue);
      expect(b.runes.length / a.runes.length, inInclusiveRange(1.4, 1.8), reason: a);
    }
    expect(long.gridSelectedCount(3), startsWith('3'));
    expect(longText('m'), 'm', reason: 'a one-letter symbol stays');
    expect(longText('가나\n다라마바'), '가나 가\n다라마바 다라');
  });

  test('both languages have every key, and no text is empty', () {
    final ko = jsonDecode(File('lib/l10n/app_ko.arb').readAsStringSync()) as Map<String, dynamic>;
    final en = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map<String, dynamic>;
    final koKeys = ko.keys.where((k) => !k.startsWith('@')).toSet();
    final enKeys = en.keys.where((k) => !k.startsWith('@')).toSet();
    expect(koKeys.difference(enKeys), isEmpty, reason: 'missing in English');
    expect(enKeys.difference(koKeys), isEmpty, reason: 'missing in Korean');
    for (final k in koKeys) {
      expect('${ko[k]}'.trim(), isNotEmpty, reason: 'ko $k');
      expect('${en[k]}'.trim(), isNotEmpty, reason: 'en $k');
    }
  });
}
