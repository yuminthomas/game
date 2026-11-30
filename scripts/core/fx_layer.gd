class_name FxLayer
extends Node2D
## 월드 위에 그려지는 가벼운 연출 묶음 (파티클, 궤적, 링, 숫자). 노드를 만들지 않고 배열로 관리해 가볍다.
## 원칙 0: 원·호·선은 Ortho 의 계단 모양, 파티클은 1~3px 정사각형.

const MAX_PARTICLES := 600
var particles: Array = []   # [pos, vel, life, max_life, color, size]
var arcs: Array = []
var rings: Array = []
var lines: Array = []
var glows: Array = []
var numbers: Array = []
var debug: Array = []
var shapes: Array = []      # 7단계 [7]: 각진 공격 이펙트 {kind: crescent/beam/square, …}
var font: Font
var font_small: Font

func _ready() -> void:
	z_index = 50
	font = load("res://assets/fonts/Galmuri11.ttf")
	font_small = load("res://assets/fonts/Galmuri9.ttf")
	Fx.layer = self

func _exit_tree() -> void:
	if Fx.layer == self: Fx.layer = null

func add_number(pos: Vector2, s: String, kind: String) -> void:
	var col := Color.WHITE
	var size := 11
	match kind:
		"crit": col = Color(1, 0.86, 0.2); size = 16
		"taken": col = Color(1, 0.3, 0.3)
		"heal": col = Color(0.4, 1, 0.5)
		"dot": col = Color(0.85, 0.75, 1.0); size = 10
		"block": col = Color(0.6, 0.8, 1.0)
	numbers.append({"pos": pos + Vector2(randf_range(-4, 4), -10), "s": s, "col": col, "size": size, "life": 0.75, "max": 0.75, "vy": -40.0})

func add_text(pos: Vector2, s: String, col: Color) -> void:
	numbers.append({"pos": pos + Vector2(0, -14), "s": s, "col": col, "size": 11, "life": 0.9, "max": 0.9, "vy": -22.0})

func add_burst(pos: Vector2, col: Color, count: int, speed: float, life: float, size: float) -> void:
	var q: float = Gfx.num("particles", 1.0)
	count = int(ceil(count * q))
	for i in count:
		if particles.size() >= MAX_PARTICLES: particles.pop_front()
		var a := randf() * TAU
		var v := Vector2.from_angle(a) * speed * randf_range(0.3, 1.0)
		var l := life * randf_range(0.6, 1.0)
		particles.append([pos, v, l, l, col, size])

func add_sparks(pos: Vector2, dir: Vector2, col: Color) -> void:
	for i in 7:
		if particles.size() >= MAX_PARTICLES: particles.pop_front()
		var a := dir.angle() + randf_range(-0.9, 0.9)
		var v := Vector2.from_angle(a) * randf_range(60, 160)
		particles.append([pos, v, 0.22, 0.22, col, 1.0])

func add_arc(c: Vector2, r: float, a0: float, a1: float, col: Color, w: float, life: float) -> void:
	arcs.append({"c": c, "r": r, "a0": a0, "a1": a1, "col": col, "w": w, "life": life, "max": life})

## 각진 반달 (베기): c 중심, r 바깥 반지름, ang 가운데 방향, half 반각, thick 가운데 두께. 칸 g px 격자로 채움 → 큰 계단
func add_crescent(c: Vector2, r: float, ang: float, half: float, thick: float, col: Color, life: float, g := 2.0) -> void:
	shapes.append({"kind": "crescent", "c": c.round(), "r": r, "ang": ang, "half": half, "thick": thick, "col": col, "life": life, "max": life, "g": g})

## 찌르기 빛줄기: a 에서 dir 로 길이 L, 두께 w, 끝은 계단으로 좁아짐
func add_beam(a: Vector2, dir: Vector2, L: float, w: float, col: Color, life: float, g := 2.0) -> void:
	shapes.append({"kind": "beam", "c": a.round(), "dir": dir.normalized(), "L": L, "w": w, "col": col, "life": life, "max": life, "g": g})

## 사각 충격파: 바닥에 퍼지는 정사각형 고리
func add_square_wave(c: Vector2, r: float, col: Color, life: float, w := 2.0) -> void:
	shapes.append({"kind": "square", "c": c.round(), "r": r, "col": col, "life": life, "max": life, "w": w})

func add_ring(c: Vector2, r: float, col: Color, life: float, w: float) -> void:
	rings.append({"c": c, "r": r, "col": col, "life": life, "max": life, "w": w})

