# 크로놀리스 (CHRONOLITH) — 작업 안내

탑뷰 2D 픽셀 액션 RPG. Godot 4.3, GDScript, 내부 해상도 640×360(정수배 확대, nearest), 60fps, GL Compatibility 렌더러(웹 내보내기용).

## 먼저 읽을 것
0. `docs/reference/trees/tree_target.png` — 7단계 형태 기준 이미지 (상자 잎·직각 가지 나무). **아직 저장소에 없음** (대화로만 받음) — 올려 두면 이 경로. 관찰 내용은 `docs/ART_STYLE.md` 4장
1. `docs/GDD.md` — 기획서 텍스트 사본. 수치가 애매하면 원본 `docs/GDD.pdf` 가 기준이다.
2. `docs/PROGRESS.md` — 단계별 진행, **기획서에 없어서 정한 값(decided)**, 기획서와 다르게 한 부분, 남은 문제.
3. `docs/ASSETS.md` — 스프라이트 규격과 교체 규칙.
4. `docs/ART_STYLE.md` — 아트 스타일 가이드(Hyper Light Drifter 방향), 푸른빛 팔레트 43색, 도트 규칙. 그래픽은 `tools/art/` 스크립트로 만든다.
5. `docs/CONTROLS.md` — PC(키보드)·모바일 조작. 입력은 `Controls` 가 이동·조준 방향으로 바꿔 Player 에 준다.
6. `docs/WORLD.md` — 오픈월드 구조(15단계~): 대륙·지역·청크, 좌표, 스트리밍, 지역 데이터 폴더, 경계, 새 지역 추가 절차.

## 규칙
- **기획서 수치는 임의로 바꾸지 않는다.** 바꿔야 하면 이유를 `docs/PROGRESS.md` 에 적는다.
- 기획서에 없는 판단은 분위기에 맞게 정하고 `docs/PROGRESS.md` 의 "정한 값" 표에 기록한다. 데이터 파일에는 `(decided)` 주석을 남긴다.
- **수치는 코드에 쓰지 않는다.** 조작감·공식·계수는 `data/balance.json`, 무기군 특성은 `data/weapon_classes.json`, 무기·스킬·아이템은 각 json. 코드는 `Data.bal("control.dash.speed")` 처럼 꺼내 쓴다.
- 게임 로직과 화면 표시를 분리한다 (`PlayerData` 는 노드가 아닌 순수 데이터).
- 모든 플레이어 피해는 `Player.deal()` → `Combatant.take_hit()` → `Combat.compute()` 를 지난다.
- 시간은 `delta` 대신 `Clock.dt(delta, is_player)` (히트스톱·저스트 회피 슬로우·시간 정지 반영).
- 주석·커밋 메시지·문서는 한국어.
- 작업은 작은 단위로 나눠 단위마다 커밋한다.

