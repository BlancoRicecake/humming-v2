# ops-002 새 버전 알림과 업데이트 (Windows)

- **Status:** implemented (2026-12-01). 이 PC 안의 시험용 주소로 "새 버전" 줄이 곡 목록에 나오는 것은 화면으로 확인(`artifacts/wrap-up/shots/update-banner.png`). 설치 스크립트는 컴파일만 확인. 실제 설치 파일을 내려받아 설치되는 것까지 해 보는 확인은 아직(깨끗한 PC에서, 출시 계획 3단계 4번).
- **시작한 까닭:** Heo, 2026-12-01: "설치 파일을 둘 곳은 홈페이지에서 다운받을 수 있게 하고 새 버전을 알리는 방법은 프로그램에 업데이트를 알려주고 업데이트 가능하도록 기능 달 수 있지 않을까?"
- **범위:** Windows 프로그램만. 폰 앱은 스토어가 업데이트한다.

## 전에는

- 새 버전이 나와도 프로그램이 알 방법이 없었다. 공지(announcements)에 손으로 글을 올려 알릴 수는 있었다.
- 문제가 있는 버전을 더 못 쓰게 하는 장치가 없었다.

## 어떻게 움직이나

### 1. 홈페이지의 작은 파일 하나가 "지금 가장 새 버전"을 말한다

`https://hum-track.com/download/windows/latest.json`

```json
{
  "schema": 1,
  "version": "1.1.0",
  "build": 50,
  "min_build": 50,
  "url": "https://download.hum-track.com/windows/HumTrack-1.1.0-50-windows-x64-setup.exe",
  "sha256": "(설치 파일의 SHA-256, 16진수 64자)",
  "size": 114063270,
  "notes_ko": "노트 탭이 더 잘 보여요.",
  "notes_en": "The notes tab is easier to read."
}
```

- `build`: 프로그램은 이 숫자가 자기 것보다 크면 새 버전이 있다고 본다. 버전 글자(`version`)는 화면에 보여 주기만 한다.
- `min_build`(없어도 됨): 이 숫자보다 낮은 프로그램은 **업데이트해야 계속 쓸 수 있다**(아래 4번).
- `url`: 설치 파일. `https`이고 `hum-track.com`이나 그 아래 주소(`*.hum-track.com`)여야 한다. 다른 주소면 프로그램이 이 파일 전체를 무시한다.
- `sha256`, `size`: 내려받은 파일이 이것과 다르면 설치하지 않는다.
- `notes_ko`, `notes_en`(없어도 됨): 무엇이 바뀌었는지 한두 줄(300자까지).
- 이 파일은 설치 파일을 만드는 도구(`infra/scripts/package_windows.py`)가 설치 파일 옆에 `latest.json`으로 만들어 준다. 손으로 고칠 것은 `notes_*`와 필요할 때의 `min_build`뿐이다.

### 2. 프로그램이 확인한다

- 켠 뒤에 한 번, 켜 둔 동안에는 6시간마다, 그리고 설정 창의 "업데이트 확인"을 누를 때.
- 계정 정보는 보내지 않는다. 읽는 것은 위 파일 하나다(64KB까지, 5초 안에 답이 없으면 그만둔다).
- 확인에 실패하면(인터넷 없음, 파일 없음, 형식이 틀림) 아무 일도 일어나지 않는다. 기록 파일에 한 줄만 남는다.

### 3. 새 버전이 있으면

- **곡 목록 위에 한 줄**이 생긴다: "새 버전 1.1.0이 나왔어요. (바뀐 것 한 줄)" · "업데이트" · "나중에".
- "나중에"는 이번에 켠 동안만 그 줄을 숨긴다. 다음에 켜면 다시 보인다. 설정 창에는 계속 보인다.
- "업데이트"를 누르면 창이 뜬다.
  1. 설치 파일을 내려받는다(진행 막대, "취소").
  2. 크기와 SHA-256을 확인한다. 다르면 지우고 "파일이 올바르지 않아요"라고 한다.
  3. 프로그램이 닫히고 설치가 시작된다. 설치 창에는 진행 막대만 보이고(묻는 것 없음), 끝나면 새 버전이 저절로 켜진다.
