extends Node
## 14단계 [5] 레벨업 연출 확인: 경험치를 채워 레벨업 → 0.25·0.5·0.8초에 화면 저장
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/levelup_shot.tscn -- <폴더>
var out := "user://levelup"

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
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
	Game.player.global_position = Vector2(50, 46) * 16
	DayNight.set_phase("night")
	await frames(30)
	var pd = Game.player.data
	pd.gain_exp(PlayerData.exp_to_next(pd.level) * 1.05)
	print("lv ", pd.level)
	var times := [2, 4, 7]
	var prev := 0
	for i in times.size():
		await frames(times[i] - prev); prev = times[i]
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/levelup_%d.png" % [out, i])
	print("saved levelup")
	get_tree().quit()
