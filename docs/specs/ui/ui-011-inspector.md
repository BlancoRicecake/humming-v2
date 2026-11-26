# 오른쪽 속성 패널 (트랙 탭 · 노트 탭)

- **ID:** ui-011
- **Status:** approved (Heo, 2026-11-27: "다음 진행하죠". 계획 확인을 따로 받지 않고 진행한다. Claude가 정한 것은 아래 "Claude가 정한 것"에 모았다)
- **결정:** Heo, 2026-11-26 (작업 지시서 WO-06의 "결정" 9개)
- **원본 지시서:** `docs/work-orders/humtrack-code-work-orders.md` › WO-06
- **화면 그림:** `docs/work-orders/screens/WO-06_inspector/board.png` (이 작업 폴더에만 있다). 그림은 배치와 크기의 방향이다. 그림과 이 문서가 다르면 이 문서를 따른다.
- **기준 코드:** `feat/ui-desktop-refresh` `2ce085ac` (ui-009까지 들어간 상태)
- **선행 스펙:** `ui-001-desktop-b2-layout.md`("범위와 원칙"), `ui-008`(그루브 제거, "고급" 안의 좌우), `ui-009`(노트 탭 한 줄 형식)
- **번호:** 지시서가 권한 이름 그대로 `ui-011`이다. `ui-010`은 WO-05 몫으로 비워 둔다.

## Sources

- Heo의 결정과 화면 그림(위). 다른 프로그램을 참고한 동작은 없다.
- 현재 HumTrack 코드 확인, 2026-11-27.

## 범위와 원칙

- **데스크톱에서만 바뀐다.** 폰·패드의 화면, 문구("세기" 포함)는 그대로다.
- 곡 데이터 형식, 재생, 저장은 바꾸지 않는다. 확률 값도 그대로 저장하고 재생한다. 새로 저장하는 값은 `LoopPrefs`의 화면 설정 하나(`notesAdvancedOpen`)다.
- 색·반경·글꼴·아이콘은 기존 토큰만, 새 문구는 ARB, 말투는 "~해요".
- 설정 창(박자 맞추기, 코드 종류, 아르페지오, 휴머나이즈, 악기 고르기)의 안쪽은 건드리지 않는다.

## Claude가 정한 것 (Heo가 바꾸려면 말해 주면 된다)

1. **WO-05에 달린 줄은 이번에 만들지 않는다.** 지시서 순서상 WO-05(트랙 종류, 소리 화면, 내 소리 보관함)가 아직이다. 그래서 샘플 패드 트랙은 지금처럼 드럼과 같은 줄("드럼 세트")을 쓰고, 보컬·악기 녹음 트랙에는 "소리" 줄이 없다(악기 녹음 트랙의 페달보드는 지금처럼 패널 머리글의 "악기" 버튼으로 연다). WO-05에서 채운다.
2. **박자 맞추기 · 화음 넣기 · 아르페지오 줄은 둘로 나뉜다.** 줄의 왼쪽(아이콘과 이름)을 누르면 지금처럼 바로 실행하고, 오른쪽의 값("1/16 ›")을 누르면 설정 창이 뜬다. 지금 동작과 버튼 키(`note-quantize` / `note-quantize-settings` 등)를 그대로 둔 것이다. 화음 넣기의 설정 창에는 "적용" 버튼이 없어서, 줄 전체가 설정 창만 열면 화음을 넣을 방법이 없어진다.
3. **반음 ♭ ♯ 버튼은 노트 탭에서 뺀다.** 지시서의 노트 탭 목록에 없다. 음높이는 ↑ ↓ 키와 끌어 옮기기로 바꾼다.
4. **드럼 노트 탭의 위치 ← → 버튼도 뺀다.** 지시서 C의 목록(강약 · 박자 맞추기 · 고급)에 없다. ← → 키와 끌어 옮기기는 그대로다.
5. **휴머나이즈의 설정 창은 버튼을 길게 누르거나 우클릭해서 연다**(지금의 길게 누르기에 우클릭을 더한다). 따로 있던 설정 화살표는 없앤다. 툴팁으로 알려 준다.
6. **확률을 그리는 코드는 지우지 않고 끈다.** `StepGrid` / `DrumGrid`의 `showChance`를 편집기가 항상 꺼서 넘긴다(폰은 원래 꺼져 있었다). 확률 기능을 되살릴 때 켜기만 하면 된다. 확률이 100%보다 낮은 드럼 칸이 흐리게 보이고 "%"가 적히는 것은 그대로 둔다(그 음이 가끔 안 나는 이유를 알 수 있어야 한다).
7. **"고급"의 펼침 상태는 트랙 탭과 노트 탭이 따로다**(`inspectorAdvancedOpen`, `notesAdvancedOpen`). 멜로디와 드럼의 노트 탭은 같은 값을 쓴다.
8. **보컬 트랙의 요약 글**은 그림대로 "녹음 있음 · 2마디" / "녹음 없음"이다.

