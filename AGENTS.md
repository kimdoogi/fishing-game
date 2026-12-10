# AGENTS.md — 이 저장소에서 일하는 에이전트를 위한 안내

**만선!** — 배 나온 아저씨들의 1인칭 협동 낚시 탐험 게임. Godot 4.7.2 / GDScript.

## 시작할 때 읽을 것 (순서대로)

0. [docs/README.md](docs/README.md) — 모든 문서가 어디 있는지 (기획·위키·에셋 카탈로그·스크린샷)
1. [docs/wiki/README.md](docs/wiki/README.md) — 위키 지도와 위키 쓰는 규칙
2. [docs/wiki/status.md](docs/wiki/status.md) — 지금 되는 것 / 부족한 것
3. [docs/wiki/roadmap.md](docs/wiki/roadmap.md) — 다음 할 일
4. [docs/wiki/conventions.md](docs/wiki/conventions.md) — 작업 절차와 금지 사항
5. 고칠 영역의 `docs/wiki/systems/*.md`, 규칙 숫자는 [docs/design/game-design.md](docs/design/game-design.md)

## 실행과 검사

테스트는 사용자의 화면을 방해하지 않도록 진행한다. 문법 검사·임포트는 headless로, 그래픽·입력 검증은 별도 Windows 데스크톱에서 실행하는 tools/test_hidden.py로 한다. 게임 변경과 검증이 모두 끝나면 플레이용 게임 창을 최종 버전으로 한 번만 연다.

```powershell
$py = "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe"
$GD = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
& $GD --path .                                  # 게임 실행
& $GD --headless --path . --import              # 에셋 가져오기
& $GD --headless --path . --check-only --script res://src/main.gd   # 문법 검사 (파일마다)
& $py tools/test_hidden.py --resolution 1280x720 -- --selftest                  # 자가 테스트 (SELFTEST 줄 확인)
& $py tools/test_hidden.py --resolution 1600x900 -- --shot=C:\tmp\a.png --frames=120 --at=coral   # 스크린샷
```

디버그 플래그 전체는 [docs/wiki/testing.md](docs/wiki/testing.md) 또는 `src/main.gd` 맨 위.

## 꼭 지킬 것

- **이미지 생성은 codex CLI로.** ElevenLabs 이미지 도구는 쓰지 않는다 (사용자 지시).
- 3D 에셋은 Tripo. 같은 에셋에 유료 작업을 두 번 내지 않는다. 절차는 [docs/wiki/asset-pipeline.md](docs/wiki/asset-pipeline.md).
- 낚시는 낚싯대로만. 캐릭터는 배 나온 아저씨. 1인칭. (결정 기록: [docs/wiki/decisions.md](docs/wiki/decisions.md))
- 고친 뒤 자가 테스트와 스크린샷으로 확인하고, `docs/wiki/status.md`와 `docs/wiki/history.md`를 같이 고친다.
- 확인 못 한 것은 "확인 안 됨"이라고 적는다.

## 구조 한 줄 요약

`src/main.gd`가 코드로 월드를 조립한다(씬 파일 없음). 정적 표는 `src/data.gd`, 크루 상태는 `src/game.gd`, 배 `src/boat/`, 플레이어 `src/player/`, 낚시 `src/fishing/`, 바다 `src/ocean/`, 구역·대기·수조 `src/world/`, 화면 `src/ui/`. 생성 모델은 `assets/models/`, 아이콘 `assets/ui/icons/`.
