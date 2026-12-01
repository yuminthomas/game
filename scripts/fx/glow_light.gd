class_name GlowLight
extends Node2D
## 은은하게 공기 속으로 퍼지는 광원: '작고 밝은 가운데 + 넓은 빛 + 아주 희미한 바깥' 2~3겹 PointLight2D.
## 겹 수는 품질(light_layers), '높음'은 전역 조명 실험용으로 아주 넓고 옅은 4번째 겹(gi)을 더한다.
## 숨쉬듯 아주 천천히 밝기가 오르내린다. emissive > 0 이면 가운데에 1.0 넘는 빛 점을 그려 블룸이 걸린다.
## 값은 data/graphics.json lights. 동적 광원 개수 제한은 WorldLighting 이 dyn_light 묶음의 enabled 로 한다.

var radius := 48.0
var color := Color.WHITE:
	set(v):
		color = v
		_apply_static()
var energy := 1.0
var enabled := true:
	set(v):
		enabled = v
		for l in lights: l.enabled = v
		if dot: dot.visible = v and energy > 0.02
var breathe := true
var flicker := 0.0              # 14단계 [4]: 불빛 일렁임 세기 (0 = 없음). 겹친 사인 셋으로 불규칙하게 밝기·크기가 바뀐다
var _scale0: Array = []
var emissive := 0.0
var lights: Array[PointLight2D] = []
var dot: Sprite2D
var _mul: Array = []
var _t := 0.0
var _spd := 0.5

static var _tex := {}

static func soft_tex(power: float) -> Texture2D:
	var key := snappedf(power, 0.1)
	if _tex.has(key): return _tex[key]
	var g := GradientTexture2D.new()
	g.width = 128; g.height = 128
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.remove_point(1)
	gr.set_color(0, Color(1, 1, 1, 1))
	for i in range(1, 9):
		var x := i / 8.0
		gr.add_point(x, Color(1, 1, 1, pow(1.0 - x, power)))
	g.gradient = gr
	_tex[key] = g
	return g

static func make(parent: Node, r: float, col: Color, en: float, pos := Vector2.ZERO, emis := 0.0) -> GlowLight:
	var gl := GlowLight.new()
	gl.radius = r; gl.color = col; gl.energy = en; gl.position = pos; gl.emissive = emis
	parent.add_child(gl)
	return gl

func _ready() -> void:
	add_to_group("dyn_light")
	_t = randf() * 10.0
	var bs: Array = Data.raw.graphics.lights.breath_speed
	_spd = randf_range(float(bs[0]), float(bs[1]))
	_build()
	Gfx.changed.connect(_build)

func _build() -> void:
	for l in lights: l.queue_free()
	lights.clear(); _mul.clear(); _scale0.clear()
	if dot: dot.queue_free(); dot = null
	var cfg: Dictionary = Data.raw.graphics.lights
	var defs: Array = cfg.layers.slice(0, clampi(int(Gfx.num("light_layers", 3)), 1, 3))
	if Gfx.on("gi"): defs = defs + [cfg.gi_layer]
	for d in defs:
		var pl := PointLight2D.new()
		pl.texture = soft_tex(float(d[2]))
		pl.texture_scale = radius * float(d[0]) / 64.0
		_scale0.append(pl.texture_scale)
		pl.height = radius * float(d[0]) * float(cfg.height)
		pl.enabled = enabled
		add_child(pl)
		lights.append(pl)
		_mul.append(float(d[1]))
	if emissive > 0.0:
		dot = Sprite2D.new()
		dot.texture = soft_tex(2.5)
		dot.scale = Vector2.ONE * float(cfg.emissive_size) / 128.0 * 2.0
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		dot.material = m
		dot.z_index = 45
		add_child(dot)
	_apply_static()

func _apply_static() -> void:
	if lights.is_empty(): return
	var gi := Gfx.on("gi")
	var desat := float(Data.raw.graphics.lights.gi_desat)
	for i in lights.size():
		var c := color
		if gi and i == lights.size() - 1: c = c.lerp(Color(c.v, c.v, c.v), desat)     # 바닥에 번지는 빛은 색을 조금 뺀다
		lights[i].color = c

func _process(delta: float) -> void:
	_t += delta
	var b := 1.0
	if breathe: b += float(Data.raw.graphics.lights.breath_amount) * sin(_t * _spd)
	var fl := 0.0
	if flicker > 0.0:                     # 서로 다른 빠르기의 사인 셋 → 되풀이가 안 보이는 일렁임
		fl = (sin(_t * 7.3 + _spd * 11.0) * 0.5 + sin(_t * 13.1 + _spd * 5.0) * 0.3 + sin(_t * 23.7) * 0.2) * flicker
		b *= 1.0 + fl
	b *= DayNight.light_factor()          # 10단계: 낮엔 은은하게, 밤엔 돋보이게
	for i in lights.size():
		lights[i].energy = energy * _mul[i] * b
		if flicker > 0.0 and i < _scale0.size(): lights[i].texture_scale = _scale0[i] * (1.0 + fl * 0.35)
	if dot:
		dot.visible = enabled and energy > 0.02
		var e := float(Data.raw.graphics.lights.emissive) * emissive * minf(energy, 1.2) * b
		dot.modulate = Color(color.r * e, color.g * e, color.b * e, 1.0)
