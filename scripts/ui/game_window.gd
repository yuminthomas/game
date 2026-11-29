class_name GameWindow
extends PanelContainer
## 드래그로 옮길 수 있고 위치를 기억하는 창 (메이플식, GDD 12-1). 열고 닫을 때 페이드 + 살짝 커짐.
## 모바일: 화면 가운데 큰 패널 (확대 + 넘치면 스크롤), 닫기 버튼 크게, 드래그 이동 없음.

var window_id := ""
var title_label: Label
var body: VBoxContainer
var scroll: ScrollContainer
var close_btn: Button
var _dragging := false
var _drag_off := Vector2.ZERO
var default_pos := Vector2(40, 40)
var ui: UIRoot
var _open_scale := Vector2.ONE

func _init(id: String, title: String, pos := Vector2(40, 40)) -> void:
	window_id = id
	default_pos = pos
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UITheme.theme()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	add_child(v)
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(bar)
	bar.add_child(UITheme.gem_rect())
	title_label = UITheme.label(title, 12, UITheme.GOLD_HI)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.add_child(title_label)
	close_btn = UITheme.button("×", close_window, 11)
	close_btn.custom_minimum_size = Vector2(14, 14)
	bar.add_child(close_btn)
	v.add_child(UITheme.divider())
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	v.add_child(scroll)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	scroll.add_child(body)
	body.minimum_size_changed.connect(_fit_deferred)
	visible = false

func _ready() -> void:
	position = Settings.window_pos(window_id, default_pos)
	Controls.mode_changed.connect(func(_m): if visible: _fit())
	get_viewport().size_changed.connect(func(): if visible: _fit())
	_clamp()

func _gui_input(event: InputEvent) -> void:
	if Controls.is_mobile(): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			move_to_front()
			if event.position.y < 18:
				_dragging = true
				_drag_off = event.position
				accept_event()
		elif _dragging:
			_dragging = false
			Settings.set_window_pos(window_id, position)
	elif event is InputEventMouseMotion and _dragging:
		position = (get_global_mouse_position() - _drag_off).round()
		_clamp()
		accept_event()

func _clamp() -> void:
	if Controls.is_mobile(): return
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(640, 360)
	position.x = clampf(position.x, 0, maxf(0, vp.x - size.x))
	position.y = clampf(position.y, 0, maxf(0, vp.y - 20))

var _fit_pending := false
func _fit_deferred() -> void:
	if visible and not _fit_pending:
		_fit_pending = true
		_fit.call_deferred()

## 크기 맞추기: PC 는 내용 크기 그대로, 모바일은 화면 가운데에 확대해 띄우고 넘치면 스크롤
func _fit() -> void:
	_fit_pending = false
	var body_min := body.get_combined_minimum_size()
	var mobile := Controls.is_mobile()
	close_btn.custom_minimum_size = Vector2(24, 20) if mobile else Vector2(14, 14)
	if not mobile:
		scale = Vector2.ONE
		_open_scale = Vector2.ONE
		scroll.custom_minimum_size = body_min
		reset_size()
		_clamp()
		return
	var vs := get_viewport_rect().size
	var m := Controls.safe_margins()
	var avail := vs - Vector2(m.position.x + m.end.x, m.position.y + m.end.y) - Vector2(12, 12)
	var k := clampf(minf(float(Data.bal("control.mobile_ui_scale", 2.0)), avail.x / maxf(1.0, body_min.x + 16)), 1.0, 2.5)
	var header := 40.0    # 제목 줄 + 구분선 + 틀 여백
	var h := minf(body_min.y, avail.y / k - header)
	scroll.custom_minimum_size = Vector2(body_min.x + 8, h)
	reset_size()
	scale = Vector2(k, k)
	_open_scale = scale
	pivot_offset = Vector2.ZERO
	position = (m.position + (avail - size * k) / 2 + Vector2(6, 6)).round()

func toggle() -> void:
	if visible: close_window()
	else: open_window()

func open_window() -> void:
	if visible: return
	visible = true
	move_to_front()
	refresh()
	_fit()
	Audio.ui("ui_open")
	if ui: ui.update_backdrop()
	# 열기: 0.18초 페이드 + 살짝 튀며 커짐 (docs/ART_STYLE.md 8-3)
	modulate.a = 0.0
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	var target := _open_scale
	pivot_offset = size / 2 if not Controls.is_mobile() else Vector2.ZERO
	scale = target * 0.92
	tw.parallel().tween_property(self, "scale", target, 0.22)
	# 모바일은 한 번에 창 하나 (화면 전체 패널)
	if Controls.is_mobile() and ui:
		for w in ui.windows.values():
			if w != self and w.visible and not w.get_meta("companion", false): w.close_window()

func close_window() -> void:
	if not visible: return
	if ui: ui.hide_tooltip()
	Audio.ui("ui_close")
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.parallel().tween_property(self, "scale", _open_scale * 0.95, 0.12)
	tw.tween_callback(func():
		visible = false
		scale = _open_scale
		if ui: ui.update_backdrop())

func refresh() -> void:
	pass
