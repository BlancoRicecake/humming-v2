# 내보내기 (WO-07)

- **ID:** ui-012
- **Status:** implemented (브랜치 `feat/ui-desktop-refresh`, 커밋 `5f0ba4ca` ~ 이 문서의 마지막 `ui-012` 커밋). Heo가 "백업은 네가 권하는대로. 다음 진행해줘."(2026-11-27)라고 해서 계획 확인 없이 스펙 → 구현으로 갔다. 정한 것은 아래 "Claude가 정한 것"에 모았다. 사람이 직접 해 볼 것은 `docs/work-orders/manual-checks.md`의 "WO-07". push와 병합은 하지 않았다.
- **결정:** Heo, 2026-11-26 (작업 지시서 WO-07의 "결정" 여덟 가지), 2026-11-27 (데스크톱의 백업 파일도 저장 창으로)
- **원본 지시서:** `docs/work-orders/humtrack-code-work-orders.md` › WO-07
- **화면 그림:** `docs/work-orders/screens/WO-07_export/X1.png` ~ `X8.png` (이 작업 폴더에만 있다). 그림과 이 문서가 다르면 이 문서를 따른다.
- **기준 코드:** `feat/ui-desktop-refresh` `3322dd60` (ui-013까지 들어간 상태)
- **선행 스펙:** `ui-001`("범위와 원칙"), `ui-007`(상단 바의 내보내기 버튼), `ui-013`("WO-07로 넘기는 것": 백업 파일이 가는 곳)

## Sources

- Heo의 결정과 화면 그림(위). 다른 프로그램을 참고한 동작은 없다.
- 현재 HumTrack 코드 확인, 2026-11-27.
- Windows의 MP3 인코더: Microsoft Media Foundation 문서(Sink Writer, `MFTranscodeGetAudioOutputAvailableTypes`, MP3 파일 싱크). 구현하면서 실제 빌드와 실행으로 확인한다.

## 범위와 원칙

- **데스크톱에서만 바뀐다.** 폰 · 패드의 내보내기 창(네 줄, 공유, "내보낸 파일")은 그대로다.
- 오디오를 그리는 방식(사운드 폰트로 그려 44.1kHz 스테레오 16비트 WAV)과 MIDI를 만드는 방식은 건드리지 않는다. 같은 것을 다른 곳에 쓴다.
- 색 · 반경 · 글꼴 · 아이콘은 기존 토큰만, 새 문구는 ARB, 말투는 "~해요".

## 지금 코드 (확인한 것)

| 대상 | 위치 | 지금 |
|---|---|---|
| 들어가는 길 | `edit_screen.dart` `_exportOrPaywall` | PRO가 아니면 구독 창을 먼저, PRO면 `showExportDrawer`. 곡 카드의 "내보내기"는 편집기를 `exportOnOpen`으로 연다 |
| 창 | `widgets/sheets/export_drawer.dart` | 오른쪽에서 나오는 폭 420. "내보낸 파일" 링크, 범위 칩(전체 곡 · 섹션마다), 네 줄(MIDI · WAV · 스템 · 공유), 확률 옵션 둘, 아래 설명. 줄을 누르면 바로 만들고 `share_plus`로 넘긴다 |
| 파일이 가는 곳 | `music/wav_export.dart`, `music/midi_export.dart` | 프로그램 안의 `문서/looptap/exports`. 같은 이름이 있으면 "(2)"를 붙인다 |
| 그리기 | `wav_export.dart` `renderWavForExport` | `compute()` 한 번. 진행률이 없고 멈출 수 없다 |
| MP3 | 없음 | 인코더가 없다 |
| 백업 파일 | `widgets/project_backup_actions.dart` | 같은 `exports` 폴더에 만들고 알림의 "파일 보기"로 "내보낸 파일" 화면을 연다 |

## MP3 인코더 (지시서의 "후보와 라이선스")

| 후보 | 라이선스 · 싣는 것 | 판단 |
|---|---|---|
| **Windows에 들어 있는 MP3 인코더** (Media Foundation) | Windows의 부품이다. HumTrack이 싣는 인코더가 없고 붙는 라이선스 조건도 없다 | **이것으로 한다.** 작은 DLL(`humtrack_mp3.dll`, 우리 코드)이 Windows의 인코더를 부른다 |
| LAME | LGPL. DLL로 따로 싣고, 고지와 "바꿔 끼울 수 있게"를 지켜야 한다. 빌드도 우리가 한다 | 음질은 가장 낫다고 알려져 있다. 싣고 지킬 것이 생겨서 지금은 쓰지 않는다 |
| Shine | LGPL. 작고 단순하지만 음질이 낮은 편 | 쓰지 않는다 |

