class_name Pathing
extends RefCounted
## 클릭 이동 길찾기: 구역의 정적 충돌체(숲 띠, 물, 나무 밑동, 집 …)를 8px 격자로 굽고 AStarGrid2D 로 길을 찾는다.
## 찾은 길은 시야가 트인 구간을 건너뛰어(문자열 당기기) 지그재그를 줄인다.

const CELL := 8
const INFLATE := 5.0          # 플레이어 몸 반지름만큼 장애물을 키운다

var grid := AStarGrid2D.new()
var size := Vector2i.ZERO
var origin := Vector2.ZERO

func build(zone: Node, bounds: Rect2) -> void:
	origin = bounds.position
	size = Vector2i(ceil(bounds.size.x / CELL), ceil(bounds.size.y / CELL))
	grid = AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, size)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = origin + Vector2(CELL, CELL) * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for cs in zone.find_children("*", "CollisionShape2D", true, false):
		var body := cs.get_parent()
		if not body is StaticBody2D or (body.collision_layer & 4) == 0 or cs.disabled: continue
		var c: Vector2 = cs.global_position
		var shape: Shape2D = cs.shape
		var r := Rect2()
		if shape is RectangleShape2D:
			r = Rect2(c - shape.size / 2, shape.size)
		elif shape is CircleShape2D:
			r = Rect2(c - Vector2.ONE * shape.radius, Vector2.ONE * shape.radius * 2)
		else:
			continue
		r = r.grow(INFLATE)
		var a := to_cell(r.position)
		var b := to_cell(r.end)
		for y in range(maxi(0, a.y), mini(size.y, b.y + 1)):
			for x in range(maxi(0, a.x), mini(size.x, b.x + 1)):
				grid.set_point_solid(Vector2i(x, y))

func to_cell(p: Vector2) -> Vector2i:
	return Vector2i(floor((p.x - origin.x) / CELL), floor((p.y - origin.y) / CELL))

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y

func solid(c: Vector2i) -> bool:
	return not in_bounds(c) or grid.is_point_solid(c)

func nearest_free(c: Vector2i, maxr := 8) -> Vector2i:
	if not solid(c): return c
	for r in range(1, maxr + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r: continue
				var cc := c + Vector2i(dx, dy)
				if not solid(cc): return cc
	return Vector2i(-1, -1)

## from → to 의 길 (월드 좌표, 시작점 제외). 갈 수 없으면 빈 배열.
func find(from: Vector2, to: Vector2) -> PackedVector2Array:
	if size == Vector2i.ZERO: return PackedVector2Array([to])
	var a := nearest_free(to_cell(from), 3)
	var b := nearest_free(to_cell(to))
	if a.x < 0 or b.x < 0: return PackedVector2Array()
	var pts := grid.get_point_path(a, b, true)
	if pts.is_empty(): return pts
	# 목표가 열린 칸이면 정확한 클릭 지점으로 끝낸다
	if not solid(to_cell(to)): pts[pts.size() - 1] = to
	return smooth(from, pts)

func line_clear(a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	var steps := int(d / 3.0) + 1
	for i in steps + 1:
		if solid(to_cell(a.lerp(b, i / float(steps)))): return false
	return true

func smooth(from: Vector2, pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cur := from
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and not line_clear(cur, pts[j]): j -= 1
		out.append(pts[j])
		cur = pts[j]
		i = j + 1
	return out
