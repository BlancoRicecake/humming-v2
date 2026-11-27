// QA-only Windows verification entry point for ui-014 (WO-10: would a longer
// language still fit? docs/specs/ui/ui-014-l10n-and-shortcuts.md). Never part
// of the product build.
//
// Starts the real app's services in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written), then walks the main
// screens with a stand-in translation whose every text is the Korean one made
// about 1.5 times as long (test/support/long_l10n.dart), with the real fonts.
// Through the widgets' own callbacks (no OS mouse / keyboard input) it opens
// each screen, records every layout overflow Flutter reports there and
// captures it into UI014_ROOT/captures with native-verification.json. No
// sound, no microphone, no server asked about an account, no file dialogs.
//
// Build: flutter build windows --debug --no-pub -t test/ui014_long_text_verify_app.dart
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/app.dart' show rootMessengerKey;
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/screens/songs_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/arrangement.dart';
import 'package:humming/main.dart' as app;
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/long_l10n.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI014_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-014\verify',
);

String _inside(String path) {
  final full = p.normalize(p.absolute(path));
  if (!p.isWithin(p.normalize(_workspace), full)) {
    throw StateError('QA path escapes $_workspace: $path -> $full');
  }
  return full;
}

class _QaPathProvider extends PathProviderPlatform {
  _QaPathProvider(this.dirs);
  final Map<String, String> dirs;
  @override
  Future<String?> getApplicationDocumentsPath() async => dirs['documents'];
  @override
  Future<String?> getApplicationSupportPath() async => dirs['support'];
  @override
  Future<String?> getApplicationCachePath() async => dirs['cache'];
  @override
  Future<String?> getTemporaryPath() async => dirs['temp'];
  @override
  Future<String?> getLibraryPath() async => dirs['library'];
  @override
  Future<String?> getDownloadsPath() async => dirs['downloads'];
  @override
  Future<String?> getExternalStoragePath() async => dirs['documents'];
  @override
  Future<List<String>?> getExternalCachePaths() async => [dirs['cache']!];
  @override
  Future<List<String>?> getExternalStoragePaths({StorageDirectory? type}) async => [dirs['documents']!];
}

