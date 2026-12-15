extends Node
## fps 측정: godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/perf.tscn -- <장소id> <품질> [프레임 수] [fx_키=값 …]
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
	await Game.wm.teleport(Game.world.place_point(zone), false)
	await frames(30)
	Game.data.flags["lantern_ardea"] = true
	DayNight.set_phase("day")
	var d := await _measure(n)
	DayNight.set_phase("night")
	var nt := await _measure(n)
	print("PERF %s %s %.2f %.2f %.0f" % [zone, q, d, nt, 1000.0 / maxf(d, nt)])
	# 걸으며 청크 불러오기·해제: 프레임 시간 최대·상위 1%, 불러온 청크 수 (낮)
	DayNight.set_phase("day")
	Game.god_mode = true
	var w: World = Game.world
	var loads0: int = w.stats.loads
	w.stats.max_attach_ms = 0.0; w.stats.max_step_ms = 0.0
	var times: Array = []
	for dir in [Vector2.RIGHT, Vector2.UP, Vector2.LEFT, Vector2.DOWN]:
		Controls.joystick = dir
		var t_end := Time.get_ticks_msec() + 4000
		var last := Time.get_ticks_usec()
		while Time.get_ticks_msec() < t_end:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0); last = now
			# 막히면 순간이동으로 다음 청크 쪽으로 밀어 줌 (걷는 길이 숲에 막혀도 스트리밍은 일어나게)
			if times.size() % 30 == 0: Game.player.global_position += dir * 24
	Controls.joystick = Vector2.ZERO
	times.sort()
	var p99: float = times[int(times.size() * 0.99)]
	var avg := 0.0
	for t in times: avg += t
	avg /= times.size()
	print("PERFMEM %s %s 정적메모리 %.1fMB 영상메모리 %.1fMB 노드 %d 오브젝트 %d 불러온청크 %d" % [zone, q, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), w.loaded.size()])
	print("PERFWALK %s %s 평균 %.2fms 상위1%% %.2fms 최대 %.2fms 불러온청크 %d 청크붙이기최대 %.2fms 오브젝트나눠붙이기최대 %.2fms 평균2배넘은프레임 %d/%d" % [zone, q, avg, p99, times[-1], w.stats.loads - loads0, w.stats.max_attach_ms, w.stats.max_step_ms, times.filter(func(t): return t > avg * 2.0).size(), times.size()])
	get_tree().quit()
