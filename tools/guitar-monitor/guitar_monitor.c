// guitar-monitor: 기타 입력(iRig -> USB 오디오)을 받아 바로 출력으로 내보내는 저지연 모니터.
// 기타 페달보드 계획(docs/product/guitar-pedalboard-discovery-plan.md)의 입출력 스파이크 첫 단계.
//
// 입력 장치와 출력 장치는 서로 다른 클록으로 돌 수 있으므로 각각 따로 열고, 그 사이에 작은
// 대기 버퍼를 둔다. 버퍼가 비면(끊김) 횟수를 세어 화면에 보여 준다.
//
// 빌드: build.ps1   실행: build\guitar-monitor.exe [--list] [--in N|이름] [--out N|이름]
//                        [--gain dB] [--buffer-ms N] [--period-ms N] [--seconds N] [--mute] [--processed]

#define MA_NO_DECODING
#define MA_NO_ENCODING
#define MA_NO_GENERATION
#define MA_NO_RESOURCE_MANAGER
#define MA_NO_NODE_GRAPH
#define MA_NO_ENGINE
#define MINIAUDIO_IMPLEMENTATION
#include "third_party/miniaudio.h"

#include <conio.h>
#include <math.h>
#include <shellapi.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define OUT_CHANNELS 2
#define SAMPLE_RATE 48000
#define RING_FRAMES 32768  // 2의 거듭제곱. 48kHz에서 약 0.68초.
#define RING_MASK (RING_FRAMES - 1)

typedef struct {
    // 입력 콜백이 쓰고 출력 콜백이 읽는 모노 링 버퍼. 위치는 계속 증가하는 프레임 수.
    float ring[RING_FRAMES];
    volatile LONG writePos;
    volatile LONG readPos;

    LONG targetFrames;          // 출력 시작 전에 쌓아 둘 프레임 수
    int priming;                // 출력 콜백 전용: 버퍼가 targetFrames만큼 찰 때까지 무음
    volatile float targetGain;  // 선형 게인. 음소거면 0.
    float gain;                 // 출력 콜백 안에서 targetGain을 따라가는 값 (클릭 방지, 페이드인)

    volatile float inPeak;      // 마지막 표시 이후 입력 피크
    volatile LONG clipped;      // 출력이 한계에 닿은 샘플 수
    volatile LONG underruns;    // 버퍼가 비어 소리가 끊긴 횟수
    volatile LONG overruns;     // 버퍼가 너무 쌓여 건너뛴 횟수
    volatile LONG fillFrames;   // 최근 출력 콜백 시점의 버퍼 잔량
    volatile LONG playbackCallbackFrames;
} MonitorState;

static void capture_callback(ma_device* device, void* output, const void* input, ma_uint32 frames) {
    MonitorState* s = (MonitorState*)device->pUserData;
    const float* in = (const float*)input;
    (void)output;
    if (in == NULL) return;

    const LONG w = s->writePos;
    float peak = s->inPeak;
    for (ma_uint32 i = 0; i < frames; i++) {
        const float x = in[i];
        const float a = fabsf(x);
        if (a > peak) peak = a;
        s->ring[(w + (LONG)i) & RING_MASK] = x;
    }
    s->inPeak = peak;
    InterlockedExchange(&s->writePos, w + (LONG)frames);
}

static void playback_callback(ma_device* device, void* output, const void* input, ma_uint32 frames) {
    MonitorState* s = (MonitorState*)device->pUserData;
    float* out = (float*)output;
    (void)input;

    LONG r = s->readPos;
    LONG available = s->writePos - r;
    const LONG wanted = (LONG)frames;
    // 출력이 한 번에 가져가는 양보다 적게 쌓아 두면 바로 다시 빈다.
    const LONG target = s->targetFrames + wanted;
    s->playbackCallbackFrames = wanted;
    s->fillFrames = available;

    if (s->priming) {
        if (available < target) {
            memset(out, 0, sizeof(float) * frames * OUT_CHANNELS);
            return;
        }
        s->priming = 0;
        s->gain = 0.0f;
    }
    if (available > target * 3) {  // 입력 쪽 클록이 빠르거나 출력이 한동안 멈췄다: 지연이 쌓이지 않게 건너뛴다.
        r += available - target;
        available = target;
        InterlockedIncrement(&s->overruns);
    }

    LONG readable = wanted;
    if (available < wanted) {
        readable = available;
        s->priming = 1;
        InterlockedIncrement(&s->underruns);
    }

    const float targetGain = s->targetGain;
    float gain = s->gain;
    for (LONG i = 0; i < readable; i++) {
        gain += (targetGain - gain) * 0.002f;
        float y = s->ring[(r + i) & RING_MASK] * gain;
        if (y > 1.0f) { y = 1.0f; InterlockedIncrement(&s->clipped); }
        else if (y < -1.0f) { y = -1.0f; InterlockedIncrement(&s->clipped); }
        for (int c = 0; c < OUT_CHANNELS; c++) out[i * OUT_CHANNELS + c] = y;
    }
    if (readable < wanted) {
        memset(out + readable * OUT_CHANNELS, 0, sizeof(float) * (size_t)(wanted - readable) * OUT_CHANNELS);
    }
    s->gain = gain;
    InterlockedExchange(&s->readPos, r + readable);
}

