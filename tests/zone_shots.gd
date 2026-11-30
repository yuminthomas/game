extends Node
## 구역 캡처: xvfb-run godot --path . --rendering-driver opengl3 --resolution 640x360 res://tests/zone_shots.tscn -- <폴더> [구역...]
## 각 구역의 낮·노을·밤 화면을 저장한다.

var out := "user://zone_shots"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Game.data.flags["prologue_done"] = true
	Settings.set_value("graphics", "auto_quality", false, false)
	# 캡처는 품질 "높음" 기준 (GFX_Q 환경 변수로 바꿀 수 있다). 저장하지 않는다.
	Settings.set_value("graphics", "quality", OS.get_environment("GFX_Q") if OS.get_environment("GFX_Q") != "" else "high", false)
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian")
	_run.call_deferred(args.slice(1))

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("saved ", name)

func _run(only: Array) -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	var spots := {"awakening": [["wake", Vector2(0, 0)], ["", Vector2(30, 13)]], "wind_meadow": [["west", Vector2(0, 0)], ["", Vector2(66, 40)]], "laila": [["", Vector2(50, 44)], ["", Vector2(31.5, 30)], ["", Vector2(30, 52)], ["", Vector2(60, 12)]]}
	for z in ["awakening", "wind_meadow", "laila"]:
		if not only.is_empty() and not z in only: continue
		Game.zones.start(z, spots[z][0][0])
		await frames(20)
		for i in spots[z].size():
			var s: Array = spots[z][i]
			if s[1] != Vector2.ZERO: Game.player.global_position = s[1] * 16
			var cam: Camera2D = get_viewport().get_camera_2d()
			if cam and cam.has_method("reset_smoothing_snap"): cam.reset_smoothing_snap()
			for ph in ["day", "sunset", "night"]:
				if i == 1 and ph != "day": continue
				DayNight.set_phase(ph)
				await frames(25)
				await shot("%s_%s%s" % [z, ph, "" if i == 0 else "_%d" % (i + 1)])
	get_tree().quit()
