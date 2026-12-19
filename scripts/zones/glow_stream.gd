class_name GlowStream
extends Node2D
## 15단계 5: 건널 수 없는 빛나는 강 (각성의 평원 쪽 지역 경계). 물 칸 위에 겹쳐 그리는 빛 층.
## 위치 = 강 조각의 왼쪽 위, size = 폭·높이(px). 흐름 방향(flow)으로 밝은 빛 줄이 흘러가고(1.0 넘는 색 → 블룸),
## 일정 간격으로 GlowLight 를 놓아 둘레 땅을 푸르게 비춘다. 청크마다 한 조각씩 놓아 청크와 함께 불러오고 해제된다.
## 직각 규칙: 빛 줄은 흐름 방향의 가는 직사각형, 반짝임은 1~2px 정사각형. 값은 data/graphics.json glow_stream.

@export var size := Vector2(112, 512)
@export var flow := Vector2(0, 1)       # 흐름 방향 (가로 또는 세로)

var _t := 0.0
var _lanes: Array = []      # [가로 위치(흐름에 수직), 속도 배율, 위상, 길이]
var _sparks: Array = []

func _ready() -> void:
	var c: Dictionary = Data.raw.graphics.glow_stream
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(position)
	var across := size.x if absf(flow.y) > 0.5 else size.y
	var along := size.y if absf(flow.y) > 0.5 else size.x
	var p := 2.0
	while p < across - 2.0:
		_lanes.append([roundf(p), rng.randf_range(0.7, 1.3), rng.randf() * along, rng.randf_range(float(c.dash[0]), float(c.dash[1]))])
		p += rng.randf_range(float(c.lane_gap[0]), float(c.lane_gap[1]))
	for i in int(along / float(c.spark_every)):
		_sparks.append([rng.randf() * across, rng.randf() * along, rng.randf() * TAU, 1 + rng.randi() % 2])
	var lc: Array = c.light_color
	var step := float(c.light_every)
	var k := step * 0.5
	while k < along:
		var pos := Vector2(across * 0.5, k) if absf(flow.y) > 0.5 else Vector2(k, across * 0.5)
		GlowLight.make(self, float(c.light_radius), Color(lc[0], lc[1], lc[2]), float(c.light_energy), pos)
		k += step
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	z_index = -15
	z_as_relative = false

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var c: Dictionary = Data.raw.graphics.glow_stream
	var vert := absf(flow.y) > 0.5
	var along := size.y if vert else size.x
	var sgn := signf(flow.y if vert else flow.x)
	var e := float(c.hdr) * (1.0 + float(c.night_boost) * (1.0 - DayNight.sun_k))
	var lc: Array = c.line
	var col := Color(lc[0] * e, lc[1] * e, lc[2] * e, float(lc[3]))
	var tint: Array = c.tint
	draw_rect(Rect2(Vector2.ZERO, size), Color(tint[0], tint[1], tint[2], float(tint[3])))
	for l in _lanes:
		var L: float = l[3]
		var period := L * 3.0
		var off := fmod(float(l[2]) + _t * float(c.speed) * float(l[1]) * sgn, period)
		if off < 0: off += period
		var a := off - period
		while a < along:
			var a0 := maxf(a, 0.0)
			var a1 := minf(a + L, along)
			if a1 > a0:
				var r := Rect2(l[0], roundf(a0), 1, roundf(a1 - a0)) if vert else Rect2(roundf(a0), l[0], roundf(a1 - a0), 1)
				draw_rect(r, col)
			a += period
	var sc: Array = c.spark
	for s in _sparks:
		var tw := sin(_t * 3.0 + float(s[2]))
		if tw < 0.6: continue
		var q := Vector2(s[0], s[1]) if vert else Vector2(s[1], s[0])
		draw_rect(Rect2(q.round(), Vector2(s[3], s[3])), Color(sc[0] * e, sc[1] * e, sc[2] * e, 1.0))
