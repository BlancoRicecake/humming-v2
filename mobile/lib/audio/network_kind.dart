// ui-026 B (PWO-07): what the device is connected through, asked of the
// native side over the `humming/audio` MethodChannel (Android:
// MainActivity.kt, iOS: AppDelegate.swift). The phone's automatic cloud
// backup uploads on Wi-Fi only unless the user says otherwise.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum NetworkKind {
  /// Wi-Fi or a cable.
  wifi,

  /// Mobile data (a personal hotspot counts: it costs the same).
  cellular,

  /// Not connected.
  none,

  /// The device would not say (no native side, an older one, an error).
  unknown,
}

const _channel = MethodChannel('humming/audio');

/// Tests: the answer in place of the native side's.
@visibleForTesting
Future<NetworkKind> Function()? debugNetworkKind;

/// The connection right now. Never throws: what cannot be told is
/// [NetworkKind.unknown].
Future<NetworkKind> networkKind() async {
  final debug = debugNetworkKind;
  if (debug != null) return debug();
  try {
    return switch (await _channel.invokeMethod<String>('networkKind')) {
      'wifi' => NetworkKind.wifi,
      'cellular' => NetworkKind.cellular,
      'none' => NetworkKind.none,
      _ => NetworkKind.unknown,
    };
  } catch (_) {
    return NetworkKind.unknown;
  }
}
