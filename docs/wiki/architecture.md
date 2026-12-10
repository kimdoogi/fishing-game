# 아키텍처 — 노드 트리, 데이터 흐름, 입력 라우팅

> 한 줄 요약: 씬 파일 없이 `main.gd`가 코드로 월드 전체(바다·배·플레이어·낚시·HUD·오버레이)를 조립하고, 상태는 `Game` 한 곳, 정적 표는 `Data` 한 곳에 모은다.

**관련 파일**
- [src/main.gd](../../src/main.gd) — 조립, 시그널 연결, 입력 일부, 디버그 플래그, 셀프테스트
- [src/game.gd](../../src/game.gd) — 크루 공용 상태 (저장 대상)
- [src/data.gd](../../src/data.gd) — 정적 표 (어종·구역·배·랜드마크·육지)
- [src/boat/boat.gd](../../src/boat/boat.gd) — 배와 "고스트 갑판"
- [src/player/player.gd](../../src/player/player.gd) — 1인칭 플레이어
- [src/fishing/fishing.gd](../../src/fishing/fishing.gd) — 낚시 상태 기계와 손 리그
- [src/ui/hud.gd](../../src/ui/hud.gd), [src/ui/menu.gd](../../src/ui/menu.gd), [src/ui/chart.gd](../../src/ui/chart.gd), [src/ui/dex.gd](../../src/ui/dex.gd) — 화면
- [scenes/main.tscn](../../scenes/main.tscn) — `Main` 노드 하나에 `main.gd`만 붙어 있다
- [project.godot](../../project.godot) — 1600×900, `canvas_items` 스트레치, Forward Plus

시스템별 세부: [systems/fishing.md](systems/fishing.md) · [systems/boats.md](systems/boats.md) · [systems/world.md](systems/world.md) · [systems/ui.md](systems/ui.md) · [systems/data.md](systems/data.md) · 테스트는 [testing.md](testing.md). 규칙·숫자의 기준은 [docs/design/game-design.md](../design/game-design.md).

---

## 1. 조립 순서와 노드 트리

`main.gd::_ready()` 순서: `_setup_input()` → `_setup_environment()` → Game → Ocean → Boat(+BoatTank) → Regions → Atmosphere → Harbor → Player(+Fishing) → Thumbs → Hud → Menu → Chart → Dex → 시그널 연결 → `_setup_scenery()` → `_parse_args()` → 마우스 캡처.

모든 스크립트는 `class_name` 없이 `preload("res://...")` 상수로 서로를 참조한다. 의존성은 생성 직후 프로퍼티 대입(`boat.ocean = ocean` 등)으로 주입한다 — 따라서 **`add_child` 전에 대입해야 하는 것**(예: `boat.ocean`, `player.boat`, `fishing.player`)이 있다. `_ready()`에서 바로 쓰기 때문이다.

```
Main (Node3D, main.gd)
├─ WorldEnvironment            env: ProceduralSkyMaterial 하늘, 안개, 글로우, filmic
├─ DirectionalLight3D (sun)    그림자 120 m
├─ Game (Node, game.gd)        상태 + signal changed
├─ Ocean (ocean.gd)            process_priority = -20
│   └─ inner 격자 / outer 스커트 MeshInstance3D (카메라를 따라 4.5 m 스냅)
├─ Boat (boat.gd)              process_priority = -10
│   ├─ BoatGhost (StaticBody3D, top_level, GHOST_ORIGIN, layer 2)  ← 갑판 충돌체 복사본
│   ├─ Visual (선체 모델·소품 또는 블록아웃)
│   ├─ CPUParticles3D (굴뚝 연기)
│   └─ BoatTank (hold_tank.gd)  배 위 수조, 위치 = hull["tank"]
├─ Regions (regions.gd)        구역별 루트: coral / fog / storm / ice / trench / beyond
├─ Atmosphere (atmosphere.gd)  구름·별·비·번개
├─ Harbor (harbor.gd)          HarborGround(StaticBody3D, layer 1) + 건물·잔교·방파제
├─ Player (player.gd)
│   ├─ Body (CharacterBody3D, top_level)   collision_layer 0, mask = 1(육지) 또는 2(고스트)
│   ├─ Camera3D                            fov 80, far 8000
│   │   └─ Rod (Node3D) … 손 모델/낚싯대 마디 (fishing.gd가 붙임)
│   └─ Fishing (fishing.gd)                찌·착지 고리·줄·물결·손에 든 물고기 (모두 top_level)
├─ Thumbs (thumbs.gd)          어종별 SubViewport 53개
├─ Hud (CanvasLayer)           layer 기본값, 오버레이가 열리면 통째로 숨김
├─ Menu (CanvasLayer, layer 10)  수산시장·낚시점
├─ Chart (CanvasLayer, layer 10) 전체 해도 (M)
├─ Dex (CanvasLayer, layer 10)   도감 (Tab)
├─ DockTank (hold_tank.gd, style "cooler")  잔교의 아이스박스 (6.7, 1.5, 3.5)
├─ island_village / buoy / shark            Assets.load_fitted 홀더 (main이 직접 움직임)
└─ (--ext 플래그일 때) Camera3D              외부 카메라, make_current
```

