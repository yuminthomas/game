extends Node
## 분위기·UI 전후 비교 캡처: xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/atmo_shots.tscn -- <폴더> [접두어]
## 아르데아 유적·숲 가장자리(깨어난 풀밭)의 낮·노을·밤(+ 비, 반딧불 밤), 주요 UI 창을 찍는다.
## 날씨·연출 기능이 없던 시절 코드에서도 돌도록 새 기능은 이름으로만 찾는다.

var out := "user://atmo"
var prefix := ""

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1: prefix = args[1] + "_"
	DirAccess.make_dir_recursive_absolute(out)
	Game.data.flags["prologue_done"] = true
	Settings.set_value("graphics", "auto_quality", false, false)
	# 캡처는 품질 "높음" 기준 (GFX_Q 환경 변수로 바꿀 수 있다). 저장하지 않는다.
	Settings.set_value("graphics", "quality", OS.get_environment("GFX_Q") if OS.get_environment("GFX_Q") != "" else "high", false)
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian")
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.save_png(out + "/" + prefix + name + ".png")
	print("saved ", prefix + name)

func weather(kind: String) -> void:
	var w = Game.get("weather")
	if w != null and w.has_method("set_weather"): w.set_weather(kind, true)

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	Game.data.flags["lantern_ardea"] = true      # 밤 장면에서 쉼터 등불 빛을 보이게
	var spots := [["ardea", "", Vector2(47, 46)], ["ardea", "", Vector2(31.5, 30)], ["awakening", "wake", Vector2(14, 26)]]
	if OS.get_environment("ONLY_UI") != "": spots = []
	for s in spots:
		Game.zones.start(s[0], s[1])
		await frames(30)
		Game.player.global_position = s[2] * 16
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam and cam.has_method("reset_smoothing_snap"): cam.reset_smoothing_snap()
		var tag: String = "%s_%d_%d" % [s[0], int(s[2].x), int(s[2].y)]
		for ph in ["day", "sunset", "night"]:
			weather("clear")
			DayNight.set_phase(ph)
			await frames(40)
			await shot("%s_%s" % [tag, ph])
		if Game.get("weather") != null:
			DayNight.set_phase("day"); weather("rain"); await frames(90); await shot(tag + "_rain")
			DayNight.set_phase("night"); weather("clear"); await frames(90); await shot(tag + "_night_fireflies")
			weather("clear")
	# 물가: 걸을 수 있는 칸 중 발이 물에 잠기는 곳
	if OS.get_environment("ONLY_UI") == "": await _water()
	await _ui_shots()
	get_tree().quit()

func _water() -> void:
	Game.zones.start("awakening", "wake")
	await frames(20)
	var wd = Game.player.get_node_or_null("Wading")
	if wd:
		var z: GameZone = Game.world
		var found := Vector2.ZERO
		for y in range(30, 45):
			for x in range(40, 60):
				var p := Vector2(x * 16 + 4, y * 16 + 12)
				if z.is_walkable(p) and wd.in_water(p): found = p; break
			if found != Vector2.ZERO: break
		if found != Vector2.ZERO:
			Game.player.global_position = found
			get_viewport().get_camera_2d().reset_smoothing_snap()
			DayNight.set_phase("day")
			await frames(40)
			await shot("awakening_water_day")

func _ui_shots() -> void:
	DayNight.set_phase("day")
	Game.zones.start("ardea", "")
	await frames(30)
	var pd: PlayerData = Game.data
	DebugConsole.run("give sword_aurelian_royal")
	DebugConsole.run("give gs_doomsday_hand")
	DebugConsole.run("give ar_patrol_helm")
	DebugConsole.run("give potion")
	DebugConsole.run("give slime_goo 12")
	DebugConsole.run("learn sword 1")
	DebugConsole.run("chrono 120")
	pd.level = 12; pd.stat_points = 20; pd.changed.emit("stats")
	await frames(10)
	await shot("ui_hud")
	var ui = Game.ui
	ui.window("inventory").open_window()
	ui.window("equipment").open_window()
	await frames(30)
	await shot("ui_inventory_equipment")
	# 툴팁: 첫 장비 아이템 (지금 장착한 무기와 비교), 인벤토리 첫 칸 옆에 고정
	var it = pd.inv_equip[0]
	if it != null:
		var cur = pd.equipment.get(pd.equip_slot_for(it))
		ui.show_tooltip(Items.tooltip_lines(it, cur if cur != null else {}, pd))
		var inv: Control = ui.window("inventory")
		ui.anchor_tooltip(Rect2(inv.global_position + Vector2(10, 60), Vector2(20, 20)))
	await frames(12)
	await shot("ui_tooltip")
	ui.hide_tooltip()
	ui.window("inventory").close_window(); ui.window("equipment").close_window()
	await frames(20)
	for id in ["stats", "skills"]:
		ui.window(id).open_window()
		await frames(30)
		await shot("ui_" + id)
		ui.window(id).close_window()
		await frames(20)
	DebugConsole.run("book old sword 2")
	await frames(10)
	for k in pd.inv_books:
		ui.read_skillbook(k)
		break
	for i in 50: await get_tree().process_frame
	if ui.picker.visible:
		await shot("ui_skillbook")
		ui.picker.choose(0)
		for i in 40: await get_tree().process_frame
	ui.pause_menu.open()
	await frames(30)
	await shot("ui_pause")
	ui.pause_menu.close()
	await frames(10)
	# 전환 연출 가운데 장면
	Transition._setup(0)
	Transition.mat.set_shader_parameter("progress", 0.45)
	await frames(3)
	await shot("transition_light")
	Transition.rect.visible = false
	await frames(3)
	Transition.shatter(0.01)
	await frames(4)
	Transition.mat.set_shader_parameter("progress", 0.42)
	await frames(3)
	await shot("transition_shatter")
	Transition.rect.visible = false
