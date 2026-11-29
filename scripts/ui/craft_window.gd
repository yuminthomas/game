class_name CraftWindow
extends GameWindow
## 메리디안 제작대 (GDD 9-5): 대화 없이 창만 열린다. 탭 구성만 먼저 두고 기능은 8단계에서 채운다.

func _init() -> void:
	super._init("craft", "메리디안 제작대", Vector2(190, 70))

func _ready() -> void:
	super._ready()
	var tabs := TabBar.new()
	tabs.focus_mode = Control.FOCUS_NONE
	for t in ["제작", "강화", "분해", "옵션 재설정", "물약 강화", "스킬서 변환"]: tabs.add_tab(t)
	body.add_child(tabs)
	var l := UITheme.label("오래된 작업대에 손때 묻은 연장이 그대로 놓여 있다.\n\n(제작·강화·분해는 8단계에서 열립니다)", 10, UITheme.TEXT_DIM)
	l.custom_minimum_size = Vector2(250, 80)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(l)
