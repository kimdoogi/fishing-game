# 데이터 — `Data` 정적 표와 `Game` 상태

> 한 줄 요약: `data.gd`(RefCounted, 상수 + static 함수)가 어종·구역·배·랜드마크·육지의 유일한 출처이고, `game.gd`(Node 하나)가 돈·어창·업그레이드·도감·탐험·연료처럼 바뀌는 모든 크루 상태를 가진다.

**관련 파일**
- [src/data.gd](../../../src/data.gd) — 정적 표 (`const Data := preload("res://src/data.gd")`로 어디서나 씀)
- [src/game.gd](../../../src/game.gd) — 상태와 경제 규칙, `signal changed`
- [src/assets.gd](../../../src/assets.gd) — `load_fitted()`, `tint_variant()`
- [src/ui/thumbs.gd](../../../src/ui/thumbs.gd), [src/ui/dex.gd](../../../src/ui/dex.gd) — 어종 목록을 자동으로 따라감
- 기획(숫자의 기준): [game-design.md §3·§6·§7](../../design/game-design.md) — 숫자를 바꾸면 기획서와 `data.gd`를 같이 고친다

구역 표(`ZONES`, `LOOKS`, `features()`)의 자세한 설명은 [world.md](world.md), 배 표(`BOATS`)는 [boats.md](boats.md).

---

## 1. `Data` 상수

### 월드 상수

| 상수 | 값 | 의미 |
|---|---|---|
| `ISLAND` | (260, −420) | 등대섬 중심 (월드 x, z) |
| `ISLAND_LAND_R` | 105 | 등대섬 육지 반지름 (`is_land`, 배 충돌은 ×0.9) |
| `ISLAND_ZONE_R` | 240 | 코드에서 읽는 곳 없음. `ZONES.island.radius`(240)와 같은 값이라 바꿀 때 둘 다 |
| `COAST_R` | 620 | 이 밖이 먼바다 |
| `LAND_TOP` | 1.6 | 찌가 이 높이 이하에서 육지 위면 "땅" |
| `DOCK_HOLD` | 5 | 배 없을 때 어창(잔교 아이스박스) |
| `FUEL_PRICE` | 30 | 연료 1분어치 값 |
| `TOW_SHARE` | 0.25 | 견인비 = 어창 가치 × 이것 (최소 100원은 `Game`) |

### `FISH` — 54개 (일반 어종 52 + 잡동사니 1 + 전설 1)

필드: `id`, `name`, `min`/`max`(cm), `price`(평균 크기 기준가), `strength`(0..1 싸움 세기), `proxy`(자기 모델이 없을 때 빌릴 모델 id), `zones`(`{구역: 스폰 가중치}`), `desc`(카드·도감 한 줄).

