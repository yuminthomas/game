class_name UIRoot
extends CanvasLayer
## UI 총괄: HUD, 창들, 툴팁, 알림, 스킬서 카드, 일시정지 메뉴. 창 단축키도 여기서 처리한다.

var root: Control
var hud: HUD
var touch: TouchControls
var portrait: Label
var windows := {}
var tooltip: PanelContainer
var tooltip_box: VBoxContainer
var picker: SkillbookPicker
var pause_menu: PauseMenu
var notice: Label
var _notice_t := 0.0
var bars: Array[ColorRect] = []     # 레터박스 (보스 시네마틱)
var backdrop: ColorRect             # 창 뒤 흐림·어둡게
var _backdrop_k := 0.0

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.ui = self
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.theme()
	add_child(root)
	hud = HUD.new()
	hud.ui = self
	root.add_child(hud)
	touch = TouchControls.new()
	touch.ui = self
	root.add_child(touch)
	# 창이 열리면 배경 게임 화면을 살짝 흐리고 어둡게 (중간·높음은 흐림, 낮음은 어둡게만)
	backdrop = ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bm := ShaderMaterial.new()
	bm.shader = load("res://assets/shaders/ui_backdrop.gdshader")
	backdrop.material = bm
	backdrop.visible = false
	root.add_child(backdrop)
	root.move_child(backdrop, 0)        # HUD 아래 (HUD 는 또렷하게)
	_add_window(InventoryWindow.new())
	_add_window(EquipmentWindow.new())
	_add_window(StatsWindow.new())
	_add_window(SkillsWindow.new())
	_add_window(KeyConfigWindow.new())
	_add_window(CraftWindow.new())
	_add_window(StorageWindow.new())
	_add_window(WorldMapWindow.new())
	_add_window(CodexWindow.new())
	portrait = UITheme.label("화면을 가로로 돌려 주세요", 16, Color.WHITE)
	portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var pbg := StyleBoxFlat.new(); pbg.bg_color = Color(0.05, 0.05, 0.1)
	portrait.add_theme_stylebox_override("normal", pbg)
	portrait.visible = false
	root.add_child.call_deferred(portrait)
	notice = UITheme.label("", 12, Color.WHITE)
	notice.add_theme_color_override("font_outline_color", Color.BLACK)
	notice.add_theme_constant_override("outline_size", 4)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.position = Vector2(0, 286)
	notice.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	notice.anchor_left = 0.0; notice.anchor_right = 1.0
	notice.offset_top = -74; notice.offset_bottom = -58; notice.offset_left = 0; notice.offset_right = 0
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(notice)
	picker = SkillbookPicker.new()
	picker.ui = self
	root.add_child(picker)
	pause_menu = PauseMenu.new()
	pause_menu.ui = self
	root.add_child(pause_menu)
	tooltip = PanelContainer.new()
	tooltip.add_theme_stylebox_override("panel", UITheme.tex_box("tip", 6, 5))
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.visible = false
	tooltip_box = VBoxContainer.new()
	tooltip_box.add_theme_constant_override("separation", 1)
	tooltip.add_child(tooltip_box)
	root.add_child(tooltip)
	for i in 2:
		var b := ColorRect.new()
		b.color = Color(0.0, 0.0, 0.02)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.anchor_left = 0.0; b.anchor_right = 1.0
		b.anchor_top = 0.0 if i == 0 else 1.0; b.anchor_bottom = b.anchor_top
		b.visible = false
		root.add_child(b)
		bars.append(b)
	Game.message.connect(show_notice)
	Game.data.item_logged.connect(func(t, c): hud.log_item(t, c))

## 창(또는 일시정지)이 하나라도 열려 있으면 배경을 흐리고 어둡게
func update_backdrop() -> void:
	var any := false
	for w in windows.values():
		if w.visible and w.modulate.a > 0.01 and not w.get_meta("closing", false): any = true
	if pause_menu and pause_menu.visible: any = false      # 일시정지 메뉴는 자체 어둡게
	var target := 1.0 if any else 0.0
	var tw := create_tween()
	tw.tween_method(func(k): _backdrop_k = k; backdrop.visible = k > 0.01; backdrop.material.set_shader_parameter("amount", k); backdrop.material.set_shader_parameter("blur", 1.0 if Gfx.on("ui_blur") else 0.0), _backdrop_k, target, 0.2)

