extends Node
## 10단계 확인 캡처: 깨어난 풀밭 숲 가장자리의 아침·낮·저녁·밤 + 북쪽 메리디안 유적 잔해 (그림자·밝기 확인)
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/time_shots.tscn -- <폴더>

var out := "user://time_shots"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Settings.set_value("graphics", "auto_quality", false, false)
	Settings.set_value("graphics", "quality", "high", false)
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian")
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	Game.zones.start("awakening", "")
	await frames(20)
	# [이름, 칸 위치, 시간대들]. 아침은 새벽 끝 무렵(90), 나머지는 DayNight.set_phase 시각 (낮 400 · 노을 1140 · 밤 1300)
	var spots := [["forest", Vector2(25, 19), ["dawn", "day", "sunset", "night"]], ["ruin", Vector2(29.5, 9.5), ["day"]]]
	for s in spots:
		Game.player.global_position = s[1] * 16
		Game.player.facing = Vector2.DOWN
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam and cam.has_method("reset_smoothing_snap"): cam.reset_smoothing_snap()
		for ph in s[2]:
			DayNight.set_phase(ph)
			if ph == "dawn": DayNight.time = 225.0
			await frames(25)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/awakening_%s_%s.png" % [out, s[0], ph])
			print("saved ", s[0], " ", ph)
	get_tree().quit()
