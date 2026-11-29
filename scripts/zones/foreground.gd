extends Node2D
## 전경 레이어 (GDD 12-5): 화면 가장자리 앞쪽 나뭇가지. 카메라보다 조금 빠르게 움직여 깊이감을 준다.

const PARALLAX := 0.18

var _base := {}

func _ready() -> void:
	z_index = 60
	z_as_relative = false
	modulate = Color(0.22, 0.25, 0.3, 0.92)
	for c in get_children(): _base[c] = c.position

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null: return
	var center := cam.get_screen_center_position()
	for c in get_children():
		var b: Vector2 = _base.get(c, c.position)
		c.position = (b + (b - center) * PARALLAX).round()
