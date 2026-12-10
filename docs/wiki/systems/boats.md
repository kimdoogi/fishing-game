# 배 시스템

> 한 줄 요약: `boat.gd`의 `HULLS`가 배의 모양(충돌체·조타석·수조 자리)을, `Data.BOATS`가 값·속도·어창·연료를 정하고, 배는 파도 높이를 스프링으로 따라가는 키네마틱 노드로 움직인다.

**관련 파일**
- [src/boat/boat.gd](../../../src/boat/boat.gd) — 선체 정의, 엔진·기어·노, 조향, 충돌, 구역 게이트, 부력
- [src/data.gd](../../../src/data.gd) — `BOATS`, `BOAT_ORDER`, `ZONE_NEEDS`, `FUEL_PRICE`, `TOW_SHARE`, `LAND_RECTS`, `solids()`
- [src/game.gd](../../../src/game.gd) — `fuel`, `stamina`, `buy_boat()`, `refuel()`, `tow_fee()`, `pay_tow()`, `zone_block()`
- [src/main.gd](../../../src/main.gd) — `give_boat()`, `_fit_boat_tank()`, `_tow()`, 정박 시 주유, `boat.gate` 연결
- [src/player/player.gd](../../../src/player/player.gd) — 타기/내리기, 조타석, 노·키 입력
- [src/world/hold_tank.gd](../../../src/world/hold_tank.gd) — 갑판 위 수조
- [src/ui/hud.gd](../../../src/ui/hud.gd) — 조타 패널, 노 패널
- [tools/inspect_model.gd](../../../tools/inspect_model.gd) — 모델의 갑판 높이·폭 측정
- 기획: [game-design.md §3](../../design/game-design.md)

