class_name Smooth
extends RefCounted
## 14단계 [5] 화면 해상도의 매끈한 UI·연출 도형 (도트가 아님): 몬스터 공격 예고처럼 얇고 깔끔한 안티앨리어스 선 + 반투명 채움 + 부드러운 빛.
## 모양은 우리 UI 와 같은 각진 사각(모서리를 깎은 팔각)·마름모, 둥근 빛은 원. 게임 세계 그림(지형·캐릭터·공격 이펙트)은 Ortho(도트) 그대로.

static func circle_pts(c: Vector2, r: float, n := 40) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n: pts.append(c + Vector2.from_angle(TAU * i / n) * r)
	return pts

## 각진 사각: 반폭 h, 모서리를 cut 만큼 깎은 팔각형
static func chamfer_pts(c: Vector2, h: float, cut: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(-h + cut, -h), c + Vector2(h - cut, -h), c + Vector2(h, -h + cut), c + Vector2(h, h - cut),
		c + Vector2(h - cut, h), c + Vector2(-h + cut, h), c + Vector2(-h, h - cut), c + Vector2(-h, -h + cut)])

## 마름모 (rx 가로 반, ry 세로 반 — 바닥에 눕히면 ry 를 작게)
static func diamond_pts(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -ry), c + Vector2(rx, 0), c + Vector2(0, ry), c + Vector2(-rx, 0)])

static func fill(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3 and col.a > 0.003: ci.draw_colored_polygon(pts, col)

static func outline(ci: CanvasItem, pts: PackedVector2Array, col: Color, w := 1.0) -> void:
	if pts.size() < 2 or col.a <= 0.003: return
	var p := pts.duplicate()
	p.append(pts[0])
	ci.draw_polyline(p, col, w, true)

## 부드러운 빛: 같은 모양을 점점 크게·옅게 겹친다 (make = func(scale) -> 점 목록)
static func glow(ci: CanvasItem, make: Callable, col: Color, layers := 4, spread := 0.22) -> void:
	for i in range(layers, 0, -1):
		var k := 1.0 + spread * i
		fill(ci, make.call(k), Color(col.r, col.g, col.b, col.a * 0.5 / (i + 1)))

static func disc(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	fill(ci, circle_pts(c, r), col)

static func ring(ci: CanvasItem, c: Vector2, r: float, col: Color, w := 1.0) -> void:
	outline(ci, circle_pts(c, r), col, w)

static func soft_disc(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	glow(ci, func(k): return circle_pts(c, r * k), col)
	disc(ci, c, r, Color(col.r, col.g, col.b, col.a * 0.6))