static int contains_ci(const char* haystack, const char* needle) {
    const size_t n = strlen(needle);
    if (n == 0) return 1;
    for (; *haystack; haystack++) {
        if (_strnicmp(haystack, needle, n) == 0) return 1;
    }
    return 0;
}

static int is_number(const char* s) {
    if (*s == '\0') return 0;
    for (; *s; s++) if (*s < '0' || *s > '9') return 0;
    return 1;
}

// spec: 목록 번호 또는 이름 일부. 못 찾으면 -1.
static int find_device(const ma_device_info* infos, ma_uint32 count, const char* spec) {
    if (is_number(spec)) {
        const int index = atoi(spec);
        return (index >= 0 && (ma_uint32)index < count) ? index : -1;
    }
    for (ma_uint32 i = 0; i < count; i++) {
        if (contains_ci(infos[i].name, spec)) return (int)i;
    }
    return -1;
}

static int default_index(const ma_device_info* infos, ma_uint32 count) {
    for (ma_uint32 i = 0; i < count; i++) if (infos[i].isDefault) return (int)i;
    return count > 0 ? 0 : -1;
}

// 입력을 지정하지 않았을 때: USB 오디오로 보이는 장치를 먼저 고르고, 없으면 기본 장치.
static int guess_guitar_input(const ma_device_info* infos, ma_uint32 count) {
    static const char* hints[] = {"iRig", "AB13X", "AC200D", "USB"};
    for (size_t h = 0; h < sizeof(hints) / sizeof(hints[0]); h++) {
        for (ma_uint32 i = 0; i < count; i++) {
            if (contains_ci(infos[i].name, hints[h])) return (int)i;
        }
    }
    return default_index(infos, count);
}

static void print_devices(const char* title, const ma_device_info* infos, ma_uint32 count) {
    printf("%s\n", title);
    for (ma_uint32 i = 0; i < count; i++) {
        printf("  [%u] %s%s\n", i, infos[i].name, infos[i].isDefault ? "  (기본)" : "");
    }
    if (count == 0) printf("  (없음)\n");
}

static void print_meter(float peak, float gainDb, int muted, LONG clipped, LONG underruns, float fillMs) {
    const float db = peak > 0.00001f ? 20.0f * log10f(peak) : -100.0f;
    const int width = 24;
    int filled = (int)((db + 60.0f) / 60.0f * width);
    if (filled < 0) filled = 0;
    if (filled > width) filled = width;
    char bar[64];
    for (int i = 0; i < width; i++) bar[i] = i < filled ? '#' : '.';
    bar[width] = '\0';
    printf("\r입력 [%s] %6.1f dB | 게인 %+5.1f dB | 버퍼 %4.1f ms | 끊김 %ld회%s%s   ", bar, db, gainDb,
           fillMs, underruns, muted ? " | 음소거" : "", clipped > 0 ? " | 출력 클리핑!" : "");
    fflush(stdout);
}

static char* to_utf8(const wchar_t* w) {
    const int n = WideCharToMultiByte(CP_UTF8, 0, w, -1, NULL, 0, NULL, NULL);
    char* s = (char*)malloc((size_t)n);
    WideCharToMultiByte(CP_UTF8, 0, w, -1, s, n, NULL, NULL);
    return s;
}

static MonitorState state;

#define TAKE_MAX_FRAMES (SAMPLE_RATE * 600)  // 입력 기록은 최대 10분

