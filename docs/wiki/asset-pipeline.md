# 에셋 파이프라인

> 이미지는 **codex CLI**, 3D는 **Tripo**(MCP), 손질은 **Python/Blender**. 모두 이 PC 기준 경로다. 다른 환경에서는 같은 도구를 설치·로그인해야 한다.

## 필요한 도구

| 도구 | 용도 | 확인 |
|---|---|---|
| codex CLI (`codex`, ChatGPT 로그인) | 참조 이미지, 아이콘 시트, 컨셉 아트 | `codex login status` |
| Tripo MCP (Claude Code에 연결된 개인 계정) | 이미지 → 3D 모델, 리깅, 애니메이션, 내보내기 | 크레딧 소모 |
| Python 3.12 + Pillow + numpy | 아이콘 자르기, meshopt 디코드, 렌더 확인 | `python -c "import PIL, numpy"` |
| Blender 5.3 | 손 모델 분리 | `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` |
| Godot 4.7.2 | 가져오기(import) 확인 | [testing.md](testing.md) |

## 1. 참조 이미지 (codex)

프롬프트는 `assets/ref/prompts/<id>.txt`. 첫 줄은 항상:

```
Generate ONE image using your built-in image generation tool. Do not write code or scripts to draw it and do not call any external API. After it is generated, save the PNG to assets/ref/<id>.png inside the current working directory, then reply with only the saved path.
```

규칙: 물체 하나, 흰 배경, 바닥·물·글자 없음, 플랫 셰이딩 로우폴리, 3/4 뷰(물고기는 옆모습). 스타일 기준 이미지를 `-i`로 붙인다.

```bash
codex exec -i "C:/fishing/assets/ref/fish_red_seabream.png" --skip-git-repo-check -s workspace-write -C "C:/fishing" -o out.txt - < assets/ref/prompts/<id>.txt
```

스타일 기준: 물고기 → `assets/ref/fish_red_seabream.png`, 배·소품 → `docs/art/boat.png`, 캐릭터 → `docs/art/characters.png`, 구역 소품 → `docs/art/zones.png`.

## 2. 3D 모델 (Tripo)

1. `tripo_create_image_upload_grant`(크기 정확히) → `curl -X PUT`(돌려받은 헤더 그대로) → `object_key`
2. `tripo_image_to_model`: family `smart_mesh`, model_version `Nexus-v2.0-20260801`, texture `true`, quad `false`, face_limit(물고기 3000 · 소품 2500–6000 · 건물 8000–12000 · 배 10000–20000 · 캐릭터 10000), idempotency_key `fishing-<id>-v1`
3. 캐릭터만: `tripo_rig_model`(biped) → `tripo_retarget_model`(preset idle/walk/run) → 내보낼 때 `animations`에 넣음
4. `tripo_export_model` glb, texture_size 1024, key `fishing-<id>-export-v1` → `tripo_get_model_export` → 다운로드 → `assets/ref/tripo_raw/<id>.glb`
5. **디코드** (Godot가 meshopt를 못 읽음):
   ```bash
   python -I tools/unmeshopt.py assets/ref/tripo_raw/<id>.glb assets/models/<id>.glb --dequant
   ```
6. 방향 확인: `python -I tools/render4.py out.png assets/models/<id>.glb` (±X, ±Z, 위 렌더)
7. 카탈로그 갱신: `python -I tools/make_catalog.py` → [docs/assets/catalog.md](../assets/catalog.md)

**비용 규칙**: 같은 에셋에 유료 작업을 두 번 내지 않는다. 같은 key로 다시 부르면 첫 작업이 돌아온다. 한도·크레딧 오류가 나면 즉시 멈춘다.

## 3. 아이콘 (codex 시트 → 자르기)

