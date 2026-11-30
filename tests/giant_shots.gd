extends Node
## 웅장함 확인 캡처 (7단계 [8]): 캐릭터와 거대 유적·크로놀리스가 함께 나온 장면 (낮·밤).
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/giant_shots.tscn -- <폴더>

var out := "user://giant_shots"
const SPOTS := [["awakening", "meridian", Vector2(30.5, 14.5)], ["wind_meadow", "fallen_statue", Vector2(64, 26)], ["wind_meadow", "gate", Vector2(40.5, 17)],
	["wind_meadow", "abyss", Vector2(14, 57)], ["laila", "tower", Vector2(14, 26)], ["laila", "buried", Vector2(30, 78)], ["laila", "plaza_statue", Vector2(50, 45)], ["laila", "abyss_village", Vector2(88, 68)]]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Game.data.flags["prologue_done"] = true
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
	var cur := ""
	for s in SPOTS:
		if s[0] != cur:
			Game.zones.start(s[0], "")
			cur = s[0]
			await frames(20)
		Game.player.global_position = s[2] * 16
		Game.player.facing = Vector2.UP
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam and cam.has_method("reset_smoothing_snap"): cam.reset_smoothing_snap()
		for ph in ["day", "night"]:
			DayNight.set_phase(ph)
			await frames(25)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, s[1], ph])
			print("saved ", s[1], " ", ph)
	get_tree().quit()
