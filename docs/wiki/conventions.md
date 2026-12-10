# 작업 규칙

## 작업 절차 (LLM·사람 공통)

1. [status.md](status.md)와 [roadmap.md](roadmap.md)를 읽고 할 일을 고른다.
2. 해당 `systems/*.md`를 읽는다. 규칙의 숫자는 [game-design.md](../design/game-design.md).
3. 고친다. 새 숫자는 `src/data.gd`(정적 표) 또는 `src/game.gd`(상태)에.
4. 검사한다 ([testing.md](testing.md)):
   - 고친 파일마다 `--check-only --script` 로 문법 검사
   - `--selftest` 전체 통과
   - 화면이 바뀌었으면 `--shot`으로 찍어서 **직접 본다**
5. [status.md](status.md), [history.md](history.md)를 고친다. 결정이 생겼으면 [decisions.md](decisions.md).
6. 확인 못 한 것은 "확인 안 됨"이라고 적는다. 추측을 사실처럼 쓰지 않는다.

## 코드

- GDScript, 탭 들여쓰기. 파일 맨 위에 `##` 주석으로 그 파일이 무엇인지.
- **타입 추론이 안 되는 곳은 명시**: 배열·딕셔너리에서 꺼낸 값, 타입 없는 변수의 속성은 `var x: float = ...`처럼 쓴다 (Godot 4.7은 `:=`로 추론 실패 시 파싱 에러).
- `Engine`은 전역 싱글턴 이름이라 enum 이름으로 쓰지 않는다(`EngineState`).
- 지역 변수 이름으로 `name`, `len`을 쓰지 않는다 (Node 속성·내장 함수와 겹침).
- 정적 데이터는 `src/data.gd` 상수, 실행 중 바뀌는 크루 상태는 `src/game.gd`. UI는 `src/ui/style.gd`의 색·폰트·박스만 쓴다(새 색을 즉석에서 만들지 않는다).
- 화면에 나오는 문자열은 한국어. (번역 테이블은 아직 없음 — T5)
- 새 디버그 플래그는 `main.gd`의 `_parse_args`와 파일 맨 위 목록, [testing.md](testing.md)에 같이 추가.

## 에셋

- 파일 이름: `snake_case`. 물고기 `fish_*`, 소품 `prop_*`, 배 `boat_*`, 항구 `harbor_*`.
- 생성 모델은 가장 긴 변이 1.0, 바닥 중심이 원점. 쓰는 곳에서 `Assets.load_fitted(이름, 미터, 회전)`으로 맞춘다.
- 방향 관례: 물고기는 Z축으로 눕고 머리가 +Z. 캐릭터·항구 건물은 앞면이 +X. 연안 어선 뱃머리 +Z. 예외는 [asset-pipeline.md](asset-pipeline.md)의 표에 기록.
- 원본(Tripo 다운로드)은 `assets/ref/tripo_raw/`, 참조 이미지·프롬프트는 `assets/ref/`. `assets/ref`와 `docs`에는 `.gdignore`가 있어 Godot가 가져오지 않는다.

## 문서

- 기획 숫자: `docs/design/game-design.md`. 현황: `docs/wiki/status.md`. 둘 다 고친 날짜를 적는다.
- 경로는 저장소 기준 상대 링크.
- 사용자 지시는 [decisions.md](decisions.md)에 "사용자" 출처로.

## 하지 말 것

- ElevenLabs 이미지 도구로 이미지를 만들지 않는다 (D1, 사용자 지시). 이미지는 codex CLI.
- Tripo 유료 작업을 같은 에셋에 두 번 제출하지 않는다 (idempotency key `fishing-<id>-v1` 유지).
- 확인 없이 "완료"라고 하지 않는다.

## git

- 저장소: https://github.com/kimdoogi/fishing-game (브랜치 `main`)
- 새 환경: `git lfs install` → `git clone` → Godot로 `--headless --import` 한 번 → 실행. `.godot/`는 커밋하지 않는다(가져오기 캐시).
- 모델·이미지·폰트·소리·네이티브 라이브러리(`*.glb *.png *.jpg *.ttf *.otf *.wav *.ogg *.blend *.dll *.so *.dylib`)는 `.gitattributes`에 따라 LFS로 간다. 새 바이너리 확장자를 쓰면 거기에 추가한다.
- Godot의 `*.import`, `*.uid` 파일은 커밋한다.
- 커밋·푸시는 사용자가 요청할 때만 한다. 작성자는 이 저장소 로컬 설정(`kimdoogi`, GitHub noreply 주소)을 쓴다.
