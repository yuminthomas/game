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
	if point != null:
		draw_line(o, point, Color(col.r, col.g, col.b, 0.35), 1)
		draw_circle(point, radius, fill)
		draw_arc(point, radius, 0, TAU, 32, col, 1)
		draw_circle(point, 1.5, col)
	else:
		var end := o + dir * length
		var side := dir.orthogonal() * 7
		draw_colored_polygon(PackedVector2Array([o + side * 0.5, end + side * 0.5, end - side * 0.5, o - side * 0.5]), fill)
		draw_line(o, end, col, 2)
		draw_line(end, end - dir * 8 + side, col, 2)
		draw_line(end, end - dir * 8 - side, col, 2)
