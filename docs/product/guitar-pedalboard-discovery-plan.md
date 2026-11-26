# 험트랙 데스크톱 기타 페달보드 탑재 설계

2026-11-23 개정 · 제품 설계안 · Windows 우선 검증, macOS 후속 검증

험트랙의 곡 편집기에서 기타 트랙을 추가한다. 일렉기타를 PC에 연결하고 유선 이어폰으로 내가 만든 페달보드의 소리를 들으며 연주한다. 녹음을 마치면 방금 연주한 테이크가 곡의 해당 위치에 놓이고, 곡을 다시 열어도 같은 소리로 재생된다. 외장 이펙터나 박스형 오디오 인터페이스 없이 이 과정을 마치는 것이 제품 목표다. 첫 기준 장비는 현재 보유한 iRig와 USB-C 변환 잭이다.

## 1. 기타 연결에서 확인할 범위

| 연결 | 현재 증거 | 다음 검증 |
|---|---|---|
| 기타 → PC 내장 `LINE IN` | ASUS PRIME H810M-A의 후면 라인 입력은 하드웨어 이펙터의 헤드폰 출력을 받았다. 앞선 기타 직결 시도는 0%였고, 당시 변환 케이블의 배선과 정상 동작은 따로 검증하지 않았다. | 변환 장치까지 빼는 사용 조건이다. 정상 케이블로 원음 레벨, 잡음, 고음 손실을 다시 확인한다. macOS는 모델별 실제 아날로그 입력 유무를 확인한다. |
| 기타 → iRig → USB-C 변환 잭 → PC | `AC200D`와 `AB13X USB Audio`에서 입력을 확인했다. PC에서 작은 소리·잡음·음색 이상이 보고됐다. AC200D 입력과 Realtek 출력 조합에서는 마스터 클리핑도 관찰됐다. | 먼저 AC200D 입력과 같은 장치의 출력(iRig 이어폰 단자)을 선택해 원음, 효과음, 실제 왕복 지연을 비교한다. 공유 모드에서 관찰한 약 37ms는 당시 다른 출력 경로의 앱 추정값이다. |
| 기타 → 기타용 USB 입력 케이블 → PC | Rocksmith Real Tone Cable은 Windows에서 녹음 장치로 인식되는 제조사 사례다. 우리 PC와 Mac에서는 미검증이다. | 기존 조합이 Mac에서 실패하거나 연결 단계를 줄일 필요가 있을 때 비교한다. 제품별 지원과 지연은 실측한다. |

