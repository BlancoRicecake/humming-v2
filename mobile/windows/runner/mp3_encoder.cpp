// HumTrack — MP3 files through the encoder that ships with Windows (Media
// Foundation). ui-012 (docs/specs/ui/ui-012-desktop-export.md): the desktop
// export renders a WAV and this turns it into an MP3. No encoder of our own
// is built in or shipped: when the PC has none, ht_mp3_encode says so.
//
// Flutter calls it through dart:ffi from a background isolate (the call
// blocks until the file is done); the UI isolate reads ht_mp3_progress and
// may call ht_mp3_cancel. One encode at a time (the paths are shared).

#include <windows.h>

#include <mfapi.h>
#include <mferror.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <wrl/client.h>

#include <algorithm>
#include <atomic>
#include <cstdint>
#include <cstdio>
#include <cstring>

using Microsoft::WRL::ComPtr;

namespace {

constexpr int kPathCapacity = 32768;
wchar_t g_in[kPathCapacity];
wchar_t g_out[kPathCapacity];
std::atomic<int> g_progress{0};  // 0…1000
std::atomic<bool> g_cancel{false};
std::atomic<long> g_hresult{0};

// What ht_mp3_encode returns.
constexpr int kOk = 0;
constexpr int kCancelled = 1;
constexpr int kBadWav = 2;
constexpr int kNoEncoder = 3;
constexpr int kFailed = 4;

struct Wav {
  FILE* file = nullptr;
  long dataOffset = 0;
  uint32_t dataBytes = 0;
  uint16_t channels = 0;
  uint32_t rate = 0;
  uint16_t bits = 0;
};

uint32_t Le32(const uint8_t* b) {
  return b[0] | (b[1] << 8) | (b[2] << 16) | (static_cast<uint32_t>(b[3]) << 24);
}
uint16_t Le16(const uint8_t* b) { return static_cast<uint16_t>(b[0] | (b[1] << 8)); }

// PCM WAV only (what the export writes): RIFF/WAVE, a "fmt " chunk with
// format tag 1, then the "data" chunk.
bool OpenWav(const wchar_t* path, Wav& wav) {
  FILE* f = nullptr;
  if (_wfopen_s(&f, path, L"rb") != 0 || f == nullptr) return false;
  uint8_t head[12];
  if (fread(head, 1, 12, f) != 12 || memcmp(head, "RIFF", 4) != 0 ||
      memcmp(head + 8, "WAVE", 4) != 0) {
    fclose(f);
    return false;
  }
  bool haveFormat = false;
  for (;;) {
    uint8_t chunk[8];
    if (fread(chunk, 1, 8, f) != 8) break;
    const uint32_t size = Le32(chunk + 4);
    if (memcmp(chunk, "fmt ", 4) == 0) {
      uint8_t fmt[16];
      if (size < 16 || fread(fmt, 1, 16, f) != 16) break;
      if (Le16(fmt) != 1) break;  // not PCM
      wav.channels = Le16(fmt + 2);
      wav.rate = Le32(fmt + 4);
      wav.bits = Le16(fmt + 14);
      haveFormat = true;
      fseek(f, static_cast<long>(size - 16) + (size & 1), SEEK_CUR);
    } else if (memcmp(chunk, "data", 4) == 0) {
      if (!haveFormat) break;
      wav.file = f;
      wav.dataOffset = ftell(f);
      wav.dataBytes = size;
      return true;
    } else {
      fseek(f, static_cast<long>(size) + (size & 1), SEEK_CUR);
    }
  }
  fclose(f);
  return false;
}

// The MP3 type this PC's encoder offers for [rate]/[channels] whose bit rate
// is nearest to [bytesPerSecond].
HRESULT PickMp3Type(UINT32 rate, UINT32 channels, UINT32 bytesPerSecond,
                    IMFMediaType** out) {
  ComPtr<IMFCollection> types;
  HRESULT hr = MFTranscodeGetAudioOutputAvailableTypes(
      MFAudioFormat_MP3, MFT_ENUM_FLAG_ALL, nullptr, &types);
  if (FAILED(hr)) return hr;
  DWORD count = 0;
  hr = types->GetElementCount(&count);
  if (FAILED(hr)) return hr;
  ComPtr<IMFMediaType> best;
  UINT32 bestDiff = UINT32_MAX;
  for (DWORD i = 0; i < count; ++i) {
    ComPtr<IUnknown> unknown;
    if (FAILED(types->GetElement(i, &unknown))) continue;
    ComPtr<IMFMediaType> type;
    if (FAILED(unknown.As(&type))) continue;
    UINT32 r = 0, c = 0, b = 0;
    type->GetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, &r);
    type->GetUINT32(MF_MT_AUDIO_NUM_CHANNELS, &c);
    type->GetUINT32(MF_MT_AUDIO_AVG_BYTES_PER_SECOND, &b);
    if (r != rate || c != channels || b == 0) continue;
    const UINT32 diff = b > bytesPerSecond ? b - bytesPerSecond : bytesPerSecond - b;
    if (diff < bestDiff) {
      bestDiff = diff;
      best = type;
    }
  }
  if (!best) return MF_E_NOT_FOUND;
  *out = best.Detach();
  return S_OK;
}

