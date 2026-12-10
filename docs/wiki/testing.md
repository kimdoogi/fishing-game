# 테스트와 검증 — 실행, 파싱 검사, 디버그 플래그, 셀프테스트, 스크린샷

> 한 줄 요약: 자동 테스트 프레임워크는 없고, `--check-only`로 스크립트를 파싱하고, `--selftest`로 합성 입력을 넣어 `SELFTEST` 줄을 읽고, `--shot`으로 원하는 장면을 PNG로 찍어 눈으로 확인한다.

**관련 파일**
- [src/main.gd](../../src/main.gd) — 맨 위 주석의 플래그 목록, `_parse_args()`, `_selftest()`, `_tap()`/`_mouse()`/`_wait()`
- [src/fishing/fishing.gd](../../src/fishing/fishing.gd) — `debug_scene()`, `debug_land()`
- [src/boat/boat.gd](../../src/boat/boat.gd) — `show_colliders()`
- [tools/inspect_model.gd](../../tools/inspect_model.gd) — 모델 치수 측정 (SceneTree 스크립트)
- [project.godot](../../project.godot) — 창 1600×900
- `docs/screenshots/` — 단계별로 찍어 둔 검증 스크린샷 ([목록](../screenshots/README.md))

---

자동 그래픽 검증은 프로젝트 루트에서 `tools/test_hidden.py`를 사용한다. 별도 Windows 데스크톱에서 GPU 렌더링과 합성 입력을 실행하며, 사용자의 데스크톱으로 전환하지 않는다. 테스트가 끝나면 로그와 지정한 PNG를 확인한다.

### 유령선에 묶고 돼지호로 돌아오기

```powershell
& $GD --path . --resolution 1280x720 -- --ghost-boarding
```

별도 솔로 시연에서 돼지호를 구매해 은갈치호 옆에 둔다. F로 계류·승선한 뒤 선미 선실로 걸어가 상자와 일지를 조사하고, 돼지호로 돌아온 상태에서 조작을 넘긴다. F로 다시 탑승하거나 G로 줄을 풀 수 있다.

### 은갈치호에서 전설 청새치까지 시연

```powershell
& $GD --path . --resolution 1280x720 --script res://tools/ghost_marlin_demo.gd -- --legend-demo
```

별도 솔로 세션에서 원양 어선으로 은갈치호 일지를 읽고 두 번 낚시한다. 시연에서는 첫 입질에 유령멸치가 걸리는 난수 시드를 쓰고, 뇌광 미끼를 제작·장착하면 폭풍 해협으로 바로 이동한다. 챔질, 힘겨루기, 어창 보관과 도감 등록은 게임 입력으로 진행한다. 마지막에는 도감을 펼쳐 놓으며 Tab으로 닫고 직접 조작할 수 있다. 시연용 세션은 저장 슬롯을 사용하지 않는다.

## Godot 실행 파일

Godot 4.7.2 (winget 설치). 두 가지가 있다.

| 파일 | 용도 |
|---|---|
| `Godot_v4.7.2-stable_win64.exe` | 창 모드로 그냥 플레이 |
| `Godot_v4.7.2-stable_win64_console.exe` | **표준 출력이 터미널에 나온다** — 셀프테스트·파싱 검사·임포트 등 출력을 읽을 때는 이쪽 |

폴더: `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\`

PowerShell (프로젝트 루트에서 실행):

```powershell
$py = "$env:LOCALAPPDATA\Programs\Python\Python312\python.exe"
$godot = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
```

Git Bash:

```bash
GODOT="$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe"
```

게임 자체 플래그는 **`--` 뒤에** 붙인다(`OS.get_cmdline_user_args()`로 읽음). 앞쪽은 Godot 엔진 플래그.

## 기본 명령

| 목적 | 명령 (PowerShell) |
|---|---|
| 플레이 | `& $godot --path C:\fishing` |
| 에셋 (재)임포트 | `& $godot --headless --path C:\fishing --import` |
| 스크립트 하나 파싱 검사 | `& $godot --headless --path C:\fishing --check-only --script res://src/boat/boat.gd` |
| 셀프테스트 | `& $py tools/test_hidden.py -- --selftest` |
| 스크린샷 | `& $py tools/test_hidden.py -- --shot=C:\tmp\a.png [다른 플래그…]` |
| 모델 치수 | `& $godot --headless --path C:\fishing --script res://tools/inspect_model.gd -- <asset> <longest_m> <turn_deg>` |

