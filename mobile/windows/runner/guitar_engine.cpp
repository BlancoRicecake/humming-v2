#define MA_ENABLE_ONLY_SPECIFIC_BACKENDS
#define MA_ENABLE_WASAPI
#define MA_NO_DECODING
#define MA_NO_ENCODING
#define MA_NO_GENERATION
#define MA_NO_RESOURCE_MANAGER
#define MA_NO_NODE_GRAPH
#define MA_NO_ENGINE
#define MINIAUDIO_IMPLEMENTATION
#include "../../../tools/guitar-monitor/third_party/miniaudio.h"
#include "guitar_signal.h"
#include <atomic>
#include <vector>
#include <string>

namespace {
struct Endpoint { ma_device_id id; std::string name; };
struct Session {
  ma_context context{};
  ma_device device{};
  bool initialized = false, opened = false;
  std::vector<Endpoint> inputs, outputs;
  GuitarSignal signal{};
  std::atomic<bool> lost{false}, recording{false};
  std::atomic<unsigned> effects{0};
  std::atomic<float> drive{.5f}, distortion{.5f}, echo{.28f};
  std::atomic<float> driveTone{.5f}, driveLevel{1}, distortionTone{.5f}, distortionLevel{1};
  std::atomic<int> delayFrames{GuitarSignal::kDelayFrames};
  std::atomic<float> feedback{.32f};
  std::atomic<float> gateThreshold{GuitarSignal::Amounts{}.gateThreshold};
  std::atomic<float> gateReleaseStep{GuitarSignal::Amounts{}.gateReleaseStep};
  std::atomic<float> ampGain{GuitarSignal::Amounts{}.ampGain}, bass{1}, middle{1}, treble{1};
  std::atomic<float> master{GuitarSignal::Amounts{}.master};
  std::atomic<int> gateHoldFrames{2160};
  std::atomic<float> chorusRate{.8f}, chorusDepth{.45f}, chorusBlend{.32f};
  std::atomic<float> roomFeedback{.858f}, roomDamping{.45f}, roomBlend{.22f};
  std::atomic<float> volume{0}, peak{0}, outputPeak{0};
  std::vector<float> dry, wet;
  std::atomic<int> length{0};
};
Session session;

void publishPeak(std::atomic<float>& meter, float peak) {
  float previous = meter.load();
  while (previous < peak && !meter.compare_exchange_weak(previous, peak)) {}
}

void process(ma_device* device, void* output, const void* input, ma_uint32 count) {
  auto& s = *static_cast<Session*>(device->pUserData);
  auto* in = static_cast<const float*>(input);
  auto* out = static_cast<float*>(output);
  const unsigned effects = s.effects.load();
  const float volume = s.volume.load();
  const GuitarSignal::Amounts amounts{
    s.drive.load(), s.distortion.load(), s.echo.load(), s.driveTone.load(), s.driveLevel.load(),
    s.distortionTone.load(), s.distortionLevel.load(), s.delayFrames.load(), s.feedback.load(),
    s.gateThreshold.load(), s.gateReleaseStep.load(), s.ampGain.load(), s.bass.load(),
    s.middle.load(), s.treble.load(), s.master.load(), s.gateHoldFrames.load(),
    s.chorusRate.load(), s.chorusDepth.load(), s.chorusBlend.load(),
    s.roomFeedback.load(), s.roomDamping.load(), s.roomBlend.load()
  };
  const bool recording = s.recording.load();
  int written = s.length.load();
  float peak = 0, outputPeak = 0;
  for (ma_uint32 i = 0; i < count; ++i) {
    const bool lost = s.lost.load();
    const auto frame = s.signal.process(in && !lost ? in[i] : 0, effects, volume, amounts);
    if (out) {
      const float audible = lost ? 0 : frame.monitor;
      out[2*i] = out[2*i+1] = audible;
      outputPeak = std::max(outputPeak, std::abs(audible));
    }
    peak = std::max(peak, std::abs(frame.dry));
    if (recording && !lost && written < static_cast<int>(s.dry.size())) {
      s.dry[written] = frame.dry;
      s.wet[written++] = frame.wet;
    }
  }
  if (recording) s.length.store(written);
  publishPeak(s.peak, peak);
  publishPeak(s.outputPeak, outputPeak);
}

void notification(const ma_device_notification* event) {
  if (event->type == ma_device_notification_type_stopped ||
      event->type == ma_device_notification_type_rerouted ||
      event->type == ma_device_notification_type_interruption_began)
    static_cast<Session*>(event->pDevice->pUserData)->lost.store(true);
}

void stop() {
  if (session.opened) {
    session.volume.store(0);
    ma_device_uninit(&session.device); // joins callbacks before reading take buffers
    session.opened = false;
  }
  session.recording.store(false);
}
void copyEndpoints(std::vector<Endpoint>& dest, ma_device_info* info, ma_uint32 n) {
  dest.clear();
  for (ma_uint32 i = 0; i < n; ++i) dest.push_back({info[i].id, info[i].name});
}
}  // namespace

