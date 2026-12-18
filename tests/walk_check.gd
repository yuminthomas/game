extends Node
## 15단계 6: 동선 점검 — 처음 자리에서 걸어서 아르데아 → 서쪽 갈래 → 동쪽 갈래 → 크로놀리스 언덕.
## 지형 칸(걸을 수 있는 칸, 길은 싸게)으로 길을 찾고, 플레이어를 키보드(8방향 키) 또는 모바일 조이스틱(아날로그)으로 실제로 걸린다.
## 몬스터는 지운다(지형·오브젝트 막힘만 본다). 1.5초 동안 8px 도 못 가면 '걸림'으로 기록하고 다음 칸으로 옮겨 계속.
## godot --headless --path . res://tests/walk_check.tscn -- [keyboard|joystick]
const ROUTE := [["아르데아 광장", Vector2(126, 121)], ["옛 과수원", Vector2(70, 126)], ["숲의 문턱", Vector2(40, 94)], ["깊은 숲", Vector2(44, 58)],
	["버섯 골짜기", Vector2(44, 26)], ["아르데아 광장", Vector2(126, 121)], ["개울 둔덕", Vector2(182, 128)], ["은빛 강", Vector2(198, 90)],
	["연꽃 호수", Vector2(184, 56)], ["안개 폭포", Vector2(222, 40)], ["이끼 유적", Vector2(118, 66)], ["크로놀리스 언덕", Vector2(122, 22)]]
var mode := "keyboard"
var grid := AStarGrid2D.new()
var stuck: Array = []
var t_total := 0.0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: mode = args[0]
	WorldManager.no_save = true
	_run.call_deferred()

func frames(k: int) -> void:
	for i in k: await get_tree().process_frame

func _build(w: World, reg: RegionDef) -> void:
	var o: Vector2i = reg.origin_cell(w.CH)
	var n := reg.size * w.CH
	grid.region = Rect2i(Vector2i.ZERO, n)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in n.y:
		for x in n.x:
			var c := w.cell(o + Vector2i(x, y))
			if not c in GameZone.WALKABLE: grid.set_point_solid(Vector2i(x, y))
			elif c == 1 or c == 6: grid.set_point_weight_scale(Vector2i(x, y), 3.0)   # 풀밭은 비싸게 → 길을 따라감
	# 오브젝트 충돌(나무 밑동·바위·구조물·난간 …): 청크 장면의 정적 충돌체를 칸에 굽는다 (칸 가운데가 몸 반지름만큼 넓힌 충돌 안이면 막힘)
	var dir := "res://scenes/regions/%s/" % reg.id
	for f in DirAccess.get_files_at(dir):
		if not f.begins_with("chunk_") or not f.ends_with(".scn"): continue
		var ch: Node2D = load(dir + f).instantiate()
		ch.position = Vector2(o) * 16.0                # 청크 안 좌표는 지역 기준 (World 와 같게)
		add_child(ch)
		for cs in ch.find_children("*", "CollisionShape2D", true, false):
			var body := cs.get_parent()
			if not body is StaticBody2D or (body.collision_layer & 4) == 0 or cs.disabled: continue
			var r := Rect2()
			if cs.shape is RectangleShape2D: r = Rect2(cs.global_position - cs.shape.size / 2.0, cs.shape.size)
			elif cs.shape is CircleShape2D: r = Rect2(cs.global_position - Vector2.ONE * cs.shape.radius, Vector2.ONE * cs.shape.radius * 2.0)
			else: continue
			r = r.grow(5.0)
			for yy in range(floori(r.position.y / 16.0), ceili(r.end.y / 16.0)):
				for xx in range(floori(r.position.x / 16.0), ceili(r.end.x / 16.0)):
					var cc := Vector2i(xx, yy) - o
					if grid.is_in_boundsv(cc) and r.has_point((Vector2(xx, yy) + Vector2(0.5, 0.5)) * 16.0): grid.set_point_solid(cc)
		ch.free()
	# 닫힌 지름길(ShortcutGate)은 막힘 — 처음 걷는 사람처럼 돌아간다
	var lay = JSON.parse_string(FileAccess.get_file_as_string("res://data/regions/%s/layout.json" % reg.id))
	for op in lay.objects:
		if op.get("type", "") != "ShortcutGate" or Game.data.flags.get("shortcut_" + str(op.set.gate_id), false): continue
		var sz := Vector2(op.set.size[0], op.set.size[1]) / 16.0
		var c0 := Vector2(op.at[0], op.at[1]) - sz * 0.5
		for yy in range(floori(c0.y) - 1, ceili(c0.y + sz.y) + 1):
			for xx in range(floori(c0.x) - 1, ceili(c0.x + sz.x) + 1):
				if grid.is_in_boundsv(Vector2i(xx, yy)): grid.set_point_solid(Vector2i(xx, yy))