- MP3 특허의 사용료 프로그램은 2017년에 끝났다(Fraunhofer / Technicolor). 그래도 Windows의 부품을 쓰면 이 문제를 우리가 따질 일이 없다.
- 음질은 고정 값 하나: **192kbps, 44.1kHz, 스테레오**. PC가 그 값을 내놓지 않으면 가장 가까운 값을 쓴다.
- Windows에 인코더가 없는 PC(미디어 기능이 빠진 N 에디션 등)에서는 MP3 내보내기가 실패하고 "이 PC에서는 MP3를 만들 수 없어요. WAV로 내보내 주세요."가 나온다.
- Windows가 아닌 데스크톱에서는 MP3 고르기가 보이지 않는다.

## Claude가 정한 것 (Heo가 바꾸려면 말해 주면 된다)

1. **MP3는 Windows에 들어 있는 인코더**를 쓴다(위 표).
2. **무료로 한 번 내보내기는 WO-09에서 만든다.** 지시서의 결정 7은 "세는 방법은 WO-09"라고 했고, WO-09는 계정으로 셀지 기기로 셀지를 아직 정하지 않았다. 이 지시서에서는 "바꿀 것 D"대로 한다: 무료 사용자에게도 창이 열리고, 버튼에 PRO 표시와 "내보내기는 PRO에서 쓸 수 있어요", 누르면 구독 창.
3. **구독 안내는 지금 있는 구독 창**을 그대로 띄운다. 그림 X8의 작은 창은 구독 창이 정해지기 전의 자리 표시라서 만들지 않는다.
4. **"이 섹션만"은 편집기에서 고른 섹션 하나**다(그림 X2의 "이 섹션만 (B)"). 지금 창처럼 섹션마다 칩을 두지 않는다. 섹션이 하나뿐인 곡에서는 범위 줄을 숨긴다.
5. **진행률은 실제 값**이다. 오디오와 스템은 그리는 쪽에서 얼마나 그렸는지 알려 주고, "취소"는 그리던 것을 바로 멈춘다. MIDI는 바로 끝나서 막대가 거의 보이지 않는다.
6. **만드는 동안에는 창을 닫을 수 없다**(× 와 바깥 누르기가 꺼진다). 나가는 길은 "취소"다.
7. **스템의 파일 이름**은 "곡 제목 - 트랙 이름.wav"이고, 트랙 이름은 화면에 보이는 이름(바꾼 이름이 있으면 그 이름)이다. 고른 폴더에 같은 이름이 있으면 덮지 않고 "(2)"를 붙인다. 오디오와 MIDI는 Windows 저장 창이 덮어쓸지 묻는다.
8. **끝난 알림**은 다른 알림과 같은 아래쪽 알림을 쓴다(그림 X6의 흰 알약 모양은 만들지 않는다). "내보냈어요 · 파일 이름"과 "폴더 열기". 스템은 "내보냈어요 · 스템 n개".
9. **기억하는 것:** 마지막에 고른 형식, WAV/MP3, 마지막에 쓴 폴더. 범위는 열 때마다 "곡 전체".
10. **백업 파일(ui-013에서 넘어온 것):** 데스크톱의 "백업 파일 만들기"도 저장 창으로 바로 저장한다. 한 곡은 파일 이름을 정하는 창, 여러 곡은 폴더를 고르는 창. 끝나면 "백업 파일을 만들었어요 · 이름"과 "폴더 열기". 저장 창에서 취소하면 아무것도 만들지 않는다.
11. **"내보낸 파일" 화면은 데스크톱에서 갈 길이 없어진다.** 지금까지 그 폴더(`문서\looptap\exports`)에 만들어 둔 파일은 지우지 않고 그대로 둔다.
12. **확률 옵션을 빼면** MIDI에도 재생과 같은 변주가 들어간다(지금의 기본값과 같다).

## User-visible behavior

### A. 창

오른쪽에서 나오는 창(폭 430). 위에서부터:

