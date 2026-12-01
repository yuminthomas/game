class_name PlazaCrystal
extends Node2D
## 12단계 [6] 아르데아 유적 광장 중앙 크리스탈: 낮은 돌 받침(props/v_pedestal) 위 공중에 뜬 팔면체(props/plaza_crystal, 16 프레임 회전).
## 아주 천천히 돌고 위아래로 떠오르며(정수 픽셀), 크리스탈 자체가 숨쉬듯 강하게 빛나고(1.0 넘게 → 블룸),
## 넓고 부드러운 광원으로 광장 전체를 은은하게 비춘다(밤에 더 돋보임 — GlowLight 의 낮밤 배율). 둘레에 사각 빛 알갱이가 천천히 맴돌며 떠오른다.
## 이 크리스탈만 직각 규칙의 예외(대각선 면). 값은 data/graphics.json plaza_crystal.

var crystal: Sprite2D
var motes: Node2D
var glow: GlowLight
var _t := 0.0
var _mote := []

func _ready() -> void:
	var c: Dictionary = Data.raw.graphics.plaza_crystal
	var ped := Sprite2D.new()
	ped.texture = Prop.texture_for("v_pedestal", "props")
	ped.centered = false
	ped.offset = Vector2(-ped.texture.get_width() / 2.0, -ped.texture.get_height() + 1)
	add_child(ped)
	if not Engine.is_editor_hint():
		SunShadows.make_for(self, Prop.texture_for("v_pedestal", "props", false), ped.offset, false)
	var body := StaticBody2D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new(); r.size = Vector2(46, 10)
	cs.shape = r; cs.position = Vector2(0, -5)
	body.add_child(cs)
	add_child(body)
	crystal = Sprite2D.new()
	crystal.texture = load("res://assets/sprites/props/plaza_crystal.png")
	crystal.hframes = int(c.frames)
	crystal.centered = true
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	crystal.material = m
	add_child(crystal)
	motes = Node2D.new()
	motes.material = m
	motes.draw.connect(_draw_motes)
	add_child(motes)
	var col: Array = c.light_color
	glow = GlowLight.make(self, int(c.light_radius), Color(col[0], col[1], col[2]), float(c.light_energy), Vector2(0, -float(c.float_height)), float(c.emissive))
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for i in int(c.motes):
		_mote.append([rng.randf() * TAU, rng.randf(), rng.randf_range(0.6, 1.0), 1 + rng.randi() % 2])

func _process(delta: float) -> void:
	_t += delta
	var c: Dictionary = Data.raw.graphics.plaza_crystal
	crystal.frame = int(_t * float(c.turn_fps)) % int(c.frames)
	crystal.position = Vector2(0, -float(c.float_height) + roundf(sin(_t * float(c.bob_speed)) * float(c.bob_px)))
	var br := float(c.hdr) * (1.0 + float(c.breath) * sin(_t * float(c.breath_speed)))
	var night := 1.0 + float(c.night_boost) * (1.0 - DayNight.sun_k)
	crystal.modulate = Color(br * night, br * night, br * night, 1.0)
	motes.queue_redraw()

func _draw_motes() -> void:
	# 사각 빛 알갱이: 크리스탈 둘레를 천천히 돌며 위로 떠올라 사라진다
	var c: Dictionary = Data.raw.graphics.plaza_crystal
	var col: Array = c.light_color
	var hdr := float(c.mote_hdr)
	var R := float(c.mote_radius)
	for m in _mote:
		var f := fposmod(m[1] + _t * float(c.mote_rise) * m[2], 1.0)
		var a: float = m[0] + _t * float(c.mote_orbit) * m[2]
		var p := Vector2(cos(a) * R * (0.6 + 0.4 * m[2]), sin(a) * R * 0.35 - f * float(c.float_height) * 1.6)
		var al := minf(1.0, f * 5.0) * (1.0 - f)
		var sz: int = m[3]
		motes.draw_rect(Rect2(p.round(), Vector2(sz, sz)), Color(col[0] * hdr, col[1] * hdr, col[2] * hdr, al))
	# 바닥에 비친 사각 빛 (받침 둘레)
	var g := 0.25 + 0.1 * sin(_t * float(c.breath_speed))
	motes.draw_rect(Rect2(-30, -4, 60, 8), Color(col[0], col[1], col[2], g * 0.35), false, 1.0)
