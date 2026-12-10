# UI — 디자인 시스템과 화면들

> 한 줄 요약: 모든 화면은 `style.gd`의 색·폰트·패널·버튼·키캡으로 코드에서 조립하며, 플레이 중 HUD(유리 패널)와 메뉴·해도·도감(종이 패널 모달) 두 계열로 나뉜다.

**관련 파일**
- [src/ui/style.gd](../../../src/ui/style.gd) — 디자인 시스템 (정적 함수만)
- [src/ui/hud.gd](../../../src/ui/hud.gd) — 플레이 화면 (+ 내부 클래스 `Overlay`의 직접 그리기)
- [src/ui/map_view.gd](../../../src/ui/map_view.gd) — 손그림 해도 컨트롤 (미니맵과 전체 해도가 공유)
- [src/ui/chart.gd](../../../src/ui/chart.gd) — 전체 해도 화면 (M)
- [src/ui/dex.gd](../../../src/ui/dex.gd) — 물고기 도감 (Tab)
- [src/ui/menu.gd](../../../src/ui/menu.gd) — 수산시장·낚시점 (E)
- [src/ui/thumbs.gd](../../../src/ui/thumbs.gd) — 어종 썸네일 렌더러
- [src/game.gd](../../../src/game.gd) — 탐험 격자·항적·돈·어창·도감
- [tools/slice_icons.py](../../../tools/slice_icons.py) — 아이콘 시트 자르기
- `assets/ui/icons/`, `assets/ui/raw/`, `assets/fonts/NotoSansKR-VF.ttf`

