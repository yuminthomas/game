extends Node
## 해상도 비교 캡처: xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1920x1080 res://tests/res_compare.tscn -- <폴더>
## 같은 자리를 640×360(3배)과 480×270(4배)으로 찍는다. UI 가 함께 보이게 인벤토리 창도 연다.

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://res"
	DirAccess.make_dir_recursive_absolute(out)
	Game.data.flags["prologue_done"] = true
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian")
	Settings.set_value("graphics", "quality", "high", false)
	Settings.set_value("graphics", "auto_quality", false, false)
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	DayNight.set_phase("day")
	Game.zones.start("laila", "")
	await frames(30)
	Game.player.global_position = Vector2(47, 46) * 16
	for sz in [Vector2i(640, 360), Vector2i(480, 270)]:
		get_tree().root.content_scale_size = sz
		await frames(20)
		get_viewport().get_camera_2d().reset_smoothing_snap()
		await frames(20)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.save_png(out + "/res_%d_play.png" % sz.x)
		Game.ui.window("inventory").open_window()
		await frames(30)
		await RenderingServer.frame_post_draw
		img = get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.save_png(out + "/res_%d_ui.png" % sz.x)
		Game.ui.window("inventory").close_window()
		await frames(20)
	get_tree().quit()
