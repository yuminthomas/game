extends Node
## 조작 화면 캡처: xvfb-run godot --path . --rendering-driver opengl3 --resolution WxH res://tests/control_shots.tscn -- <폴더> <pc|mobile> [접두어]
## 가상 마우스·터치 이벤트로 PC/모바일 조작과 창을 재현해 화면을 저장한다.

var out := "user://control_shots"
var mode := "pc"
var prefix := ""

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: mode = a[1]
	prefix = a[2] if a.size() > 2 else mode
	DirAccess.make_dir_recursive_absolute(out)
	Game.data.flags["prologue_done"] = true
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian")
	Settings.set_value("control", "input_mode", mode, false)
	Controls._set_mode(mode, false)
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, prefix, name])
	print("saved ", name)

func touch(i: int, p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = p; e.pressed = pressed
	Input.parse_input_event(e)

func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = p
	Input.parse_input_event(e)

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(20)
	DayNight.paused = true
	DayNight.set_phase("day")
	DebugConsole.run("learn sword 1")
	DebugConsole.run("learn chrono 1")
	DebugConsole.run("level 20")
	DebugConsole.run("give sword_dusk_oath")
	DebugConsole.run("give ar_patrol_mail")
	DebugConsole.run("give potion 3")
	DebugConsole.run("book old sword 1")
	var ui: UIRoot = Game.ui
	if mode == "pc":
		Game.zones.start("wind_meadow", "west")
		await frames(30)
		Controls.move_to(Game.player.global_position + Vector2(120, 40))
		await frames(12)
		await shot("01_click_move")
		await frames(80)
		Game.player.pending_cast = {"slot": "slot_skill_1", "id": "sw_power_strike"}
		Settings.set_value("control", "cast_mode", "release", false)
		Input.warp_mouse(get_viewport().get_visible_rect().size / 2 + Vector2(60, 10))
		await frames(4)
		Game.player.pending_cast = {}
		ui.window("inventory").open_window(); ui.window("equipment").open_window()
		await frames(15)
		await shot("02_windows")
		ui.window("inventory").close_window(); ui.window("equipment").close_window()
		ui.window("keyconfig").open_window()
		await frames(15)
		await shot("03_keyconfig")
		ui.window("keyconfig").close_window()
		ui.pause_menu.open(); ui.pause_menu.settings_scroll.visible = true; ui.pause_menu.main_box.visible = false; ui.pause_menu._place()
		await frames(10)
		await shot("04_settings")
		ui.pause_menu.close()
	else:
		var vs := get_viewport().get_visible_rect().size
		Game.zones.start("wind_meadow", "west")
		await frames(30)
		# 조이스틱으로 이동
		touch(0, Vector2(90, vs.y - 80), true)
		await frames(2)
		drag(0, Vector2(125, vs.y - 90))
		await frames(30)
		await shot("01_joystick")
		touch(0, Vector2(125, vs.y - 90), false)
		# 스킬 버튼 드래그 조준 (방향)
		var tc: TouchControls = ui.touch
		var sc := tc.center_of("skill_1")
		touch(1, sc, true)
		await frames(2)
		drag(1, sc + Vector2(-40, -30))
		await frames(4)
		await shot("02_skill_aim")
		drag(1, tc.cancel_rect.get_center())
		await frames(3)
		await shot("03_skill_cancel")
		touch(1, tc.cancel_rect.get_center(), false)
		await frames(5)
		# 상호작용 버튼: 상자 앞
		var chest = Game.world.find_children("*", "TreasureChest", true, false)[0]
		Game.player.global_position = chest.global_position + Vector2(0, 14)
		await frames(10)
		await shot("04_interact_button")
		ui.window("inventory").open_window()
		await frames(15)
		await shot("05_inventory")
		var slot: SlotBox = ui.window("inventory").grid.get_child(0)
		ui.show_detail(slot)
		await frames(5)
		await shot("06_detail")
		ui._close_detail()
		ui.window("inventory").close_window()
		await frames(5)
		ui.window("skills").open_window()
		await frames(15)
		await shot("07_skills")
		ui.window("skills").close_window()
		await frames(5)
		ui.open_controls_config()
		tc.edit_sel = "attack"; tc._sync_sliders()
		tc.layout["dash"].offset = tc.layout["attack"].offset + Vector2(-20, 0)
		await frames(8)
		await shot("08_layout_editor")
		tc.close_editor(false)
		ui.pause_menu.open()
		await frames(8)
		await shot("09_pause")
		ui.pause_menu.close()
	get_tree().quit()
