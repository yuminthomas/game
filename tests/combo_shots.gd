extends Node
## 무기군별 공격 콤보 연속 프레임 (7단계 [6]·[7] 확인):
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/combo_shots.tscn -- <폴더>
## 무기군마다 허수아비 앞에서 기본 콤보를 끝까지 (X 연타) → 2프레임마다 캐릭터 둘레를 잘라 한 장으로 잇는다 (combo_<무기군>.png).
## 한손검은 8방향 휘두름 프레임도 한 장에 (dirs_sword.png). UI·후처리는 끈다.

var out := "user://combo_shots"
const WEAPONS := {"sword": "sword_old_meridian", "greatsword": "gs_iron_slab", "dagger": "dg_hunting", "spear": "sp_farmer_fork", "bow": "bw_hunter_short", "staff": "st_apprentice"}
const CROP := Vector2i(216, 144)       # 화면 픽셀 (1280×720 에서 게임 72×48px)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	Game.data.flags["prologue_done"] = true
	Settings.set_value("graphics", "auto_quality", false, false)
	Settings.set_value("graphics", "quality", "high", false)
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var c := Vector2i(img.get_width() / 2 + 30, img.get_height() / 2 - 20)
	var r := img.get_region(Rect2i(c - CROP / 2, CROP))
	r.convert(Image.FORMAT_RGBA8)          # HDR 뷰포트는 부동소수 형식 → 시트와 맞춤
	return r

## 게임 시간이 느려도 입력 버퍼(실제 시간 0.15초)가 지나기 전에 물리 틱이 읽도록: 누른 채 물리 틱 두 번 → 뗌
func _press_attack() -> void:
	InputManager.virtual_press("attack")
	await get_tree().physics_frame
	await get_tree().physics_frame
	InputManager.virtual_release("attack")

func _sheet(imgs: Array, cols: int, name: String) -> void:
	var rows := int(ceil(imgs.size() / float(cols)))
	var sheet := Image.create(CROP.x * cols, CROP.y * rows, false, Image.FORMAT_RGBA8)
	for i in imgs.size():
		sheet.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, CROP), Vector2i((i % cols) * CROP.x, (i / cols) * CROP.y))
	sheet.save_png(out + "/" + name + ".png")
	print("saved ", name)

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	DayNight.set_phase("day")
	# 소프트웨어 렌더링은 한 장 찍는 데 오래 걸려 게임 시간이 크게 흐른다 → 게임 시간을 느리게 (모든 프레임이 찍히게)
	Engine.max_physics_steps_per_frame = 1
	Controls._set_mode("pc", false)
	# 소프트웨어 렌더링은 한 프레임이 실제로 오래 걸려 선입력 버퍼(실제 시간 0.15초)가 콤보 잇기 전에 끝난다 → 캡처 중에만 길게
	Settings.set_value("control", "input_buffer", 3.0, false)
	if OS.get_environment("NO_FLASH") != "": Settings.set_value("graphics", "fx_attack_lights", 0, false)
	if OS.get_environment("NO_GLOW") != "": Settings.set_value("graphics", "fx_glow", false, false)
	if OS.get_environment("NO_NUM") != "": Settings.set_value("gameplay", "damage_numbers", false, false)
	await Game.wm.teleport(Game.world.place_point("awakening"), false)          # 아르데아 유적은 안전 구역이라 공격이 안 된다
	await frames(30)
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if cl.layer >= 5: cl.visible = false
	Game.god_mode = true
	var pl: Player = Game.player
	var spot: Vector2 = Game.player.global_position
	for cls in WEAPONS:
		Game.data.equipment.weapon = Items.make_weapon(WEAPONS[cls]); Game.data.changed.emit("equipment")
		pl.global_position = spot
		pl.facing = Vector2.RIGHT
		var cam: Camera2D = get_viewport().get_camera_2d()
		if cam and cam.has_method("reset_smoothing_snap"): cam.reset_smoothing_snap()
		var dummy: Enemy = Game.world.spawn_enemy("dummy", spot + Vector2(34 if cls in ["bow", "staff"] else 22, 0), 1)
		await frames(10)
		var shots := []
		var hits := int((Data.classes[cls].combo as Array).size())
		Engine.time_scale = 1.0
		for h in hits:
			await _press_attack()
			for k in 8:
				await frames(1)
				shots.append(await grab())
		Engine.time_scale = 1.0
		_sheet(shots, 8, "combo_" + cls)
		dummy.queue_free()
		await frames(10)
	# 8방향: 한손검 휘두름 프레임
	Game.data.equipment.weapon = Items.make_weapon(WEAPONS.sword); Game.data.changed.emit("equipment")
	var dshots := []
	for i in 8:
		pl.global_position = spot
		pl.facing = Vector2.from_angle(i * PI / 4)
		await frames(20)
		Engine.time_scale = 1.0
		await _press_attack()
		for k in 30:
			await frames(1)
			if pl.attacks.desc.size() > 0 and PlayerAttacks.phase_frame(pl.attacks.t / maxf(0.01, pl.attacks.desc.dur), pl.attacks.desc.active[0], pl.attacks.desc.active[1]) >= 2: break
		dshots.append(await grab())
		Engine.time_scale = 1.0
		await frames(30)
	_sheet(dshots, 8, "dirs_sword")
	get_tree().quit()
