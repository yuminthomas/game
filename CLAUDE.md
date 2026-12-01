# 크로놀리스 (CHRONOLITH) — 작업 안내

탑뷰 2D 픽셀 액션 RPG. Godot 4.3, GDScript, 내부 해상도 640×360(정수배 확대, nearest), 60fps, GL Compatibility 렌더러(웹 내보내기용).

## 먼저 읽을 것
0. `docs/reference/trees/tree_target.png` — 7단계 형태 기준 이미지 (상자 잎·직각 가지 나무). **아직 저장소에 없음** (대화로만 받음) — 올려 두면 이 경로. 관찰 내용은 `docs/ART_STYLE.md` 4장
1. `docs/GDD.md` — 기획서 텍스트 사본. 수치가 애매하면 원본 `docs/GDD.pdf` 가 기준이다.
2. `docs/PROGRESS.md` — 단계별 진행, **기획서에 없어서 정한 값(decided)**, 기획서와 다르게 한 부분, 남은 문제.
3. `docs/ASSETS.md` — 스프라이트 규격과 교체 규칙.
4. `docs/ART_STYLE.md` — 아트 스타일 가이드(Hyper Light Drifter 방향), 푸른빛 팔레트 43색, 도트 규칙. 그래픽은 `tools/art/` 스크립트로 만든다.
5. `docs/CONTROLS.md` — PC(키보드)·모바일 조작. 입력은 `Controls` 가 이동·조준 방향으로 바꿔 Player 에 준다.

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
data/          balance, weapon_classes, grades, weapons(54), skills(54), status_effects, items, monsters, text_ko, graphics(품질 프리셋·광원·공기·날씨·카메라·소리 값), luts(색보정 LUT 값)
scripts/core/  PlayerData(스탯·인벤토리·스킬), Items(아이템 인스턴스·옵션·툴팁), SpriteFactory(그래픽 공급·임시 도트), FxLayer, Ortho(원·호·대각선을 계단으로 그리는 공용 도구)
scripts/combat/ HitInfo, Combat(피해 공식·판정 도형), Combatant, StatusSet, Projectile, Zone
scripts/player/ Player(상태 머신·방어·기력·고유 효과), PlayerAttacks(콤보·차지·대시 공격), LayeredCharacter(레이어 스프라이트)
scripts/skills/ SkillExecutor(시전 조건·공용 연출), SkillRun(동작 유형 28종), GhostActor(크로노 '잔상')
scripts/enemies/ Enemy(허수아비·테스트 몬스터 AI), EnemyTelegraph(바닥 공격 예고)
scripts/world/ TestZone(1단계 테스트 구역, 디버그 `zone test`), ZoneGround, GameCamera, LootDrop
scripts/zones/ GameZone(구역 장면 뿌리, 연출층·원경 층을 만듦), ZoneManager(이동·페이드·미리 불러오기), Prop(편집 가능한 오브젝트), SunShadows(해 그림자 층: 물체 실루엣을 셰이더로 바닥에 비춤, 구역마다 CanvasGroup 하나), FarLayer(낭떠러지 너머 원경), Portal(돌 문틀 + 빛의 막, G 로 이동), PlazaCrystal(아르데아 광장의 떠 있는 팔면체 크리스탈), RestLantern, Workbench, StorageBox, TreasureChest, SwordPickup, MonsterSpawner, KeyHint, Butterfly
scripts/fx/    WorldLighting(낮밤 환경광·햇빛·그림자·점광원 예산·숲 그늘·후처리·LUT·입자), GlowLight(겹 광원), Weather(날씨), Wading(물에 잠김), Footsteps, ChronolithAura, Fireflies(흩어지는 반딧불)
scenes/zones/  구역 장면 (tools/build_zones 가 생성, 에디터에서 편집 가능)
assets/        sprites(생성 PNG + _n 노멀맵), tiles(타일셋), shaders, audio, fonts
tools/art/     도트 생성 (python3 tools/art/build_all.py). lib(상자 box·직교 도형·destair) palette(54색) ground(타일·지형) trees(상자 나무) flora(덤불·풀·바위) stone(유적 공용 밝은 돌·벽돌 줄) ruins(폐허·소품·광원) giants(거대 유적·크로놀리스) village(아르데아 유적 건물·광장 크리스탈) character(사각형 기사·hands.json) gear(무기·아이콘·몬스터) ui(UI 틀) luts. 점검: check_ortho.py, 나무 비교 시트: tree_sheet.py
tools/audio/   소리 합성: make_audio(구역 바탕음) make_sfx(효과음·환경음 층·UI) make_music(배경음·전투 층). 모두 자체 합성
tools/build_zones.tscn  구역 장면 생성 (godot --headless --path . res://tools/build_zones.tscn [-- 구역id])
scripts/ui/    UIRoot, HUD, TouchControls(모바일 버튼·조이스틱·배치 편집), GameWindow(드래그·위치 저장, 모바일 큰 패널), SlotBox(탭·길게 누르기), 각 창, SkillbookPicker, PauseMenu, UITheme
scripts/player/pathing.gd  길찾기 격자 (7단계부터 시험 도구: 길이 이어지는지 확인)
tools/fonts/   글꼴 서브셋 (python3 tools/fonts/subset_fonts.py)
tests/         run_tests(자동 테스트), screenshots·zone_shots·zone_overview(구역 전체 지도)·control_shots·atmo_shots(분위기·UI 전후 비교)·combo_shots(무기군별 콤보 연속 프레임)·giant_shots(거대 유적과 캐릭터)·time_shots(깨어난 풀밭 아침·낮·저녁·밤과 북쪽 유적)·fix_shots(11단계 전/후: 바닥·경계·그림자·예고·포탈)·fix12_shots(12단계 전/후: 숲 빛줄기·흙길·물가·아르데아 광장 낮·밤·건물, SHOTS=이름,… 로 일부만)(화면 캡처), perf(fps 측정)
play/          웹 빌드 결과물 (GitHub Pages 에서 /play/ 로 열림). Godot 가 읽지 않도록 .gdignore 가 있다
```

## 실행·검증
Godot 4.3 실행 파일을 `godot` 라고 할 때:
```bash
godot --path .                                         # 게임 실행
godot --headless --path . res://tests/run_tests.tscn   # 자동 테스트 (끝에 "결과: N 통과, 0 실패")
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 640x360 res://tests/screenshots.tscn -- /tmp/shots   # 화면 캡처
godot --headless --export-release "Web" play/index.html  # 웹 빌드 (내보내기 템플릿 4.3 필요)
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 640x360 res://tests/zone_shots.tscn -- docs/screenshots   # 구역 낮·노을·밤 캡처
```
새 `class_name` 을 추가했으면 한 번 `godot --headless --import` 로 클래스 목록을 갱신한다.
GDScript 는 `var x := dict.get(...)` 처럼 타입을 알 수 없는 값에 `:=` 를 쓰면 오류가 난다. `=` 를 쓴다.

## 조작을 고칠 때
- 새 입력은 `InputManager.virtual_press/release/tap(기능)` 으로 넣으면 선입력 버퍼·누르고 있기가 그대로 된다.
- PC 는 키보드 조작(바라보는 방향으로 공격·스킬). 머리 없는 테스트는 `Input.action_press("move_right")` 나 `InputManager.virtual_tap("attack")`, 바라보는 방향(`player.facing`) 설정, 또는 모바일 모드(가까운 적 자동 조준)로 한다. 길이 이어지는지는 `Pathing`(시험 도구)으로 확인한다.
- 새 글자(예: 문구)를 넣었으면 `python3 tools/fonts/subset_fonts.py` 를 다시 돌린다 (안 그러면 그 글자가 안 보일 수 있다).

## 그래픽·구역을 고칠 때
- 그림은 PNG 를 직접 고치지 말고 `tools/art/*.py` 를 고쳐 다시 만든다. 팔레트 밖 색은 생성 단계에서 오류가 난다.
- **원칙 0 (직선·직각)**: 모든 선은 수평·수직, 1px 대각 계단 금지. 월드 스프라이트는 돌리지 않고 정수 픽셀에 놓는다. 원·호·선은 `Ortho`, 파티클은 1~3px 정사각형. 그림을 바꾸면 `python3 tools/art/check_ortho.py` 로 점검.
- 구역 id: awakening(깨어난 풀밭) · wind_meadow(바람 초원) · ardea(아르데아 유적, 12단계 전 이름 라일라 마을·id laila).
- 구역은 `tools/build_zones.gd` 에서 배치를 정한다. 땅·길·물·높은 땅은 `ZoneBuilder` 의 직교 함수(rect/area/path/plateau/stairs)로만 만든다. 오브젝트는 `ZoneBuilder.prop()` 으로 놓으면 **길 위 배치 금지 규칙**(`placement_ok`)이 자동으로 걸린다. 포탈·입구는 `keep_clear` 로 비운다. **다시 돌리면 그 구역 장면을 덮어쓴다.** 에디터에서 손으로 옮긴 구역은 인자로 다른 구역만 지정해 돌린다.

## 화면 효과를 고칠 때
- 효과는 `Gfx.on("키")`·`Gfx.num("키")` 로 켜짐·세기를 읽는다. 키는 `data/graphics.json presets` 에 품질별로 넣고, 설정 `graphics/fx_<키>` 가 'auto' 가 아니면 그 값이 이긴다.
- 전체 화면 효과는 새 노드를 만들지 말고 `assets/shaders/post.gdshader` 에 세기 uniform 으로 더한다 (한 패스). 1.3 넘는 색만 블룸이 걸린다.
- 성능: `godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/perf.tscn -- <구역> <품질> [프레임] [fx_키=값 …]`

## 디버그
게임 안에서 `` ` `` 또는 `F1` → 디버그 콘솔. `help` 로 명령 목록 (level, give, book, learn, god, hitbox, spawn, chrono, quality, weather, fx, cine …).