## 지금 코드 (확인한 것)

| 대상 | 위치 | 지금 |
|---|---|---|
| 패널 틀 | `widgets/desktop_inspector.dart` `DesktopInspector`, `InspectorBar` | 탭 "트랙" / "노트 n", 접기 |
| 트랙 탭 | 같은 파일 `InspectorTrackPanel`, 값은 `edit_screen.dart` `_trackTab` | 이름 · 악기 · 옥타브 · 볼륨 · Solo · 음소거 · 허밍으로 노트 넣기 · MIDI 구간 가져오기 · 트랙 비우기 · 고급(좌우) |
| 트랙 이름 바꾸기 | `edit_screen.dart` `_renameTrack`, `_trackRenaming` | 트랙 줄의 ⋮ 메뉴와 F2 (ui-008) |
| 노트 탭(멜로디 · 베이스) | `step_grid.dart` `_notesTab`, `_sheetRow`, `_moreTools` | 한 줄 형식 7줄(위치 · 옥타브 · 길이 · 강약 · 반음 · 확률 · 세기 변화) + 선택 줄 + 메뉴 줄(퀀타이즈, 코드 깔기, 펼치기, 기타, 더 보기) + 글자 버튼 고정 줄 |
| 노트 탭(드럼) | `drum_surface.dart` `_notesTab` | 위치 ← → · 세기 · 확률 · 세기 변화 · 퀀타이즈 · 휴머나이즈 + 글자 버튼 고정 줄 |
| 확률 | `velocity_lane.dart` / `drum_velocity_lane.dart`의 "강약 \| 확률" 전환, `_chanceLane`, `DrumGrid.showChance`(편집기가 데스크톱에서만 켠다), 접힌 줄 문구 `velocityLaneRow`("강약 · 확률"), 단축키 목록 `shortcutEditChance` | |

## User-visible behavior

### A. 트랙 탭

위에서부터.

1. **이름 줄.** 트랙 아이콘, 이름, 연필 버튼(`inspector-rename`, 툴팁 "이름 바꾸기"), 아래에 요약 글("노트 13개 · 2마디").
   - 연필을 누르면 이름 자리가 입력 칸(`inspector-name-field`)으로 바뀐다. 글자가 모두 골라진 상태로 시작한다. Enter나 다른 곳을 누르면 확정, Esc는 취소. 빈 이름으로 확정하면 기본 이름으로 돌아간다(ui-008의 규칙).
   - 확정하면 트랙 줄, 미니 지도, 믹서의 이름이 함께 바뀐다. 실행 취소 한 번으로 돌아온다.
2. **악기 줄**(`inspector-instrument`, 높이 34): 멜로디 · 베이스는 "악기", 드럼(샘플 패드 포함)은 "드럼 세트". 오른쪽에 지금 악기 이름과 "›". 누르면 지금의 악기 창.
3. **옥타브 줄**(높이 40, 멜로디 · 베이스만): 왼쪽에 "옥타브", 오른쪽에 − "Oct 0" +.
4. **볼륨 줄**(높이 40): 왼쪽에 "볼륨", 슬라이더, 오른쪽 끝에 값.
5. **고급**(접힘, ui-008 그대로): 펼치면 "좌우" 슬라이더.
6. **"MIDI 파일에서 가져오기"**(`inspector-midi-import`): 지금의 MIDI 구간 가져오기. 보컬 · 악기 녹음 트랙에는 없다.
7. **"노트 모두 지우기"**(`inspector-clear`, 빨간 글자): 지금의 트랙 비우기. 보컬 · 악기 녹음 트랙에서는 "녹음 지우기". 바로 실행하고 실행 취소 알림을 띄운다(지금 그대로). 알림 글은 "노트를 모두 지웠어요" / "녹음을 지웠어요".