// 실행 파일 옆에 last-input.wav(32비트 float 모노)를 열고 헤더를 쓴다. 길이는 종료할 때 고쳐 쓴다.
static FILE* open_take_file(void) {
    wchar_t path[MAX_PATH];
    const DWORD n = GetModuleFileNameW(NULL, path, MAX_PATH);
    if (n == 0 || n >= MAX_PATH) return NULL;
    wchar_t* slash = wcsrchr(path, L'\\');
    if (slash == NULL || (slash - path) + 16 >= MAX_PATH) return NULL;
    wcscpy(slash + 1, L"last-input.wav");
    FILE* f = _wfopen(path, L"wb");
    if (f == NULL) return NULL;
    const unsigned int rate = SAMPLE_RATE, byteRate = SAMPLE_RATE * 4, fmtSize = 16, zero = 0;
    const unsigned short formatFloat = 3, channels = 1, blockAlign = 4, bits = 32;
    fwrite("RIFF", 1, 4, f); fwrite(&zero, 4, 1, f); fwrite("WAVEfmt ", 1, 8, f);
    fwrite(&fmtSize, 4, 1, f); fwrite(&formatFloat, 2, 1, f); fwrite(&channels, 2, 1, f);
    fwrite(&rate, 4, 1, f); fwrite(&byteRate, 4, 1, f); fwrite(&blockAlign, 2, 1, f); fwrite(&bits, 2, 1, f);
    fwrite("data", 1, 4, f); fwrite(&zero, 4, 1, f);
    return f;
}

static void close_take_file(FILE* f, long frames) {
    const unsigned int dataBytes = (unsigned int)frames * 4, riffBytes = dataBytes + 36;
    fseek(f, 4, SEEK_SET); fwrite(&riffBytes, 4, 1, f);
    fseek(f, 40, SEEK_SET); fwrite(&dataBytes, 4, 1, f);
    fclose(f);
}

