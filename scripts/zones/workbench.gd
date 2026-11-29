class_name Workbench
extends Interactable
## 메리디안 제작대 (GDD 9-5): 대화 없이 창만 열린다. 제작·강화·분해는 8단계에서 채운다.

func _ready() -> void:
	prompt = "제작대"
	ZoneObjects.prop_sprite(self, "props/workbench")
	ZoneObjects.solid_rect(self, Vector2(38, 8))

func interact(_p: Node) -> void:
	if Game.ui: Game.ui.window("craft").open_window()

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	_draw_prompt(-30)
