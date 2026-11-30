class_name Fireflies
extends Node2D
## 반딧불 (원칙 0: 1~2px 정사각형). 카메라 둘레 땅 위를 정수 픽셀로 떠다니며 깜박이고,
## 플레이어가 가까이 오면 흩어져 달아났다가 천천히 돌아온다. 1.0 넘는 색(블룸)·환경광 무시(별도 층).
## 개수·색은 data/graphics.json particles.firefly ([개수, 색, 수명, 크기]), 흩어짐 값은 firefly_flee (decided).

var flies: Array = []      # {p, home, v, ph, sz, flee}
var active := false
var _cfg: Array = []
var _flee: Dictionary = {}

func _ready() -> void:
	z_index = 41
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	_cfg = Data.raw.graphics.particles.firefly
	_flee = Data.raw.graphics.get("firefly_flee", {"radius": 40.0, "speed": 90.0, "return": 0.6})

func _spawn(center: Vector2, n: int) -> void:
	var z = Game.world
	for i in n:
		var p := center + Vector2(randf_range(-340, 340), randf_range(-200, 200))
		for tries in 6:
			if not (z is GameZone) or z.is_walkable(p): break
			p = center + Vector2(randf_range(-340, 340), randf_range(-200, 200))
		flies.append({"p": p, "home": p, "v": Vector2.ZERO, "ph": randf() * TAU, "sz": 1.0 if randf() < 0.6 else 2.0, "flee": 0.0})

func set_active(on: bool) -> void:
	active = on

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null: return
	var center := cam.get_screen_center_position()
	var want := int(ceil(float(_cfg[0]) * Gfx.num("particles", 1.0))) if active else 0
	if flies.size() < want: _spawn(center, want - flies.size())
	elif flies.size() > want: flies.resize(want)
	var pp := Game.player.global_position + Vector2(0, -8) if Game.player else Vector2(INF, INF)
	var fr := float(_flee.radius)
	for f in flies:
		f.ph += delta
		# 카메라에서 멀어지면 화면 둘레로 다시 놓는다
		if f.home.distance_to(center) > 420:
			f.home = center + Vector2(randf_range(-340, 340), randf_range(-200, 200)); f.p = f.home
		var d: Vector2 = f.p - pp
		if d.length() < fr:
			f.flee = 1.0
			f.v = d.normalized() * float(_flee.speed) + Vector2(0, -20)
		f.flee = maxf(0.0, f.flee - delta * float(_flee["return"]))
		var wander := Vector2(sin(f.ph * 0.9 + f.home.x), cos(f.ph * 0.7 + f.home.y) * 0.6) * 10.0
		var target: Vector2 = f.home + wander
		if f.flee > 0.0:
			f.p += f.v * delta * f.flee
			f.v *= 0.96
			f.home = f.home.lerp(f.p, delta * 0.5)       # 달아난 자리 근처에 새로 머문다
		else:
			f.p = f.p.lerp(target, delta * 0.8)
	queue_redraw()

func _draw() -> void:
	if flies.is_empty(): return
	var c: Array = _cfg[1]
	for f in flies:
		# 깜박임: 켜졌다 꺼졌다 (사인파를 계단으로 잘라 또렷하게)
		var b := sin(f.ph * 2.2) * 0.5 + 0.5
		var a := 0.15 if b < 0.35 else (0.6 if b < 0.6 else 1.0)
		var col := Color(c[0], c[1], c[2], c[3] * a)
		var s: float = f.sz
		draw_rect(Rect2(f.p.round(), Vector2(s, s)), col)