/// No sound: the count-in clicks and the melody are not played.
class _SilentMidi implements MidiPro {
  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;
  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

/// Global rect of the first render box matching [test].
Rect? _rectWhere(bool Function(Element e) test) {
  Rect? result;
  void visit(Element e) {
    if (result != null) return;
    if (test(e)) {
      final box = e.renderObject;
      if (box is RenderBox && box.hasSize) {
        result = box.localToGlobal(Offset.zero) & box.size;
        return;
      }
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
}

Rect? rectOf(String key) => _rectWhere((e) => e.widget.key == ValueKey(key));

Element? elementNamed(String name) {
  Element? found;
  void visit(Element e) {
    if (found != null) return;
    if (e.widget.runtimeType.toString() == name) {
      found = e;
      return;
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return found;
}

/// The tap / press callback under [key]: a GestureDetector's onTap, an
/// InkResponse's onTap or a button's onPressed (the first one found).
VoidCallback? tapOf(String key) {
  VoidCallback? found;
  void visit(Element e) {
    if (found != null) return;
    final w = e.widget;
    if (w is GestureDetector && w.onTap != null) found = w.onTap;
    if (w is InkResponse && w.onTap != null) found = w.onTap;
    if (w is ButtonStyleButton && w.onPressed != null) found = w.onPressed;
    if (found == null) e.visitChildren(visit);
  }

  void start(Element e) {
    if (found != null) return;
    if (e.widget.key == ValueKey(key)) {
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found;
}

String textsUnder(String key) {
  final found = <String>[];
  void visit(Element e) {
    final w = e.widget;
    if (w is Text && w.data != null) found.add(w.data!);
    e.visitChildren(visit);
  }

  var done = false;
  void start(Element e) {
    if (done) return;
    if (e.widget.key == ValueKey(key)) {
      done = true;
      visit(e);
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found.join('|');
}

/// A library on a free or Pro account, nobody signed in.
class _Library extends LoopStore {
  bool pro = true;
  @override
  bool get loaded => true;
  @override
  bool get proActive => pro;
  @override
  bool get iapEnabled => false;
  @override
  Future<void> loadProducts() async {}
  @override
  Future<bool> refreshSubscription() async => true;
  void set(void Function(_Library s) f) {
    f(this);
    notifyListeners();
  }
}

Future<void> main() async {
  final root = _inside(_root);
  final dirs = {
    for (final name in ['documents', 'support', 'cache', 'temp', 'library', 'downloads']) name: _inside(p.join(root, 'data', name)),
  };
  for (final d in dirs.values) {
    await Directory(d).create(recursive: true);
  }
  final sysTemp = p.normalize(p.absolute(Directory.systemTemp.path));
  if (!p.isWithin(p.normalize(_workspace), sysTemp)) {
    throw StateError('Set TMP/TEMP inside $_workspace before launching (currently $sysTemp), e.g. ${dirs['temp']}');
  }
  PathProviderPlatform.instance = _QaPathProvider(dirs);
  SharedPreferences.setMockInitialValues({}); // never the user's AppData file
  LoopStorage.rootOverride = Directory(dirs['documents']!);
  SynthEngine().debugUseMidiPro(_SilentMidi(), loadedSfId: 1); // no sound
  final out = await Directory(p.join(root, 'captures')).create(recursive: true);
  final report = <String, dynamic>{
    'passed': false,
    'mode': 'widget callbacks made in code (no OS mouse / keyboard input); every text is the Korean one about 1.5 times as long; real fonts',
    'sandbox': dirs,
    'systemTemp': sysTemp,
    'captures': <String, dynamic>{},
    'steps': <String, dynamic>{},
    'overflows': <String, dynamic>{},
  };
  final steps = report['steps'] as Map<String, dynamic>;
  final overflows = report['overflows'] as Map<String, dynamic>;
  final other = <String>[];
  var step = 'start';
  Future<void> settle([int ms = 500]) => Future<void>.delayed(Duration(milliseconds: ms));
  try {
    await app.main();
    await settle(800);
    final store = _Library();
    Section section(String id, int bars) =>
        Section(id: id, name: id, bars: bars)
          ..tracks['melody'] = TrackData(
            notes: [for (var i = 0; i < 8; i++) PitchNote(midi: 60 + i, freq: 261.63, step: i * 2, dur: 2, velocity: 96)],
          )
          ..tracks['bass'] = TrackData(notes: [PitchNote(midi: 36, freq: 65.4, step: 0, dur: 8, velocity: 96)])
          ..tracks['drums'] = TrackData();
    final song = Song(id: 'lt1', title: 'Untitled loop 1', bpm: 92, bars: 2, sections: [section('A', 2), section('B', 2)]);
    await store.upsert(song);
    await store.upsert(Song(id: 'lt2', title: 'Untitled loop 2'));
    runApp(
      ChangeNotifierProvider<LoopStore>.value(
        value: store,
        child: MaterialApp(
          title: 'HumTrack',
          debugShowCheckedModeBanner: false,
          theme: loopTapTheme(),
          locale: const Locale('ko'),
          localizationsDelegates: longL10nDelegates,
          supportedLocales: const [Locale('ko')],
          scaffoldMessengerKey: rootMessengerKey,
          home: const SongsScreen(),
        ),
      ),
    );
    FlutterError.onError = (d) {
      final text = d.toString();
      if (text.contains('overflowed')) {
        final where = RegExp(r'file:///[^\s]*?/lib/([^\s:]+\.dart):(\d+):\d+').allMatches(text).map((m) => '${m.group(1)}:${m.group(2)}').toSet().take(3).join(' < ');
        final what = RegExp(r'overflowed by [^.]*\.?').firstMatch(text)?.group(0) ?? 'overflowed';
        ((overflows[step] ??= <String>[]) as List).add('$what @ $where');
      } else {
        other.add('[$step] ${text.split('\n').take(3).join(' | ')}');
      }
    };
    await settle(1500);
    LoopPrefs.instance.metro.value = false;

    Future<void> capture(String name, {int wait = 700}) async {
      await settle(wait);
      final view = WidgetsBinding.instance.renderViews.first;
      final layer = view.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & view.size, pixelRatio: view.flutterView.devicePixelRatio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File(p.join(out.path, '$name.png'));
      await file.writeAsBytes(png!.buffer.asUint8List());
      (report['captures'] as Map<String, dynamic>)[name] = {'file': file.path, 'width': image.width, 'height': image.height};
      image.dispose();
    }

    /// One screen: [open] it, capture it, then [close] it.
    Future<void> screen(String name, FutureOr<void> Function() open, {FutureOr<void> Function()? close, String? shows}) async {
      step = name;
      try {
        await open();
        await capture(name);
        steps[name] = shows == null ? true : rectOf(shows) != null;
        if (close != null) {
          await close();
          await settle(600);
        }
      } catch (e) {
        steps[name] = 'failed: $e';
      }
    }

    void tap(String key) {
      final f = tapOf(key);
      if (f == null) throw StateError('no tap callback under $key');
      f();
    }

    Future<void> pop() async => rootNavigator().maybePop();

    /// Picks a track through the arrangement's own callback.
    void pickTrack(String id) {
      Arrangement? found;
      void visit(Element e) {
        if (found != null) return;
        final w = e.widget;
        if (w is Arrangement) {
          found = w;
          return;
        }
        e.visitChildren(visit);
      }

      visit(WidgetsBinding.instance.rootElement!);
      if (found == null) throw StateError('no arrangement on screen');
      found!.onSelect(id);
    }

    // the song list and its windows
    await screen('01-songs', () {}, shows: 'songs-new');
    await screen('02-new-song', () => tap('songs-new'), close: pop, shows: 'new-song-dialog');
    await screen('03-settings', () => tap('songs-settings'), close: pop);
    await screen('04-account-signed-out', () => tap('songs-account'), close: pop, shows: 'account-sheet');
    store.set((s) => s.pro = false);
    await settle(400);
    await screen('05-subscription', () => tap('songs-pro'), close: pop, shows: 'paywall-web');
    store.set((s) => s.pro = true);
    await settle(400);

    // the editor
    step = 'editor';
    unawaited(rootNavigator().push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: store.songs.firstWhere((s) => s.id == 'lt1')))));
    await settle(1800);
    await screen('10-editor', () {}, shows: 'top-export');
    await screen('11-arrange', () => tap('view-arrange'));
    await screen('12-edit-view', () => tap('view-edit'));
    await screen('13-melody', () => pickTrack('melody'));
    await screen('14-melody-notes-tab', () => tap('inspector-tab-notes'));
    await screen('15-melody-track-tab', () => tap('inspector-tab-track'));
    await screen('16-drums', () => pickTrack('drums'));
    await screen('17-drums-notes-tab', () => tap('inspector-tab-notes'));
    await screen('18-bass', () => pickTrack('bass'));
    // the grids (most tool chips live there)
    await screen('18b-bass-grid', () => LoopPrefs.instance.editSurface.value = 'grid');
    await screen('18c-melody-grid', () => pickTrack('melody'));
    await screen('18d-melody-grid-notes-tab', () => tap('inspector-tab-notes'));
    await screen('18e-drums-grid', () => pickTrack('drums'));
    await screen('19-add-track', () => tap('edit-add-track'), close: pop, shows: 'add-track-cards');
    await screen('20-mixer', () => tap('top-mixer'), close: () => tap('mixer-panel-close'), shows: 'mixer-panel');
    await screen('21-shortcuts', () => tap('top-shortcuts'), close: pop);
    await screen('22-key', () => tap('top-key'), close: pop);
    await screen('23-export', () => tap('top-export'), close: () => tap('export-close'), shows: 'export-drawer');
    await screen('24-song-info', () => tap('top-song-info'), close: pop);

    report['otherErrors'] = other;
    report['passed'] = overflows.isEmpty && other.isEmpty && steps.values.every((v) => v == true);
  } catch (e, stack) {
    report['error'] = e.toString();
    report['stack'] = stack.toString();
    report['otherErrors'] = other;
  }
  await File(p.join(out.path, 'native-verification.json')).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}

/// The app's navigator (to close the window on top).
NavigatorState rootNavigator() {
  NavigatorState? found;
  void visit(Element e) {
    if (found != null) return;
    if (e is StatefulElement && e.state is NavigatorState) {
      found = e.state as NavigatorState;
      return;
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return found!;
}
