# 낚시 시스템

> 한 줄 요약: `fishing.gd` 하나가 상태 기계(던지기 → 입질 → 장력 싸움 → 착지), 찌 탄도 예측, 어종·변종·가격 결정, 1인칭 손·낚싯대 리그와 그 애니메이션을 모두 맡는다.

**관련 파일**
- [src/fishing/fishing.gd](../../../src/fishing/fishing.gd) — 이 페이지의 전부
- [src/data.gd](../../../src/data.gd) — `pick()`, `zone_at()`, `is_land()`, `LAND_TOP`, `VARIANTS`, `variant()`, `model_id()`
- [src/game.gd](../../../src/game.gd) — `level()`, `record()`, `add_catch()`
- [src/player/player.gd](../../../src/player/player.gd) — `cam`, `locked`, `shake()`, `facing()`, `input_enabled`, `at_helm`
- [src/ui/hud.gd](../../../src/ui/hud.gd) — 던지기 게이지, 싸움 패널, "!", 잡은 물고기 카드
- [src/assets.gd](../../../src/assets.gd) — `load_fitted()`, `tint_variant()`
- [tools/split_hands.py](../../../tools/split_hands.py) — 손 모델에서 왼손을 떼어내는 Blender 스크립트
- 기획: [game-design.md §4·§6](../../design/game-design.md)

`Fishing` 노드는 `Player`의 자식이다(`main.gd`). 낚싯대 리그는 `player.cam` 아래에 붙고, 찌·고리·줄·물결·손에 든 물고기는 `top_level` 노드라 월드 좌표로 움직인다.

---

## 1. 상태 기계

`enum State { IDLE, CHARGING, FLYING, WAITING, BITE, FIGHT, LANDED }`, 별도로 `rod_out`(낚싯대를 꺼냈나) 플래그.

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> CHARGING: 좌클릭 누름 (rod_out)
    CHARGING --> IDLE: 우클릭 / 땅에 겨냥한 채 놓음 / Q
    CHARGING --> FLYING: 좌클릭 놓음 (cast_ok)
    FLYING --> WAITING: 물에 닿음
    FLYING --> IDLE: 땅에 닿음 / Q
    WAITING --> WAITING: 헛챔질 (+2초 다시 대기)
    WAITING --> IDLE: 우클릭 회수 / Q / 줄 다 풀림
    WAITING --> BITE: 타이머 0 그리고 남은 건드림 0
    BITE --> FIGHT: 좌클릭 (_hook)
    BITE --> WAITING: bite_time 소진 ("미끼만 먹고 갔다")
    FIGHT --> LANDED: dist ≤ LAND_DIST
    FIGHT --> IDLE: 줄 끊김 / 바늘 빠짐 / 줄 다 풀림
    LANDED --> IDLE: E 어창에 넣기 / 우클릭 놓아주기
