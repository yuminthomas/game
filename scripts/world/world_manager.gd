class_name WorldManager
extends Node
## 15단계 오픈월드 관리 (예전 ZoneManager 를 대신함, Game.wm): 대륙(World)·플레이어·카메라를 만들고,
## 빠른 이동(쉼터 등불·복구한 크로놀리스끼리 순간이동), 죽었을 때 부활, 장소가 바뀔 때 이름·음악·분위기, 저장·불러오기.

signal place_changed(place: Dictionary)
signal ready_world

var world: World
var player: Player
var camera: GameCamera
var busy := false
var current_place := {}

const SAVE_PATH := "user://save.dat"
## 자동 테스트·화면 캡처: 저장을 읽지도 쓰지도 않는다
static var no_save := false
const PD_FIELDS := ["level", "exp", "stat_points", "stats", "free_reset_used", "potion_charges", "potion_max", "potion_upgraded", "appearance",
	"inv_equip", "inv_consume", "inv_material", "inv_books", "equipment", "cores", "skills", "slots", "mastery", "flags", "name", "respawn", "storage"]

func _ready() -> void:
	Game.wm = self

func cfg() -> Dictionary:
	return Data.raw.world

## 처음 시작: 저장이 있으면 이어서 (load_save=true), 아니면 시작 지점
func start(load_save := true) -> void:
	clear()
	Clock.reset()
	var save := read_save() if (load_save and not no_save) else {}
	world = World.new()
	world.name = "World"
	get_parent().add_child(world)
	get_parent().move_child(world, 0)
	Game.world = world
	player = Player.new()
	Game.player = player
	if not save.is_empty(): _apply_save(save)
	var pos: Vector2 = save.get("player_pos", start_position())
	world.entities.add_child(player)
	player.global_position = pos
	player.spawn_point = start_position()
	if save.has("hp"): player.hp = clampf(float(save.hp), 1.0, player.max_hp)
	for k in ["stats", "inventory", "equipment", "skills"]: Game.data.changed.emit(k)
	world.load_around(pos)
	world.place_changed.connect(_on_place)
	world.region_changed.connect(_on_region)
	camera = GameCamera.new()
	camera.name = "Camera"
	camera.target = player
	camera.limit_rect = world.bounds()      # 대륙 가장자리(만든 지역들의 경계 상자)에서만 멈춘다
	world.add_child(camera)
	camera.make_current()
	camera.enter_zoom.call_deferred()
	ready_world.emit()

## 지금 월드(또는 시험 구역)를 지운다
var test_zone: Node2D
func clear() -> void:
	for e in get_tree().get_nodes_in_group("enemy"): e.remove_from_group("enemy")
	for n in [world, test_zone]:
		if n and is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.queue_free()
	world = null; test_zone = null; player = null; camera = null
	current_place = {}

## 1단계 시험 구역 (디버그 testzone, 자동 테스트): 오픈월드를 내리고 허수아비·시험 몬스터가 있는 작은 풀밭을 연다
func start_test() -> void:
	clear()
	Clock.reset()
	test_zone = TestZone.new()
	test_zone.name = "TestZone"
	get_parent().add_child(test_zone)
	get_parent().move_child(test_zone, 0)
	player = test_zone.player
	ready_world.emit()

func start_position() -> Vector2:
	var s: Dictionary = cfg().start
	var r: RegionDef = world.region_by_id.get(s.region)
	if r and r.map and r.map.index.get("markers", {}).has(s.marker):
		return Vector2(r.origin_cell(world.CH)) * 16 + r.map.index.markers[s.marker]
	return world.bounds().get_center()

func _on_place(pl: Dictionary) -> void:
	current_place = pl
	place_changed.emit(pl)
	if pl.is_empty(): return
	var music = world.pv(pl, "music", {})
	Audio.play_zone(music, world.pv(pl, "ambience", ""), world.pv(pl, "reverb", {}))
	if Game.ui and Game.ui.hud: Game.ui.hud.on_place_changed(pl.def.name)