### 처리 순서 (`_process`)

Godot는 `process_priority` 오름차순, 같으면 트리(전위) 순서로 돈다.

| 순서 | 노드 | 이유 |
|---|---|---|
| 1 | Ocean (-20) | `time`을 먼저 올려 GPU 셰이더(`wave_time`)와 CPU `get_height()`가 같은 프레임 시간을 쓰게 한다 |
| 2 | Boat (-10) | 이번 프레임 파도 높이로 배 변환을 확정 |
| 3 | Main (0, 루트라 0순위 중 처음) | 탐험 칸 공개, 수조 갱신, 주유 감지, HUD 텍스트 대입, 스크린샷 |
| 4 | Regions, Atmosphere, Harbor | 카메라 위치 기준 애니메이션·분위기 |
| 5 | Player → Fishing | 플레이어가 배 변환으로 뷰를 놓은 뒤, 낚시가 그 카메라 기준 낚싯대 끝을 읽는다 |
| 6 | Hud, Menu, Chart, Dex … | 그리기 |

- Main이 HUD에 넣는 `hint_text`(예: `fishing.status`)는 **한 프레임 전** 값이다. 의도된 지연은 아니지만 문제는 없다.
- 플레이어 물리 몸체는 `_physics_process`(60 Hz)에서 움직이고, 뷰는 `_process`에서 `Engine.get_physics_interpolation_fraction()`으로 보간한다.

## 2. 데이터 흐름

```mermaid
flowchart LR
    Data[["Data (data.gd)<br/>정적 표: FISH, ZONES, LOOKS,<br/>BOATS, ZONE_NEEDS, LAND_RECTS,<br/>features()"]]
    Game[("Game (game.gd)<br/>money, hold, boat, fuel,<br/>stamina, levels, dex,<br/>explored, trail")]
    Main{{"Main (main.gd)"}}
    Ocean["Ocean<br/>get_height()"]
    Boat["Boat<br/>set_hull, 엔진, 부력"]
    Player["Player<br/>몸체 + 카메라"]
    Fishing["Fishing<br/>상태 기계"]
    Atmo["Atmosphere"]
    Regions["Regions"]
    HUD["Hud"]
    Over["Menu / Chart / Dex"]
    Thumbs["Thumbs"]

    Ocean -- 파도 높이 --> Boat
    Ocean -- 파도 높이 --> Fishing
    Boat -- set_boat(): 항적 --> Ocean
    Atmo -- set_look / set_wave_scale --> Ocean
    Data --> Atmo
    Data --> Regions
    Data --> Boat
    Data --> Fishing
    Data --> Over
    Boat -- "gate(bow) → zone_block()" --> Game
    Boat -- "fuel / stamina 소모" --> Game
    Fishing -- "record(), add_catch(), level()" --> Game
    Over -- "buy(), buy_boat(), sell_all()" --> Game
    Game -- "signal changed" --> Main
    Main -- "set_hull, speed_mult" --> Boat
    Boat -- "bumped / blocked / ran_dry" --> Main
    Main -- "hint_text, message_text" --> HUD
    Player -- "boat 변환으로 뷰 배치" --> Boat
    Fishing -- "player.cam, locked, shake" --> Player
    Thumbs -- 텍스처 --> HUD
    Thumbs -- 텍스처 --> Over
    Game -- 폴링 --> HUD
```