func _dir() -> Vector2:
	var v := Vector2.ZERO
	for a in ["move_left", "move_right", "move_up", "move_down"]: Input.action_release(a)
	Controls.joystick = Vector2.ZERO
	return v

func _steer(d: Vector2) -> void:
	_dir()
	if d == Vector2.ZERO: return
	if mode == "joystick":
		Controls.joystick = d.normalized()
		return
	var a := snappedf(d.angle(), PI / 4.0)       # 8방향 키
	var q := Vector2.from_angle(a).round()
	if q.x < 0: Input.action_press("move_left")
	if q.x > 0: Input.action_press("move_right")
	if q.y < 0: Input.action_press("move_up")
	if q.y > 0: Input.action_press("move_down")

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	Game.god_mode = true
	DayNight.paused = true
	var w: World = Game.world
	var reg: RegionDef = w.place_list[0].region
	_build(w, reg)
	var o: Vector2i = reg.origin_cell(w.CH)
	var pl: Node2D = Game.player
	var leg_from := "처음 자리"
	for leg in ROUTE:
		var from_c := Vector2i((pl.global_position / 16.0).floor()) - o
		var path := grid.get_id_path(from_c, Vector2i(leg[1]))
		if path.is_empty():
			print("  길 없음: %s → %s" % [leg_from, leg[0]]); stuck.append("길 없음 → " + leg[0]); continue
		var t := 0.0
		var i := 0
		var last_p := pl.global_position
		var last_t := 0.0
		while i < path.size():
			var target := (Vector2(path[i] + o) + Vector2(0.5, 0.5)) * 16.0
			# 앞의 칸이 가까우면 건너뛰기
			while i < path.size() - 1 and pl.global_position.distance_to(target) < 10.0:
				i += 1
				target = (Vector2(path[i] + o) + Vector2(0.5, 0.5)) * 16.0
			if i == path.size() - 1 and pl.global_position.distance_to(target) < 10.0: break
			_steer(target - pl.global_position)
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if int(t * 2.0) != int((t - 1.0 / 60.0) * 2.0):
				for e in Game.enemies(): if e.global_position.distance_to(pl.global_position) < 300.0: e.queue_free()
			if t - last_t > 1.5:
				if pl.global_position.distance_to(last_p) < 8.0:
					var cell := Vector2i((pl.global_position / 16.0).floor()) - o
					stuck.append("%s → %s: 칸 %s" % [leg_from, leg[0], str(cell)])
					print("  걸림 %s" % stuck[-1])
					i = mini(i + 3, path.size() - 1)
					pl.global_position = (Vector2(path[i] + o) + Vector2(0.5, 0.5)) * 16.0
				last_p = pl.global_position; last_t = t
			if t > 240.0: stuck.append("시간 초과 → " + leg[0]); break
		_dir()
		t_total += t
		print("%s → %s: %.1f초 (%d칸)" % [leg_from, leg[0], t, path.size()])
		leg_from = leg[0]
	print("동선 점검(%s): 총 %.1f초, 걸림 %d" % [mode, t_total, stuck.size()])
	for s in stuck: print("  - ", s)
	get_tree().quit()
