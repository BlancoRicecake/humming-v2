#pragma once
#include <algorithm>
#include <array>
#include <cmath>

// Bits shared with GuitarEffect in Dart.
enum GuitarEffect : unsigned {
  kOverdrive = 1u << 0,
  kDistortion = 1u << 1,
  kDelay = 1u << 2,
  kNoiseGate = 1u << 3,
  kAmp = 1u << 4,
  kChorus = 1u << 5,
  kReverb = 1u << 6,
};

// Mono signal path at 48 kHz. Monitor gain never changes the recorded take.
struct GuitarSignal {
  static constexpr int kSampleRate = 48000;
  static constexpr int kDelayFrames = kSampleRate * 320 / 1000;

  struct Frame { float dry, wet, monitor; };

  struct Amounts {
    float drive = .5f, distortion = .5f, echo = .28f;
    float driveTone = .5f, driveLevel = 1, distortionTone = .5f, distortionLevel = 1;
    int delayFrames = kDelayFrames;
    float feedback = .32f;
    float gateThreshold = .0019952623f;  // -54 dBFS
    float gateReleaseStep = 1.f / (.18f * kSampleRate);
    float ampGain = 2.5118864f, bass = 1, middle = 1, treble = 1, master = .7079458f;
    int gateHoldFrames = kSampleRate * 45 / 1000;
    float chorusRate = .8f, chorusDepth = .45f, chorusBlend = .32f;
    float roomFeedback = .858f, roomDamping = .45f, roomBlend = .22f;
  };
  Frame process(float sample, unsigned effects, float targetVolume, const Amounts& target) {
    amounts.drive += .004f * (target.drive - amounts.drive);
    amounts.distortion += .004f * (target.distortion - amounts.distortion);
    amounts.echo += .004f * (target.echo - amounts.echo);
    smooth(amounts.driveTone, target.driveTone);
    smooth(amounts.driveLevel, target.driveLevel);
    smooth(amounts.distortionTone, target.distortionTone);
    smooth(amounts.distortionLevel, target.distortionLevel);
    smooth(amounts.feedback, target.feedback);
    const float dry = std::isfinite(sample) ? std::clamp(sample, -1.f, 1.f) : 0.f;
    const float input = gateInput(dry, effects & kNoiseGate, target);
    const float driveMix = ramp(overdriveMix, effects & kOverdrive);
    const float hardMix = ramp(distortionMix, effects & kDistortion);
    const float echoMix = ramp(delayMix, effects & kDelay);

    // A gently bass-cut, asymmetric soft clip in parallel with the pick transient.
    driveLow += .035f * (input - driveLow);
    const float driveGain = 1.f + amounts.drive * (9.f + 44.f * amounts.drive);
    const float softClip = std::tanh(driveGain * (input - .55f * driveLow) + .18f) - .17808087f;
    driveDc += .0015f * (softClip - driveDc);
    driveCabinet += (.08f + .52f * amounts.driveTone) * (softClip - driveDc - driveCabinet);
    const float driveOut = amounts.driveLevel * (.28f * input + .36f * driveCabinet);
    const float driven = input + driveMix * (driveOut - input);

    distortionLow += .042f * (driven - distortionLow);
    const float gain = amounts.distortion;
    const float pre = (1.f + 7.f * gain) * (driven - .68f * distortionLow);
    const float clipInput = (2.f + gain * (12.f + 40.f * gain)) * pre / (1.f + .35f * std::abs(pre));
    const float hardClip = averagedClip(previousClipInput, clipInput);
    previousClipInput = clipInput;
    distortionCabinet += (.075f + .53f * amounts.distortionTone) * (hardClip - distortionCabinet);
    const float distortionOut = .34f * amounts.distortionLevel * distortionCabinet;
    const float pedalOut = driven + hardMix * (distortionOut - driven);
    const float ampOut = amplifier(pedalOut, effects & kAmp, target);
    const float shaped = chorus(ampOut, effects & kChorus, target);

    const float echo = readEcho(target.delayFrames);
    delayLine[delayIndex] = echoMix * std::clamp(.68f * shaped + amounts.feedback * echo, -1.f, 1.f);
    if (++delayIndex == kSampleRate) delayIndex = 0;
    const float delayed = shaped + amounts.echo * echoMix * (echo - shaped);
    const float wet = std::clamp(reverb(delayed, effects & kReverb, target), -1.f, 1.f);

    volume += .003f * (targetVolume - volume);
    return {dry, wet, std::clamp(wet * volume, -1.f, 1.f)};
  }

