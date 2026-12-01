# 에셋 규격과 교체 규칙

그래픽은 `tools/art/` 의 Python 생성 스크립트가 만든다 (`python3 tools/art/build_all.py`, 팔레트·규칙은 `docs/ART_STYLE.md`).
GDD 11-5 전략대로, 아래 경로에 **같은 규격의 PNG** 를 넣으면 코드 수정 없이 그 그림이 쓰인다. 직접 그린 그림을 넣을 때는 생성 스크립트가 덮어쓰지 않게 그 항목을 스크립트에서 빼야 한다.
파일이 없을 때만 `scripts/core/SpriteFactory` 의 코드 임시 도트로 대신한다 (허수아비·테스트 몬스터는 아직 이 임시 도트).

- 파일이 있으면 그 파일을, 없으면 임시 도트를 쓴다 (`SpriteFactory._path_tex`).
- PNG 를 추가한 뒤 Godot 에디터를 한 번 열거나 `godot --headless --import` 를 실행해 가져오기(import)를 해야 인식된다.
- 모든 그림은 nearest 필터로 그려진다. 반투명 가장자리 없이 픽셀 단위로 그린다.
- 외곽선은 `#14121f` 1px 를 권장 (어느 배경에서도 잘 보이게, GDD 11-2).

## 0. 노멀맵
모든 생성 그림 옆에 `<이름>_n.png` 가 있다 (RGB = 법선, 초록 = 위쪽, Godot 2D 규격). 게임은 둘을 `CanvasTexture` 로 묶어 2D 광원(햇빛·등불)에 반응시킨다. 직접 그린 그림에 노멀맵이 없으면 평평하게 빛을 받는다.

## 1. 플레이어 (레이어 캐릭터: 사각형 기사, 7단계)

경로: `assets/sprites/player/<레이어>/<변형>/<동작>.png`

| 항목 | 규격 |
|---|---|
| 프레임 | 48×48 px |
| 원점 | 프레임 안 (24, 42) = 발밑 중앙. 몸 높이 16 px (투구 7 + 몸통 6 + 다리 3) |
| 시트 배치 | 가로 = 프레임 순서, 세로 = 방향 5줄 |
| 방향 줄 순서 | 0 아래, 1 아래대각(오른쪽 아래), 2 옆(오른쪽), 3 위대각(오른쪽 위), 4 위. 왼쪽은 좌우 뒤집기 |

### 레이어 (아래부터 그려지는 순서)
| 레이어 | 변형(variant) | 색 | 설명 |
|---|---|---|---|
| (그림자) | — | 코드 | 발밑 각진 판 (12×4) |
| `cape_back` | `default`, `short`, `long` | 마젠타(P2/P1), 장비 망토색을 곱함 | 뒷망토. 아래·대각·옆 방향에서 보임 |
| `body` | `default` | 원래 색 | 속옷(남색) 몸통과 바지 |
| `feet` | `default` | 은회색 → 신발을 끼면 신발 색을 곱함 | 정강이 갑·장화 |
| `armor` | `default`, `plate` | 은회색 → 갑옷을 입으면 갑옷 색을 곱함 | 판금 몸통 |
| `hands` | `default` | 은회색 → 장갑 색을 곱함 | 건틀릿 |
| `crystal` | `0`~`4` | 원래 색 (청백) | 결정 무늬 5단계 |
| `helmet` | `knight`(기본), `hood`, `helm` | 은회색 | 투구 상자 (윗면 3줄 + 앞면 4줄, +두건/꼭대기 상자) |
| `eye` | `default` | 청백 (게임에서 ×1.8 발광) | 투구 앞면의 가로 1px 눈 틈. 뒷모습에는 없음 |
| (무기) | — | — | 아래 2번. 손 위치에 따로 그려져 공격할 때 회전한다 |
| `cape_front` | `default`, `short`, `long` | 마젠타 | 앞망토. 위·위대각 방향에서 몸 대부분을 덮는 판 |

