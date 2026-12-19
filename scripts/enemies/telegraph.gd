class_name EnemyTelegraph
extends Node2D
## 11단계 [4] 몬스터 공격 예고 (바닥): 판정과 같은 모양(Enemy.attack_geom)을 화면 해상도의 매끈한 도형으로 그린다.
## 반투명 채움 + 또렷한 테두리 + 공격 시점까지 안쪽에서 차오르는 진행 채움. 일반은 주황 → 빨강으로 짙어지고,
## 패링 불가(unblockable)는 진한 빨강 + 깜빡임. 색은 1.0 아래로 둬 블룸이 걸리지 않는다. 값은 data/graphics.json telegraph.
## 모양: 부채꼴(근접), 직선 띠(돌진·투사체), 원(둘레 전체 공격). 그림자보다 위·물체보다 아래 바닥 층에 그린다.

var enemy: Node2D

func _ready() -> void:
	z_index = int(Data.raw.graphics.telegraph.z)
	z_as_relative = false
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	if enemy == null or enemy.dead or enemy.ai != Enemy.A.TELEGRAPH: return
	var a: Dictionary = enemy.cur_attack
	if a.has("summon"): return          # 졸개 부르기는 바닥 예고 없음 (몸 빛으로만)
	var cfg: Dictionary = Data.raw.graphics.telegraph
	var k := clampf(enemy.ai_t / maxf(0.01, float(a.telegraph)), 0.0, 1.0)
	var red: bool = a.get("unblockable", false)
	var c: Color
	if red:
		c = _c(cfg.unblockable)
		c.a = 1.0 - float(cfg.blink_depth) * (0.5 + 0.5 * sin(enemy.ai_t * float(cfg.blink_speed)))
	else:
		c = _c(cfg.normal).lerp(_c(cfg.danger), k)
	var g: Dictionary = enemy.attack_geom(a)
	var w := float(cfg.edge_width)
	draw_set_transform(Vector2.ZERO, enemy.facing.angle())
	if a.get("projectile", false):
		_band(float(g.length), float(g.width), k, c, cfg, w)
	else:
		var R := float(g.radius) + float(g.travel)
		var half := deg_to_rad(float(g.arc_deg)) * 0.5
		if float(g.arc_deg) >= float(cfg.circle_from_deg):
			_fan(R, PI, k, c, cfg, w)
		elif float(g.travel) > float(g.radius) * float(cfg.band_from_travel):
			_band(R, 2.0 * float(g.radius) * sin(minf(half, PI * 0.5)), k, c, cfg, w)
		else:
			_fan(R, half, k, c, cfg, w)
	draw_set_transform(Vector2.ZERO)

func _c(v: Array) -> Color:
	return Color(v[0], v[1], v[2])

func _arc_pts(r: float, half: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		pts.append(Vector2.from_angle(-half + 2.0 * half * i / n) * r)
	return pts

func _fan(R: float, half: float, k: float, c: Color, cfg: Dictionary, w: float) -> void:
	var n := int(cfg.segments)
	var full := half >= PI - 0.001
	var outer := _arc_pts(R, half, n)
	var poly := PackedVector2Array() if full else PackedVector2Array([Vector2.ZERO])
	poly.append_array(outer)
	if full: poly.remove_at(poly.size() - 1)
	draw_colored_polygon(poly, Color(c.r, c.g, c.b, float(cfg.fill_alpha) * c.a))
	# 진행: 안쪽에서부터 반지름이 차오른다
	if k > 0.02:
		var inner := PackedVector2Array() if full else PackedVector2Array([Vector2.ZERO])
		inner.append_array(_arc_pts(R * k, half, n))
		if full: inner.remove_at(inner.size() - 1)
		draw_colored_polygon(inner, Color(c.r, c.g, c.b, float(cfg.progress_alpha) * c.a))
	var edge := poly.duplicate()
	edge.append(poly[0])
	draw_polyline(edge, Color(c.r, c.g, c.b, float(cfg.edge_alpha) * c.a), w, true)

func _band(L: float, width: float, k: float, c: Color, cfg: Dictionary, w: float) -> void:
	var hw := width * 0.5
	var rect := PackedVector2Array([Vector2(0, -hw), Vector2(L, -hw), Vector2(L, hw), Vector2(0, hw)])
	draw_colored_polygon(rect, Color(c.r, c.g, c.b, float(cfg.fill_alpha) * c.a))
	if k > 0.02:
		draw_colored_polygon(PackedVector2Array([Vector2(0, -hw), Vector2(L * k, -hw), Vector2(L * k, hw), Vector2(0, hw)]), Color(c.r, c.g, c.b, float(cfg.progress_alpha) * c.a))
	var edge := rect.duplicate()
	edge.append(rect[0])
	draw_polyline(edge, Color(c.r, c.g, c.b, float(cfg.edge_alpha) * c.a), w, true)
