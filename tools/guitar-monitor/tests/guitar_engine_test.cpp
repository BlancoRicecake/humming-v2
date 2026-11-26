// Device-free regression test. Feed the production audio callback the same
// burst twice, once muted and once monitoring, and compare both saved tracks.
#include "../../../mobile/windows/runner/guitar_engine.cpp"
#include <cstdio>

int verifyPedals(ma_device& device) {
  constexpr int onset = 400;
  constexpr int count = onset + 2 * GuitarSignal::kDelayFrames + 1;
  std::vector<float> input(count);
  input[onset] = .25f;
  for (const int effect : {kOverdrive, kDistortion, kDelay,
                          static_cast<GuitarEffect>(kOverdrive | kDistortion | kDelay)}) {
    session.signal = {};
    guitar_effects(effect);
    if (guitar_record(count) != MA_SUCCESS) return 13;
    process(&device, nullptr, input.data(), count);
    session.recording.store(false);
    if (input != session.dry) return 14;

    const auto& wet = session.wet;
    if (wet[onset] == 0 || wet[onset] == input[onset]) return 15;
    const int firstEcho = onset + GuitarSignal::kDelayFrames;
    const int secondEcho = firstEcho + GuitarSignal::kDelayFrames;
    if (effect & kDelay) {
      if (std::abs(wet[firstEcho]) < .01f ||
          std::abs(wet[secondEcho] / wet[firstEcho] - .32f) > .001f) return 16;
    } else if (std::abs(wet[firstEcho]) > .0001f) {
      return 17;
    }
    if (effect == kDelay && std::abs(wet[onset] - .18f) > .0001f) return 18;
    if (std::any_of(wet.begin(), wet.end(), [](float sample) {
          return !std::isfinite(sample) || std::abs(sample) > 1.f;
        })) return 19;
  }
  // Drive changes the attack; echo mix changes the delayed copy. The dry
  // capture must be identical at both ends of every slider.
  for (const int effect : {kOverdrive, kDistortion, kDelay}) {
    input[onset] = effect == kDelay ? .25f : .04f;
    const auto probe = effect == kDelay ? onset + GuitarSignal::kDelayFrames : onset;
    float low = 0;
    for (const float amount : {0.f, 1.f}) {
      session.signal = {};
      guitar_effects(effect);
      guitar_amount(effect, amount);
      if (guitar_record(count) != MA_SUCCESS) return 20;
      process(&device, nullptr, input.data(), count);
      session.recording.store(false);
      if (session.dry != input) return 21;
      if (amount == 0) low = session.wet[probe];
      else if (std::abs(session.wet[probe] - low) < .01f) return 22;
    }
  }
  return 0;
}

int verifyDetails(ma_device& device) {
  // A quiet high note also exposes the difference between the two tone extremes.
  constexpr int count = 9600;
  std::vector<float> input(count);
  for (int i = 0; i < count; ++i)
    input[i] = .046f * std::sin(i * 2.f * 3.14159265f * 2000 / 48000);
  const auto capture = [&]() {
    session.signal = {};
    if (guitar_record(count) != MA_SUCCESS) return false;
    process(&device, nullptr, input.data(), count);
    session.recording.store(false);
    return session.dry == input;
  };
  const auto power = [&]() {
    float sum = 0;
    for (int i = count / 2; i < count; ++i) sum += session.wet[i] * session.wet[i];
    return sum;
  };
  for (const auto effect : {kOverdrive, kDistortion}) {
    guitar_effects(effect);
    guitar_amount(effect, .5f);
    const int tone = effect == kOverdrive ? 0 : 2;
    guitar_detail(tone, 0);
    if (!capture()) return 23;
    const float dark = power();
    guitar_detail(tone, 1);
    if (!capture() || power() < dark * 1.5f) return 24;
    const float bright = power();
    guitar_detail(tone + 1, -6);
    if (!capture() || std::abs(power() / bright - .2512f) > .002f) return 25;
  }
  // The first echo is independent of feedback. At zero only one copy remains.
  guitar_effects(kDelay);
  guitar_amount(kDelay, .28f);
  guitar_detail(4, 45);
  constexpr int onset = 2400, interval = 45 * 48;
  std::fill(input.begin(), input.end(), 0.f);
  input[onset] = .25f;
  for (const float feedback : {0.f, .85f}) {
    guitar_detail(5, feedback);
    if (!capture()) return 26;
    const auto& wet = session.wet;
    if (wet[onset + interval - 1] != 0 || std::abs(wet[onset + interval] - .0476f) > .0001f ||
        std::abs(wet[onset + interval * 2] / wet[onset + interval] - feedback) > .0002f) return 27;
  }
  return 0;
}