```

| 상태 | 입력 | 하는 일 | `status`(HUD 프롬프트) |
|---|---|---|---|
| IDLE | Q 꺼내기/넣기, 좌클릭 | 낚싯대가 나와 있으면 좌클릭으로 CHARGING, `charge = 0` | `[Q] 낚싯대` / `[좌클릭] 던지기    [Q] 넣기` |
| CHARGING | 좌클릭 유지·놓기, 우클릭 | `charge += dt/1.1` (1.1초에 최대), 매 프레임 착지 예측과 고리 표시 | `놓으면 던진다  Nm   [우클릭] 취소` 또는 `거긴 땅이다! …` |
| FLYING | Q | 고정 스텝으로 찌를 날림 | — |
| WAITING | 좌클릭(헛챔질), 우클릭(회수), Q | 찌가 물결 위에 뜸, 건드림 | `[좌클릭] 챔질    [우클릭] 회수` |
| BITE | 좌클릭 | 찌가 0.38 m 잠겨 떨림, HUD "!" | `지금! [좌클릭] 챔질` |
| FIGHT | S 또는 좌클릭 유지(감기), A/D **연타**(기울이기) | `_fight()` | (HUD가 버튼 하나로 대신 안내) |
| LANDED | E, 우클릭 | 물고기가 낚싯대 끝에 매달림, 카드 표시 | `[E] 넣기    [우클릭] 놓아주기` |

### 입력 게이트

- `active = 마우스 캡처 중 && player.input_enabled && !player.at_helm`. 아니면 좌·우클릭은 눌리지 않은 것으로 본다.
- `_armed`: 마우스가 풀려 있으면 `false`, 캡처 상태에서 좌클릭이 떼어져 있으면 `true`. 무장 전에는 좌클릭 무시 — 메뉴를 닫거나 마우스를 다시 잡는 클릭이 캐스팅이 되지 않게 한다.
- 눌림/뗌은 프레임 간 비교(`_l_was`, `_r_was`)로 만든다. `debug_hold = true`면 좌클릭을 계속 누른 것으로 친다(스크린샷용).
- 조타 중에는 `IDLE`/`CHARGING`을 `IDLE`로 강제, 낚싯대 숨김, Q 무시.
- `player.locked = (state == FIGHT)` — 싸움 중에는 발이 묶여 걷지 못하고 E 상호작용도 막힌다.
- `busy() = state != IDLE` — Main은 이걸로 시장/낚시점 열기·힌트를 막고, `BITE`/`FIGHT` 중에는 지도·도감도 못 연다.
- Q는 `IDLE`/`CHARGING`에서 꺼내기/넣기, `WAITING`/`FLYING`에서 "줄을 감아 들였다" 후 회수(`rod_out = false`). 그 밖의 상태에서는 소비만 하고 무시.

## 2. 던지기와 착지 예측

| 상수 | 값 | 의미 |
|---|---|---|
| `STEP` | 1/120 s | 찌 비행 고정 스텝 |
| `GRAVITY` | 12.0 | 찌 중력 |
| `MAX_LINE` | 50 m | 기본 줄 길이 (릴 +15 m/단계) |

```
launch_velocity = normalize(aim + UP·0.35) · (8 + 16·charge) · (1 + 0.12·reel)
    aim = 카메라 전방 (-cam.basis.z)

_step(p, v, tip):                       # 비행과 예측이 똑같이 쓴다
    v.y -= GRAVITY·STEP ;  p += v·STEP
    if 수평거리(p, tip) > max_line:  v.x *= 0.85 ; v.z *= 0.85   # 줄이 당겨 감속
    hit = "land"  if p.y ≤ Data.LAND_TOP(1.6) and Data.is_land(p)
          "water" if p.y < 1.5 and p.y ≤ ocean.get_height(p)
```

- `_predict(tip)`: `_step`을 최대 720회(6초) 돌려 첫 충돌 지점을 돌려준다. 충돌이 없으면 땅 취급.
- CHARGING 중 매 프레임 예측 → `cast_ok = 물`, `cast_dist` = 낚싯대 끝에서 수평거리. 고리(`TorusMesh`)는 착지점 0.08 m 위, 크기 `max(1, cast_dist/10)`배, 초록(물)/빨강(땅).
- FLYING은 누적 시간 `_acc`를 `STEP` 단위로 소비하므로 **예측과 실제 궤적이 같다**. 물이면 물결(1.0) + `_start_wait()`, 땅이면 "땅에 떨어졌다…".

## 3. 기다리기·건드림·입질

```
_start_wait(extra):
    _timer   = randf(3, 8) · (1 − 0.18·bait) + extra
    _nibbles = randi(0, 3)
    _nibble_t = randf(0.8, max(1.0, _timer·0.45))     # 첫 건드림