- Solo, 음소거, 허밍으로 노트 넣기 버튼은 없다(트랙 줄 · 믹서 · 도구 줄에 있다).
- 1280×720에서 어느 종류의 트랙이든 스크롤 없이 다 보인다("고급"을 접은 상태).

### B. 노트 탭 (멜로디 · 베이스)

1. 제목 "고른 노트 n개"와 음 이름(ui-009 그대로).
2. 늘 보이는 네 줄(ui-009 그대로): 위치 ← → … 격자 맞춤 / 옥타브 − + / 길이 − 값 + / 강약 슬라이더와 값.
3. 버튼 줄 세 개(높이 34). 왼쪽은 아이콘과 이름, 오른쪽은 지금 값과 "›".
   - "박자 맞추기"(`note-quantize`) · "1/16 ›"(`note-quantize-settings`)
   - "화음 넣기"(`note-chord-stamp`) · "다이어토닉 ›"(`note-chord-settings`)
   - "아르페지오"(`note-arpeggiate`) · "위로 ›"(`note-arpeggiate-settings`)
   - 왼쪽을 누르면 바로 실행, 오른쪽을 누르면 설정 창(Claude가 정한 것 2).
4. **고급**(`note-more`, 접힘. 펼침 상태는 `LoopPrefs.notesAdvancedOpen`에 저장): "강약 변화" 슬라이더 한 줄, 그 아래 버튼 "분할" · "붙이기" · "레가토" · "스케일에 맞추기" · "휴머나이즈".
5. 기타 트랙의 연주법 줄은 고급 아래에 지금 모양대로 둔다.
6. 맨 아래 고정 줄(높이 48): 아이콘 버튼 네 개, 각 36px 이상, 툴팁이 이름.
   - 복제(`note-duplicate`, `content_copy`) · 소리 끄기 / 소리 켜기(`note-mute`, `volume_off` / `volume_up`) · 잠금 / 잠금 풀기(`note-lock`, `lock` / `lock_open`) · 삭제(`note-delete`, `delete`, 빨간색)
7. 없는 것: 반음 ♭ ♯, 확률, "여러 개", "전체 선택", "더 보기"라는 이름.

- 1280×720에서 음 하나를 골랐을 때 네 줄과 버튼 줄 세 개, 접힌 "고급"이 스크롤 없이 보인다.

### C. 노트 탭 (드럼 · 샘플 패드)

1. 제목 "고른 노트 n개"와 드럼 이름.
2. 강약 슬라이더 한 줄(`drum-velocity`).
3. "박자 맞추기"(`drum-quantize`) · "1/16 ›"(`drum-quantize-settings`).
4. 고급(`drum-more`, 접힘, 같은 저장 값): "강약 변화" 슬라이더, "휴머나이즈" 버튼.
5. 맨 아래 고정 줄: 아이콘 두 개. 소리 끄기 / 소리 켜기(`drum-mute`), 삭제(`drum-delete`, 빨간색).
6. 없는 것: 위치 ← →, 확률.

### D. 확률 빼기

1. 노트 탭(멜로디 · 드럼)에 확률 줄이 없다.
2. 그리드 아래 강약 막대의 "강약 | 확률" 전환이 없다. 머리글은 "강약" 하나다(드럼도 "세기"가 아니라 "강약").
3. 접힌 막대 줄의 글은 "강약"(`velocityLaneRow`).
4. 단축키 목록에서 "확률 조절"(Ctrl+↑/↓)을 뺀다. 그 키는 확률 막대가 켜져 있을 때만 동작하던 것이라 이제 닿을 수 없다.
5. 저장된 확률 값, 재생, 파일 저장은 그대로다. 확률이 들어 있는 예전 곡은 전과 똑같이 재생된다.