### 임포트 (`--import`)

`assets/` 아래에 GLB·PNG·폰트를 새로 넣으면 Godot가 임포트해 `.import` 파일과 `.godot/imported/`를 만들어야 쓸 수 있다. 코드는 `ResourceLoader.exists()`로 모델·아이콘 유무를 판단하므로(`Assets.exists`, `Data.model_id`, `Style.icon`) **임포트 안 된 GLB는 "없는 것"으로 취급되어 조용히 대체물(proxy·블록아웃)로 그려진다**. 새 에셋을 넣었는데 화면에 안 나오면 먼저 임포트를 돌린다. `.godot/`는 `.gitignore`에 있다.

### 파싱 검사 (`--check-only --script`)

바꾼 `.gd` 파일마다 돌린다. 오류가 있으면 파일·줄과 함께 출력된다. 예:

```powershell
foreach ($f in "main.gd","data.gd","game.gd","assets.gd","harbor.gd","boat/boat.gd","player/player.gd",
                "fishing/fishing.gd","ocean/ocean.gd","world/regions.gd","world/atmosphere.gd",
                "world/hold_tank.gd","ui/style.gd","ui/hud.gd","ui/map_view.gd","ui/chart.gd",
                "ui/menu.gd","ui/dex.gd","ui/thumbs.gd") {
    & $godot --headless --path C:\fishing --check-only --script "res://src/$f"
}
```

파싱은 통과해도 런타임 오류는 잡지 못하므로, 그다음 셀프테스트나 스크린샷 한 장으로 실제로 돌려 본다.

## 디버그 플래그 전체

`main.gd::_parse_args()`가 **적힌 순서대로** 처리한다. 순서가 결과를 바꾸는 경우가 있다(아래 "순서 규칙").

