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

## 1. 플레이어 (레이어 캐릭터: 간단한 기사)

경로: `assets/sprites/player/<레이어>/<변형>/<동작>.png`

| 항목 | 규격 |
|---|---|
| 프레임 | 48×48 px |
| 원점 | 프레임 안 (24, 42) = 발밑 중앙. 몸은 약 16×26 px |
| 시트 배치 | 가로 = 프레임 순서, 세로 = 방향 5줄 |
| 방향 줄 순서 | 0 아래, 1 아래대각(오른쪽 아래), 2 옆(오른쪽), 3 위대각(오른쪽 위), 4 위. 왼쪽은 좌우 뒤집기 |

### 레이어 (아래부터 그려지는 순서)
| 레이어 | 변형(variant) | 색 | 설명 |
|---|---|---|---|
| (그림자) | — | 코드 | 발밑 타원 |
| `cape_back` | `default`, `short`, `long` | **회색조** → 망토색으로 물듦 | 뒷망토. 아래·대각·옆 방향에서 보임 |
| `body` | `default` | 원래 색 | 속옷(남색) 몸통과 바지 |
| `feet` | `default` | 은회색 → 신발을 끼면 신발 색을 곱함 | 정강이 갑·장화 |
| `armor` | `default`, `plate` | 은회색 → 갑옷을 입으면 갑옷 색을 곱함 | 판금 몸통 |
| `hands` | `default` | 은회색 → 장갑 색을 곱함 | 건틀릿 |
| `crystal` | `0`~`4` | 원래 색 (청백) | 결정 무늬 5단계 |
| `helmet` | `knight`(기본), `hood`, `helm` | 은회색 | 눈구멍만 뚫린 둥근 투구 (+두건/장식) |
| (무기) | — | — | 아래 2번. 손 위치에 따로 그려져 공격할 때 회전한다 |
| `cape_front` | `default`, `short`, `long` | **회색조** → 망토색 | 앞망토. 위·위대각 방향에서 보임 |

장비를 끼면 해당 레이어에 장비 색을 `modulate` 로 곱한다 (런타임 색이라 팔레트 밖일 수 있다).
GDD 11-3 의 레이어 목록에 장갑·신발 색 반영(GDD 9-2)을 위해 `feet`, `hands` 를 더했다. 기사는 투구로 머리를 덮어 `hair` 레이어는 없다.

### 동작과 프레임 수 (GDD 11-4, 기사 지시에 따라 대기 4·달리기 6·공격 타당 3으로 줄임)
| 동작 파일 | 프레임 | 비고 |
|---|---|---|
| `idle.png` | 4 | 숨쉬기, 망토 흔들림 |
| `run.png` | 6 | |
| `dash.png` | 4 | 잔상 3개는 코드가 청백색 반투명으로 만든다 |
| `guard.png` | 3 | 패링·가드 |
| `hit.png` | 2 | |
| `die.png` | 8 | 프롤로그에서는 거꾸로 재생해 일어난다 |
| `potion.png` | 6 | |
| `interact.png` | 4 | |
| `charge.png` | 4 | |
| `attack_slash.png` | 3 | 한손검·단검 |
| `attack_smash.png` | 3 | 대검 |
| `attack_thrust.png` | 3 | 창 |
| `attack_shoot.png` | 3 | 활 |
| `attack_cast.png` | 3 | 지팡이 |

시트 가로 프레임 수는 그림 너비 ÷ 48 로 읽으므로, 프레임 수를 늘린 그림을 넣어도 코드 수정이 필요 없다.


## 2. 무기
경로: `assets/sprites/weapons/<무기id>.png` (무기 id 는 `data/weapons.json`)
- 40×16 px, **오른쪽을 향하게**, 손잡이 쥐는 점이 (4, 8).
- 이 그림이 캐릭터 손에 붙어 공격 방향으로 회전한다. 같은 그림이 아이콘에도 축소되어 쓰인다 (아이콘을 따로 넣으면 그쪽 우선).

## 3. 아이콘 (16×16)
| 종류 | 경로 |
|---|---|
| 아이템(무기·방어구·소모품·재료) | `assets/sprites/icons/<아이템id>.png` |
| 스킬 | `assets/sprites/skills/<스킬id>.png` |

## 4. 몬스터
경로: `assets/sprites/enemies/<시트 이름>.png` (`data/monsters.json` 의 `sheet`) — 프레임 32×32, 발밑이 (16, 30).
가로 4칸 × 세로 5줄: 대기(4) / 이동(4) / 예고(2) / 공격(3) / 피격(1). 오른쪽을 보게 그리고 왼쪽은 뒤집는다.

## 5. 지형 타일 (16×16)
| 파일 | 크기 | 설명 |
|---|---|---|
| `tiles/grass.png` | 64×16 | 풀 바탕 4가지 |
| `tiles/wang_meadow.png`, `wang_dirt.png`, `wang_stone.png`, `wang_water.png` | 256×32 | 코너 기반 오토타일. 가로 = 마스크 0~15 (왼위 1, 오위 2, 오아래 4, 왼아래 8), 세로 = 변형 2. 마스크 0 칸은 비움 |

오토타일 원리: 칸의 네 꼭짓점이 그 지형인지로 마스크를 만든다. 타일 경계에서는 꼭짓점 값만으로 경계 위치가 정해져 이웃 타일과 이음매 없이 맞는다. 지형 판정과 배치는 `tools/zone_builder.gd`.

## 5-1. 자연물·오브젝트
| 경로 | 내용 |
|---|---|
| `nature/tree_<oak\|round\|pine\|umbrella>_<모양 0~3>_<s\|m\|l>_<색>.png` | 나무 156장 (`tools/art/trees.py`). 색: oak·round 0~3(3 단풍), pine 0~1, umbrella 0~2. 밑동 가운데가 그림 아래 3px 위 |
| `nature/bush_<round_s\|shrub\|flower\|round_l\|hedge>_<변형 0~3>_<색 0~2>.png` | 덤불 60장. round_l·hedge 는 막고 나머지는 지나감(스치면 흔들림) |
| `nature/rock_<0~3>_<이끼 0/1>.png`, `log_<0/1>.png`, `tuft_<0~3>.png`, `flower_<색>_<0~2>.png` | 바위, 쓰러진 나무, 풀, 들꽃 |
| `props/bld_<이름>.png` + `bld_<이름>_roof.png` (+ `_full` 미리보기) | 건물 15종 (`tools/art/buildings.py`). 같은 크기 두 장: 벽(본체)과 지붕(굴뚝 포함). 지붕만 반투명해진다. 발밑 = 그림 아래 3px 위, 벽 가운데 |
| `props/<barrel\|crate\|cart\|woodpile\|bench\|lamp_post\|signpost\|mailbox\|basket\|chicken_coop\|bucket\|haystack\|scarecrow\|fence_v\|flower_pot\|flowerbed\|field\|crop>_*.png` | 마을 소품·밭 (`tools/art/village_props.py`). field·crop 은 바닥 장식 |
| `props/*.png` | 집 2종, 우물, 그네(틀 + 의자), 식탁, 빨래줄(기둥 + 빨래 3), 동상, 쉼터 등불(꺼짐/켜짐), 제작대, 창고, 상자(닫힘/열림), 풍차(몸통 + 날개), 땅에 꽂힌 검, 부서진 크로놀리스 |

오브젝트의 충돌·흔들림·반투명·그림자·부속 애니메이션 규칙은 `data/props.json`.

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