- 곡은 설치 폴더가 아니라 문서 폴더에 있어서 업데이트해도 그대로다.
- **곡을 열어 둔 채로는 설치를 시작하지 않는다.** 업데이트 줄과 설정 창이 곡 목록에만 있다.
- 로그인 화면(biz-002)에도 같은 줄이 나온다. 이 버전으로 로그인이 안 되는 사람도 새 버전을 받을 수 있어야 해서다.

### 4. 꼭 업데이트해야 하는 버전 (`min_build`)

- 프로그램의 build가 `min_build`보다 낮으면 곡 목록을 덮는 창이 뜬다: "업데이트가 필요해요" · "업데이트" · "프로그램 닫기". 닫을 수 없다.
- 이 창은 **방금 서버에서 받은 답으로만** 뜬다. 인터넷이 없으면 뜨지 않는다(인터넷이 없는 사람을 막지 않는다).
- 쓰는 때: 곡을 망가뜨리는 오류가 있는 버전, 서버와 더는 맞지 않는 버전을 거둘 때. 평소에는 `min_build`를 적지 않는다.

### 5. 설정 창

- "버전" 줄(Windows): "1.0.14 (48)" · "최신 버전이에요" / "새 버전 1.1.0이 있어요" / "확인하지 못했어요" 와 "업데이트 확인" / "업데이트" 버튼.

## 설치 파일 쪽 (`infra/windows/humtrack.iss`)

- 프로그램이 업데이트로 설치를 시작할 때는 `/SILENT /SP- /SUPPRESSMSGBOXES /NORESTART /UPDATE=1`을 붙인다.
- `/UPDATE=1`이면 설치가 **프로그램 창이 닫힐 때까지 20초까지 기다린다**(전에는 창이 떠 있으면 바로 "닫고 다시 하세요"라고 하고 끝났다). 그리고 설치가 끝나면 프로그램을 켠다.
- 손으로 설치할 때는 마지막 쪽에 "HumTrack 실행" 체크 상자가 생겼다.

## Claude가 정한 것 (Heo가 바꾸려면 말해 주면 된다)

1. **저절로 설치하지 않는다.** 알리고, 사용자가 "업데이트"를 눌러야 내려받는다. 음악을 만드는 도중에 프로그램이 스스로 바뀌면 안 된다.
2. **홈페이지의 파일을 쓴다(공지 표가 아니라).** 버전 · 크기 · SHA-256은 도구가 만들어 주는 값이라 손으로 옮겨 적다 틀릴 일이 없다. 공지 표(announcements)는 지금처럼 글로 알리는 데 쓴다.
3. **설치 파일은 `hum-track.com`이나 그 아래 주소에서만 받는다.** 받은 뒤에는 SHA-256이 맞아야 실행한다.
4. **`min_build`(꼭 업데이트)를 넣었다.** Heo가 말한 것은 "알려주고 업데이트 가능하게"까지다. 첫 출시부터 서버와 맞물려 움직이므로, 문제가 있는 버전을 거둘 수 있는 손잡이를 같이 넣었다. 쓰지 않으면 아무 일도 없다.
5. **"나중에"는 다음에 켤 때까지만.** 한 줄짜리 알림이라 며칠씩 숨기는 기능은 넣지 않았다.
6. **내부 확인용 실행본은 시험용 주소를 쓸 수 있다.** `APP_ENVIRONMENT`가 production이 아닌 실행본에서만, 환경 변수 `HUMTRACK_UPDATE_FEED`에 이 PC 안의 주소(`http://127.0.0.1:포트/latest.json`)를 주면 그것을 읽는다. 서버 없이 확인하기 위한 것이고 출시용 실행본은 이 변수를 보지 않는다.
7. **내려받은 설치 파일의 자리:** `%APPDATA%\com.humming\HumTrack\updates`. 확인할 때마다 지난 파일을 지운다.