| 연결 | 방식 | 내용 |
|---|---|---|
| Game → Main | `signal changed` → `_on_game_changed()` | 엔진 업그레이드를 `boat.speed_mult = 1 + 0.25·lv`로 반영, `game.boat`가 바뀌면 플레이어를 잔교로 내리고 `boat.set_hull()` + 수조 재배치 |
| Boat → Main | `bumped(strength)` | 화면 흔들림 `clamp(strength·0.12, 0.15, 0.8)` + "쿵! 배가 부딪쳤다" |
| Boat → Main | `blocked(reason)` | `player.say(reason)` (구역 진입 거부 이유) |
| Boat → Main | `ran_dry("fuel"/"stamina")` | 구조 요청 안내 메시지 |
| Main → Boat | `boat.gate: Callable` | `func(p): return game.zone_block(Data.zone_at(p))` — 배는 Game을 모르는 채로 구역 제한을 묻는다 |
| Main → Player | `player.find_tank: Callable` | 손 닿는 수조(배 위 / 잔교) 또는 `null` |
| HUD / Menu / Chart / Dex → Game | 매 프레임 폴링 또는 열 때·버튼 후 재구성 | 시그널을 구독하지 않는다 |
| Fishing → Game | 직접 호출 | `record()`(착지 순간), `add_catch()`(E), `level()` |

Main이 매 프레임 하는 일 (`_process`): 외부 카메라 추적 → 부표·상어 위치 → 0.4초마다 `game.reveal(플레이어 xz)`와(정박 중이 아니면) `game.add_trail(배 xz)` → 두 수조에 `show_items(game.hold)` → 정박으로 바뀐 순간 `game.refuel()` → HUD에 `peek_open`, `hint_text = _hint()`, `message_text`(낚시 메시지 우선, 없으면 `player.notice`), `set_overlay_open()` → `--shot` 처리.

## 3. 고스트 갑판 (움직이는 배 위를 걷기)

배는 **키네마틱**이다(물리 바디 아님). 흔들리는 노드 위에서 `CharacterBody3D`를 걷게 하면 미끄러지고 튀므로, 갑판 충돌체를 **움직이지 않는 복사본**으로 따로 둔다.

| 요소 | 값 / 위치 |
|---|---|
| `BoatScript.GHOST_ORIGIN` | `Vector3(0, -2000, 0)` — 월드 아래 멀리 |
| `BoatScript.GHOST_LAYER` | `2` (육지 `WORLD_LAYER`는 `1`) |
| 고스트 바디 | `Boat/BoatGhost` — `top_level = true`라 배가 움직여도 제자리. 충돌체는 `HULLS[id]["colliders"]`로 `set_hull()`이 만든다 |
| 플레이어 몸체 | `collision_layer = 0`, `collision_mask` = 승선 시 2, 육지 1 (`player._place(on_boat, pos)`가 바꿈) |
| 배 기준 로컬 좌표 | `player.local_position() = body.global_position - GHOST_ORIGIN` |
| 화면 위치 | `player.global_transform = Transform3D(tilt, boat.global_transform * local)` |
| 기울기 | `tilt = Basis(UP, boat.yaw).slerp(boat_basis, SWAY)`, `SWAY = 0.75` — 배 기울기의 75%만 시야에 반영 |
| 시선 | 승선 중 `look_yaw`는 **배 머리 기준 상대각**. 탈 때 `look_yaw -= boat.yaw`, 내릴 때 `+= boat.yaw` |