func add_line(a: Vector2, b: Vector2, col: Color, w: float, life: float) -> void:
	lines.append({"a": a, "b": b, "col": col, "w": w, "life": life, "max": life})

func add_glow(p: Vector2, r: float, col: Color, life: float) -> void:
	glows.append({"p": p, "r": r, "col": col, "life": life, "max": life})

func add_debug(shape: Dictionary, col: Color) -> void:
	debug.append({"shape": shape, "col": col, "life": 0.1})

func _physics_process(delta: float) -> void:
	var dt := Clock.dt(delta, true)
	if dt <= 0.0:
		queue_redraw(); return
	for p in particles:
		p[0] += p[1] * dt
		p[1] *= 0.92
		p[2] -= dt
	particles = particles.filter(func(p): return p[2] > 0)
	for arr in [arcs, rings, lines, glows, numbers, debug, shapes]:
		for e in arr: e.life -= dt
	for n in numbers:
		n.pos.y += n.vy * dt
		n.vy *= 0.9
	arcs = arcs.filter(func(e): return e.life > 0)
	rings = rings.filter(func(e): return e.life > 0)
	lines = lines.filter(func(e): return e.life > 0)
	glows = glows.filter(func(e): return e.life > 0)
	numbers = numbers.filter(func(e): return e.life > 0)
	debug = debug.filter(func(e): return e.life > 0)
	shapes = shapes.filter(func(e): return e.life > 0)
	queue_redraw()

## HDR 일 때 연출 색을 1.0 넘게 올려 글로우가 걸리게 한다 (data/graphics.json fx_emissive)
func _emit(c: Color) -> Color:
	if not Gfx.on("glow"): return c
	var k := float(Data.raw.graphics.fx_emissive)
	return Color(c.r * k, c.g * k, c.b * k, c.a)

func _draw() -> void:
	for g in glows:
		var t: float = g.life / g.max
		var c: Color = _emit(g.col); c.a *= t * 0.3
		Ortho.disc(self, g.p, g.r, c)
		c.a *= 1.6
		Ortho.disc(self, g.p, g.r * 0.45, c)
	for a in arcs:
		var t: float = a.life / a.max
		var c: Color = _emit(a.col); c.a *= t
		# 각진 베기 궤적: 계단 호 + 끝쪽 밝은 심
		Ortho.arc(self, a.c, a.r, a.a0, a.a1, c, a.w * (0.5 + t * 0.5))
		var c2 := Color(1, 1, 1, c.a * 0.8)
		Ortho.arc(self, a.c, a.r, lerp(a.a0, a.a1, 0.5), a.a1, c2, 1.0)
	for r in rings:
		var t: float = 1.0 - r.life / r.max
		var c: Color = _emit(r.col); c.a *= 1.0 - t
		Ortho.ring(self, r.c, r.r * (0.4 + 0.6 * t), c, r.w)
	for l in lines:
		var t: float = l.life / l.max
		var c: Color = _emit(l.col); c.a *= t
		Ortho.line(self, l.a, l.b, c, l.w * t + 1)
		Ortho.line(self, l.a, l.b, Color(1, 1, 1, c.a), maxf(1.0, l.w * 0.3 * t))
	for p in particles:
		var c: Color = _emit(p[4]); c.a *= clampf(p[2] / p[3] * 1.5, 0, 1)
		Ortho.square(self, p[0], p[5], c)          # 파티클은 1~3px 정사각형
	for d in debug:
		_draw_shape(d.shape, d.col)
	for sh in shapes: _draw_attack_shape(sh)
	for n in numbers:
		var t: float = n.life / n.max
		var c: Color = n.col; c.a = clampf(t * 2.0, 0, 1)
		if n.size >= 16 and Gfx.on("glow"): c = Color(c.r * 1.5, c.g * 1.5, c.b * 1.2, c.a)     # 치명타는 살짝 번짐
		var f := font if n.size >= 11 else font_small
		var age: float = n.max - n.life
		var k := 1.0 + 0.6 * clampf(1.0 - age / 0.12, 0, 1)        # 처음 0.12초 크게 튀었다 줄어듦
		var w := f.get_string_size(n.s, HORIZONTAL_ALIGNMENT_LEFT, -1, n.size).x
		draw_set_transform((n.pos).round(), 0, Vector2(k, k))
		var p := Vector2(-w / 2, 0).round()
		draw_string(f, p + Vector2(1, 1), n.s, HORIZONTAL_ALIGNMENT_LEFT, -1, n.size, Color(0, 0, 0.04, c.a * 0.8))
		draw_string_outline(f, p, n.s, HORIZONTAL_ALIGNMENT_LEFT, -1, n.size, 2, Color(0.03, 0.02, 0.06, c.a * 0.8))
		draw_string(f, p, n.s, HORIZONTAL_ALIGNMENT_LEFT, -1, n.size, c)
		draw_set_transform(Vector2.ZERO)