int verifyGateAndAmp(ma_device& device) {
  constexpr int count = 48000;
  std::vector<float> input(count, .0004f);
  // Quiet G3, B3 and E4 notes, with idle pickup noise on both sides.
  for (int n = 0; n < 3; ++n) {
    const float hz = n == 0 ? 196.f : n == 1 ? 246.94f : 329.63f;
    for (int i = 0; i < 2400; ++i)
      input[1200 + n * 2400 + i] += .004f * std::sin(6.2831853f * hz * i / 48000);
  }
  auto capture = [&](unsigned effects) {
    guitar_effects(effects);
    session.signal = {};
    if (guitar_record(count) != MA_SUCCESS) return false;
    process(&device, nullptr, input.data(), count);
    session.recording.store(false);
    return input == session.dry;
  };
  guitar_detail(6, -54);
  guitar_detail(7, 180);
  if (!capture(kNoiseGate) || session.wet[1000] != 0 || session.wet.back() != 0) return 28;
  for (int i = 1400; i < 8400; ++i)
    if (std::abs(input[i] - session.wet[i]) > .000001f) return 29;
  if (session.wet[12000] <= 0 || session.wet[12000] >= input[12000]) return 30;
  guitar_detail(7, 40);
  if (!capture(kNoiseGate) || session.wet[14000] != 0) return 31;
  guitar_detail(6, -24);
  if (!capture(kNoiseGate) || session.wet[3000] != 0) return 32;
  guitar_detail(6, -54);
  guitar_detail(4, 320);
  if (!capture(kNoiseGate | kDelay) || std::abs(session.wet[3000 + 15360]) < .00001f) return 33;

  auto power = [&]() {
    double energy = 0;
    for (int i = count / 2; i < count; ++i) energy += session.wet[i] * session.wet[i];
    return energy;
  };
  for (int parameter = 8; parameter <= 12; ++parameter) {
    const float hz = parameter == 9 ? 100.f : parameter == 11 ? 4000.f : 800.f;
    for (int i = 0; i < count; ++i) input[i] = .02f * std::sin(6.2831853f * hz * i / 48000);
    guitar_detail(parameter, parameter == 8 ? 0.f : -12.f);
    if (!capture(kAmp)) return 34;
    const double lowPower = power();
    guitar_detail(parameter, parameter == 8 ? 24.f : 6.f);
    if (!capture(kAmp) || power() < lowPower * 2) return 35;
    guitar_detail(parameter, 0);
  }
  if (!capture(0) || session.wet != input) return 36;
  return 0;
}

int verifyChorusAndReverb(ma_device& device) {
  constexpr int count = 48000;
  std::vector<float> in(count);
  auto capture = [&](unsigned effects) {
    session.signal = {};
    guitar_effects(effects);
    if (guitar_record(count) != MA_SUCCESS) return false;
    process(&device, nullptr, in.data(), count);
    session.recording.store(false);
    return in == session.dry && std::all_of(session.wet.begin(), session.wet.end(),
      [](float x) { return std::isfinite(x) && std::abs(x) <= 1; });
  };
  in[4000] = .5f;
  guitar_detail(15, 0);  // An unmodulated chorus tap is exactly 16 ms.
  if (!capture(kChorus) || std::abs(session.wet[4768] - .16f) > .001f) return 37;
  guitar_detail(16, 0);
  if (!capture(kChorus) || std::abs(session.wet[4000] - .5f) > .0001f) return 38;
  guitar_detail(15, .8f);
  guitar_detail(16, .5f);
  for (int i = 0; i < count; ++i) in[i] = .1f * std::sin(i * .03f);
  if (!capture(kChorus)) return 39;
  const auto slow = session.wet;
  guitar_detail(14, 3);
  if (!capture(kChorus) || std::abs(slow[36000] - session.wet[36000]) < .001f) return 40;

  std::fill(in.begin(), in.end(), 0.f);
  in[4000] = .5f;
  const auto lateEnergy = [&]() {
    double sum = 0;
    for (int i = count / 2; i < count; ++i) sum += session.wet[i] * session.wet[i];
    return sum;
  };
  guitar_detail(17, .3f);
  if (!capture(kReverb)) return 41;
  const double shortTail = lateEnergy();
  guitar_detail(17, 3);
  if (!capture(kReverb) || lateEnergy() < shortTail * 5 || lateEnergy() < 1e-8) return 42;
  const auto bright = session.wet;
  guitar_detail(18, .95f);
  if (!capture(kReverb) || std::abs(bright[5087] - session.wet[5087]) < .0001f) return 43;
  guitar_detail(19, 0);
  if (!capture(kReverb) || std::abs(session.wet[4000] - .5f) > .0001f) return 44;
  guitar_detail(6, -54);
  guitar_detail(7, 40);
  guitar_detail(13, 200);
  std::fill(in.begin(), in.end(), .0004f);
  in[4000] = .02f;
  if (!capture(kNoiseGate) || session.wet[10000] != in[10000]) return 45;
  guitar_detail(13, 5);
  if (!capture(kNoiseGate) || session.wet[10000] != 0) return 46;
  return 0;
}

