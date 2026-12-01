extends Node
## 14단계 [4] 움직이는 불 확인: 아르데아 유적 북쪽 문루 앞 횃불·광장 화로를 밤에 몇 프레임 간격으로 찍는다 (GIF 로 잇는다)
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/fire_shots.tscn -- <폴더> [장 수]
var out := "user://fire_shots"
var n := 16

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1: n = int(args[1])
	DirAccess.make_dir_recursive_absolute(out)
	Settings.set_value("graphics", "auto_quality", false, false)
	Settings.set_value("graphics", "quality", "high", false)
	_run.call_deferred()

func frames(k: int) -> void:
	for i in k: await get_tree().process_frame

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	Game.zones.start("ardea", "")
	await frames(20)
	Game.player.global_position = Vector2(50, 37.5) * 16
	Game.player.facing = Vector2.UP
	DayNight.set_phase("night")
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam and cam.has_method("reset_smoothing_snap"): cam.reset_smoothing_snap()
	await frames(30)
	for i in n:
		await frames(4)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/fire_%02d.png" % [out, i])
	print("saved fire ", n)
	get_tree().quit()