 private:
  float chorus(float input, bool enabled, const Amounts& target) {
    const float mix = ramp(chorusMix, enabled);
    chorusLine[chorusIndex] = input;
    float result = input;
    if (mix > 0) {
      smooth(amounts.chorusRate, target.chorusRate);
      smooth(amounts.chorusDepth, target.chorusDepth);
      smooth(amounts.chorusBlend, target.chorusBlend);
      constexpr float cycle = 6.2831853f;
      phase += cycle * amounts.chorusRate / kSampleRate;
      if (phase >= cycle) phase -= cycle;
      // A continuously varying 10–22 ms tap creates a second, detuned voice.
      const float frames = 768.f + 288.f * amounts.chorusDepth * std::sin(phase);
      const int whole = static_cast<int>(frames);
      const int i = (chorusIndex - whole + 2048) % 2048;
      const float copy = chorusLine[i] + (frames - whole) * (chorusLine[(i + 2047) % 2048] - chorusLine[i]);
      result += mix * amounts.chorusBlend * (copy - input);
    }
    chorusIndex = (chorusIndex + 1) % 2048;
    return result;
  }

  float reverb(float input, bool enabled, const Amounts& target) {
    const float mix = ramp(roomMix, enabled);
    // After the bypass fade, drain each line once so an old tail cannot reappear.
    if (mix > 0) roomDrain = 2053 + 263;
    else if (!roomDrain) return input;
    else --roomDrain;
    smooth(amounts.roomFeedback, target.roomFeedback);
    smooth(amounts.roomDamping, target.roomDamping);
    smooth(amounts.roomBlend, target.roomBlend);
    constexpr int lengths[] = {1087, 1327, 1499, 2053};
    float sum = 0;
    for (int i = 0; i < 4; ++i) {
      const float tap = roomLines[i][roomIndex[i]];
      roomTone[i] += (1.f - .85f * amounts.roomDamping) * (tap - roomTone[i]);
      sum += roomTone[i];
    }
    // Orthogonal four-line feedback matrix, followed by a short all-pass diffuser.
    for (int i = 0; i < 4; ++i) {
      roomLines[i][roomIndex[i]] = mix * (.4f * input + amounts.roomFeedback * (.5f * sum - roomTone[i]));
      if (++roomIndex[i] == lengths[i]) roomIndex[i] = 0;
    }
    const float reflection = .5f * (roomTone[0] - roomTone[1] + roomTone[2] - roomTone[3]);
    const float tail = diffuser[diffuseIndex] - .5f * reflection;
    diffuser[diffuseIndex] = mix * (reflection + .5f * tail);
    if (++diffuseIndex == 263) diffuseIndex = 0;
    return input + mix * amounts.roomBlend * (tail - input);
  }

