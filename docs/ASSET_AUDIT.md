# 그래픽 전수 조사 (15단계 4)

월드에 놓이는 모든 구조물·오브젝트·소품·덤불·바위·바닥 장식·나무·지형 타일을 종류별 모음 그림으로 모아 `docs/ART_STYLE.md` 10장 **구조물 규칙 1~8** (그리고 원칙 0 직선·직각)에 비춰 판정했다.

- 고치기 전: `docs/screenshots/audit/before/` (247장)
- 고친 뒤: `docs/screenshots/audit/after/` (238장, 의미 없는 9장 삭제)
- 모음 그림 만들기: `python3 tools/art/audit_sheet.py <폴더>` (종류별 10장, 풀밭색 바탕, 2배 확대, 이름표)
- 직교 점검: `python3 tools/art/check_ortho.py` → 고친 뒤 639장 중 걸림 0장

규칙 번호: 1 정체성 · 2 구조(받침→몸체→윗부분, 떠 있는 덩어리 금지) · 3 명암 일관성 · 4 부서짐(큰 직각 계단) · 5 디테일(설명 안 되는 사각형·흰 조각 금지) · 6 식생 결합(단색 직사각형 덤불 금지) · 7 접지 · 8 크기

## 1. 판정 표

### 1-1. 폐허 소품 (01_structures_ruins)

| 이름 | 판정 | 실패한 규칙 | 고친 방법 |
|---|---|---|---|
| pillar_0 ~ pillar_2 | 실패 | 4 (윗부분이 1~2px 잔계단으로 지글지글) | 부품 키트 설계도 `data/structures/props/pillar_*.json` (기단→기둥→부서진 윗면 큰 계단) |
| pillar_3 | 실패 | 2 (기둥머리 구분 없음) | 키트: 기단·기둥·기둥머리 |
| pillar_fallen_0/1 | 실패 | 1, 2 (떨어진 상자들이 한 줄로 늘어서 무엇인지 알 수 없음, 직교 점검 걸림) | 키트 `column_fallen` (누운 기둥 + 떨어진 기둥머리) |
| ruin_wall_0 ~ 3 | 실패 | 4 (잔계단), 5 (ruin_wall_1 의 하늘색 2px 사각형) | 키트 `wall` (높이 2~3종, 창 뚫린 것, 큰 계단 부서짐, 벽돌 줄은 앞면에만) |
| statue_head_0/1 | 실패 | 1, 5 (상자 + 하늘색 사각형, 머리로 안 읽힘) | 키트 `statue_head` (얼굴 앞면 + 바로 아래 작은 조각) |
| statue_aurelian | 실패 | 1 (무엇인지 불분명) | 키트: 기단 → 석상 몸통 → 머리, 지팡이 |
| relic_0/1 | 실패 | 1 (정체 없는 상자) | **삭제** (`data/props.json` 규칙도 삭제) |
| ruin_house_0 ~ 3 | 실패 | 1, 2, 4, 5 (떠 있는 조각, 상자 안 나무, 잡조각 많음) | **삭제** → 키트 구조물 `st_hall_ruin` 으로 대체 |
| arch_0/1 | 통과 | — | 단순하지만 아치로 읽힘 |
| block_0~2, rubble_0~2 | 통과 | — | 돌무더기로 읽힘 |
| fence_broken_0~2 | 통과 | — | |
| fountain_dry, well, stone_table | 통과 | — | |
| stairs_0/1 | 통과 | — | |
| windmill_ruin | 통과 | — | |

### 1-2. 거대 유적 (02_structures_giant)

