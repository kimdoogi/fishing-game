# UI — 디자인 시스템과 화면들

> 한 줄 요약: 모든 화면은 `style.gd`의 색·폰트·판·버튼·키캡으로 코드에서 조립한다. 항구 간판처럼 굵은 어두운 테두리와 딱딱한 그림자, 제목·숫자·버튼·키는 검은고딕(Black Han Sans), 본문만 Noto Sans KR. 플레이 중 HUD(남색 판)와 메뉴·해도·도감(크림색 간판 + 색 제목판) 두 계열. **글은 최소로**: 부제·설명 문장 없이 아이콘과 숫자, 키 버튼으로 말한다(D31).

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
- `assets/ui/icons/`, `assets/ui/raw/`, `assets/fonts/NotoSansKR-VF.ttf`, `assets/fonts/BlackHanSans-Regular.ttf`(+ `OFL-BlackHanSans.txt`)

입력·마우스 캡처 규칙은 [architecture.md §4](../architecture.md#4-입력-라우팅).

---

## 1. `style.gd` 디자인 시스템

`extends RefCounted`, 모두 `static`. 각 화면은 `const Style := preload("res://src/ui/style.gd")`로 쓴다.

### 색

| 상수 | 값 | 용도 |
|---|---|---|
| `INK` / `INK_SOFT` | `#1b2a3d` / `#56657a` | 간판 위 글자 / 보조 글자 |
| `OUTLINE` | `#13213a` | 모든 테두리·키캡 글자·딱딱한 그림자 |
| `PAPER` / `PAPER_DARK` / `SLOT` | `#f6ead0` / `#e6d3a8` / `#fffaf0` | 간판 바탕 / 해도 옆 패널 / 간판 안 줄·카드 |
| `GOLD` / `GOLD_DARK` | `#f5b82e` / `#b9801a` | 돈, 기어 표시, 주 버튼 |
| `CORAL` / `CORAL_DARK` | `#ea5a43` / `#a83a28` | 경고, 낚시점 제목판, 삭제 |
| `MINT` / `MINT_DARK` | `#3dcf92` / `#1f8d5f` | 좋은 소식, 진행 막대, 매점 버튼 |
| `SEA` / `SEA_DARK` / `NAVY` | `#2b8fd0` / `#1b5f92` / `#1a3150` | 기본 버튼, 시장·도감 제목판, 선택된 탭 |
| `GLASS` | `(0.07, 0.12, 0.2, 0.88)` | HUD 남색 판 바탕 |
| `CREAM` | `#fff6df` | 키캡·버튼 얼굴, HUD 강조 글자 |

hud.gd는 `GREEN`/`AMBER`/`RED`/`GOLD_LIT`를 따로 정의해 쓴다.

### 폰트

- `display()`: **검은고딕**(`BlackHanSans-Regular.ttf`, 굵기 하나, 빠진 글자는 Noto 900으로). 제목판, 숫자(돈·cm·노트), 버튼(테마 기본), 키캡, 배너, 토스트, 입질 "!".
- `font(weight := 700)`: Noto Sans KR 가변 폰트에 `wght`를 지정해 굵기별 캐시. 본문·설명·작은 라벨만.

### 판·버튼

| 함수 | 결과 |
|---|---|
| `box(bg, border, width, radius=8, pad=16)` | 기본 `StyleBoxFlat` |
| `drop(s, dy=8, alpha=0.45)` | 아래로 밀린 딱딱한 그림자(흐림 1 px) |
| `paper(pad=24)` | 크림 간판: 테두리 5 px, 둥글기 12, 그림자 10 px — 메뉴·카드 |
| `slot(bg, rim, pad)` | 간판 안 줄·카드: 테두리 3 px, 그림자 4 px |
| `glass(pad=14)` | HUD 남색 판: 테두리 3 px, 그림자 5 px |
| `button_box(top, edge, pressed)` / `paint_button(b, top, edge, text)` | 장난감 버튼: 테두리 3 px + 아래 9 px(눌리면 4 px). `paint_button`은 normal/hover/pressed와 글자색을 한 번에 |
| `theme()` | 공용 `Theme`: Button = 검은고딕 24 + 외곽선, OptionButton·PopupMenu·LineEdit = 슬롯 모양, ProgressBar = 테두리 있는 민트 |

### 위젯

| 함수 | 결과 |
|---|---|
| `label(text, size, color, weight)` / `title(text, size, color, rim)` | Noto 라벨 / 검은고딕 라벨(`rim` > 0이면 외곽선) |
| `hud_label(...)` / `hud_title(...)` | 3D 위 흰 글자 + 어두운 외곽선 (Noto / 검은고딕) |
| `icon(name)` / `icon_rect(name, px)` | `assets/ui/icons/<name>.png` 캐시 로드 / 정사각 TextureRect |
| `keycap(key, size)` | 크림 키캡(테두리 3 px, 아래 6 px), 검은고딕 |
| `prompt_into(row, text, size)` | `"[E] 타기    [Q] 넣기"`에서 `[…]`를 키캡으로 |
| `chip(icon, text, color, size, bg)` | 아이콘 + 숫자 태그(`[coin] 3,000`), 설명 문장 대신 쓴다 |
| `ribbon(text, icon, color)` / `header(title, icon, _, color)` | 색 제목판(아이콘 + 검은고딕 34, 크림 글자 + 외곽선). 부제는 받지만 쓰지 않는다 |
| `money_tag(text, size)` | 동전 아이콘 + 금색 숫자 |
| `key_row([[키, 말], …])` | 간판 아래 키 안내 줄(`"W/A/S/D"`는 키캡 여러 개) |
| `modal(parent, min_size) -> [root, col]` | 전체 화면 어둡게(0.62) + 가운데 간판 |
| `commas(n)` | 세 자리 쉼표 |

## 2. HUD (`hud.gd`)

`CanvasLayer`. Main이 매 프레임 `hint_text`, `message_text`, `peek_open`, `set_overlay_open()`을 넣고, 나머지는 `game`/`player`/`boat`/`fishing`을 직접 폴링한다. 오버레이가 열리면 `visible = false`.

| 부품 | 위치 | 내용 |
|---|---|---|
| 지갑 | 왼쪽 위, 남색 판 | 동전 + 돈, 아이스박스 + `n/cap`(가득 차면 빨강), 밥그릇 + 포만감 막대(배고프면 단계 이름), 김밥 + 개수. 숫자는 검은고딕 |
| 미니맵 | 오른쪽 위 240 px 원 | `Panel`(둥글기 120, `clip_children = ONLY`)이 원형 마스크. 북쪽을 위로 두고 테두리에 N·NE·E·SE·S·SW·W·NW를 표시. 안에 `MapView`(`mpp 1.7`, `follow`, 라벨 없음, `round_frame`) |
| 시선 방향계 | 상단 중앙(폭 460) | 활성 카메라의 수평 방위. 5° 눈금, 15° 간격 숫자 또는 방위. 현재 각도 숫자는 없다 |
| 구역 이름 / 상태 | 미니맵 아래 | 구역 이름(검은고딕) / 승선 중이면 `체력 N분` 또는 `연료 N분`, 달리는 중이면 앞에 `N.N노트` |
| 프롬프트 | 아래 가운데 | `hint_text`가 바뀔 때만 `Style.prompt_into(…, 24)`. 문구는 키 + 한 단어(`[E] 타기`, `[E] 수산시장`) |
| 토스트 | 위 가운데, 남색 판 | `message_text` (낚시 메시지 우선, 없으면 `player.notice`). 짧은 감탄 위주(`헛챔질!`, `툭! 줄이 끊어졌다`) |
| 입질 "!" | 화면 중앙 위 | 140 px 호박색 검은고딕, `BITE` 동안 깜빡이며 커졌다 작아짐 |
| 구역 배너 | 위 가운데 | 구역이 바뀌면 이름(64 px) + `desc`, 4초 페이드. 게임 시작 첫 구역은 건너뜀 |
| 잡은 물고기 카드 | 오른쪽 가운데 | 아래 참고 |
| 어창 패널 | 오른쪽 가운데 | 아래 참고 |
| `Overlay` (직접 그리기) | 전체 | 조준점, 던지기 게이지, 싸움 패널, 조타/노 패널 |

### 잡은 물고기 카드

`fishing.state == LANDED`가 되는 순간 `_fill_card(fishing.catch_info)` 한 번, 상태가 끝나면 숨김.

- 배지: `첫 포획!` / `신기록!` / (평범하면 없음); 새 변종이면 `<변종> 첫 포획!`; 도감 보상이 있으면 `  +N원`.
- 썸네일(`thumbs.texture(id)`, 변종이면 `modulate`로 금색/무지개 기운), 제목 `"<변종> 이름  Ncm"`(검은고딕 40, 황금이면 금색), 별 5개 중 `Data.stars(fish)`개, 동전 + `N원`, 한 줄 설명. 키 안내는 화면 아래 프롬프트가 한다.

### 어창 패널

수조를 들여다볼 때(`peek_open`). 내용 키(`개수|총액`)가 바뀔 때만 다시 만든다. 미니맵 아래(화면 가운데 −100 ~ +380)에 놓여 미니맵을 가리지 않는다. 제목 `n / cap`, 행마다 썸네일 + `<변종> 이름` + cm + `game.sale_price()`원, 아래에 총액 `N원`. 비면 "텅 비었다".

### `Overlay` 그리기

| 그림 | 조건 | 내용 |
|---|---|---|
| 조준점 | 항상 | 점 + 링 |
| 던지기 게이지 | `CHARGING` | 반지름 34 링이 `charge`만큼 차오름(초록=물/빨강=땅) + 아래 `Nm`(검은고딕) |
| 싸움 (QTE) | `FIGHT` | 패널·문장 없음. 조준점 둘레 장력 호 + 안쪽 물고기 힘 호 + 거리, 버틸 쪽에 A/D 버튼 하나(연타 고리, ×콤보), 아래 작은 S 버튼; 장력 > 0.88이면 빨간 S "떼!", 지치면 큰 S "꾸욱" + 거리 고리. `_button()`이 동그란 콘솔식 버튼을 그린다 ([fishing.md](fishing.md)) |
| 조타 패널 | `player.at_helm`, 엔진 배 | 엔진 램프(빨강/호박/초록) + 상태(`엔진 꺼짐`/`부르릉`/기어 이름), 기어 텔레그래프 5칸, 노트·방위, 키 위치 막대, 키캡 줄(`_keys`: R 시동 · W/S 기어 · A/D 키 · E 놓기), 연료 막대 + `N분`. 엔진이 꺼져 있고 멈춰 있으면 패널 위에 R 버튼이 둥둥 뜨며 "시동" |
| 노 패널 | `player.at_helm`, 노 배 | 노트(검은고딕), 체력 막대(30%/10% 경계 색), 키캡 줄 W/S 젓기 · A/D 방향 · E 놓기 |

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

- 제목판 "해도", 왼쪽에 해도(900×660), 오른쪽에 구역 정보(370 px), 아래에 키 안내(휠 확대 · W/A/S/D 이동 · M 닫기)와 ‘전체 보기’ 버튼.
- 해도를 열면 플레이어 주변을 1.5 m/px로 표시한다. 우측 상단의 작은 전체 해도에는 탐험 기록, 내 위치(붉은 점), 본 지도가 표시하는 범위(밝은 사각형)가 표시된다. 전체 해도를 클릭하면 해당 위치로 이동한다.
- 좌클릭 드래그 또는 게임 이동 키(WASD)로 이동하고 휠로 마우스 위치를 기준으로 확대·축소한다. ‘전체 보기’를 누르면 경계 전체가 보인다. 최대 확대는 0.3 m/px, 최대 축소는 전체 보기다.
- 옆 패널: 마우스 아래 구역(없으면 현재 구역). 구역이나 탐험 버전이 바뀔 때 다시 만든다 — "현재 위치" 태그, 아이콘, 이름·설명(중심을 봤으면, 아니면 "미지의 바다"/"???"), `zone_block()` 경고(예: `선체 보강 2단계 필요`), 물고기 칩 `got / total`과 목록(가중치 ≥ 5인 어종, 못 잡은 건 검은 실루엣 + "???").
- 닫기: M(Main 토글) 또는 Esc(`_input`).

## 4. 도감 (`dex.gd`, Tab)

- 모달 1220 px: 제목판 "도감" + `잡은 종 / 전체    변종 N / 156` + 진행 막대, 4열 카드 그리드(스크롤), 아래 키 안내(휠 넘기기 · Tab 닫기).
- `open()`이 `thumbs.refresh()` 후 `_rebuild()` — 열 때마다 다시 만든다.
- 카드(슬롯): 번호 `NN`, 별(못 잡았으면 흐림), 썸네일(못 잡았으면 검은 실루엣), 이름 또는 `???`, 잡았으면 변종 칩(거대=SEA, 황금=GOLD, 무지개=CORAL; 잡은 변종만 색), 잡았으면 칩 `[줄] 최대 Ncm` · `[아이스박스] ×N`과 설명, 맨 아래 사는 구역 이름(쉼표, 못 잡았으면 흐리게).
- "변종 N / 156" 표시는 `game.variants_caught()`(종마다 잡은 거대·황금·무지개 수의 합)와 (잡동사니 제외 종 수 × 변종 3)이다.
- 닫기: Tab(Main 토글) 또는 Esc.

## 5. 수산시장·낚시점 (`menu.gd`, E)

`CanvasLayer` layer 10, 모달 780 px. 열려 있는 동안 **무언가 바뀔 때마다 `_rebuild()`로 내용 전체를 다시 만든다**. 닫기: E 또는 Esc(`_input`에서 처리하므로 Main이 같은 E로 다시 열지 않는다). 아래에 `Esc 닫기`. 제목판 오른쪽에 `money_tag`.

### 수산시장 (`open("market")`)

- 제목판 "수산시장"(SEA).
- 특가 띠: `오늘의 특가  <bonus_fish>  ×1.5`.
- 어창 목록(최대 5줄 높이 스크롤, 줄마다 슬롯): 썸네일, 이름, cm, 특가면 `×1.5` 칩, `game.sale_price()`원.
- 금색 `전부 팔기   +N원` 버튼 → `game.sell_all()` → 큰 금색 `+N원`. 비었으면 "어창이 비었다".
- 매점 줄: 김밥(키캡 H)·컵라면 `n/max` + 가격 버튼(민트).

### 낚시점 (`open("shop")`)

- 탭 두 개: `장비`(`gear`) / `배`(`boats`). 선택된 탭은 남색 버튼. `_tab`은 닫아도 유지된다.
- **장비**: 2열 그리드, `Game.ORDER` 순서로 업그레이드 카드 — 아이콘(`SHOP_ICONS`), 이름, 단계 칸(금색 네모), 효과 태그(`SHORT`: `감기 속도 ▲`, `어창 +6칸`, `새 바다 개방` …), 가격 버튼(`MAX` / 돈 부족이면 비활성) → `game.buy(key)`.
- **배**: `BOAT_ORDER` 순서로 배 카드 — 그림, 이름 + 장비 태그(`BOAT_TAG`: 도마, 버너 · 집어등, 선실 · 주방 · 침실), 칩 `[아이스박스] N칸` · `[엔진] N분`(나룻배는 `체력 N분`) · `[나침반] N노트`, 새로 갈 수 있는 구역 칩, 버튼(`내 배` / `-` / 금색 가격) → `game.buy_boat(id)` → `Game.changed` → Main이 배를 교체([boats.md](boats.md#2-set_hullid)).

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

`mentor_dialogue.gd`는 바다가 보이는 화면 하단 남색 판(`Style.glass`)에 화자 이름판(`Style.ribbon`, 금색)과 대사 한 줄, 오른쪽 아래 키캡 `E 다음`/`E 끝`을 표시한다. F로 말을 걸고 E로 넘긴다. 작별 인사를 확인하면 크루의 발견 수첩에 손질법을 기록하고 중앙에 기술 해금 창을 연다. 도중에 Esc로 나가면 다음에 처음부터 들을 수 있다. 배운 뒤 다시 말을 걸면 안부를 나눈다.

### 낚시 가방 (B)과 미끼 탭

`menu.gd`의 `kit`/`notes`: 제목판 "낚시 가방", 탭(`TabBar`, 검은고딕, 선택 = 남색 버튼 모양) 미끼 상자 / 발견 수첩. 미끼 줄마다 슬롯(장착 중이면 초록 테두리, 새로 배운 상급 미끼는 금색 테두리 + 빨간 `NEW`): 미끼 아이콘, 이름, 재고 칩(`∞` / `×N`), `장착` 버튼, 아래에 재료(쓸 물고기 이름·값, 없으면 필요 조건)와 금색 `제작 +3`(뇌광은 +1), 낚시점의 `미끼` 탭에서는 민트 가격 버튼도. 수첩 카드는 슬롯 + 검은고딕 제목, 막 얻은 기록은 금색 테두리와 `NEW`, 가장 최근 것은 `최근`.

상급 미끼의 ‘새로 배움’(NEW) 표시는 각 플레이어가 미끼 상자를 처음 열 때 표시한다. 상점과 수첩을 먼저 열어도 표시가 남는다. 확인 여부는 개인 저장 데이터의 `seen_high_bait`에 기록한다.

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