1. 제목 "\"곡 제목\" 내보내기"와 닫기(×).
2. 요약 "섹션 n개 · n마디 · n BPM".
3. 범위: "곡 전체" | "이 섹션만 (이름)". 열 때마다 "곡 전체".
4. 형식 카드 세 장(하나만 고른다. 고른 카드는 라임 테두리).
   - **오디오** — "바로 들을 수 있는 음악 파일이에요. 친구에게 보내거나 올릴 때 써요." 고르면 카드 안에 "WAV | MP3"와 한 줄("WAV는 소리가 가장 좋고 파일이 커요." / "MP3는 파일이 작아서 보내기 편해요.").
   - **MIDI 파일** — "소리가 아니라 음표 정보만 담긴 파일이에요. 다른 음악 프로그램(DAW)에서 열어 이어서 작업할 때 써요. 녹음한 소리는 들어가지 않아요."
   - **스템** — "트랙마다 따로 저장한 오디오 파일 묶음이에요. 다른 프로그램에서 트랙별로 소리를 다듬을 때 써요."
   - 기타 연주법 안내는 MIDI를 골랐고 해당할 때만 카드 아래에 지금 문구 그대로.
5. 맨 아래 "내보내기" 버튼.

없는 것: "공유" 줄, "내보낸 파일" 링크, 확률 옵션 둘, 아래 설명 문장.

### B. 저장

1. "내보내기" → Windows 저장 창. 오디오 · MIDI는 파일 이름을 정하는 창(기본 이름은 곡 제목, "이 섹션만"이면 "곡 제목 - 섹션 이름", 확장자는 형식대로), 스템은 폴더를 고르는 창. 마지막에 쓴 폴더에서 열린다.
2. 저장 창에서 취소하면 내보내기 창으로 돌아오고 아무것도 만들지 않는다.
3. 만드는 동안 버튼 자리에 "오디오를 만드는 중이에요"(MIDI · 스템 · MP3는 그 이름), 퍼센트, 막대, "취소". 취소하면 만들던 파일을 지우고 창은 그대로 남는다.
4. 성공: 창이 닫히고 아래에 "내보냈어요 · 파일 이름"과 "폴더 열기"(탐색기가 그 파일을 고른 채로 열린다. 스템은 그 폴더가 열린다). 넣지 못한 보컬이 있으면 지금처럼 그 수를 같이 알려 준다.
5. 실패: 창이 그대로 있고 버튼 위에 이유(빨강), 버튼은 "다시 시도".

### C. MP3

- 그려 놓은 WAV를 MP3로 바꾼다(192kbps). 스템은 WAV만.
- 길이는 WAV와 같다(MP3의 틀 단위만큼의 차이는 있다).

### D. 무료 사용자

- 구독 창을 먼저 띄우지 않고 내보내기 창을 연다. 버튼에 PRO 표시, 버튼 아래 "내보내기는 PRO에서 쓸 수 있어요".
- 버튼을 누르면 구독 창. 구독하고 돌아오면 고른 형식 · 범위가 남아 있고 바로 저장 창으로 이어진다. 구독하지 않고 닫으면 내보내기 창에 그대로 있다.

### E. 백업 파일 (ui-013에서 넘어온 것)

- 곡 카드의 "백업 파일 만들기" → 저장 창(기본 이름 "곡 제목.humtrack") → 그 자리에 저장 → "백업 파일을 만들었어요 · 이름"과 "폴더 열기".
- 여러 곡을 골라 "백업 파일 만들기" → 폴더를 고르는 창 → 곡마다 한 파일(같은 이름은 "(2)") → "백업 파일 n개를 만들었어요"와 "폴더 열기".
- 취소하면 아무것도 만들지 않고 아무 말도 하지 않는다. 여러 곡 고르기는 그대로 남는다.

## Edge cases

- **트랙이 없거나 음이 하나도 없는 곡:** 지금처럼 만들어진다(빈 MIDI, 조용한 WAV). 스템은 만들 트랙이 없으면 "파일 내보내기에 실패했어요."
- **MP3에서 취소:** 그리는 중이든 바꾸는 중이든 멈추고, 임시 WAV와 만들던 MP3를 지운다.
- **스템에서 취소:** 이번에 만든 스템 파일을 모두 지운다.
- **고른 폴더에 쓸 수 없음 / 디스크가 참:** 실패로 보이고 "다시 시도"를 누르면 저장 창부터 다시 한다.
- **기억한 폴더가 없어짐:** Windows가 고르는 기본 자리에서 열린다.
- **곡 카드의 "내보내기"**(편집기를 잠깐 열어서 띄우는 길)도 같은 창이다. 창을 닫으면 지금처럼 곡 목록으로 돌아간다.
- **만드는 중에 프로그램을 닫음:** 만들던 파일(`.part`)이 남을 수 있다. 다음 내보내기와 상관없다.