기타의 아날로그 신호를 디지털로 바꾸는 회로는 PC 내부 또는 연결 장치에 필요하다. 내장 `LINE IN`은 실험 옵션이다. 소스 레벨·임피던스와 장치 조합에 따라 결과가 달라지므로, 제품 지원 문구는 통과한 연결 조합에 한정한다. [ASUS 매뉴얼](https://dlcdnets.asus.com/pub/ASUS/mb/LGA1851/PRIME_H810M-A/E25268_PRIME_H810M-A_WIFI_PRIME_H810M-A_EM_WEB.pdf?model=PRIME+H810M-A#page=20) · [Audacity 기타 연결 안내](https://manual.audacityteam.org/man/connecting_an_instrument.html) · [Focusrite 악기 입력 안내](https://support.focusrite.com/hc/en-gb/articles/26461050960658-I-m-getting-little-or-no-signal-from-my-guitar-instrument-level-equipment) · [Ubisoft USB 기타 케이블 안내](https://www.ubisoft.com/en-us/game/rocksmith/plus/news-updates/65jASid3d5aWbcCcljkLC9/rocksmith-2014-pc-configuration-and-faq) · [Apple Mac 입력 안내](https://support.apple.com/en-nz/guide/mac-help/mchlp2567/27/mac/27)

## 2. 경쟁 제품 목록과 체험 순서

아래 제품은 공식 제품 페이지, 매뉴얼 또는 저장소를 확인했다. 제품별로 직접 연주하며 확인한 결과는 아직 없다. 표의 형태는 비교에 사용할 실행 방식이다.

| 순서 | 제품 | 형태 | 직접 해볼 작업 |
|---|---|---|---|
| 1 | [MOD Desktop](https://mod.audio/desktop/) | 무료 오픈소스 베타, Windows·Mac 단독 실행/플러그인 | 페달 배치와 케이블 연결, 병렬 분기, 연결을 잘못했을 때 복구 |
| 1 | [BIAS X](https://www.positivegrid.com/pages/bias-x) | 상용, 14일 체험, Windows·Mac 단독 실행/플러그인 | 페달 순서 변경, 수동 노브 조절, 프리셋에서 출발해 자기 보드 만들기 |
| 1 | [AmpliTube 5 CS](https://ikmultimedia.com/products/amplitube5cs/?pkey=amplitube-5-cs) | 무료판, Windows·Mac 단독 실행/플러그인 | 스톰프·앰프·캐비닛을 고르고 단독 실행형 2트랙 녹음까지 완료 |
| 1 | [Guitar Rig 7 Player](https://www.native-instruments.com/products/guitar-rig-player) · [Signal Path](https://docs.native-instruments.com/online-guides/guitar-rig-manual/en/signal-path) | 무료판, Windows·Mac 단독 실행/플러그인 | 세로 랙의 순서와 켜짐 상태를 읽는 속도, 프리셋에서 효과 제거·추가 |
| 1 | [ChowDSP BYOD](https://github.com/Chowdhury-DSP/BYOD) | 오픈소스, Windows·Mac 플러그인으로 비교 | 효과 모듈을 연결해 드라이브를 만들고 순서를 바꿔 듣기 |
| 2 | [Logic Pro Pedalboard](https://support.apple.com/guide/logicpro/pedalboard-overview-lgcef14a2681/mac) | macOS DAW 내장 | 페달 자체에서 조절할 때와 상세 패널을 열 때의 차이, 보드 순서·분기 표현 |
| 2 | [Kuassa Amplifikation 360](https://www.kuassa.com/products/amplifikation-360/) | Windows·Mac 단독 실행/플러그인 | 앰프와 페달을 하나의 보드로 조합하고 라이브 조작 동선 비교 |
| 2 | [Overloud TH-U](https://www.overloud.com/products/th-u-v1) · [지원 형식](https://overloud.com/products/th-u-v1/compatibility) | 상용, Windows·Mac 단독 실행/플러그인 | 앰프·캐비닛·효과 교체 후 신호 흐름과 프리셋 상태가 얼마나 잘 보이는지 평가 |
| 2 | [Line 6 Helix Native](https://kb.line6.com/helix-native-faq) | 상용, Windows·Mac DAW 플러그인 | 블록과 분기 경로 표시, DAW와 하드웨어 사이 프리셋 교환 방식 |
| 2 | [BIAS FX 2](https://help.positivegrid.com/hc/en-us/articles/360025136732-Full-Product-Tour-for-BIAS-FX-2) | 상용, Windows·Mac 단독 실행/플러그인 | BIAS X와 비교해 페달 외형, 프리셋 탐색, 체인 편집의 변화 확인 |
| 2 | [Neural DSP Archetype](https://neuraldsp.com/getting-started/downloading-installing-and-activating-plugins) | 상용, Windows·Mac 단독 실행/플러그인, 14일 체험 | 한 앰프 계열에 집중한 구성, 클린에서 하이게인까지의 연주 반응 |
| 2 | [TONEX 2 CS](https://ikmultimedia.com/products/tonex?p=freesoftware) | 무료판, 단독 실행/플러그인 | 앰프·페달 캡처 탐색, 레벨 맞춤, 커뮤니티 프리셋 불러오기 |
| 2 | [TONE3000](https://www.tone3000.com/guides/tone3000-plugin) | 무료 NAM A2 플레이어, 단독 실행/플러그인 | 캡처와 캐비닛 IR 조합, 체인 저장과 공개 라이브러리 탐색 |
| 3 | [Neural Amp Modeler](https://github.com/sdatkinson/NeuralAmpModelerPlugin) | 소스 공개, Windows·Mac 플러그인으로 비교 | 같은 원음을 녹음해 캡처 모델을 바꿔 듣고 CPU 사용량 비교 |
| 3 | [Guitarix](https://guitarix.org/) | 오픈소스, Linux 중심 | 앰프와 효과 랙 구성 및 공개 데모 검토 |
| 3 | [BandLab Studio](https://help.bandlab.com/hc/en-us/articles/115002945233-Monitoring-your-Recording) | 웹·모바일 | 입력 선택부터 모니터링·녹음까지 입문자 흐름과 브라우저 지연 비교 |
| 3 | [Rocksmith+](https://www.ubisoft.com/en-gb/game/rocksmith/plus) | PC 기타 연결·연습 서비스 | 기타 연결 방식 선택, 입력이 없을 때 안내, 첫 소리까지의 단계 비교 |
| 기준 | [REAPER](https://www.reaper.fm/about.php) | Windows·Mac DAW | 현재 검증한 구성으로 입력·모니터링·녹음의 기준 데이터 확보 |

경쟁 제품은 보드 편집 동작을 비교할 때 참고한다. 같은 연주 구절로 페달 추가, 순서 변경, 개별 바이패스, 보드 복원을 비교할 수 있다. 험트랙의 출시 판정은 자체 앱에서 진행한다.

시연 기록 한 줄에 `제품/버전 · OS · 입력/출력 · 첫 소리까지 시간과 클릭 수 · 보드 편집 막힌 지점 · 원음/효과음 저장 방식 · 샘플레이트/버퍼 · 지연 측정 방식 · 잡음/끊김 · 재연결 결과 · 화면과 짧은 음원`을 남긴다. 공식 문서에 적힌 기능, 직접 본 동작, 빌드에 반영할 결정을 구분한다. 체험판 설치·계정 조건은 시연 전에 확인한다.

## 3. 페달보드 제품 흐름

사진에서 가져올 요소는 각 페달의 개성, 손이 가는 노브와 풋스위치, 페달을 하나씩 올려 나만의 보드가 완성되는 경험이다. 기존 브랜드 로고나 페달 외형을 그대로 옮길 필요는 없다. 첫 화면은 **입력 → 페달 → 앰프/캐비닛 → 출력** 순서가 보이는 한 줄 보드로 시작한다. 사진처럼 여러 줄을 배치하는 화면과 자유 배선은 분기 사용성이 검증되면 확장한다.

- 처음 연결하면 입력·출력을 따로 고르고 기타를 쳐서 입력 미터를 본다. `장치 없음`, `장치는 연결됨·신호 없음`, `입력 클리핑`, `출력 없음`을 서로 다르게 안내한다. Windows에서 `AB13X`처럼 제조사명이 드러나지 않는 장치도 선택할 수 있다.
- 빈 보드에서 페달을 하나 추가하거나 기본 프리셋을 연다. 각 페달은 이름, 대표 노브, 바이패스 스위치, 켜짐 상태를 표시한다. 드래그와 키보드 모두로 순서를 바꿀 수 있고, 화면에서 바뀐 순서가 실제 소리에도 적용된다.
- 기본 효과는 드라이브·딜레이·리버브로 시작한다. 앰프와 캐비닛은 각각 기본 모델 하나로 기타 톤을 확인한다. 보드 전체 바이패스로 같은 연주를 비교하고, 로컬 프리셋으로 본인 보드를 다시 연다.
- 녹음할 때 **이펙트 전 원음**과 **보드를 거친 소리**를 이해하기 쉬운 이름으로 제공한다. 재연결 중엔 출력이 갑자기 커지지 않게 하고, 녹음이 중단되면 어디까지 저장됐는지 알려준다.

편집기 진입점은 `트랙 추가 → 기타`로 제안한다. 트랙의 `페달보드`를 열면 보드와 입력 미터가 함께 보인다. 처음에는 출력이 음소거 상태다. 사용자가 표시된 장치명을 보고 `이어폰으로 듣기`를 눌러 낮은 음량부터 올린다. 입력은 보이는데 출력이 들리지 않을 때에는 출력 미터와 선택한 장치명을 함께 표시한다. 듣기 음량과 녹음 레벨은 별도로 다룬다. USB 분리, 출력 경로 변경, 절전 복귀 때에는 즉시 음소거하고 다시 선택한 장치로만 듣기를 재개한다. 기존 험트랙 테마와 키보드·포커스 규칙을 따른다.

## 4. 기술과 인프라 선택 실험

같은 작은 페달 체인으로 비교한다. Windows는 WASAPI 공유 모드, Mac은 Core Audio에서 시작한다. 별도 USB 입력과 내장 출력이 서로 다른 클록을 쓸 수 있으므로, 몇 초 동안 소리가 나오는지와 장시간 드리프트가 없는지를 따로 본다. 드라이버가 지원하는 버퍼를 조회하고 실제 안정적인 설정을 기록한다. [Microsoft 저지연 오디오](https://learn.microsoft.com/en-us/windows-hardware/drivers/audio/low-latency-audio) · [Apple Core Audio](https://developer.apple.com/library/archive/documentation/MusicAudio/Conceptual/CoreAudioOverview/WhatisCoreAudio/WhatisCoreAudio.html)

| 후보 | 이 프로젝트에서의 강점 | 먼저 확인할 것 |
|---|---|---|
| **C++ / CMake + miniaudio + Flutter/Dart** | WASAPI·Core Audio 입출력이 있는 작은 네이티브 코어와, 험트랙과 같은 계열의 UI를 조합한다. 첫 검증 후보. | 별도 장치로 동시 입력·출력, 재연결과 클록 드리프트, Flutter와 네이티브 제어 연결, 제품에서 재사용할 수 있는지. [miniaudio](https://miniaud.io/docs/manual/) · [Flutter 데스크톱](https://docs.flutter.dev/platform-integration/desktop) |
| **C++ / CMake + JUCE** | 데스크톱 오디오 장치·DSP·UI를 한 생태계에서 다룰 수 있고 나중에 DAW 플러그인 검토가 쉬워진다. | 같은 장비로 장치 선택·재연결·버퍼 비교. 배포 방식에 맞는 JUCE 라이선스와 별도 SDK 조건 확인. [JUCE 오디오 모듈](https://docs.juce.com/master/juce__audio__devices_8h.html) · [JUCE 라이선스 안내](https://juce.com/get-juce/) |
| **Rust + CPAL** | WASAPI·Core Audio를 지원하는 네이티브 입출력 대안. 코드베이스와 빌드를 Rust로 가져갈 실익이 있을 때 비교한다. | 동일한 입력·출력 조합의 안정성, 자체 DSP·프리셋·Flutter 연동 구현 비용. [CPAL 저장소](https://github.com/RustAudio/cpal) |

첫 구현에서는 미리 할당한 오디오 버퍼로 입력 → DSP → 출력 경로를 네이티브에서 처리한다. WAV 쓰기, 프리셋 읽기, 화면 갱신은 오디오 콜백 밖에서 한다. UI는 장치 선택, 노브 값, 미터와 세션 상태만 주고받는다. Windows와 macOS에서 같은 DSP 코드와 프리셋을 사용한다. ASIO는 지원 장치와 WASAPI 비교에서 실익을 확인한 뒤 검토한다.

개발·배포 인프라는 로컬 파일과 OS별 빌드로 충분하다. 첫 스파이크는 Windows x64와 macOS Apple Silicon에서 각각 빌드하고, 실제 장치 테스트를 CI 빌드와 구분한다. Windows는 기존 빌드 설정을 참고하고, 별도 macOS 빌드 머신에서 입력 권한 및 패키지를 확인한다. 공개 배포 단계에서 코드 서명과 macOS 공증을 준비한다. 실시간 효과, 프리셋, 녹음은 오프라인에서도 동작하도록 한다. [기존 Windows CI](../../.github/workflows/ci-windows.yml) · [macOS 입력 권한](https://developer.apple.com/documentation/bundleresources/requesting-authorization-for-media-capture-on-macos) · [macOS 공증](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## 5. 험트랙 편집기와 녹음 저장

| 구성 | 현재 코드와 탑재 결정 |
|---|---|
| Flutter 곡 편집기 | 기존 트랙 추가·오디오 클립 배치·실행 취소 흐름을 사용한다. 기타 트랙에는 입력 미터, 듣기, 보드, 녹음 동작을 노출한다. [편집기](../../mobile/lib/looptap/screens/edit_screen.dart) · [트랙과 클립 모델](../../mobile/lib/looptap/models/loop_models.dart) |
| 네이티브 기타 엔진 | 저장소의 모니터 실험에는 WASAPI 장치 선택, 원음 캡처 요청, 버퍼, 끊김 계측이 있다. 이를 참고해 앱 수명 주기에 맞는 라이브러리로 분리한다. 실험 도구의 장치 자동 선택과 고정 파일명 저장은 앱에서 명시적 선택과 테이크별 저장으로 교체한다. 기존 Windows PCM 출력과 반주가 함께 같은 이어폰으로 들리게 하고 기타 입력은 한 번만 모니터링한다. [모니터 실험](../../tools/guitar-monitor/guitar_monitor.c) · [기존 Windows 재생](../../mobile/windows/runner/desktop_pcm.cpp) |
| 곡 저장 | 같은 테이크 ID에 원음 WAV, 연주 당시 효과음 WAV, 보드 스냅샷을 연결한다. 곡 안의 시작 위치, 프레임 수, 샘플레이트, 채널, 적용한 녹음 위치 보정값을 보관한다. 이어폰 듣기 음량은 효과음 파일의 녹음 레벨에 영향을 주지 않는다. [오디오 파일 저장](../../mobile/lib/looptap/state/loop_storage.dart) · [곡 백업](../../mobile/lib/looptap/state/project_backup.dart) |

곡을 다시 열면 연주 당시 효과음 WAV를 한 번만 재생한다. 나중에 음색을 바꾸면 원음에서 새로 효과를 적용한다. 보드에는 버전, 페달 ID·순서·노브·켜짐 상태를 저장한다. 기기별 입출력 ID는 로컬 환경설정에 둔다. 곡 백업·복원과 미사용 파일 정리는 두 WAV를 모두 참조하도록 확장하고, 기존 곡은 기타 필드가 없어도 읽는다.

녹음 중 장치가 빠지면 기록 가능한 마지막 프레임까지 파일을 닫고 앱에 ‘중단된 테이크’로 표시한다. 파일 두 개와 메타데이터가 모두 준비된 뒤 곡에 연결하고, 저장 실패 시 사용자가 테이크를 복구하거나 버릴 수 있게 한다. Studio로 가져가고 싶을 때는 효과음 WAV 내보내기를 사용한다.

## 6. 작업 순서와 통과 기준

| 단계 | 작업 | 완료를 판단하는 증거 |
|---|---|---|
| 1. Windows에서 첫 소리 | 험트랙에서 명시적으로 입출력 선택 → 무음 입력 미터 → 이어폰 원음 듣기 → 드라이브 켜기. | AC200D 조합으로 원음과 페달음을 구별해 듣고 음질·지연을 기록한다. 장치 분리 시 다른 스피커에서 출력되지 않는다. |
| 2. 곡 안에서 녹음 | 편집기에서 반주에 맞춰 한 구간을 녹음하고 같은 위치에 테이크를 놓는다. | 원음·효과음 길이가 일치한다. 곡 재열기, 실행 취소, 백업 후 복원에서 위치와 소리가 유지된다. 듣기 음량을 바꿔도 녹음 레벨이 같다. |
| 3. 내 페달보드 | 드라이브로 시작해 딜레이를 추가하고 순서·노브·바이패스·프리셋 저장을 연결한다. | 순서를 바꿨을 때 실제 소리가 달라지고 같은 보드를 다시 열 수 있다. |
| 4. macOS 및 연결 범위 확장 | 같은 DSP·저장 형식을 Core Audio에 연결한다. 내장 LINE IN과 기타용 USB 케이블을 보유 장비에 따라 비교한다. | 각 OS에서 첫 소리, 실측 지연, 재연결, 15분 연속 연주와 녹음 결과를 장치별로 남긴다. |

실기기 기준은 잠정 목표다. 같은 신호를 입력 기준점과 유선 출력에서 캡처해 차이를 구하거나, 검증된 루프백으로 실제 왕복 지연을 잰다. 장치·샘플레이트·버퍼 설정을 기록하고 바이패스와 기본 이펙트 체인을 모두 측정한다. **기준 장비에서 왕복 지연 15ms 이내를 목표**로 두되, 기본 장비에서 못 맞추면 측정값과 연주 체감을 함께 보고 지원 기준을 정한다. 프로그램의 표시값은 참고로 남긴다. 15분 연속 모니터링·녹음, USB 뺐다 꽂기 5회, 입력·출력 변경, 절전 복귀, 44.1/48kHz, 클리핑을 확인한다. Windows와 macOS 모두에서 통과해야 양쪽 지원으로 표시한다.

첫 구현 단위는 Windows 험트랙 편집기 안에서 하나의 기타 입력, 명시적으로 선택한 유선 출력, 바이패스와 드라이브 한 개가 동작하는 것이다. 실기기 시험 전에는 합성 입력으로 무음 시작, 장치 상실 시 무음 전환, 바이패스 원음 일치, 페달 토글 때의 급격한 레벨 변화, 녹음 파일의 길이와 복원 동작을 확인한다.

## 7. 2026-11-24 입력 보정과 1번 줄 감쇠 조사

- **입력 레벨의 기준.** Helix Native는 모델 앞의 입력 레벨이 포화도와 피킹 반응을 결정한다고 설명하고 플러그인 입력 미터의 권장 범위를 −36~−12 dB로 제시한다. Neural DSP는 기타용 입력에서 강한 피킹의 클리핑을 점검한 후 모델에 들어가는 레벨을 조절한다. 지난 험트랙 실험 파일의 전체 피크 −29.1 dBFS 하나로 장비 결함이나 필요한 증폭량을 정할 근거는 부족하다. 무음의 잡음 바닥, 약한 음의 어택과 감쇠, 강한 코드의 피크를 같은 설정에서 비교해야 한다. [Line 6 Helix Native 가이드, Optimizing the Input Level](https://line6.com/data/6/0a020a3f100d8648cc9a1c4e57/application/pdf/Helix%2520Native%2520Pilot%27s%2520Guide%25203.60%2520-%2520English%2520.pdf) · [Neural DSP 설정 가이드](https://neuraldsp.com/getting-started/tips-for-using-your-plugin)
- **신호 처리 순서.** Guitar Rig 7은 모노 L/R 입력, 랙 앞 입력 게인, 게이트 문턱, 최종 출력을 따로 제공한다. 게이트 학습 중 약하게 연주하라는 지침은 작은 음과 잡음을 구별하기 위한 것이다. 험트랙 R2 원음 경로에는 게이트가 없다. 향후 보정에서는 원음을 먼저 보존한 뒤 모델 직전에 입력 트림을 적용하고, 듣기 음량은 마지막 단계에 둔다. 오픈소스 NAM 코어는 모델별 입력 기준의 유무와 dBu 기준값을 표현한다. 절대 보정에는 장치 감도와 모델 기준이 필요하다. [Guitar Rig 매뉴얼](https://docs.native-instruments.com/pdf-guides/gr7/Guitar_Rig_7_Manual_English_05_09_23.pdf) · [NAM 코어 인터페이스](https://github.com/sdatkinson/NeuralAmpModelerCore/blob/main/NAM/dsp.h)
- **장치 조건.** 초대 정품 iRig의 기타 단자는 제조사 자료상 Hi-Z 입력이다. 현재 장비의 정확한 모델, AC200D 헤드셋 입력의 감도와 Windows RAW 적용 여부는 각각 확인이 필요하다. Windows 드라이버별 RAW 지원이 다르므로 앱에서는 초기화된 입력 스트림의 적용 상태를 진단 정보에 표시하는 방안을 검토한다. [IK의 초대 iRig 사양](https://ikmultimedia.com/blogs/news/amplitube-irig-now-shipping) · [Microsoft 입력 처리 모드](https://learn.microsoft.com/en-us/windows-hardware/drivers/audio/audio-signal-processing-modes)
- **현재 DSP 시험.** 제품의 `GuitarSignal::process`에 48 kHz에서 표준 튜닝 여섯 개방현 기본주파수의 사인파를 각각 2초씩 넣었다. 피크 −30 및 −50 dBFS, 출력 게인 1에서 마지막 1초의 효과음/입력 RMS 비율을 구했다. 바이패스는 12개 조건 모두 0.000 dB, 샘플 차이 0이었다. −30 dBFS에서 드라이브를 켰을 때 낮은 E는 +8.61 dB, 높은 E는 +11.85 dB였다. 이 값은 정상상태 합성 신호의 총 RMS이며, 기타 줄의 배음·어택·감쇠나 장치 입력, 실제 스피커의 응답은 측정하지 않았다. [시험한 DSP](../../mobile/windows/runner/guitar_signal.h)
- **실기기 판별.** 모니터링을 끄고 같은 피킹으로 2번 줄 5프렛과 1번 줄 개방현의 같은 미(E4)를 번갈아 녹음한다. 음별 시작 피크, 지속 구간 RMS, 무음 대비 감쇠를 원음과 효과음에서 비교한다. 기준 장치로는 동일 기타·iRig·동글을 사용한 휴대폰 녹음을 활용한다. 두 줄은 배음과 자연 감쇠가 달라 음량이 완전히 일치할 필요는 없다. 양쪽에서 유독 1번 줄만 약한지, PC에서만 음 끝이 사라지는지, 파일에는 남고 스피커에서만 작아지는지가 분기점이다.
