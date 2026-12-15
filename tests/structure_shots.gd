extends Node
## 15단계 [3] 부품 키트 구조물을 게임 화면(조명·그림자·접지 그늘)으로 캡처: 바람 초원 빈 땅에 하나씩 세우고 캐릭터를 옆에 둔다
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/structure_shots.tscn -- <폴더> [st_이름,…|all] [day,night]
var out := "user://structure_shots"
var only := []
var phases := ["day"]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1 and args[1] != "all": only = Array(args[1].split(","))
	if args.size() > 2: phases = Array(args[2].split(","))
	DirAccess.make_dir_recursive_absolute(out)
	Settings.set_value("graphics", "auto_quality", false, false)
	Settings.set_value("graphics", "quality", "high", false)
	WorldManager.no_save = true
	_run.call_deferred()

func frames(k: int) -> void:
	for i in k: await get_tree().process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("saved ", name)

func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	DayNight.paused = true
	Game.god_mode = true
	if Game.weather: Game.weather.set_weather("clear")
	var w: World = Game.world
	var p := w.place_point("wind_meadow")
	await Game.wm.teleport(p, false)
	await frames(30)
	var names := []
	for f in DirAccess.get_files_at("res://assets/sprites/structures"):
		if f.ends_with(".json"): names.append(f.get_basename())
	names.sort()
	for nm in names:
		if not only.is_empty() and not nm in only: continue
		# 둘레 오브젝트를 숨겨 빈 땅을 만든다 (그림자 사본도)
		for n in w.find_children("*", "Node2D", true, false):
			if n.get_parent() == null or not n.get_parent().name in ["Entities", "Decor"]: continue
			if n == Game.player or n.global_position.distance_to(p) > 420: continue
			n.visible = false
			if n is Prop and is_instance_valid(n.shadow): n.shadow.visible = false
		var st := Prop.new()
		st.kind = nm
		st.position = p + Vector2(0, 60)
		w.entities.add_child(st)
		var tex := Prop.texture_for(nm, "structures", false)
		# 캐릭터는 구조물 오른쪽 앞 (크기 비교), 카메라는 캐릭터를 따라오므로 구조물이 화면 안에 들도록 가깝게
		Game.player.global_position = p + Vector2(minf(tex.get_width() / 2.0 + 14, 110), 70)
		Game.player.facing = Vector2.LEFT
		Game.wm.camera.cine_focus = p + Vector2(0, 60 - tex.get_height() * 0.45)
		for ph in phases:
			DayNight.set_phase(ph)
			await frames(30)
			await shot("%s_%s" % [nm, ph])
		st.queue_free()
		await frames(2)
	get_tree().quit()