입력·마우스 캡처 규칙은 [architecture.md §4](../architecture.md#4-입력-라우팅).

---

## 1. `style.gd` 디자인 시스템

`extends RefCounted`, 모두 `static`. 각 화면은 `const Style := preload("res://src/ui/style.gd")`로 쓴다.

### 색

| 상수 | 값 | 용도 |
|---|---|---|
| `INK` | `#1b2a3d` | 종이 위 글자·테두리, 3D 이름표 외곽선 |
| `INK_SOFT` | `#4a5a6e` | 보조 글자 |
| `PAPER` / `PAPER_DARK` | `#f7eed6` / `#e7d8b1` | 종이 패널 / 해도 옆 패널 |
| `GOLD` / `GOLD_DARK` | `#f5b82e` / `#b9801a` | 돈, 기어 표시, 판매 버튼 |
| `CORAL` / `CORAL_DARK` | `#ea5a43` / `#a83a28` | 경고, 선택된 탭, 새 기록 배지 |
| `MINT` | `#3dcf92` | 좋은 소식, 진행 막대, 업그레이드 단계 점 |
| `SEA` / `SEA_DARK` | `#2b8fd0` / `#1b5f92` | 기본 버튼 |
| `GLASS` | `(0.06, 0.10, 0.17, 0.80)` | HUD 유리 패널 바탕 |
| `CREAM` | `#fff6df` | 키캡, HUD 강조 글자 |

hud.gd는 `GREEN`/`AMBER`/`RED`/`INK`/`CREAM`을 따로 상수로 다시 정의해 쓴다(값은 같은 계열).

### 폰트

`font(weight := 700) -> Font`: `NotoSansKR-VF.ttf`(가변 폰트)에 `FontVariation`으로 `wght` 축을 지정해 굵기별로 캐시. 파일이 없으면 `ThemeDB.fallback_font`.

| 굵기 | 쓰는 곳 |
|---|---|
| 500 | (주석상 본문용) |
| 600 | 설명·부제 |
| 700 | 기본 (`theme().default_font`), 작은 라벨 |
| 800 | HUD 라벨 기본, 수치 |
| 900 | 제목, 숫자, 버튼, 키캡, 3D 이름표·간판 |

### 패널·버튼

| 함수 | 결과 |
|---|---|
| `box(bg, border, width, radius=14, pad=16)` | 기본 `StyleBoxFlat` (안티에일리어싱) |
| `paper(pad=24)` | 크림 종이 + 잉크 테두리 4 px, 둥글기 20, 그림자 — 메뉴·카드 |
| `glass(pad=14)` | 어두운 유리 + 크림 테두리 2 px, 둥글기 16 — HUD |
| `button_box(top, edge, pressed)` | 장난감 버튼: 아래 테두리 7 px(눌리면 2 px, 내용이 5 px 내려감) |
| `theme()` | 공용 `Theme`: 기본 폰트 700/20 px, Label 잉크, PanelContainer/Panel = `paper()`, Button = SEA 버튼(비활성 회갈색), ProgressBar = 민트, 스크롤바, HSeparator |

### 위젯

| 함수 | 결과 |
|---|---|
| `label(text, size=20, color=INK, weight=700)` | 마우스 무시 Label |
| `hud_label(text, size=22, color=WHITE, weight=800)` | 3D 위에 얹는 흰 글자 + 어두운 외곽선(`max(6, size/4)`) |
| `icon(name)` / `icon_rect(name, px)` | `assets/ui/icons/<name>.png` 캐시 로드 (없으면 `null`) / 정사각 TextureRect |
| `keycap(key, size=18)` | 크림 키캡 (아래 테두리 4 px) |
| `prompt_into(row, text, size=20)` | `"[E] 배에 타기    [Q] 넣기"` 같은 문자열에서 `[…]`를 정규식으로 찾아 키캡으로, 나머지는 `hud_label`로 `row`를 다시 채움 |
| `header(title, icon, subtitle)` | 종이 화면 제목줄: 아이콘 56 px + 제목 34/900 + 부제 17/600 |
| `modal(parent, min_size) -> [root, col]` | 전체 화면 어둡게(0.6) + 가운데 종이 패널. `root.theme = theme()`. 내용은 `col`(VBox)에 넣는다 |

## 2. HUD (`hud.gd`)

`CanvasLayer`. Main이 매 프레임 `hint_text`, `message_text`, `peek_open`, `set_overlay_open()`을 넣고, 나머지는 `game`/`player`/`boat`/`fishing`을 직접 폴링한다. 오버레이가 열리면 `visible = false`.

| 부품 | 위치 | 내용 |
|---|---|---|
| 지갑 | 왼쪽 위, 유리 알약 | 동전 아이콘 + 돈(금색 900), 아이스박스 아이콘 + `어창 n/cap`(가득 차면 빨강) |
| 미니맵 | 오른쪽 위 240 px 원 | `Panel`(둥글기 120, `clip_children = ONLY`)이 원형 마스크. 북쪽을 위로 두고 테두리에 N·NE·E·SE·S·SW·W·NW를 표시. 안에 `MapView`(`mpp 1.7`, `follow`, 라벨 없음, `round_frame`) |
| 시선 방향계 | 상단 중앙 | 활성 카메라의 수평 방위. 북쪽 0°에서 시계 방향으로 증가. 5° 눈금, 15° 간격 숫자 또는 방위, 중앙에 현재 각도 |
| 구역 이름 / 상태 | 미니맵 아래 | `Data.ZONES[zone_at(플레이어)].name` / 승선 중이면 "나룻배" 또는 엔진 상태·기어·노트 + `체력 x/y분` 또는 `연료 x/y분` |
| 프롬프트 | 아래 가운데 | `hint_text`가 바뀔 때만 `Style.prompt_into(…, 22)` |
| 토스트 | 위 가운데, 유리 | `message_text` (낚시 메시지 우선, 없으면 `player.notice`) |
| 입질 "!" | 화면 중앙 위 | 130 px 호박색, `BITE` 동안 깜빡이며 커졌다 작아짐 |
| 구역 배너 | 위 가운데 | 구역이 바뀌면 이름(60 px) + `desc`, 4초 페이드. 게임 시작 첫 구역은 건너뜀 |
| 키 안내 | 왼쪽 아래 | `M 해도 · Tab 도감 · Q 낚싯대` |
| 잡은 물고기 카드 | 오른쪽 가운데 | 아래 참고 |
| 어창 패널 | 오른쪽 가운데 | 아래 참고 |
| `Overlay` (직접 그리기) | 전체 | 조준점, 던지기 게이지, 싸움 패널, 조타/노 패널 |

### 잡은 물고기 카드

`fishing.state == LANDED`가 되는 순간 `_fill_card(fishing.catch_info)` 한 번, 상태가 끝나면 숨김.

- 배지: `NEW! 도감 등록` / `최고 기록 갱신!` / `낚았다!`; 새 변종이면 `<변종> 변종 첫 포획!`; 도감 보상이 있으면 `  도감 보상 +N원`.
- 썸네일(`thumbs.texture(id)`, 변종이면 `modulate`로 금색/무지개 기운), 제목 `"<변종> 이름  Ncm"`, 별 5개 중 `Data.stars(fish)`개, `시장가 약 N원`, 한 줄 설명, `E 어창에 넣기 · 우클릭 놓아주기`.

### 어창 패널

수조를 들여다볼 때(`peek_open`). 내용 키(`개수|총액`)가 바뀔 때만 다시 만든다. 행마다 썸네일 + `<변종> 이름` + cm + `game.sale_price()`원, 아래에 `모두 팔면 약 N원`. 비면 "텅 비었다…".

### `Overlay` 그리기

| 그림 | 조건 | 내용 |
|---|---|---|
| 조준점 | 항상 | 점 + 링 |
| 던지기 게이지 | `CHARGING` | 반지름 34 링이 `charge`만큼 차오름(초록=물/빨강=땅) + 아래 `Nm` |
| 싸움 패널 | `FIGHT` | 600×168 유리: `걸렸다! — <heft>`, 거리, **장력 막대**(초록 칸 `GREEN_LO..GREEN_HI`, 빨강 칸 0.92–1.0, 표시기 색 파랑<0.25 / 초록 / 호박>0.8 / 빨강>0.92, 0.88 넘으면 떨림), 물고기 힘(주황) 막대, 지시문(`지쳤다! 좌클릭으로 쭉 감아라` / `줄이 끊어진다! 좌클릭을 놓아라` / `오른쪽으로 달린다 — A를 눌러…`), 달리는 쪽 화면 옆에 화살표 3개(돌진 중이면 깜빡임) |
| 조타 패널 | `player.at_helm`, 엔진 배 | 엔진 램프(빨강/호박/초록), 기어 텔레그래프 5칸(현재 금색), 노트·방위, 키 위치 막대, 키캡 `R 시동 · W/S 기어 · A/D 키 · E 놓기`, 연료 막대. 엔진 꺼짐·정지·속도 0이면 위에 `R을 눌러 시동부터 걸자` |
| 노 패널 | `player.at_helm`, 노 배 | `노 젓는 중`, 노트, 체력 막대(30%/10% 경계 색), 조작 안내 |

## 3. 해도 (map_view.gd + chart.gd)

### `MapView` (Control) — 세 층

북(−Z)이 위. `center`(월드 xz) + `mpp`(미터/픽셀)로 `w2s()`/`s2w()` 변환.

| 층 | 노드 | 그리는 것 |
|---|---|---|
| 1. 바탕 | `MapView._draw()` | 양피지(`icons/parchment.png`, 없으면 PAPER) → 바다 물감 → 앞바다 원(`COAST_R`) → 링 구역 원(`ZONES.color`, 호버 구역은 진하게 + 점선 테두리) → 항구 사각형 → 남쪽 본토(z > 40: 풀밭·모래·해안 해칭) → `LAND_RECTS` 사각형 → 등대섬 → `Data.features()` 모양(유빙·빙산·바위·첨탑·산호(확대 시)·떠 있는 섬 그림자·솟는 폭포) → 랜드마크 그림 `ICONS`(wreck, ghost_ship, lighthouse_islet, tentacle, palm_islet) → 구역 그림(coral, storm, ice, beyond, trench) → 항구 그림 → **지나온 항로** `game.trail`(빨강 점선, 한 칸씩 건너뜀) |
| 2. 안개 | 자식 `ColorRect` + `FOG_SHADER` | 미탐험 칸을 양피지로 다시 덮음. 마스크 = `game.explored`로 만든 `map_w × map_h` 이미지(본 칸 알파 0, 못 본 칸 0.97). 양피지 rg로 가장자리를 흔들고, 경계에 약간 어두운 테. 본토(`coast_y` 아래)는 항상 보임 |
| 3. 위 | 자식 `Control` `_top`, `draw` 시그널 → `_draw_top()` | 안개 위에: 본 구역 이름(`game.seen(label_at)`), "갈매기항", 확대(`mpp < 0.9`) 시 `PLACES`, **배 아이콘**(`-boat.yaw` 회전 + 맥동), 육지에 있을 때 플레이어 삼각형, 미니맵이면 금테 + 영어 8방위 / 전체 해도면 나침반 장미 + 축척 막대(500/100/50 m) + 이중 테두리 |

안개 텍스처는 `game.explored_version`이 바뀔 때만 다시 만든다(`_update_fog`). 배가 없어도 `boat` 노드가 있으면 배 아이콘을 그린다(`boat.global_position` 기준).

### 탐험 격자와 항적 (`Game`)

| 항목 | 값 |
|---|---|
| 범위 | `MAP_MIN (−1750, −4250)` ~ `MAP_MAX (1750, 1300)` |
| 칸 | `CELL = 50` m → `map_w = 70`, `map_h = 111`, `explored: PackedByteArray` |
| 시작 | 원점 반경 700 m 공개 + 칸 중심 z > 40(마을·언덕)은 항상 공개 |
| 공개 | Main이 0.4초마다 `reveal(플레이어 xz)` — 반경 `SIGHT = 320` m. 새 칸이 열리면 `explored_version += 1` |
| `seen(p)` | 그 점의 칸이 공개됐나 (해도 이름·옆 패널 "미지의 바다") |
| 항적 | 정박 중이 아니면 0.4초마다 `add_trail(배 xz)` — 마지막 점에서 30 m 넘게 움직였을 때만, 최대 600점 |

### `chart.gd` (CanvasLayer, layer 10)

- 왼쪽에 해도(900×660), 오른쪽에 구역 정보(370 px), 아래에 조작 안내와 ‘전체 해도 보기’ 버튼이 있다.
- 해도를 열면 플레이어 주변을 1.5 m/px로 표시한다. 우측 상단의 작은 전체 해도에는 탐험 기록, 내 위치(붉은 점), 본 지도가 표시하는 범위(밝은 사각형)가 표시된다. 전체 해도를 클릭하면 해당 위치로 이동한다.
- 좌클릭 드래그 또는 게임 이동 키(WASD)로 이동하고 휠로 마우스 위치를 기준으로 확대·축소한다. ‘전체 해도 보기’를 누르면 경계 전체가 보인다. 최대 확대는 0.3 m/px, 최대 축소는 전체 보기다.
- 옆 패널: 마우스 아래 구역(없으면 현재 구역). 구역이나 탐험 버전이 바뀔 때 다시 만든다 — "지금 여기" 태그, 아이콘, 이름·설명(중심을 봤으면, 아니면 "미지의 바다"), `zone_block()` 경고, `여기서 잡히는 물고기 got / total`(가중치 ≥ 5인 어종, 못 잡은 건 검은 실루엣 + "???").
- 닫기: M(Main 토글) 또는 Esc(`_input`).

## 4. 도감 (`dex.gd`, Tab)

- 모달 1220 px: 제목 + `잡은 종 / 전체종   변종 N / 156` + 진행 막대, 4열 카드 그리드(스크롤), 아래 키 안내.
- `open()`이 `thumbs.refresh()` 후 `_rebuild()` — 열 때마다 다시 만든다.
- 카드: `No.NN`, 별(못 잡았으면 흐림), 썸네일(못 잡았으면 검은 실루엣), 이름 또는 `???`, 잡았으면 변종 칩(거대=SEA, 황금=GOLD, 무지개=CORAL; 잡은 변종만 색), 정보 — 잡음: `최대 Ncm · N마리` + 구역 이름(`Data.zone_names`) + 설명 / 못 잡음: `소문: <구역들>에서 봤다는 사람이 있다.`
- "변종 N / 156" 표시는 `game.variants_caught()`(종마다 잡은 거대·황금·무지개 수의 합)와 (잡동사니 제외 종 수 × 변종 3)이다.
- 닫기: Tab(Main 토글) 또는 Esc.

## 5. 수산시장·낚시점 (`menu.gd`, E)

`CanvasLayer` layer 10, 모달 760 px. 열려 있는 동안 **무언가 바뀔 때마다 `_rebuild()`로 내용 전체를 다시 만든다**. 닫기: E 또는 Esc(`_input`에서 처리하므로 Main이 같은 E로 다시 열지 않는다). 아래에 `E 또는 Esc 닫기`.

### 수산시장 (`open("market")`)

- 제목 "갈매기항 수산시장" + 지갑.
- 오늘의 시세 띠: `오늘의 시세 — <bonus_fish> 1.5배!`.
- 어창 목록(최대 5줄 높이 스크롤): 썸네일, 이름, cm, 시세 대상이면 경고 아이콘, `game.sale_price()`원.
- 금색 `전부 팔기   +N원` 버튼 → `game.sell_all()` → `다 팔았다!  +N원`.

### 낚시점·조선소 (`open("shop")`)

- 탭 두 개: `장비 업그레이드`(`gear`) / `배 사기`(`boats`). 선택된 탭은 코랄 버튼. `_tab`은 닫아도 유지된다.
- **장비**: 2열 그리드, `Game.ORDER` 순서로 업그레이드 카드 — 아이콘(`SHOP_ICONS`: rod, reel, line, bait, engine, hold, tank→engine, hull→anchor), 이름, 단계 점(민트), 설명, 가격 버튼(`최고 단계` / 돈 부족이면 비활성) → `game.buy(key)`.
- **배**: `지금: …`, `BOAT_ORDER` 순서로 배 카드 — 배 아이콘, 이름, `어창 N칸 · 연료/체력 N분 · N노트`, 설명 + `새로 갈 수 있는 곳`, 버튼(`타는 중` / `이미 더 큰 배` / 가격) → `game.buy_boat(id)` → `Game.changed` → Main이 배를 교체([boats.md](boats.md#2-set_hullid)).

## 6. 썸네일 (`thumbs.gd`)

- `_ready`에서 `Data.FISH`마다 `SubViewport`(320×160, 투명 배경, `own_world_3d`, MSAA 4x, `UPDATE_ONCE`)를 만든다: 흰 환경광 0.75 + 방향광, 모델 `load_fitted(Data.model_id(fish), 1.0, 90°)`(머리가 오른쪽), fov 30 카메라 (0, 0.12, 1.65).
- `texture(id)` → 그 뷰포트의 `ViewportTexture`. 카드·시장·어창 패널·도감·해도 옆 패널이 모두 같은 그림을 쓴다.
- `refresh()` → 모두 `UPDATE_ONCE` 다시 (도감을 열 때).
- 새 어종은 `Data.FISH`에 넣기만 하면 자동으로 생긴다. 모델이 없으면 `proxy` 모델로 렌더된다([data.md](data.md#새-어종-추가하기-끝까지)).

## 7. 아이콘

`assets/ui/icons/*.png` (256×256 투명). [tools/slice_icons.py](../../../tools/slice_icons.py)가 `assets/ui/raw/`의 codex 그림에서 만든다:

| 원본 | 결과 |
|---|---|
| `sheet_map.png` (4×4, 마젠타 바탕) | lighthouse, wreck, ghost_ship, iceberg, palm_islet, rock_islet, sea_stack, tentacle, floating_island, sky_whale, harbor, boat, coral, storm, jelly, fish_school |
| `sheet_ui.png` (4×4, 마젠타 바탕) | coin, cooler, rod, reel, line, bait, engine, hold, compass, map, dex, helm, star, alert, shark, anchor |
| `compass.png` | compass_rose (512) |
| `parchment.png` | parchment (1024, 불투명) |

마젠타 키잉: `mag = clip(min(r, b) − g)`, `alpha = clip(1 − (mag − 0.35)/0.4)`, 가장자리 분홍 번짐 제거 → 알파 경계로 잘라 가운데 정렬. 실행: 프로젝트 루트에서 `python -I tools/slice_icons.py` (numpy, Pillow 필요). 새 PNG를 넣은 뒤에는 Godot `--import`를 돌려야 `ResourceLoader.exists()`가 찾는다([testing.md](../testing.md)). 아이콘 이름은 `Data.ZONES[*].icon`, `map_view.ICONS`, `menu.SHOP_ICONS`, `Data.BOATS[*].icon`과 각 화면 코드에서 문자열로 참조한다 — `Style.icon()`이 `null`이면 조용히 안 그린다.

## 고수의 대화와 기술 해금

`mentor_dialogue.gd`는 바다가 보이는 화면 하단에 화자와 대사 한 줄을 표시한다. F로 말을 걸고 E로 넘긴다. 작별 인사를 확인하면 크루의 발견 수첩에 손질법을 기록하고 중앙에 기술 해금 창을 연다. 도중에 Esc로 나가면 다음에 처음부터 들을 수 있다. 배운 뒤 다시 말을 걸면 안부를 나눈다.

상급 미끼의 ‘새로 배움’ 표시는 각 플레이어가 미끼 상자를 처음 열 때 표시한다. 상점과 수첩을 먼저 열어도 표시가 남는다. 확인 여부는 개인 저장 데이터의 `seen_high_bait`에 기록한다.

## 새 화면 추가하기

기존 오버레이(menu/chart/dex)와 같은 모양을 따른다.

1. `src/ui/<name>.gd`: `extends CanvasLayer`, `var game/player/thumbs`, `var is_open := false`.
2. `_ready()`: `layer = 10`, `var built := Style.modal(self, Vector2(폭, 0))`, `_root = built[0]`, 내용은 `built[1]`(VBox)에, `Style.header(...)`로 제목, `_root.visible = false`.
3. `open()`: `is_open = true`, 내용 (재)구성, `_root.visible = true`, `player.input_enabled = false`, `Input.mouse_mode = MOUSE_MODE_VISIBLE`.
4. `close()`: `if not is_open: return`, 반대로 되돌리고 `MOUSE_MODE_CAPTURED`.
5. `_input(event)`: 열려 있으면 `ui_cancel`에 `close()` + `get_viewport().set_input_as_handled()`.
6. `main.gd`: preload 상수, 변수, `_ready`에서 생성·주입·`add_child`, **`_overlay_open()`에 추가**(그래야 HUD가 숨고, 다른 오버레이·상점과 겹치지 않는다). 키로 열려면 `_setup_input()`에 액션을 추가하고 `_input`에서 `_toggle(<화면>)`. 디버그용으로 `_parse_args`의 `--open`에 분기 추가.
7. 내용이 게임 상태에 따라 바뀌면 열 때 또는 버튼 뒤에 다시 만든다(시그널 구독 없음이 현재 관례).
8. 스크린샷으로 확인: `--open=<…> --shot=...`([testing.md](../testing.md#스크린샷-워크플로)).
