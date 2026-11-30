class_name ChronolithAura
extends Node2D
## 크로놀리스 주변: 천천히 도는 결정 조각(작은 마름모, 1.0 넘는 색 → 블룸)과 위로 떠오르는 빛 알갱이.
## 그림 파일 없이 직접 그린다. Prop 규칙 "aura": "chronolith" 로 붙는다.

var shards: Array = []      # [각, 반지름, 높이, 속도, 크기]
var motes: Array = []       # [위치, 속도, 나이, 수명]
var _t := 0.0

func _ready() -> void:
	z_index = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 7:
		shards.append([rng.randf() * TAU, rng.randf_range(16, 30), rng.randf_range(-46, -18), rng.randf_range(0.2, 0.45) * (1 if i % 2 else -1), rng.randf_range(1.5, 3.0)])

func _process(delta: float) -> void:
	_t += delta
	var n := int(14 * Gfx.num("particles", 1.0))
	if motes.size() < n and randf() < delta * 8.0:
		motes.append([Vector2(randf_range(-26, 26), randf_range(-10, 2)), Vector2(randf_range(-3, 3), randf_range(-14, -6)), 0.0, randf_range(2.0, 3.5)])
	for m in motes:
		m[0] += m[1] * delta
		m[2] += delta
	motes = motes.filter(func(m): return m[2] < m[3])
	queue_redraw()

func _draw() -> void:
	var hdr := 1.8 if Gfx.on("glow") else 1.0
	for s in shards:
		var a: float = s[0] + _t * s[3]
		var p := Vector2(cos(a) * s[1], s[2] + sin(a) * s[1] * 0.35 + sin(_t * 1.3 + s[1]) * 2.0)
		var front := sin(a) > 0
		var k: float = s[4]
		var c := Color(0.75 * hdr, 0.95 * hdr, 1.0 * hdr, 0.95 if front else 0.5)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -k * 1.6), p + Vector2(k, 0), p + Vector2(0, k * 1.6), p + Vector2(-k, 0)]), c)
		draw_line(p + Vector2(0, -k * 1.6), p + Vector2(-k, 0), Color(1, 1, 1, c.a * 0.8), 1.0)
	for m in motes:
		var life: float = m[2] / m[3]
		var al := sin(life * PI)
		draw_rect(Rect2(m[0].round(), Vector2.ONE), Color(0.8 * hdr, 1.0 * hdr, 1.0 * hdr, al))