## HumTrack design

- Code:
  - `music/export_job.dart`(새 파일): 진행률, 취소, 이번에 만든 파일 목록.
  - `music/wav_export.dart`: 그리는 쪽이 진행률을 알리고 멈출 수 있게(직접 띄운 isolate). 곡 전체 WAV를 바이트로 돌려주는 함수, 스템을 고른 폴더와 이름으로 쓰는 인자. 폰이 쓰는 길은 그대로.
  - `music/midi_export.dart`: MIDI를 바이트로 돌려주는 함수.
  - `music/mp3_encoder.dart`(새 파일) + `windows/runner/mp3_encoder.cpp`(새 파일, `humtrack_mp3.dll`).
  - `widgets/sheets/desktop_export_drawer.dart`(새 파일): 창과 저장 흐름. 저장 창 · 폴더 열기 · 그리기는 테스트에서 바꿔 끼울 수 있다.
  - `screens/edit_screen.dart` `_exportOrPaywall`: 데스크톱이면 새 창.
  - `widgets/project_backup_actions.dart`, `screens/songs_screen.dart`: 데스크톱의 백업 저장.
  - `state/loop_prefs.dart`: 형식, WAV/MP3, 폴더.
- Model: 변경 없음.
- UI: 데스크톱의 내보내기 창, 곡 목록의 백업 알림.

### 문구

| 키 | 한국어 | 영어 |
|---|---|---|
| `exportScope` | 범위 | Range |
| `exportScopeSong` | 곡 전체 | Whole song |
| `exportScopeSection` | 이 섹션만 ({name}) | This section only ({name}) |
| `exportAudio` | 오디오 | Audio |
| `exportAudioDesc` | 바로 들을 수 있는 음악 파일이에요. 친구에게 보내거나 올릴 때 써요. | A music file you can play right away. Use it to send to a friend or to upload. |
| `exportWavHint` | WAV는 소리가 가장 좋고 파일이 커요. | WAV sounds best and makes a big file. |
| `exportMp3Hint` | MP3는 파일이 작아서 보내기 편해요. | MP3 makes a small file that is easy to send. |
| `exportMidi` | MIDI 파일 | MIDI file |
| `exportMidiDesc` | 소리가 아니라 음표 정보만 담긴 파일이에요. 다른 음악 프로그램(DAW)에서 열어 이어서 작업할 때 써요. 녹음한 소리는 들어가지 않아요. | A file with the notes only, not the sound. Use it to carry on in another music program (DAW). Recorded sound is not included. |
| `exportStems` | 스템 | Stems |
| `exportStemsDesc` | 트랙마다 따로 저장한 오디오 파일 묶음이에요. 다른 프로그램에서 트랙별로 소리를 다듬을 때 써요. | One audio file for each track. Use them to shape each track's sound in another program. |
| `exportGo` | 내보내기 | Export |
| `exportRetry` | 다시 시도 | Try again |
| `exportCancel` | 취소 | Cancel |
| `exportMakingAudio` | 오디오를 만드는 중이에요 | Making the audio |
| `exportMakingMp3` | MP3로 바꾸는 중이에요 | Turning it into MP3 |
| `exportMakingMidi` | MIDI 파일을 만드는 중이에요 | Making the MIDI file |
| `exportMakingStems` | 스템을 만드는 중이에요 | Making the stems |
| `exportDone` | 내보냈어요 · {name} | Exported · {name} |
| `exportDoneStems` | 내보냈어요 · 스템 {count}개 | Exported · {count} stems |
| `exportOpenFolder` | 폴더 열기 | Open folder |
| `exportProOnly` | 내보내기는 PRO에서 쓸 수 있어요 | Export is part of PRO |
| `exportFailedWrite` | 그 자리에 저장하지 못했어요. 다른 폴더를 골라 주세요. | Could not save there. Pick another folder. |
| `exportFailedMp3` | 이 PC에서는 MP3를 만들 수 없어요. WAV로 내보내 주세요. | This PC cannot make MP3 files. Export as WAV instead. |
| `exportFailedNothing` | 내보낼 트랙이 없어요. | There is no track to export. |
| `exportWavType` | WAV 오디오 | WAV audio |
| `exportMp3Type` | MP3 오디오 | MP3 audio |
| `exportMidiType` | MIDI 파일 | MIDI file |
| `backupType` | HumTrack 백업 파일 | HumTrack backup file |
| `backupMadeAt` | 백업 파일을 만들었어요 · {name} | Backup file made · {name} |
| `backupMadeCount` | 백업 파일 {count}개를 만들었어요 | Made {count} backup files |