배의 특정 지점으로 플레이어를 옮길 때는 항상 `player._place(true, GHOST_ORIGIN + boat.<x>_local)` 형식이다 (`helm_local`, `spawn_local`, `gangway_local`, `tank_local`). 멀티플레이 동기화도 "배 변환 + 배 기준 로컬 좌표"만 보내면 되도록 설계됐다([game-design.md §9](../design/game-design.md)).

주의: 배가 없을 때(`hull_id == ""`) 고스트에는 충돌체가 없다. 이때 승선 위치로 `_place(true, …)`하면 플레이어가 고스트 공간에서 끝없이 떨어진다(디버그 플래그 `--at`/`--aboard`는 반드시 `--boat` 뒤에).

## 4. 입력 라우팅

### 액션 (`main._setup_input`, physical keycode)

| 액션 | 키 | | 액션 | 키 |
|---|---|---|---|---|
| `move_forward` | W | | `interact` | E |
| `move_back` | S | | `engine` | R |
| `move_left` | A | | `rod` | Q |
| `move_right` | D | | `map` | M |
| `jump` | Space | | `dex` | Tab |
| `sprint` | Shift | | `tow` | T |

`ui_cancel`(Esc)은 Godot 기본 액션. 마우스 버튼은 액션이 아니다 — 낚시는 `Input.is_mouse_button_pressed()`를 **폴링**한다.

### 누가 무엇을 처리하나

Godot는 `_input` → (GUI) → `_unhandled_input` 순서로, 같은 단계에서는 **트리 역순**(나중에 추가된 노드, 자식이 먼저)으로 전달한다. 그래서 Dex/Chart/Menu의 `_input`이 Player·Main보다 먼저 본다.

| 단계 | 노드 | 처리하는 것 | handled? |
|---|---|---|---|
| `_input` | Menu | 열려 있으면 `ui_cancel` 또는 `interact` → `close()` | 예 |
| `_input` | Chart, Dex | 열려 있으면 `ui_cancel` → `close()` | 예 |
| `_input` | Player | (`input_enabled`일 때만) 마우스 이동 → 시선 (캡처 중·수조 보기 아님) / 캡처 안 된 상태의 클릭 → 캡처 / `ui_cancel` → 마우스 풀기 | 아니오 |
| `_input` | Main | ① 수조 보는 중 `interact`/`ui_cancel` → 보기 종료 ② `tow`: 승선·배 있음·정박 아님·오버레이 없음 → 견인 ③ `map` → Chart 토글 ④ `dex` → Dex 토글 | 예 |
| `_unhandled_input` | Fishing | (`input_enabled`) `rod`(조타 중 아님) → 꺼내기/넣기/회수, `LANDED`에서 `interact` → 어창에 넣기 | 예 |
| `_unhandled_input` | Player | (`input_enabled`) `interact` → `_interact()`; 조타 중 `engine`/`move_forward`/`move_back`/`jump` → 시동·기어±1·기어 정지 | **아니오** |
| `_unhandled_input` | Main | `interact` + 오버레이 없음 + `input_enabled` + 낚시 IDLE + 시장/낚시점 4.5 m 안(육지) → `menu.open()` | 예 |
| 폴링 | Player `_physics_process` | `Input.get_vector(move_*)` → 걷기 / 조타 중이면 키(A/D)와 노(W/S) | — |
| 폴링 | Fishing `_process` | 좌·우클릭 상태, 싸움 중 `Input.get_axis("move_left","move_right")` | — |

- `player._interact()`는 이벤트를 handled 처리하지 않는다. 그래서 같은 E가 Main까지 내려가지만, Main은 `fishing.busy()`·승선 여부·거리로 걸러진다.
- `_interact()` 우선순위: 조타 중이면 키 놓기 → (작은 배에서 노와 수조가 둘 다 닿으면) 더 가까운 쪽 → 조타석 → 수조 보기 → 내리기(`can_disembark`) → 타기(`can_board`). 싸움 중(`locked`)이나 수조 보는 중에는 무시.
- `Main._toggle(o)`: 열려 있으면 닫고, 아니면 다른 오버레이가 없고 낚시가 `BITE`/`FIGHT`가 아닐 때만 연다.

