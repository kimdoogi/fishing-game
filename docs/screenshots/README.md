# 스크린샷 — 단계별 검증 기록

> 개발 단계마다 실제 게임 화면을 찍어 둔 것. 같은 장면을 바꾸기 전·후로 비교할 때 쓴다.
> 찍는 법은 [위키 testing.md](../wiki/testing.md)의 스크린샷 절. 새 단계가 생기면 번호를 이어 폴더를 만들고 여기 표에 추가한다.
> 각 단계에서 한 일은 [위키 history.md](../wiki/history.md).

| 단계 | 폴더 | 무엇을 보여 주나 |
|---|---|---|
| 1 | [01-prototype](01-prototype/) | 첫 프로토타입: 거스트너 바다, 연안 어선, 섬, 첫 물고기 |
| 2 | [02-harbor](02-harbor/) | 갈매기항 마을, 위에서 본 항구, 부두 시작 지점 |
| 3 | [03-market-shop](03-market-shop/) | 수산시장 판매, 낚시점 업그레이드 (첫 버전) |
| 4 | [04-world-zones](04-world-zones/) | 6구역(산호·안개·폭풍·유빙·해구·지도 밖)과 그때의 해도·도감 |
| 5 | [05-ui-redesign](05-ui-redesign/) | UI 전면 재디자인: 캐스팅·입질·싸움·잡은 물고기 카드·해도·도감·시장·상점·조타 |
| 6 | [06-controls-v2](06-controls-v2/) | 조타 패널·싸움 HUD·해도·도감 다듬기 |
| 7 | [07-boat-ladder](07-boat-ladder/) | 배 사다리와 수조: 릴 감는 왼손, 배 수조·부두 아이스박스 들여다보기, 배 사기, 나룻배 노, 통통배 조타, 도감 53종 |
| 8 | [08-polish](08-polish/) | 그래픽 다듬기: 항구 보도블록·판자·안벽 돌·방충재, 빛나는 집어등과 밤 갑판 조명, 해도 첫 화면 (`compare-*.png`는 전후 비교) |
| 9 | [09-food-deepsea](09-food-deepsea/) | 배고픔·요리와 원양 어선: 선실(조타실·주방·침실), 밤 작업등, 요리 화면, 조선소 배 그림, 매점, 배고픈 HUD |
| 10 | [10-multiplayer](10-multiplayer/) | 멀티플레이: 손님 아저씨가 이름표를 달고 키를 잡은 모습(방장 화면, 왼쪽 선원 소식), 메인 메뉴, Esc 일시정지 |
| 11 | [11-rhythm-fight](11-rhythm-fight/) | 리듬게임식 싸움: A 연타 키 줄(콤보), 지쳤을 때 S 꾸욱, 줄이 끊어지기 직전 S 떼! (12단계에서 QTE 버튼 하나로 바뀜) |
| 12 | [12-game-ui](12-game-ui/) | 게임 UI 다듬기: 싸움 QTE 버튼(A 연타·S 꾸욱), 간판풍 수산시장·조선소·도감, 잡은 물고기 카드(황금 변종), 타이틀, 원양 어선 초록 강판 갑판, 낚시 가방·고수 대화창 |

## 8단계 전후 비교

![잔교 전후](08-polish/compare-pier.png)
![집어등 전후](08-polish/compare-lamps.png)
![해도 전후](08-polish/compare-chart.png)

## 7단계

| | |
|---|---|
| ![릴 감기](07-boat-ladder/v3-hands-crank.png) 릴을 감을 때 왼손이 손잡이를 돌린다 | ![배 수조](07-boat-ladder/v3-peek-boat.png) 배 갑판 수조 들여다보기 |
| ![부두 아이스박스](07-boat-ladder/v3-peek-dock.png) 배가 없을 때의 부두 아이스박스 | ![배 사기](07-boat-ladder/v3-shop-boats.png) 낚시점 "배 사기" 탭 |
| ![노](07-boat-ladder/v3-rowboat-oars.png) 나룻배 노 자리와 체력 | ![통통배](07-boat-ladder/v3-motorboat-helm.png) 통통배 조타와 연료 |
| ![도감](07-boat-ladder/v3-dex-53.png) 도감 53종 | |