| 이름 | 판정 | 실패한 규칙 | 고친 방법 |
|---|---|---|---|
| giant_buried | 실패 | 1, 2, 5, 6 (기준 나쁜 예 `bad_buried.png` 그 자체) | **삭제** → 키트 `st_buried_frame` (반쯤 묻힌 거대한 석조 문틀, 내려가는 계단) |
| giant_statue_fallen | 실패 | 1 (쓰러진 석상으로 안 읽힘) | **삭제** → 키트 `st_statue_fallen` (머리·손·몸통) |
| meridian_remnant | 실패 | 2 (받침 없이 옆으로 튀어나온 들보) | 키트 설계도 `props/meridian_remnant.json` (기단 위 기둥 + 낮은 벽, 떠 있는 것 없음), 충돌 다시 맞춤 |
| portal_gate | 실패 | 1 (포탈이 없어져 의미 없음) | **삭제** (빠른 이동은 쉼터 등불) |
| giant_gate | 통과 | — | 사용자 그림, 기준(good_gate). 다시 그리지 않음 |
| giant_tower | 통과 | — | |
| chronolith_broken, chrono_shard_0~3 | 통과 | — | 떠 있는 파편은 규칙 2 의 예외 |
| plaza_crystal | 통과 | — | 떠 있는 결정은 규칙 2 의 예외 |

### 1-3. 아르데아 건물 (03_structures_village)

| 이름 | 판정 | 실패한 규칙 | 고친 방법 |
|---|---|---|---|
| v_hall | 실패 | 5 (지붕이 무너진 안쪽이 설명 없는 어두운 사각형) | `village.py hall()`: 무너진 안쪽 바닥에 떨어진 지붕돌을 그려 '안이 보이는 무너진 지붕'으로 읽히게 |
| v_house | 실패 | 5 (같음) | `village.py house()`: 같은 방식 |
| v_gatehouse, v_pedestal, v_temple, v_terrace, v_tower, v_wall | 통과 | — | 윗면 이끼 점은 덩굴·이끼(규칙 6 허용 범위) |

### 1-4. 부품 키트 구조물 (04_structures_kit, 3단계에서 새로 만듦)

| 이름 | 판정 | 비고 |
|---|---|---|
| st_gate_broken, st_colonnade, st_hall_ruin, st_stair_dais, st_tower_base, st_statue_fallen, st_buried_frame, st_well, st_bridge | 통과 | 설계도로 조립, 바닥에 닿지 않으면 생성 단계 오류 |
| st_wall_collapsed | 통과 (고침) | 3단계 시험에서 3px 떠 있음 → 벽 높이 63 으로 바닥에 붙임 |

### 1-5. 작은 소품 (05_small_props)

| 이름 | 판정 | 실패한 규칙 | 고친 방법 |
|---|---|---|---|
| brazier + fire_brazier (게임 화면) | 실패 | 5 (높음 품질에서 불꽃 위에 흰·하늘색 사각형) | 원인은 불꽃 아지랑이(화면 텍스처 읽기)가 GL Compatibility·HDR 에서 바탕을 못 읽는 것. `graphics.json` 모든 품질에서 `fire_haze` 끔 (설정으로 켤 수 있음) |
| 그 밖의 소품 (chest, cloth, crystal, device, lantern, laundry_posts, storage, swing, sword_in_ground, torch_wall, workbench) | 통과 | — | |

### 1-6. 덤불 (06_bushes, 60장)

| 이름 | 판정 | 실패한 규칙 | 고친 방법 |
|---|---|---|---|
| bush_big / low / thicket / flower (48장) | 실패 | 6 (짙은 초록 단색 직사각형을 쌓은 모양 — 사용자가 지적한 '덤불') | `flora.py` 다시: 나무 잎과 같은 **상자 잎 덩어리** (`trees.rects`, 밝은 윗면 + 어두운 아랫면 두 톤, 둘레 계단), 덤불 색은 나무 색 표에서. 꽃 덤불은 잎 위에 2×2 꽃 2~3개 |
| bush_fern (12장) | 실패 | 6 (같음) | 위로 뻗는 잎줄기 여러 개로 다시 |

### 1-7. 바위 (07_rocks, 18장)

