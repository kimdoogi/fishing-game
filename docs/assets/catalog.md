# 에셋 카탈로그 — 3D 모델

> 자동 생성 문서: `python -I tools/make_catalog.py`. 손으로 고치지 말고 스크립트를 다시 돌린다.
> 만드는 법은 [위키 asset-pipeline.md](../wiki/asset-pipeline.md). 모델은 `assets/models/`, 참조 이미지는 `assets/ref/<id>.png`,
> 프롬프트는 `assets/ref/prompts/<id>.txt`, Tripo 원본(meshopt 압축)은 `assets/ref/tripo_raw/<id>.glb`.
> Tripo 작업 키는 `fishing-<id>-v1`(생성), `fishing-<id>-export-v1`(내보내기).

모델 83개.

| 분류 | 개수 |
|---|---|
| [배](#배) | 3 |
| [캐릭터](#캐릭터) | 2 |
| [1인칭 손](#1인칭-손) | 2 |
| [항구](#항구) | 8 |
| [구역 랜드마크](#구역-랜드마크) | 9 |
| [위협·생물](#위협생물) | 1 |
| [소품](#소품) | 5 |
| [물고기](#물고기) | 53 |

## 배

| 참조 | id | 삼각형 | 크기 | 리깅·애니 | 원본 | 코드에서 |
|---|---|---|---|---|---|---|
| <img src="../../assets/ref/boat.png" width="72"> | `boat` | 19,516 | 1489 KB | — | 프롬프트 · Tripo 원본 | `src/boat/boat.gd`<br>`src/ui/map_view.gd`<br>`src/ui/menu.gd` |
| <img src="../../assets/ref/boat_deepsea.png" width="72"> | `boat_deepsea` | 14,602 | 1183 KB | — | 프롬프트 · Tripo 원본 | `src/boat/boat.gd` |
| <img src="../../assets/ref/boat_motorboat.png" width="72"> | `boat_motorboat` | 9,154 | 726 KB | — | 프롬프트 · Tripo 원본 | `src/boat/boat.gd` |

## 캐릭터

| 참조 | id | 삼각형 | 크기 | 리깅·애니 | 원본 | 코드에서 |
|---|---|---|---|---|---|---|
| <img src="../../assets/ref/ajeossi_pink.png" width="72"> | `ajeossi_pink` | 10,175 | 863 KB | 리깅, 애니 3 | 프롬프트 · Tripo 원본 | `src/harbor.gd` |
| <img src="../../assets/ref/ajeossi_yellow.png" width="72"> | `ajeossi_yellow` | 10,496 | 1248 KB | 리깅, 애니 3 | 프롬프트 · Tripo 원본 | `src/boat/boat.gd` |

## 1인칭 손

| 참조 | id | 삼각형 | 크기 | 리깅·애니 | 원본 | 코드에서 |
|---|---|---|---|---|---|---|
| <img src="../../assets/ref/fp_hands_rod.png" width="72"> | `fp_hands_rod` | 8,150 | 700 KB | — | 프롬프트 · Tripo 원본 | `src/fishing/fishing.gd` |
| — | `fp_hands_split` | 8,150 | 666 KB | — | — | `src/fishing/fishing.gd` |

## 항구

| 참조 | id | 삼각형 | 크기 | 리깅·애니 | 원본 | 코드에서 |
|---|---|---|---|---|---|---|
| <img src="../../assets/ref/harbor_crates.png" width="72"> | `harbor_crates` | 3,335 | 588 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd` |
| <img src="../../assets/ref/harbor_fish_market.png" width="72"> | `harbor_fish_market` | 10,353 | 993 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd` |
| <img src="../../assets/ref/harbor_house_a.png" width="72"> | `harbor_house_a` | 8,144 | 885 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd` |
| <img src="../../assets/ref/harbor_house_b.png" width="72"> | `harbor_house_b` | 7,649 | 647 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd` |
| <img src="../../assets/ref/harbor_lighthouse.png" width="72"> | `harbor_lighthouse` | 5,002 | 452 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd`<br>`src/world/regions.gd` |
| <img src="../../assets/ref/harbor_rowboat.png" width="72"> | `harbor_rowboat` | 3,719 | 446 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd`<br>`src/boat/boat.gd` |
| <img src="../../assets/ref/harbor_tackle_shop.png" width="72"> | `harbor_tackle_shop` | 7,779 | 750 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd` |
| <img src="../../assets/ref/harbor_warehouse.png" width="72"> | `harbor_warehouse` | 6,482 | 720 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd` |

## 구역 랜드마크

| 참조 | id | 삼각형 | 크기 | 리깅·애니 | 원본 | 코드에서 |
|---|---|---|---|---|---|---|
| <img src="../../assets/ref/island_village.png" width="72"> | `island_village` | 19,967 | 1513 KB | — | 프롬프트 · Tripo 원본 | `src/main.gd` |
| <img src="../../assets/ref/prop_coral_cluster.png" width="72"> | `prop_coral_cluster` | 6,218 | 693 KB | — | 프롬프트 · Tripo 원본 | `src/world/regions.gd` |
| <img src="../../assets/ref/prop_floating_island.png" width="72"> | `prop_floating_island` | 6,857 | 652 KB | — | 프롬프트 · Tripo 원본 | `src/world/regions.gd` |
| <img src="../../assets/ref/prop_ghost_ship.png" width="72"> | `prop_ghost_ship` | 10,040 | 886 KB | — | 프롬프트 · Tripo 원본 | `src/world/regions.gd` |
| <img src="../../assets/ref/prop_iceberg.png" width="72"> | `prop_iceberg` | 4,133 | 346 KB | — | 프롬프트 · Tripo 원본 | `src/world/regions.gd` |
| <img src="../../assets/ref/prop_palm_islet.png" width="72"> | `prop_palm_islet` | 6,190 | 714 KB | — | 프롬프트 · Tripo 원본 | `src/world/regions.gd` |
| <img src="../../assets/ref/prop_sea_stack.png" width="72"> | `prop_sea_stack` | 4,583 | 462 KB | — | 프롬프트 · Tripo 원본 | `src/world/regions.gd` |
| <img src="../../assets/ref/prop_shipwreck.png" width="72"> | `prop_shipwreck` | 12,156 | 990 KB | — | 프롬프트 · Tripo 원본 | `src/world/regions.gd` |
| <img src="../../assets/ref/prop_sky_whale.png" width="72"> | `prop_sky_whale` | 7,983 | 699 KB | — | 프롬프트 · Tripo 원본 | `src/world/regions.gd` |

## 위협·생물

| 참조 | id | 삼각형 | 크기 | 리깅·애니 | 원본 | 코드에서 |
|---|---|---|---|---|---|---|
| <img src="../../assets/ref/shark.png" width="72"> | `shark` | 6,137 | 429 KB | — | 프롬프트 · Tripo 원본 | `src/main.gd` |

## 소품

| 참조 | id | 삼각형 | 크기 | 리깅·애니 | 원본 | 코드에서 |
|---|---|---|---|---|---|---|
| <img src="../../assets/ref/bucket.png" width="72"> | `bucket` | 2,532 | 271 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd`<br>`src/boat/boat.gd` |
| <img src="../../assets/ref/buoy.png" width="72"> | `buoy` | 2,097 | 254 KB | — | 프롬프트 · Tripo 원본 | `src/main.gd` |
| <img src="../../assets/ref/cooler_box.png" width="72"> | `cooler_box` | 2,486 | 290 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd` |
| <img src="../../assets/ref/seagull.png" width="72"> | `seagull` | 2,562 | 379 KB | — | 프롬프트 · Tripo 원본 | `src/harbor.gd`<br>`src/boat/boat.gd` |
| <img src="../../assets/ref/water_cannon.png" width="72"> | `water_cannon` | 5,729 | 523 KB | — | 프롬프트 · Tripo 원본 | `src/boat/boat.gd` |

## 물고기

| 참조 | id | 도감 | 이름 | 주 구역 | 삼각형 | 크기 |
|---|---|---|---|---|---|---|
| <img src="../../assets/ref/fish_horse_mackerel.png" width="72"> | `fish_horse_mackerel` | No.01 | 전갱이 | 갈매기항 안, 앞바다, 등대섬 주변, 산호 여울 | 3,036 | 297 KB |
| <img src="../../assets/ref/fish_mackerel.png" width="72"> | `fish_mackerel` | No.02 | 고등어 | 갈매기항 안, 앞바다, 등대섬 주변, 먼바다, 안개 군도, 폭풍 해협 | 2,962 | 345 KB |
| <img src="../../assets/ref/fish_rockfish.png" width="72"> | `fish_rockfish` | No.03 | 우럭 | 갈매기항 안, 앞바다, 등대섬 주변, 안개 군도 | 3,187 | 403 KB |
| <img src="../../assets/ref/fish_goby.png" width="72"> | `fish_goby` | No.04 | 망둥어 | 갈매기항 안 | 2,876 | 315 KB |
| <img src="../../assets/ref/fish_greenling.png" width="72"> | `fish_greenling` | No.05 | 노래미 | 갈매기항 안, 앞바다 | 2,950 | 389 KB |
| <img src="../../assets/ref/fish_mullet.png" width="72"> | `fish_mullet` | No.06 | 숭어 | 갈매기항 안, 앞바다 | 2,855 | 292 KB |
| <img src="../../assets/ref/fish_black_rockfish.png" width="72"> | `fish_black_rockfish` | No.07 | 볼락 | 갈매기항 안, 등대섬 주변 | 2,866 | 269 KB |
| <img src="../../assets/ref/fish_puffer.png" width="72"> | `fish_puffer` | No.08 | 복어 | 갈매기항 안, 앞바다 | 2,902 | 277 KB |
| <img src="../../assets/ref/fish_halfbeak.png" width="72"> | `fish_halfbeak` | No.09 | 학꽁치 | 앞바다 | 3,044 | 358 KB |
| <img src="../../assets/ref/fish_spanish_mackerel.png" width="72"> | `fish_spanish_mackerel` | No.10 | 삼치 | 앞바다, 먼바다 | 2,955 | 409 KB |
| <img src="../../assets/ref/fish_flounder.png" width="72"> | `fish_flounder` | No.11 | 광어 | 앞바다, 등대섬 주변 | 2,922 | 375 KB |
| <img src="../../assets/ref/fish_filefish.png" width="72"> | `fish_filefish` | No.12 | 쥐치 | 앞바다, 등대섬 주변 | 2,925 | 351 KB |
| <img src="../../assets/ref/fish_cuttlefish.png" width="72"> | `fish_cuttlefish` | No.13 | 갑오징어 | 앞바다, 등대섬 주변 | 3,265 | 396 KB |
| <img src="../../assets/ref/fish_red_seabream.png" width="72"> | `fish_red_seabream` | No.14 | 참돔 | 등대섬 주변, 먼바다, 산호 여울 | 2,676 | 310 KB |
| <img src="../../assets/ref/fish_black_seabream.png" width="72"> | `fish_black_seabream` | No.15 | 감성돔 | 등대섬 주변 | 2,898 | 299 KB |
| <img src="../../assets/ref/fish_beakperch.png" width="72"> | `fish_beakperch` | No.16 | 돌돔 | 등대섬 주변 | 3,183 | 385 KB |
| <img src="../../assets/ref/fish_opaleye.png" width="72"> | `fish_opaleye` | No.17 | 벵에돔 | 등대섬 주변 | 3,082 | 340 KB |
| <img src="../../assets/ref/fish_sheepshead.png" width="72"> | `fish_sheepshead` | No.18 | 혹돔 | 등대섬 주변 | 3,230 | 300 KB |
| <img src="../../assets/ref/fish_clownfish.png" width="72"> | `fish_clownfish` | No.19 | 흰동가리 | 산호 여울 | 3,004 | 426 KB |
| <img src="../../assets/ref/fish_lionfish.png" width="72"> | `fish_lionfish` | No.20 | 쏠배감펭 | 산호 여울 | 3,282 | 437 KB |
| <img src="../../assets/ref/fish_parrotfish.png" width="72"> | `fish_parrotfish` | No.21 | 파랑비늘돔 | 산호 여울 | 3,054 | 447 KB |
| <img src="../../assets/ref/fish_butterflyfish.png" width="72"> | `fish_butterflyfish` | No.22 | 나비고기 | 산호 여울 | 2,852 | 281 KB |
| <img src="../../assets/ref/fish_moray.png" width="72"> | `fish_moray` | No.23 | 곰치 | 산호 여울 | 3,000 | 298 KB |
| <img src="../../assets/ref/fish_blue_tang.png" width="72"> | `fish_blue_tang` | No.24 | 블루탱 | 산호 여울 | 2,745 | 435 KB |
| <img src="../../assets/ref/fish_hairtail.png" width="72"> | `fish_hairtail` | No.25 | 갈치 | 안개 군도 | 2,919 | 291 KB |
| <img src="../../assets/ref/fish_glow_squid.png" width="72"> | `fish_glow_squid` | No.26 | 발광 오징어 | 안개 군도, 심연 해구 | 2,940 | 341 KB |
| <img src="../../assets/ref/fish_monkfish.png" width="72"> | `fish_monkfish` | No.27 | 아귀 | 안개 군도 | 3,021 | 276 KB |
| <img src="../../assets/ref/fish_ghost_anchovy.png" width="72"> | `fish_ghost_anchovy` | No.28 | 유령멸치 | 안개 군도 | 2,920 | 285 KB |
| <img src="../../assets/ref/fish_seahorse.png" width="72"> | `fish_seahorse` | No.29 | 안개해마 | 안개 군도 | 2,832 | 367 KB |
| <img src="../../assets/ref/fish_tuna.png" width="72"> | `fish_tuna` | No.30 | 참다랑어 | 먼바다, 폭풍 해협 | 3,014 | 401 KB |
| <img src="../../assets/ref/fish_yellowtail.png" width="72"> | `fish_yellowtail` | No.31 | 방어 | 먼바다 | 3,013 | 338 KB |
| <img src="../../assets/ref/fish_mahi.png" width="72"> | `fish_mahi` | No.32 | 만새기 | 먼바다 | 2,580 | 428 KB |
| <img src="../../assets/ref/fish_sunfish.png" width="72"> | `fish_sunfish` | No.33 | 개복치 | 먼바다 | 2,910 | 283 KB |
| <img src="../../assets/ref/fish_marlin.png" width="72"> | `fish_marlin` | No.34 | 청새치 | 폭풍 해협 | 2,978 | 343 KB |
| <img src="../../assets/ref/fish_thunder_eel.png" width="72"> | `fish_thunder_eel` | No.35 | 번개장어 | 폭풍 해협 | 2,982 | 372 KB |
| <img src="../../assets/ref/fish_swordfish.png" width="72"> | `fish_swordfish` | No.36 | 황새치 | 폭풍 해협 | 3,022 | 305 KB |
| <img src="../../assets/ref/fish_flyingfish.png" width="72"> | `fish_flyingfish` | No.37 | 날치 | 폭풍 해협, 먼바다 | 2,974 | 401 KB |
| <img src="../../assets/ref/fish_halibut.png" width="72"> | `fish_halibut` | No.38 | 대왕 넙치 | 유빙 해역 | 2,816 | 323 KB |
| <img src="../../assets/ref/fish_cod.png" width="72"> | `fish_cod` | No.39 | 대구 | 유빙 해역 | 2,810 | 304 KB |
| <img src="../../assets/ref/fish_salmon.png" width="72"> | `fish_salmon` | No.40 | 연어 | 유빙 해역 | 3,128 | 350 KB |
| <img src="../../assets/ref/fish_icefish.png" width="72"> | `fish_icefish` | No.41 | 얼음고기 | 유빙 해역 | 3,093 | 287 KB |
| <img src="../../assets/ref/fish_arctic_char.png" width="72"> | `fish_arctic_char` | No.42 | 북극곤들매기 | 유빙 해역 | 2,734 | 296 KB |
| <img src="../../assets/ref/fish_anglerfish.png" width="72"> | `fish_anglerfish` | No.43 | 등불아귀 | 심연 해구 | 3,045 | 291 KB |
| <img src="../../assets/ref/fish_glass_octopus.png" width="72"> | `fish_glass_octopus` | No.44 | 유리문어 | 심연 해구 | 3,013 | 273 KB |
| <img src="../../assets/ref/fish_oarfish.png" width="72"> | `fish_oarfish` | No.45 | 산갈치 | 심연 해구 | 2,939 | 432 KB |
| <img src="../../assets/ref/fish_coelacanth.png" width="72"> | `fish_coelacanth` | No.46 | 실러캔스 | 심연 해구 | 3,162 | 297 KB |
| <img src="../../assets/ref/fish_vampire_squid.png" width="72"> | `fish_vampire_squid` | No.47 | 흡혈오징어 | 심연 해구 | 3,009 | 352 KB |
| <img src="../../assets/ref/fish_sky_ray.png" width="72"> | `fish_sky_ray` | No.48 | 구름가오리 | 지도 밖 | 3,011 | 356 KB |
| <img src="../../assets/ref/fish_rainbow_wingfish.png" width="72"> | `fish_rainbow_wingfish` | No.49 | 무지개날개고기 | 지도 밖 | 3,216 | 365 KB |
| <img src="../../assets/ref/fish_moon_jelly.png" width="72"> | `fish_moon_jelly` | No.50 | 달빛해파리 | 지도 밖 | 2,969 | 372 KB |
| <img src="../../assets/ref/fish_dream_goldfish.png" width="72"> | `fish_dream_goldfish` | No.51 | 꿈금붕어 | 지도 밖 | 3,104 | 273 KB |
| <img src="../../assets/ref/fish_baby_starwhale.png" width="72"> | `fish_baby_starwhale` | No.52 | 아기별고래 | 지도 밖 | 2,985 | 312 KB |
| <img src="../../assets/ref/junk_boot.png" width="72"> | `junk_boot` | No.53 | 장화 | 갈매기항 안, 앞바다, 안개 군도 | 2,481 | 233 KB |
