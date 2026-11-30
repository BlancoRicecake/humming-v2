// SoundLab 엔진(FastAPI, Humming V2/backend) 호출 클라이언트.
// 개발 중에는 로컬 dev 머신(LAN)에 연결. 실기기는 --dart-define 로 URL 주입:
//   flutter run --dart-define=ENGINE_URL=http://192.168.0.x:8000
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';

class EngineConfig {
  // 운영 도메인 기본값 (api.hum-track.com, 배포 라이브). 릴리스 빌드는 override 없이
  // 이 기본값을 그대로 사용. 로컬 dev 빌드만 LAN IP 로 override:
  //   flutter run --dart-define=ENGINE_URL=http://192.168.0.x:8000
  static const baseUrl = String.fromEnvironment(
    'ENGINE_URL',
    defaultValue: 'https://api.hum-track.com',
  );
}

class AssistResult {
  AssistResult(
    this.notes,
    this.detectedKey,
    this.assistAppliedCount,
    this.keyCandidates,
  );
  final List<Note> notes;
  final DetectedKey? detectedKey;
  final int assistAppliedCount;
  final List<KeyCandidate> keyCandidates;
}

class EngineApiException implements Exception {
  const EngineApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class EngineApi {
  EngineApi({String? baseUrl})
    : _dio = Dio(
        BaseOptions(
          baseUrl: baseUrl ?? EngineConfig.baseUrl,
          connectTimeout: const Duration(seconds: 8),
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 90),
        ),
      ) {
    debugPrint('[engine] baseUrl=${_dio.options.baseUrl}');
    // ops-001: every client carries the sign-in token when there is one (the
    // server puts a Pro account's analysis ahead; until now only the shared
    // client did, and hum → notes, autotune and effects went out without it)
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final provider = tokenProvider;
          if (provider != null && !options.headers.containsKey('Authorization')) {
            try {
              final token = await provider();
              if (token != null && token.isNotEmpty) options.headers['Authorization'] = 'Bearer $token';
            } catch (_) {
              // no token: the request goes out signed out, as before
            }
          }
          handler.next(options);
        },
      ),
    );
    _dio.interceptors.add(
      LogInterceptor(
        request: true,
        requestHeader: false,
        requestBody: false,
        responseHeader: false,
        responseBody: false,
        error: true,
        logPrint: (o) => debugPrint('[dio] $o'),
      ),
    );
  }
  final Dio _dio;

  /// The signed-in account's access token, or null (set once at start-up;
  /// null in tests: no request carries a token).
  static Future<String?> Function()? tokenProvider;

  /// 외부 서비스(IapService.configureVerify 등) 가 같은 백엔드를 공유할 때 사용.
  Dio get dio => _dio;

  Future<bool> health() async {
    try {
      final r = await _dio.get('/health');
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// 런타임 사운드폰트 카탈로그 매니페스트 (앱 재출시 없이 추가되는 악기들).
  /// 호출부는 SoundfontEntry 로 매핑 — 여기서는 raw map 리스트만 반환해
  /// engine_api 가 looptap 모델에 의존하지 않게 한다.
  Future<List<T>> _catalogRaw<T>(T Function(Map<String, dynamic>) map) async {
    final r = await _dio.get<List<dynamic>>('/soundfonts');
    return (r.data ?? [])
        .map((e) => map((e as Map).cast<String, dynamic>()))
        .toList();
  }

  /// 사운드폰트 카탈로그 — [fromJson] 으로 각 행을 매핑해 반환.
  Future<List<T>> soundfontCatalogMapped<T>(
    T Function(Map<String, dynamic>) fromJson,
  ) => _catalogRaw(fromJson);

  /// 사운드폰트 SF2 파일을 [savePath] 로 **스트리밍 다운로드**(디스크로 직접 흘려보내
  /// 메모리에 통째로 올리지 않음 — 수백 MB 폰트 OOM 방지). [onProgress] 는
  /// (받은 바이트, 전체 바이트); 전체를 모르면 total <= 0. 대용량 대비 receiveTimeout
  /// 을 이 호출만 길게 잡는다.
  ///
  /// **이어받기**: [savePath] 에 파일이 이미 있으면 그 크기부터 `Range` 로 요청해
  /// append 한다 (300MB 폰트가 90% 에서 끊겼을 때 처음부터 다시 받지 않도록 —
  /// audit A16b). 서버가 206 이 아닌 200 으로 답하면(Range 미지원) 파일을 비우고
  /// 처음부터 받는다. [expectedBytes] 를 주면 이미 다 받은 파일은 요청 없이 반환.
  Future<void> downloadSoundfontToFile(
    String id,
    String savePath, {
    void Function(int received, int total)? onProgress,
    int expectedBytes = 0,
  }) async {
    final target = File(savePath);
    var start = 0;
    if (await target.exists()) {
      start = await target.length();
      // 이미 완전한 파일 — 서버를 부르지 않는다.
      if (expectedBytes > 0 && start == expectedBytes) {
        onProgress?.call(start, expectedBytes);
        return;
      }
      if (expectedBytes > 0 && start > expectedBytes) {
        await target.delete();
        start = 0;
      }
    }

    final r = await _dio.get<ResponseBody>(
      '/soundfonts/$id',
      options: Options(
        responseType: ResponseType.stream,
        receiveTimeout: const Duration(minutes: 20),
        headers: start > 0 ? {'range': 'bytes=$start-'} : null,
        // 416 = 서버 파일이 더 짧다(교체됐다) → 아래에서 처음부터 다시.
        validateStatus: (s) => s != null && (s == 200 || s == 206 || s == 416),
      ),
    );

    if (r.statusCode == 416) {
      if (start == 0) {
        throw StateError('Soundfont server rejected a fresh download');
      }
      if (await target.exists()) await target.delete();
      return downloadSoundfontToFile(
        id,
        savePath,
        onProgress: onProgress,
        expectedBytes: expectedBytes,
      );
    }
    // 206 이면 이어쓰기, 200 이면 서버가 Range 를 무시한 것이므로 처음부터.
    final resuming = r.statusCode == 206 && start > 0;
    if (!resuming) start = 0;

    final total = _totalBytesOf(r, fallback: expectedBytes, from: start);
    final sink = target.openWrite(
      mode: resuming ? FileMode.writeOnlyAppend : FileMode.writeOnly,
    );
    var received = start;
    try {
      await for (final chunk in r.data!.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  /// 전체 크기 추정: `Content-Range: bytes a-b/TOTAL` → TOTAL,
  /// 아니면 Content-Length + 이미 받은 [from], 아니면 [fallback].
  int _totalBytesOf(
    Response<dynamic> r, {
    required int fallback,
    required int from,
  }) {
    final cr = r.headers.value('content-range');
    if (cr != null) {
      final slash = cr.lastIndexOf('/');
      if (slash >= 0) {
        final t = int.tryParse(cr.substring(slash + 1).trim());
        if (t != null && t > 0) return t;
      }
    }
    final cl = int.tryParse(r.headers.value('content-length') ?? '');
    if (cl != null && cl > 0) return cl + from;
    return fallback;
  }

  /// 녹음 파일 경로 → 분석 결과(notes, 추천 key, 보정 개수 …).
  /// 컨테이너는 Opus(.caf/.ogg) 또는 AAC(.m4a). 서버 ffmpeg pipe 가 magic bytes 로 판별 — filename 무시.
  Future<AnalyzeResponse> analyze(
    String wavPath,
    AnalyzeOptions options, {
    CancelToken? cancelToken,
  }) async {
    final form = FormData.fromMap({
      'audio': await MultipartFile.fromFile(wavPath, filename: 'input.opus'),
      'options': jsonEncode(options.toJson()),
    });
    final r = await _dio.post<Map<String, dynamic>>(
      '/analyze',
      data: form,
      cancelToken: cancelToken,
    );
    return AnalyzeResponse.fromJson(r.data!);
  }

  /// 보컬 — 악기 변환 없이 목소리 그대로. 가벼운 정리된 WAV bytes + 표시용 파형 peaks + 길이.
  /// 입력 컨테이너는 Opus(.caf/.ogg)/AAC(.m4a). 서버는 magic bytes 로 판별.
  Future<({Uint8List wav, List<double> peaks, double duration})> processVocal(
    String wavPath,
  ) async {
    final form = FormData.fromMap({
      'audio': await MultipartFile.fromFile(wavPath, filename: 'vocal.opus'),
      'denoise': '1',
    });
    final r = await _dio.post<Map<String, dynamic>>(
      '/process_vocal',
      data: form,
    );
    final j = r.data!;
    return (
      wav: base64Decode(j['audio_b64'] as String),
      peaks:
          ((j['peaks'] ?? []) as List)
              .map((e) => (e as num).toDouble())
              .toList(),
      duration: (j['duration'] as num?)?.toDouble() ?? 0,
    );
  }

  /// 보컬 오토튠 — WORLD 보코더로 곡의 키/스케일에 피치 보정 (백엔드 /autotune).
  /// 반환 형식은 [processVocal] 과 동일: 보정된 WAV bytes + 표시용 peaks + 길이.
  Future<({Uint8List wav, List<double> peaks, double duration})> autotuneVocal(
    String path, {
    required String keyTonic,
    required String scale,
    double strength = 1.0,
    double retuneMs = 80,
  }) async => _autotuneVocal(
    await MultipartFile.fromFile(path, filename: 'vocal.wav'),
    keyTonic: keyTonic,
    scale: scale,
    strength: strength,
    retuneMs: retuneMs,
  );

  Future<({Uint8List wav, List<double> peaks, double duration})>
  autotuneVocalBytes(
    Uint8List audio, {
    required String keyTonic,
    required String scale,
    double strength = 1.0,
    double retuneMs = 80,
  }) => _autotuneVocal(
    MultipartFile.fromBytes(audio, filename: 'vocal.wav'),
    keyTonic: keyTonic,
    scale: scale,
    strength: strength,
    retuneMs: retuneMs,
  );

  Future<({Uint8List wav, List<double> peaks, double duration})> _autotuneVocal(
    MultipartFile audio, {
    required String keyTonic,
    required String scale,
    required double strength,
    required double retuneMs,
  }) async {
    final form = FormData.fromMap({
      'audio': audio,
      'key': keyTonic,
      'scale': scale,
      'strength': '$strength',
      'retune_ms': '$retuneMs',
      'denoise': '1',
    });
    late final Response<Map<String, dynamic>> r;
    try {
      r = await _dio.post<Map<String, dynamic>>('/autotune', data: form);
    } on DioException catch (e) {
      throw EngineApiException(_errorDetail(e) ?? 'Autotune failed');
    }
    final j = r.data!;
    return (
      wav: base64Decode(j['audio_b64'] as String),
      peaks:
          ((j['peaks'] ?? []) as List)
              .map((e) => (e as num).toDouble())
              .toList(),
      duration: (j['duration'] as num?)?.toDouble() ?? 0,
    );
  }

  /// 보컬 사운드 가공 — eq/reverb/comp/delay/stretch/pitch 한 가지를 적용
  /// (백엔드 /process_fx). [fxType]은 이펙트 이름, [params]는 이펙트별 파라미터.
  /// 반환 형식은 [processVocal]·[autotuneVocal] 과 동일.
  Future<({Uint8List wav, List<double> peaks, double duration})> processFx(
    String path, {
    required String fxType,
    Map<String, dynamic> params = const {},
  }) async => _processFx(
    await MultipartFile.fromFile(path, filename: 'vocal.wav'),
    fxType: fxType,
    params: params,
  );

  Future<({Uint8List wav, List<double> peaks, double duration})> processFxBytes(
    Uint8List audio, {
    required String fxType,
    Map<String, dynamic> params = const {},
  }) => _processFx(
    MultipartFile.fromBytes(audio, filename: 'vocal.wav'),
    fxType: fxType,
    params: params,
  );

  Future<({Uint8List wav, List<double> peaks, double duration})> _processFx(
    MultipartFile audio, {
    required String fxType,
    required Map<String, dynamic> params,
  }) async {
    final form = FormData.fromMap({
      'audio': audio,
      'fx_type': fxType,
      'params': jsonEncode(params),
    });
    late final Response<Map<String, dynamic>> r;
    try {
      r = await _dio.post<Map<String, dynamic>>('/process_fx', data: form);
    } on DioException catch (e) {
      throw EngineApiException(_errorDetail(e) ?? 'Sound processing failed');
    }
    final j = r.data!;
    return (
      wav: base64Decode(j['audio_b64'] as String),
      peaks:
          ((j['peaks'] ?? []) as List)
              .map((e) => (e as num).toDouble())
              .toList(),
      duration: (j['duration'] as num?)?.toDouble() ?? 0,
    );
  }

  String? _errorDetail(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['detail'] != null) return '${data['detail']}';
    if (data is String && data.trim().isNotEmpty) return data;
    return e.message;
  }

  /// 이미 분석된 notes 에 키/어시스턴트만 빠르게 재적용 (pYIN 재실행 없음).
  Future<AssistResult> assist(List<Note> notes, AnalyzeOptions options) async {
    final r = await _dio.post<Map<String, dynamic>>(
      '/assist',
      data: {
        'notes': notes.map((n) => n.toJson()).toList(),
        'options': options.toJson(),
      },
    );
    final j = r.data!;
    return AssistResult(
      ((j['notes'] ?? []) as List)
          .map((e) => Note.fromJson(e as Map<String, dynamic>))
          .toList(),
      j['detected_key'] == null
          ? null
          : DetectedKey.fromJson(j['detected_key'] as Map<String, dynamic>),
      (j['assist_applied_count'] as num?)?.toInt() ?? 0,
      ((j['key_candidates'] ?? []) as List)
          .map((e) => KeyCandidate.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  /// 단음 미리듣기용 — pitch 1개를 짧은 길이(기본 0.5s)로 렌더해 WAV bytes 반환.
  /// @deprecated 6-3 이후 온디바이스 합성(`SynthEngine`)으로 대체됨. 호환을 위해 잠시 유지.
  @Deprecated(
    'Use SynthEngine().playNote — backend round-trip removed in task 6-3',
  )
  Future<Uint8List> previewNote(
    int pitch, {
    int program = 0,
    double duration = 0.5,
    int velocity = 100,
  }) async {
    final note = Note(
      start: 0,
      end: duration,
      duration: duration,
      pitch: pitch,
      pitchRaw: pitch.toDouble(),
      pitchHz: 0, // 백엔드는 pitch(MIDI) 로 합성. Hz 는 미리듣기 페이로드에 불필요.
      velocity: velocity,
      confidence: 1.0,
      voicedRatio: 1.0,
      kind: 'pitched',
      pitchOriginal: pitch,
      assisted: false,
      candidates: const [],
      source: 'user',
      inKey: true,
      correctionCents: 0,
    );
    return renderAudio([note], program: program);
  }

  /// notes → SoundFont 렌더 WAV bytes (program = GM 악기 번호).
  ///
  /// 역할: **Task 6-6 (2026-05-31) 기준 일상 재생 경로에서 호출되지 않음**.
  /// 단음 미리듣기·트랙 재생은 모두 온디바이스 `SynthEngine` / `SynthPlayer` 가
  /// 처리하며 (커밋 `6de9bec`), 모바일 코드에서 살아있는 호출처는 사실상
  /// 없음 (`previewNote` 가 호환 보조용으로만 호출). 호환 + 회귀 검증용으로
  /// 보존하나 신규 호출처 금지.
  @Deprecated(
    'On-device SynthEngine replaces /render_audio playback (task 6-6). '
    'Kept for backward-compat only — do not add new call sites.',
  )
  Future<Uint8List> renderAudio(List<Note> notes, {int program = 0}) async {
    final r = await _dio.post<List<int>>(
      '/render_audio',
      data: {
        'notes': notes.map((n) => n.toJson()).toList(),
        'program': program,
      },
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(r.data!);
  }

  /// 여러 트랙을 하나로 믹스 렌더 → WAV bytes.
  ///
  /// 역할: **Task 6-6 (2026-05-31) 기준 WAV export(공유) 전용**.
  /// 모바일 재생(▶, 인라인 녹음 모니터링)은 `SynthPlayer` 로 온디바이스 합성
  /// (커밋 `6de9bec`). 현재 살아있는 호출처는 `ProjectStore.exportMixWav()`
  /// → `sheets.dart` 의 `_exportFile(midi: false)` 뿐.
  /// 향후 export 도 온디바이스 PCM bounce 로 옮기면 deprecate 가능.
  Future<Uint8List> renderMix(
    List<({List<Note> notes, int program})> tracks,
  ) async {
    final r = await _dio.post<List<int>>(
      '/render_mix',
      data: {
        'tracks':
            tracks
                .map(
                  (t) => {
                    'notes': t.notes.map((n) => n.toJson()).toList(),
                    'program': t.program,
                  },
                )
                .toList(),
      },
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(r.data!);
  }

  /// notes → .mid bytes (단일 트랙).
  Future<Uint8List> exportMidi(
    List<Note> notes, {
    int program = 0,
    double tempoBpm = 120,
  }) async {
    final r = await _dio.post<List<int>>(
      '/export_midi',
      data: {
        'notes': notes.map((n) => n.toJson()).toList(),
        'program': program,
        'tempo_bpm': tempoBpm,
      },
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(r.data!);
  }

  /// 여러 트랙을 한 .mid 로 export — 각 트랙이 별도 MidiTrack + channel.
  Future<Uint8List> exportMidiMix(
    List<({List<Note> notes, int program, int channel})> tracks, {
    double tempoBpm = 120,
  }) async {
    final r = await _dio.post<List<int>>(
      '/export_midi',
      data: {
        'tempo_bpm': tempoBpm,
        'tracks':
            tracks
                .map(
                  (t) => {
                    'notes': t.notes.map((n) => n.toJson()).toList(),
                    'program': t.program,
                    'channel': t.channel,
                  },
                )
                .toList(),
      },
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(r.data!);
  }
}