## 아직 없는 것 / 알아 둘 것

- **코드 서명을 확인하지 않는다.** 지금은 설치 파일에 서명이 없어서 SHA-256만 본다. 홈페이지가 통째로 남의 손에 넘어가면 가짜 `latest.json`과 가짜 설치 파일을 같이 줄 수 있다. 코드 서명을 하게 되면 "우리 서명이 맞는지"도 확인하도록 더한다.
- **설치 파일을 실제로 올릴 곳**(`download.hum-track.com`)은 아직 없다. Cloudflare R2에 공개 주소를 여는 일은 Heo의 몫이다(출시 계획 5단계).
- 홈페이지의 내려받기 쪽은 만들었다(2026-12-02, `landing/download/index.html`, 배포 전). 같은 `latest.json`을 읽어 내려받기 버튼, 버전, 크기, 필요한 Windows, 바뀐 점, SHA-256을 보여 주고, 프로그램과 같은 규칙으로 파일을 검사한다(`landing/assets/download-common.js`). `latest.json`이 아직 없으면 "Windows용 프로그램을 준비하고 있어요."만 보인다. **`landing/`은 main에 합쳐지면 저절로 배포된다**(`.github/workflows/deploy-landing.yml`). 그래서 첫 설치 파일을 내기 전에 합쳐져도 버튼 없는 "준비 중"만 보이게 했고, 검색에도 안 잡히게 해 뒀다. 내는 날 할 일은 `landing/README.md`의 "Windows download page"에 있다.

## HumTrack design

- `mobile/lib/services/app_update.dart`
  - `UpdateInfo.parse(json, allow:)`: 위 파일을 읽어 검사한다. 하나라도 틀리면 null.
  - `UpdateHost`: 밖과 닿는 일(파일 읽기, 내려받기, 설치 파일 실행, 프로그램 닫기)을 한곳에. 테스트와 QA는 대역을 끼운다.
  - `AppUpdate`(ChangeNotifier): `start()`, `check({force})`, `available`, `required`, `stage`, `progress`, `install()`, `cancel()`, `later()`.
- `mobile/lib/looptap/widgets/update_notice.dart`: 곡 목록의 한 줄(`UpdateBanner`), 업데이트 창(`showUpdateDialog`), 꼭 업데이트 창.
- `songs_screen.dart`: 한 줄을 넣는다(Windows). `settings_sheet.dart`: "버전" 줄.
- `infra/windows/humtrack.iss`: `/UPDATE=1`. `infra/scripts/package_windows.py`: `latest.json`.
- 문구는 ARB에만(`update…`).

## Acceptance tests

`mobile/test/services/app_update_test.dart`, `mobile/test/looptap/desktop_update_notice_test.dart`, `infra/scripts/test_windows_release.py`

1. 파일 검사: 다른 주소 · http · 틀린 SHA · 크기 0 · build가 숫자가 아님 → 무시. 올바른 파일 → 읽힘.
2. build가 같거나 낮으면 알림 없음. 높으면 알림.
3. 확인 실패 → 알림 없음, 전에 알던 것은 그대로.
4. 내려받기: 진행이 올라가고, SHA가 맞으면 설치 파일을 정해진 인자로 실행한 뒤 프로그램을 닫는다. SHA나 크기가 다르면 실행하지 않고 파일을 지운다. 취소하면 파일을 지운다.
5. `min_build`: 방금 받은 답이면 꼭 업데이트 창, 아니면 뜨지 않는다.
6. 곡 목록의 한 줄: 문구(한국어 · 영어), "나중에", "업데이트"가 창을 연다. 폰에서는 없다.
7. 설정 창의 "버전" 줄.
8. 포장 도구가 `latest.json`을 만들고 그 값이 설치 파일과 맞는다.

## Out of scope

- 바뀐 부분만 내려받기(차분 업데이트), 배경에서 저절로 설치.
- Mac.
