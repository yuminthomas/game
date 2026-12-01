extends Node
## fps 측정: godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/perf.tscn -- <구역> <품질> [프레임 수]
## 수직동기·60fps 제한을 끄고 낮·밤 각각 평균 프레임 시간을 잰다. 결과 한 줄: PERF 구역 품질 낮ms 밤ms fps

func _ready() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _measure(n: int) -> float:
	await frames(20)
	var t0 := Time.get_ticks_usec()
	for i in n: await get_tree().process_frame
	return (Time.get_ticks_usec() - t0) / 1000.0 / n

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var zone: String = a[0] if a.size() > 0 else "ardea"
	var q: String = a[1] if a.size() > 1 else "high"
	var n: int = int(a[2]) if a.size() > 2 else 240
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Game.data.flags["prologue_done"] = true
	Settings.set_value("graphics", "auto_quality", false, false)
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian")
	Settings.set_value("graphics", "quality", q, false)
	# 4번째부터: fx_<키>=값 (예: fx_gi=false) 으로 효과 하나만 바꿔 비교
	for kv in a.slice(3):
		var p: PackedStringArray = kv.split("=")
		var v = p[1]
		if v == "true": v = true
		elif v == "false": v = false
		elif v.is_valid_float(): v = float(v)
		Settings.set_value("graphics", p[0], v, false)
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	Settings.set_value("graphics", "quality", q, false)
	DayNight.paused = true
	Game.zones.start(zone, "")
	await frames(30)
	Game.data.flags["lantern_ardea"] = true
	Game.player.global_position = {"ardea": Vector2(50, 44), "awakening": Vector2(16, 26), "wind_meadow": Vector2(40, 40)}.get(zone, Vector2(30, 30)) * 16
	DayNight.set_phase("day")
	var d := await _measure(n)
	DayNight.set_phase("night")
	var nt := await _measure(n)
	print("PERF %s %s %.2f %.2f %.0f" % [zone, q, d, nt, 1000.0 / maxf(d, nt)])
	get_tree().quit()
