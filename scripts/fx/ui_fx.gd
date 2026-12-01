class_name UiFx
extends Node2D
## 14단계 [5] UI 성 연출 (화면 해상도의 매끈한 도형, Smooth): 레벨업 발밑 이펙트, 쉼터 등불·포탈 활성화 등.
## kind "levelup": 발밑에서 퍼지는 눕힌 마름모 고리 셋 + 위로 솟는 부드러운 빛기둥 + 떠오르는 작은 마름모 빛.
## kind "activate": 눕힌 마름모 고리 둘이 퍼지며 사라짐 (색은 호출에서). 값은 data/graphics.json ui_fx.

var kind := "levelup"
var col := Color(1.0, 0.9, 0.5)
var t := 0.0
var life := 1.2
var _sparks: Array = []

static func spawn(parent: Node, pos: Vector2, k: String, c: Color) -> UiFx:
	var f := UiFx.new()
	f.kind = k; f.col = c
	f.global_position = pos
	parent.add_child(f)
	return f

func _ready() -> void:
	var c: Dictionary = Data.raw.graphics.ui_fx[kind]
	life = float(c.life)
	z_index = int(Data.raw.graphics.ui_fx.z)
	z_as_relative = false
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	if kind == "levelup":
		for i in int(c.sparks):
			_sparks.append([randf_range(-14, 14), randf_range(0.0, 0.5), randf_range(18, 34), randf_range(2.0, 3.0)])

func _process(delta: float) -> void:
	t += delta
	if t >= life: queue_free(); return
	queue_redraw()

func _draw() -> void:
	var c: Dictionary = Data.raw.graphics.ui_fx[kind]
	var hdr := float(c.hdr)
	var rings := int(c.rings)
	var R := float(c.radius)
	for i in rings:
		var tk := clampf((t - i * float(c.ring_gap)) / (life * 0.7), 0.0, 1.0)
		if tk <= 0.0 or tk >= 1.0: continue
		var r := R * (0.25 + 0.75 * tk)
		var a := (1.0 - tk) * 0.9
		var pts := Smooth.diamond_pts(Vector2.ZERO, r, r * 0.42)
		Smooth.fill(self, pts, Color(col.r, col.g, col.b, a * 0.12))
		Smooth.outline(self, pts, Color(col.r * hdr, col.g * hdr, col.b * hdr, a), 1.2)
	if kind == "levelup":
		# 빛기둥: 아래가 밝고 위로 사라지는 부드러운 띠 (겹쳐 그려 가장자리가 부드럽게)
		var k := sin(clampf(t / life, 0.0, 1.0) * PI)
		var hh := float(c.pillar_h)
		for j in 4:
			var w := (6.0 + j * 4.0) * k
			Smooth.fill(self, PackedVector2Array([Vector2(-w, 0), Vector2(w, 0), Vector2(w * 0.4, -hh), Vector2(-w * 0.4, -hh)]), Color(col.r, col.g, col.b, 0.1 * k / (j + 1)))
		for s in _sparks:
			var st: float = (t - s[1]) / (life - s[1])
			if st <= 0.0 or st >= 1.0: continue
			var p := Vector2(s[0], -st * s[2])
			var d := Smooth.diamond_pts(p, s[3] * 0.6, s[3])
			Smooth.fill(self, d, Color(col.r * hdr, col.g * hdr, col.b * hdr, 1.0 - st))
