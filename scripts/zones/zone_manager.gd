class_name ZoneManager
extends Node
## 구역 불러오기/해제, 빛의 통로 이동(페이드 0.4초), 인접 구역 미리 불러오기, 재입장 시 몬스터 재생성 (GDD 10-2).
## 플레이어 노드는 하나이고 구역을 옮길 때마다 새 구역의 Entities 로 옮겨진다.

signal zone_changed(id: String)

var current: Node2D
var current_id := ""
var player: Player
var fade: ColorRect
var busy := false
var elite_dead_at := {}      # spawner_id -> 죽은 시각 (정예 5분 쿨타임)
var _preloading := {}

func _ready() -> void:
	Game.zones = self
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade)

func zone_def(id: String) -> Dictionary:
	return Data.raw.zones.zones.get(id, {})

## 처음 시작 또는 디버그 이동
func start(id: String, portal_id := "") -> void:
	_load(id, portal_id)

func travel(id: String, portal_id: String) -> void:
	if busy: return
	busy = true
	# 빛으로 번지는 전환 (Transition): 빛이 화면을 덮었다가 새 구역에서 걷힌다
	await Transition.light_out()
	_load(id, portal_id)
	await get_tree().process_frame
	await Transition.light_in()
	busy = false

func _instance(id: String) -> Node2D:
	if id == "test":
		var tz := TestZone.new()
		return tz
	var path: String = zone_def(id).get("scene", "")
	var res: PackedScene
	if _preloading.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
		res = ResourceLoader.load_threaded_get(path)
	else:
		res = load(path)
	return res.instantiate()

func _load(id: String, portal_id := "") -> void:
	Clock.reset()
	if player and player.get_parent(): player.get_parent().remove_child(player)
	for e in get_tree().get_nodes_in_group("enemy"): e.remove_from_group("enemy")
	if current:
		current.queue_free()
	current = _instance(id)
	current_id = id
	if player == null:
		player = Player.new()
	current.set_meta("external_player", player)
	get_parent().add_child(current)
	get_parent().move_child(current, 0)
	var def := zone_def(id)
	Game.data.region_requirement = int(def.get("chronoforce", 0))
	if current is GameZone:
		Game.world = current
		current.entities.add_child(player)
		var p: Portal = current.find_portal(portal_id) if portal_id != "" else null
		var pos := Vector2(current.size) * 8.0
		if p: pos = p.spawn_position()
		else:
			var m := current.get_node_or_null("Markers/" + portal_id)
			if m: pos = m.global_position
		player.global_position = pos
		player.spawn_point = pos
		current.populate()
		_setup_camera(current.bounds())
	# 테스트 구역은 스스로 플레이어·카메라를 만든다 (1단계 구조 그대로)
	Game.player = player if current is GameZone else Game.player
	_preload_neighbors(id)
	Controls.rebuild_pathing()
	zone_changed.emit(id)
	if Game.ui and Game.ui.hud: Game.ui.hud.on_zone_changed()

func _setup_camera(r: Rect2) -> void:
	var cam: GameCamera = current.get_node_or_null("Camera")
	if cam == null:
		cam = GameCamera.new()
		cam.name = "Camera"
		cam.target = player
		cam.limit_rect = r
		current.add_child(cam)
	cam.make_current()
	cam.enter_zoom.call_deferred()

func _preload_neighbors(id: String) -> void:
	for p in current.find_children("*", "Portal", true, false):
		var path: String = zone_def(p.target_zone).get("scene", "")
		if path != "" and not _preloading.has(path) and ResourceLoader.exists(path):
			ResourceLoader.load_threaded_request(path)
			_preloading[path] = true

func elite_ready(spawner_id: String) -> bool:
	return Clock.game_time - float(elite_dead_at.get(spawner_id, -99999.0)) >= float(Data.raw.zones.get("elite_respawn", 300))

func mark_elite_dead(spawner_id: String) -> void:
	elite_dead_at[spawner_id] = Clock.game_time

## 죽었을 때: 마지막으로 쉰 쉼터 등불 (없으면 구역 시작점)
func respawn_player() -> void:
	if Transition.covered: Transition.light_in.call_deferred(0.9)
	var r: Dictionary = Game.data.respawn
	if r.is_empty() or r.zone == current_id:
		player.global_position = r.get("pos", player.spawn_point) if not r.is_empty() else player.spawn_point
		return
	_load(r.zone, "")
	player.global_position = r.pos
