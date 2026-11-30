class_name Prologue
## 프롤로그 '깨어남' (GDD 3장): 아무도 없고, 설명도 없다. 어둠에서 천천히 밝아지며 쓰러져 있던 몸이 일어난다.

static func play(zones: ZoneManager) -> void:
	var p: Player = zones.player
	p.cutscene_lock = true
	zones.fade.color.a = 1.0
	p.look.play("die", 1.0, false)
	p.look.frame = 7
	p.look.reverse = true
	p.look.anim_speed = 0.0
	DayNight.time = float(Data.raw.zones.day_night.start_time)
	var tree := zones.get_tree()
	await tree.create_timer(0.6).timeout
	# 기억 연출: 어둠이 걷히며 청백 빛이 천천히 흩어진다
	Transition._setup(0)
	Transition.mat.set_shader_parameter("progress", 1.0)
	Transition.covered = true
	var tw := zones.create_tween()
	tw.tween_property(zones.fade, "color:a", 0.0, 1.2)
	await tw.finished
	await Transition.light_in(2.4)
	await tree.create_timer(0.8).timeout
	p.look.anim_speed = 0.6
	await tree.create_timer(1.6).timeout
	p.look.reverse = false
	p.look.play("idle", 0.6)
	p.facing = Vector2.UP
	await tree.create_timer(0.8).timeout
	p.facing = Vector2.DOWN
	p.cutscene_lock = false
	Game.data.flags["prologue_done"] = true
