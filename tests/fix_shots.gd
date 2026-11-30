extends Node
## 11단계 전/후 비교 캡처: 같은 자리에서 바닥 정리·경계·그림자(문 아치)·공격 예고·포탈
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/fix_shots.tscn -- <폴더> [접두어]

var out := "user://fix_shots"
var pre := ""

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1: pre = args[1] + "_"
	DirAccess.make_dir_recursive_absolute(out)
	Settings.set_value("graphics", "auto_quality", false, false)
	Settings.set_value("graphics", "quality", OS.get_environment("GFX_Q") if OS.get_environment("GFX_Q") != "" else "high", false)
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian")
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out, pre, name])
	print("saved ", name)

func goto(zone: String, cell: Vector2, phase := "day", t := -1.0) -> void:
	if Game.zones.current_id != zone:
		Game.zones.start(zone, "")
		await frames(20)
	Game.player.global_position = cell * 16
	Game.player.facing = Vector2.DOWN
	DayNight.set_phase(phase)
	if t >= 0: DayNight.time = t
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam and cam.has_method("reset_smoothing_snap"): cam.reset_smoothing_snap()
	await frames(25)

## 몬스터 넷을 둘레에 세우고 예고 단계 60% 에서 멈춘다 (패링 불가 내려치기·돌진·몸통 박치기·찌르기)
func telegraphs() -> void:
	var kinds := [["test_brute", "heavy", Vector2(-44, -14)], ["thorn_rabbit", "charge", Vector2(52, -20)], ["dew_slime", "body_slam", Vector2(10, 40)], ["test_brute", "lunge", Vector2(-40, 34)]]
	for kd in kinds:
		var e: Enemy = Game.world.spawn_enemy(kd[0], Game.player.global_position + kd[2], 3, "")
		e.respawn = false
		await frames(2)
		e.global_position = Game.player.global_position + kd[2]
		for a in e.def.attacks:
			if a.id == kd[1]: e.cur_attack = a
		e.facing = (Game.player.global_position - e.global_position).normalized()
		e._set_ai(Enemy.A.TELEGRAPH)
		e.ai_t = float(e.cur_attack.telegraph) * 0.6
		e.set_physics_process(false)
		e.set_process(false)
	Game.data.flags["god"] = true
	await frames(3)

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	await goto("awakening", Vector2(36, 26)); await shot("clutter_awakening")
	await goto("wind_meadow", Vector2(20, 40)); await shot("clutter_wind_meadow")
	await goto("awakening", Vector2(47, 35)); await shot("edges_water")
	await goto("laila", Vector2(47, 25), "day", 140.0); await shot("shadow_arch_morning")
	await goto("laila", Vector2(47, 25), "day", 1100.0); await shot("shadow_arch_evening")
	await goto("laila", Vector2(43, 33.5), "day", 1100.0); await shot("shadow_window_wall")
	for spot in [["awakening", Vector2(36, 26), "telegraph"], ["wind_meadow", Vector2(20, 38), "telegraph_open"]]:
		await goto(spot[0], spot[1])
		await telegraphs()
		await shot(spot[2])
		for e in Game.enemies(): e.queue_free()
		await frames(2)
	await goto("awakening", Vector2(56.6, 23.9)); await frames(40); await shot("portal_awakening_east")
	await goto("wind_meadow", Vector2(40.4, 7.6)); await frames(40); await shot("portal_wind_meadow_north")
	get_tree().quit()
