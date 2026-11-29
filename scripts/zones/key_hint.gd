class_name KeyHint
extends Node2D
## 바닥에 튼 키 아이콘 (GDD 10-4 깨어난 풀밭: 글 없이 아이콘만). 키 설정을 바꾸면 따라 바뀐다.

## 쉼표로 구분한 기능 이름 (예: "move" 또는 "attack,dash"). 배열 대신 문자열: 웹 내보내기에서 배열 값이 기본값으로 돌아가는 문제를 피함
@export var action_list := "move"
var actions: PackedStringArray:
	get: return action_list.split(",", false)

func _ready() -> void:
	z_index = -7
	z_as_relative = false
	InputManager.bindings_changed.connect(queue_redraw)

func _draw() -> void:
	UITheme.fonts()
	var x := -actions.size() * 22.0
	for a in actions:
		var r := Rect2(Vector2(x, -9), Vector2(40, 18))
		draw_rect(r, Color(0.1, 0.08, 0.16, 0.28))
		draw_rect(r, Color(0.93, 0.89, 0.72, 0.45), false, 1)
		if a == "move":
			var ks := "←↑↓→" if not InputManager.wasd else "WASD"
			draw_string(UITheme.font_small, r.position + Vector2(4, 13), ks, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.7))
		else:
			draw_texture(SpriteFactory.action_icon(a), r.position + Vector2(2, 1), Color(1, 1, 1, 0.85))
			draw_string(UITheme.font_small, r.position + Vector2(21, 13), InputManager.key_label(InputManager.key_for(a)), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.75))
		x += 44
