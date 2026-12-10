# 월드 — 구역, 랜드마크, 분위기, 바다, 항구

> 한 줄 요약: 바다는 원형 "구역"들로 나뉘고(`Data.ZONES`), 구역 랜드마크는 고정 시드로 한 번 생성돼(`Data.features`) 월드·배 충돌·해도가 같이 쓰며, 카메라 위치에 따라 하늘·안개·물빛·파도가 섞인다.

**관련 파일**
- [src/data.gd](../../../src/data.gd) — `ZONES`, `ZONE_ORDER`, `RING_ZONES`, `LOOKS`, `zone_at()`, `zone_weight()`, `features()`, `solids()`, `is_land()`, `LAND_RECTS`, `PLACES`, `ISLAND*`, `COAST_R`
- [src/world/regions.gd](../../../src/world/regions.gd) — 구역 지형 만들기와 움직이는 것들
- [src/world/atmosphere.gd](../../../src/world/atmosphere.gd) — 분위기 혼합, 구름·별·비·번개
- [src/ocean/ocean.gd](../../../src/ocean/ocean.gd), [src/ocean/ocean.gdshader](../../../src/ocean/ocean.gdshader) — 바다
- [src/harbor.gd](../../../src/harbor.gd) — 갈매기항
- [src/main.gd](../../../src/main.gd) — 하늘·해·환경 초기값, 등대섬 마을 모델, 부표, 상어
- [src/boat/boat.gd](../../../src/boat/boat.gd) — 고체 충돌 ([boats.md](boats.md#충돌-_collide))
- [src/ui/map_view.gd](../../../src/ui/map_view.gd) — 해도에 같은 데이터를 그림 ([ui.md](ui.md#3-해도-map_viewgd--chartgd))

좌표: **북 = 먼바다 = −Z**, 동 = +X. 갈매기항이 원점, 마을은 +Z(남쪽).

---

## 1. 구역

### `Data.ZONES`

| id | name | center (x, z) | radius | 항구에서 | 비고 |
|---|---|---|---|---|---|
| harbor | 갈매기항 안 | — | — | 0 | 사각형으로 판정 |
| coast | 앞바다 | — | — | ~620 m 안 | 나머지 |
| island | 등대섬 주변 | (260, −420) | 240 | 북동 0.5 km | `LOOKS` 없음 → coast 분위기 |
| coral | 산호 여울 | (−750, −650) | 420 | 북서 1.0 km | |
| fog | 안개 군도 | (900, −900) | 460 | 북동 1.3 km | |
| storm | 폭풍 해협 | (0, −1700) | 520 | 북 1.7 km | |
| ice | 유빙 해역 | (−1000, −2500) | 560 | 2.7 km | |
| trench | 심연 해구 | (1000, −2500) | 560 | 2.7 km | |
| beyond | 지도 밖 | (0, −3500) | 600 | 북 3.5 km | |
| deep | 먼바다 | — | — | 620 m 밖 | `LOOKS` 없음 → coast 분위기 |

각 항목의 다른 키: `icon`(해도·옆 패널 아이콘 이름), `desc`(구역 배너·해도 설명), `color`(해도 수채화 색), `label_at`(해도 이름 위치).

- `ZONE_ORDER`: 해도 범례·도감 "소문" 순서 `harbor, coast, island, coral, fog, storm, ice, trench, beyond, deep`.
- `RING_ZONES`: 원형 구역 `island, coral, fog, storm, ice, trench, beyond` — **판정 우선순위 순서**이기도 하다.

### `zone_at(p)` 판정 순서

1. `|x| < 62` 그리고 `−57 < z < 12` → `harbor` (방파제 안 수역)
2. `|x| < 200` 그리고 `10 ≤ z < 320` → `harbor` (마을, 육지)
3. `RING_ZONES` 순서로 중심 거리 < 반지름인 첫 구역
4. 원점 거리 > `COAST_R (620)` → `deep`
5. 나머지 → `coast`

쓰는 곳: 배 게이트(뱃머리), 낚시 어종 추첨(찌 위치), HUD 구역 이름·배너, 해도 옆 패널, `--at`.

### `zone_weight(zone, p)` — 분위기 경계

`1 − smoothstep(r − 80, r + 160, d)` — 반지름 80 m 안쪽부터 바깥 160 m까지 1→0으로 페이드. 링 구역 전용(center·radius 필요). 대기 혼합과 오로라 세기에 쓴다. (게임 규칙인 `zone_at`은 경계가 칼같다.)

## 2. 랜드마크 — `Data.features(zone)`

구역마다 한 번 생성해 `static var _features`에 캐시한다. 시드는 `hash(zone) & 0x7fffffff`라 **매번 같은 배치**가 나오고, 그래서 월드(regions.gd)·배 충돌(`solids()`)·해도(map_view.gd)가 따로 호출해도 일치한다.

각 항목: `{kind, pos: Vector2, r, h, rot, land, solid}` — `land`는 `is_land()`(찌가 땅에 떨어짐), `solid`는 배 충돌.

| 구역 | kind × 개수 | r (m) | h (m) | land | solid |
|---|---|---|---|---|---|
| coral | wreck ×1 (중심 + (60, 110)) | 14 | 0 | ✗ | ✓ |
| | palm_islet ×6 | 12–22 | 0 | ✓ | ✓ |
| | coral ×46 | 3–7 | 0 | ✗ | ✗ |
| fog | lighthouse_islet ×1 (중심 + (−60, −40)) | 36 | 30 | ✓ | ✓ |
| | ghost_ship ×1 (중심 + (120, 140)) | 20 | 0 | ✗ | ✗ |
| | rock_islet ×16 | 14–34 | 18–55 | ✓ | ✓ |
| storm | sea_stack ×22 (반지름 0.35–1.0 고리) | 7–16 | 35–90 | ✓ | ✓ |
| ice | iceberg ×14 | 14–36 | 20–50 | ✓ | ✓ |
| | floe ×70 | 5–22 | 0 | ✓ | ✓ |
| trench | spire ×12 | 10–22 | 25–70 | ✓ | ✓ |
| | tentacle ×7 | 6 | 30–55 | ✗ | ✓ |
| | lure ×5 | 1.6 | 6–10 | ✗ | ✗ |
| | jelly 26무리 × 6 | 0.7–1.8 | 0 | ✗ | ✗ |
| beyond | floating_island ×12 | 14–34 | 30–140 (공중 높이) | ✗ | ✗ |
| | upfall ×7 | 3–7 | 0 | ✗ | ✗ |
| island, 나머지 | (없음) | | | | |

`_scatter(rng, c, rad, taken, gap)`: 원 안 균등 분포로 최대 20번 시도해 기존 항목과 `gap + r` 이상 떨어진 점을 고른다(실패하면 마지막 시도 점).

### 육지와 고체

| 함수 | 포함하는 것 | 쓰는 곳 |
|---|---|---|
| `Data.is_land(p)` | `LAND_RECTS` + 등대섬 원(`ISLAND_LAND_R = 105`) + `solids()` 중 `land` | 찌 착지 판정 (`p.y ≤ LAND_TOP 1.6`일 때) |
| `Data.solids()` | 섬 제외 링 구역의 `solid` 랜드마크 | `Boat._ready`에서 한 번 (+ 섬 원 `r = 94.5`) |
| `Data.LAND_RECTS` | 부두·마을·잔교·서/동 방파제 | 배 충돌, `is_land`, 해도. **harbor.gd 슬래브와 일치해야 한다** (§6) |

## 3. 구역 지형 — `regions.gd`

`_ready`에서 `coral, fog, storm, ice, trench, beyond` 각각 루트 노드를 만들고 `call("_build_" + z)`로 짓는다. 장식용 무작위는 `_rng.seed = 4242`(랜드마크 위치와 무관). 머티리얼은 `색|발광|알파` 키로 캐시.

생성 모델이 있으면 `_prop(asset, longest, pos, yaw)`로 쓰고, 없으면 저폴리 대체물을 코드로 만든다.

| 구역 | 모델 (있으면) | 대체물 | 추가 |
|---|---|---|---|
| coral | `prop_shipwreck`(30 m, 28% 잠김), `prop_palm_islet`(r·2.4), `prop_coral_cluster`(r·1.6, 수면 바로 아래) | 기운 상자 선체+돛대, 모래 원기둥+야자수, 색 공 | 모래 바닥 원판(y −6), 해초 판 14개 |
| fog | `prop_ghost_ship`(44 m), `harbor_lighthouse`(20 m) | 반투명 선체+돛, 흰 원기둥 | 바위섬은 항상 코드(원뿔대+소나무), 등대 빔(가산 원뿔 + SpotLight3D) 회전, 유령선 초록 OmniLight3D |
| storm | `prop_sea_stack`(h + 8) | 어두운 원뿔대 | |
| ice | `prop_iceberg`(h·1.6, 58% 잠김) | 흰 타원구 + 파란 테 | 유빙 판(가시거리 1200), 범고래 지느러미 3무리, 오로라 커튼 5장(리본 메시 + `AURORA_SHADER`) |
| trench | — | 첨탑(수정 박힘), 촉수(10관절), 미끼 구슬 + OmniLight3D, 해파리 | 모두 코드 |
| beyond | `prop_floating_island`(r·2.4), `prop_sky_whale`(70 m), `fish_sky_ray`(14 m), 물고기 모델 | 바위+풀+분홍 나무+수정, 별 박힌 고래, 흰 타원 가오리 | 솟는 폭포(`UPFALL_SHADER` 원기둥 260 m), 하늘을 나는 물고기 떼 4개 |

### 움직이는 것들 (`_anim` 목록, `_process`)

| kind | 대상 | 동작 |
|---|---|---|
| `spin` | 등대 빔 피벗 | `rotation.y += 0.7·dt` |
| `bob` | 미끼 구슬, 해파리, 떠 있는 섬 | `y = base + sin(t·speed + ph)·amp` |
| `drift` | 유령선 | 중심 둘레 반지름 140 m를 0.03 rad/s로 돌며 파도 높이에 뜸 + 좌우 흔들림 |
| `orbit_sea` | 범고래 무리 | 원 궤도, `y = 0.2 + 파도 높이` |
| `orbit_sky` | 하늘 고래(y 140), 구름가오리(y 45–75), 물고기 떼(y 18–42) | 원 궤도 + 위아래 6 m 출렁임 + 롤 |
| `tentacle` | 촉수 관절 | 관절마다 위상차 있는 sin/cos 휨 |

- 구역 루트 표시: 카메라가 중심에서 `radius + 700 m`(폭풍은 `+1700 m`) 안일 때만 보인다.
- 오로라 세기 = `zone_weight("ice", 카메라)`.

## 4. 분위기 — `atmosphere.gd`

### `Data.LOOKS` 키

| 키 | 적용 대상 |
|---|---|
| `sky_top`, `sky_horizon` | `ProceduralSkyMaterial` 하늘 위/지평선 (지면 지평선 = `sky_horizon`, 지면 바닥 = `deep`) |
| `fog_color`, `fog_density` | `Environment` 안개 |
| `sun_color`, `sun_energy` | 해 `DirectionalLight3D` |
| `ambient` | 환경광 에너지 |
| `shallow`, `deep`, `abyss`, `crest`, `horizon`, `clarity` | `ocean.set_look()` → 셰이더 물빛·투명도 |
| `waves` | `ocean.set_wave_scale()` (파도 경사 배율) |
| `stars` | 별 1400개 알파 (0.02 넘으면 표시) |
| `aurora` | (LOOKS에 있지만 atmosphere는 안 읽음 — 오로라는 regions.gd가 `zone_weight("ice")`로 켠다) |
| `rain` | 비 파티클 (0.15 넘으면 방출, `amount_ratio = rain`), 0.5 넘으면 번개 |
| `cloud` | 구름 머티리얼 색 (1 넘는 값 = 밝게) |

`coast`가 기준이며 모든 키를 갖는다. 다른 구역은 바꾸고 싶은 키만 적고, 빠진 키는 coast 값을 쓴다.

| 구역 | 특징 값 |
|---|---|
| coast | 맑은 낮, 안개 0.0011, 파도 1.0 |
| coral | 더 밝은 청록, 안개 0.0008, 해 1.5, 투명도 0.2, 파도 0.5 |
| fog | 회색, 안개 **0.017**, 해 0.55, 파도 0.7 |
| storm | 어두운 남색, 안개 0.0055, 해 0.35, 파도 **2.3**, 비 1.0 |
| ice | 밤하늘, 해 0.5, 파도 0.35, 별 1.0, 오로라 1.0 |
| trench | 보랏빛 밤, 물 거의 검정, 투명도 0.1, 별 0.6 |
| beyond | 연보라·분홍, 환경광 1.25, 파도 0.5, 별 0.55 |

### 혼합 (`_blend` → `_process`)

1. `out = LOOKS["coast"]` 복사.
2. `RING_ZONES` 순서로, `LOOKS`가 있고 `w = zone_weight(z, 카메라) > 0`인 구역마다 모든 키를 `lerp(out[k], look.get(k, coast[k]), w)`.
3. 첫 프레임은 바로 적용, 이후 `k = 1 − exp(−1.5·dt)`로 천천히 따라감(순간이동해도 튀지 않게).
4. 적용 후 `ocean.set_look(_look)`, `ocean.set_wave_scale(wave_override ≥ 0 ? wave_override : _look.waves)` — `--waves=X`가 `wave_override`.

### 날씨 요소

| 요소 | 구현 |
|---|---|
| 구름 | 22무리 × 4–7개 퍼프(무광 구), 반경 600–1700 m·고도 200–360 m, 카메라 XZ를 따라다님, 안개 무시 |
| 별 | `MultiMesh` 빌보드 1400개, 반경 2600 m 반구, 카메라를 따라다님 |
| 비 | `GPUParticles3D` 5000개, 카메라 위 28 m, 110×110 m 상자 |
| 번개 | `rain > 0.5`일 때 3–8초마다: `_flash = 1`(초당 5씩 감소), 250–600 m 밖에 고도 320 m부터 지그재그 선, `_flash > 0.6` 동안 그림. 섬광은 환경광 +2, 해 +3, 하늘 +2.5배 |

`main._setup_environment()`의 초기값(하늘·안개·해)은 coast 값과 같다.

## 5. 바다

### 메시 (`ocean.gd`)

| 상수 | 값 | 의미 |
|---|---|---|
| `CELL` | 1.5 m | 카메라 근처 고운 격자 간격 |
| `INNER_HALF` | 120 m | 고운 격자 반폭 |
| `OUTER_HOLE` | 117 m | 거친 스커트의 구멍 (고운 격자와 3 m 겹침) |
| `FAR` | 6000 m | 스커트 끝 (간격 3 m에서 시작해 1.2배씩) |
| `SNAP` | 4.5 m | 두 메시가 카메라를 따라가되 이 단위로 스냅 → 정점이 헤엄치지 않음 |

스커트는 `y_offset = −0.25`로 살짝 내려 겹침 깜빡임을 피한다. 대각선을 번갈아 다이아몬드 패싯을 만든다. 두 메시 모두 `custom_aabb`가 ±6000 m라 컬링되지 않는다.

### 거스트너 파도 — GPU와 CPU가 같은 식

`WAVES`: `[방향°, steepness, 파장 m]` 6개 — `[18, 0.105, 43]`, `[−32, 0.095, 27]`, `[64, 0.085, 15.5]`, `[−75, 0.070, 9.3]`, `[128, 0.055, 5.4]`, `[5, 0.045, 3.1]`.

```
k = 2π / L,  c = sqrt(9.8 / k),  steep = steepness · wave_scale,  a = steep / k
f = k · (dir · xz − c · time)
x += dir.x · a · cos f ;  z += dir.y · a · cos f ;  y += a · sin f
```

- 셰이더 `vertex()`가 이 합으로 정점을 옮기고 법선·야코비안을 계산한다.
- `ocean.get_height(x, z)`: 거스트너는 점을 옆으로도 밀기 때문에, 고정점 반복 3회로 "이 xz로 밀려온 원래 점"을 찾은 뒤 그 점의 `y`를 돌려준다(+ 노드 y). 배·찌·부표·상어·유령선·항구 장식 배가 모두 이걸 쓴다.
- `time`은 Ocean `_process`(priority −20)에서 올리고 같은 값을 `wave_time`으로 셰이더에 넘긴다.
- `wave_scale`은 경사(=진폭)만 바꾼다. 폭풍 2.3, 유빙 0.35 등.

### 셰이더 (`ocean.gdshader`)

| 부분 | 내용 |
|---|---|
| 법선 | 가까이는 `dFdx/dFdy` 패싯 법선(저폴리 느낌), 70–260 m에서 해석적 법선으로 섞음 |
| 물 색 | 화면 깊이 텍스처로 물속 수직 깊이 `vdepth` → `shallow → deep`(감쇠 0.16), 12–60 m에서 `abyss` 60%, 마루 높이로 `crest` 45%, 프레넬로 `horizon` 35% |
| 투명도 | 두께 기반 `opacity = 1 − exp(−thickness·clarity)`; 물 너머 장면은 굴절(0.035) 적용한 `screen_tex`를 `EMISSION`으로 비춘다 (앞쪽 물체를 끌어오지 않도록 깊이 검사) |
| 거품 | 마루(야코비안 < 0.86), 얕은 물 가장자리(`vdepth < 1.6`, 물결선 무늬), 항적, 셀룰러 노이즈 두 겹으로 깎음. 350–900 m에서 사라짐 |
| 항적 `wake_mask` | `boat_pos/fwd/speed/half_len/half_beam` 유니폼. 고물 뒤 `80·sp` m 길이로 넓어지는 흰 물살 + 뱃머리에서 퍼지는 V자 팔. `sp = clamp(|speed|/8)` |

`set_look(d)`는 `shallow, deep, abyss, crest, horizon, clarity`를 두 머티리얼에 넣는다. `set_boat(...)`는 배가 매 프레임 호출한다(배가 없으면 `(0, −100, 0)`로 치움).

## 6. 항구 — `harbor.gd`

`GROUND_Y = 1.5`. 바닥과 방파제는 코드 박스(`_slab`, `HarborGround` StaticBody3D 충돌), 건물은 생성 모델(`BUILDINGS` 표).

| 지점 | 값 | 쓰는 곳 |
|---|---|---|
| `spawn_point` / `spawn_yaw` | (12, 1.55, 24) / 18° | 시작 위치, 물에 빠졌을 때(`y < −0.8`) 복귀 |
| `pier_exit` | (5.3, 1.55, 0.5) | 배에서 내릴 때, 배를 새로 샀을 때 |
| `market_point` | (−21, 1.5, 28.6) | 수산시장 (Main `TRADE_REACH = 4.5` m) |
| `shop_point` | (−4, 1.5, 30) | 낚시점 |

### `LAND_RECTS` ↔ 슬래브 대응 (어긋나면 배가 부두를 통과하거나 허공에 부딪친다)

| `Data.LAND_RECTS` `[min_x, min_z, max_x, max_z]` | harbor.gd `_slab(center, size)` |
|---|---|
| 부두 `[−75, 10, 75, 50]` | `(0, −2.5, 30)`, `150 × 8 × 40` |
| 마을 `[−200, 50, 200, 310]` | `(0, −2.5, 180)`, `400 × 8 × 260` |
| 잔교 `[3.4, −12, 7.4, 10]` | `(5.4, 1.25, −1)`, `4 × 0.5 × 22` (+ 말뚝 8개) |
| 서 방파제 `[−70.5, −57, −61.5, 13]` | `(−66, −1.9, −22)`, `9 × 8.2 × 70` |
| 동 방파제 `[61.5, −28, 70.5, 12]` | `(66, −1.9, −8)`, `9 × 8.2 × 40` |

그 밖: 노란 안전선, 계선주 15개, 가로등 7개, 모래 바닥(충돌 없음, 수역이 청록으로 보이게), 언덕 3개(구), 분홍 아저씨 NPC(`idle` 반복), 간판 `Label3D` 2개, 장식용 나룻배(파도에 뜸, **배 충돌 대상 아님**). 건물 충돌 박스는 모델 크기의 85%(처마가 길을 막지 않게). 생성 건물은 모두 +X를 향해 있어 `turn 90°`로 바다(−Z)를 보게 한다.

`Data.PLACES`(해도 확대 시 이름): 수산시장 (−21, 33), 낚시점 (−4, 32), 잔교 (5.4, −14), 등대 (−66, −62).

Main이 추가로 두는 것: 등대섬 마을 모델 `island_village`(260 m, `Data.ISLAND`, y −3, 150°), 부표(−22, −34), 상어(중심 (−30, −150) 반지름 15 m를 0.22 rad/s로 돌다가 배가 `z < −110`으로 나오면 배를 중심으로 돈다).

### 항구 표면 — `world/ground.gdshader`

항구의 바닥·벽은 텍스처 없이 셰이더로 무늬를 그린다. `harbor.gd`의 `_surface(pattern, color, lines, tile)`로 재질을 만들어 `_slab`/`_post`에 넘긴다.

| pattern | 무늬 | 쓰는 곳 |
|---|---|---|
| 0 | 보도블록(엇갈린 줄눈, 돌마다 색 차이, 때 얼룩). 옆면은 큰 돌 쌓기 | 부두 바닥·안벽, 상점 앞 보행로 |
| 1 | 나무 판자(Z로 `tile`마다 이음매, 결) | 잔교 |
| 2 | 아스팔트·거친 나무(잡음만) | 마을 뒤 도로, 잔교 말뚝 |
| 3 | 돌 블록 | 방파제, 부두 끝 연석 |

- 무늬는 **월드 좌표**에 붙으므로 판 크기를 바꿔도 이음매가 맞는다.
- 옆면은 `water_y`(0) 근처가 젖어 어둡고, 그 아래는 물이끼 색이 된다.
- 안벽 앞 타이어 방충재는 `_fender()` (잔교 자리는 건너뜀).

### 화면 보정 — `main.gd`

Filmic 톤매핑에 SSAO(반경 1.2, 세기 1.6)와 대비 1.06·채도 1.08 보정을 켠다. 구역별 색은 `atmosphere.gd`가 바꾸고, `atmosphere.darkness`(하늘이 어두운 정도 0–1)를 다른 시스템이 읽는다(집어등).

## 7. 새 구역 추가하기

1. **`Data.ZONES`**에 `{name, icon, desc, color, label_at, center, radius}` 추가. 원형이면 **`RING_ZONES`**에도 넣는다(순서 = 겹칠 때 우선순위). **`ZONE_ORDER`**에도 넣는다(해도 이름·도감 소문 순서).
2. **`Data.ZONE_NEEDS`**에 `[등급, 선체 보강]` — 없으면 `zone_block()`이 `[1, 0]`으로 본다.
3. **`Data.LOOKS`**에 바꿀 키만 적는다(나머지는 coast). 날씨가 필요하면 `rain`/`stars` 값으로 충분하다.
4. **`Data.features()`**의 `match zone`에 랜드마크 생성 추가. `solid`/`land`를 정하면 배 충돌·찌 판정·해도 모양이 자동으로 따라온다. 해도 그림을 원하면 `map_view.gd`의 `ICONS`와 `match f["kind"]`에 추가.
5. **`regions.gd`**에 `_build_<zone>()`을 만들고 `_ready`의 구역 목록에 넣는다. 움직이는 것은 `_anim`에 기존 kind로 등록.
6. **어종**: `Data.FISH`의 `zones`에 새 구역 가중치를 준다([data.md](data.md#새-어종-추가하기-끝까지)). 가중치 합이 0인 구역에서 챔질하면 `Data.pick`은 `FISH[0]`(전갱이)를 돌려준다.
7. **해도 범위**: `Game.MAP_MIN/MAX`(−1750..1750, −4250..1300) 밖이면 탐험 격자를 넓혀야 한다. `regions.gd` 표시 거리(`radius + 700`)도 확인.
8. **아이콘**: `icon` 이름의 PNG가 `assets/ui/icons/`에 있어야 한다([ui.md](ui.md#7-아이콘)).
9. **확인**: `--boat=trawler --upgrade=hull,3 --at=<zone> --ext=... --shot=...`([testing.md](../testing.md#스크린샷-워크플로)), 해도는 `--open=map`.
10. **기획서** [game-design.md §3.2](../../design/game-design.md) 표를 같이 고친다.
