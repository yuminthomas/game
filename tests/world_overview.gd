extends Node
## 15단계 6: 지역 전체 지도 그림 (게임 화면을 이어 붙임). 카메라를 멀리(0.5배) 두고 격자로 찍어 카메라 화면 가운데 기준으로 붙인다.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/world_overview.tscn -- <파일.png> [day|night] [축척 0.25]
var out := "user://world_overview.png"
var phase := "day"
var scale_out := 0.25
const CAM_ZOOM := 0.5          # 한 장에 960×540 월드 px

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1: phase = args[1]
	if args.size() > 2: scale_out = float(args[2])
	Settings.set_value("graphics", "auto_quality", false, false)
	Settings.set_value("graphics", "quality", "high", false)
	for k in ["vignette", "fog", "camera_motion", "letterbox"]: Settings.set_value("graphics", "fx_" + k, false, false)
	WorldManager.no_save = true
	_run.call_deferred()

func frames(k: int) -> void:
	for i in k: await get_tree().process_frame

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	DayNight.set_phase(phase)
	if Game.weather: Game.weather.set_weather("clear")
	Game.god_mode = true
	if Game.ui: Game.ui.visible = false
	var w: World = Game.world
	var reg: RegionDef = w.place_list[0].region
	var o := w.region_px(reg, Vector2.ZERO)
	var size := Vector2(reg.size) * 16.0 * float(w.CH)
	var cam: Camera2D = get_viewport().get_camera_2d()
	var vw := get_viewport().get_visible_rect().size
	var z := Gfx.world_zoom() * CAM_ZOOM
	var view := vw / z
	var big := Image.create(int(size.x * scale_out), int(size.y * scale_out), false, Image.FORMAT_RGB8)
	var step := Vector2(roundf(view.x * 0.9), roundf(view.y * 0.9))
	var y := view.y * 0.5
	while y < size.y + step.y * 0.5:
		var x := view.x * 0.5
		while x < size.x + step.x * 0.5:
			await Game.wm.teleport(o + Vector2(minf(x, size.x - 8), minf(y, size.y - 8)), false)
			cam.zoom = Vector2(z, z)
			Game.player.visible = false
			for e in Game.enemies(): e.visible = false
			await frames(30)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var c := cam.get_screen_center_position() - o
			var real_view := vw / cam.zoom.x
			img.resize(int(real_view.x * scale_out), int(real_view.y * scale_out), Image.INTERPOLATE_BILINEAR)
			img.convert(Image.FORMAT_RGB8)
			big.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(((c - real_view * 0.5) * scale_out).round()))
			print("tile ", c)
			x += step.x
		y += step.y
	big.save_png(out)
	print("saved ", out)
	get_tree().quit()
