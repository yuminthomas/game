extends Node
## 12단계 전/후 비교 캡처 (같은 자리): 숲 빛줄기·흙길(밭)·물가·아르데아 유적 광장(낮·밤)·유적
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/fix12_shots.tscn -- <폴더> [접두어]

var out := "user://fix12_shots"
var pre := ""
const SPOTS := [
	["forest_rays", "ardea", Vector2(21, 11), "day", -1.0],
	["forest_rays_wind", "wind_meadow", Vector2(20, 38), "day", -1.0],
	["dirt_field", "ardea", Vector2(31, 11), "day", -1.0],
	["dirt_path", "wind_meadow", Vector2(30, 40), "day", -1.0],
	["water_edge", "awakening", Vector2(47, 35), "day", -1.0],
	["water_edge_wind", "wind_meadow", Vector2(84, 54), "day", -1.0],
	["plaza_day", "ardea", Vector2(50, 46), "day", -1.0],
	["plaza_crystal_day", "ardea", Vector2(50, 41.4), "day", -1.0],
	["plaza_crystal_night", "ardea", Vector2(50, 41.4), "night", -1.0],
	["plaza_night", "ardea", Vector2(50, 46), "night", -1.0],
	["village_west", "ardea", Vector2(30, 40), "day", -1.0],
	["village_east", "ardea", Vector2(70, 40), "day", -1.0],
	["ruin_meridian", "awakening", Vector2(29.5, 9.5), "day", -1.0],
	["ardea_north_gate", "ardea", Vector2(50, 36.5), "day", 1000.0],
	["ardea_temple", "ardea", Vector2(36, 38.5), "day", 200.0],
	["ardea_south", "ardea", Vector2(56, 58.5), "day", 1000.0],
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