| 이름 | 판정 | 실패한 규칙 | 고친 방법 |
|---|---|---|---|
| rock_l / rock_m (옆 바위 있는 것) | 실패 | 5 (큰 바위와 옆 바위가 겹친 곳에 설명 안 되는 밝은 사각형) | `flora.py rock()`: 옆 바위가 있으면 큰 바위를 좁히고 1px 띄워 겹치지 않게. 이끼는 윗면 왼쪽만 |
| rock_s | 통과 | — | |

### 1-8. 바닥 장식·나무·타일 (08~10)

| 이름 | 판정 | 비고 |
|---|---|---|
| grass, tuft, flower, mushroom, glowplant, pebble, leaves (35장) | 통과 | |
| tree_* (4종 × 4변형 × 3크기, 대표 36장) | 통과 | 나무 규칙(상자 잎·직각 가지) 그대로 |
| 지형 타일 8장 | 통과 | |

### 1-9. 배치 (게임 화면)

| 문제 | 실패한 규칙 | 고친 방법 |
|---|---|---|
| 돌 기둥·벽·바위를 좌우로 무작위로 뒤집어 놓아 어두운 옆면이 왼쪽에 오는 것이 섞임 | 3 (빛은 왼쪽 위, 오른쪽 옆면 어둡게) | `tools/zone_builder.gd` `_NO_FLIP`: 돌·구조물·바위·불(st_, v_, giant_, pillar, ruin_wall, arch, block, rubble, statue, rock, well, fence …)은 뒤집지 않음. 식물만 뒤집음 |

## 2. 요약

| 종류 | 조사 | 실패 | 고침 | 삭제 |
|---|---|---|---|---|
| 폐허 소품 | 36 | 19 | 13 (키트 설계도 14개) | 6 (relic 2, ruin_house 4) |
| 거대 유적 | 12 | 4 | 1 | 3 (giant_buried, giant_statue_fallen, portal_gate) |
| 아르데아 건물 | 8 | 2 | 2 | 0 |
| 키트 구조물 | 10 | 1 | 1 | 0 |
| 작은 소품 | 24 | 1 (화면 효과) | 1 | 0 |
| 덤불 | 60 | 60 | 60 | 0 |
| 바위 | 18 | 12 | 12 | 0 |
| 바닥 장식·나무·타일 | 79 | 0 | — | — |
| 배치 (뒤집기) | — | 1 | 1 | — |

## 3. 고친 뒤 남은 것

- 아치(arch_0/1)·돌덩이(block)는 통과지만 단순하다. 5단계에서 장소 구조물은 키트(`st_*`)를 우선 썼고 이것들은 폐허 흩뿌리기의 작은 장식으로만 남았다.
- `well`(옛 소품)과 `st_well`(키트): 5단계 배치는 모두 `st_well`(아르데아·과수원). 옛 `props/well.png` 는 배치에 쓰이지 않는다(그림 파일만 남음).

## 4. 5단계에서 새로 만든 그림 (같은 규칙으로 점검)

| 이름 | 판정 | 메모 |
|---|---|---|
| 몬스터 13종 (`enemies/echo_wolf` … `selva`) | 통과 | 직교 점검 652장 중 걸림 1장(물그림자 가재 다리 run 4, score 0.0 — 대각선 아님). 정예·중간보스는 크기·색으로 구분 |
| `props/mural_slab` (벽화 비석) | 통과 | 키트: 기단 → 비석(윗면 큰 계단 부서짐) |
| 폭포·빛나는 강·조각·발판·지름길 | 통과 | 노드가 직접 그리는 직사각형만 (돌림·대각선 없음) |
| 배치 (게임 화면) | 통과 | `docs/screenshots/openworld/` 장소별 낮·밤, 경계 |
- `tools/art/ruins.py` 에 쓰이지 않는 옛 함수가 일부 남아 있다(출력 없음).