고스트 갑판(플레이어가 배 위를 걷는 방식)은 [architecture.md §3](../architecture.md#3-고스트-갑판-움직이는-배-위를-걷기).

---

## 1. 두 개의 표: 모양 vs 경제

| | `HULLS` (boat.gd) | `Data.BOATS` (data.gd) |
|---|---|---|
| 무엇 | 배 공간의 기하: 모델, 길이, 충돌체, 지점들 | 플레이어가 보는 수치: 이름, 가격, 등급, 어창, 속도, 연료/체력 |
| 누가 읽나 | `Boat.set_hull()`, `main._fit_boat_tank()` | `Game`(어창·연료·등급), `Boat.set_hull()`(`speed`), 낚시점 배 카드 |
| 키 | 같은 id: `rowboat`, `motorboat`, `trawler` | 같은 id + `BOAT_ORDER` 순서 |

### `Data.BOATS`

| id | name | price | tier | hold | speed (m/s) | fuel (분) | stamina (분) | icon |
|---|---|---|---|---|---|---|---|---|
| rowboat | 나룻배 | 800 | 1 | 8 | 3.0 | 0 | 4.0 | anchor |
| motorboat | 통통배 | 5,000 | 2 | 14 | 6.5 | 8 | 0 | engine |
| trawler | 연안 어선 | 20,000 | 3 | 24 | 9.0 | 12 | 0 | helm |

배가 없을 때(`game.boat == ""`) 어창은 `DOCK_HOLD = 5`(잔교 아이스박스), 등급 0.

### `HULLS` 필드

배 공간: 앞이 −Z, y = 0이 흘수선.

| 필드 | rowboat | motorboat | trawler | 의미 |
|---|---|---|---|---|
| `model` / `turn` | harbor_rowboat / 90° | boat_motorboat / 180° | boat / 180° | `Assets.load_fitted(model, length, turn)` |
| `length` | 4.2 | 7.0 | 14.0 | 모델 최장변, 파도 샘플 간격, 선회율, 충돌 샘플 |
| `half_beam` | 1.1 | 1.35 | 2.6 | 롤 샘플 폭, 충돌 반지름(최대 2.6) |
| `draft` | 0.4 | 0.5 | 0.75 | 모델을 이만큼 내림 |
| `deck` | 0.25 | 0.55 | 1.0 | `deck_y` (블록아웃용) |
| `rowing` | true | false | false | 노 젓는 배인가 |
| `eye_drop` | 0.55 | 0 | 0 | 조타석(노 자리)에서 눈높이를 낮춤 — 앉아서 젓기 |
| `wave_k` | 1.4 | 1.2 | 1.0 | 피치·롤 반응 배율 (작은 배일수록 크게) |
| `moor_x` | 1.7 | 1.25 | 0.0 | 정박 위치 `(moor_x, 0, 0)` |
| `colliders` | 5개 | 6개 | 7개 | `[centre, size, pitch°]` 박스 → 고스트 충돌체 |
| `helm` | (0, 0.25, 0.35) | (0, 0.55, 1.15) | (0, 1.0, 1.5) | 조타석/노 자리 |
| `spawn` | (0.3, 0.3, −0.6) | (0.5, 0.6, −0.6) | (1.5, 1.05, 0.4) | `--aboard`, 견인 후 위치 |
| `gangway` | (0.6, 0.3, 0) | (0.9, 0.6, 0) | (1.7, 1.05, 0.5) | 타고 내리는 지점 |
| `tank` / `tank_size` | (−0.45, 0.25, 1.25) / 0.55×0.32×0.45 | (−0.6, 0.55, −1.1) / 0.9×0.5×0.7 | (−1.6, 1.0, 1.0) / 1.3×0.75×0.9 | 수조 위치·크기 |
| `smoke` | 0 | (0.4, 2.8, 2.6) | (0.8, 4.3, 5.0) | 연기 방출 위치 |
| `props` | — | — | 노란 아저씨, 물대포, 양동이, 갈매기 | `[asset, metres, turn°, position]`, `idle` 애니메이션 자동 반복 |

## 2. `set_hull(id)`

1. 고스트 충돌체와 `Visual` 자식을 모두 지운다. 엔진 OFF, 기어 0, 속도 0, 노 0.
2. `id == ""`: 배 숨김, `hull = {}`, 바다의 항적을 `(0, −100, 0)`로 치움. 끝.
3. 아니면 `hull = HULLS[id]`에서 길이·폭·갑판·`rowing`·각 지점을 복사, `max_speed = Data.BOATS[id]["speed"]`.
4. 충돌체마다 `BoxShape3D`를 고스트에 추가(`rotation_degrees.x = pitch`).
5. 모델을 `y = −draft`로 붙인다. 없으면 `_build_placeholder()`(흰 선체 + 빨간 바닥 + 충돌체 박스).
6. 소품을 붙이고 `idle` 애니메이션 반복.
7. 연기 위치, `mooring_pos = (moor_x, 0, 0)`, `yaw = 0`, 그 자리로 이동, `moored = true`.

호출처: `main._ready`(시작 시 `game.boat`, 보통 `""`), `main.give_boat()`(디버그 `--boat`, 셀프테스트), `main._on_game_changed()`(낚시점에서 산 직후 — 승선 중이면 먼저 플레이어를 `pier_exit`로 내린다). 그 뒤 항상 `_fit_boat_tank()`.

## 3. 매 프레임 (`_process`, priority −10)

배가 없거나 `ocean == null`이면 아무것도 안 한다.

### 엔진과 기어

```
enum EngineState { OFF, STARTING, ON }
GEAR_NAMES = ["후진", "정지", "미속", "반속", "전속"]   # gear −1..3 → 인덱스 gear+1
GEAR_SPEED = [−0.3, 0.0, 0.3, 0.62, 1.0]               # × top speed
FUEL_RATE  = [0.55, 0.05, 0.3, 0.55, 1.0]              # 연료 분 / 실제 분
START_TIME = 1.1 s
```

| 동작 | 코드 |
|---|---|
| R (`toggle_engine`) | 노 배면 실패. OFF에서 연료 ≤ 0이면 `ran_dry("fuel")` 후 실패, 아니면 STARTING(1.1초 뒤 ON). STARTING/ON이면 OFF + 기어 0 |
| W / S (`shift(±1)`) | 노 배가 아니면 `gear = clamp(gear ± 1, −1, 3)`. **엔진이 꺼져 있어도 기어는 바뀐다**(움직이지는 않음) |
| Space | `gear = 0` |
| 연료 소모 | ON일 때만 `fuel −= FUEL_RATE[gear+1]·dt/60` (STARTING 중엔 안 씀). 0이 되면 OFF, 기어 0, `ran_dry("fuel")` |
| 업그레이드 | `top = max_speed · speed_mult` (`speed_mult = 1 + 0.25·engine`, 노 배는 1) |

### 노 젓기와 체력

- 조타석에서 W/S를 **누르고 있는 동안** `row → −input.y` (3/s). 앞으로 `row·top`, 뒤로는 절반 속도.
- `|row| > 0.05`이고 체력 > 0이면 `stamina −= dt/60`(1분 젓기 = 1분어치). 0이 되면 `ran_dry("stamina")`, 더 못 젓는다.
- `|row| ≤ 0.05`면 `stamina += 0.5·dt/60`(최대 `stamina_max()`), 즉 1초 쉬면 0.5초분 회복.
- 정박해 `refuel()`이 불리면 체력이 꽉 찬다.

### 속도

```
target = rowing ? (stamina > 0 ? row·top·(row ≥ 0 ? 1 : 0.5) : 0)
       : running() ? GEAR_SPEED[gear+1]·top : 0
accel  = 가속: 엔진 배 2.2 / 노 1.2
         감속(|target| < |speed|): 엔진 ON 1.6 / 노 0.8 / 엔진 꺼짐 0.45 (미끄러지듯 멈춤)
speed  = move_toward(speed, target, accel·dt)
```

### 조향

```
flow = clamp(|speed| / 3, 0, 1)
       엔진 ON이고 기어≠0이면 최소 0.45 (프로펠러 물살)
       노 배면 최소 0.8 (제자리 회전 가능)
dir  = |speed| > 0.3 ? sign(speed) : (gear ≠ 0 ? sign(gear) : 1)
turn_rate = 0.38 · sqrt(10 / max(length, 4))     # rowboat 0.59, motorboat 0.45, trawler 0.32 rad/s
steer = rudder · turn_rate · flow · dir
yaw  -= steer · dt
```

`rudder`(−1..1, +1 = 우현)는 조타석에서 A/D를 따라 2/s로 움직이고 놓으면 0으로 돌아간다. 키를 놓으면(E) `rudder = 0`, `row = 0`이지만 **기어는 그대로**라 배는 계속 간다. `heading() = fposmod(−yaw°, 360)` (0 = 북 = −Z, 시계방향), `knots() = speed·1.944`, `forward() = (−sin yaw, 0, −cos yaw)`.

### 정박 (moored)

| 항목 | 코드 |
|---|---|
| 풀림 | 정박 중 엔진 ON + 기어≠0, 또는 노 배에서 `|row| > 0.05` |
| 정박 중 | 속도 → 0 (4/s), yaw와 위치를 `mooring_yaw`/`mooring_pos`로 `1 − exp(−1.2·dt)`씩 끌어당김. 충돌·게이트 검사 안 함 |
| `can_dock()` | 정박 중이거나, 계류점에서 18 m 안 + `|speed| < 2` |
| 내리기 | `player.can_disembark()`: 승선·조타 아님·`can_dock()`·현문 2.2 m 안 → E → `boat.moor()`(엔진 OFF, 기어·키·노 0, `moored = true`) 후 플레이어를 `pier_exit`로 |
| 타기 | `player.can_board()`: 육지에서 현문의 월드 위치(`boat.global_transform * gangway_local`) 수평 4.6 m 안 → E |
| 주유 | Main이 `moored`가 false→true로 바뀐 프레임에 `game.refuel()`: 체력 가득, 연료는 `FUEL_PRICE = 30원/분`으로 돈 되는 만큼. 0.05분 넘게 넣었으면 "주유 N분 — M원" |

### 구역 게이트

`boat.gate`는 Main이 넣는 `Callable`: `func(p) → game.zone_block(Data.zone_at(p))`. 정박 중이 아니면 매 프레임:

1. 뱃머리 `bow = pos + fwd·length·0.5`로 게이트 호출.
2. 이유 문자열이 오면: 이번 이동을 버리고 `pos = 현재 위치 − fwd·0.4`, `speed = −|speed|·0.3`(튕겨 나옴).
3. `blocked(reason)` 시그널(3초 쿨다운) → Main → `player.say(reason)`.

`zone_block()`의 조건표(`Data.ZONE_NEEDS`: `[등급, 선체 보강]`)와 문구는 [data.md](data.md#zone_needs).

### 충돌 (`_collide`)

고체 목록 `_solids`는 `_ready`에서 한 번 만든다: `Data.solids()`(섬을 뺀 링 구역의 `solid` 랜드마크) + 등대섬 원 `{pos: ISLAND, r: ISLAND_LAND_R·0.9}`.

- 배를 세 점(뱃머리 `+0.42L`, 가운데, 고물 `−0.38L`)으로 보고, `R = min(half_beam, 2.6)`.
- 원 고체: 거리 < `r + R`이면 바깥으로 밀어냄.
- `Data.LAND_RECTS` 사각형(부두·마을·잔교·방파제 둘): `R`만큼 넓힌 사각형 안이면 가장 가까운 변으로 밀어냄.
- 맞은 순간 `|speed| > 1`이고 쿨다운(1초)이 끝났으면 `speed *= −0.3` + `bumped(|speed|)`. 그 밖의 접촉은 `speed`를 0.8/s로 줄이며 미끄러진다.

### 부력 (파도 위에 뜨기)

```
hl = 0.4·length,  hb = 0.8·half_beam
h_bow, h_stern = ocean.get_height(pos ± fwd·hl)
h_port, h_star = ocean.get_height(pos ∓ right·hb)

target_heave = 네 점 평균
target_pitch = atan2(h_bow − h_stern, 2hl)·0.8·wave_k + speed_t·0.035      (speed_t = speed/top)
target_roll  = atan2(h_star − h_port, 2hb)·0.7·wave_k − steer·0.22        (선회 시 기울기)
노 젓는 중이면 target_pitch += sin(5t)·0.015                               (스트로크)
```

부족감쇠 스프링(`v += ((target − x)·k − v·c)·dt`):

| 축 | k | c |
|---|---|---|
| heave | 22 | 5.5 |
| pitch | 16 | 4.5 |
| roll | 12 | 3.2 |

엔진 진동: STARTING `0.02·sin(47t) + 0.012·sin(23t)`, ON `(0.004 + 0.004·|GEAR_SPEED|)·sin(61t)` — y와 롤(×0.3)에 더한다.

최종 `global_transform = (Basis(UP, yaw) · Basis(RIGHT, pitch) · Basis(BACK, roll + shake·0.3), (x, heave + shake, z))`, 그리고 `ocean.set_boat(pos, fwd.xz, speed, length/2, half_beam)`로 셰이더 항적을 갱신한다.

## 4. 구조 요청 (견인)

| 항목 | 코드 |
|---|---|
| 입력 | T (`tow` 액션) — Main `_input`: 승선 중, 배 있음, **정박 아님**, 오버레이 없음. 연료/체력이 남아 있어도 된다(HUD 힌트는 바닥났을 때만 뜸) |
| 견인비 | `tow_fee() = max(100, round(hold_value()·0.25))` (`TOW_SHARE`) |
| 지불 (`pay_tow`) | 지갑에서 먼저, 모자라면 어창의 **가장 싼 물고기부터** 빼서 충당. 그 뒤 `fuel = max(fuel, fuel_max·0.25)`, 체력 가득 |
| 이동 (`main._tow`) | `boat.return_to_berth()`(정박 + 계류점으로 순간이동), 조타 해제, 플레이어를 `spawn` 지점에 |
| 메시지 | "털보네 견인선이 항구까지 끌어 줬다. 견인비 N원" |

## 5. 수조 배치

- `Boat/BoatTank`(hold_tank.gd)는 배의 시각 노드 자식이라 배와 함께 흔들린다. `_fit_boat_tank()`가 `configure(hull["tank_size"], rowing ? "cooler" : "glass")`, `position = tank_local`. 배가 없으면 숨김.
- 잔교 아이스박스 `DockTank`: `0.9 × 0.55 × 0.6`, `"cooler"`, `(6.7, 1.5, 3.5)`, 90° 회전.
- 손 닿음(`main._near_tank`): 승선 중이면 고스트 로컬 XZ로 `tank_local`에서 1.5 m, 육지면 아이스박스에서 1.6 m.
- 수조 안 물고기는 Main이 매 프레임 `show_items(game.hold)` — 내용 키가 바뀔 때만 다시 만든다. 실제 크기로 넣되 수조보다 크면 `min(x, z)·0.75` 근처로 줄인다. 무작위 목표점으로 헤엄치며 꼬리를 흔든다(모델은 머리가 +Z).
- 들여다보기: `player.peek_tank`를 세팅하면 카메라가 수조 위로 기울고 HUD가 어창 목록을 띄운다([ui.md](ui.md#어창-패널)).

## 5-1. 집어등 — `boat/boat_lamps.gdshader`

연안 어선 모델은 통짜 메시 하나라 전구만 따로 고를 수 없다. `HULLS`에 `"lamps": true`인 배는 `set_hull`에서 `_light_lamps()`가 모델 재질을 셰이더로 바꾼다.

- 모델 높이의 55% 위에 있는 **연노랑 텍셀**(R·G ≥ 0.85, B ≤ 0.88)을 전구로 보고, 따뜻한 흰색 유리 + 발광으로 그린다. (전에는 아래에서 청록 하늘빛만 받아 초록 덩어리로 보였다.)
- `Main._process`가 매 프레임 `boat.set_lamp_glow(0.35 + 1.6 × atmosphere.darkness)`를 부른다. 어두운 구역일수록 전구가 밝아지고, 전구 줄 아래의 `OmniLight3D`(범위 13 m)가 갑판을 비춘다(밝은 낮에는 꺼짐).
- 새 배 모델에 전구가 있으면 텍스처 색을 확인하고 셰이더 조건을 맞춘다.

## 5-2. 조리 설비와 선실

- **설비** — `HULLS[id]["stations"]` = `[[kind, 바닥 위치, 회전]]`. `set_hull`의 `_add_station()`이 `world/stations.gd`로 모양을 짓고, 고스트 갑판에 충돌 상자를 넣고, 요리사가 설 자리(앞 0.35 m)를 `boat.stations`에 남긴다. Main의 `_near_station()`이 1 m 안의 설비를 찾고, E는 `player.station_used` → `Main._on_station()`(요리 화면 `ui/cook.gd` 또는 침대 낮잠).
- **원양 어선 선실** — `"deckhouse": true`면 `boat/deckhouse.gd`가 갑판 가운데(x ±2.6, z 0.4–7.0)에 벽·문·창·지붕·가구를 상자로 짓는다. 벽 조각마다 메시와 충돌체를 같이 만들어 문으로 드나들 수 있다. 조타실(앞 창 3개, 콘솔·키), 주방(스토브 = `galley` 설비, 식탁), 침실(2층 침대 = `bunk` 설비). 바닥은 선체 갑판보다 0.2 m 높다. 선실 밖 앞·뒤 갑판도 같은 높이로 초록 칠한 강판(`_open_deck`, `ground.gdshader` 패턴 3, `local_space`)을 깔아 선체의 리벳을 덮는다. 그래서 이 배의 갑판 충돌체·스폰·소품·설비 높이도 0.2 m 올려 두었다. `helm`은 이 스크립트가 돌려준 값으로 덮어쓴다.
- **원양 어선 선체 값** — 24 m, 흘수 2.6, 갑판 1.5(중앙)–1.8(이물·고물). 갑판 충돌체는 측정한 처짐을 따라 기울인 상자 4개 + 고물 판. 충돌체 4번째 값은 Y 회전(뱃머리 쪽 좁아지는 뱃전 벽). `moor_z` −2.5(고물이 안벽에 닿지 않게), `helm_reach` 0.9(벽 너머 주방에서 키가 잡히지 않게).
- **밤 작업등** — `_add_deck_light()`: 어선은 집어등 아래, 원양 어선은 돛대 위. `set_lamp_glow()`로 하늘이 어두울수록 밝아진다.

## 6. 새 배 추가하기

1. **모델**: [asset-pipeline.md](../asset-pipeline.md)대로 `assets/models/<model>.glb`를 만들고 `--import`([testing.md](../testing.md)). 앞을 −Z로 돌리는 각도(`turn`)를 찾는다.
2. **치수 재기**: `godot --headless --path C:\fishing --script res://tools/inspect_model.gd -- <model> <length_m> <turn_deg>` → 크기, 위를 향한 면의 높이 띠(갑판 후보), 2 m 구간별 반폭이 나온다.
3. **`HULLS`에 항목 추가**: §1 표의 필드를 모두 채운다. 충돌체는 바닥판 + 양현·선수·선미 벽 + 조타실처럼 박스로.
4. **`Data.BOATS`와 `BOAT_ORDER`에 추가**: `name, price, tier, hold, speed, fuel, stamina, icon, desc`. 노 배면 `fuel 0, stamina > 0`, 엔진 배면 반대.
5. **구역 조건**: 등급이 새로우면 `Data.ZONE_NEEDS`를 고친다. 주의 —
   - `Game.can_buy_boat()`는 **지금보다 높은 등급**만 살 수 있다.
   - `zone_block()`의 "OO 이상 필요"는 그 등급의 배 이름을 `BOAT_ORDER`에서 찾으므로 같은 등급이 둘이면 뒤엣것 이름이 나온다.
   - 낚시점 카드의 "새로 갈 수 있는 곳"은 `ZONE_NEEDS[z] == [그 등급, 0]`인 구역만 보여 준다.
6. **확인**: `--boat=<id> --colliders --ext=12,6,16 --shot=...`으로 충돌체와 모델이 맞는지 보고, `--boat=<id> --helm`/`--aboard`로 1인칭 눈높이·조타석을 본다([testing.md](../testing.md#스크린샷-워크플로)).
7. **기획서** [game-design.md §3](../../design/game-design.md) 표를 같이 고친다.

## 유령선에 계류하기

낚시점의 **배 사기** 탭에서 보유한 배의 이름을 저장한다. 항구와 유령선의 승선 안내에 이 이름을 표시한다. 은갈치호 옆에서 F를 누르면 접근한 쪽에 배를 묶고 두 배가 멈춘다. F로 유령선에 올라 선미 선실을 걸어 다닌다. 선장의 유해와 보급 상자는 각각 F로 조사한다. 묶어 둔 쪽의 갑판 가장자리에서 F로 귀선하고, 내 배에서 G로 줄을 푼다. 크루가 은갈치호에 남아 있으면 줄을 풀 수 없다.