1. codex로 4×4 시트, 배경 순 마젠타(#FF00FF) — 프롬프트 `assets/ui/prompts/*.txt`
2. `python -I tools/slice_icons.py` → `assets/ui/icons/<name>.png` (마젠타 제거, 가장자리 번짐 제거, 셀 4% 안쪽만 사용)
3. 이름 목록은 `tools/slice_icons.py`의 `SHEETS`

## 4. 1인칭 손 분리 (Blender)

`fp_hands_rod.glb`(손 두 개 + 릴, 한 덩어리)를 왼손+릴 손잡이와 나머지로 나눈다:

```bash
"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/split_hands.py -- assets/models/fp_hands_rod.glb assets/models/fp_hands_split.glb
```

경계는 스크립트의 `X_CUT`, `Z_CUT`. 게임은 `LeftHand` 메시를 원을 그리며 움직여 릴을 감는다.

## 5. 방향·크기 예외 표

| 에셋 | 긴 축 / 앞 | 쓰는 곳에서의 회전 |
|---|---|---|
| 물고기 전반 | Z / 머리 +Z | 매달 때 X −90°, 썸네일 Y 90° |
| fish_halibut | 세워진 모양(평평한 면 ±X) | — |
| fish_sky_ray | 날개 X, 꼬리 −Z | 0° |
| boat (연안 어선) | Z / 뱃머리 +Z | 180° |
| harbor_rowboat | X / 뱃머리 +X | 90° |
| boat_motorboat | Z / 뱃머리 +Z, 조타실·선외기 −Z(선미) | 180°, 7m, 흘수 0.5m |
| fish_seahorse, fish_moon_jelly | 세로(Y)로 선 모양 | 회전 없이 그대로 (매달 때도 세로) |
| fish_sunfish | 지느러미 때문에 Y가 가장 김, 머리 +Z | 없음 |
| harbor_* 건물, 캐릭터 | 앞면 +X | 90° (바다 쪽) |
| prop_sky_whale | X / 머리 +X, 약 20° 틀어짐 | −70° |
| prop_shipwreck | 흘수선 높이의 28% | |
| prop_iceberg | 흘수선 58% | |
| prop_sea_stack | 흘수선 15% | |
| fp_hands_rod | Z / 앞(낚싯대 끝) +Z, 낚싯대 축이 원점에서 (−0.10, 0.39) | 180°, 길이 0.62m |

## 6. 지금까지 만든 것

| 배치 | 내용 | Tripo 제출 |
|---|---|---|
| 1 | 배, 아저씨 2(리깅·애니), 상어, 물고기 5, 물대포, 장화, 소품 5, 등대섬 | 40 |
| 2 | 항구 건물 8 | 16 |
| 3 | 구역 랜드마크 8, 물고기 8 | 32 |
| 4 | 1인칭 손 | 2 |
| 5 | 통통배 1, 물고기 39 | 80 |

## 7. 배치 5 생성 메모 (물고기 39종 + 통통배)

- **실패 없이 80건** 제출(생성 40, 내보내기 40). 이전 에이전트가 사용량 한도로 멈췄을 때 키로 조회해 미제출을 확인한 뒤 새로 냈다.
- `fish_black_rockfish`: 첫 codex 이미지가 빨간 몸에 보통 눈이라 프롬프트를 고쳐(어두운 적갈색, 아주 큰 눈) 다시 뽑았다(codex는 무료).
- `fish_monkfish`: 참조 이미지처럼 초롱(유인 돌기)이 있어 `fish_anglerfish`와 닮았지만, 넓고 납작한 주황갈색 몸과 술 달린 턱으로 구분된다.
- `fish_moon_jelly`: 기획의 옅은 노랑보다 진한 노랑으로 나왔다.
- `boat_motorboat`: 깃발이 태극기로 생성됐다. 조타실 내부는 걸어 들어갈 수 없는 통짜 모양.
- 전체 목록과 삼각형 수는 [docs/assets/catalog.md](../assets/catalog.md).

## 8. 배치 6 메모 (원양 어선 선체 + 음식 아이콘)

- Tripo 2건(생성 `fishing-boat_deepsea-v1`, 내보내기 `fishing-boat_deepsea-export-v1`). 누적 172건.
- `boat_deepsea`는 **선체만** 만들었다(프롬프트에 "NO wheelhouse, NO cabin…"). 선실은 `src/boat/deckhouse.gd`가 짓는다. 뱃머리 +Z, 회전 180°, 24 m로 맞추면 갑판이 용골에서 4.1 m, 뱃전 벽 0.9 m. 고물에 모델이 만든 낮은 판(0.3 m)이 있다.
- 음식 아이콘 시트 `assets/ui/raw/sheet_food.png` → `tools/slice_icons.py`의 `sheet_food.png` 항목 16개(kimbap, cup_noodle, sashimi, grilled_fish, stew, cutting_board, burner, galley, hunger, rice, mug, bunk, chili, strong, growl, big_ship).