## 레터박스: 위아래 검은 띠가 천천히 들어오고 나간다 (h = 화면 높이 비율)
func letterbox(on: bool, h := 0.11) -> void:
	var px := root.get_viewport_rect().size.y * h
	for i in 2:
		var b := bars[i]
		b.visible = true
		var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if i == 0:
			tw.tween_property(b, "offset_bottom", px if on else 0.0, 0.8)
		else:
			tw.tween_property(b, "offset_top", -px if on else 0.0, 0.8)
		if not on: tw.tween_callback(func(): b.visible = false)
	hud.modulate.a = 1.0
	create_tween().tween_property(hud, "modulate:a", 0.0 if on else 1.0, 0.5)

func _add_window(w: GameWindow) -> void:
	w.ui = self
	windows[w.window_id] = w
	root.add_child(w)

func window(id: String) -> GameWindow:
	return windows.get(id)

func _process(delta: float) -> void:
	var vs := root.get_viewport_rect().size
	if portrait:
		portrait.visible = Controls.is_mobile() and vs.y > vs.x * 1.05
		if portrait.visible:
			portrait.position = Vector2.ZERO
			portrait.size = vs
			if portrait.get_index() != root.get_child_count() - 1: portrait.move_to_front()
	if _notice_t > 0:
		_notice_t -= delta
		notice.modulate.a = clampf(_notice_t, 0, 1)
	if tooltip.visible and _tooltip_anchor.size != Vector2.ZERO:
		var vs2 := root.get_viewport_rect().size
		var tp := _tooltip_anchor.position + Vector2(_tooltip_anchor.size.x + 4, 0)
		if tp.x + tooltip.size.x > vs2.x: tp.x = _tooltip_anchor.position.x - tooltip.size.x - 4
		tp.y = clampf(tp.y, 0, maxf(0, vs2.y - tooltip.size.y))
		tooltip.position = tp.round()
	elif tooltip.visible:
		var m := root.get_global_mouse_position()
		var p := m + Vector2(10, 10)
		vs = root.get_viewport_rect().size
		if p.x + tooltip.size.x > vs.x: p.x = m.x - tooltip.size.x - 6
		if p.y + tooltip.size.y > vs.y: p.y = vs.y - tooltip.size.y
		p.x = maxf(0, p.x); p.y = maxf(0, p.y)
		tooltip.position = p.round()
	if picker.visible or DebugConsole.panel.visible: return
	if InputManager.consume("menu"):
		if pause_menu.visible: pause_menu.close()
		elif not _close_top_window(): pause_menu.open()
		return
	if get_tree().paused: return
	for pair in [["win_inventory", "inventory"], ["win_equipment", "equipment"], ["win_stats", "stats"], ["win_skills", "skills"]]:
		if InputManager.consume(pair[0]): windows[pair[1]].toggle()
	if InputManager.consume("win_keyconfig"): open_controls_config()
	if InputManager.consume("win_worldmap"): windows.worldmap.toggle()
	if InputManager.consume("win_codex"): windows.codex.toggle()
	if InputManager.consume("minimap"): hud.toggle_minimap()

## 조작 설정: PC 는 키 설정창(키보드 그림), 모바일은 버튼 배치 편집
func open_controls_config() -> void:
	if Controls.is_mobile(): touch.open_editor()
	else: windows.keyconfig.open_window()

func _input(event: InputEvent) -> void:
	# 모바일: 다른 곳을 누르면 고정 툴팁을 닫는다 (칸을 누르면 그 칸이 다시 띄운다)
	if event is InputEventScreenTouch and event.pressed and tooltip.visible:
		hide_tooltip()

func _close_top_window() -> bool:
	if detail:
		_close_detail(); return true
	if touch.editing:
		touch.close_editor(false); return true
	var top: GameWindow = null
	for c in root.get_children():
		if c is GameWindow and c.visible: top = c
	if top:
		top.close_window()
		return true
	return false

## 툴팁: 등급색 제목 띠, 금 구분선, 비교 ▲(초록)·▼(빨강), 고유 효과(◆)는 금 테두리 상자 (docs/ART_STYLE.md 8-3)
func show_tooltip(lines: Array) -> void:
	_fill_tip(tooltip_box, lines, 150)
	tooltip.size = Vector2.ZERO
	tooltip.visible = true
	tooltip.move_to_front()
	tooltip.modulate.a = 0.0
	create_tween().tween_property(tooltip, "modulate:a", 1.0, 0.08)