int main(void) {
    SetConsoleOutputCP(CP_UTF8);

    int argc = 0;
    wchar_t** wargv = CommandLineToArgvW(GetCommandLineW(), &argc);
    const char* inSpec = NULL;
    const char* outSpec = NULL;
    float gainDb = 0.0f;
    int periodMs = 5;
    int bufferMs = 10;
    int seconds = 0;
    int listOnly = 0;
    int muted = 0;
    int rawCapture = 1;  // Windows의 마이크용 음성 처리(잡음 제거 등)를 거치지 않은 원신호로 받는다.
    for (int i = 1; i < argc; i++) {
        char* arg = to_utf8(wargv[i]);
        char* value = (i + 1 < argc) ? to_utf8(wargv[i + 1]) : NULL;
        if (strcmp(arg, "--list") == 0) listOnly = 1;
        else if (strcmp(arg, "--mute") == 0) muted = 1;
        else if (strcmp(arg, "--processed") == 0) rawCapture = 0;
        else if (strcmp(arg, "--in") == 0 && value) { inSpec = value; i++; }
        else if (strcmp(arg, "--out") == 0 && value) { outSpec = value; i++; }
        else if (strcmp(arg, "--gain") == 0 && value) { gainDb = (float)atof(value); i++; }
        else if (strcmp(arg, "--period-ms") == 0 && value) { periodMs = atoi(value); i++; }
        else if (strcmp(arg, "--buffer-ms") == 0 && value) { bufferMs = atoi(value); i++; }
        else if (strcmp(arg, "--seconds") == 0 && value) { seconds = atoi(value); i++; }
        else {
            printf("사용법: guitar-monitor [--list] [--in N|이름] [--out N|이름] [--gain dB] [--buffer-ms N]\n"
                   "                      [--period-ms N] [--seconds N] [--mute] [--processed]\n");
            return strcmp(arg, "--help") == 0 ? 0 : 2;
        }
    }
    if (gainDb > 24.0f) gainDb = 24.0f;
    if (periodMs < 1) periodMs = 1;
    if (bufferMs < 0) bufferMs = 0;
    if (bufferMs > 150) bufferMs = 150;

    ma_context context;
    if (ma_context_init(NULL, 0, NULL, &context) != MA_SUCCESS) {
        printf("오디오 시스템을 열지 못했습니다.\n");
        return 1;
    }
    ma_device_info* playbackInfos;
    ma_device_info* captureInfos;
    ma_uint32 playbackCount, captureCount;
    if (ma_context_get_devices(&context, &playbackInfos, &playbackCount, &captureInfos, &captureCount) != MA_SUCCESS) {
        printf("오디오 장치 목록을 읽지 못했습니다.\n");
        return 1;
    }
    print_devices("입력 장치", captureInfos, captureCount);
    print_devices("출력 장치", playbackInfos, playbackCount);
    if (listOnly) return 0;

    const int inIndex = inSpec ? find_device(captureInfos, captureCount, inSpec)
                               : guess_guitar_input(captureInfos, captureCount);
    const int outIndex = outSpec ? find_device(playbackInfos, playbackCount, outSpec)
                                 : default_index(playbackInfos, playbackCount);
    if (inIndex < 0) {
        printf("\n입력 장치를 찾지 못했습니다. iRig를 꽂은 USB 오디오 장치가 위 목록에 있는지 확인하세요.\n");
        return 1;
    }
    if (outIndex < 0) {
        printf("\n출력 장치를 찾지 못했습니다.\n");
        return 1;
    }

    state.targetFrames = (LONG)bufferMs * SAMPLE_RATE / 1000;
    state.priming = 1;
    state.targetGain = muted ? 0.0f : powf(10.0f, gainDb / 20.0f);

    ma_device_config captureConfig = ma_device_config_init(ma_device_type_capture);
    captureConfig.capture.pDeviceID = &captureInfos[inIndex].id;
    captureConfig.capture.format = ma_format_f32;
    captureConfig.capture.channels = 1;
    captureConfig.capture.shareMode = ma_share_mode_shared;
    captureConfig.sampleRate = SAMPLE_RATE;
    captureConfig.periodSizeInMilliseconds = (ma_uint32)periodMs;
    captureConfig.performanceProfile = ma_performance_profile_low_latency;
    captureConfig.wasapi.usage = ma_wasapi_usage_pro_audio;
    captureConfig.dataCallback = capture_callback;
    captureConfig.pUserData = &state;

    ma_device_config playbackConfig = ma_device_config_init(ma_device_type_playback);
    playbackConfig.playback.pDeviceID = &playbackInfos[outIndex].id;
    playbackConfig.playback.format = ma_format_f32;
    playbackConfig.playback.channels = OUT_CHANNELS;
    playbackConfig.playback.shareMode = ma_share_mode_shared;
    playbackConfig.sampleRate = SAMPLE_RATE;
    playbackConfig.periodSizeInMilliseconds = (ma_uint32)periodMs;
    playbackConfig.performanceProfile = ma_performance_profile_low_latency;
    playbackConfig.wasapi.usage = ma_wasapi_usage_pro_audio;
    playbackConfig.dataCallback = playback_callback;
    playbackConfig.pUserData = &state;

    const char* micHint = "Windows 설정 > 개인 정보 및 보안 > 마이크에서 데스크톱 앱 접근이 켜져 있는지 확인하세요.";
    ma_wasapi_raw_capture_enabled = rawCapture;
    ma_device captureDevice;
    ma_device playbackDevice;
    ma_result result = ma_device_init(&context, &captureConfig, &captureDevice);
    if (result != MA_SUCCESS) {
        printf("\n입력 장치를 열지 못했습니다: %s\n%s\n", ma_result_description(result), micHint);
        return 1;
    }
    result = ma_device_init(&context, &playbackConfig, &playbackDevice);
    if (result != MA_SUCCESS) {
        printf("\n출력 장치를 열지 못했습니다: %s\n", ma_result_description(result));
        ma_device_uninit(&captureDevice);
        return 1;
    }

    printf("\n입력: %s\n출력: %s\n", captureInfos[inIndex].name, playbackInfos[outIndex].name);
    printf("장치 버퍼: 입력 %u프레임 @ %uHz, 출력 %u프레임 @ %uHz, 대기 버퍼 %dms\n",
           captureDevice.capture.internalPeriodSizeInFrames, captureDevice.capture.internalSampleRate,
           playbackDevice.playback.internalPeriodSizeInFrames, playbackDevice.playback.internalSampleRate,
           bufferMs);
    if (!rawCapture) printf("입력 처리: Windows 마이크 처리를 거친 신호 (--processed)\n");
    else if (ma_wasapi_raw_capture_result == 0) printf("입력 처리: 원신호 (Windows 마이크 음성 처리 우회)\n");
    else printf("입력 처리: 원신호 모드를 켜지 못했습니다 (0x%08lX). Windows 처리를 거친 신호입니다.\n",
                (unsigned long)ma_wasapi_raw_capture_result);

    if (ma_device_start(&captureDevice) != MA_SUCCESS || ma_device_start(&playbackDevice) != MA_SUCCESS) {
        printf("모니터링을 시작하지 못했습니다.\n");
        ma_device_uninit(&playbackDevice);
        ma_device_uninit(&captureDevice);
        return 1;
    }
    printf("모니터링 중입니다. 기타를 쳐 보세요.  [+/-] 게인  [m] 음소거  [q] 종료\n");

    const ULONGLONG startedAt = GetTickCount64();
    float maxPeak = 0.0f;
    LONG minFill = RING_FRAMES, maxFill = 0;
    double fillSum = 0.0;
    long fillSamples = 0;
    int ticks = 0;
    int running = 1;
    // 입력 원신호를 파일로 남긴다(오디오 콜백 밖에서 링 버퍼를 따라 읽는다). 끊김 원인을 가릴 때 쓴다.
    FILE* take = open_take_file();
    LONG takeRead = state.writePos;
    long takeFrames = 0;
    static float takeChunk[RING_FRAMES];
    while (running) {
        Sleep(20);
        if (take != NULL && takeFrames < TAKE_MAX_FRAMES) {
            const LONG w = state.writePos;
            LONG n = w - takeRead;
            if (n > RING_FRAMES) { takeRead = w - RING_FRAMES; n = RING_FRAMES; }
            for (LONG i = 0; i < n; i++) takeChunk[i] = state.ring[(takeRead + i) & RING_MASK];
            fwrite(takeChunk, sizeof(float), (size_t)n, take);
            fflush(take);
            takeRead = w;
            takeFrames += n;
        }
        const LONG fill = state.fillFrames;
        if (GetTickCount64() - startedAt > 500) {  // 시작 직후 버퍼가 차는 구간은 통계에서 뺀다.
            if (fill < minFill) minFill = fill;
            if (fill > maxFill) maxFill = fill;
            fillSum += fill;
            fillSamples++;
        }
        if (++ticks % 4 == 0) {
            const float peak = state.inPeak;
            state.inPeak = 0.0f;
            if (peak > maxPeak) maxPeak = peak;
            print_meter(peak, gainDb, muted, InterlockedExchange(&state.clipped, 0), state.underruns,
                        fill * 1000.0f / SAMPLE_RATE);
        }

        while (_kbhit()) {
            const int key = _getch();
            if (key == 'q' || key == 'Q' || key == 27) running = 0;
            else if (key == '+' || key == '=') gainDb = gainDb + 1.0f > 24.0f ? 24.0f : gainDb + 1.0f;
            else if (key == '-' || key == '_') gainDb -= 1.0f;
            else if (key == 'm' || key == 'M') muted = !muted;
            state.targetGain = muted ? 0.0f : powf(10.0f, gainDb / 20.0f);
        }
        if (!ma_device_is_started(&captureDevice) || !ma_device_is_started(&playbackDevice)) {
            printf("\n오디오 장치 연결이 끊겼습니다. 다시 꽂은 뒤 프로그램을 다시 실행하세요.\n");
            running = 0;
        }
        if (seconds > 0 && GetTickCount64() - startedAt >= (ULONGLONG)seconds * 1000) running = 0;
    }

    ma_device_uninit(&playbackDevice);
    ma_device_uninit(&captureDevice);
    ma_context_uninit(&context);
    if (take != NULL) close_take_file(take, takeFrames);
    printf("\n종료했습니다. 최대 입력 %.1f dB | 끊김 %ld회, 건너뜀 %ld회 | 출력 콜백 %ld프레임\n",
           maxPeak > 0.00001f ? 20.0f * log10f(maxPeak) : -100.0f, state.underruns, state.overruns,
           state.playbackCallbackFrames);
    if (fillSamples > 0) {
        printf("대기 버퍼 잔량: 최소 %.1f / 평균 %.1f / 최대 %.1f ms\n", minFill * 1000.0 / SAMPLE_RATE,
               fillSum / fillSamples * 1000.0 / SAMPLE_RATE, maxFill * 1000.0 / SAMPLE_RATE);
    }
    return 0;
}
