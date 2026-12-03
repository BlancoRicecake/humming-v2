// ui-031 (docs/specs/ui/ui-031-song-card-melody-line.md, WO-12): the song
// card on the song list, desktop and phone. The song's picture in the upper
// 60 %, the key chip (and the BPM chip on the desktop), the cloud mark's
// corner, the title and "length · tracks · edited" under it.
//
// The real song list with a store on a temporary folder. What the picture
// is made of is tested in song_card_art_test.dart. The numbers in the test
// names are the spec's acceptance tests.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/first_song_card.dart';
import 'package:humming/looptap/widgets/song_card_art.dart';
import 'package:provider/provider.dart';

import '../support/long_l10n.dart';
import '../support/offline_fonts.dart';
import '../support/phone_editor.dart' show kPhone, kPhoneSmall, kPhoneLarge, kPhoneInsets;

class _Store extends LoopStore {
  @override
  bool get loaded => true;
  @override
  bool get proActive => true;
  final List<Song> list = [];
  @override
  List<Song> get songs => list;
}

PitchNote _note(int midi, int step, [int dur = 1]) => PitchNote(midi: midi, freq: 440, step: step, dur: dur);

void main() {
  late Directory root;
  final overflows = <String>[];
  void Function(FlutterErrorDetails)? onError;
  final now = DateTime(2026, 12, 3, 15, 0);

  setUp(() async {
    useOfflineTestFonts();
    root = await Directory.systemTemp.createTemp('humtrack_song_card_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => root.path,
    );
    SongsScreen.debugNow = () => now;
    overflows.clear();
    onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) {
        overflows.add(d.toString());
      } else {
        onError?.call(d);
      }
    };
  });
  tearDown(() async {
    FlutterError.onError = onError;
    SongsScreen.debugNow = null;
    SongsScreen.debugDesktopOverride = null;
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  });

  Finder k(String key) => find.byKey(ValueKey(key));

  /// A two-bar section with the base tracks [tracks].
  Section section(String id, List<String> tracks, {int bars = 2, int repeats = 1}) => Section(
    id: id,
    name: id,
    bars: bars,
    repeats: repeats,
    removedBaseTracks: {
      for (final t in kTracks)
        if (!tracks.contains(t.id)) t.id,
    },
  );

  /// "여름밤": five tracks, a melody, C major, 110 BPM, edited yesterday.
  Song melodySong({String id = 'm', String title = '여름밤'}) {
    final a = section('A', ['melody', 'melodyDec', 'bass', 'drums', 'vocal'], bars: 4, repeats: 2);
    final b = section('B', ['melody', 'melodyDec', 'bass', 'drums', 'vocal'], bars: 8);
    a.tracks['melody'] = TrackData(notes: [_note(72, 0, 16), _note(69, 16, 12), _note(72, 28, 36)]);
    b.tracks['melody'] = TrackData(notes: [_note(67, 0, 8), _note(65, 8, 16), _note(62, 24, 40)]);
    a.tracks['drums'] = TrackData(drums: [DrumNote(kind: 'kick', step: 0)]);
    return Song(id: id, title: title, key: 'C', scale: 'major', bpm: 110, sections: [a, b])
      ..updatedAt = now.subtract(const Duration(days: 1, hours: 1));
  }

  Song drumSong() {
    final a = section('A', ['drums']);
    a.tracks['drums'] = TrackData(
      drums: [
        for (var s = 0; s < 32; s += 2) DrumNote(kind: 'hihat', step: s),
        for (final s in [8, 24]) DrumNote(kind: 'snare', step: s),
        for (final s in [0, 14, 16]) DrumNote(kind: 'kick', step: s),
      ],
    );
    return Song(id: 'd', title: '드럼 연습', key: 'A', scale: 'minor', bpm: 120, sections: [a])
      ..updatedAt = now.subtract(const Duration(days: 13));
  }

  Song vocalSong() {
    final a = section('A', ['vocal']);
    a.tracks['vocal'] = TrackData(clip: [for (var i = 0; i < 64; i++) .2 + (i % 7) * .1]);
    return Song(id: 'v', title: '보컬 스케치', key: 'F', scale: 'major', bpm: 72, sections: [a])
      ..updatedAt = now.subtract(const Duration(minutes: 5));
  }

  Song emptySong() => Song(id: 'e', title: 'Untitled loop 9', sections: [section('A', ['melody'])]);

  Future<void> show(
    WidgetTester tester,
    List<Song> songs, {
    required bool desktop,
    Size? size,
    String locale = 'ko',
    bool long = false,
    EdgeInsets insets = EdgeInsets.zero,
  }) async {
    SongsScreen.debugDesktopOverride = desktop;
    EditScreen.debugDesktopOverride = desktop;
    final store = _Store()..list.addAll(songs);
    await tester.binding.setSurfaceSize(size ?? (desktop ? const Size(1264, 681) : kPhone));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    overflows.clear();
    await tester.pumpWidget(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          locale: Locale(locale),
          localizationsDelegates: long ? longL10nDelegates : L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(padding: insets, viewPadding: insets),
                child: child!,
              ),
          home: const SongsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> done(WidgetTester tester) => tester.pumpWidget(const SizedBox.shrink());

  String text(WidgetTester tester, String key) => tester.widget<Text>(k(key)).data!;
  String chip(WidgetTester tester, String key) =>
      tester.widget<Text>(find.descendant(of: k(key), matching: find.byType(Text))).data!;
  Finder art(String id, String kind) => find.descendant(of: k('song-card-art-$id'), matching: k('song-art-$kind'));
  BoxDecoration box(WidgetTester tester, String id) =>
      tester.widget<AnimatedContainer>(find.descendant(of: k('song-card-$id'), matching: find.byType(AnimatedContainer)).first).decoration!
          as BoxDecoration;

  group('the desktop\'s card', () {
    testWidgets('9. 158 high; the picture in the upper 60 %; key and BPM chips; "0:35 · 5 tracks · yesterday"; no bars, no thumbnail of thirty', (tester) async {
      await show(tester, [melodySong()], desktop: true);
      final card = tester.getRect(k('song-card-m'));
      expect(card.height, 158);
      final picture = tester.getRect(k('song-card-art-m'));
      expect(picture.top, closeTo(card.top, 1.5));
      expect(picture.height, closeTo((158 - 2) * .6, 1));
      expect(art('m', 'line'), findsOneWidget);
      expect(chip(tester, 'song-card-key-m'), 'C 메이저');
      expect(chip(tester, 'song-card-bpm-m'), '110 BPM');
      expect(tester.getRect(k('song-card-key-m')).left, lessThan(tester.getRect(k('song-card-bpm-m')).left));
      // the chips are as wide as their words
      expect(tester.getSize(k('song-card-key-m')).width, lessThan(160));
      expect(tester.getRect(k('song-card-bpm-m')).left - tester.getRect(k('song-card-key-m')).right, 6);
      expect(text(tester, 'song-card-title-m'), '여름밤');
      // 4 bars x 2 + 8 bars = 16 bars at 110 BPM = 34.9 s
      expect(text(tester, 'song-card-meta-m'), '0:35 · 트랙 5개 · 어제');
      expect(find.textContaining('마디'), findsNothing);
      // the menu's dots at the bottom right, the title before them
      final dots = tester.getRect(find.byTooltip('더 보기'));
      expect(dots.center.dy, greaterThan(picture.bottom));
      expect(tester.getRect(k('song-card-title-m')).right, lessThanOrEqualTo(dots.left + 2));
      expect(overflows, isEmpty);
      await done(tester);
    });

    // ui-027 A: the scale's name is the same on every screen
    for (final desktop in const [true, false]) {
      testWidgets('ui-027 2. a chromatic song\'s key chip says "C 크로매틱" (${desktop ? 'desktop' : 'phone'})', (tester) async {
        final chromatic = Song.fromJson({...melodySong(id: 'c').toJson(), 'scale': 'chromatic'});
        await show(tester, [chromatic], desktop: desktop);
        expect(chip(tester, 'song-card-key-c'), 'C 크로매틱');
        expect(find.textContaining('chromatic'), findsNothing);
        expect(overflows, isEmpty);
      });
    }

    testWidgets('5, 11. drums: the beats; a vocal take: its waveform; an empty song: the dashed line and "no notes yet"', (tester) async {
      await show(tester, [drumSong(), vocalSong(), emptySong()], desktop: true);
      expect(art('d', 'beats'), findsOneWidget);
      expect(chip(tester, 'song-card-key-d'), 'A 마이너');
      expect(text(tester, 'song-card-meta-d'), '0:04 · 트랙 1개 · 11월 20일');
      expect(art('v', 'wave'), findsOneWidget);
      expect(text(tester, 'song-card-meta-v'), '0:07 · 트랙 1개 · 5분 전');
      expect(art('e', 'none'), findsOneWidget);
      expect(find.descendant(of: k('song-card-art-e'), matching: find.text('아직 음이 없어요')), findsOneWidget);
      expect(find.text('아직 음이 없어요'), findsOneWidget, reason: 'only on the empty one');
      // (never edited: no "ago")
      expect(text(tester, 'song-card-meta-e'), '0:05 · 트랙 1개');
      // the key chip has the colour of what is drawn
      Color keyColor(String id) =>
          tester.widget<Text>(find.descendant(of: k('song-card-key-$id'), matching: find.byType(Text))).style!.color!;
      expect(keyColor('d'), LT.amber);
      expect(keyColor('v'), LT.pink);
      expect(keyColor('e'), LT.t2);
      expect(overflows, isEmpty);
      await done(tester);
    });

    testWidgets('12, 13. a long title is cut before the dots; the pointer over a card lights its border; a press opens the song', (tester) async {
      await show(tester, [melodySong(title: '아주 아주 아주 아주 아주 아주 아주 아주 아주 아주 아주 아주 긴 제목의 곡')], desktop: true, size: const Size(960, 600));
      // (the dots are a 28 px circle in the middle of their 48 px press)
      final dots = tester.getRect(find.byTooltip('더 보기'));
      expect(tester.getRect(k('song-card-title-m')).right, lessThanOrEqualTo(dots.center.dx - 14));
      expect(tester.getSize(k('song-card-title-m')).height, lessThan(24), reason: 'one line');
      expect(box(tester, 'm').border!.top.color, LT.border);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(k('song-card-m')));
      await tester.pumpAndSettle();
      expect(box(tester, 'm').border!.top.color, LT.borderStrong);
      expect(box(tester, 'm').color, LT.surface2);
      await mouse.moveTo(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(box(tester, 'm').border!.top.color, LT.border);
      expect(overflows, isEmpty);
      await done(tester);
    });

    testWidgets('13. picking: the lime border and the check, as before; the menu as before', (tester) async {
      await show(tester, [melodySong(), drumSong()], desktop: true);
      await tester.tap(find.byTooltip('더 보기').first);
      await tester.pumpAndSettle();
      expect(k('card-export'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.longPress(k('song-card-m'));
      await tester.pumpAndSettle();
      expect(k('songs-select-bar'), findsOneWidget);
      expect(box(tester, 'm').border!.top.color, LT.lime);
      expect(box(tester, 'd').border!.top.color, LT.border);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.byTooltip('더 보기'), findsNothing);
      await done(tester);
    });

    testWidgets('8. English: "1 track", "5 tracks", "Yesterday", "5 min ago", a date', (tester) async {
      await show(tester, [melodySong(), drumSong(), vocalSong()], desktop: true, locale: 'en');
      expect(text(tester, 'song-card-meta-m'), '0:35 · 5 tracks · Yesterday');
      expect(text(tester, 'song-card-meta-d'), '0:04 · 1 track · Nov 20');
      expect(text(tester, 'song-card-meta-v'), '0:07 · 1 track · 5 min ago');
      expect(chip(tester, 'song-card-key-m'), 'C Major');
      expect(overflows, isEmpty);
      await done(tester);
    });

    testWidgets('17. the "first song" card and the "new" tile are as they were, as high as the cards', (tester) async {
      await show(tester, [melodySong()], desktop: true);
      final tile = tester.getRect(find.byType(DottedBorderBox));
      expect(tile.height, 158);
      await done(tester);
      await show(tester, const [], desktop: true);
      expect(find.byType(FirstSongCard), findsOneWidget);
      expect(overflows, isEmpty);
      await done(tester);
    });
  });

  group('the phone\'s card', () {
    testWidgets('10. 196 x 150: the key chip alone, "0:35 · yesterday" (no tracks), the dots with a 44 px press', (tester) async {
      await show(tester, [melodySong(), drumSong(), vocalSong(), emptySong()], desktop: false);
      expect(tester.getSize(k('song-card-m')), const Size(196, 150));
      expect(art('m', 'line'), findsOneWidget);
      expect(chip(tester, 'song-card-key-m'), 'C 메이저');
      expect(k('song-card-bpm-m'), findsNothing);
      expect(text(tester, 'song-card-meta-m'), '0:35 · 어제');
      expect(text(tester, 'song-card-meta-d'), '0:04 · 11월 20일');
      expect(art('d', 'beats'), findsOneWidget);
      expect(art('v', 'wave'), findsOneWidget);
      expect(art('e', 'none'), findsOneWidget);
      expect(find.text('아직 음이 없어요'), findsOneWidget);
      final picture = tester.getRect(k('song-card-art-m'));
      expect(picture.height, closeTo((150 - 2) * .6, 1));
      final dots = find.descendant(of: find.ancestor(of: k('song-card-m'), matching: find.byType(Stack)).first, matching: find.byTooltip('더 보기'));
      expect(tester.getSize(dots).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(dots).height, greaterThanOrEqualTo(44));
      expect(tester.getRect(k('song-card-title-m')).right, lessThanOrEqualTo(tester.getRect(dots).left + 2));
      expect(find.byType(SongCardArtView), findsNWidgets(4));
      expect(overflows, isEmpty);
      await done(tester);
    });

    testWidgets('12. a long title is one line, cut before the dots', (tester) async {
      await show(tester, [melodySong(title: '아주 아주 아주 아주 아주 긴 제목의 곡 입니다')], desktop: false);
      final dots = find.byTooltip('더 보기');
      expect(tester.getRect(k('song-card-title-m')).right, lessThanOrEqualTo(tester.getRect(dots).left + 2));
      expect(tester.getSize(k('song-card-title-m')).height, lessThan(24));
      expect(overflows, isEmpty);
      await done(tester);
    });
  });

  group('16. nothing overflows', () {
    List<Song> many(int count) => [
      for (var i = 0; i < count; i++)
        switch (i % 4) {
          0 => melodySong(id: 'm$i', title: '여름밤 $i'),
          1 => drumSong(),
          2 => vocalSong(),
          _ => emptySong(),
        }..updatedAt = now.subtract(Duration(hours: i * 7)),
    ];
    // (every song needs its own id)
    List<Song> songs(int count) => [
      for (final (i, s) in many(count).indexed)
        Song(id: 'x$i', title: s.title, key: s.key, scale: s.scale, bpm: s.bpm, sections: s.sections)..updatedAt = s.updatedAt,
    ];

    for (final (name, desktop, size, locale, long, insets) in const [
      ('desktop 1264', true, Size(1264, 681), 'ko', false, EdgeInsets.zero),
      ('desktop 960', true, Size(960, 600), 'ko', false, EdgeInsets.zero),
      ('desktop en', true, Size(960, 600), 'en', false, EdgeInsets.zero),
      ('desktop long', true, Size(960, 600), 'ko', true, EdgeInsets.zero),
      ('phone 844', false, kPhone, 'ko', false, EdgeInsets.zero),
      ('phone 667', false, kPhoneSmall, 'ko', false, EdgeInsets.zero),
      ('phone 932', false, kPhoneLarge, 'ko', false, EdgeInsets.zero),
      ('phone notch', false, kPhone, 'ko', false, kPhoneInsets),
      ('phone en 667', false, kPhoneSmall, 'en', false, EdgeInsets.zero),
      ('phone long 667', false, kPhoneSmall, 'ko', true, EdgeInsets.zero),
    ]) {
      testWidgets('0, 3 and 20 songs: $name', (tester) async {
        for (final count in [0, 3, 20]) {
          await show(tester, songs(count), desktop: desktop, size: size, locale: locale, long: long, insets: insets);
          expect(overflows, isEmpty, reason: '$count songs');
          await done(tester);
        }
      });
    }
  });
}
