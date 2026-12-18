extends Node
## 15단계 오픈월드 장소 캡처: 장소마다 (spawn 칸 또는 rect 가운데) 낮·밤 한 장씩
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/world_shots.tscn -- <폴더> [장소id,…|all] [day,night] [품질]
## 장소 대신 "이름@x:y"(첫 지역 안 칸)를 주면 그 자리에서 찍는다 (예: west_gate@15:70 — 경계·구조물 확인용)
var out := "user://world_shots"
var only := []
var phases := ["day", "night"]
var quality := "high"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1 and args[1] != "all": only = Array(args[1].split(","))
	if args.size() > 2: phases = Array(args[2].split(","))
	if args.size() > 3: quality = args[3]
	DirAccess.make_dir_recursive_absolute(out)
	Settings.set_value("graphics", "auto_quality", false, false)
	Settings.set_value("graphics", "quality", quality, false)
	WorldManager.no_save = true
	_run.call_deferred()

func frames(k: int) -> void:
	for i in k: await get_tree().process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("saved ", name)

## 몬스터를 멈춰 세우고(공격 예고 없음) 화면이 가라앉을 때까지 기다린다
func _calm() -> void:
	for i in 4:
		for e in Game.enemies(): e.process_mode = Node.PROCESS_MODE_DISABLED
		await frames(10)
	Game.player.hp = Game.player.max_hp

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	if Game.weather: Game.weather.set_weather("clear")
	var w: World = Game.world
	Game.god_mode = true            # 대표 화면: 싸움·죽음 없이 (몬스터는 서 있는 모습만)
	var spots := only.filter(func(s): return "@" in s)
	for sp in spots:
		var nm: String = sp.split("@")[0]
		var xy: PackedStringArray = sp.split("@")[1].split(":")
		var reg: RegionDef = w.place_list[0].region
		await Game.wm.teleport(w.region_px(reg, Vector2(float(xy[0]), float(xy[1]))), false)
		for ph in phases:
			DayNight.set_phase(ph)
			await _calm()
			await shot("%s_%s" % [nm, ph])
	if not spots.is_empty() and spots.size() == only.size():
		get_tree().quit()
		return
	for pl in w.place_list:
		if not only.is_empty() and not pl.def.id in only: continue
		var c: Array = pl.def.get("spawn", [pl.def.rect[0] + pl.def.rect[2] * 0.5, pl.def.rect[1] + pl.def.rect[3] * 0.5])
		var p := w.region_px(pl.region, Vector2(c[0], c[1]))
		# 가운데가 막힌 칸이면 가까운 걸을 수 있는 칸으로
		if not w.is_walkable(p):
			for r in range(1, 30):
				var found := false
				for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
					if w.is_walkable(p + d * 16): p += d * 16; found = true; break
				if found: break
		await Game.wm.teleport(p, false)
		for ph in phases:
			DayNight.set_phase(ph)
			await _calm()
			await shot("%s_%s" % [pl.def.id, ph])
	get_tree().quit()
