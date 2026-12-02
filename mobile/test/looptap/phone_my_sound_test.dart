// ui-022 C (docs/specs/ui/ui-022-phone-drums-pad.md): a song that came to
// this phone without the file of a recorded sound. The pad is silent (as
// before); now it says so, and the song says it once when it opens.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/looptap/audio/my_sound_kit.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/pad_sounds.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/my_sound_library.dart';
import 'package:humming/looptap/widgets/surfaces/drum_surface.dart';

import '../support/phone_editor.dart';

Int16List _knock(double seconds) {
  final n = (seconds * 44100).round();
  return Int16List.fromList([
    for (var i = 0; i < n; i++)
      (math.sin(2 * math.pi * 180 * i / 44100) * math.exp(-i / (.15 * 44100)) * 24000).round(),
  ]);
}

void main() {
  final h = PhoneEditorHarness();
  final library = MySoundLibrary.instance;

  setUp(() async {
    await h.setUp();
    library.debugUseFolder(Directory('${h.root.path}/looptap/mysounds'));
    PadSoundNames.forgetAll();
    MySoundKit.instance.debugReset();
  });
  tearDown(() async {
    library.debugUseFolder(null);
    MySoundKit.instance.debugReset();
    await h.tearDown();
  });

  /// A drum track whose second pad plays recorded sound [id].
  Song songWith(String id, {String name = '내 박수', String songId = 'mine'}) => Song(
    id: songId,
    title: 'My sound',
    padSounds: {id: name},
    sections: [
      Section(
        id: 'A',
        name: 'A',
        bars: 2,
        removedBaseTracks: {'melody', 'melodyDec', 'bass', 'beatDec', 'vocal'},
      )..tracks['drums'] = TrackData(
        drums: [DrumNote(kind: mySoundKind(id), step: 4)],
        drumKinds: ['kick', mySoundKind(id), 'hihat'],
      ),
    ],
  );

  /// A sound the library made and then lost the file of (as on a phone that
  /// got the song without it).
  String absentSound() {
    final sound = library.add(name: '내 박수', pcm: _knock(.2));
    library.remove(sound.id, keepFile: false);
    expect(library.hasFile(sound.id), isFalse);
    return sound.id;
  }

  Finder absentMark(String id) => phoneKey('pad-absent-${mySoundKind(id)}');
  final notice = phoneKey('pad-sounds-absent-notice');

  testWidgets('11. the pad of a sound that is not on this device says so; the song says it once', (tester) async {
    final id = absentSound();
    await h.open(tester, songWith(id));
    expect(find.byType(DrumSurface), findsOneWidget);
    // both hands' pads of that sound, and only those
    expect(absentMark(id), findsNWidgets(2));
    expect(find.text('이 소리는 이 기기에 없어요'), findsNWidgets(2));
    expect(phoneKey('pad-absent-kick'), findsNothing);
    expect(notice, findsOneWidget);
    expect(find.text('이 기기에 없는 내 소리가 1개 있어요'), findsOneWidget);

    // once: not again while the song is open
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
    await tester.tap(phoneKey('phone-view-arrange'));
    await tester.pump();
    await tester.tap(phoneKey('phone-view-edit'));
    await tester.pumpAndSettle();
    expect(absentMark(id), findsNWidgets(2), reason: 'the mark stays');
    expect(notice, findsNothing);

    // the pad still takes a press (silent)
    await tester.tap(absentMark(id).first);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('11. a sound that is here: no mark, no notice', (tester) async {
    final sound = library.add(name: '내 박수', pcm: _knock(.2));
    await h.open(tester, songWith(sound.id));
    expect(find.byType(DrumSurface), findsOneWidget);
    expect(absentMark(sound.id), findsNothing);
    expect(notice, findsNothing);
    expect(find.text('이 소리는 이 기기에 없어요'), findsNothing);
  });

  testWidgets('11. the mark goes when the file arrives', (tester) async {
    final id = absentSound();
    await h.open(tester, songWith(id));
    expect(absentMark(id), findsNWidgets(2));
    // (a backup of another song brings the sound)
    final pcm = _knock(.2);
    File(library.pathOf(id)!)
      ..createSync(recursive: true)
      ..writeAsBytesSync(encodeWavMono16(Float32List.fromList([for (final v in pcm) v / 32768]), 44100));
    expect(library.adopt(id, '내 박수'), isTrue);
    await tester.pump();
    expect(absentMark(id), findsNothing);
  });

  testWidgets('a song without recorded sounds: nothing new on screen', (tester) async {
    await h.open(tester, h.song(tracks: ['drums']));
    expect(notice, findsNothing);
    expect(find.text('이 소리는 이 기기에 없어요'), findsNothing);
  });

  testWidgets('the desktop screen is as it was: no notice', (tester) async {
    final id = absentSound();
    EditScreen.debugDesktopOverride = true;
    await h.open(tester, songWith(id), size: const Size(1280, 720));
    expect(notice, findsNothing);
    expect(find.text('이 소리는 이 기기에 없어요'), findsNothing);
  });

  testWidgets('12. no overflow from the mark: 844 x 390, 667 x 375, English, long texts', (tester) async {
    final id = absentSound();
    for (final (name, size, locale, long) in [
      ('844', kPhone, 'ko', false),
      ('667', kPhoneSmall, 'ko', false),
      ('en', kPhoneSmall, 'en', false),
      ('long', kPhoneSmall, 'ko', true),
    ]) {
      await h.open(tester, songWith(id, songId: 'mine-$name'), size: size, locale: locale, long: long);
      expect(absentMark(id), findsNWidgets(2), reason: name);
      expect(h.overflows, isEmpty, reason: name);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
    }
  });
}
