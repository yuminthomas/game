class_name StorageBox
extends Interactable
## 창고 (GDD 9-6): 100칸.

func _ready() -> void:
	prompt = "창고"
	ZoneObjects.prop_sprite(self, "props/storage")
	ZoneObjects.solid_rect(self, Vector2(22, 8))

func interact(_p: Node) -> void:
	if Game.ui:
		Game.ui.window("storage").open_window()
		Game.ui.window("inventory").open_window()

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	_draw_prompt(-26)