장비를 끼면 해당 레이어에 장비 색을 `modulate` 로 곱한다 (런타임 색이라 팔레트 밖일 수 있다).
GDD 11-3 의 레이어 목록에 장갑·신발 색 반영(GDD 9-2)을 위해 `feet`, `hands` 를 더했다. 기사는 투구로 머리를 덮어 `hair` 레이어는 없다.

### 동작과 프레임 수 (7단계: 대기 4·달리기 6·대시 3·피격 2·쓰러짐 6, 공격 6 = 준비·당김·휘두름·잔심 2·복귀)
| 동작 파일 | 프레임 | 비고 |
|---|---|---|
| `idle.png` | 4 | 숨쉬기, 망토 흔들림 |
| `run.png` | 6 | |
| `dash.png` | 3 | 잔상 3개는 코드가 청백색 반투명으로 만든다 |
| `guard.png` | 3 | 패링·가드 |
| `hit.png` | 2 | |
| `die.png` | 6 | 프롤로그에서는 거꾸로 재생해 일어난다 |
| `potion.png` | 6 | |
| `interact.png` | 4 | |
| `charge.png` | 4 | |
| `attack_slash.png` | 6 | 베기 (오른쪽→왼쪽), 대검 옆베기 |
| `attack_slash2.png` | 6 | 반대 베기 (왼쪽→오른쪽) |
| `attack_smash.png` | 6 | 내려베기·내려찍기 |
| `attack_thrust.png` | 6 | 찌르기 (한손검 4타·단검·창) |
| `attack_shoot.png` | 6 | 활 (반동 1px 뒤로) |
| `attack_cast.png` | 6 | 지팡이 |

공격 프레임은 타이머가 아니라 공격 진행도(판정 창)로 정해진다. 앞손 자리 표 `player/hands.json` = {동작: [프레임][방향 5] → [x, y] (발밑 기준)} — 무기가 프레임마다 이 자리를 따른다.

시트 가로 프레임 수는 그림 너비 ÷ 48 로 읽으므로, 프레임 수를 늘린 그림을 넣어도 코드 수정이 필요 없다.


## 2. 무기
경로: `assets/sprites/weapons/<무기id>.png` (무기 id 는 `data/weapons.json`)
- 40×16 px, **오른쪽을 향하게**, 손잡이 쥐는 점이 (4, 8).
- 이 그림이 캐릭터 손에 붙어 공격 방향으로 **90° 단위로만** 돈다 (원칙 0). 날 길이는 기사(12~16px)에 맞춰 칼 15~18, 대검 21~24, 단검 9~11px. 날만 밝은 등급 색.
- 쉬는 자세(대기·이동, 14단계 [7]): `weapons_rest/<무기id>.png` 32×32, 쥐는 점 (8, 23), 칼끝이 오른쪽 위 45도의 1:1 대각선(직각 규칙의 예외, 계단 없음). 곧은 그림에서 자동으로 만든다(`gear.py rest_weapon`). 게임은 손이 왼쪽이면 좌우만 뒤집는다. 활은 없음(세로 그대로)
- 무기 아이콘 `icons/<무기id>.png` 은 같은 그림을 열 건너뛰기로 줄여 90° 세운 것 (`tools/art/gear.py`).

## 3. 아이콘 (16×16)
| 종류 | 경로 |
|---|---|
| 아이템(무기·방어구·소모품·재료) | `assets/sprites/icons/<아이템id>.png` |
| 스킬 | `assets/sprites/skills/<스킬id>.png` (무기군 바탕색 + 동작 유형 무늬) |
| 스킬서 | `icons/book_<old\|trainee\|master\|meridian\|chrono>.png` |
| 행동·창 단축키 | `icons/action_<attack\|dash\|interact\|parry\|menu\|minimap\|win_*>.png` |

## 4. 몬스터
경로: `assets/sprites/enemies/<시트 이름>.png` (`data/monsters.json` 의 `sheet`) — 프레임 32×32, 발밑이 (16, 30).
가로 4칸 × 세로 5줄: 대기(4) / 이동(4) / 예고(2) / 공격(3) / 피격(1). 오른쪽을 보게 그리고 왼쪽은 뒤집는다.

