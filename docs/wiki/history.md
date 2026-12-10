# 작업 이력

> 최신이 위. 한 줄 = 한 번의 작업 단위. 새 작업을 마치면 맨 위에 추가한다.
> 형식: `날짜 · 무엇을 · 핵심 파일 · 확인 방법`

## 2026-12-10

- **GodotSteam 설치·PR #1 병합** — PR #1(해도 탐색·방위계·숨은 데스크톱 테스트)을 main에 병합(해도 여는 방식은 PR 쪽), GodotSteam 4.24를 Codeberg에서 받아 `addons/godotsteam`(win64·linux64·osx), 스팀은 실제 플레이에서만 켬, 방장 로비 열기 확인 · `addons/godotsteam`, `net/steam_link.gd`, `.gitattributes` · 스팀 로비 시험 + 로컬 연결 테스트 + 숨은 데스크톱 자가 테스트
- **멀티플레이·세이브** — 설계서 `design/multiplayer.md`, 방장 권위 세션(`net/net.gd`: 크루 상태 스냅숏, `act` 요청, 배 꼭두각시·조종권, 몸·낚시 동기화, 배고픔 보고), 다른 선원 아바타, 방장 PC 세이브 슬롯 3개, 메인 메뉴·Esc 일시정지, 스팀 로비 코드(GodotSteam 미설치) · `net/*`, `ui/title.gd`, `main.gd`, `boat.gd`, `game.gd` · 창 두 개 ENet 테스트(`--nettest`) + 자가 테스트
- **테스트 창 분리** — 자가 테스트와 스크린샷을 별도 Windows 데스크톱에서 실행하고, 작업을 마치면 플레이용 게임을 한 번 연다. · `tools/test_hidden.py`, `AGENTS.md`, `docs/wiki/testing.md`
- **플레이 화면 방위 표시** — 원형 미니맵에 영어 8방위를 넣고 상단에 카메라 시선 기준 360° 방향계를 추가했다. · `src/ui/map_view.gd`, `src/ui/hud.gd` · 구문 검사, 부두·갑판 1280×720 스크린샷
- **해도 둘러보기** — M을 누르면 내 위치 주변부터 열리고, 드래그·WASD로 이동한다. 우측 작은 해도에 미탐험 영역과 내 위치, 현재 화면 범위를 표시하고 클릭으로 지역을 선택한다. · `src/ui/chart.gd`, `src/main.gd` · 해도 입력 자가 테스트와 1280×720 스크린샷
- **해도 전체 보기** — 해도를 열면 탐험 격자 전체가 들어오도록 맞추고, 경계 밖을 어둡게 표시했다. 확대·이동 후 ‘전체 해도 보기’로 돌아갈 수 있다. · `src/ui/chart.gd`, `src/ui/map_view.gd`, `src/main.gd` · 해도 자가 테스트와 스크린샷 확인
- **배고픔·요리·원양 어선** — 포만감(0–100, 활동별 소모, 단계별 불이익, 화면 가장자리 어두워짐), 김밥(H)·컵라면 매점, 도마(회)·버너(구이·라면)·주방(매운탕)·침대(낮잠) 설비와 요리 화면, 버프 4종, 4단계 원양 어선(Tripo 선체 + 코드로 지은 조타실·주방·침실, 밤 작업등, 선체 보강 2 내장), 조선소 배 그림, 첫 승선 안내, 음식 아이콘 16종 · `game.gd`, `data.gd`, `ui/cook.gd`, `world/stations.gd`, `boat/deckhouse.gd`, `boat.gd`, `ui/thumbs.gd` · 자가 테스트(김밥·구이·매운탕·낮잠·선실 바닥) + `docs/screenshots/09-food-deepsea`
- **그래픽 다듬기** — 항구 표면 셰이더(보도블록·나무 판자·아스팔트·돌, 물에 젖은 벽 아랫부분과 물이끼), 연석·보행로·타이어 방충재, 어선 집어등을 빛나는 전구로(하늘이 어두울수록 밝아지고 갑판 조명), SSAO·대비·채도 보정, 해도가 가 본 바다에 맞춰 열림, 배 없을 때 해도에 뜨던 잘못된 항구 경고 수정 · `world/ground.gdshader`, `boat/boat_lamps.gdshader`, `harbor.gd`, `boat.gd`, `main.gd`, `ui/chart.gd`, `game.gd` · 자가 테스트 + `docs/screenshots/08-polish`
- **문서 정리** — 문서를 `docs/` 아래로 재배치(`design/`에 기획서·컨셉·레퍼런스, 스크린샷 단계별 `screenshots/01–07`), 전체 문서 지도 `docs/README.md`, 3D 모델 카탈로그 `docs/assets/catalog.md`(자동 생성 `tools/make_catalog.py`), 파이썬 도구를 `tools/`로 통합 · `docs/*`, `tools/*` · 링크 검사
- **git 저장소** — `git init`, `.gitignore`(.godot 등), `.gitattributes`(바이너리 LFS), GitHub `kimdoogi/fishing-game`에 첫 푸시 · `.gitattributes`, `docs/wiki/conventions.md` · `git ls-remote`
- **에셋 도착·문서 대조** — 물고기 39종·통통배 모델 적용(통통배 치수로 조타실·조타 위치 조정), 위키 시스템 문서 7편, 기획서↔코드 대조 후 불일치 정리(물고기 힘 반올림 오류 복구, 별 등급·견인·업그레이드·연료 표기), 결함 수정(어창이 가득 차면 물고기를 버리던 것, 도감 변종 개수, 배 없을 때 해도의 배 아이콘, 최종 도감 보상 종 수 하드코딩, 자가 테스트의 고정 문자열) · `data.gd`, `game.gd`, `boat.gd`, `fishing.gd`, `ui/*`, `docs/*` · 자가 테스트 + 스크린샷
- **진행 단계·수조·손 애니·어종 확장** — 배 없이 부두에서 시작해 나룻배(800)·통통배(5,000)·연안 어선(20,000)으로 갈아타는 사다리, 연료(기어별 소모)·노 젓기 체력·구조 요청(T)·귀항 주유, 구역 진입 제한(배 등급+선체 보강), 어창 수조(배 갑판 유리 수조·부두 아이스박스, 물고기가 헤엄침, E로 들여다보기), 1인칭 손 레이어 애니메이션과 왼손 릴 감기(손 모델을 Blender로 분리), 어종 53종·변종 3종·도감 달성 보상, 상점 "배 사기" 탭, 기획서 v1.0, 이 위키. · `boat.gd`, `game.gd`, `data.gd`, `world/hold_tank.gd`, `fishing.gd`, `tools/split_hands.py`, `docs/design/game-design.md` · 자가 테스트(나룻배 구매→노 젓기→견인→수조→어선 연료) + 스크린샷
- **UI 전면 재디자인** — 디자인 시스템(`ui/style.gd`: Noto Sans KR, 종이/유리 패널, 키캡), codex로 아이콘 32종·나침반·양피지 생성 후 잘라내기, 손그림 해도(수채화 구역·랜드마크 그림·항로 점선·미탐험 양피지 안개 셰이더), 원형 미니맵, 구역 진입 배너, 잡은 물고기 카드, 시장·상점·도감 재작성, Tripo로 1인칭 손+릴 모델 · `ui/*`, `tools/slice_icons.py` · 스크린샷
- **월드 구역 구현** — 무드보드의 6구역(산호 여울·안개 군도·폭풍 해협·유빙 해역·심연 해구·지도 밖)을 월드에 배치. 구역별 하늘·안개·햇빛·물빛·파도 전환, 비·번개·별·오로라, 랜드마크(난파선·유령선·바위기둥·빙산·촉수·떠 있는 섬·하늘 고래), 배 충돌, 어종 14종으로 확장 · `world/regions.gd`, `world/atmosphere.gd`, `data.gd` · 구역별 스크린샷
- **배 조작·낚시 개편, 지도·도감 추가** — 시동(R)·기어 텔레그래프(W/S)·조타 패널, 낚시 착지 고리·입질 예고·좌우 버티기 싸움, 미니맵·해도(M)·도감(Tab) · `boat.gd`, `fishing.gd`, `ui/*` · 자가 테스트
- **수산시장·낚시점** — 어창, 판매, 오늘의 시세, 장비 업그레이드 6종 · `game.gd`, `ui/menu.gd`
- **항구 도시·육지 시작·마우스 수정** — 부두에서 시작, 잔교 승하선, 항구 건물 8종 배치, HUD가 마우스 입력을 막지 않게 · `harbor.gd`, `player.gd`
- **프로토타입 착수** — Godot 4.7 프로젝트, 로우폴리 거스트너 바다 셰이더(CPU 높이 계산과 일치), 키네마틱 배 부력, "고스트 갑판" 1인칭 이동, 낚시 기본, 에셋 16종(Tripo) · `ocean/*`, `boat.gd`, `player.gd`
- **컨셉 아트** — codex CLI로 캐릭터·배·키 비주얼·구역 무드보드 · `docs/art/`
- **컨셉 디자인 v0.1→v0.2** — 1인칭, 낚싯대 전용, 배 무장, 배 나온 아저씨 캐릭터, 경쟁작 조사 · `docs/design/concept.md`, `docs/design/references.md`
