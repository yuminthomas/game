class_name StorageWindow
extends GameWindow
## 창고 (GDD 9-6): 100칸. 인벤토리 장비 칸과 서로 끌어다 옮긴다. 우클릭 = 인벤토리로 꺼내기.

var grid: GridContainer
var bag: GridContainer

func _init() -> void:
	super._init("storage", "창고", Vector2(150, 30))

func _ready() -> void:
	super._ready()
	grid = GridContainer.new()
	grid.columns = 10
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	body.add_child(grid)
	# 모바일은 창이 하나씩만 뜨므로 가방 칸을 이 창 안에 같이 보여 준다 (끌어서 주고받기)
	body.add_child(UITheme.label("가방", 10, UITheme.GOLD.lightened(0.3)))
	bag = GridContainer.new()
	bag.columns = 12
	bag.add_theme_constant_override("h_separation", 2)
	bag.add_theme_constant_override("v_separation", 2)
	body.add_child(bag)
	body.add_child(UITheme.label("끌어서 주고받기  ·  우클릭(모바일: 두 번 탭): 옮기기", 9, UITheme.TEXT_DIM))
	Game.data.changed.connect(func(w): if visible and w == "inventory": refresh())

func refresh() -> void:
	if grid == null: return
	for c in grid.get_children(): c.queue_free()
	var pd := Game.data
	for i in pd.storage.size():
		var b := SlotBox.new(Vector2(18, 18))
		b.ui = ui
		var it = pd.storage[i]
		var idx := i
		b.accept = func(d): return d is Dictionary and d.get("type") in ["item", "store"]
		b.on_drop = func(d): _drop(idx, d)
		if it != null:
			b.icon = SpriteFactory.item_icon(it.id)
			b.border = Data.grade_color(it.grade).darkened(0.2)
			b.payload = {"type": "store", "index": i, "item": it}
			b.tooltip_fn = func(): return Items.tooltip_lines(it, {}, pd)
			b.on_click = func(btn, _dbl): if btn == MOUSE_BUTTON_RIGHT: _take(idx)
			b.action_label = "꺼내기"
		grid.add_child(b)
	for c in bag.get_children(): c.queue_free()
	for i in pd.inv_equip.size():
		var b := SlotBox.new(Vector2(18, 18))
		b.ui = ui
		var it = pd.inv_equip[i]
		var idx := i
		b.accept = func(d): return d is Dictionary and d.get("type") in ["item", "store"]
		b.on_drop = func(d): _drop_bag(idx, d)
		if it != null:
			b.icon = SpriteFactory.item_icon(it.id)
			b.border = Data.grade_color(it.grade).darkened(0.2)
			b.payload = {"type": "item", "from": "inv", "index": i, "item": it}
			b.tooltip_fn = func(): return Items.tooltip_lines(it, {}, pd)
			b.on_click = func(btn, _dbl): if btn == MOUSE_BUTTON_RIGHT: _put(idx)
			b.action_label = "맡기기"
		bag.add_child(b)

func _drop(i: int, d: Dictionary) -> void:
	var pd := Game.data
	if d.type == "item":
		var a = pd.inv_equip[d.index]
		pd.inv_equip[d.index] = pd.storage[i]
		pd.storage[i] = a
	elif d.type == "store":
		var a = pd.storage[d.index]
		pd.storage[d.index] = pd.storage[i]
		pd.storage[i] = a
	pd.changed.emit("inventory")

func _drop_bag(i: int, d: Dictionary) -> void:
	var pd := Game.data
	if d.type == "store":
		var a = pd.storage[d.index]
		pd.storage[d.index] = pd.inv_equip[i]
		pd.inv_equip[i] = a
	elif d.type == "item":
		var a = pd.inv_equip[d.index]
		pd.inv_equip[d.index] = pd.inv_equip[i]
		pd.inv_equip[i] = a
	pd.changed.emit("inventory")

func _put(i: int) -> void:
	var pd := Game.data
	var slot := pd.storage.find(null)
	if slot < 0:
		ui.show_notice("창고가 가득 찼습니다", UITheme.RED); return
	pd.storage[slot] = pd.inv_equip[i]
	pd.inv_equip[i] = null
	pd.changed.emit("inventory")

func _take(i: int) -> void:
	var pd := Game.data
	var slot := pd.inv_equip.find(null)
	if slot < 0:
		ui.show_notice("인벤토리가 가득 찼습니다", UITheme.RED); return
	pd.inv_equip[slot] = pd.storage[i]
	pd.storage[i] = null
	pd.changed.emit("inventory")