```

- 건드림: `_nibble_t`가 0이 될 때마다 `_nibbles -= 1`, 찌가 0.09 m 잠김(`_dip`, 0.5 m/s로 복귀), 작은 물결(0.4), 다음 건드림까지 `randf(0.7, 1.6)`초.
- 입질 조건: `_timer ≤ 0` **그리고** `_nibbles == 0`. 건드림이 남아 있으면 타이머가 끝나도 입질이 미뤄진다.
- 입질: `bite_time = 1.3 + 0.15·bait` 초 안에 좌클릭해야 한다. 큰 물결(1.4) + 화면 흔들림 0.12. 놓치면 `_start_wait()`로 다시 기다린다(미끼 소모 개념 없음).
- WAITING 중 좌클릭 = 헛챔질 → `_start_wait(2.0)`.
- 배가 멀어져 찌가 낚싯대 끝에서 `max_line + 4` m 넘게 떨어지면 줄이 다 풀려 회수.

## 4. 챔질 (`_hook`) — 어종·크기·변종

미끼별 희귀도와 [해역별 어종 확률](../../design/game-design.md#해역별-어종-확률)은 찌 위치를 기준으로 한다. 유리병은 갈매기항에서 중급 미끼로 챔질할 때만 나온다. 두 번째·세 번째는 각각 25%, 앞서 얻지 못하면 네 번째에 확정이다.

```
_fish    = Data.fish_by_id(await net.resolve_hook(찌 위치, 장착 미끼, 유령선 주변 여부))
t        = randf() ^ (2.2 − 0.35·bait)                    # 큰 놈은 드물다
_fish_cm = round(lerp(min, max, t))
변종: 잡동사니(id가 "junk"로 시작)가 아니면 roll = randf(), VARIANTS를 차례로 빼며 판정
_fish_cm = round(_fish_cm · variant.size_x)
```

| 변종 | 확률 | 크기 | 가격 |
|---|---|---|---|
| giant 거대 | 6% | ×1.6 | ×3 |
| gold 황금 | 1.5% | ×1 | ×10 |
| rainbow 무지개 | 0.4% | ×1 | ×25 |
| normal | 나머지 | ×1 | ×1 |

싸움 초기값: `dist = max(수평거리, LAND_DIST + 4)`, `stamina = 1`, `tension = 0.4`, `tilt = 0`, `pull_dir = ±1` 무작위, 시작부터 돌진(`_dash_t = 0.9`), 방향 전환 타이머 `_phase_t = 1.6`, `_kick = 1`(낚싯대 위로 튐), 화면 흔들림 `0.25 + 0.3·s`.

`heft`(HUD "걸렸다! — …"): `s < 0.2` 가볍다 · `< 0.5` 쓸만하다 · `< 0.9` 묵직하다! · 그 이상 괴물이다!!

## 5. 싸움 모델 (`_fight`)

`s` = 어종 `strength`(0..1). 매 프레임:

| 단계 | 식 |
|---|---|
| 줄 보정 | `line_k = 1 − 0.15·line` |
| 지침 | `tired = stamina ≤ 0` |
| 방향 바꾸기 | `_phase_t ≤ 0`이고 안 지쳤으면: 70% 확률로 `pull_dir` 반전, `_phase_t = randf(1.3, 2.8)`, `stamina > 0.2`면 `0.2 + 0.35·s` 확률로 돌진(0.9초, 흔들림 `0.1 + 0.2·s`) |
| 기울이기 (연타) | A(`move_left`)·D(`move_right`)를 **누른 순간**마다 `tilt ± 0.34`(−1..1), 매초 1.6씩 0으로 풀림 → 초당 약 5회 연타면 끝까지. 달리는 반대 키면 `combo += 1`, `tap_t = 0`; 아니면 `combo = 0`, `miss_t = 0.35`(빨간 깜빡). `tap_t > 0.6`이면 콤보 끊김 |
| 버티기 정도 | `counter = −tilt · pull_dir` (+1 = 달리는 반대로 기울임, −1 = 같은 쪽) |
| 물고기 힘 | `pull = tired ? 0 : (0.28 + 0.42·s) · (dashing ? 1.8 : 1)` |
| 장력 목표 | `target = pull · (1 − 0.55·max(counter,0) + 0.6·max(−counter,0))` `+ (감는 중이면 tired ? 0.3 : 0.38)`, 그 뒤 `× line_k` |
| 장력 | `tension → target`, 올라갈 때 1.4/s, 내려갈 때 1.0/s |
| 감기 속도 | `reel_speed = 2.6 · (1 + 0.25·rod) · (tired ? 2 : 1)` m/s |
| 끌려감 | `drift = pull · 2.8 · (1 − 0.6·max(counter,0))` |
| 거리 | `dist += (drift − (감는 중 ? reel_speed : 0)) · dt` |
| 체력 소모 (안 지쳤을 때) | `drain = 0.04 + 0.08·max(counter,0) + (dashing ? 0.05 : 0) + (GREEN_LO ≤ tension ≤ GREEN_HI ? 0.1 : 0)`; `stamina −= drain·dt / (0.3 + 1.7·s)` |

`GREEN_LO = 0.25`, `GREEN_HI = 0.8`. HUD는 0.92 이상을 빨강 칸, 0.88 초과면 "줄이 끊어진다!" 경고와 표시기 떨림.

**종료 조건** (위에서부터 검사):

| 조건 | 결과 |
|---|---|
| `tension ≥ 1.0`이 누적 `0.45 + 0.15·line`초 넘음 (`_over_t`, 1 미만이면 같은 속도로 감소) | "툭! 줄이 끊어졌다…" → IDLE |
| 안 지친 상태에서 `tension < 0.08`이 2.5초 연속 (`_slack_t`) | "줄이 느슨해서 바늘이 빠졌다…" → IDLE |
| `dist > max_line` (`50 + 15·reel`) | "줄이 다 풀려 버렸다…" → IDLE |
| `dist ≤ LAND_DIST (2.4)` | `_land()` → LANDED |

**손으로 계산해 본 예** (s = 0.5, 돌진 아님, 감는 중, 업그레이드 0): `pull = 0.49`

| 기울임 | target | 결과 |
|---|---|---|
| 반대로 끝까지 (counter +1) | 0.49·0.45 + 0.38 = **0.60** | 초록. 체력 소모 0.22/1.15 ≈ 0.19/s → 약 5초면 지침 |
| 안 기울임 (0) | 0.49 + 0.38 = **0.87** | 노랑, 초록 보너스 없음 |
| 같은 쪽 (−1) | 0.49·1.6 + 0.38 = **1.16** | 1.0 넘어 0.45초 뒤 끊어짐 |

지친 뒤에는 `pull = 0`이라 감기만 하면 장력 0.3·line_k, 감기 속도 2배로 끌려온다.

줄이 물에 들어가는 지점(`_target`): 낚싯대 끝에서 `_fwd`(챔질 때 찌 방향) 기준 옆으로 `_lat` 라디안 돌린 방향 × `dist`. `_lat → pull_dir·0.6`(지치면 0), 속도 0.8/s. 수면 아래 0.35 m(지치면 0.05 m). 돌진 중이면 물결이 더 자주·크게 생긴다.

## 6. 착지와 가격

```
fish_price = round(price · (cm / size_x / mid)² · price_x)      mid = (min + max) / 2
```

거대 변종은 크기를 1.6배로 키웠지만 가격 계산에서는 그 배율을 나눠 원래 크기로 되돌린 뒤 `price_x = 3`만 곱한다. 오늘의 시세(×1.5)는 여기서가 아니라 판매 시 `Game.sale_price()`에서 붙는다.

`_land()`:
1. `game.record(fish, cm, variant)` — **착지 순간 도감에 기록**한다(놓아줘도 도감에는 남는다). 결과 `{new, record, new_variant, prize}`.
2. `catch_info` 채움 → HUD가 카드를 띄운다([ui.md](ui.md#잡은-물고기-카드)).
3. 모델: `Assets.load_fitted(Data.model_id(fish), cm/100)` + `tint_variant()`. 가장 긴 축이 세로가 되게 돌려 낚싯대 끝 아래에 매단다(모델은 머리가 +Z라 `x = −π/2`면 머리가 위). 이름표는 없다(카드가 이름을 보여 준다).
4. LANDED에서 E → `game.add_catch(...)`. 어창이 가득 차면 안내만 뜨고 **물고기를 계속 들고 있다**(놓아주거나, 팔고 와서 넣으면 된다). 우클릭 → "놓아줬다".

## 7. 업그레이드 효과 (코드 기준)

`_lv(key) = game.level(key)` (0..3).

| 키 | 코드에서 바뀌는 것 |
|---|---|
| `rod` 낚싯대 | `reel_speed × (1 + 0.25·lv)` — 지쳤든 아니든 모든 감기에 적용 |
| `reel` 릴 | 발사 속도 `× (1 + 0.12·lv)`, 줄 길이 `50 + 15·lv` m |
| `line` 낚싯줄 | 장력 목표 `× (1 − 0.15·lv)`, 끊어지기까지 `0.45 + 0.15·lv`초 |
| `bait` 미끼 | 대기 `× (1 − 0.18·lv)`, 크기 지수 `2.2 − 0.35·lv`(큰 개체↑), 챔질 허용 시간 `1.3 + 0.15·lv`초 |

배 관련(`engine`, `hold`, `tank`, `hull`)은 [boats.md](boats.md)·[data.md](data.md).

## 8. 1인칭 손·낚싯대 리그

### 구성 (`_build_rod`)

`_rod`(Node3D)는 `player.cam`의 자식. 손 모델을 순서대로 찾는다.

| 우선순위 | 모델 | 결과 |
|---|---|---|
| 1 | `fp_hands_split` | 손+그립 모델에서 왼손이 `LeftHand` 메시로 분리됨 → 왼손이 크랭크 원을 돈다 |
| 2 | `fp_hands_rod` | 분리 안 된 원본 → 감을 때 손 전체가 살짝 흔들린다 |
| 3 | 없음 | **절차적 폴백**: 코르크 그립·릴 시트·스풀·림·크랭크, 오른 주먹, 크랭크에 붙은 왼손(+손목시계), 팔뚝·소매 캡슐 |

모델 경로(1·2): `load_fitted(name, HANDS_LEN = 0.62, 180°)`. `_rod.position = (0.17, −0.25, −0.82)`. 모델 안의 낚싯대 축 끝(`HANDS_TIP = (−0.10, 0.39, 0.5)` × 길이, 180° 돌렸으니 x·z 부호 반전)이 첫 마디와 만나도록 `hands.position = (0, 0, −0.08) − tip`. 그림자 끔.

블랭크(`_build_blank`): 6마디(`ROD_SEGMENTS`), 마디 길이 0.38 m, 반지름 0.013 → 0.004로 가늘어짐, 검정/빨강 교대, 마디마다 가이드 링. 마지막에 `_tip` 노드 — 줄과 예측이 모두 이 점에서 시작한다. 휨: 각 마디 `rotation.x = −_bend/6`.

`split_hands.py`(Blender, `--background --python`): glTF 기준 +X·낮은 쪽(Blender 좌표 `x > −0.035`, `z < 0.30`)의 면을 떼어 `LeftHand` 오브젝트로 분리, 나머지는 `Hands`. 결과를 `assets/models/fp_hands_split.glb`로 쓴다. 모델 생성 자체는 [asset-pipeline.md](../asset-pipeline.md).

### 크랭크 원

| 리그 | 감는 중 각속도 | 움직임 |
|---|---|---|
| split | 13 rad/s | `LeftHand.position = base + (0, sin a, cos a − 1) · CRANK_R(0.04)` — X축(릴 축) 둘레의 원 |
| 원본 모델 | 13 rad/s | `hands.rotation = (w, 0, 0.6w)`, `w = 0.012·sin a` |
| 절차적 | 14 rad/s | `_crank.rotation.x = −a`, 왼손은 크랭크 자식이라 함께 돈다. 팔뚝은 고정 팔꿈치(`R_ELBOW`, `L_ELBOW`)에서 손목까지 매 프레임 `_span()`으로 늘인다 |

"감는 중" = `state == FIGHT` 이고 S(`move_back`) 또는 좌클릭(`reeling`). 싸움 중엔 발이 묶여(`player.locked`) A/D/S가 걷기에 쓰이지 않는다.

연타 한 번마다 낚싯대가 0.34만큼 기울고 초당 1.6씩 풀린다. 반대쪽으로 기운 상태에서 맞는 키를 누르면 먼저 곧게 펴진 뒤 새 쪽으로 기운다(방향 전환이 한 번에 됨 — 전설처럼 힘센 물고기가 방향을 바꿀 때 줄이 끊어지지 않게). 자동 시험은 `fishing.tap_inject`(−1 A / +1 D)로 연타를 넣는다.

HUD(`hud.gd` `Overlay._draw_fight`, 콘솔 QTE식, 패널·문장 없음): 조준점 둘레 240° 호가 장력(초록 칸 `GREEN_LO..GREEN_HI`, 끝 0.92–1.0 빨강, 끝점 흰 점), 안쪽 주황 호가 물고기 힘, 아래에 거리 `Nm`. 달리는 동안 버틸 쪽(오른쪽으로 달리면 왼쪽)에 동그란 버튼 하나(`_button`: A 또는 D, 퍼져 나가는 고리 2개, 누른 직후 0.09초 눌림·금색, 빗나가면 빨강, 돌진 중이면 더 떨림), 콤보 3 이상이면 "×N". 조준점 아래에 작은 S 버튼(감는 중이면 눌림 + 초록 고리). 장력 > 0.88이면 빨간 S "떼!", 지치면 큰 S "꾸욱"과 남은 거리 고리.

### 층층이 쌓는 애니메이션 (`_process` 끝 + `_animate_hands`)

기본 자세 `_pose`(라디안)가 상태별 목표로 `k = 1 − exp(−9·dt)` 감쇠로 다가가고, 그 위에 오프셋을 더한다.

| 상태 | pitch 목표 | bend 목표 | lean(z) 목표 |
|---|---|---|---|
| 기본(IDLE·WAITING) | 0.22 | 0 | 0 |
| CHARGING | `0.3 + 0.95·charge` (어깨 뒤로 젖힘) | 0 | 0 |
| FLYING | 0.1 | 0 | 0 |
| BITE | 0.22 | 0.35 | 0 |
| FIGHT | `0.32 + 0.3·tension` | `0.25 + 1.1·tension` | `−tilt·0.4` |
| LANDED | 1.0 | 0.5 | 0 |

yaw 목표는 항상 0.1. `_bend`는 `1 − exp(−10·dt)`로 따라간다.

| 층 | 입력 | 위치 오프셋 / 회전 | 감쇠 |
|---|---|---|---|
| 숨쉬기 | 가만히 | `y += sin(1.6·t)·0.004·(1 − moving)` | — |
| 걸음 | 몸체 수평 속도 `spd` (조타 중 0), `moving = clamp(spd/4)` | 위상 `_walk += dt·(5 + 1.4·spd)`; `y −= |sin|·0.02·moving`, `x += sin·0.012·moving` | — |
| 기울임 | 싸움 중 A/D (`tilt`) | `x += 0.06·tilt`, 회전 z `−0.08·tilt` | `tilt` 5/s |
| 챔질 킥 | `_hook()`이 `_kick = 1` | `y += 0.05·kick`, 회전 x `+0.5·kick` | 3.5/s |
| 캐스팅 스윙 | 던질 때 `_swing = 1` | `z −= 0.06·swing`, 회전 x `−0.75·swing` | 2.8/s |
| 떨림 | 물고기 돌진 중 (`dashing`) | 매 프레임 ±0.007 무작위 | — |
| 화면 흔들림 | `player.shake()` (챔질·입질·돌진·지침·착지) | 카메라 지터 | player.gd, 1.5/s |

최종: `_rod.position = base + off`, `_rod.rotation = _pose + (kick·0.5 − swing·0.75, 0, −0.08·tilt)`. `base`는 모델 리그면 `_rod_base`, 폴백이면 `(0.2, −0.27, −0.5)`.

## 9. 그 밖의 시각 요소

| 요소 | 구현 |
|---|---|
| 찌 | 흰 구(r 0.14) + 빨간 발광 원뿔, `top_level` |
| 줄 | `ImmediateMesh` 13점 line strip, 끝점 `_tip` → `_target`. 처짐: WAITING/BITE 길이의 6%, FIGHT `5%·(1 − tension)`, LANDED는 끝에서 0.25 m 아래 |
| 물결 | `TorusMesh` 고리, 0.9초 동안 `(1 + 3t)·size`로 커지며 투명해짐 |
| 착지 고리 | §2 참고 |

## 10. 디버그 진입점

| 함수 | 플래그 | 하는 일 |
|---|---|---|
| `debug_scene("charge")` | `--scene=charge` | CHARGING, `debug_hold = true`로 계속 충전 |
| `debug_scene("bite")` | `--scene=bite` | 플레이어 앞 14 m에 찌, BITE, `bite_time = 99` |
| `debug_scene("fight")` | `--scene=fight` | 앞 18 m에서 `_hook()` 후 `FISH[3]`(망둥어)로 바꾸고 `tension 0.62`, `stamina 0.55`, `tilt −0.8`, 방향 고정, 계속 감기 |
| `debug_land(i, cm, variant)` | `--fish=번호,cm[,변종]` | 그 물고기를 바로 착지 상태로 |

전체 플래그와 셀프테스트의 낚시 구간은 [testing.md](../testing.md).