// Everything that holds a Media Foundation object lives in here, so it is
// all released before MFShutdown and before a failed file is deleted.
int Encode(Wav& wav, int kbps) {
  ComPtr<IMFMediaType> outType;
  HRESULT hr = PickMp3Type(wav.rate, wav.channels, static_cast<UINT32>(kbps) * 125, &outType);
  if (FAILED(hr)) {
    g_hresult = hr;
    return kNoEncoder;
  }
  ComPtr<IMFAttributes> attributes;
  hr = MFCreateAttributes(&attributes, 1);
  if (SUCCEEDED(hr)) {
    hr = attributes->SetGUID(MF_TRANSCODE_CONTAINERTYPE, MFTranscodeContainerType_MP3);
  }
  ComPtr<IMFSinkWriter> writer;
  if (SUCCEEDED(hr)) {
    hr = MFCreateSinkWriterFromURL(g_out, nullptr, attributes.Get(), &writer);
  }
  DWORD stream = 0;
  if (SUCCEEDED(hr)) hr = writer->AddStream(outType.Get(), &stream);
  const UINT32 blockAlign = wav.channels * 2u;
  ComPtr<IMFMediaType> inType;
  if (SUCCEEDED(hr)) hr = MFCreateMediaType(&inType);
  if (SUCCEEDED(hr)) hr = inType->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio);
  if (SUCCEEDED(hr)) hr = inType->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_PCM);
  if (SUCCEEDED(hr)) hr = inType->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16);
  if (SUCCEEDED(hr)) hr = inType->SetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, wav.rate);
  if (SUCCEEDED(hr)) hr = inType->SetUINT32(MF_MT_AUDIO_NUM_CHANNELS, wav.channels);
  if (SUCCEEDED(hr)) hr = inType->SetUINT32(MF_MT_AUDIO_BLOCK_ALIGNMENT, blockAlign);
  if (SUCCEEDED(hr)) {
    hr = inType->SetUINT32(MF_MT_AUDIO_AVG_BYTES_PER_SECOND, wav.rate * blockAlign);
  }
  if (SUCCEEDED(hr)) hr = inType->SetUINT32(MF_MT_ALL_SAMPLES_INDEPENDENT, TRUE);
  if (SUCCEEDED(hr)) hr = writer->SetInputMediaType(stream, inType.Get(), nullptr);
  if (SUCCEEDED(hr)) hr = writer->BeginWriting();
  if (FAILED(hr)) {
    g_hresult = hr;
    return kFailed;
  }

  const uint32_t total = wav.dataBytes - wav.dataBytes % blockAlign;
  const uint32_t chunk = std::max<uint32_t>(blockAlign, wav.rate / 2 * blockAlign);  // half a second
  uint32_t written = 0;
  uint64_t frames = 0;
  fseek(wav.file, wav.dataOffset, SEEK_SET);
  while (written < total) {
    if (g_cancel.load()) return kCancelled;
    const DWORD want = std::min<uint32_t>(chunk, total - written);
    ComPtr<IMFMediaBuffer> buffer;
    hr = MFCreateMemoryBuffer(want, &buffer);
    if (FAILED(hr)) break;
    BYTE* data = nullptr;
    hr = buffer->Lock(&data, nullptr, nullptr);
    if (FAILED(hr)) break;
    size_t got = fread(data, 1, want, wav.file);
    buffer->Unlock();
    got -= got % blockAlign;
    if (got == 0) break;  // the file is shorter than its header says
    hr = buffer->SetCurrentLength(static_cast<DWORD>(got));
    if (FAILED(hr)) break;
    ComPtr<IMFSample> sample;
    hr = MFCreateSample(&sample);
    if (FAILED(hr)) break;
    hr = sample->AddBuffer(buffer.Get());
    if (FAILED(hr)) break;
    const uint64_t n = got / blockAlign;
    const LONGLONG start = static_cast<LONGLONG>(frames * 10000000ull / wav.rate);
    const LONGLONG end = static_cast<LONGLONG>((frames + n) * 10000000ull / wav.rate);
    sample->SetSampleTime(start);
    sample->SetSampleDuration(end - start);
    hr = writer->WriteSample(stream, sample.Get());
    if (FAILED(hr)) break;
    frames += n;
    written += static_cast<uint32_t>(got);
    g_progress = static_cast<int>(static_cast<uint64_t>(written) * 1000 / total);
  }
  if (SUCCEEDED(hr)) hr = writer->Finalize();
  if (FAILED(hr)) {
    g_hresult = hr;
    return kFailed;
  }
  g_progress = 1000;
  return kOk;
}