| No | id | 이름 | cm | 기준가 | ★ | 힘 | proxy | zones (가중치) |
|---|---|---|---|---|---|---|---|---|
| 1 | fish_horse_mackerel | 전갱이 | 18–38 | 40 | 1 | 0.25 | | beyond 18, coast 30, coral 10, fog 12, harbor 30, ice 16, island 10, trench 18 |
| 2 | fish_mackerel | 고등어 | 25–48 | 60 | 1 | 0.35 | | beyond 12, coast 32, deep 12, fog 8, harbor 10, ice 12, island 14, storm 6, trench 12 |
| 3 | fish_rockfish | 우럭 | 22–55 | 110 | 2 | 0.45 | | coast 10, fog 14, harbor 26, island 16 |
| 4 | fish_goby | 망둥어 | 8–20 | 25 | 1 | 0.15 | rockfish | harbor 30 |
| 5 | fish_greenling | 노래미 | 18–40 | 70 | 1 | 0.3 | rockfish | coast 8, harbor 18 |
| 6 | fish_mullet | 숭어 | 30–70 | 90 | 1 | 0.45 | mackerel | coast 10, harbor 14 |
| 7 | fish_black_rockfish | 볼락 | 15–30 | 120 | 2 | 0.3 | rockfish | harbor 12, island 10 |
| 8 | fish_puffer | 복어 | 15–35 | 150 | 2 | 0.25 | red_seabream | coast 6, harbor 8 |
| 9 | fish_halfbeak | 학꽁치 | 20–40 | 80 | 1 | 0.3 | hairtail | coast 20 |
| 10 | fish_spanish_mackerel | 삼치 | 50–110 | 280 | 3 | 0.6 | mackerel | coast 14, deep 8, harbor 3 |
| 11 | fish_flounder | 광어 | 35–90 | 320 | 3 | 0.55 | halibut | coast 12, island 8 |
| 12 | fish_filefish | 쥐치 | 15–30 | 130 | 2 | 0.3 | red_seabream | coast 14, island 8 |
| 13 | fish_cuttlefish | 갑오징어 | 15–35 | 220 | 2 | 0.35 | glow_squid | coast 10, island 8 |
| 14 | fish_red_seabream | 참돔 | 30–90 | 260 | 3 | 0.65 | | coast 4, coral 10, deep 6, island 30 |
| 15 | fish_black_seabream | 감성돔 | 25–60 | 380 | 3 | 0.6 | red_seabream | island 18 |
| 16 | fish_beakperch | 돌돔 | 25–60 | 520 | 3 | 0.7 | red_seabream | island 12 |
| 17 | fish_opaleye | 벵에돔 | 20–50 | 300 | 3 | 0.5 | red_seabream | island 14 |
| 18 | fish_sheepshead | 혹돔 | 40–100 | 900 | 4 | 0.8 | red_seabream | island 4 |
| 19 | fish_clownfish | 흰동가리 | 6–12 | 120 | 2 | 0.2 | | coral 30 |
| 20 | fish_lionfish | 쏠배감펭 | 20–38 | 220 | 2 | 0.4 | | coral 18 |
| 21 | fish_parrotfish | 파랑비늘돔 | 30–70 | 340 | 3 | 0.5 | red_seabream | coral 18 |
| 22 | fish_butterflyfish | 나비고기 | 10–20 | 180 | 2 | 0.2 | clownfish | coral 20 |
| 23 | fish_moray | 곰치 | 80–180 | 650 | 3 | 0.75 | hairtail | coral 8 |
| 24 | fish_blue_tang | 블루탱 | 15–30 | 260 | 3 | 0.3 | clownfish | coral 14 |
| 25 | fish_hairtail | 갈치 | 60–150 | 180 | 2 | 0.45 | | deep 4, fog 26, storm 8 |
| 26 | fish_glow_squid | 발광 오징어 | 12–30 | 160 | 2 | 0.35 | | beyond 6, fog 18, ice 6, trench 10 |
| 27 | fish_monkfish | 아귀 | 40–100 | 700 | 3 | 0.7 | anglerfish | fog 12, trench 8 |
| 28 | fish_ghost_anchovy | 유령멸치 | 8–15 | 450 | 3 | 0.2 | horse_mackerel | fog 14 |
| 29 | fish_seahorse | 안개해마 | 10–25 | 800 | 3 | 0.2 | glow_squid | fog 6 |
| 30 | fish_tuna | 참다랑어 | 90–260 | 1500 | 4 | 1.0 | | deep 22, island 1.5, storm 12 |
| 31 | fish_yellowtail | 방어 | 60–120 | 600 | 3 | 0.75 | tuna | deep 16 |
| 32 | fish_mahi | 만새기 | 60–150 | 750 | 3 | 0.8 | tuna | deep 12 |
| 33 | fish_sunfish | 개복치 | 100–300 | 2500 | 5 | 0.5 | red_seabream | deep 2 |
| 34 | fish_marlin | 청새치 | 180–400 | 2200 | 5 | 1.0 | | storm 20 |
| 35 | fish_thunder_eel | 번개장어 | 80–180 | 1800 | 4 | 0.85 | hairtail | storm 12 |
| 36 | fish_swordfish | 황새치 | 150–350 | 2600 | 5 | 1.0 | marlin | storm 8 |
| 37 | fish_flyingfish | 날치 | 20–40 | 400 | 3 | 0.35 | mackerel | beyond 8, deep 6, storm 14 |
| 38 | fish_halibut | 대왕 넙치 | 60–220 | 1400 | 4 | 0.85 | | ice 28 |
| 39 | fish_cod | 대구 | 50–120 | 700 | 3 | 0.65 | rockfish | ice 20 |
| 40 | fish_salmon | 연어 | 50–90 | 900 | 4 | 0.7 | mackerel | ice 16 |
| 41 | fish_icefish | 얼음고기 | 20–45 | 1200 | 4 | 0.4 | horse_mackerel | ice 10 |
| 42 | fish_arctic_char | 북극곤들매기 | 40–80 | 1100 | 4 | 0.6 | mackerel | beyond 6, ice 10 |
| 43 | fish_anglerfish | 등불아귀 | 20–60 | 900 | 4 | 0.6 | | fog 5, trench 28 |
| 44 | fish_glass_octopus | 유리문어 | 20–50 | 2000 | 5 | 0.5 | glow_squid | fog 2, trench 12 |
| 45 | fish_oarfish | 산갈치 | 200–600 | 3500 | 5 | 0.9 | hairtail | ice 3, trench 6 |
| 46 | fish_coelacanth | 실러캔스 | 100–190 | 5000 | 5 | 0.9 | rockfish | trench 3 |
| 47 | fish_vampire_squid | 흡혈오징어 | 15–30 | 1600 | 4 | 0.4 | glow_squid | trench 10 |
| 48 | fish_sky_ray | 구름가오리 | 80–200 | 3000 | 5 | 0.75 | | beyond 30 |
| 49 | fish_rainbow_wingfish | 무지개날개고기 | 30–60 | 2400 | 5 | 0.6 | clownfish | beyond 18 |
| 50 | fish_moon_jelly | 달빛해파리 | 20–50 | 2000 | 5 | 0.2 | glow_squid | beyond 14 |
| 51 | fish_dream_goldfish | 꿈금붕어 | 10–30 | 3600 | 5 | 0.4 | clownfish | beyond 10 |
| 52 | fish_baby_starwhale | 아기별고래 | 100–200 | 8000 | 5 | 1.0 | tuna | beyond 3 |
| 53 | junk_boot | 장화 | 27 | 1 | 1 | 0.08 | | coast 5, deep 2, fog 6, harbor 12, ice 4, island 3 |
| 54 | legend_storm_marlin | 번개를 먹은 청새치 | 350–620 | 14000 | 5 | 1.35 | marlin | 폭풍 해협, 뇌광 미끼 전용 |