## 폴더
```
autoload/      전역: Data(데이터 로더·검증) Text Settings Gfx(품질·화면 효과 켜고 끄기, 렌더링 구조) InputManager(키 배치·선입력) Controls(키보드/모바일 입력→이동·조준) Clock DayNight Game Fx DebugConsole Audio(버스·배경음·환경음 층·위치 소리) Transition(화면 전환)
data/          balance, weapon_classes, grades, weapons(54), skills(54), status_effects, items, monsters, text_ko, graphics(품질 프리셋·광원·공기·날씨·카메라·소리 값), luts(색보정 LUT 값), world(대륙·지역 링·낮밤·재생성)
data/structures/<이름>.json  구조물 설계도 (부품 목록, 손으로 고침 → tools/art/kit.py 가 조립, 규칙은 ART_STYLE 10장)
data/structures/props/<이름>.json  옛 폐허 소품(pillar·ruin_wall·statue_head …)의 키트 설계도 → 같은 이름 props/<이름>.png (충돌 규칙은 data/props.json)
data/regions/<지역id>/  region.json(장소·경계·기본 분위기) layout.json(지형·오브젝트 배치 명령) — 지역 하나 = 폴더 하나
scripts/core/  PlayerData(스탯·인벤토리·스킬), Items(아이템 인스턴스·옵션·툴팁), SpriteFactory(그래픽 공급·임시 도트), FxLayer, Ortho(원·호·대각선을 계단으로 그리는 공용 도구)
scripts/combat/ HitInfo, Combat(피해 공식·판정 도형), Combatant, StatusSet, Projectile, Zone
scripts/player/ Player(상태 머신·방어·기력·고유 효과), PlayerAttacks(콤보·차지·대시 공격), LayeredCharacter(레이어 스프라이트)
scripts/skills/ SkillExecutor(시전 조건·공용 연출), SkillRun(동작 유형 28종), GhostActor(크로노 '잔상')
scripts/enemies/ Enemy(허수아비·테스트 몬스터 AI), EnemyTelegraph(바닥 공격 예고)
scripts/world/ World(오픈월드 대륙: GameZone 을 이어받아 칸 질의·청크 스트리밍·장소·탐험·몬스터 상태), WorldManager(Game.wm: 시작·순간이동·빠른 이동·부활·저장), Chunk(청크 장면 뿌리), RegionDef·RegionMap(지역 정의·지도), WorldDebug(청크·지역 경계 표시), TestZone(1단계 시험 구역, 디버그 `testzone`), ZoneGround, GameCamera, LootDrop
scripts/zones/ GameZone(칸 질의·연출층·원경 층의 바탕), Prop(편집 가능한 오브젝트), SunShadows(해 그림자 층: 물체 실루엣을 셰이더로 바닥에 비춤, 월드에 CanvasGroup 하나), FarLayer(낭떠러지 너머 원경, 경계 너머 실루엣 띠), Waterfall(폭포), GlowStream(빛나는 강), ChronoFragment(크로놀리스 조각), Mural(벽화), StepPlates(발판 퍼즐), ShortcutGate(지름길 덩굴 문·돌다리), PlazaCrystal(아르데아 광장의 떠 있는 팔면체 크리스탈), RestLantern(쉼터 = 빠른 이동 지점), Workbench, StorageBox, TreasureChest, SwordPickup, MonsterSpawner(칸마다 처치 시각·HP 기억), KeyHint, Butterfly
scripts/fx/    WorldLighting(낮밤 환경광·햇빛·그림자·점광원 예산·숲 그늘·후처리·LUT·입자), GlowLight(겹 광원), Weather(날씨), Wading(물에 잠김), Footsteps, ChronolithAura, Fireflies(흩어지는 반딧불)
scenes/regions/<지역id>/  청크 장면 chunk_<x>_<y>.scn + region_map.res (tools/build_world 가 생성, 에디터에서 열 수 있지만 다시 돌리면 덮어씀)
assets/        sprites(생성 PNG + _n 노멀맵), tiles(타일셋), shaders, audio, fonts
tools/art/     도트 생성 (python3 tools/art/build_all.py). lib(상자 box·직교 도형·destair) palette(54색) ground(타일·지형) trees(상자 나무) flora(덤불·풀·바위) stone(유적 공용 밝은 돌·벽돌 줄) ruins(폐허·소품·광원) giants(거대 유적·크로놀리스) village(아르데아 유적 건물·광장 크리스탈) kit(구조물 부품 키트: data/structures 설계도 → structures/st_*) character(사각형 기사·hands.json) gear(무기·아이콘) monsters(몬스터 시트: 일반·정예·중간보스) ui(UI 틀) luts. 점검: check_ortho.py, 나무 비교 시트: tree_sheet.py, 전수 조사 모음 그림: audit_sheet.py <폴더> (결과 표 docs/ASSET_AUDIT.md)
tools/audio/   소리 합성: make_audio(구역 바탕음) make_sfx(효과음·환경음 층·UI) make_music(배경음·전투 층). 모두 자체 합성
tools/layouts/<지역>.py  layout.json 생성 스크립트
tools/build_world.tscn  지역 → 청크 생성 (godot --headless --path . res://tools/build_world.tscn [-- 지역id]), ZoneBuilder(지형·오브젝트 생성 도우미)
scripts/ui/    UIRoot, HUD, TouchControls(모바일 버튼·조이스틱·배치 편집), GameWindow(드래그·위치 저장, 모바일 큰 패널), SlotBox(탭·길게 누르기), 각 창, SkillbookPicker, PauseMenu, UITheme
scripts/player/pathing.gd  길찾기 격자 (7단계부터 시험 도구: 길이 이어지는지 확인)
tools/fonts/   글꼴 서브셋 (python3 tools/fonts/subset_fonts.py)
tests/         run_tests(자동 테스트), walk_check(동선 점검: 키보드·조이스틱으로 장소 순서대로 걸어 걸림 찾기), world_overview(지역 전체 지도 그림), screenshots·world_shots(장소별 낮·밤, `이름@x:y` 지점)·structure_shots(구조물 10종 게임 화면)·control_shots·combo_shots(무기군별 콤보 연속 프레임)·char_shots(화면 캡처), perf(fps 측정)
play/          웹 빌드 결과물 (GitHub Pages 에서 /play/ 로 열림). Godot 가 읽지 않도록 .gdignore 가 있다
```