// ui-010 D-2 ("my sounds", from a file): the first [maxSeconds] of the
// audio file at g_in (an MP3; anything the Windows decoders read) as a
// 16-bit PCM WAV at g_out. Everything that holds a Media Foundation object
// lives in here (see Encode).
int Decode(int maxSeconds) {
  ComPtr<IMFSourceReader> reader;
  HRESULT hr = MFCreateSourceReaderFromURL(g_in, nullptr, &reader);
  if (FAILED(hr)) {
    g_hresult = hr;
    return kBadWav;
  }
  ComPtr<IMFMediaType> pcm;
  hr = MFCreateMediaType(&pcm);
  if (SUCCEEDED(hr)) hr = pcm->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio);
  if (SUCCEEDED(hr)) hr = pcm->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_PCM);
  if (SUCCEEDED(hr)) hr = pcm->SetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, 16);
  if (SUCCEEDED(hr)) {
    hr = reader->SetCurrentMediaType(
        static_cast<DWORD>(MF_SOURCE_READER_FIRST_AUDIO_STREAM), nullptr, pcm.Get());
  }
  ComPtr<IMFMediaType> actual;
  if (SUCCEEDED(hr)) {
    hr = reader->GetCurrentMediaType(
        static_cast<DWORD>(MF_SOURCE_READER_FIRST_AUDIO_STREAM), &actual);
  }
  UINT32 rate = 0, channels = 0;
  if (SUCCEEDED(hr)) hr = actual->GetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, &rate);
  if (SUCCEEDED(hr)) hr = actual->GetUINT32(MF_MT_AUDIO_NUM_CHANNELS, &channels);
  if (FAILED(hr) || rate == 0 || channels == 0) {
    g_hresult = FAILED(hr) ? hr : E_FAIL;
    return kBadWav;
  }
  FILE* out = nullptr;
  if (_wfopen_s(&out, g_out, L"wb") != 0 || out == nullptr) return kFailed;
  uint8_t header[44] = {0};
  fwrite(header, 1, sizeof(header), out);  // filled in at the end
  const uint64_t limit =
      static_cast<uint64_t>(maxSeconds > 0 ? maxSeconds : 30) * rate * channels * 2;
  uint64_t written = 0;
  int code = kOk;
  while (written < limit) {
    DWORD flags = 0;
    ComPtr<IMFSample> sample;
    hr = reader->ReadSample(static_cast<DWORD>(MF_SOURCE_READER_FIRST_AUDIO_STREAM), 0,
                            nullptr, &flags, nullptr, &sample);
    if (FAILED(hr)) {
      g_hresult = hr;
      code = kFailed;
      break;
    }
    if (flags & MF_SOURCE_READERF_ENDOFSTREAM) break;
    if (!sample) continue;
    ComPtr<IMFMediaBuffer> buffer;
    if (FAILED(sample->ConvertToContiguousBuffer(&buffer))) {
      code = kFailed;
      break;
    }
    BYTE* data = nullptr;
    DWORD length = 0;
    if (FAILED(buffer->Lock(&data, nullptr, &length))) {
      code = kFailed;
      break;
    }
    const DWORD take =
        static_cast<DWORD>(std::min<uint64_t>(length, limit - written));
    const size_t done = fwrite(data, 1, take, out);
    buffer->Unlock();
    written += done;
    if (done != take) {
      code = kFailed;
      break;
    }
  }
  if (code == kOk && written == 0) code = kBadWav;
  if (code == kOk) {
    const uint32_t bytes = static_cast<uint32_t>(written);
    const auto put32 = [&](int at, uint32_t v) {
      header[at] = v & 0xFF;
      header[at + 1] = (v >> 8) & 0xFF;
      header[at + 2] = (v >> 16) & 0xFF;
      header[at + 3] = (v >> 24) & 0xFF;
    };
    const auto put16 = [&](int at, uint16_t v) {
      header[at] = v & 0xFF;
      header[at + 1] = (v >> 8) & 0xFF;
    };
    memcpy(header, "RIFF", 4);
    put32(4, 36 + bytes);
    memcpy(header + 8, "WAVEfmt ", 8);
    put32(16, 16);
    put16(20, 1);
    put16(22, static_cast<uint16_t>(channels));
    put32(24, rate);
    put32(28, rate * channels * 2);
    put16(32, static_cast<uint16_t>(channels * 2));
    put16(34, 16);
    memcpy(header + 36, "data", 4);
    put32(40, bytes);
    fseek(out, 0, SEEK_SET);
    if (fwrite(header, 1, sizeof(header), out) != sizeof(header)) code = kFailed;
  }
  fclose(out);
  return code;
}

}  // namespace

