# 실시간 보컬 이펙터 조사 및 시연 계획

2026-11-16 · 초안 · Windows 시연 및 험트랙 iOS 비교

마이크에 대고 노래하면 유선 이어폰으로 효과가 적용된 목소리를 들으면서 녹음한다. 녹음 뒤에는 같은 원음으로 효과 강도나 프리셋을 바꿀 수 있어야 한다. 첫 시연은 사용자의 WM70 Dual과 유선 이어폰으로 진행한다. 제품의 기능은 공식 문서에서 확인했고, 이 장비에서 각 제품의 보컬 소리와 지연을 비교하는 실기기 시연은 별도 단계다.

## 1. 먼저 들어볼 세 가지 소리

| 효과 | 듣고 판단할 것 | 첫 시연 |
|---|---|---|
| 리버브·다이내믹스 | 내 목소리의 음정은 그대로 두고 공간감과 음량을 다듬는다. 말끝과 숨소리까지 편하게 들리는지 확인한다. | REAPER `ReaVerbate`, 필요 시 `ReaComp` |
| 음정 보정 | 같은 구절을 약하게 보정한 소리와 강하게 보정한 소리로 듣는다. 길게 끄는 음, 비브라토, 음 넘어가는 부분을 비교한다. | REAPER `ReaTune` 또는 Graillon 3 무료판 |
| 음색 변형·하모니 | 음높이를 바꾸거나 포먼트(목소리의 밝기와 울림에 영향을 주는 특성)를 조절해 캐릭터를 바꾼다. 화음 추가나 보코더도 별도 프리셋으로 시험한다. | Graillon 3, Voloco, Waves Vocal Bender·Harmony |

모델을 써서 목소리 자체를 바꾸는 AI 음색 변환은 별도 비교로 둔다. 노래의 발음·음정이 유지되는지와 모델별 지연을 확인한 뒤 범위를 결정한다.

## 2. 제품 후보와 확인할 것