func _on_region(r: RegionDef) -> void:
	Game.data.region_requirement = int(r.def.get("chronoforce", 0))     # 요구 크로노포스는 지역 단위 (진입은 막지 않음)
	Game.data.changed.emit("stats")

# ---------------------------------------------------------------- 순간이동·빠른 이동
## 빛으로 덮었다가 새 자리에서 걷힌다 (둘레 청크는 덮인 동안 바로 불러온다)
func teleport(pos: Vector2, fade := true) -> void:
	if busy: return
	busy = true
	if fade: await Transition.light_out()
	player.global_position = pos
	player.velocity = Vector2.ZERO
	world.load_around(pos)
	if camera: camera.reset_smoothing_snap()
	await get_tree().process_frame
	if fade: await Transition.light_in()
	busy = false

## 빠른 이동 지점 목록 [{id, name, pos(세계), kind, region, open}]
func fast_travel_points() -> Array:
	var out := []
	for r in world.regions:
		if not r.built or r.map == null: continue
		for f in r.map.index.get("fast_travel", []):
			var key: String = ("lantern_" if f.kind == "lantern" else "chronolith_") + f.id
			out.append({"id": f.id, "name": f.name, "kind": f.kind, "region": r.id,
				"pos": Vector2(r.origin_cell(world.CH)) * 16 + Vector2(f.pos), "open": Game.data.flags.get(key, false)})
	return out

## 빠른 이동은 켠 지점 곁(fast_travel_reach px)에서만 떠날 수 있다
func can_fast_travel() -> bool:
	if player == null: return false
	for f in fast_travel_points():
		if f.open and f.pos.distance_to(player.global_position) <= float(cfg().get("fast_travel_reach", 64)): return true
	return false

func fast_travel(id: String, force := false) -> void:
	if not force and not can_fast_travel():
		Game.notify("빠른 이동은 켜 둔 쉼터 곁에서만 할 수 있다", Color(1, 0.8, 0.6))
		return
	for f in fast_travel_points():
		if f.id == id and f.open:
			teleport(f.pos + Vector2(0, 16))
			return

# ---------------------------------------------------------------- 죽음
## 마지막으로 쉰 쉼터 등불 (없으면 시작 지점)
func respawn_player() -> void:
	if world == null:
		if player: player.global_position = player.spawn_point
		if Transition.covered: Transition.light_in.call_deferred(0.9)
		return
	var r: Dictionary = Game.data.respawn
	var pos: Vector2 = r.get("pos", start_position())
	if Transition.covered:
		player.global_position = pos
		world.load_around(pos)
		if camera: camera.reset_smoothing_snap()
		Transition.light_in.call_deferred(0.9)
	else:
		teleport(pos)

# ---------------------------------------------------------------- 저장
func save_game() -> bool:
	if world == null or player == null or no_save: return false
	var pd := {}
	for k in PD_FIELDS: pd[k] = Game.data.get(k)
	var d := {"version": 1, "player_pos": player.global_position, "hp": player.hp, "pd": pd,
		"world": world.save_state(), "time": DayNight.time, "weather": Game.weather.kind if Game.weather else "clear"}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null: return false
	f.store_string(var_to_str(d))
	return true

func read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH): return {}
	var v = str_to_var(FileAccess.get_file_as_string(SAVE_PATH))
	return v if v is Dictionary else {}

func _apply_save(d: Dictionary) -> void:
	for k in d.get("pd", {}):
		if k in PD_FIELDS: Game.data.set(k, d.pd[k])
	world.load_state(d.get("world", {}))
	if d.has("time"): DayNight.time = float(d.time)

static func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

## 자동 저장 (쉼터에서 쉴 때, 종료할 때, 일정 시간마다)
var _auto := 0.0
func _process(delta: float) -> void:
	if world == null: return
	_auto += delta
	if _auto >= float(cfg().get("autosave", 60.0)):
		_auto = 0.0
		save_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: save_game()