#define API extern "C" __declspec(dllexport)

// The two paths (UTF-16, zero-terminated) are written into these buffers
// before ht_mp3_encode: the WAV to read and the MP3 to write.
API wchar_t* ht_mp3_in() { return g_in; }
API wchar_t* ht_mp3_out() { return g_out; }
API int ht_mp3_path_capacity() { return kPathCapacity; }

// 0…1000 of the encode that is running.
API int ht_mp3_progress() { return g_progress.load(); }

// Stop the encode that is running (it returns 1 and leaves no file).
API void ht_mp3_cancel() { g_cancel = true; }

// The HRESULT of the last failure (0 when there was none).
API long ht_mp3_hresult() { return g_hresult.load(); }

// 1 when this PC offers an MP3 encoder for 44.1 kHz stereo.
API int ht_mp3_available() {
  const HRESULT co = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  int available = 0;
  if (SUCCEEDED(MFStartup(MF_VERSION, MFSTARTUP_LITE))) {
    {
      ComPtr<IMFMediaType> type;
      available = SUCCEEDED(PickMp3Type(44100, 2, 24000, &type)) ? 1 : 0;
    }
    MFShutdown();
  }
  if (SUCCEEDED(co)) CoUninitialize();
  return available;
}

// Encode the WAV at ht_mp3_in() to an MP3 at ht_mp3_out(), near [kbps].
// 0 done · 1 cancelled · 2 not a 16-bit PCM WAV · 3 this PC has no MP3
// encoder for that format · 4 failed (see ht_mp3_hresult). Blocks.
API int ht_mp3_encode(int kbps) {
  g_progress = 0;
  g_cancel = false;
  g_hresult = 0;
  Wav wav;
  if (!OpenWav(g_in, wav)) return kBadWav;
  int code = kBadWav;
  if (wav.bits == 16 && (wav.channels == 1 || wav.channels == 2) && wav.rate > 0) {
    const HRESULT co = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    const HRESULT hr = MFStartup(MF_VERSION, MFSTARTUP_LITE);
    if (SUCCEEDED(hr)) {
      code = Encode(wav, kbps);
      MFShutdown();
    } else {
      g_hresult = hr;
      code = kFailed;
    }
    if (SUCCEEDED(co)) CoUninitialize();
  }
  fclose(wav.file);
  if (code != kOk) DeleteFileW(g_out);
  return code;
}

// The first [maxSeconds] of the MP3 at ht_mp3_in() as a 16-bit PCM WAV at
// ht_mp3_out(). 0 done · 2 not an audio file this PC can read · 4 failed
// (see ht_mp3_hresult). Blocks; a failure leaves no file.
API int ht_mp3_decode(int maxSeconds) {
  g_hresult = 0;
  int code = kFailed;
  const HRESULT co = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  const HRESULT hr = MFStartup(MF_VERSION, MFSTARTUP_LITE);
  if (SUCCEEDED(hr)) {
    code = Decode(maxSeconds);
    MFShutdown();
  } else {
    g_hresult = hr;
  }
  if (SUCCEEDED(co)) CoUninitialize();
  if (code != kOk) DeleteFileW(g_out);
  return code;
}
