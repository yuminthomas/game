class_name SlotBox
extends Control
## 아이콘 칸 하나 (인벤토리, 장비, 스킬, 퀵슬롯, 키보드 키). 드래그·드롭·클릭·툴팁을 콜백으로 연결한다.

var icon: Texture2D
var border := UITheme.GOLD_DIM
var count_text := ""
var key_text := ""
var corner_text := ""
var dim := false
var silhouette := false
var cooldown := 0.0          # 0~1 남은 비율
var is_new := false
var locked := false
var highlight := false
var empty_hint := ""
var payload = null           # 드래그 시 넘길 데이터 (null 이면 드래그 불가)
var accept: Callable         # func(data) -> bool
var on_drop: Callable        # func(data)
var on_click: Callable       # func(button_index, double_click)
var tooltip_fn: Callable     # func() -> Array (줄 목록)
var action_label := ""       # 모바일 상세 창의 기본 동작 버튼 이름 (예: "장착"). on_click(오른쪽) 을 부른다
var actions_fn: Callable     # func() -> [[이름, Callable], ...] 추가 동작 (예: 잠금)
var ui: UIRoot
var _press_t := -1.0
var _long_done := false
static var _last_tap: SlotBox
static var _last_tap_t := 0.0
const LONG_PRESS := 0.45

func _init(sz := Vector2(20, 20)) -> void:
	custom_minimum_size = sz
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	mouse_entered.connect(func(): if not Controls.is_mobile(): _hover_in())
	mouse_exited.connect(func(): if ui and not Controls.is_mobile(): ui.hide_tooltip())

func _hover_in() -> void:
	if is_new:
		is_new = false
		if payload is Dictionary and payload.get("item") is Dictionary: payload.item.new = false
		queue_redraw()
	if ui and tooltip_fn.is_valid():
		var lines: Array = tooltip_fn.call()
		if not lines.is_empty(): ui.show_tooltip(lines)

func _gui_input(event: InputEvent) -> void:
	if Controls.is_mobile():
		_touch_input(event); return
	if event is InputEventMouseButton and event.pressed and on_click.is_valid():
		on_click.call(event.button_index, event.double_click)
		accept_event()

## 모바일: 탭 = 선택/툴팁, 두 번 탭 = 기본 동작, 길게 누르기 = 상세 정보(동작 버튼 포함), 끌기 = 이동
func _touch_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return
	if event.pressed:
		_press_t = Time.get_ticks_msec() / 1000.0
		_long_done = false
	else:
		if _press_t < 0 or _long_done:
			_press_t = -1; return
		_press_t = -1
		var now := Time.get_ticks_msec() / 1000.0
		if _last_tap == self and now - _last_tap_t < 0.35 and on_click.is_valid():
			_last_tap = null
			if ui: ui.hide_tooltip()
			on_click.call(MOUSE_BUTTON_RIGHT, true)
		else:
			_last_tap = self
			_last_tap_t = now
			_hover_in()
			if ui and tooltip_fn.is_valid(): ui.anchor_tooltip(get_global_rect())
	accept_event()

func _process(_d: float) -> void:
	if _press_t < 0 or _long_done: return
	if Time.get_ticks_msec() / 1000.0 - _press_t >= LONG_PRESS:
		_long_done = true
		if ui and get_viewport().gui_is_dragging() == false: ui.show_detail(self)

## 상세 창에 띄울 동작 목록
func detail_actions() -> Array:
	var out := []
	if action_label != "" and on_click.is_valid():
		var oc := on_click
		out.append([action_label, func(): oc.call(MOUSE_BUTTON_RIGHT, false)])
	if actions_fn.is_valid(): out += actions_fn.call()
	return out

func _get_drag_data(_pos: Vector2):
	if payload == null: return null
	var prev := TextureRect.new()
	prev.texture = icon
	prev.modulate.a = 0.8
	prev.position = -size / 2
	var holder := Control.new()
	holder.add_child(prev)
	set_drag_preview(holder)
	if ui: ui.hide_tooltip()
	_press_t = -1
	return payload

func _can_drop_data(_pos: Vector2, data) -> bool:
	return accept.is_valid() and accept.call(data)

func _drop_data(_pos: Vector2, data) -> void:
	if on_drop.is_valid(): on_drop.call(data)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.03, 0.04, 0.08, 0.85))
	if icon:
		var isz := icon.get_size()
		var p := ((size - isz) / 2).floor()
		var col := Color.WHITE
		if silhouette: col = Color(0.12, 0.12, 0.16)
		elif dim: col = Color(0.45, 0.45, 0.5)
		draw_texture(icon, p, col)
	elif empty_hint != "":
		draw_string(UITheme.font_small, Vector2(2, size.y / 2 + 4), empty_hint, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 9, Color(1, 1, 1, 0.25))
	if cooldown > 0.0:
		draw_rect(Rect2(0, 0, size.x, size.y * cooldown), Color(0, 0, 0, 0.6))
	draw_rect(r, UITheme.CRYSTAL if highlight else border, false, 1)
	UITheme.fonts()
	if count_text != "":
		var w := UITheme.font_small.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		draw_string_outline(UITheme.font_small, Vector2(size.x - w - 1, size.y - 2), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 2, Color.BLACK)
		draw_string(UITheme.font_small, Vector2(size.x - w - 1, size.y - 2), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
	if key_text != "":
		draw_string_outline(UITheme.font_small, Vector2(1, 8), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 2, Color.BLACK)
		draw_string(UITheme.font_small, Vector2(1, 8), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, UITheme.GOLD.lightened(0.4))
	if corner_text != "":
		draw_string_outline(UITheme.font_small, Vector2(1, size.y - 2), corner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 2, Color.BLACK)
		draw_string(UITheme.font_small, Vector2(1, size.y - 2), corner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, UITheme.CRYSTAL)
	if is_new: draw_rect(Rect2(size.x - 4, 1, 3, 3), Color(1, 0.85, 0.2))
	if locked:
		draw_rect(Rect2(1, 1, 5, 4), Color(0.9, 0.8, 0.4)); draw_rect(Rect2(2, -1, 3, 2), Color(0.9, 0.8, 0.4), false, 1)
