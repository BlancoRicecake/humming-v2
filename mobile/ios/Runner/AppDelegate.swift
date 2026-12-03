import AVFoundation
import Flutter
import Network
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    AppDelegate.configurePlaybackSession()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// flutter_midi_pro sets NO AVAudioSession category, so iOS defaults to
  /// soloAmbient — which respects the hardware silent switch. The result:
  /// synth output (instrument preview, loop playback) is silent whenever the
  /// ringer switch is set to silent, while Android (no such switch) always
  /// plays. Force .playback so music audio plays regardless of the switch —
  /// the standard category for a music-creation app. The record + autotune
  /// monitor flows switch to .playAndRecord while active and this resting
  /// category applies the rest of the time.
  static func configurePlaybackSession() {
    let session = AVAudioSession.sharedInstance()
    do {
      try session.setCategory(.playback, options: [])
      try session.setActive(true)
    } catch {
      NSLog("[audio] playback session setup failed: \(error)")
    }
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // humming/audio — output-route queries (mirrors Android MainActivity.kt).
    // "wired" enables live autotune monitoring; "bluetooth" only allows the
    // backing loop during recording; "none" mutes the backing (speaker bleed).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "humming.audio") {
      let channel = FlutterMethodChannel(name: "humming/audio", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "hasHeadset":
          result(AppDelegate.headsetRoute() != "none")
        case "headsetRoute":
          result(AppDelegate.headsetRoute())
        case "networkKind":
          // ui-026 B: "upload on Wi-Fi only" (the automatic cloud backup).
          result(AppDelegate.networkKind())
        case "outputSampleRate":
          // Current shared-session hardware rate. Recording at exactly this rate
          // keeps record_ios from dragging the hardware to a lower rate and
          // leaving it there (which crackles the synth output AFTER recording).
          result(AVAudioSession.sharedInstance().sampleRate)
        case "resetToPlaybackSession":
          // Recording leaves the shared session configured for duplex IO. Just
          // flipping the category back to .playback on a STILL-ACTIVE session does
          // not renegotiate the hardware IO, so the synth output keeps crackling
          // after recording. A full deactivate → .playback → reactivate forces a
          // clean IO renegotiation (call with the output unit already released).
          do {
            let s = AVAudioSession.sharedInstance()
            try s.setActive(false, options: .notifyOthersOnDeactivation)
            try s.setCategory(.playback, options: [])
            try s.setActive(true)
            result(true)
          } catch {
            NSLog("[audio] resetToPlaybackSession failed: \(error)")
            result(false)
          }
        case "excludeFromBackup":
          // iOS Data Storage Guidelines / App Store Review 2.5.x: only
          // user-generated data may sit in an iCloud-backed container.
          // Downloadable catalog SoundFonts (hundreds of MB) and rendered
          // exports are re-downloadable / regenerable, so they must not eat
          // the user's iCloud quota. Setting the flag on the DIRECTORY covers
          // everything inside it; songs.json / meta.json / vocals stay backed
          // up (they are the irreplaceable work).
          let backupArgs = call.arguments as? [String: Any]
          result(AppDelegate.excludeFromBackup(backupArgs?["path"] as? String))
        case "overrideOutputToSpeaker":
          // After the synth output is rebuilt under .playAndRecord (recording
          // window), flutter_pcm_sound's setCategory carries no .defaultToSpeaker
          // option, so output would fall back to the receiver. Force it to the
          // built-in speaker. Only valid while the category is .playAndRecord.
          do {
            try AVAudioSession.sharedInstance().overrideOutputAudioPort(.speaker)
            result(true)
          } catch {
            NSLog("[audio] overrideOutputToSpeaker failed: \(error)")
            result(false)
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }

      // AVAudioSession interruptions (phone call, Siri, alarm, another app's
      // audio). The system stops our RemoteIO output unit on `began` and the
      // Dart synth (MeltyEngine) would otherwise never know — its feed loop
      // just dies and the app stays silent until relaunch. Forward both edges
      // to Dart; on `ended` with `.shouldResume` re-activate the session here
      // (must happen before Dart rebuilds/re-primes the output unit).
      NotificationCenter.default.addObserver(
        forName: AVAudioSession.interruptionNotification,
        object: nil,
        queue: .main
      ) { note in
        guard let info = note.userInfo,
              let typeValue = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue)
        else { return }
        switch type {
        case .began:
          channel.invokeMethod("audioInterruption",
                               arguments: ["began": true, "shouldResume": false])
        case .ended:
          var shouldResume = false
          if let optValue = info[AVAudioSessionInterruptionOptionKey] as? UInt {
            shouldResume = AVAudioSession.InterruptionOptions(rawValue: optValue).contains(.shouldResume)
          }
          if shouldResume {
            do {
              try AVAudioSession.sharedInstance().setActive(true)
            } catch {
              NSLog("[audio] session re-activate after interruption failed: \(error)")
            }
          }
          channel.invokeMethod("audioInterruption",
                               arguments: ["began": false, "shouldResume": shouldResume])
        @unknown default:
          break
        }
      }
    }

    // humming/autotune_monitor — live pitch-corrected monitoring while
    // recording (wired headphones only; see AutotuneMonitor.swift).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "humming.autotune_monitor") {
      let channel = FlutterMethodChannel(name: "humming/autotune_monitor", binaryMessenger: registrar.messenger())
      // the monitor pushes "monitorStopped" back over this channel when it
      // shuts itself down (wired headphones unplugged mid-recording)
      AutotuneMonitor.shared.channel = channel
      channel.setMethodCallHandler { call, result in
        switch call.method {
        case "start":
          let args = call.arguments as? [String: Any] ?? [:]
          let ok = AutotuneMonitor.shared.start(
            key: args["key"] as? String ?? "A",
            scale: args["scale"] as? String ?? "minor",
            strength: args["strength"] as? Double ?? 1.0
          )
          result(ok)
        case "stop":
          AutotuneMonitor.shared.stop()
          result(true)
        case "releaseSession":
          AutotuneMonitor.shared.releaseSession()
          result(true)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }

  /// Set NSURLIsExcludedFromBackupKey on [path] (file or directory).
  /// Returns false — never throws — when the path is nil/empty, does not
  /// exist yet, or the flag could not be written.
  private static func excludeFromBackup(_ path: String?) -> Bool {
    guard let path = path, !path.isEmpty else { return false }
    var url = URL(fileURLWithPath: path)
    guard FileManager.default.fileExists(atPath: url.path) else { return false }
    do {
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try url.setResourceValues(values)
      return true
    } catch {
      NSLog("[backup] excludeFromBackup failed for \(path): \(error)")
      return false
    }
  }

  // ui-026 B: what the device is connected through right now:
  // "wifi" (Wi-Fi or a cable) | "cellular" | "none" | "unknown". A personal
  // hotspot is Wi-Fi that costs like cellular, so it reads "cellular".
  // The monitor starts on first use; until its first report the path reads
  // "none" (the caller asks again later).
  private static let pathMonitor: NWPathMonitor = {
    let monitor = NWPathMonitor()
    monitor.start(queue: DispatchQueue.global(qos: .utility))
    return monitor
  }()

  private static func networkKind() -> String {
    let path = pathMonitor.currentPath
    if path.status != .satisfied { return "none" }
    if path.usesInterfaceType(.cellular) || path.isExpensive { return "cellular" }
    if path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet) { return "wifi" }
    return "unknown"
  }

  private static func headsetRoute() -> String {
    let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
    for o in outputs {
      switch o.portType {
      case .headphones, .usbAudio:
        return "wired"
      case .bluetoothA2DP, .bluetoothLE, .bluetoothHFP:
        return "bluetooth"
      default:
        continue
      }
    }
    return "none"
  }
}