| 플래그 | 하는 일 (코드 그대로) |
|---|---|
| `--shot=PATH` | `--frames` 프레임째에 화면을 PNG로 저장하고 종료. 플레이어 입력 끔(`input_enabled = false`), 마우스 캡처 안 함 |
| `--frames=N` | 스크린샷까지 기다릴 프레임 (기본 150) |
| `--money=N` | `game.money = N` |
| `--caught=N` | `FISH[0..N−1]`을 도감에 두 번씩 기록(크기 범위 60%·30% 지점). 처음 잡은 것으로 치므로 **도감 보상금이 지급된다**(10종이면 +1,000원) |
| `--open=market\|shop` | 어창에 물고기 5마리(`FISH[i % 4]`) 넣고 그 메뉴를 연다 |
| `--open=boats` | 낚시점을 "배" 탭으로 연다 (물고기 안 넣음) |
| `--open=baits` | 낚시점을 "미끼" 탭으로 연다 |
| `--stand=X,Z` | 부두의 월드 좌표 (X, Z)에 세운다 (간판·건물 확인용, `--look`과 함께) |
| `--open=kit\|notes\|mentor` | 낚시 가방(미끼 상자 / 발견 수첩) / 고수 대화창을 연다 |
| `--open=map` / `--open=dex` | 전체 해도 / 도감을 연다 |
| `--selftest` | 셀프테스트 코루틴 시작 (아래 "셀프테스트"). 다른 플래그와 섞지 않는다 |
| `--boat=ID` | `give_boat(ID)`: `rowboat`·`motorboat`·`trawler`. 연료·체력 가득, `set_hull` (잔교에 정박, 엔진 꺼짐) |
| `--upgrade=KEY,LV` | `game.levels[KEY] = LV` (돈 안 씀) 후 `changed` — 예: `hull,3`, `engine,2` |
| `--hold=N` | 시드 3으로 무작위 어종 N마리(장화 제외)를 어창에. 변종은 normal·normal·normal·giant·gold·rainbow 순환, 가격은 기준가. 어창이 차면 나머지는 버려진다 |
| `--peek` | 수조 들여다보기 상태로 (승선 중이고 배가 있으면 배 수조, 아니면 잔교 아이스박스) |
| `--aboard` | 배의 `spawn` 지점에 태움, `look_yaw = 0` |
| `--helm` | 조타석에 앉힘, `at_helm = true`, `look_yaw = 0`, `look_pitch = −0.12` |
| `--gear=N` | 정박 해제, 엔진 ON, 기어 N(−1..3), 속도를 바로 `GEAR_SPEED·max_speed`로 (엔진 업그레이드 배율은 미적용) |
| `--rudder=X` | `boat.rudder = X` (−1..1). 조타석에 사람이 없으면 그대로 유지된다 |
| `--waves=X` | `atmosphere.wave_override = X` — 모든 구역의 파도 배율을 X로 고정 |
| `--at=ZONE[,DX,DZ]` | 배를 그 구역 중심(+오프셋)으로 순간이동, 정박 해제, 플레이어를 `spawn` 지점에 태움, `look_yaw = 0`. 중심이 없는 구역(harbor·coast·deep)은 (0, −300) |
| `--look=YAW,PITCH` | 시선(도). 승선 중이면 배 머리 기준 |
| `--host` / `--join[=주소]` / `--name=이름` / `--slot=N` | 로컬 ENet 방장 / 손님, 이름, 세이브 슬롯(방장). 자세히 [systems/multiplayer.md](systems/multiplayer.md) |
| `--nettest=host\|guest` | 창 두 개 네트워크 테스트 (`NETTEST` 줄) |
| `--title[=문구]` / `--pause` | 메인 메뉴 / 일시정지 메뉴를 연 채로 (스크린샷용) |
| `--spot=X,Y,Z` | `--boat` 뒤. 배 로컬 좌표(갑판·선실 안)에 세움, `look_yaw = 0` |
| `--full=N` | 포만감 N (0–100) |
| `--snacks=N` | 김밥·컵라면 각 N개 |
| `--cook=STATION` | 요리 화면을 연다: `board`·`burner`·`galley` (`--hold`로 물고기를 먼저 넣을 것) |
| `--colliders` | 현재 선체의 갑판 충돌체를 반투명 분홍 박스로 그림 (배 노드에 직접 붙어 `set_hull`로 지워지지 않음) |
| `--scene=charge\|bite\|fight` | 낚싯대를 그 순간으로 ([fishing.md §10](systems/fishing.md#10-디버그-진입점)) |
| `--fightview=run\|tired\|snap` | `--scene=fight`와 함께: 싸움 HUD를 달리기(콤보 3)·지침·끊어지기 직전으로 고정 (스크린샷용) |
| `--fish=INDEX,CM[,VARIANT]` | `FISH[INDEX]`(0부터)를 CM 크기로 막 낚은 상태 — 카드와 손에 든 물고기. VARIANT = `giant`/`gold`/`rainbow` |
| `--ext=X,Y,Z` | 외부 카메라: 배 위치 + (X, Y, Z)(월드 축)에서 배 위 1.5 m를 바라봄, fov 60. 하늘·바다·구역 표시도 이 카메라 기준이 된다 |

### 순서 규칙

| 규칙 | 이유 |
|---|---|
| `--boat`를 맨 앞에 | `set_hull()`이 엔진·기어·속도·위치·정박을 초기화하고 갑판 지점을 바꾼다 |
| `--aboard`/`--helm`/`--at`/`--peek`/`--scene`/`--colliders`/`--gear`는 `--boat` 뒤 | 배가 없으면 고스트 갑판에 충돌체가 없어 **플레이어가 끝없이 떨어진다** / 그릴 충돌체가 없다 |
| `--look`은 `--aboard`/`--helm`/`--at` 뒤 | 그 셋이 `look_yaw`를 0으로 덮어쓴다 |
| `--hold`는 `--boat`(와 `--upgrade=hold,…`) 뒤 | 배 없으면 어창이 5칸 |
| `--scene=bite\|fight`는 위치 플래그 뒤 | 찌를 그 순간 플레이어 앞에 놓는다 |
| 먼 구역 `--at`에는 `--boat=trawler --upgrade=hull,3` | 구역 게이트가 매 프레임 뱃머리를 검사해 자격이 없으면 배를 밀어낸다 |

## 셀프테스트 (`--selftest`)

마지막 단계에서 `tools/legend_test.gd`가 단서 건너뛰기, 미끼 구입·제작·소모, 저장 복원, 전설 포획을 확인한다. `SELFTEST legend_…`가 모두 true여야 한다. 로컬 2인 검사는 `NETTEST shared_legend=true`로 마지막 특별 미끼 한 개의 소모를 확인한다. `--open=kit|notes`로 가방·수첩 화면을 캡처할 수 있다.

```powershell
& $py tools/test_hidden.py -- --selftest | Select-String SELFTEST
```

- 창 모드로 돌린다(콘솔 exe면 출력이 보인다). 시작하자마자 **마우스를 캡처**하고, 끝나면 `get_tree().quit()`로 스스로 닫힌다. 마우스 캡처와 화면 중앙 좌표를 쓰므로 `--headless`에서는 결과를 믿지 말 것.
- 입력은 `Input.parse_input_event()`로 넣는다(`_tap(action)` = 누르고 물리 프레임 2개 뒤 뗌, `_mouse(button, pressed)` = 화면 중앙 클릭, 마우스 이동 이벤트). 실제 키보드·마우스와 **같은 라우팅**(`_input` → `_unhandled_input`, 폴링)을 탄다.
- 몇몇 단계는 위치를 `player._place()`로 직접 옮기고, 입질은 `fishing._nibbles = 0; _timer = 0`으로 앞당긴다.

| # | 출력 | 증명하는 것 | 결정적 기대값 |
|---|---|---|---|
| 1 | `no_boat can_board= hold_cap=` | 배 없이 시작, 탈 배 없음, 잔교 아이스박스 칸 | `false`, `5` |
| 2 | `buy_rowboat= money=` | `game.buy_boat()` (돈 1000으로 설정 후) | `true`, `200` |
| 3 | `boat_now= can_board= cap= island_block=` | `changed` → Main이 `set_hull`; 어창 칸; 구역 게이트 문구 | `rowboat`, `true`(잔교 위), `8`, `'통통배 이상 필요'` |
| 4 | `at_oars= hint=` | E로 타고, 노 자리 근처에서 E로 노 잡기; 조타 중 힌트 비움 | `true`, 빈 문자열 |
| 5 | `rowing knots= stamina= moored=` | W를 3초 누르면 노 젓기로 출발, 체력 감소, 정박 해제 | 속도 > 0, 체력 < 4.0, `false` |
| 6 | `towed moored= aboard= at_helm=` | T 견인 → 잔교로, 조타 해제 | `true`, `true`, `false` |
| 7 | `tank_hint=` | 물고기 3마리 넣고 수조 옆에 서면 힌트 | `[E] 어창` |
| 8 | `peeking= fish_in_tank=` | E로 들여다보기, 수조에 모델 3개 | `true`, `3` |
| 9 | `peek_closed=` | E로 그만 보기 (Main `_input`) | `true` |
| 10 | `mouse_look turned_rad=` | 연안 어선으로 바꾼 뒤 마우스 이동 30 px × 12 → `_input` 시선 | `-0.792` (= −12·30·0.0022) |
| 11 | `rod_out= hint=` | 잔교 끝에서 Q | `true`, `[좌클릭] 던지기    [Q] 넣기` |
| 12 | `charging= cast_ok= preview_m=` | 좌클릭 0.7초 유지 → 충전, 물 위 착지 예측 | `true`, `true`, 거리(m) |
| 13 | `float_in_water=` | 놓고 2초 → 찌가 물에 (WAITING) | `true` |
| 14 | `bite=` | 건드림·타이머를 0으로 → 입질 | `true` |
| 15 | `hooked= heft=` | 좌클릭 → FIGHT | `true`, 무게감 문자열 |
| 16 | `fight_result= secs= feet_locked_during_fight=true` | HUD 지시대로 자동 싸움(달리는 반대 키를 초당 약 7번 연타, 장력 < 0.72면 S 꾸욱, 지치면 계속 S), 최대 60초. 앞줄에 `fight_mash best_combo=` | 보통 `landed`; 실패하면 낚시 메시지. `feet_locked…`는 싸움 내내 `player.locked`였는지 실제로 검사한다(`true`여야 함) |
| 17 | `stored= dex_entries= species=` | (착지했을 때만) E로 어창에 넣기, 도감 등록 | `1`, `1`, 종 이름 |
| 18 | `chart_open= mouse_free=` | M으로 해도 열기, 마우스 풀림 | `true`, `true` |
| 19 | `dex_open= chart_closed=` | M으로 닫고 Tab으로 도감 | `true`, `true` |
| 20 | `overlays_closed= player_free=` | Tab으로 닫기 → 입력 복구 | `true`, `true` |
| 21 | `at_helm= moored=` | Q로 낚싯대 넣고, 타서, 조타석에서 E | `true`, `true` |
| 22 | `gear_without_engine= speed=` | 시동 없이 W: 기어는 바뀌지만 안 움직임 | `1`, `0` |
| 23 | `engine_running=` | 기어 0으로 되돌리고 R, 1.4초 대기 (시동 1.1초) | `true` |
| 24 | `  t= pos= kn= gear= helm= rudder=` ×8 | W 세 번 → 전속, 0.5초마다 위치·속도 | 속도가 늘어남, `gear=3` |
| 25 | `fuel_after_run=` | 연료 소모 | 12보다 약간 작은 값 `/ 12` |
| 26 | `gear= knots= moored= heading=` | 전속 운항 상태 | `전속`, `false` |
| 27 | `all_stop gear= knots=` | Space → 기어 정지, 3초 감속 | `정지`, 줄어든 속도 |
| 28 | `engine_off=` | R로 시동 끄기 | `true` |
| 29 | `ate_kimbap fullness= kimbap_left=` | 포만감 20에서 H로 김밥 | `50`, `0` |
| 30 | `station_hint=` | 어선 버너 앞에 섬 | `[E] 버너` |
| 31 | `cook_open=` | E | `true` |
| 32 | `grilled hold a->b fullness x->y buffs=` | 생선구이 조리 | 어창 1 감소, 포만감 증가, `hearty` |
| 33 | `cook_closed=` | 결과 카드 뒤 자동으로 닫힘 | `true` |
| 34 | `deepsea trench_block= beyond_block= stations=` | 원양 어선으로 교체 | 해구 `''`, 지도 밖은 `'선체 보강 3단계 필요'`, 설비 4종 |
| 35 | `cabin_floor_y= on_floor=` | 주방 바닥에 떨어뜨림 | `1.7`, `true` |
| 36 | `galley_hint=` | 스토브 앞 | `[E] 주방` |
| 37 | `stew hold a->b fullness= buffs=` | 매운탕 (물고기 2마리) | 어창 2 감소, `100`, `hearty`·`warm` |
| 38 | `bunk_hint=` / `napped rested=` | 침대 앞에서 E | 안내 문구, `true` |

새 기능을 넣으면 `_selftest()`에 같은 방식(입력 주입 → 대기 → `print("SELFTEST …")`)으로 한 단계 추가하는 것이 관례다.

## 스크린샷 워크플로

화면 변화는 스크린샷으로 확인한다. `--shot`은 `--frames`(기본 150) 프레임째의 뷰포트(1600×900)를 PNG로 저장하고 종료한다. 저장 폴더는 미리 있어야 한다. 렌더링이 필요하므로 `--headless` 없이 돌린다. 찍은 PNG는 이미지를 읽을 수 있는 도구로 열어 직접 본다.

```powershell
& $py tools/test_hidden.py -- --shot=C:\tmp\start.png                                   # 시작 화면 (부두, 배 없음)
& $py tools/test_hidden.py -- --shot=C:\tmp\helm.png --boat=trawler --helm               # 조타석 + 조타 패널
& $py tools/test_hidden.py -- --shot=C:\tmp\run.png --frames=240 --boat=trawler --gear=3 --rudder=0.3 --ext=14,7,22   # 항해, 항적
& $py tools/test_hidden.py -- --shot=C:\tmp\ice.png --frames=300 --boat=trawler --upgrade=hull,3 --at=ice --look=0,8  # 구역 분위기
& $py tools/test_hidden.py -- --shot=C:\tmp\storm.png --boat=trawler --at=storm --ext=-30,12,40                      # 폭풍 (외부)
& $py tools/test_hidden.py -- --shot=C:\tmp\fight.png --boat=trawler --aboard --scene=fight                         # 싸움 패널 + 손
& $py tools/test_hidden.py -- --shot=C:\tmp\cast.png --scene=charge --look=10,5                                      # 던지기 게이지·착지 고리
& $py tools/test_hidden.py -- --shot=C:\tmp\card.png --fish=29,210,gold                                              # 잡은 물고기 카드 (참다랑어)
& $py tools/test_hidden.py -- --shot=C:\tmp\peek.png --boat=trawler --aboard --hold=10 --peek                        # 수조 + 어창 패널
& $py tools/test_hidden.py -- --shot=C:\tmp\map.png --caught=12 --open=map                                           # 해도
& $py tools/test_hidden.py -- --shot=C:\tmp\dex.png --caught=20 --open=dex                                           # 도감
& $py tools/test_hidden.py -- --shot=C:\tmp\shop.png --money=30000 --open=boats                                      # 배 사기 탭
& $py tools/test_hidden.py -- --shot=C:\tmp\hull.png --boat=motorboat --colliders --ext=8,5,10                       # 충돌체 맞춤 확인
```

팁:
- 분위기는 첫 프레임에 바로 목표 값으로 설정되므로 구역 장면에 긴 `--frames`가 꼭 필요하지는 않다. 배가 흔들리는 모습·항적·물결이 자리 잡게 하려면 200–300 프레임.
- `--ext`는 월드 축 오프셋이다(배를 따라 움직이지만 배와 같이 돌지 않는다). 북쪽(−Z)을 보는 배를 뒤에서 보려면 Z를 양수로.
- 같은 장면을 바꾸기 전·후로 찍어 비교한다. `docs/screenshots/`에 단계별 이전 결과가 있다.
- 해상도는 `project.godot`의 1600×900, 스트레치 `canvas_items`라 UI 배치도 이 크기 기준이다.

## 모델 측정 (`tools/inspect_model.gd`)

`extends SceneTree`라 `--script`로 직접 실행한다. `Assets.load_fitted(asset, longest, turn)`로 불러온 뒤:

- `size` — 맞춘 뒤 크기 (m)
- `z_band(2m)|y … area …` — 위를 향한 면(|n.y| > 0.9, 중심선 ±1.2 m 안)의 넓이를 Z 2 m 구간·높이 0.1 m 단위로 합친 것 (0.6 m² 넘는 것만) → 갑판 높이 후보
- `z_band … half_width …` — Z 2 m 구간별 최대 반폭 → `half_beam`, 충돌체 폭

새 배의 `HULLS` 항목을 채울 때 쓴다([systems/boats.md §6](systems/boats.md#6-새-배-추가하기)).
