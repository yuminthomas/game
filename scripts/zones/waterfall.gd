class_name Waterfall
extends Node2D
## 15단계 5: 높은 땅 옆벽으로 쏟아지는 폭포 (안개 폭포의 랜드마크).
## 위치 = 폭포가 웅덩이에 닿는 아래 가운데. 위로 height px, 옆으로 width px 를 그린다.
## 직각 규칙: 물줄기는 세로 직사각형 줄, 위에서 아래로 흐르는 밝은 마디, 아래 물거품은 2~3px 정사각형, 물보라는 떠오르는 정사각형.
## 물거품·물보라는 1.0 넘는 색(블룸). 값은 data/graphics.json waterfall.

@export var width := 96.0
@export var height := 48.0

var _t := 0.0
var _cols: Array = []          # [x, 너비, 속도 배율, 위상, 밝기 단계]
var _mist: Array = []          # [x, 위상, 크기]
var glow: GlowLight

func _ready() -> void:
	var c: Dictionary = Data.raw.graphics.waterfall
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position)
	var x := -width * 0.5
	while x < width * 0.5:
		var w := float(rng.randi_range(2, 4))
		_cols.append([x, minf(w, width * 0.5 - x), rng.randf_range(0.8, 1.25), rng.randf() * 100.0, rng.randi() % 3])
		x += w
	for i in int(c.mist_count):
		_mist.append([rng.randf_range(-width * 0.55, width * 0.55), rng.randf(), 1 + rng.randi() % 3])
	var lc: Array = c.light_color
	glow = GlowLight.make(self, float(c.light_radius), Color(lc[0], lc[1], lc[2]), float(c.light_energy), Vector2(0, -height * 0.4))
	z_index = 1

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var c: Dictionary = Data.raw.graphics.waterfall
	var base: Array = c.colors
	var spd := float(c.speed)
	var seg := float(c.segment)
	# 물줄기: 줄마다 바탕색 + 아래로 흐르는 밝은 마디
	for col in _cols:
		var k: int = col[4]
		var bc: Array = base[k]
		draw_rect(Rect2(col[0], -height, col[1], height), Color(bc[0], bc[1], bc[2]))
		var off := fmod(_t * spd * float(col[2]) + float(col[3]), seg)
		var y := -height + off - seg
		var hl: Array = c.highlight
		while y < 0.0:
			var y0 := maxf(y, -height)
			var y1 := minf(y + float(c.highlight_len), 0.0)
			if y1 > y0: draw_rect(Rect2(col[0], roundf(y0), col[1], roundf(y1 - y0)), Color(hl[0], hl[1], hl[2]))
			y += seg
	# 위 가장자리: 넘쳐 흐르는 밝은 줄
	var lip: Array = c.lip
	draw_rect(Rect2(-width * 0.5, -height, width, 2), Color(lip[0], lip[1], lip[2]))
	# 아래 물거품: 2~3px 정사각형이 바닥 띠에서 깜빡인다 (블룸)
	var fm: Array = c.foam
	var fe := float(c.foam_hdr)
	var fc := Color(fm[0] * fe, fm[1] * fe, fm[2] * fe)
	var n := int(width / 3.0)
	for i in n:
		var ph := sin(_t * 6.0 + i * 1.7) * 0.5 + 0.5
		if ph < 0.35: continue
		var s := 2.0 + float(i % 2)
		draw_rect(Rect2(roundf(-width * 0.5 + i * 3.0), roundf(-s - ph * 3.0), s, s), fc)
	# 물보라: 아래에서 떠올라 옅어지는 정사각형
	var mc: Array = c.mist
	var rise := float(c.mist_rise)
	for m in _mist:
		var p := fmod(_t * float(c.mist_speed) + float(m[1]), 1.0)
		var a := (1.0 - p) * float(mc[3])
		draw_rect(Rect2(roundf(m[0]), roundf(-p * rise), m[2], m[2]), Color(mc[0], mc[1], mc[2], a))
