// ui-020: the phone editor in a widget test. `EditScreen.debugDesktopOverride
// = false`, a landscape phone screen (844 x 390 unless told otherwise), a
// store that keeps the last saved song, and the overflow reports collected
// (the test fonts are wider than the real ones, so a test says which files it
// checks).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/l10n/generated/app_localizations.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:provider/provider.dart';

import 'long_l10n.dart';
import 'offline_fonts.dart';

const kPhone = Size(844, 390);
const kPhoneSmall = Size(667, 375);
const kPhoneLarge = Size(932, 430);

/// The notch and home bar of a landscape phone (both sides, bottom).
const kPhoneInsets = EdgeInsets.fromLTRB(47, 0, 47, 21);

class PhoneStore extends LoopStore {
  Song? lastSaved;
  int saves = 0;

  /// The next saves fail (the save line turns red).
  bool failing = false;

  @override
  Future<void> upsert(Song song) async {
    if (failing) throw const FileSystemException('disk full');
    saves++;
    lastSaved = song;
    library
      ..removeWhere((s) => s.id == song.id)
      ..add(song);
  }

  /// The songs "in the library" (a saved song is added).
  final library = <Song>[];

  @override
  List<Song> get songs => library;

  @override
  Future<void> sweepVocals() async {}

  @override
  bool get loaded => true;
}

class PhoneEditorHarness {
  late Directory root;
  late PhoneStore store;

  /// Overflow reports since the last [open] (the whole report text).
  final overflows = <String>[];
  void Function(FlutterErrorDetails)? _onError;
  int _opened = 0;

  Future<void> setUp() async {
    useOfflineTestFonts();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      'xyz.luan/audioplayers.global',
      'xyz.luan/audioplayers.global/events',
      'xyz.luan/audioplayers',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
    }
    root = await Directory.systemTemp.createTemp('humtrack_phone_');
    LoopStorage.rootOverride = root;
    await LoopStorage.ensureDirs();
    store = PhoneStore();
    LoopPrefs.instance.metro.value = false;
    // (ui-021: pads | grid and the grid's rows are saved values now)
    LoopPrefs.instance.resetGridLayout();
    EditScreen.debugDesktopOverride = false;
    EditScreen.debugForgetPhoneViews();
    overflows.clear();
    _onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed')) {
        overflows.add(d.toString());
      } else {
        _onError?.call(d);
      }
    };
  }

  Future<void> tearDown() async {
    FlutterError.onError = _onError;
    LoopPrefs.instance.resetGridLayout();
    EditScreen.debugDesktopOverride = null;
    LoopStorage.rootOverride = null;
    await root.delete(recursive: true);
  }

  /// Overflow reports that name one of [files] (e.g. 'phone_top_bar.dart').
  List<String> overflowsIn(List<String> files) => [
    for (final text in overflows)
      if (files.any(text.contains)) text,
  ];

  /// A song with [tracks] of the base track ids ('melody', 'bass', 'drums',
  /// 'vocal', ...) in one two-bar section. The base tracks that are not
  /// listed are removed, as a song made on the desktop has them.
  Song song({
    String id = 'phone',
    String title = 'Phone song',
    List<String> tracks = const ['melody', 'bass', 'drums'],
    List<Section>? sections,
    Map<String, double> pan = const {},
  }) {
    Section section(String name) => Section(
      id: 'sec-$name',
      name: name,
      bars: 2,
      removedBaseTracks: {
        for (final t in Section(id: 'x', name: 'x').trackMetas)
          if (!tracks.contains(t.id)) t.id,
      },
    );
    return Song(
      id: id,
      title: title,
      bpm: 92,
      bars: 2,
      sections: sections ?? [section('A')],
      pan: Map.of(pan),
    );
  }

  Future<void> open(
    WidgetTester tester,
    Song song, {
    Size size = kPhone,
    String locale = 'ko',
    double textScale = 1,
    EdgeInsets insets = EdgeInsets.zero,
    bool long = false,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await openWidget(
      tester,
      // (a new state for every song a test opens)
      EditScreen(key: ValueKey('editor-${song.id}-${_opened++}'), song: song),
      locale: locale,
      textScale: textScale,
      insets: insets,
      long: long,
    );
  }

  /// [editor] (an EditScreen with its own options) in the test app.
  Future<void> openWidget(
    WidgetTester tester,
    Widget editor, {
    String locale = 'ko',
    double textScale = 1,
    EdgeInsets insets = EdgeInsets.zero,
    bool long = false,
  }) async {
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
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(textScale),
                  padding: insets,
                  viewPadding: insets,
                ),
                child: child!,
              ),
          home: editor,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  DesktopCommands commands(WidgetTester tester) =>
      tester.widget<DesktopCommands>(find.byType(DesktopCommands));

  EditScreenDebug editor(WidgetTester tester) =>
      tester.state(find.byType(EditScreen)) as EditScreenDebug;

  /// Save as the 12 s autosave / back does, and give the saved song.
  Future<Song> save(WidgetTester tester) async {
    await tester.runAsync(() async => commands(tester).save());
    await tester.pump();
    return store.lastSaved!;
  }
}

Finder phoneKey(String key) => find.byKey(ValueKey(key));
