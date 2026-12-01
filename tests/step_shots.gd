extends Node
## 14단계 [6] 단차 지형(높은 땅·옆벽·계단) 여러 곳 캡처
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/step_shots.tscn -- <폴더> [접두어]

var out := "user://step_shots"
var pre := ""
const SPOTS := [
	["step_awak", "awakening", Vector2(45, 18.5), "day", -1.0],
	["step_awak_top", "awakening", Vector2(48, 15.6), "day", -1.0],
	["step_wind_w", "wind_meadow", Vector2(25, 26.5), "day", -1.0],
	["step_wind_e", "wind_meadow", Vector2(100, 25.5), "day", -1.0],
	["step_wind_e_side", "wind_meadow", Vector2(91, 22), "day", -1.0],
	["step_ardea", "ardea", Vector2(66, 17.5), "day", -1.0],
	["step_ardea_eve", "ardea", Vector2(70, 17.5), "day", 1000.0],
]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1: pre = args[1] + "_"
	DirAccess.make_dir_recursive_absolute(out)
	Settings.set_value("graphics", "auto_quality", false, false)
	Settings.set_value("graphics", "quality", OS.get_environment("GFX_Q") if OS.get_environment("GFX_Q") != "" else "high", false)
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian")
	# FX="fx_lut=false,fx_hdr=false" 처럼 효과를 바꿔 비교
	for kv in OS.get_environment("FX").split(",", false):
		var p: PackedStringArray = kv.split("=")
		Settings.set_value("graphics", p[0], true if p[1] == "true" else (false if p[1] == "false" else p[1]), false)
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	var only := OS.get_environment("SHOTS")
	for s in SPOTS:
		if only != "" and not s[0] in only.split(","): continue
		if Game.zones.current_id != s[1]:
			Game.zones.start(s[1], "")
			await frames(20)
		Game.player.global_position = s[2] * 16
		Game.player.facing = Vector2.DOWN
		DayNight.set_phase(s[3])
		if s[4] >= 0: DayNight.time = s[4]
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam and cam.has_method("reset_smoothing_snap"): cam.reset_smoothing_snap()
		await frames(30)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out, pre, s[0]])
		print("saved ", s[0])
	get_tree().quit()
