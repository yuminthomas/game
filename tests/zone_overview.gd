extends Node
## 구역 전체 지도 캡처: xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 640x360 res://tests/zone_overview.tscn -- <폴더> <구역> [day,sunset,night]
## 카메라를 칸칸이 옮기며 찍어 한 장으로 잇는다 (UI·화면 후처리는 끄고). <구역>_overview_<시간>.png (절반 크기) 저장.

var out := "user://overview"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Game.data.flags["prologue_done"] = true
	Settings.set_value("graphics", "auto_quality", false, false)
	# 캡처는 품질 "높음" 기준 (GFX_Q 환경 변수로 바꿀 수 있다). 저장하지 않는다.
	Settings.set_value("graphics", "quality", OS.get_environment("GFX_Q") if OS.get_environment("GFX_Q") != "" else "high", false)
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian")
	_run.call_deferred(args[1] if args.size() > 1 else "ardea", (args[2] if args.size() > 2 else "day,sunset,night").split(","))

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _run(zone: String, phases: PackedStringArray) -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	Game.zones.start(zone, "")
	await frames(30)
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if cl.layer >= 5: cl.visible = false
	var z: Node = Game.zones.current
	var ground: TileMapLayer = z.find_child("Ground", true, false)
	var size := Vector2(ground.get_used_rect().size * 16)
	Game.player.visible = false
	var cam := Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	cam.position_smoothing_enabled = false
	z.add_child(cam)
	cam.make_current()
	var vs := get_viewport().get_visible_rect().size
	for ph in phases:
		DayNight.set_phase(ph)
		await frames(20)
		var img := Image.create(int(size.x), int(size.y), false, Image.FORMAT_RGBA8)
		var y := 0.0
		while y < size.y:
			var x := 0.0
			while x < size.x:
				cam.position = Vector2(x, y)
				Game.player.global_position = Vector2(x, y) + vs * 0.5      # 플레이어 둘레만 켜지는 효과 대비
				await frames(4)
				await RenderingServer.frame_post_draw
				var shot := get_viewport().get_texture().get_image()
				shot.convert(Image.FORMAT_RGBA8)
				img.blit_rect(shot, Rect2i(Vector2i.ZERO, Vector2i(vs)), Vector2i(int(x), int(y)))
				x += vs.x
			y += vs.y
		img.resize(int(size.x / 2), int(size.y / 2), Image.INTERPOLATE_NEAREST)
		img.save_png(out + "/%s_overview_%s.png" % [zone, ph])
		print("saved ", zone, " ", ph)
	get_tree().quit()
