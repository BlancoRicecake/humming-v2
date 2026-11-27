// QA-only Windows verification entry point for ui-013 (the save line, the
// song list's backup buttons and the desktop Settings;
// docs/specs/ui/ui-013-save-and-backup.md). Never part of the product build.
//
// Runs the REAL app (app.main()) in a sandbox inside the repo (the user's
// songs / prefs / AppData are never read or written). The synth is silent and
// no file window is opened ("open a backup file" is looked at, not pressed).
// Through the widgets' own callbacks (not OS mouse / keyboard input) it
// captures the screens with the real fonts at the window size (ko, en) into
// UI013_ROOT/captures with native-verification.json. A failed save is made by
// putting a folder where the library's temporary file goes (in the sandbox).
//
// Build: flutter build windows --debug --no-pub -t test/ui013_save_backup_verify_app.dart
// Launch with TMP/TEMP inside the repo (the app refuses otherwise).
//
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/audio/loop_audio.dart';
import 'package:humming/looptap/models/loop_models.dart';
import 'package:humming/looptap/music/theory.dart';
import 'package:humming/looptap/screens/edit_screen.dart';
import 'package:humming/looptap/state/loop_prefs.dart';
import 'package:humming/looptap/state/loop_storage.dart';
import 'package:humming/looptap/state/loop_store.dart';
import 'package:humming/looptap/theme/tokens.dart';
import 'package:humming/looptap/widgets/desktop_top_bar.dart';
import 'package:humming/looptap/widgets/desktop_workspace.dart';
import 'package:humming/main.dart' as app;
import 'package:humming/services/locale_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _workspace = r'C:\src\humming-v2';
const _root = String.fromEnvironment(
  'UI013_ROOT',
  defaultValue: r'C:\src\humming-v2\artifacts\ui-013\verify',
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

T? find<T extends Widget>() {
  T? result;
  void visit(Element element) {
    if (element.widget is T) result ??= element.widget as T;
    element.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
}

S? stateOf<S extends State>() {
  S? result;
  void visit(Element element) {
    if (result != null) return;
    if (element is StatefulElement && element.state is S) {
      result = element.state as S;
      return;
    }
    element.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return result;
}

/// The tooltip of the widget under [key]: inside it, or the first one above.
TooltipState? tooltipOf(String key) {
  TooltipState? found;
  void inner(Element e) {
    if (found != null) return;
    if (e is StatefulElement && e.state is TooltipState) {
      found = e.state as TooltipState;
      return;
    }
    e.visitChildren(inner);
  }

  void start(Element e) {
    if (found != null) return;
    if (e.widget.key == ValueKey(key)) {
      inner(e);
      if (found == null) {
        e.visitAncestorElements((a) {
          if (a is StatefulElement && a.state is TooltipState) {
            found = a.state as TooltipState;
            return false;
          }
          return true;
        });
      }
      return;
    }
    e.visitChildren(start);
  }

  start(WidgetsBinding.instance.rootElement!);
  return found;
}

String? tipOf(String key) => tooltipOf(key)?.widget.message;

Rect? rectOfText(String text) => _rectWhere((e) => e.widget is Text && (e.widget as Text).data == text);

Color? dotColor() {
  Color? found;
  void visit(Element e) {
    if (found != null) return;
    final w = e.widget;
    if (w.key == const ValueKey('top-save-dot') && w is Container) {
      found = (w.decoration as BoxDecoration?)?.color;
      return;
    }
    e.visitChildren(visit);
  }

  visit(WidgetsBinding.instance.rootElement!);
  return found;
}

Song _song(String id, String title, int bpm, String key, int shift) {
  PitchNote n(int midi, int step, int dur) => PitchNote(midi: midi, freq: midiToFreq(midi), step: step, dur: dur, velocity: 96);
  final a = Section(id: 'A', name: 'A', bars: 2)
    ..tracks['melody'] = TrackData(notes: [for (var s = 0; s < 32; s += 4 + shift) n(64 + (s ~/ 4) % 5, s, 3)]);
  return Song(id: id, title: title, bpm: bpm, bars: 2, key: key, scale: 'minor', sections: [a]);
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
    'mode': 'widget callbacks made in code; silent synth; no file window opened; a failed save made with a folder in the sandbox',
    'sandbox': dirs,
    'systemTemp': sysTemp,
    'captures': <String, dynamic>{},
    'checks': <String, dynamic>{},
    'measure': <String, dynamic>{},
  };
  final errors = <String>[];
  final checks = report['checks'] as Map<String, dynamic>;
  final measure = report['measure'] as Map<String, dynamic>;
  NavigatorState? navigator;
  Future<void> settle([int ms = 500]) => Future<void>.delayed(Duration(milliseconds: ms));
  // a folder where the library's temporary file goes: every save fails
  final block = Directory(p.join(dirs['documents']!, 'looptap', 'songs.json.tmp'));
  try {
    if (await block.exists()) await block.delete(recursive: true);
    await app.main();
    FlutterError.onError = (d) => errors.add(d.toString());
    await settle(1000);
    LoopPrefs.instance.metro.value = false;
    void visitNav(Element e) {
      if (e is StatefulElement && e.state is NavigatorState) navigator ??= e.state as NavigatorState;
      e.visitChildren(visitNav);
    }

    visitNav(WidgetsBinding.instance.rootElement!);
    final store = Provider.of<LoopStore>(navigator!.context, listen: false);
    await store.upsert(_song('lt-ui013-3', 'Untitled loop 3', 76, 'D', 2));
    await store.upsert(_song('lt-ui013-2', '여름 스케치', 110, 'C', 1));
    await store.upsert(_song('lt-ui013-1', '밤 드라이브', 92, 'A', 0));
    await settle(800);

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

    Future<void> tap(String key, [int ms = 600]) async {
      final f = tapOf(key);
      if (f == null) throw StateError('no tap callback under $key');
      f();
      await settle(ms);
    }

    final window = WidgetsBinding.instance.renderViews.first.size;
    measure['window'] = {'width': window.width, 'height': window.height};
    bool has(String key) => rectOf(key) != null;
    bool fits(Rect? r) => r != null && r.left >= -.5 && r.top >= -.5 && r.right <= window.width + .5 && r.bottom <= window.height + .5;
    bool inWindow(String key) => fits(rectOf(key));
    Future<bool> waitUntil(bool Function() done, [int ms = 9000]) async {
      for (var t = 0; t < ms && !done(); t += 100) {
        await settle(100);
      }
      return done();
    }

    String line() => textsUnder('top-save-state');
    final time = RegExp(r' · \d\d:\d\d$');

    for (final lang in const ['ko', 'en']) {
      final ko = lang == 'ko';
      final c = <String, dynamic>{};
      final m = <String, dynamic>{};
      checks[lang] = c;
      measure[lang] = m;
      await LocaleService.instance.setLocale(Locale(lang));
      await LoopPrefs.instance.setDesktopView(LoopPrefs.kDesktopViewArrange);
      await settle(900);

      // ── B. the song list ──
      const top = ['songs-announcements', 'songs-open-backup', 'songs-select', 'songs-settings', 'songs-account', 'songs-new'];
      c['topButtons'] = top.every(inWindow) && !has('songs-import-midi');
      final xs = [for (final k in top) rectOf(k)?.left ?? -1];
      c['topOrder'] = [for (var i = 1; i < xs.length; i++) xs[i] > xs[i - 1]].every((v) => v);
      m['tooltips'] = {for (final k in top.take(5)) k: tipOf(k)};
      c['tooltips'] =
          tipOf('songs-announcements') == (ko ? '공지사항' : 'Announcements') &&
          tipOf('songs-open-backup') == (ko ? '백업 파일 열기' : 'Open a backup file') &&
          tipOf('songs-select') == (ko ? '여러 곡 고르기' : 'Select several songs') &&
          tipOf('songs-settings') == (ko ? '설정' : 'Settings') &&
          tipOf('songs-account') == (ko ? '계정' : 'Account');
      await capture('$lang-v4a-songs');
      tooltipOf('songs-open-backup')!.ensureTooltipVisible();
      await capture('$lang-v4-songs-backup-tooltip', wait: 500);
      Tooltip.dismissAllToolTips();
      await settle(300);
      tooltipOf('songs-account')!.ensureTooltipVisible();
      await capture('$lang-v4b-songs-account-tooltip', wait: 500);
      Tooltip.dismissAllToolTips();
      await settle(300);

      // the card menu (the first card's ⋯)
      stateOf<PopupMenuButtonState<String>>()!.showButtonMenu();
      await settle(700);
      final ex = rectOf('card-export'), bk = rectOf('card-backup');
      c['cardMenu'] =
          fits(ex) &&
          fits(bk) &&
          ex!.top < bk!.top &&
          textsUnder('card-export').endsWith(ko ? '음악 파일로 (오디오 · MIDI · 스템)' : 'As music files (audio · MIDI · stems)') &&
          textsUnder('card-backup') == (ko ? '백업 파일 만들기|나중에 다시 열 수 있는 작업 파일' : 'Make a backup file|A working file you can open again later');
      final rn = rectOfText(ko ? '이름 바꾸기' : 'Rename');
      c['cardMenuOrder'] = rn == null ? 'no rename row' : rn.top > bk!.top;
      m['cardMenu'] = {'export': ex == null ? null : [ex.left, ex.top, ex.width, ex.height], 'backup': bk == null ? null : [bk.left, bk.top, bk.width, bk.height]};
      await capture('$lang-v5-card-menu');
      navigator!.pop();
      await settle(600);

      // select mode
      await tap('songs-select', 700);
      c['selectBar'] = inWindow('songs-export-picked') && textsUnder('songs-export-picked') == (ko ? '백업 파일 만들기' : 'Make a backup file');
      await capture('$lang-v6-select');
      await tap('songs-select-done', 600);

      // ── C. Settings ──
      await tap('songs-settings', 900);
      final about = rectOfText(ko ? '정보' : 'About');
      m['settings'] = {'legal': rectOf('settings-legal')?.top, 'about': about == null ? null : [about.left, about.top, about.width, about.height]};
      c['settingsRows'] =
          has('settings-legal') &&
          !has('settings-open-backup') &&
          rectOfText(ko ? '햅틱' : 'Haptics') == null &&
          rectOfText(ko ? '내보낸 파일' : 'Exported files') == null &&
          rectOfText(ko ? '개인정보처리방침' : 'Privacy Policy') == null;
      c['settingsLegalRowInWindow'] = inWindow('settings-legal');
      await capture('$lang-v7-settings');
      await tap('settings-legal', 700);
      const docs = ['settings-legal-notice', 'settings-legal-privacy', 'settings-legal-terms', 'settings-legal-refund', 'settings-legal-licenses'];
      c['legalList'] =
          has('settings-legal-list') &&
          docs.every(inWindow) &&
          docs.every((k) => tapOf(k) != null) &&
          rectOfText(ko ? '약관과 정책' : 'Terms and policies') != null &&
          !has('settings-legal');
      await capture('$lang-v7b-legal');
      await tap('settings-legal-back', 700);
      c['legalBack'] = has('settings-legal') && !has('settings-legal-list');
      navigator!.pop();
      await settle(700);

      // ── A. the save line ──
      navigator!.push(MaterialPageRoute<void>(builder: (_) => EditScreen(song: store.songs.firstWhere((s) => s.id == 'lt-ui013-1'))));
      await settle(2200);
      void rename(String title) {
        final bar = find<DesktopTopBar>()!;
        bar.titleController.text = title;
        bar.onTitleChanged(title);
      }

      final r0 = rectOf('top-save-state'), d0 = rectOf('top-save-dot');
      m['saveLine'] = {'line': r0 == null ? null : [r0.left, r0.top, r0.width, r0.height], 'dot': d0 == null ? null : [d0.width, d0.height]};
      c['openedSaysSaved'] = line() == (ko ? '저장됨' : 'Saved') && dotColor() == LT.lime && d0 != null && d0.width == 7 && d0.height == 7;
      await capture('$lang-v1a-opened');
      rename(ko ? '밤 드라이브 2' : 'Night drive 2');
      await settle(500);
      c['dirty'] = line() == (ko ? '저장 안 됨' : 'Not saved') && dotColor() == LT.t2;
      await capture('$lang-v1-not-saved');
      find<DesktopCommands>()!.save();
      c['savedByHand'] =
          await waitUntil(() => line().startsWith(ko ? '저장됨 · ' : 'Saved · ')) && time.hasMatch(line()) && dotColor() == LT.lime;
      await capture('$lang-v2-saved');
      rename(ko ? '밤 드라이브 3' : 'Night drive 3');
      await settle(400);
      c['dirtyAgain'] = line() == (ko ? '저장 안 됨' : 'Not saved');
      c['autoSaved'] =
          await waitUntil(() => line().startsWith(ko ? '자동 저장됨 · ' : 'Auto-saved · '), 16000) && time.hasMatch(line()) && dotColor() == LT.lime;
      await capture('$lang-v3-auto-saved');

      // a save that fails (a folder sits where the temporary file goes)
      await block.create(recursive: true);
      rename(ko ? '밤 드라이브 4' : 'Night drive 4');
      await settle(300);
      find<DesktopCommands>()!.save();
      c['failed'] =
          await waitUntil(() => line() == (ko ? '저장하지 못했어요' : 'Could not save')) &&
          dotColor() == LT.danger &&
          has('top-save-retry') &&
          tipOf('top-save-retry') == (ko ? '다시 저장하기' : 'Save again');
      await capture('$lang-v3b-failed', wait: 400);
      tooltipOf('top-save-retry')?.ensureTooltipVisible();
      await capture('$lang-v3c-failed-tooltip', wait: 500);
      Tooltip.dismissAllToolTips();
      // pressing while it still fails keeps the red line
      await tap('top-save-retry', 900);
      c['stillFailed'] = line() == (ko ? '저장하지 못했어요' : 'Could not save');
      await block.delete(recursive: true);
      await tap('top-save-retry', 300);
      c['retrySaved'] =
          await waitUntil(() => line().startsWith(ko ? '저장됨 · ' : 'Saved · ')) &&
          dotColor() == LT.lime &&
          !has('top-save-retry') &&
          store.songs.firstWhere((s) => s.id == 'lt-ui013-1').title == (ko ? '밤 드라이브 4' : 'Night drive 4');
      await capture('$lang-v3d-saved-again', wait: 4500);
      rename('밤 드라이브');
      find<DesktopCommands>()!.save();
      await waitUntil(() => line().startsWith(ko ? '저장됨 · ' : 'Saved · '));
      navigator!.pop();
      await settle(1200);
    }
    await LocaleService.instance.setLocale(const Locale('ko'));
    report['flutterErrors'] = errors;
    bool ok(Object? v) => v is Map ? v.values.every(ok) : v == true;
    report['passed'] = errors.isEmpty && checks.values.every(ok);
  } catch (e, stack) {
    report['error'] = e.toString();
    report['stack'] = stack.toString();
    report['flutterErrors'] = errors;
  }
  try {
    if (await block.exists()) await block.delete(recursive: true);
  } catch (_) {}
  await File(p.join(out.path, 'native-verification.json')).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
  await LoopAudio.instance.stopAll();
  exit(report['passed'] == true ? 0 : 1);
}
