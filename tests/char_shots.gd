extends Node2D
## 13단계 캐릭터 확인 캡처: 5방향 × 대기·달리기 프레임 모음, 무기 6종을 든 대기 자세(5방향) 모음.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tests/char_shots.tscn -- <폴더> [접두어]

const WEAPONS := {"sword": "sword_old_meridian", "greatsword": "gs_iron_slab", "dagger": "dg_hunting", "spear": "sp_farmer_fork", "bow": "bw_hunter_short", "staff": "st_apprentice"}
const DIRS := [2, 1, 0, 7, 6]          # 아래, 오른쪽 아래, 오른쪽, 오른쪽 위, 위 (LayeredCharacter.dir8)
var out := "user://char_shots"
var pre := ""
var cam: Camera2D

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	if args.size() > 1: pre = args[1] + "_"
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.set_default_clear_color(Color(0.16, 0.36, 0.38))
	cam = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(cam)
	cam.make_current()
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func clear() -> void:
	for c in get_children():
		if c != cam: c.queue_free()
	await frames(2)

func put(pos: Vector2, dir8: int, anim: String, f: int, weapon: String) -> LayeredCharacter:
	var lc := LayeredCharacter.new()
	lc.position = pos
	add_child(lc)
	lc.apply_look({"weapon_id": "" if OS.get_environment("NOWEAPON") != "" else weapon})
	lc.play(anim)
	lc.dir8 = dir8
	lc.manual_frame = f
	lc.set_process(true)
	return lc

func shot(name: String) -> void:
	await frames(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out, pre, name])
	print("saved ", name)

func _run() -> void:
	# 1) 5방향 × 대기 4 + 달리기 6 (칼 든 기본 장비), 4배
	cam.zoom = Vector2(2, 2)       # 화면 늘이기(×2)와 합쳐 4배
	for r in DIRS.size():
		for f in 4: put(Vector2(14 + f * 28, 30 + r * 34), DIRS[r], "idle", f, "sword_old_meridian")
		for f in 6: put(Vector2(14 + (f + 4) * 28 + 10, 30 + r * 34), DIRS[r], "run", f, "sword_old_meridian")
	await shot("char_dirs_idle_run")
	await clear()
	# 2) 무기 6종 × 5방향 대기, 4배
	var i := 0
	for cls in WEAPONS:
		for r in DIRS.size():
			put(Vector2(16 + r * 30 + (i % 2) * 160, 32 + (i / 2) * 58), DIRS[r], "idle", 0, WEAPONS[cls])
		i += 1
	await shot("char_weapons_idle")
	await clear()
	# 3) 크게 하나 (8배): 아래·오른쪽, 칼
	cam.zoom = Vector2(4, 4)       # 8배
	put(Vector2(30, 40), 2, "idle", 0, "sword_old_meridian")
	put(Vector2(60, 40), 0, "idle", 0, "sword_old_meridian")
	put(Vector2(90, 40), 6, "idle", 0, "sword_old_meridian")
	put(Vector2(120, 40), 1, "run", 2, "sword_old_meridian")
	await shot("char_closeup")
	get_tree().quit()