## 단계 (커밋 단위)

1. **스펙** (이 문서).
2. **창(A)과 저장 흐름(B):** 진행률과 취소가 되는 그리기, 창, 저장 창, 완료 · 실패, 무료 사용자(D), 빼기.
3. **MP3(C):** DLL, 부르는 코드, 창에 잇기.
4. **백업 파일(E).**
5. **정리:** 실제 글꼴 캡처, 실제로 만든 파일 확인, 구현 기록, `docs/work-orders/manual-checks.md`, 실행본.

## Acceptance tests

- [x] 내보내기를 누른 뒤 저장 창에서 고른 자리에 파일이 생긴다. 세 단계를 거치지 않는다.
- [x] 오디오를 WAV와 MP3로 내보낼 수 있다.
- [x] "이 섹션만"으로 내보낸 파일의 길이가 그 섹션과 같다(끝의 여운 1.2초 포함).
- [x] MP3의 길이가 WAV와 같다.
- [x] 완료 알림의 "폴더 열기"가 그 파일이 있는 폴더를 연다.
- [x] 저장 창에서 취소하면 아무것도 만들지 않고, 만드는 중에 취소하면 만들던 파일이 남지 않는다.
- [x] 무료 상태에서도 창이 보이고, 버튼을 눌렀을 때만 구독 창이 나온다. 구독하고 돌아오면 고른 것이 남아 있고 저장 창으로 이어진다.
- [x] 화면에 "공유", "내보낸 파일", 확률 옵션이 없다.
- [x] 마지막에 고른 형식 · WAV/MP3 · 폴더를 기억한다. 범위는 열 때마다 "곡 전체".
- [x] 데스크톱의 "백업 파일 만들기"가 고른 자리에 파일을 만든다(한 곡, 여러 곡).
- [x] 폰 · 패드의 내보내기와 백업은 그대로다.
- [x] `flutter analyze` 오류·경고 0, `flutter test` 전부 통과.
- [ ] (사람이 확인) 실제 Windows 저장 창, 만든 WAV · MP3 · 스템을 들어 보기, MIDI를 다른 프로그램에서 열기, "폴더 열기".

## 구현 기록 (2026-11-27)

커밋: `5f0ba4ca`(스펙), `a844e644`(창과 저장 흐름 A · B · D), `78ed4f28`(MP3 DLL, C), `ebb34428`(백업 파일, E), `466eb6b5`(MP3를 다른 isolate에서 부르기, 스위치 폭, 확인 앱), 이 문서의 커밋(기록). push와 병합은 하지 않았다.

확인한 것

- `flutter analyze lib test`: 오류·경고 0 (예전부터 있던 `guitar_board.dart`의 info 3개).
- `flutter test`: 1,578개 통과(21개 건너뜀). 새 테스트 33개:
  - `desktop_export_drawer_test.dart` 17개: 창(ko · en, 1280×720 · 960×600), 저장 창 → 만들기 → 알림, 취소, 실패와 다시 시도, 무료 사용자, 기억, 편집기에서 여는 길. 저장 창 · 탐색기 · 그리기는 가짜.
  - `desktop_export_real_test.dart` 9개: **실제로 그려서** 고른 자리에 쓰기(WAV, "이 섹션만", MIDI, 스템), 진행률이 여러 번 올라 1에서 끝나는 것, 그리는 중에 취소하면 멈추고 아무것도 남지 않는 것(원래 있던 파일은 그대로), MP3의 흐름(인코더만 가짜).
  - `desktop_backup_save_test.dart` 7개: 데스크톱의 백업 파일(한 곡, 여러 곡, 취소, 쓸 수 없는 폴더, 만든 파일을 다시 열기).
  - 예전 내보내기 테스트(`export_integrity_test.dart` 등 6개 파일)와 폰의 백업 테스트는 고치지 않고 통과한다.
