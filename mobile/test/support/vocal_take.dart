// What a vocal take needs in a widget test: a recorder that writes a real
// WAV made in code (no microphone), the folders a take is written to, the
// "is a headset on?" answer of the device, and a sound plugin that writes
// down the clicks and notes it is told.
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_midi_pro/flutter_midi_pro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humming/audio/synth.dart';
import 'package:humming/looptap/music/wav_codec.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:record/record.dart';
import 'package:record_platform_interface/record_platform_interface.dart';

/// Writes four seconds of a 220 Hz tone: a take the aligner accepts.
class FakeRecorder extends RecordPlatform with MockPlatformInterfaceMixin {
  static final Uint8List tone = () {
    final pcm = Float32List(44100 * 4);
    for (var i = 0; i < pcm.length; i++) {
      pcm[i] = .3 * math.sin(2 * math.pi * 220 * i / 44100);
    }
    return encodeWavMono16(pcm, 44100);
  }();
  int starts = 0, stops = 0;
  String? path;
  bool permission = true;

  @override
  Future<void> create(String id) async {}
  @override
  Future<bool> hasPermission(String id, {bool request = true}) async => permission;
  @override
  Future<bool> isEncoderSupported(String id, AudioEncoder encoder) async => true;
  @override
  Future<void> start(String id, RecordConfig config, {required String path}) async {
    starts++;
    this.path = path;
    File(path).writeAsBytesSync(tone);
  }

  @override
  Future<String?> stop(String id) async {
    if (starts <= stops) return null;
    stops++;
    return path;
  }

  @override
  Future<void> dispose(String id) async {}
  @override
  Future<bool> isRecording(String id) async => starts > stops;
  @override
  Future<Amplitude> getAmplitude(String id) async => Amplitude(current: -18, max: -18);
  @override
  Future<List<InputDevice>> listInputDevices(String id) async => const [];
  @override
  Stream<RecordState> onStateChanged(String id) => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

/// The clicks (the metronome's channel) and the other notes, apart.
class ClickMidi implements MidiPro {
  int clicks = 0;
  final List<(int, int)> notes = [];

  @override
  Future<int> loadSoundfontAsset({required String assetPath, int bank = 0, int program = 0}) async => 1;

  @override
  Future<void> playNote({int channel = 0, required int key, int velocity = 127, int sfId = 1}) async {
    if (channel == SynthEngine.clickChannel) {
      clicks++;
    } else {
      notes.add((channel, key));
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<void>.value();
}

class VocalTakeRig {
  late FakeRecorder recorder;
  late ClickMidi midi;

  /// What the device says: 'wired', 'bluetooth', or null (no headset).
  String? headset;

  /// The device cannot be asked (the call fails): the route is not known.
  bool headsetFails = false;

  /// How often the device was asked.
  int headsetAsked = 0;

  /// The files the audio player was given (a vocal preview, a take played).
  final List<String> sources = [];

  bool _synth = true;
  late RecordPlatform _record;
  late PathProviderPlatform _paths;
  static const _channels = [
    'humming/audio',
    'xyz.luan/audioplayers.global',
    'xyz.luan/audioplayers.global/events',
    'xyz.luan/audioplayers',
  ];

  /// After the editor harness's own set-up ([root]: its folder).
  /// [synth] false: the sound plugin is left as the test has it (no notes
  /// are written down).
  Future<void> setUp(Directory root, {bool synth = true}) async {
    midi = ClickMidi();
    _synth = synth;
    if (synth) SynthEngine().debugUseMidiPro(midi, loadedSfId: 1);
    _record = RecordPlatform.instance;
    _paths = PathProviderPlatform.instance;
    recorder = FakeRecorder();
    headset = null;
    headsetFails = false;
    headsetAsked = 0;
    sources.clear();
    RecordPlatform.instance = recorder;
    PathProviderPlatform.instance = _Paths(root.path);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in _channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), (call) async {
        if (channel == 'humming/audio' && (call.method == 'headsetRoute' || call.method == 'hasHeadset')) {
          headsetAsked++;
          if (headsetFails) throw PlatformException(code: 'unavailable');
          return call.method == 'hasHeadset' ? headset != null : headset;
        }
        final args = call.arguments;
        if (channel == 'xyz.luan/audioplayers' && args is Map && args['url'] is String) {
          sources.add(args['url'] as String);
        }
        if (channel == 'xyz.luan/audioplayers' && call.method == 'create') {
          final name = 'xyz.luan/audioplayers/events/${(call.arguments as Map)['playerId']}';
          messenger.setMockMethodCallHandler(MethodChannel(name), (_) async => null);
        }
        return null;
      });
    }
    await AudioPlayer.global.ensureInitialized();
  }

  /// Before the editor harness's own tear-down.
  Future<void> tearDown() async {
    if (_synth) SynthEngine().debugUseMidiPro(null);
    RecordPlatform.instance = _record;
    PathProviderPlatform.instance = _paths;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in _channels) {
      messenger.setMockMethodCallHandler(MethodChannel(channel), null);
    }
  }

  /// Real file work and the aligner's isolate only move inside runAsync.
  Future<void> settleIo(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}