### 오버레이 열기/닫기와 마우스 캡처

| 시점 | 동작 |
|---|---|
| 시작 | `--shot`이 없고 오버레이가 안 열렸으면 `MOUSE_MODE_CAPTURED` |
| 오버레이 `open()` | `is_open = true`, 루트 Control 표시, `player.input_enabled = false`, `MOUSE_MODE_VISIBLE` |
| 오버레이 `close()` | 반대로 `input_enabled = true`, `MOUSE_MODE_CAPTURED` |
| 오버레이 열림 동안 | Main이 `hud.set_overlay_open(true)` → HUD 전체 숨김. `input_enabled == false`라 Player·Fishing 입력 무시 |
| Esc (오버레이 없음) | Player `_input`이 마우스를 풀기만 한다 (일시정지 없음) |
| 마우스 풀린 상태에서 클릭 | Player가 다시 캡처. Fishing은 캡처가 풀린 동안 `_armed = false`로 두어 **그 클릭이 캐스팅으로 번지지 않게** 한다(버튼을 한 번 뗀 뒤에야 다시 무장) |

`player.input_enabled`가 "지금 게임 조작을 받는가"의 단일 스위치다. 새 화면을 만들 때도 이 규칙을 따른다([systems/ui.md](systems/ui.md#새-화면-추가하기)).

## 5. 상태는 어디에 있나 (저장 파일에 들어갈 것)

`game.gd` 머리 주석: "Everything here is what a save file (and later the host's authoritative state) will hold." 저장/불러오기는 아직 없다([game-design.md §10](../design/game-design.md)).

| 위치 | 필드 | 저장? |
|---|---|---|
| `Game` | `money`, `hold`(각 `{name,id,cm,price,variant}`), `boat`, `fuel`, `stamina`, `levels`, `dex`(`{id: {count,best,variants}}`), `rewarded`, `explored`(PackedByteArray 70×111), `trail`, `bonus_fish` | 예 (지금은 `bonus_fish`가 게임 시작마다 바뀜) |
| `Game` | `explored_version` | 아니오 (캐시 무효화용 카운터) |
| `Boat` | `global_position`, `yaw`, `moored`, `engine`, `gear`, `speed` | 저장하려면 추가해야 함 (지금은 Game 밖) |
| `Player` | `aboard`, 몸체 위치(육지 월드 좌표 / 고스트 좌표), `look_yaw/pitch`, `at_helm` | 저장하려면 추가해야 함 |
| `Fishing` | 상태 기계 전부 | 아니오 (일시적) |
| `Data` | 모든 표 | 아니오 (코드 상수) |
| `Data._features` | 구역 랜드마크 | 아니오 (고정 시드로 매번 같게 재생성) |

## 6. 규칙 요약 (이 구조를 깨지 않으려면)

- 숫자·표는 `Data`/`Game` 상수에 두고, 바꾸면 [game-design.md](../design/game-design.md)도 같이 고친다(문서 머리말 규칙).
- 물에 뜨는 것은 모두 `ocean.get_height(x, z)`로 높이를 얻는다. 셰이더와 같은 식이라 렌더된 수면과 일치한다([systems/world.md](systems/world.md#5-바다)).
- 배 위에 있는 것을 다룰 때는 "고스트 로컬 좌표"와 "배 시각 좌표(`boat.global_transform * local`)"를 혼동하지 않는다.
- 랜드마크 위치는 `Data.features(zone)` 하나가 월드·충돌·해도 모두의 출처다.
- 생성 모델은 없을 수 있다. `Assets.load_fitted()`가 `null`이면 대체물(블록아웃·프록시)로 가는 경로를 항상 둔다.

관련 문서: [decisions.md](decisions.md) (왜 이렇게 했나), [conventions.md](conventions.md) (코드 규칙), [asset-pipeline.md](asset-pipeline.md) (모델 만들기), [status.md](status.md) (현재 구현 현황).
