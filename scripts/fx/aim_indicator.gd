class_name AimIndicator
extends Node2D
## 조준 표시: 방향 스킬은 화살표, 위치 지정 스킬은 원. PC '누르면 범위 표시' 와 모바일 드래그 조준이 쓴다.

var active := false
var origin := Vector2.ZERO
var dir := Vector2.RIGHT
var point = null           # Vector2 면 원, null 이면 방향
var radius := 24.0
var length := 80.0
var cancel := false        # 취소 영역 위 (붉게)

func _ready() -> void:
	z_index = 45

func show_dir(o: Vector2, d: Vector2, len := 80.0) -> void:
	active = true; origin = o; dir = d.normalized(); point = null; length = len
	queue_redraw()

func show_point(o: Vector2, p: Vector2, r: float) -> void:
	active = true; origin = o; point = p; radius = r
	queue_redraw()

func hide_it() -> void:
	if active:
		active = false
		queue_redraw()

func _draw() -> void:
	if not active: return
	var col := Color(1, 0.35, 0.35, 0.8) if cancel else Color(0.75, 0.95, 1.0, 0.8)
	var fill := Color(col.r, col.g, col.b, 0.22)
	var o := origin + Vector2(0, -6)
	# 14단계 [5]: 조준 표시는 UI — 화면 해상도의 매끈한 선·반투명 채움 (Smooth)
	if point != null:
		draw_line(o, point, Color(col.r, col.g, col.b, 0.35), 1.0, true)
		Smooth.disc(self, point, radius, fill)
		Smooth.ring(self, point, radius, col, 1.2)
		Smooth.fill(self, Smooth.diamond_pts(point, 2.0, 2.0), col)
	else:
		var end := o + dir * length
		var side := dir.orthogonal()
		Smooth.fill(self, PackedVector2Array([o + side * 3.5, end + side * 3.5, end - side * 3.5, o - side * 3.5]), fill)
		draw_line(o, end, col, 1.5, true)
		draw_polyline(PackedVector2Array([end - dir * 8 + side * 7, end, end - dir * 8 - side * 7]), col, 1.5, true)