int main() {
  constexpr int count = 4800;
  std::vector<float> input(count), output(count * 2);
  for (int i = 0; i < count; ++i)
    input[i] = .3f * std::sin(i * 2.f * 3.14159265f * 110 / 48000)
                  * std::exp(-i / 4800.f);
  ma_device device{};
  device.pUserData = &session;
  session.opened = true; // Simulated device. Never call ma_device_start.
  std::vector<float> reference;
  for (int run = 0; run < 3; ++run) {
    session.signal = {};
    guitar_drive(run != 0);
    guitar_volume(run == 2 ? .1f : 0);
    if (guitar_record(count) != MA_SUCCESS) return 1;
    process(&device, output.data(), input.data(), count);
    if (guitar_frames() != count || guitar_take(0) != nullptr) return 2;
    session.opened = false;
    const float* dry = guitar_take(0);
    const float* wet = guitar_take(1);
    if (!dry || !wet || !std::equal(input.begin(), input.end(), dry)) return 3;
    if (run == 0 && !std::equal(input.begin(), input.end(), wet)) return 4;
    if (run == 1) reference.assign(wet, wet + count);
    if (run == 2 && !std::equal(reference.begin(), reference.end(), wet)) return 5;
    bool audible = false;
    for (int i = 0; i < count; ++i) {
      audible |= std::abs(output[2*i]) > .001f;
      if (!std::isfinite(wet[i]) || std::abs(wet[i]) > 1 ||
          output[2*i] != output[2*i+1] || std::abs(output[2*i]) > .101f) return 6;
    }
    if (audible != (run == 2)) return 7;
    session.opened = true;
    session.recording.store(false);
  }
  if (std::abs(reference[count / 4] - input[count / 4]) < .01f) return 8;
  // A weak pickup should reach unity and +12 dB at the monitor. The saved
  // effect path stays at the original level even when monitoring is boosted.
  for (const float gain : {1.f, 3.981072f}) {
    session.signal = {};
    guitar_drive(0);
    guitar_volume(gain);
    std::fill(input.begin(), input.end(), .02f);
    guitar_output_peak();
    if (guitar_record(count) != MA_SUCCESS) return 10;
    process(&device, output.data(), input.data(), count);
    const float expected = .02f * gain;
    if (std::abs(output.back() - expected) > .0001f ||
        std::abs(guitar_output_peak() - expected) > .0001f ||
        session.wet.back() != .02f || session.dry.back() != .02f) return 11;
    session.recording.store(false);
  }
  std::fill(input.begin(), input.end(), 1.f);
  process(&device, output.data(), input.data(), count);
  if (guitar_output_peak() != 1.f) return 12;
  if (const int failure = verifyPedals(device)) return failure;
  if (const int failure = verifyDetails(device)) return failure;
  if (const int failure = verifyGateAndAmp(device)) return failure;
  if (const int failure = verifyChorusAndReverb(device)) return failure;
  ma_device_notification notice{};
  notice.pDevice = &device;
  notice.type = ma_device_notification_type_rerouted;
  notification(&notice);
  process(&device, output.data(), input.data(), count);
  if (!guitar_lost() || std::any_of(output.begin(), output.end(), [](float x) {return x != 0;})) return 9;
  session.opened = false;
  guitar_close();
  std::puts("PASS: bypass, gate, amp controls, pedal stack, delay timing, stereo monitor, dry/wet takes, headroom, route loss");
}