static func _tip_text(t: String) -> String:
	# 비교 표시 '(+12)' → '▲12', '(-3)' → '▼3'
	var re := RegEx.create_from_string("\\(([+-])([0-9.]+%?)\\)")
	var m := re.search(t)
	if m: t = t.replace(m.get_string(0), ("▲" if m.get_string(1) == "+" else "▼") + m.get_string(2))
	return t

func _fill_tip(box: VBoxContainer, lines: Array, width: float) -> void:
	for c in box.get_children(): c.queue_free()
	for i in lines.size():
		var ln = lines[i]
		var text: String = _tip_text(str(ln[0]))
		var col: Color = ln[1]
		if i == 0:
			# 제목 띠: 등급색으로 물든 어두운 띠 + 제목
			var band := PanelContainer.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(col.r * 0.28, col.g * 0.28, col.b * 0.32, 0.9)
			sb.border_color = Color(col.r, col.g, col.b, 0.85)
			sb.border_width_bottom = 1
			sb.set_content_margin_all(3)
			band.add_theme_stylebox_override("panel", sb)
			var t := UITheme.label(text, 12, col.lightened(0.15))
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.custom_minimum_size.x = width
			band.add_child(t)
			box.add_child(band)
			continue
		if i == 2 or text.begins_with("(현재 장착"): box.add_child(UITheme.divider())
		var l := UITheme.label(text, 10, col)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width
		if text.begins_with("◆"):
			# 고유 효과: 금 테두리 상자
			var pc := PanelContainer.new()
			var sb2 := StyleBoxFlat.new()
			sb2.bg_color = Color(0.25, 0.18, 0.05, 0.5)
			sb2.border_color = Color(1, 0.8, 0.4, 0.8)
			sb2.set_border_width_all(1)
			sb2.set_content_margin_all(3)
			pc.add_theme_stylebox_override("panel", sb2)
			l.custom_minimum_size.x = width - 6
			pc.add_child(l)
			box.add_child(pc)
		else:
			box.add_child(l)

func hide_tooltip() -> void:
	tooltip.visible = false
	_tooltip_anchor = Rect2()

var _tooltip_anchor := Rect2()
## 모바일: 툴팁을 마우스가 아니라 누른 칸 옆에 고정
func anchor_tooltip(r: Rect2) -> void:
	_tooltip_anchor = r

## 모바일 길게 누르기: 상세 정보 + 동작 버튼 (장착·사용·읽기·잠금·해제 …)
var detail: PanelContainer
func show_detail(slot: SlotBox) -> void:
	hide_tooltip()
	if detail: detail.queue_free()
	if not slot.tooltip_fn.is_valid(): return
	var lines: Array = slot.tooltip_fn.call()
	if lines.is_empty(): return
	detail = PanelContainer.new()
	detail.add_theme_stylebox_override("panel", UITheme.tex_box("tip", 6, 7))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	detail.add_child(v)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	v.add_child(tv)
	_fill_tip(tv, lines, 200)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	v.add_child(row)
	for a in slot.detail_actions():
		var cb: Callable = a[1]
		var b := UITheme.button(a[0], func(): cb.call(); _close_detail(), 12)
		b.custom_minimum_size = Vector2(60, 26)
		row.add_child(b)
	var close := UITheme.button("닫기", _close_detail, 12)
	close.custom_minimum_size = Vector2(60, 26)
	row.add_child(close)
	root.add_child(detail)
	detail.reset_size()
	var k := 1.5
	detail.scale = Vector2(k, k)
	var vs := root.get_viewport_rect().size
	detail.position = ((vs - detail.size * k) / 2).round()

func _close_detail() -> void:
	if detail:
		detail.queue_free()
		detail = null

func show_notice(text: String, color := Color.WHITE) -> void:
	notice.text = text
	notice.add_theme_color_override("font_color", color)
	_notice_t = 3.0
	notice.modulate.a = 1.0

## 스킬서 읽기 (인벤토리에서)
func read_skillbook(key: String) -> void:
	var pd := Game.data
	var need := pd.book_tier_level(key)
	if pd.level < need:
		show_notice("레벨 %d 부터 읽을 수 있습니다" % need, UITheme.RED); return
	var offers := pd.skillbook_offers(key)
	if offers.is_empty():
		show_notice("더 배울 수 있는 스킬이 없습니다", UITheme.TEXT_DIM); return
	pd.inv_books[key] -= 1
	if pd.inv_books[key] <= 0: pd.inv_books.erase(key)
	pd.changed.emit("inventory")
	picker.open(offers)