## 5. 지형 타일 (16×16, `tools/art/ground.py`)
| 파일 | 크기 | 설명 |
|---|---|---|
| `tiles/grass.png` | 64×16 | 풀 바탕 4가지 (거의 한 색) |
| `tiles/wang_<meadow\|dirt\|stone\|water\|rim\|face\|void>.png` | 256×64 | 코너 오토타일. 가로 = 마스크 0~15 (왼위 1, 오위 2, 오아래 4, 왼아래 8), **세로 = 변형 4**. 마스크 0 칸은 비움. meadow 숲 바닥, dirt 흙길, stone 돌바닥, water 빛나는 물, **rim 높은 땅 윗면, face 절벽 옆면, void 낭떠러지** |

경계는 칸을 네 사분면으로 나누고 사분면 경계선을 구간마다 정수만큼 밀어 **직선으로 달리다 직각으로 꺾이게** 한다 (칸 가장자리 2px 는 밀지 않아 이음매가 맞는다). 지형 판정·높이·계단은 `tools/zone_builder.gd` (칸 코드 0 숲 1 풀 2 흙 3 돌 4 물 5 절벽 6 높은 땅 7 낭떠러지 8 계단).

## 5-1. 자연물·오브젝트 (6단계)
| 경로 | 내용 |
|---|---|
| `nature/tree_<round\|tall\|small>_<변형 0~3>_<s\|m\|l>_<색 0~5>.png` | 나무 216장 (`trees.py`, 8단계 직사각형 잎). 밑동 가운데가 그림 아래 3px 위. 바닥 그림자 직사각형 `nature/tree_shadows.json` |
| `nature/bush_<low\|fern\|flower\|big\|thicket>_<변형 0~3>_<색 0~2>.png` | 덤불 60장 (`flora.py`). big·thicket 은 막고 나머지는 지나감(스치면 1px 흔들림) |
| `nature/grass_<0~5>`, `tuft_<0~3>`, `flower_<pink\|white\|blue>_<0~2>`, `mushroom_<0~3>`(2·3 빛남), `glowplant_<0~3>`, `rock_<s\|m\|l>_<0~2>_<이끼 0/1>`, `pebble_<0~3>`, `leaves_<0~3>` | 풀숲(수직 막대), 꽃, 버섯, 빛나는 식물, 바위, 자갈, 낙엽 |
| `props/ruin_wall_<0~3>`, `pillar_<0~3>`, `arch_<0/1>`, `statue_aurelian`, `statue_head_<0/1>`, `block_<0~2>`, `rubble_<0~2>` | 웅장한 크기의 메리디안 유적 (`giants.py`, 7단계 [8]) |
| `props/giant_statue_fallen`, `giant_gate`, `giant_tower`, `giant_buried`, `chronolith_broken`, `chrono_shard_<0~3>` | 거대 유적(캐릭터의 7~17배)·크로놀리스(19배, 300px) (`giants.py`) |
| `props/ruin_house_<0~3>`, `pillar_fallen_<0/1>`, `relic_<0/1>` | 돌 폐허 (`ruins.py`) |
| `props/statue_aurelian`, `statue_head_<0/1>`, `fountain_dry`, `well`, `chronolith_broken`, `windmill_ruin` | 석상·분수·우물·크로놀리스·부서진 풍차 |
| `props/stone_table`, `swing_frame` + `swing_seat`, `laundry_posts` + `cloth_<0~2>`, `fence_broken_<0~2>`, `stairs_<0/1>` | 기억의 장면, 부서진 울타리, 계단(바닥 장식) |
| `props/crystal_<0~3>`, `device_<0/1>`, `torch_wall_<0/1>`, `brazier`, `lantern_<off\|on>` | 광원 |
| `props/workbench`, `storage`, `chest_<closed\|open>`, `sword_in_ground` | 상호작용 물체 |
| `ui/panel`, `tip`, `btn_*`, `slot`, `slot_rim`, `bar`, `divider`, `gem`, `gem_big`, `cursor`, `cursor_attack` | UI 9-슬라이스·커서 (`ui.py`, `docs/ART_STYLE.md` 8장) |