  // Three broad tone bands feed a soft preamp and a band-limited cabinet.
  float amplifier(float input, bool enabled, const Amounts& target) {
    const float mix = ramp(ampMix, enabled);
    if (!enabled && mix == 0.f) return input;
    smooth(amounts.ampGain, target.ampGain);
    smooth(amounts.bass, target.bass);
    smooth(amounts.middle, target.middle);
    smooth(amounts.treble, target.treble);
    smooth(amounts.master, target.master);
    ampBass += .0284f * (input - ampBass);        // 220 Hz at 48 kHz
    ampLowMid += .2404f * (input - ampLowMid);   // 2.1 kHz
    const float eq = amounts.bass * ampBass + amounts.middle * (ampLowMid - ampBass)
                     + amounts.treble * (input - ampLowMid);
    const float preamp = std::tanh(eq * amounts.ampGain);
    ampSub += .0072f * (preamp - ampSub);        // cabinet low cut, 55 Hz
    ampSpeaker += .480f * (preamp - ampSub - ampSpeaker);  // 5 kHz roll-off
    return input + mix * (ampSpeaker * amounts.master - input);
  }

  float gateInput(float input, bool enabled, const Amounts& target) {
    // Separate open/close thresholds and hold across zero crossings.
    const float threshold = gateHold ? .5f * target.gateThreshold : target.gateThreshold;
    if (std::abs(input) >= threshold) gateHold = target.gateHoldFrames;
    else if (gateHold > 0) --gateHold;
    gateGain = gateHold ? std::min(1.f, gateGain + 1.f / 48)
                        : std::max(0.f, gateGain - target.gateReleaseStep);
    const float mix = ramp(gateMix, enabled);
    return input * (1.f - mix * (1.f - gateGain));
  }

  static void smooth(float& value, float target) { value += .004f * (target - value); }

  // First-order antiderivative antialiasing for the hard-clip stage.
  static float averagedClip(float a, float b) {
    if (a >= 1 && b >= 1) return 1;
    if (a <= -1 && b <= -1) return -1;
    const float midpoint = .5f * (a + b);
    if (std::abs(b - a) < .001f || (std::abs(a) <= 1 && std::abs(b) <= 1))
      return std::clamp(midpoint, -1.f, 1.f);
    const auto integral = [](float x) {
      return std::abs(x) < 1 ? .5f * x * x : std::abs(x) - .5f;
    };
    return (integral(b) - integral(a)) / (b - a);
  }

  float tap(int frames) const {
    int index = delayIndex - frames;
    if (index < 0) index += kSampleRate;
    return delayLine[index];
  }

  float readEcho(int frames) {
    constexpr int fadeLength = kSampleRate / 100;
    if (!currentTap) currentTap = frames;
    if (!fade && currentTap != frames) {
      nextTap = frames;
      fade = fadeLength;
    }
    const float old = tap(currentTap);
    if (!fade) return old;
    const float mix = 1.f - static_cast<float>(fade) / fadeLength;
    const float blended = old + mix * (tap(nextTap) - old);
    if (--fade == 0) currentTap = nextTap;
    return blended;
  }

  // Ramp bypass over a few milliseconds so toggles do not hard-switch waveforms.
  static float ramp(float& mix, bool enabled) {
    constexpr float step = 1.f / 192;
    mix = enabled ? std::min(1.f, mix + step) : std::max(0.f, mix - step);
    return mix;
  }

  int gateHold = 0;
  float chorusMix = 0, phase = 0, roomMix = 0;
  int chorusIndex = 0, diffuseIndex = 0, roomDrain = 0;
  std::array<float, 2048> chorusLine{};
  std::array<float, 263> diffuser{};
  std::array<std::array<float, 2053>, 4> roomLines{};
  int roomIndex[4]{};
  float roomTone[4]{};
  float ampMix = 0, ampBass = 0, ampLowMid = 0, ampSub = 0, ampSpeaker = 0;
  float gateGain = 0, gateMix = 0;
  float driveLow = 0, driveDc = 0, driveCabinet = 0, overdriveMix = 0;
  float distortionLow = 0, previousClipInput = 0, distortionCabinet = 0, distortionMix = 0;
  float delayMix = 0, volume = 0;
  Amounts amounts{};
  int delayIndex = 0, currentTap = 0, nextTap = 0, fade = 0;
  std::array<float, kSampleRate> delayLine{};
};
