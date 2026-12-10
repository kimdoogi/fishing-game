# 만선! 위키 — 여기서 시작

> 이 위키는 사람과 LLM 에이전트(Claude Code, Codex 등)가 **대화 기록 없이도** 이 저장소를 이어서 작업하기 위한 기록이다.
> 새 환경에서 작업을 시작하면 이 페이지 → [status.md](status.md) → [roadmap.md](roadmap.md) 순서로 읽는다.

> 위키 밖의 문서(기획·컨셉 아트·에셋 카탈로그·스크린샷)까지 포함한 전체 지도는 [docs/README.md](../README.md).

## 한눈에

- **게임**: 배 나온 아저씨들의 1–4인 1인칭 협동 낚시 탐험. 부두 낚시에서 시작해 나룻배 → 통통배 → 연안 어선으로 갈아타며 먼 바다로 나가 물고기 53종을 모은다.
- **엔진**: Godot 4.7.2, GDScript. 씬 파일 없이 `src/main.gd`가 코드로 월드를 조립한다.
- **실행**: 루트 [README.md](../../README.md)의 "실행". 테스트·디버그 플래그는 [testing.md](testing.md).
- **기획의 기준**: [docs/design/game-design.md](../design/game-design.md) (규칙·숫자). 톤·컨셉은 [docs/design/concept.md](../design/concept.md).

## 페이지

| 페이지 | 내용 | 언제 읽나 |
|---|---|---|
| [status.md](status.md) | 지금 되는 것 / 임시인 것 / 없는 것, **점검 결과(부족한 부분)** | 작업 시작 전 항상 |
| [roadmap.md](roadmap.md) | 다음에 할 일, 우선순위와 완료 기준 | 무엇을 할지 고를 때 |
| [history.md](history.md) | 지금까지 한 일의 연대기 | 왜 이렇게 생겼는지 궁금할 때 |
| [decisions.md](decisions.md) | 굳어진 결정과 이유 (바꾸려면 여기부터) | 구조·도구를 바꾸고 싶을 때 |
| [conventions.md](conventions.md) | 코드·문서·에셋 규칙, 작업 절차 | 코드를 고치기 전 |
| [asset-pipeline.md](asset-pipeline.md) | codex 이미지 → Tripo 3D → Godot, 아이콘 자르기, 손 모델 분리 | 에셋을 만들 때 |
| [architecture.md](architecture.md) | 노드 구조, 데이터 흐름, 입력 처리, 저장 대상 | 코드 구조 파악 |
| [systems/fishing.md](systems/fishing.md) | 낚시 상태 기계, 싸움 공식, 손 애니메이션 | 낚시를 고칠 때 |
| [systems/boats.md](systems/boats.md) | 배 종류, 부력, 엔진·연료·노, 충돌, 구역 제한 | 배를 고칠 때 |
| [systems/world.md](systems/world.md) | 구역, 랜드마크, 대기 전환, 바다 셰이더, 항구 | 월드를 고칠 때 |
| [systems/ui.md](systems/ui.md) | 디자인 시스템, HUD, 해도, 도감, 상점 | 화면을 고칠 때 |
| [systems/multiplayer.md](systems/multiplayer.md) | 세션·동기화·아바타·세이브·스팀 연결 | 멀티·저장을 고칠 때 |
| [systems/data.md](systems/data.md) | 데이터 표, 게임 상태, 물고기 추가하는 법 | 콘텐츠를 늘릴 때 |
| [testing.md](testing.md) | 실행·검사·자가 테스트·스크린샷 | 고친 뒤 확인할 때 |

## 위키를 쓰는 규칙 (중요)

1. **작업이 끝나면 위키도 끝난다.** 기능을 넣거나 바꾸면 같은 작업 안에서 `status.md`(현황)와 `history.md`(한 줄 기록)를 고친다. 구조가 바뀌면 해당 `systems/*.md`도.
2. **숫자는 한 곳에.** 게임 규칙의 숫자는 `game-design.md`와 `src/data.gd`/`src/game.gd`가 같아야 한다. 어긋나면 코드가 진실이고, 문서를 고친다(의도가 다르면 결정을 `decisions.md`에 남긴다).
3. **"됐다"는 확인한 뒤에.** 실행 확인(자가 테스트 + 스크린샷)을 하지 않은 것은 status에 "확인 안 됨"으로 적는다.
4. **사용자 결정은 decisions.md에.** 사용자가 정한 방향(예: 이미지는 codex CLI로)은 날짜와 함께 남긴다.
5. **LLM이 바로 쓸 수 있게.** 경로는 저장소 기준 상대 링크, 명령은 복사해서 바로 실행되게, 추측은 "추정"이라고 표시한다.