## 7단계 [7] 각진 공격 이펙트. 바깥(G) 은은하게, 가운데(W) 가장 밝게 (1.0 넘음 → 블룸).
## 사라지면서 얇아지고 바깥부터 투명해진다. 칸 격자(g px)로 채워 어느 방향이든 큰 직각 계단 (1px 지그재그 없음)
func _draw_attack_shape(e: Dictionary) -> void:
	var t: float = e.life / e.max                 # 1 → 0
	# 바깥(G) 은 1.0 아래 은은하게, 가운데(W) 만 1.0 넘게 (블룸) — 너무 밝으면 블룸이 덩어리로 번진다
	var outer: Color = e.col; outer.a = 0.5 * t
	var core := Color(1, 1, 1).lerp(e.col, 0.3); core.a = clampf(t * 1.6, 0, 1)
	if Gfx.on("glow"):
		var k := float(Data.raw.graphics.attack_fx.core_emit)
		core = Color(core.r * k, core.g * k, core.b * k, core.a)
	var g: float = e.get("g", 2.0)
	match e.kind:
		"square":
			var k := 1.0 - t
			var r: float = roundf(e.r * (0.35 + 0.65 * k))
			var w: float = maxf(1.0, roundf(e.w * t + 1))
			var c: Vector2 = e.c
			var col := outer; col.a = 0.8 * t
			draw_rect(Rect2(c.x - r, c.y - r * 0.6, 2 * r, w), col); draw_rect(Rect2(c.x - r, c.y + r * 0.6 - w, 2 * r, w), col)
			draw_rect(Rect2(c.x - r, c.y - r * 0.6, w, r * 1.2), col); draw_rect(Rect2(c.x + r - w, c.y - r * 0.6, w, r * 1.2), col)
		"crescent", "beam":
			var c: Vector2 = e.c
			var thin := 0.45 + 0.55 * t                  # 사라지며 얇아짐
			var reach: float = (e.r if e.kind == "crescent" else e.L) + g
			var n := int(ceil(reach / g))
			for iy in range(-n, n + 1):
				for ix in range(-n, n + 1):
					var p := Vector2(ix, iy) * g + Vector2(g, g) * 0.5
					var lvl := _shape_level(e, p, thin)
					if lvl == 0: continue
					draw_rect(Rect2(c + Vector2(ix, iy) * g, Vector2(g, g)), core if lvl == 2 else outer)

## 0 밖, 1 바깥 빛, 2 가운데 심
func _shape_level(e: Dictionary, p: Vector2, thin: float) -> int:
	if e.kind == "crescent":
		var d := p.length()
		var da := absf(wrapf(p.angle() - e.ang, -PI, PI))
		if da > e.half: return 0
		var k := 1.0 - pow(da / e.half, 1.5)        # 가운데 두껍고 양 끝 얇게
		var th: float = e.thick * k * thin
		if d > e.r or d < e.r - th: return 0
		var mid: float = e.r - th * 0.5
		return 2 if absf(d - mid) < th * 0.28 else 1
	var dir: Vector2 = e.dir
	var u := p.dot(dir)
	var v := absf(p.dot(dir.orthogonal()))
	if u < 0 or u > e.L: return 0
	var tip: float = minf(e.L * 0.3, 10.0)
	var w: float = e.w * 0.5 * thin
	if u > e.L - tip: w *= (e.L - u) / tip             # 끝은 좁아져 뾰족하게
	if v > w: return 0
	return 2 if v < w * 0.45 else 1

func _draw_shape(s: Dictionary, col: Color) -> void:
	var fill := col; fill.a = 0.25
	match s.type:
		"circle":
			draw_circle(s.c, s.r, fill)
			draw_arc(s.c, s.r, 0, TAU, 24, col, 1)
		"arc":
			var pts := PackedVector2Array([s.c])
			for i in 13: pts.append(s.c + Vector2.from_angle(s.dir - s.half + s.half * 2 * i / 12.0) * s.r)
			draw_colored_polygon(pts, fill)
			pts.append(s.c); draw_polyline(pts, col, 1)
		"line":
			var d: Vector2 = (s.b - s.a).normalized().orthogonal() * s.w * 0.5
			var pts := PackedVector2Array([s.a + d, s.b + d, s.b - d, s.a - d])
			draw_colored_polygon(pts, fill)
			pts.append(s.a + d); draw_polyline(pts, col, 1)