### E. 말 맞추기 (데스크톱)

- 드럼 · 샘플 패드의 "세기" → "강약", "세기 변화" → "강약 변화"(멜로디도 "강약 변화").
- "퀀타이즈" → "박자 맞추기", "코드 깔기" → "화음 넣기", "펼치기" → "아르페지오", "자르기" → "분할", "이어 붙이기" → "레가토". 노트 탭에서만 바꾼다(설정 창 안의 제목은 범위 밖).

## Edge cases

- **녹음 · 카운트인 중, 곡 전체 재생 중:** 이름 바꾸기, 악기, MIDI 가져오기, 지우기는 지금 규칙대로 잠긴다.
- **이름을 바꾸는 중에 다른 트랙을 고르면:** 입력 칸의 글로 확정한다(다른 곳을 누른 것과 같다).
- **이름 입력 중의 키:** 글자 키가 건반 소리나 단축키로 새지 않는다(ui-008의 트랙 줄 입력 칸과 같은 처리).
- **잠긴 음만 고른 경우:** 고정 줄의 복제 · 소리 끄기 · 삭제는 비활성, 잠금 풀기만 된다(지금 규칙).
- **고른 음이 없을 때의 노트 탭:** 지금의 안내 글 그대로.
- **크로매틱 곡:** "스케일에 맞추기"는 비활성(지금 규칙).
- **확률이 낮은 음:** 화면에서 고칠 수 없지만 값은 남아 있고 재생에 쓰인다. 드럼 칸의 "%" 표시는 남는다.
- **960×600:** 패널이 좁게 접힌 막대로 시작하는 것은 지금 그대로. 펼친 패널 안에서 줄이 넘치면 세로로 스크롤한다.
- **악기 녹음(기타 입력) 트랙:** 노트 탭이 없다(지금 그대로). 트랙 탭은 보컬과 같은 구성이다.

## HumTrack design

- Code:
  - `widgets/desktop_inspector.dart`: `InspectorTrackPanel`(이름 줄과 입력 칸, 한 줄 옥타브 · 볼륨, 줄 순서, Solo · 음소거 · 허밍 제거).
  - `screens/edit_screen.dart`: `_trackTab`(이름 바꾸기 연결, 줄 이름, 요약 글), `_octaveStepper`, 지우기 알림 글, `showChance` 끄기.
  - `widgets/surfaces/step_grid.dart`: `_notesTab`(버튼 줄, 고급, 아이콘 고정 줄), `showChance`.
  - `widgets/surfaces/drum_surface.dart`: `_notesTab`, 강약 막대 머리글.
  - `widgets/surfaces/velocity_lane.dart`, `drum_velocity_lane.dart`: 전환이 없을 때의 머리글.
  - `widgets/shortcut_help.dart`: 확률 항목 제거.
  - `state/loop_prefs.dart`: `notesAdvancedOpen`.
- Model: 변경 없음.
- UI: 데스크톱 편집기의 오른쪽 패널, 그리드 아래 강약 막대.

### 문구

| 키 | 한국어 | 영어 |
|---|---|---|
| `inspectorRename` | 이름 바꾸기 | Rename |
| `inspectorDrumKit` | 드럼 세트 | Drum kit |
| `inspectorMidiImport` (글만 바꿈) | MIDI 파일에서 가져오기 | Import from a MIDI file |
| `inspectorClear` (글만 바꿈) | 노트 모두 지우기 | Delete all notes |
| `inspectorClearTake` | 녹음 지우기 | Delete the recording |
| `inspectorNotesCleared` / `inspectorTakeCleared` | 노트를 모두 지웠어요 / 녹음을 지웠어요 | All notes deleted / Recording deleted |
| `inspectorHasTake` / `inspectorNoTake` | 녹음 있음 · {bars}마디 / 녹음 없음 | Recorded · {bars} bars / No recording |
| `noteQuantize` | 박자 맞추기 | Fix timing |
| `noteAddChord` | 화음 넣기 | Add chord |
| `noteArpeggio` | 아르페지오 | Arpeggio |
| `noteSplit` / `noteGlue` / `noteLegato` / `noteFitScale` / `noteHumanize` | 분할 / 붙이기 / 레가토 / 스케일에 맞추기 / 휴머나이즈 | Split / Glue / Legato / Fit to scale / Humanize |
| `noteHumanizeTip` | 휴머나이즈 · 길게 누르거나 우클릭하면 설정 | Humanize · long press or right click for settings |
| `noteDuplicate` / `noteMute` / `noteUnmute` / `noteLock` / `noteUnlock` / `noteDelete` | 복제 / 소리 끄기 / 소리 켜기 / 잠금 / 잠금 풀기 / 삭제 | Duplicate / Mute / Unmute / Lock / Unlock / Delete |
| `inspectorVariation` (글만 바꿈) | 강약 변화 | Velocity variation |
| `velocityLaneRow` (글만 바꿈) | 강약 | Velocity |

