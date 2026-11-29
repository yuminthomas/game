class_name Butterfly
extends Node2D
## 나비 (낮에만). 집 주변을 느리게 맴돈다.

@export var color_index := 0
var home := Vector2.ZERO
var t := 0.0
var target := Vector2.ZERO
const COLORS := [Color("ee8aa5"), Color("ffd96a"), Color("fbf6e9"), Color("a37ad0")]

func _ready() -> void:
	home = position
	target = home
	t = randf() * 10.0
	z_index = 30

func _process(delta: float) -> void:
	t += delta
	visible = DayNight.is_day() if DayNight else true
	if position.distance_to(target) < 4: target = home + Vector2(randf_range(-40, 40), randf_range(-30, 30))
	position = position.move_toward(target, 14.0 * delta) + Vector2(0, sin(t * 6.0) * 0.15)
	queue_redraw()

func _draw() -> void:
	var c: Color = COLORS[color_index % 4]
	var flap := absf(sin(t * 14.0))
	draw_rect(Rect2(Vector2(-1 - flap * 2, -1), Vector2(1 + flap * 2, 2)).abs(), c)
	draw_rect(Rect2(Vector2(1, -1), Vector2(1 + flap * 2, 2)), c)
	draw_rect(Rect2(Vector2(0, -1), Vector2(1, 3)), Color("2a1f33"))
