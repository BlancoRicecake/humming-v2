# 코딩 쪽에 전할 메시지 (VS Code의 Claude에게 그대로 붙여 넣기)

아래 두 개 가운데 ①을 먼저 보내고, 답을 확인한 뒤 ②를 보내세요.

## 준비 (Heo가 먼저 할 일)

1. `humtrack-phone-work-orders.md`를 저장소의 `docs/work-orders/`에 넣는다.
2. `humtrack-phone-work-order-screens.zip`을 `docs/work-orders/screens-phone/`에 푼다.
3. 두 가지를 커밋한다(코드는 아직 바꾸지 않음).

## ① 처음 보낼 메시지 (읽고 계획만)

```
폰 · 패드 화면 개선을 시작하려고 해. 아직 코드는 고치지 마.

읽을 것
- docs/work-orders/humtrack-phone-work-orders.md 전체 (PWO-01~10, WO-11, WO-12)
- docs/work-orders/screens-phone/ 의 그림 (phone-now 는 지금 폰 화면의 실제 캡처, boards 는 묶음별 전체 그림)
- docs/work-orders/implementation-vs-work-orders.md 의 4장 "폰 앱 작업을 위한 지도"

배경
- 이 지시서는 PC 지시서(WO-01~10)의 다음 편이야. PC에서 정한 것을 폰에 옮기고, 패드는 PC 화면 구성을 쓰게 해.
- 기준 코드는 feat/ui-desktop-refresh 의 050c95c 야. 지금 브랜치의 가장 새 코드에서 이름으로 다시 찾아 줘.
- 그림은 HTML로 그린 거라 치수가 실제 위젯과 조금 달라. 배치와 순서, 넣고 빼는 것은 그림대로, 숫자는 지시서와 기존 토큰을 따라 줘.

해 줄 것 (이번 메시지에서는 여기까지만)
1. 지시서의 "지금 코드" 절이 실제 코드와 맞는지 확인하고, 다른 곳을 표로 알려 줘.
2. 묶음마다 "확인 필요"에 적힌 것 가운데 코드만 봐도 답할 수 있는 것은 지금 답해 줘.
3. 지시서의 권하는 순서(PWO-01 → PWO-03의 내 소리 재생 → PWO-02 → PWO-03 → PWO-04 → PWO-05 → PWO-06 → PWO-07 → PWO-10 → PWO-08, 그리고 PWO-09 · WO-11 · WO-12)에 문제가 있으면 바꿀 순서와 까닭을 알려 줘.
4. 묶음마다 대략의 크기(작다 / 보통 / 크다)와 가장 위험한 곳 한 가지를 적어 줘.
5. 지시서에서 앞뒤가 안 맞거나 구현이 어려워 보이는 곳이 있으면 고치지 말고 목록으로 알려 줘.

규칙
- 폰 작업용 가지를 새로 만들어서 해 (예: feat/ui-phone-refresh). push 는 하지 마.
- PC 화면은 WO-11, WO-12 와 지시서가 "PC에도 보인다"고 적은 곳(PWO-07 D, PWO-08 B)만 바꿔.
- 모르는 건 추측하지 말고 물어봐.
```

## ② 계획을 확인한 뒤 보낼 메시지 (첫 묶음 시작)

```
좋아. PWO-01 부터 시작하자.

1. docs/specs/ui/ui-020-phone-editor-skeleton.md 를 먼저 써서 보여 줘 (지시서의 PWO-01 을 옮기고, 코드에서 확인해 달라진 점을 반영).
2. 내가 스펙을 확인하면 지시서의 "단계"대로 커밋을 나눠서 구현해.
3. 커밋 전에 flutter analyze 와 flutter test 를 돌리고 결과를 알려 줘.
4. 844×390, 667×375, 932×430 에서 넘침이 없는지 테스트로 확인해.
5. 끝나면 지시서와 달라진 점을 docs/work-orders/ 에 PC 때처럼 적고, 내가 폰에서 직접 볼 것을 목록으로 알려 줘.

PWO-01 말고 다른 묶음은 건드리지 마. PC 화면은 바꾸지 마. push 는 하지 마.
```

## 그다음 묶음을 시킬 때

②에서 묶음 번호와 스펙 파일 이름만 바꿔 보내면 돼요.

| 순서 | 묶음 | 스펙 파일 이름(예) |
|---|---|---|
| 1 | PWO-01 편집기 뼈대 | `ui-020-phone-editor-skeleton.md` |
| 2 | PWO-03의 F (내 소리 재생만) | `ui-022-phone-drums-pad.md` |
| 3 | PWO-02 음 넣는 화면 | `ui-021-phone-note-entry.md` |
| 4 | PWO-03 나머지 | (2번 스펙에 이어서) |
| 5 | PWO-04 보컬 | `ui-023-phone-vocal.md` |
| 6 | PWO-05 곡 목록과 새 곡 시작 | `ui-024-phone-songs-new.md` |
| 7 | PWO-06 창들 | `ui-025-phone-sheets.md` |
| 8 | PWO-07 계정과 클라우드 | `ui-026-phone-account-cloud.md` |
| 9 | PWO-10 남은 작은 창들 | `ui-030-phone-small-sheets.md` |
| 10 | PWO-08 이름 통일, 확률 · 그루브 | `ui-027-phone-names.md` |
| 아무 때나 | WO-11 (PC) 허밍 박자 깜빡임 | `ui-028-hum-beat-flash.md` |
| 아무 때나 | WO-12 곡 카드 | `ui-031-song-card.md` |
| 6~8 뒤 | PWO-09 패드 | `ui-029-tablet-wide-layout.md` |

## Heo가 따로 정해야 하는 것

코딩 쪽이 물어 올 수 있어요. 미리 생각해 두시면 좋아요.

- 클라우드 자동 백업을 처음 켤 때의 확인 문구와 개인정보 처리방침 본문 (PWO-07 E)
- 클라우드에서 지운 곡을 다시 올리지 않게 하는 것이 PC 화면에도 보이는 점 (PWO-07 D)
- 확률이 걸린 곡을 열 때 한 번 묻는 창이 PC에도 뜨는 점 (PWO-08 B)
- 접는 폰을 펼친 화면을 패드로 볼지 (PWO-09)
- 스토어의 태블릿 스크린샷 다시 찍기 (PWO-09)