## 실행·검증
Godot 4.3 실행 파일을 `godot` 라고 할 때:
```bash
godot --path .                                         # 게임 실행
godot --headless --path . res://tests/run_tests.tscn   # 자동 테스트 (끝에 "결과: N 통과, 0 실패")
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 640x360 res://tests/screenshots.tscn -- /tmp/shots   # 화면 캡처
godot --headless --export-release "Web" play/index.html  # 웹 빌드 (내보내기 템플릿 4.3 필요)
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/world_shots.tscn -- <폴더> [장소id,…|all] [day,night]   # 장소 캡처
godot --headless --path . res://tools/build_world.tscn   # 지역 데이터 → 청크 장면 (layout.json 을 고친 뒤)
```
새 `class_name` 을 추가했으면 한 번 `godot --headless --import` 로 클래스 목록을 갱신한다.
GDScript 는 `var x := dict.get(...)` 처럼 타입을 알 수 없는 값에 `:=` 를 쓰면 오류가 난다. `=` 를 쓴다.

## 조작을 고칠 때
- 새 입력은 `InputManager.virtual_press/release/tap(기능)` 으로 넣으면 선입력 버퍼·누르고 있기가 그대로 된다.
- PC 는 키보드 조작(바라보는 방향으로 공격·스킬). 머리 없는 테스트는 `Input.action_press("move_right")` 나 `InputManager.virtual_tap("attack")`, 바라보는 방향(`player.facing`) 설정, 또는 모바일 모드(가까운 적 자동 조준)로 한다. 길이 이어지는지는 `Pathing`(시험 도구)으로 확인한다.
- 새 글자(예: 문구)를 넣었으면 `python3 tools/fonts/subset_fonts.py` 를 다시 돌린다 (안 그러면 그 글자가 안 보일 수 있다).

## 그래픽·구역을 고칠 때
- 그림은 PNG 를 직접 고치지 말고 `tools/art/*.py` 를 고쳐 다시 만든다. 팔레트 밖 색은 생성 단계에서 오류가 난다.
- 유적 구조물은 무작위 상자로 만들지 않는다: `data/structures/<이름>.json` 설계도에 부품(기단·기둥·윗돌·벽·아치 …)을 적고 `kit.py` 로 조립, 게임에서는 Prop kind `st_<이름>`. 규칙은 `docs/ART_STYLE.md` 10장.
- `assets/sprites/props/giant_gate.png` 는 사용자가 올린 그림이다. 생성 스크립트로 덮어쓰지 않는다.
- **원칙 0 (직선·직각)**: 모든 선은 수평·수직, 1px 대각 계단 금지. 월드 스프라이트는 돌리지 않고 정수 픽셀에 놓는다. 원·호·선은 `Ortho`, 파티클은 1~3px 정사각형. 그림을 바꾸면 `python3 tools/art/check_ortho.py` 로 점검.
- 15단계부터 오픈월드: 구역·포탈은 없다. 지역(예: forest_of_prosperity) 안의 장소 id: awakening(깨어난 풀밭) · wind_meadow(바람 초원) · ardea(아르데아 유적) … (`data/regions/<지역>/region.json places`).
- 지역 배치는 `data/regions/<지역>/layout.json` 의 명령으로 정한다 (코드에 지역 이름 없음). 번영의 숲은 생성 스크립트 `python3 tools/layouts/forest_of_prosperity.py` 가 layout.json 을 쓴다 (고칠 때는 스크립트를 고친다). 땅·길·물·높은 땅은 `ZoneBuilder` 의 직교 함수(area/rect/path/plateau/stairs)로만. 오브젝트 명령(prop 등)은 **길 위 배치 금지 규칙**(`placement_ok`)이 자동으로 걸린다. 입구는 `keep_clear` 로 비운다. **다시 돌리면 그 지역의 청크 장면을 덮어쓴다.**
- 경계 막힘(region.json barriers)의 `open` 을 true 로 바꾸고 다시 만들면 길이 열린다. 자세한 것은 `docs/WORLD.md`.

## 화면 효과를 고칠 때
- 효과는 `Gfx.on("키")`·`Gfx.num("키")` 로 켜짐·세기를 읽는다. 키는 `data/graphics.json presets` 에 품질별로 넣고, 설정 `graphics/fx_<키>` 가 'auto' 가 아니면 그 값이 이긴다.
- 전체 화면 효과는 새 노드를 만들지 말고 `assets/shaders/post.gdshader` 에 세기 uniform 으로 더한다 (한 패스). 1.3 넘는 색만 블룸이 걸린다.
- 성능: `godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/perf.tscn -- <구역> <품질> [프레임] [fx_키=값 …]`

## 디버그
게임 안에서 `` ` `` 또는 `F1` → 디버그 콘솔. `help` 로 명령 목록 (level, give, book, learn, god, hitbox, spawn, chrono, quality, weather, fx, cine, tp, places, where, chunks, regions, save, newgame, testzone …).
- 저장: `user://save.dat` (쉼터에서 쉴 때·60초마다·종료할 때). 새로 시작은 콘솔 `newgame` 또는 실행 인자 `-- --new`. 테스트는 `WorldManager.no_save = true`.
