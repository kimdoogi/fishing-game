# 문서 지도 — 만선! (가제)

> 이 저장소의 모든 문서가 어디 있는지. 처음이면 **기획서 → 위키 README → 위키 status** 순서로 읽는다.
> 에이전트(Claude Code, Codex 등)는 루트의 [AGENTS.md](../AGENTS.md)부터.

## 폴더

```
docs/
├── README.md            ← 이 파일
├── design/              기획: 무엇을 만드는가
│   ├── game-design.md   기획서 v1.0 — 규칙과 숫자의 기준
│   ├── concept.md       컨셉: 톤, 캐릭터, 차별점, 시장
│   ├── references.md    경쟁작·레퍼런스 조사
│   └── multiplayer.md   멀티플레이·세이브 설계
├── wiki/                LLM 위키: 어디까지 했고 어떻게 생겼고 다음에 뭘 하나
│   ├── README.md        위키 입구, 페이지 목록
│   ├── status.md        현황 + 점검 결과(부족한 부분)
│   ├── roadmap.md       다음 할 일 (P0–P3)
│   ├── history.md       작업 이력
│   ├── decisions.md     굳어진 결정과 이유
│   ├── conventions.md   코드·문서·에셋·git 규칙
│   ├── asset-pipeline.md  codex → Tripo → Godot 에셋 만드는 법
│   ├── architecture.md  코드 구조, 데이터 흐름
│   ├── testing.md       실행·자가 테스트·스크린샷
│   └── systems/         시스템별: fishing, boats, world, ui, data, multiplayer
├── assets/
│   └── catalog.md       3D 모델 카탈로그 (자동 생성)
├── art/                 컨셉 아트 (codex CLI) + 프롬프트
└── screenshots/         단계별 게임 화면 (01–12)
```

## 무엇을 찾을 때 어디를 보나

| 알고 싶은 것 | 문서 |
|---|---|
| 게임이 어떤 게임인지, 톤과 캐릭터 | [design/concept.md](design/concept.md), 컨셉 아트 [art/](art/) |
| 배 가격, 출항 시간, 물고기 53종, 업그레이드 숫자 | [design/game-design.md](design/game-design.md) |
| 멀티플레이·세이브 규칙 | [design/multiplayer.md](design/multiplayer.md), 코드는 [wiki/systems/multiplayer.md](wiki/systems/multiplayer.md) |
| 비슷한 게임과 차별점 | [design/references.md](design/references.md) |
| 지금 무엇이 되고 무엇이 없나 | [wiki/status.md](wiki/status.md) |
| 다음에 무엇을 하나 | [wiki/roadmap.md](wiki/roadmap.md) |
| 지금까지 무엇을 했나 | [wiki/history.md](wiki/history.md), 화면은 [screenshots/](screenshots/README.md) |
| 왜 이렇게 만들었나 (도구 선택 포함) | [wiki/decisions.md](wiki/decisions.md) |
| 코드가 어떻게 생겼나 | [wiki/architecture.md](wiki/architecture.md), [wiki/systems/](wiki/systems/) |
| 모델·이미지 만드는 법 | [wiki/asset-pipeline.md](wiki/asset-pipeline.md) |
| 어떤 모델이 있고 어디 쓰이나 | [assets/catalog.md](assets/catalog.md) |
| 실행·테스트하는 법 | 루트 [README.md](../README.md), [wiki/testing.md](wiki/testing.md) |

## 저장소의 다른 폴더

| 폴더 | 내용 |
|---|---|
| `src/` | 게임 코드 (GDScript, 씬 파일 없이 코드로 조립) |
| `assets/models/` | 게임에서 쓰는 3D 모델 (GLB, 디코드 완료) |
| `assets/ui/`, `assets/fonts/` | 아이콘·해도 그림, Noto Sans KR(본문)·검은고딕 Black Han Sans(제목·숫자·버튼, OFL) |
| `assets/ref/` | 에셋 원본: 참조 이미지(codex), `prompts/`, `tripo_raw/`(Tripo 원본), `renders/` |
| `tools/` | 에셋 도구: `unmeshopt.py`, `render4.py`, `locate.py`, `slice_icons.py`, `split_hands.py`, `make_catalog.py`, `inspect_model.gd` |

## 문서 규칙

- 숫자(가격·시간·확률)를 바꾸면 **기획서와 코드를 같이** 고친다. 위키 [status.md](wiki/status.md)의 T11 참고.
- 작업을 마치면 [wiki/status.md](wiki/status.md)와 [wiki/history.md](wiki/history.md)를 고친다.
- 모델을 추가하면 `python -I tools/make_catalog.py`로 카탈로그를 다시 만든다.