지우는 것: `inspectorHum`, `inspectorMute`, `inspectorMore`, `inspectorChance`, `inspectorSemitone`, `inspectorSelect`, `shortcutEditChance`(쓰는 곳이 없어지면).

## 단계 (커밋 단위)

단계마다 `flutter analyze`(오류·경고 0)와 `flutter test`를 돌리고 결과를 보고한 뒤 커밋한다. 커밋 제목은 `ui-011`.

1. **스펙** (이 문서).
2. **트랙 탭** (A).
3. **노트 탭** (B, C, E).
4. **확률 빼기** (D).
5. **정리:** 쓰지 않게 된 문구·코드, 실제 글꼴 캡처, 스펙 Status, `docs/work-orders/manual-checks.md`, 실행본.

## Acceptance tests

- [ ] 트랙 탭에 Solo · 음소거 · 그루브 · 허밍 버튼이 없다.
- [ ] 트랙 탭의 연필로 이름을 바꿀 수 있고, 트랙 줄의 이름과 같이 바뀐다. Esc는 취소, 실행 취소 한 번.
- [ ] 트랙 탭의 줄 순서와 이름이 A의 표와 같다(멜로디, 베이스, 드럼, 보컬). 옥타브와 볼륨은 한 줄 40.
- [ ] 1280×720에서 트랙 탭이 스크롤 없이 다 보인다(트랙 종류마다).
- [ ] "노트 모두 지우기" / "녹음 지우기"가 바로 실행되고 실행 취소 알림이 뜬다.
- [ ] 노트 탭: 네 줄, 버튼 줄 세 개, 접힌 고급이 1280×720에서 스크롤 없이 보인다. 버튼 줄의 왼쪽은 실행, 오른쪽은 설정 창.
- [ ] 고급을 펼치면 강약 변화와 버튼 다섯 개가 나오고, 펼침 상태가 프로그램을 다시 켜도 유지된다.
- [ ] 노트 탭의 맨 아래 줄이 아이콘이고 툴팁이 있다. 삭제만 빨간색.
- [ ] 드럼 노트 탭: 강약 · 박자 맞추기 · 고급(강약 변화, 휴머나이즈) · 아이콘 두 개.
- [ ] 데스크톱 화면 어디에도 "확률"이 없다(노트 탭, 강약 막대, 단축키 목록). 확률이 들어 있는 곡의 재생 결과는 같다(기존 테스트).
- [ ] 데스크톱의 드럼 화면에 "세기"가 없다.
- [ ] 폰 · 패드 화면은 그대로다.
- [ ] `flutter analyze` 오류·경고 0, `flutter test` 전부 통과.
- [ ] (사람이 확인) 이름 바꾸기의 손맛, 아이콘이 무슨 뜻인지 바로 알겠는지, 버튼 줄의 왼쪽/오른쪽 구분이 헷갈리지 않는지, 소리.

## Out of scope

- 악기 고르기 창의 모양
- 박자 맞추기 · 화음 넣기 · 아르페지오 · 휴머나이즈 설정 창의 안쪽
- 확률 기능 자체의 재설계나 삭제
- 샘플 패드의 "내 소리 보관함", 보컬 · 악기 녹음의 "소리" 줄과 소리 화면 (WO-05)
- 폰 · 패드 화면