| 순서 | 후보 | 형태 | 볼 동작 |
|---|---|---|---|
| 1 | [REAPER 기본 FX](https://dlz.reaper.fm/userguide/REAPEREffectsGuide2021.pdf) | Windows·macOS DAW, 설치되어 있음 | 원음 모니터링, ReaVerbate 켜고 끄기, ReaTune 자동 보정, 원음 테이크에 다시 FX 적용 |
| 1 | [Auburn Sounds Graillon 3](https://www.auburnsounds.com/products/Graillon.html) | 무료판과 유료판이 있는 Windows·macOS·Linux 플러그인 | 약한 보정과 하드튠, 피치·포먼트 조절, 각 엔진의 음질과 추가 지연 |
| 1 | [Voloco](https://help.voloco.com/hc/en-us/articles/43546441410071-Voloco-App-User-Manual) | iOS·Android 앱 | Quick Record, 이어폰 모니터 버튼, 녹음 후 다른 효과로 교체 |
| 1 | [BandLab AutoPitch](https://help.bandlab.com/hc/en-us/articles/29099155628953-AutoPitch-FAQ) · [모니터링](https://help.bandlab.com/hc/en-us/articles/115002945233-Monitoring-your-Recording) | 웹·모바일 녹음 서비스 | 키와 음계 선택, 모니터 버튼, 이용 가능한 모드에서 보정 반응 비교. 멤버십 제한은 계정별로 기록 |
| 2 | [AutoTune Advanced](https://help.antarestech.com/hc/en-us/articles/53453475818004-AutoTune-Advanced-FAQ) | 상용 DAW 플러그인 | Live Mode에서 자연스러운 보정과 비브라토, 포먼트 조절 비교 |
| 2 | [Waves Tune Real-Time](https://www.waves.com/plugins/waves-tune-real-time) | 상용 DAW 플러그인 | 보정 속도와 음 전환을 바꿔 가며 노래하기 |
| 2 | [Universal Audio Topline Vocal Tune](https://www.uaudio.com/products/topline-vocal-tune) | 상용, 네이티브 및 Apollo DSP 제공 | 네이티브 환경에서 보정한 목소리를 듣고, 별도 장치가 있을 때에만 Apollo DSP 경로 비교 |
| 2 | [Slate Digital MetaTune](https://support.slatedigital.com/hc/en-us/articles/4410723092115-MetaTune-Latency-FAQs) | 상용 DAW 플러그인 | 라이브용 지연 모드의 동작과 소리 비교 |
| 2 | [Waves Vocal Bender](https://www.waves.com/plugins/vocal-bender) · [Waves Harmony](https://www.waves.com/plugins/waves-harmony) | 상용 DAW 플러그인 | 음색 변형과 화음 추가를 나눠 듣고, 원 목소리와 섞는 정도를 비교 |
| 2 | [IK Multimedia VocaLive](https://www.ikmultimedia.com/products/vocaliveios/?pkey=vocalive) | iOS 보컬 효과·녹음 앱 | 보컬 프리셋과 라이브 효과 체인, 녹음 화면으로 이어지는 흐름 |
| 3 | [MAutoPitch](https://www.meldaproduction.com/MAutoPitch) | 무료 DAW 플러그인 | 무료 음정 보정과 포먼트 조절 비교 |
| 3 | [GSnap](https://gvst.uk/Downloads/GSnap) · [GForm](https://gvst.uk/Downloads/GForm) | 무료 DAW 플러그인 | 두 개의 작은 도구로 나눈 음정 보정과 음색 변형 비교 |
| 3 | [x42 Auto Tune](https://www.x42-plugins.com/x42/x42-autotune) | 소스 공개 LV2 플러그인, LV2 호스트 필요 | 작은 음정 오차 보정과 호스트에 보고하는 지연 확인. 포먼트 보정 없음 |
| 3 | [Voicemod](https://support.voicemod.net/hc/en-us/articles/5397862236434-Voicemod-Voices) | 실시간 음성 변형 앱 | `Hear Myself`로 첫 효과음을 듣기까지의 단계를 확인하고 노래에서 결과 비교 |
| 3 | [w-okada VCClient](https://github.com/w-okada/voice-changer) | 코드와 모델 조건이 따로 있는 AI 음색 변환 프로젝트 | 로컬 모델별 노래 발음·음높이 보존, 처리 지연과 CPU/GPU 사용량 비교 |
| 참고 | [BOSS VE-22](https://www.boss.info/global/products/ve-22/) · [Zoom V3](https://zoomcorp.com/media/documents/E_V3_2.pdf) | 전용 하드웨어 보컬 이펙터 | 노래 중 바이패스, 하모니, 프리셋 전환처럼 손이 적게 가는 조작 참고 |
| 참고 | [Ableton Live](https://help.ableton.com/hc/en-us/articles/209072249-Reduced-Latency-When-Monitoring-FAQ) · [Logic Pro](https://support.apple.com/en-om/guide/logicpro/lgcpe11997ba/mac) | DAW의 저지연 모니터링 기능 | 프로젝트의 다른 플러그인 지연을 라이브 트랙에서 어떻게 피하는지 비교 |

## 3. 첫 시연 절차

1. **Windows의 입력을 먼저 확인한다.** WM70 Dual 수신기를 연결하고 소리 설정에 뜨는 장치 이름을 기록한다. 말하거나 노래할 때 입력 미터가 움직이고, 유선 이어폰이 연결된 출력에서 Windows 테스트 소리가 들리는지 확인한다. 마이크 내장 에코나 노이즈 제거 설정을 조절할 수 있다면 효과를 끈 상태를 기준으로 기록한다.
2. **REAPER에서 보컬용 프로젝트나 별도 트랙을 연다.** 기타 세션과 장치 선택을 혼동하지 않게 입력을 확인한다. 마이크를 모노 입력으로 지정하고 소프트웨어 모니터링을 켠다. 이어폰 볼륨을 낮게 시작하고, Windows의 `이 장치로 듣기` 또는 다른 앱의 모니터가 동시에 원음을 보내고 있으면 한 경로만 사용한다. [Focusrite의 이중 모니터링 설명](https://support.focusrite.com/hc/en-gb/articles/207547105-I-m-hearing-an-echo-when-using-Direct-Monitoring)
3. **같은 구절로 네 번 들어본다.** 원음 → 짧은 리버브 → 자연스러운 음정 보정 → 강한 음정 보정이나 포먼트 변형 순서다. 보정 모드에서는 반주와 같은 키·음계를 선택한다. 비브라토가 있는 긴 음, 낮은 음과 높은 음, 자음이 많은 가사를 한 구절에 넣는다. 녹음 뒤 같은 원음으로 약한·강한 보정을 재생해 비교한다.
4. **모바일 앱에서 같은 흐름을 반복한다.** Voloco는 노래하기 전에 첫 효과음을 듣기까지 걸리는 시간과 녹음 후 효과 변경을 본다. BandLab은 AutoPitch 설정과 브라우저·모바일을 비교한다. 효과를 켠 상태에서 끝까지 노래할 수 있었는지 기록한다. [Voloco 녹음 후 효과 변경](https://help.voloco.com/hc/en-us/articles/36347260630807-How-to-Change-Effects-After-Recording)

공통 기록은 `앱/버전 · 입력/출력 · 버퍼/샘플레이트 · 효과 설정 · 첫 소리까지 걸린 시간 · 음절과 비브라토 보존 · 두 겹으로 들리는지 · 끊김/재연결 · 원음 저장과 재편집 · 왕복 지연 또는 체감`이다. 음량을 비슷하게 맞춰 보정 효과를 비교한다. 지연은 가능하면 입력 기준 신호와 유선 출력의 차이를 캡처해서 재고, 장비가 없으면 체감과 프로그램 표시값을 따로 남긴다. 제조사의 플러그인 지연 수치에는 마이크, 드라이버, 입출력 버퍼의 전체 지연이 포함되지 않을 수 있다. WM70은 무선 입력 경로도 포함하므로 장비 지연을 분리하려면 비교용 유선 입력을 같은 출력에서 측정한다. [Microsoft 왕복 지연 설명](https://learn.microsoft.com/en-us/windows-hardware/drivers/audio/low-latency-audio) · [UA 플러그인과 DAW 버퍼 설명](https://help.uaudio.com/hc/en-us/articles/30847129107732-Topline-Vocal-Suite-and-Topline-Key-Finder-Manual)

## 4. 험트랙에 적용할 순서

험트랙의 [라이브 모니터 제어](../../mobile/lib/audio/autotune_monitor.dart)는 현재 iOS만 지원하며, [보컬 녹음 화면](../../mobile/lib/looptap/widgets/sheets/vocal_record_modal.dart)은 유선 이어폰에서 그 기능을 켠다. [iOS 네이티브 구현](../../mobile/ios/Runner/AutotuneMonitor.swift)은 YIN 계열 음높이 추정과 AVAudioUnitTimePitch를 사용하고, 녹음 후에는 [별도 보컬 FX 처리 경로](../../mobile/lib/looptap/audio/vocal_fx_processor.dart)가 WAV를 렌더한다. 실제 아이폰에서 라이브와 저장 후의 보정 강도·음색이 얼마나 일치하는지 시연 항목에 넣는다.

1. **공통 실시간 입출력부터 확인한다.** [기타 페달보드 계획](guitar-pedalboard-discovery-plan.md)의 네이티브 입출력을 Windows·Mac의 보컬에도 쓸 수 있는지 확인한다. 원음 저장과 효과음 모니터링을 나눈다. 장치를 바꿔도 기존 테이크가 보존되고 출력이 갑자기 크게 나가지 않아야 한다.
2. **라이브 리버브를 붙여 음향 경로를 검증한다.** 바이패스와 리버브 상태로 각 10초를 녹음하고, 저장된 원음으로 효과를 다시 바꿔본다. 반주를 함께 듣는 경우 마이크와 반주의 모니터 볼륨을 따로 조정할 수 있게 한다.
3. **음정 보정은 별도 품질 검증을 거친다.** 음높이 검출과 음높이 변경을 분리해 측정한다. 저음에서 인식이 늦는지, 무성 자음에서 음이 튀는지, 비브라토가 사라지는지를 확인한다. [YIN 논문](https://pubmed.ncbi.nlm.nih.gov/12002874/)과 [Signalsmith Stretch](https://github.com/Signalsmith-Audio/signalsmith-stretch)는 기술 후보로 두고, 노래 입력의 지연과 라이선스를 검토한 뒤 채택한다.
4. **포먼트·하모니·AI 음색 변환을 시연 결과로 우선순위화한다.** 첫 합격 기준은 사용자가 효과음을 듣는 상태로 한 구절을 끝까지 부르고, 녹음된 원음을 열어 효과를 바꿀 수 있는 것이다. 보컬과 기타는 장치와 녹음 경로를 공유할 수 있고, 각각에 필요한 효과와 지연 기준을 둔다.

다음 보컬 세션은 **WM70 Dual 입력 확인 → REAPER에서 원음과 리버브 비교 → ReaTune 또는 Graillon 3로 약한 보정과 강한 보정 비교 → 원음 저장 확인** 순서다.
