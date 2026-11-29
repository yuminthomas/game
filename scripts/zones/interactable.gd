class_name Interactable
extends Node2D
## 상호작용(Space) 물체의 바탕: 포탈, 쉼터 등불, 제작대, 창고, 상자, 낡은 검.
## 플레이어가 가까이 오면 키 아이콘과 짧은 표시가 뜬다 (대화 없음).

@export var prompt := ""
@export var radius := 22.0

func _enter_tree() -> void:
	add_to_group("interactable")

func can_interact(_p: Node) -> bool:
	return true

func interact(_p: Node) -> void:
	pass

func player_near() -> bool:
	return Game.player != null and Game.player.global_position.distance_to(global_position) <= radius

func _draw_prompt(y := -30.0) -> void:
	if not player_near() or not can_interact(Game.player): return
	UITheme.fonts()
	var key := InputManager.key_label(InputManager.key_for("interact"))
	var s := "[%s] %s" % [key, prompt] if prompt != "" else "[%s]" % key
	var w := UITheme.font_small.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	draw_string_outline(UITheme.font_small, Vector2(-w / 2, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(0.05, 0.03, 0.1, 0.9))
	draw_string(UITheme.font_small, Vector2(-w / 2, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 0.97, 0.85))