- 확인 앱(`test/ui012_export_verify_app.dart`, 실제 글꼴, 창 1264×681, ko · en). 저장 창과 탐색기는 띄우지 않고 연습 폴더의 경로로 대신했다. 그리기 · MP3 인코더 · 백업은 진짜다. 소리는 내지 않았다.
  - PRO 빌드: 확인 56개 통과, Flutter 오류 0, 캡처 22장. 무료 빌드: 확인 6개 통과, 캡처 2장. 캡처는 `artifacts/ui-012/verify/captures/`, 만든 파일은 `artifacts/ui-012/verify/out/`.
  - 만든 파일(섹션 A 2 · B 4 · C 2마디, 92 BPM. 곡 20.87초 + 여운 1.2초 = 22.07초):

    | 파일 | 잰 값 |
    |---|---|
    | WAV, 곡 전체 | 22.070초, 44.1kHz 스테레오 |
    | WAV, "이 섹션만"(B) | 11.635초 (섹션 10.43초 + 1.2초) |
    | MP3, 곡 전체 | 847프레임, 모두 192kbps, 22.126초 |
    | MIDI | `MThd`로 시작, 682바이트 |
    | 스템 | 트랙 이름으로 3개, 모두 22.070초 |
    | 백업 | `.humtrack`, 한 곡과 여러 곡 |

  - **MP3를 Windows의 디코더로 다시 풀어 봤다**(`artifacts/ui-012/mp3_decode.cpp`, 소리는 내지 않는다): 22.114초, 44.1kHz 스테레오, RMS 0.1407(같은 곡의 WAV는 0.1416), 최대값 0.981(WAV 0.940). 무음 WAV로 만든 MP3는 무음으로, 440/660Hz 시험음은 넣은 크기(0.37)로 풀린다.
- 실행본: `artifacts/releases/windows-1.0.14-48-ui012-20261127-r1` (빌드만 했다. 그 폴더의 `humtrack_mp3.dll`을 따로 불러 MP3가 만들어지는 것은 확인했다).

구현하면서 찾아 고친 것

- **MP3가 실제 앱에서만 실패했다.** 인코더를 다른 isolate에서 부르는 함수가 열어 둔 DLL 손잡이를 같이 끌고 가서 보낼 수 없었다. 위젯 테스트는 가짜 인코더라 지나쳤고 확인 앱에서 드러났다(`466eb6b5`).
- 범위와 WAV/MP3 스위치가 옆으로 꽉 차게 늘어나 있었다. 그림처럼 글자 폭에 맞췄다.

계획(이 문서)과 달라진 점

- MP3로 바꿀 때 거치는 임시 WAV는 고른 폴더가 아니라 시스템 임시 폴더에 두고, 끝나면 지운다.
- 오디오와 MIDI는 "이름.part"(MP3는 "이름.part.mp3")로 쓴 뒤 다 되면 이름을 바꾼다. 그래서 취소하거나 실패해도 원래 있던 같은 이름의 파일이 상하지 않는다.

확인하지 못한 것 (사람이 봐야 한다. `docs/work-orders/manual-checks.md`의 "WO-07")

- 실제 Windows 저장 창과 폴더 고르는 창, 탐색기를 여는 "폴더 열기"(셋 다 가짜로 대신했다).
- 만든 WAV · MP3 · 스템을 귀로 듣는 것, MIDI를 다른 프로그램에서 여는 것.
- 실제 구독 창에서 구독하고 돌아와 저장 창으로 이어지는 것(가짜 구독 창으로만 봤다).
- 인코더가 없는 PC에서의 MP3(오류 문구로 이어지는 것만 테스트했다).
- 곡 카드의 "내보내기"로 여는 길에서 알림이 곡 목록 위에 보이는 것.
- 960×600에서의 실제 글꼴 캡처(위젯 테스트로 넘침이 없는 것만 확인했다).
- 실행본을 켜 보는 것.

하지 않은 것

- 무료로 한 번 내보내기(WO-09 C).
- 그림 X8의 작은 안내 창(지금 있는 구독 창을 쓴다).
- 그림 X6의 흰 알약 모양 알림(다른 알림과 같은 모양을 쓴다).

## Out of scope

- 구독 창의 모양과 결제, 무료로 내보낼 수 있는 횟수 (WO-09)
- 음질 고르기, 다른 형식(FLAC 등)
- 샘플 패드의 내 소리 묶음(.sf2)을 MIDI와 함께 내보내기 (WO-05의 내 소리가 끝난 뒤)
- 폰 · 패드 화면
