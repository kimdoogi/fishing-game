# 멀티플레이·세이브 — 코드 안내

> 규칙과 이유는 [design/multiplayer.md](../../design/multiplayer.md). 이 페이지는 **코드가 실제로 어떻게 되어 있나**.

## 파일

| 파일 | 하는 일 |
|---|---|
| `src/net/net.gd` | 세션: 접속자 명단, 크루 상태 동기화, 요청(`act`), 배 상태·조종, 몸 상태, 아바타 관리 |
| `src/net/avatar.gd` | 다른 선원: 아저씨 모델(자리별 색), 이름표, 걷기 애니, 낚싯대·줄·찌, 잡은 물고기 들기 |
| `src/net/steam_link.gd` | 스팀 초기화, 친구 전용 로비, "게임 참가"·초대, `SteamMultiplayerPeer`. **GodotSteam 애드온이 있어야 켜짐** |
| `src/net/save.gd` | 방장 PC의 세이브 슬롯 3개 (`user://saves/slot_<n>.json`) |
| `src/net/nettest.gd` | 창 두 개 네트워크 테스트 (`--nettest=host|guest`) |
| `src/ui/title.gd` | 메인 메뉴(이어서·새 항해·친구 배 타기·나가기)와 Esc 일시정지 메뉴 |

## 흐름

```mermaid
flowchart LR
  T[메인 메뉴] -->|새 항해/이어서| H[begin_host]
  T -->|친구 배 타기| J[begin_join_steam / begin_join_local]
  H -->|스팀 있음| SL[steam.host → lobby_created → host_with_lobby] --> NH[net.host(peer)]
  H -->|개발| EN[net.host_local ENet :24565]
  J --> JP[net.join(peer)] --> HE[_hello] --> WE[_welcome: 크루 상태·배·내 배고픔]
```

- 혼자 해도 "방장" 하나짜리 세션이다. Godot 기본 `OfflineMultiplayerPeer`가 peer 1·서버라 같은 코드가 돈다.
- 실행 인자가 없으면 메인 메뉴부터. 세션이 끝나면(방장 퇴장, 연결 실패, 메뉴로 나가기) **씬을 다시 불러** 메인 메뉴로 간다(`Engine` 메타 `to_title`, `end_reason`).

## 누가 무엇을 바꾸나

- **크루 상태**(`Game.crew_dict()`): 바꾸는 행동은 전부 `net.act(action, args)`. 내 PC에서 바로 적용하고(메뉴가 바로 반응), 손님이면 같은 요청을 방장에게 보낸다. 방장은 처리 후 0.15초 안에 `_crew` 스냅숏을 모두에게 보내 손님 사본을 덮어쓴다. 해도 격자는 5초마다 압축(`_chart`).
- `act` 종류: `sell_all`, `buy`, `buy_boat`, `buy_snack`, `catch`, `record`, `eat`, `nap`, `tow`. 개인 효과(포만감·가방·버프)는 **요청한 사람 PC에서만** 적용(`_apply(..., mine)`).
- **배**: 방장이 계산. 손님 PC의 배는 `boat.puppet = true` — `net_target()`으로 받은 위치·방향을 따라가고 파도 출렁임만 직접 계산. 상태는 초당 20회(`_boat`), 바다 시간(`ocean.time`)도 같이 보내 파도를 맞춘다.
- **키**: `net.claim_helm()`. 방장이 한 사람에게만 준다. 손님 조타수는 키·노 값을 초당 20회(`_controls`), 시동·기어·정박은 `net.boat_cmd()`.
- **몸·낚시**: 각자 계산, 초당 15회 `_body`(배 위면 배 기준 좌표, 시선, 속도, `fishing.net_view()`). 방장은 받은 위치로 해도를 밝힌다.
- **배고픔**: 각자. 5초마다 방장에게 보고(`_personal`) — 방장이 세이브에 넣는다.

## 세이브

- `Main.save_now()` — 방장이고 슬롯이 있을 때만. 판매·구매·배 구입 직후, 정박할 때(`request_save`), 2분마다, 창 닫을 때, 메뉴로 나갈 때, 일시정지 메뉴 "지금 저장".
- 불러오면 크루 상태·플레이 시간·사람별 배고픔을 되살리고, **배는 잔교에 묶인 채** 시작한다(바다 한가운데서 시작하지 않게).
- 임시 파일에 쓰고 이름을 바꿔서, 쓰다가 꺼져도 세이브가 깨지지 않는다.

## 스팀

- **설치됨**: GodotSteam GDExtension 4.24 (`addons/godotsteam/`, MIT). 받은 곳: Codeberg `godotsteam/godotsteam` 릴리스 `v4.24-gde`, `godotsteam-4.24-gdextension-plugin-4.4.zip` (27,431,841 바이트, SHA-256 `d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7`). GitHub 저장소는 보관 처리되어 더 이상 배포하지 않는다.
- 스팀이 지원하는 **win64·linux64·osx** 바이너리만 남겼다(android·32비트·linux arm64 삭제). `.gdextension`은 손대지 않았다 — 그 플랫폼으로 내보낼 때만 필요하다. 바이너리(`*.dll *.so *.dylib`)는 Git LFS.
- 같이 든 에디터 플러그인(`plugin.cfg`, 업데이트 알림)은 **켜지 않는다**. 켜면 에디터가 인터넷에서 새 버전을 확인한다.
- `steam_link.gd`는 **일반 실행(메인 메뉴)**이나 `--steam`일 때만 `start()`로 스팀을 켠다. 자가 테스트·스크린샷·로컬 연결 테스트에서는 켜지 않는다(스팀에 "플레이 중"으로 뜨지 않게).
- `steam_appid.txt`(480)는 프로젝트 폴더(에디터 실행)와 내보낸 exe 옆에 있어야 한다. 정식 앱 ID를 받으면 이 파일과 `steam_link.gd`의 `APP_ID`를 바꾼다.
- **확인한 것** (2026-12-10, 스팀 켜진 PC, 창 없이): 초기화 성공, 친구 전용 로비 생성, `SteamMultiplayerPeer.host_with_lobby` → peer 1·서버, 친구 로비 목록 함수 호출. 코드가 쓰는 함수·시그널·상수가 4.24에 모두 있음.
- **아직 못 한 것**: 손님 쪽(다른 스팀 계정으로 `joinLobby` → `connect_to_lobby`)과 친구 목록 "게임 참가"·초대. 계정이 두 개 필요하다.

## 테스트

```bash
godot --path . -- --host --slot=2 --name=방장 --nettest=host     # 창 1
godot --path . -- --join --name=손님 --nettest=guest             # 창 2 (방장이 뜬 뒤)
```

`NETTEST` 줄: 입장(크루 상태·배 받음), 서로 아바타, 손님이 키를 잡고 운항(방장 배가 움직임), 손님 포획이 방장 어창·도감에, 손님이 회를 먹으면 방장 어창에서 빠짐, 퇴장 후 아바타 제거, 두 사람 배고픔이 세이브에. 손으로 할 때는 `--host`, `--join[=주소]`, `--name=`, `--slot=N`.
