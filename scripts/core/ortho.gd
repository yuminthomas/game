class_name Ortho
extends RefCounted
## 원칙 0 (직선·직각) 공용 그리기 도구. 원·호·대각선을 '수평·수직 구간을 이은 계단'으로 바꿔 그린다.
## 계단 한 칸 크기 g 는 반지름에 비례(3px 이상)라 1px 지그재그가 생기지 않는다. 모든 좌표는 정수 픽셀로 맞춘다.
## 사용: Ortho.ring(self, c, r, col), Ortho.disc(...), Ortho.arc(...), Ortho.line(...), Ortho.diamond(...)

## 계단 크기: 작은 모양은 3px, 큰 모양은 반지름의 1/4 (최대 8px)
static func step_for(r: float) -> float:
	return clampf(roundf(r * 0.25), 3.0, 8.0)

static func _snap(p: Vector2, g: float, o: Vector2) -> Vector2:
	return o + ((p - o) / g).round() * g

## 점 목록을 계단 선으로: 점을 g 격자에 붙이고, 이웃한 두 점을 가로→세로(번갈아 세로→가로)로 잇는다.
static func stepped(pts: PackedVector2Array, g: float, origin := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	if pts.is_empty(): return out
	var prev := _snap(pts[0], g, origin).round()
	out.append(prev)
	for i in range(1, pts.size()):
		var p := _snap(pts[i], g, origin).round()
		if p == prev: continue
		if p.x != prev.x and p.y != prev.y:
			var corner := Vector2(p.x, prev.y) if i % 2 == 0 else Vector2(prev.x, p.y)
			out.append(corner)
		out.append(p)
		prev = p
	return _simplify(out)

## 한 줄 위의 가운데 점을 지운다 (다각형 삼각분할이 안정되게)
static func _simplify(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3: return pts
	var out := PackedVector2Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var a := out[out.size() - 1]
		var b := pts[i]
		var c := pts[i + 1]
		if (a.x == b.x and b.x == c.x) or (a.y == b.y and b.y == c.y): continue
		out.append(b)
	out.append(pts[pts.size() - 1])
	return out

static func circle_pts(c: Vector2, r: float, a0 := 0.0, a1 := TAU, n := 0) -> PackedVector2Array:
	if n <= 0: n = clampi(int(r * 0.6), 8, 32)
	var pts := PackedVector2Array()
	for i in n + 1:
		pts.append(c + Vector2.from_angle(lerpf(a0, a1, i / float(n))) * r)
	return pts

## 수평·수직 구간을 두께 w 의 직사각형으로 그린다 (모서리가 각지게 맞물림)
static func segs(ci: CanvasItem, pts: PackedVector2Array, col: Color, w := 1.0) -> void:
	var hw := floorf(w * 0.5)
	var wi := maxf(1.0, roundf(w))
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		if a.y == b.y:
			ci.draw_rect(Rect2(minf(a.x, b.x) - hw, a.y - hw, absf(b.x - a.x) + wi, wi), col)
		else:
			ci.draw_rect(Rect2(a.x - hw, minf(a.y, b.y) - hw, wi, absf(b.y - a.y) + wi), col)

## 계단 고리 (팔각형에 가까운 윤곽)
static func ring(ci: CanvasItem, c: Vector2, r: float, col: Color, w := 1.0) -> void:
	if r < 1.5:
		ci.draw_rect(Rect2(c.round() - Vector2(1, 1), Vector2(2, 2)), col); return
	segs(ci, stepped(circle_pts(c, r), step_for(r), c.round()), col, w)

## 채운 계단 원
static func disc(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if r < 2.5:
		var s := maxf(1.0, roundf(r * 2.0))
		ci.draw_rect(Rect2((c - Vector2(s, s) * 0.5).round(), Vector2(s, s)), col); return
	var pts := stepped(circle_pts(c, r), step_for(r), c.round())
	if pts.size() > 1 and pts[0] == pts[pts.size() - 1]: pts.remove_at(pts.size() - 1)
	if pts.size() >= 4: ci.draw_colored_polygon(pts, col)

## 계단 호 (베기 궤적 등)
static func arc(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, col: Color, w := 1.0) -> void:
	segs(ci, stepped(circle_pts(c, r, a0, a1), step_for(r), c.round()), col, w)

## 계단 선: 대각선이면 큰 계단으로
static func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 1.0, g := 4.0) -> void:
	var d := b - a
	var n := maxi(1, int(d.length() / (g * 1.5)))
	var pts := PackedVector2Array()
	for i in n + 1: pts.append(a.lerp(b, i / float(n)))
	segs(ci, stepped(pts, g, a.round()), col, w)

## 계단 마름모 (클릭 표시·결정 조각): 위·아래가 뾰족한 각진 마름모
static func diamond(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, filled := true, w := 1.0) -> void:
	var cc := c.round()
	# 꼭짓점 사이를 2단 계단으로 (한 번에 꺾지 않게)
	var fine := PackedVector2Array()
	var q := [cc + Vector2(0, -ry), cc + Vector2(rx * 0.5, -ry * 0.5), cc + Vector2(rx, 0), cc + Vector2(rx * 0.5, ry * 0.5), cc + Vector2(0, ry),
		cc + Vector2(-rx * 0.5, ry * 0.5), cc + Vector2(-rx, 0), cc + Vector2(-rx * 0.5, -ry * 0.5), cc + Vector2(0, -ry)]
	for p in q: fine.append(p)
	var pts := stepped(fine, 1.0, cc)
	if filled:
		var poly := pts.duplicate()
		if poly[0] == poly[poly.size() - 1]: poly.remove_at(poly.size() - 1)
		if poly.size() >= 4: ci.draw_colored_polygon(poly, col)
	else:
		segs(ci, pts, col, w)

## 정사각형 (파티클·빛 점): 1~3px
static func square(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var si := clampf(roundf(s), 1.0, 3.0)
	ci.draw_rect(Rect2((c - Vector2(si, si) * 0.5).round(), Vector2(si, si)), col)