오브젝트의 충돌·흔들림·그림자·광원·소리·부속 규칙은 `data/props.json`. 모든 그림은 `python3 tools/art/build_all.py` 로 다시 만들고, `python3 tools/art/check_ortho.py` 로 원칙 0(1px 대각 계단)을 점검한다.

## 5-2. 소리
모든 소리는 외부 음원 없이 이 저장소의 스크립트가 합성한다 → 출처: 프로젝트 자체 제작, 라이선스: 이 프로젝트 소유(외부 배포 시 CC0 로 둬도 문제없음). 22050Hz 모노 16비트 WAV, 가져올 때 QOA 압축.
반복 소리(`bgm_* amb_* lyr_* src_*`)는 끝이 시작에 섞여 있어 이음매가 없고 가져오기 설정 `edit/loop_mode=2`(정방향 반복), 한 번 소리는 `0`.

| 파일 | 만드는 곳 | 쓰임 |
|---|---|---|
| `bgm_<meadow\|village>_<day\|night>` | `tools/audio/make_music.py` | 배경음: 초원 낮(72 BPM, D장조, 하프·피아노·현) / 초원 밤(60) / 마을 낮(66, A단조, 피아노 화음·하프) / 마을 밤(58, 아주 성김). 잔향 꼬리를 앞으로 접어 이음매 없음 |
| `bgm_*_combat` | `make_music.py` | 전투 층: 같은 템포·길이의 낮은 북(1·3박, 약하게) + 현악 저음 8분음. 본곡과 같은 위치에서 함께 돌고 전투 때만 들린다 |
| `amb_meadow`, `amb_village` | `make_audio.py` | 구역 바탕 환경음 (바람·벌레 / 바람·그네 삐걱임) |
| `lyr_birds` `lyr_crickets` `lyr_rain` `lyr_wind` | `tools/audio/make_sfx.py` | 환경음 층: 시간대·날씨 표(`data/graphics.json sound.layers`)로 섞임 |
| `src_stream` `src_windmill` `src_hum` `src_fire` | `make_sfx.py` | 위치 소리(거리·좌우): 시냇물(물 칸 묶음마다), 풍차, 크로놀리스 울림, 켜진 등불 불 |
| `step_<dirt\|grass\|stone\|water>_<0~2>` | `make_sfx.py` | 발소리 (바닥별 3변형, 높낮이 무작위) |
| `ui_hover` `ui_click` `ui_open` `ui_close` `ui_ready` `ui_levelup` `ui_pickup` | `make_sfx.py` | UI 효과음 |

**배경음 요구사항** (실제 작곡·CC0 곡으로 바꿀 때): 58~80 BPM, 피아노·하프·부드러운 현·패드 중심, 여백이 많고 쓸쓸하지만 따뜻하게, 빠른 리듬·강한 드럼 금지. 구역마다 낮·밤 두 곡(밤이 더 느리고 조용하게), 같은 길이의 `_combat` 층(템포를 올리지 않고 낮은 타악기·현악만), 반복 이음매 없게. 나머지 구역(3·5~15)의 곡은 아직 없다 — 지금은 초원·마을 곡을 돌려 쓴다.

**나중에 실제 녹음·작곡 음원으로 바꿀 자리** (같은 파일 이름으로 넣으면 그대로 쓰인다):
- 폭포(`src_waterfall`, 12. 안개 폭포), 강(`src_river`, 10. 은빛 강), 동굴 물방울(`src_drip`, 13. 폭포 뒤 동굴) — 거리 표 `sound.sources` 에 줄만 추가
- 무기군별 타격음(GDD 5-6), 몬스터 소리, 스킬 시전음 — 아직 없음
- CC0 음원을 쓸 때는 이 표에 출처 URL·작성자·라이선스를 적는다

## 6. 글꼴
`assets/fonts/Galmuri11.ttf`, `Galmuri9.ttf` — Galmuri (SIL OFL 1.1, `assets/fonts/OFL.md`). 한글 비트맵 픽셀 폰트 (GDD 12-1).
