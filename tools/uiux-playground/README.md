# HumTrack UI 실험실

Skullet과 StageShow를 실제로 사용한 로컬 체험 화면. 제품의 녹음·분석·저장 기능을 호출하지 않으며, 예시 데이터로만 동작한다. 기존 앱/랜딩/서버 소스는 수정하지 않았다.

## 실행

현재 PC에는 의존성과 프로젝트 내부 StageShow 스킬이 준비돼 있다.

```powershell
cd C:\src\humming-v2\tools\uiux-playground
npm run dev
```

미리보기: http://127.0.0.1:5188/

- StageShow 탭: 허밍 → 멜로디 → 반주 → 저장의 반복 소개 애니메이션. `다시 보기`로 재시작한다. 시스템의 동작 줄이기 설정에서는 완성된 곡을 정지 화면으로 보여 준다.
- Skullet 탭: `로딩 체험하기`, `실패 상태 보기`, `다시 시도`, 로딩 효과 선택을 직접 사용한다. 실제 네트워크·분석 성능을 표현하는 예제가 아니다.
- 좁은 화면에서는 별도 358px 구성을 사용한다. Flutter 앱의 세로 화면을 제안하거나 제품 지원 상태를 나타내지 않는다.

## 준비한 도구

| 도구 | 역할 | 이번 상태 |
|---|---|---|
| Skullet 0.0.3 | 콘텐츠를 측정하는 웹 로딩 자리 표시자 | 실제 패키지로 체험 구현 |
| StageShow skill 1.1.0 | React 기반 제품 소개 UI와 커서 동작 | 프로젝트 내부에 내려받고 실제 kit 사용 |
| UI Craft (educlopez/ui-craft) | 웹 UI 설계·개선·검수 스킬과 선택적 품질 검사 MCP | 프로젝트 루트 `.agents/skills/ui-craft/`에 기본 스킬 설치; CLI/MCP 미연결 |

다음 요청에서도 `skills/stageshow/SKILL.md`를 읽어 StageShow 작업을 이어갈 수 있다. 이 위치는 프로젝트 전용 보관 위치이며 전역 스킬 검색에 자동 등록했다고 가정하지 않는다.

## UI Craft 검토

확인한 주소는 https://skills.smoothui.dev/ 이고 저장소는 https://github.com/educlopez/ui-craft 이다. 같은 이름의 다른 저장소와 구분한다.

HumTrack에서는 기존 색상·크기 기준을 유지하며 화면 우선순위, 문구, 상태, 반응형, 접근성을 검토하는 용도로 적합하다. StageShow는 소개 장면을 만들고, Skullet은 실행 중인 웹의 로딩 상태를 처리하므로 역할이 겹치지 않는다.

UI Craft의 기본 스킬 설치와 CLI/MCP 설치는 다르다. 스킬만 받았다고 검사 MCP가 연결되는 것은 아니다. 공식 스킬은 네이티브 모바일 앱을 별도 범위로 안내하므로 Flutter는 HIG/Material, Flutter 접근성·실기기 검증을 기준으로 삼는다. 자동 점수만으로 실제 사용성을 입증하지 않는다.

2026-11-04 사용자 요청으로 UI Craft 기본 스킬을 설치했다. 루트 `AGENTS.md`가 `.agents/skills/ui-craft/SKILL.md`, `.ui-craft/brief.md`, `.ui-craft/tokens.md`를 읽도록 연결한다. 설치 원본과 고정 커밋은 `ui-craft-installation.json`에 기록했다. 전역 설정이나 선택적 MCP·훅은 변경하지 않았다.

세 프로젝트 원본은 MIT 라이선스를 명시한다. StageShow에 포함된 다른 제품의 로고/상표에는 별도 조건이 있으므로 체험 장면에는 사용하지 않았다.

## 폴더와 검증

- `src/`: 작성한 체험 화면, `PLAN.md`: 구성 의도.
- `skills/`: 내려받은 StageShow 원본과 자체 실행 의존성 (git 제외).
- `temp/`, `evidence/`, `dist/`, `node_modules/`: 프로젝트 내부 생성물 (git 제외).
- `npm run build`: TypeScript + 프로덕션 빌드.
- `node verify.mjs`: 설치된 Chrome으로 로딩·실패·재시도·작은 화면·동작 줄이기를 확인하고 `evidence/`에 결과를 남긴다.
- StageShow의 `film.mjs`로 넓은/좁은 화면의 반복 동작을 확인한다. 검증 범위와 한계는 `REHEARSAL.md`에 기록한다.

다른 PC에서 준비하려면 StageShow 공식 `benjitaylor/skills`의 `stageshow/`를 이 폴더의 `skills/stageshow/`에 설치하고 각 폴더에서 의존성을 설치한다. npm 캐시·임시 폴더도 이 프로젝트 안을 사용한다. 결제나 API 키가 필요한 체험은 아니다.

공식 출처: https://github.com/lochie/skullet · https://github.com/benjitaylor/skills · https://skills.smoothui.dev/