(proxy 칸은 `fish_` 접두사를 뺐다. ★는 `stars()`로 계산한 값.) 어떤 어종이 지금 자기 모델을 갖고 있는지는 [status.md](../status.md)와 `assets/models/`.

- **스폰**: 방장이 찌의 해역과 미끼를 확인하고 확정한다. 일반 미끼는 해역에 있는 별 등급에 확률을 배정한 뒤 같은 등급의 어종끼리 가중치를 나눈다. 안개 군도 유령선 주변에서는 ★3 몫의 40%가 유령멸치에 배정되고, 뇌광 미끼는 폭풍 전설을 부른다. [현재 해역별 확률과 미끼 규칙](../../design/game-design.md#해역별-어종-확률)
- **"소문"/해도 목록**: 가중치 **5 이상**인 구역만 보여 준다(`zone_names()`, chart 옆 패널). 5 미만은 "가끔 나오지만 소문은 안 남"이다.
- **잡동사니**: `id`가 `junk`로 시작하면 변종이 안 붙고 도감 변종 칩도 없다.

### `VARIANTS`, `DEX_REWARDS`

```
VARIANTS = [ [id, name, chance, size_x, price_x], ... ]
  ["giant",   "거대",   0.06,  1.6,  3.0]
  ["gold",    "황금",   0.015, 1.0, 10.0]
  ["rainbow", "무지개", 0.004, 1.0, 25.0]
variant(id) → 해당 행, 없으면 ["normal", "", 1.0, 1.0, 1.0]

DEX_REWARDS = [[10, 1000], [20, 3000], [30, 8000], [40, 20000], [-1, 50000]]   # 잡은 종 수 → 상금, -1 = 전종
```

마지막 `-1`은 "전종"으로, `Game.record()`가 `FISH.size()`로 바꿔 계산한다 — 어종 수가 바뀌어도 따로 고칠 필요 없다. 변종 굴림과 가격식은 [fishing.md §4·§6](fishing.md#4-챔질-_hook--어종크기변종).

### `BOATS`, `BOAT_ORDER`

[boats.md §1](boats.md#1-두-개의-표-모양-vs-경제). 필드 `name, price, tier, hold, speed, fuel, stamina, icon, desc`.

### ZONE_NEEDS

`{구역: [배 등급, 선체 보강 단계]}` — `Game.zone_block()`이 읽고, 배 게이트가 뱃머리 위치로 매 프레임 검사한다.

| 구역 | 필요 | | 구역 | 필요 |
|---|---|---|---|---|
| harbor, coast | [1, 0] 나룻배 | | deep, fog, storm | [3, 0] 연안 어선 |
| island, coral | [2, 0] 통통배 | | ice | [3, 1] |
| | | | trench | [3, 2] |
| | | | beyond | [3, 3] |

표에 없는 구역은 `[1, 0]`으로 본다.

### 그 밖의 표

| 상수 | 내용 | 자세히 |
|---|---|---|
| `ZONES`, `ZONE_ORDER`, `RING_ZONES` | 구역 이름·위치·색·아이콘 | [world.md §1](world.md#1-구역) |
| `LOOKS` | 구역 분위기 | [world.md §4](world.md#4-분위기--atmospheregd) |
| `LAND_RECTS` | 육지 사각형 `[min_x, min_z, max_x, max_z]` 5개 (부두·마을·잔교·서/동 방파제) — **harbor.gd 슬래브와 일치해야 함** | [world.md §6](world.md#6-항구--harborgd) |
| `PLACES` | 해도 지명 `[이름, x, z]` 4개 | [ui.md §3](ui.md#3-해도-map_viewgd--chartgd) |

### 배고픔·요리 표 (`data.gd`)

| 상수 | 내용 |
|---|---|
| `BOATS[id]["kit"]` / `["armor"]` | 배의 조리 설비(`board`·`burner`·`galley`·`bunk`) / 내장 선체 보강 (원양 어선 2) |
| `FULL_DRAIN` | 6.0 — 포만감이 1분에 줄어드는 기본량 |
| `SNACKS` | 김밥 300원 · 컵라면 500원, 각 최대 3개 |
| `FOODS` | `{id: {name, station, fish(재료 물고기 수), snack?, full: [기본, cm당, 최대], secs, buffs: [[id, 초]], icon}}` — 김밥·컵라면·회·생선구이·매운탕 |
| `STATION_CAN` | 설비가 할 수 있는 요리 설비 목록 (주방은 버너·도마 요리도 됨) |
| `BUFFS` | 신선함(릴 +10%) · 든든함(소모 ×0.6) · 뜨끈함(추위 추가 소모 없음) · 개운함(체력 회복 ×1.5) |

`Game`의 배고픔 함수: `tick_hunger(dt, 배율, 추움)`, `hunger_stage()` 0–3, `reel_mul()`, `walk_mul()`, `can_run()`, `cast_cap()`, `recover_mul()`, `buy_snack(id)`, `cook_block(food, station)`, `edible()`(장화 제외, 싼 것부터), `food_value(food, items)`, `eat(food, items)`, `nap()`, `hull_level()`(산 보강 + 내장), `has_kit(kind)`.

## 2. `Data` static 함수

| 함수 | 반환 | 메모 |
|---|---|---|
| `stars(fish)` | 1..5 | `1 + (price≥100) + (≥250) + (≥900) + (≥2000)` |
| `model_id(fish)` | 모델 id | `res://assets/models/<id>.glb`가 **임포트돼 있으면**(`ResourceLoader.exists`) 자기 id, 아니면 `proxy`, 그것도 없으면 `"fish_mackerel"` |
| `variant(id)` | 변종 행 | 위 참고 |
| `zone_at(p: Vector3)` | 구역 id | [world.md](world.md#zone_atp-판정-순서) |
| `zone_weight(zone, p)` | 0..1 | 링 구역 분위기 가중치 |
| `is_land(p)` | bool | `LAND_RECTS` + 등대섬 + `land` 랜드마크 |
| `fish_by_id(id)` | 어종 dict 또는 `{}` | |
| `zone_names(fish)` | `"갈매기항 안 · 앞바다"` | 가중치 ≥ 5, `ZONE_ORDER` 순 |
| `pick(zone, rng)` | 어종 dict | 가중치 추첨 |
| `features(zone)` | 랜드마크 배열 | 고정 시드, 캐시 |
| `solids()` | 배가 부딪치는 랜드마크 | 섬 구역 제외 |

## 3. `Game` 상태

`extends Node`, Main이 하나 만든다. 무엇이든 바뀌면 `changed.emit()`.

### 필드

| 필드 | 타입 | 초기값 | 의미 |
|---|---|---|---|
| `money` | int | 0 | 크루 공용 지갑 |
| `hold` | Array | [] | 어창. 각 `{"name", "id", "cm", "price", "variant"}` — `price`는 잡을 때 계산된 값(시세 보너스 전) |
| `boat` | String | "" | 가진 배 id, `""` = 부두 낚시 |
| `fuel` / `stamina` | float | 0 | 남은 연료 / 노 젓기 체력 (분) |
| `levels` | Dictionary | 모든 `ORDER` 키 0 | 업그레이드 단계 |
| `bonus_fish` | String | Main이 시작 시 `["전갱이", "고등어", "우럭", "참돔"]` 중 하나 | 오늘의 시세 (이름으로 비교) |
| `dex` | Dictionary | {} | `{species id: {"count", "best"(cm), "variants": {variant id: true}}}` |
| `rewarded` | Array | [] | 이미 받은 도감 보상 임계값 |
| `explored`, `explored_version`, `map_w`, `map_h` | | 70 × 111 칸 | 해도 탐험 격자 ([ui.md](ui.md#탐험-격자와-항적-game)) |
| `trail` | Array[Vector2] | [] | 배가 지나온 점 (최대 600) |
| `fullness` | float | 100 | 포만감 0–100 |
| `snacks` | Dictionary | `{"kimbap": 1, "cup_noodle": 0}` | 가방 속 간식 (각 최대 3) |
| `buffs` | Dictionary | {} | `{버프 id: 남은 초}` |

### 상수

| 상수 | 값 |
|---|---|
| `HOLD_PER_LEVEL` | 6 (어창 업그레이드 1단계당 칸) |
| `FUEL_PER_LEVEL` | 3.0 (연료 탱크 1단계당 분) |
| `BONUS` | 1.5 (오늘의 시세 배율) |
| `UPGRADES` | `{key: {name, desc, prices[3]}}` — rod 300/900/2500, reel 250/800/2200, line 200/700/2000, bait 150/600/1800, engine 800/2400/6000, hold 500/1500/4000, tank 600/1800/4500, hull 6000/15000/40000 |
| `ORDER` | `rod, reel, line, bait, engine, hold, tank, hull` (낚시점 카드 순서) |
| `MAP_MIN/MAX`, `CELL`, `SIGHT` | 해도 격자 |

### 메서드

| 영역 | 메서드 | 동작 |
|---|---|---|
| 업그레이드 | `level(key)`, `max_level(key)` (=3), `next_price(key)` (만렙이면 −1), `buy(key)` | 돈 차감, 단계 +1, `changed` |
| 배 | `boat_tier()` (배 없으면 0), `hold_capacity()` = (배의 `hold` 또는 5) + 6·hold 단계, `fuel_max()` = 배 연료 + 3·tank 단계 (노 배·무배 0), `stamina_max()` | |
| 배 | `can_buy_boat(id)` = 등급이 지금보다 높고 돈이 충분, `buy_boat(id)` → 돈 차감, `boat = id`, 연료·체력 가득, `changed` (Main이 배를 교체) | |
| 구역 | `zone_block(zone)` → `""` 또는 이유: `"이 배로는 <구역>에 못 간다 — <배> 이상 필요"` / `"<구역>에 들어가려면 선체 보강 N단계가 필요하다"` | |
| 연료 | `refuel()` → `[분, 원]`: 체력 가득, 연료는 살 수 있는 만큼(`ceil(분·30)`원) | 정박 순간 Main이 호출 |
| 견인 | `tow_fee()` = `max(100, round(hold_value·0.25))`, `pay_tow()` → 지갑 먼저, 모자라면 싼 물고기부터 어창에서 뺌, 연료 ≥ 25%·체력 가득 | [boats.md §4](boats.md#4-구조-요청-견인) |
| 도감 | `record(fish, cm, variant)` → `{new, record, new_variant, prize}`: 횟수·최대 크기·변종 갱신, 처음 잡은 종이면 `DEX_REWARDS` 임계값을 넘은 상금을 바로 지급. `caught(id)`, `variants_caught()` | 낚시 착지 순간 |
| 어창 | `add_catch(fish, cm, price, variant)` → 가득 차면 false. `sale_price(item)` = 시세 어종이면 ×1.5 반올림. `hold_value()`, `sell_all()` → 총액 | |
| 해도 | `reveal(p, radius=320)`, `seen(p)`, `add_trail(p)` | Main이 0.4초마다 |

저장 파일에 무엇이 들어가야 하는지는 [architecture.md §5](../architecture.md#5-상태는-어디에-있나-저장-파일에-들어갈-것).

## 새 어종 추가하기 (끝까지)

1. **기획**: [game-design.md §6](../../design/game-design.md) 표에 행을 추가한다(이름·구역·크기·기준가·힘). 종 수가 바뀌면 §1·§2·§6.1의 "53종", "212칸"도 고친다.
2. **데이터**: `Data.FISH`에 항목 추가.
   ```gdscript
   {"id": "fish_new_thing", "name": "새물고기", "min": 20.0, "max": 45.0, "price": 300, "strength": 0.5,
       "proxy": "fish_red_seabream",
       "zones": {"coral": 12.0},
       "desc": "한 줄 농담."},
   ```
   - `id`는 `fish_<영문_snake>` — 모델 파일 이름이 된다. 잡동사니는 `junk_` 접두사.
   - `zones` 가중치는 그 구역 다른 어종들과 비교해 정한다(희귀하면 1–6, 흔하면 20–30). 도감 소문에 나오려면 5 이상.
   - `proxy`는 생김새가 비슷한 **이미 있는** 모델 id. 비우면 자기 모델이 없을 때 `fish_mackerel`.
   - 배열 위치 = 도감 번호(`No.`). 디버그 플래그 `--fish=번호`, `--caught=N`도 이 순서를 쓴다.
3. **도감 보상**: `DEX_REWARDS`의 마지막 임계값(`53`)을 새 `FISH.size()`로 고친다.
4. **모델** (선택, 나중에 해도 됨): [asset-pipeline.md](../asset-pipeline.md)대로 만들어 `assets/models/fish_new_thing.glb`로 넣고 `--import`([testing.md](../testing.md)). 규칙: 물고기 모델은 **Z축을 따라 눕고 머리가 +Z**(썸네일은 90° 돌려 머리를 오른쪽으로, 손에 들 때는 머리가 위로, 수조에서는 진행 방향으로 돌린다). 크기는 `load_fitted`가 맞추므로 상관없다.
5. **자동으로 따라오는 것** (코드 수정 없음):
   - `Data.model_id()` — 임포트된 GLB가 있으면 그걸, 없으면 proxy를 쓴다.
   - `thumbs.gd` — `FISH`를 돌며 썸네일을 만든다.
   - `dex.gd` — `FISH` 전체를 카드로 그린다(번호·별·실루엣·소문).
   - 해도 옆 패널 "여기서 잡히는 물고기", 수산시장 목록, 수조 속 헤엄, 손에 든 물고기, 잡은 물고기 카드.
   - 변종(거대·황금·무지개) — `tint_variant()`가 어떤 모델에도 덧씌운다.
6. **확인**: `--fish=<번호>,<cm>[,gold]`로 카드·손에 든 모습, `--caught=<번호+1> --open=dex`로 도감, `--hold=…`로 수조 ([testing.md](../testing.md#디버그-플래그-전체)).
