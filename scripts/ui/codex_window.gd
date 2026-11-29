class_name CodexWindow
extends GameWindow
## 도감 (J): 몬스터 / 무기 / 벽화 / 크로노놀리스의 기억. 지금은 만난 몬스터와 가진 적 있는 무기만 기록한다.

var tabs: TabBar
var list: VBoxContainer
var tab := 0

func _init() -> void:
	super._init("codex", "도감", Vector2(180, 40))

func _ready() -> void:
	super._ready()
	tabs = TabBar.new()
	tabs.focus_mode = Control.FOCUS_NONE
	for t in ["몬스터", "무기", "벽화", "기억"]: tabs.add_tab(t)
	tabs.tab_changed.connect(func(i): tab = i; refresh())
	body.add_child(tabs)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	body.add_child(list)

func refresh() -> void:
	if list == null: return
	for c in list.get_children(): c.queue_free()
	var pd := Game.data
	match tab:
		0:
			for id in Data.monsters:
				if id in ["dummy", "test_brute"]: continue
				var m: Dictionary = Data.monsters[id]
				var seen: bool = pd.flags.get("seen_" + id, false)
				list.add_child(UITheme.label(("%s  Lv%d" % [m.name, m.level]) if seen else "??? (아직 만나지 못함)", 11, Color.WHITE if seen else UITheme.TEXT_DIM))
				if seen: list.add_child(UITheme.label(m.get("_note", "").split(".")[0].replace("GDD 10-5: ", ""), 9, UITheme.TEXT_DIM))
		1:
			var n := 0
			for w in Data.weapons.values():
				if pd.flags.get("owned_" + w.id, false):
					list.add_child(UITheme.label("%s  (%s·%s)" % [w.name, Data.grades[w.grade].name, Data.class_name_ko(w.class)], 10, Data.grade_color(w.grade)))
					n += 1
			list.add_child(UITheme.label("가진 적 있는 무기 %d / %d" % [n, Data.weapons.size()], 9, UITheme.TEXT_DIM))
		_:
			list.add_child(UITheme.label("아직 찾은 것이 없다.", 10, UITheme.TEXT_DIM))