#define API extern "C" __declspec(dllexport)
API int guitar_list() {
  if (session.opened) return MA_INVALID_OPERATION;
  if (!session.initialized) {
    ma_backend backend = ma_backend_wasapi;
    const auto result = ma_context_init(&backend, 1, nullptr, &session.context);
    if (result != MA_SUCCESS) return result;
    session.initialized = true;
  }
  ma_device_info *ins, *outs;
  ma_uint32 ni, no;
  const auto result = ma_context_get_devices(&session.context, &outs, &no, &ins, &ni);
  if (result != MA_SUCCESS) return result;
  copyEndpoints(session.inputs, ins, ni);
  copyEndpoints(session.outputs, outs, no);
  return MA_SUCCESS;
}
API const char* guitar_name(int output, int index) {
  const auto& endpoints = output ? session.outputs : session.inputs;
  if (index < 0 || index >= static_cast<int>(endpoints.size())) return nullptr;
  return endpoints[index].name.c_str();
}
API const char* guitar_error(int code) { return ma_result_description(static_cast<ma_result>(code)); }
API int guitar_open(int input, int output) {
  stop();
  if (!guitar_name(0, input) || (output != -1 && !guitar_name(1, output)))
    return MA_INVALID_ARGS;
  auto config = ma_device_config_init(output == -1 ? ma_device_type_capture : ma_device_type_duplex);
  config.capture.pDeviceID = &session.inputs[input].id;
  config.capture.channels = 1;
  config.capture.format = ma_format_f32;
  if (output >= 0) {
    config.playback.pDeviceID = &session.outputs[output].id;
    config.playback.channels = 2;
    config.playback.format = ma_format_f32;
  }
  config.sampleRate = GuitarSignal::kSampleRate;
  config.periodSizeInFrames = 128;
  config.wasapi.noAutoStreamRouting = MA_TRUE;
  config.wasapi.usage = ma_wasapi_usage_pro_audio;
  config.dataCallback = process;
  config.notificationCallback = notification;
  config.pUserData = &session;
  ma_wasapi_raw_capture_enabled = 1;
  session.signal = {};
  session.volume.store(0);
  session.lost.store(false);
  session.peak.store(0);
  session.outputPeak.store(0);
  auto result = ma_device_init(&session.context, &config, &session.device);
  if (result != MA_SUCCESS) return result;
  session.opened = true;
  result = ma_device_start(&session.device);
  if (result != MA_SUCCESS) stop();
  return result;
}
API void guitar_stop() { stop(); }
API void guitar_close() {
  stop();
  if (session.initialized) ma_context_uninit(&session.context);
  session.initialized = false;
  session.dry.clear(); session.wet.clear();
  session.length.store(0);
}
API void guitar_drive(int enabled) {
  if (enabled) session.effects.fetch_or(kOverdrive);
  else session.effects.fetch_and(~static_cast<unsigned>(kOverdrive));
}
API void guitar_effects(int mask) {
  session.effects.store(static_cast<unsigned>(mask) & (kOverdrive | kDistortion | kDelay | kNoiseGate | kAmp | kChorus | kReverb));
}
API void guitar_amount(int effect, float value) {
  if (!std::isfinite(value)) return;
  value = std::clamp(value, 0.f, 1.f);
  switch (effect) {
    case kOverdrive: session.drive.store(value); break;
    case kDistortion: session.distortion.store(value); break;
    case kDelay: session.echo.store(value); break;
  }
}
// IDs and external units match GuitarDetail in Dart. Convert units off the audio thread.
API void guitar_detail(int parameter, float value) {
  if (!std::isfinite(value)) return;
  const auto level = [](float db) { return std::pow(10.f, std::clamp(db, -12.f, 6.f) / 20.f); };
  const auto ampLevel = [value](float lo, float hi) { return std::pow(10.f, std::clamp(value, lo, hi) / 20.f); };
  switch (parameter) {
    case 0: session.driveTone.store(std::clamp(value, 0.f, 1.f)); break;
    case 1: session.driveLevel.store(level(value)); break;
    case 2: session.distortionTone.store(std::clamp(value, 0.f, 1.f)); break;
    case 3: session.distortionLevel.store(level(value)); break;
    case 4: session.delayFrames.store(static_cast<int>(std::lround(
              std::clamp(value, 40.f, 1000.f) * (GuitarSignal::kSampleRate / 1000)))); break;
    case 5: session.feedback.store(std::clamp(value, 0.f, .85f)); break;
    case 6: session.gateThreshold.store(std::pow(10.f, std::clamp(value, -72.f, -24.f) / 20.f)); break;
    case 7: session.gateReleaseStep.store(1000.f /
              (GuitarSignal::kSampleRate * std::clamp(value, 40.f, 500.f))); break;
    case 8: session.ampGain.store(ampLevel(0, 32)); break;
    case 9: session.bass.store(ampLevel(-12, 12)); break;
    case 10: session.middle.store(ampLevel(-12, 12)); break;
    case 11: session.treble.store(ampLevel(-12, 12)); break;
    case 12: session.master.store(ampLevel(-36, 6)); break;
    case 13: session.gateHoldFrames.store(static_cast<int>(std::lround(std::clamp(value, 5.f, 200.f) * 48))); break;
    case 14: session.chorusRate.store(std::clamp(value, .1f, 4.f)); break;
    case 15: session.chorusDepth.store(std::clamp(value, 0.f, 1.f)); break;
    case 16: session.chorusBlend.store(std::clamp(value, 0.f, 1.f)); break;
    case 17: session.roomFeedback.store(std::pow(.001f, .03107f / std::clamp(value, .3f, 4.f))); break;
    case 18: session.roomDamping.store(std::clamp(value, 0.f, 1.f)); break;
    case 19: session.roomBlend.store(std::clamp(value, 0.f, 1.f)); break;
  }
}
API void guitar_volume(float value) {
  session.volume.store(std::isfinite(value) ? std::clamp(value, 0.f, 3.981072f) : 0.f);
}
API float guitar_peak() { return session.peak.exchange(0); }
API float guitar_output_peak() { return session.outputPeak.exchange(0); }
API int guitar_lost() { return session.lost.load() ? 1 : 0; }
API int guitar_record(int capacity) {
  if (!session.opened || session.lost.load() || session.recording.load() ||
      capacity <= 0 || capacity > 48000 * 240) return MA_INVALID_OPERATION;
  try {
    session.dry.resize(capacity);
    session.wet.resize(capacity);
  } catch (const std::bad_alloc&) { return MA_OUT_OF_MEMORY; }
  session.length.store(0);
  session.recording.store(true);
  return MA_SUCCESS;
}
API int guitar_frames() { return session.length.load(); }
// Only expose finalized audio after capture has stopped.
API const float* guitar_take(int wet) {
  if (session.opened || !session.length.load()) return nullptr;
  return wet ? session.wet.data() : session.dry.data();
}
