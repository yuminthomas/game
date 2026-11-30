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
var glow := 0.0              # 등급 빛 세기 (희귀 이상, set_grade)
var ready_sound := false     # 쿨타임이 끝나면 반짝 + 소리 (퀵슬롯)
var _flash := 0.0
var _prev_cd := 0.0
var _t := 0.0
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
	mouse_entered.connect(func():
		_pop(true)
		if not Controls.is_mobile(): _hover_in())
	mouse_exited.connect(func():
		_pop(false)
		if ui and not Controls.is_mobile(): ui.hide_tooltip())
	_t = randf() * 6.0

## 등급색 테두리 + 빛 (희귀 이상은 은은하게 숨쉬는 빛)
func set_grade(g: String) -> void:
	border = Data.grade_color(g).darkened(0.1)
	glow = clampf(Data.grade_order.find(g) * 0.3, 0.0, 1.2)

## 올리거나 탭하면 살짝 커짐
var _pop_tw: Tween
func _pop(on: bool) -> void:
	pivot_offset = size / 2
	if _pop_tw: _pop_tw.kill()
	_pop_tw = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tw.tween_property(self, "scale", Vector2.ONE * (1.08 if on else 1.0), 0.12)
	if on: z_index = 1
	else: _pop_tw.tween_callback(func(): z_index = 0)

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
		_pop(true)
	else:
		_pop(false)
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

func _process(d: float) -> void:
	_t += d
	# 쿨타임이 막 끝나면 하얀 반짝 + 작은 소리
	if _prev_cd > 0.0 and cooldown <= 0.0 and icon != null:
		_flash = 1.0
		if ready_sound: Audio.ui("ui_ready")
	_prev_cd = cooldown
	if _flash > 0.0 or glow > 0.0 or is_new:
		_flash = maxf(0.0, _flash - d * 3.0)
		queue_redraw()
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
	# 칸 틀 (오목한 칸)
	draw_style_box(UITheme.tex_box("slot", 4, 0), r)
	# 등급 빛: 바깥으로 번지는 은은한 테두리 (숨쉬기)
	if glow > 0.0:
		var a := (0.18 + 0.1 * sin(_t * 2.2)) * glow
		var gc := border
		draw_rect(r.grow(1), Color(gc.r, gc.g, gc.b, a), false, 1)
		draw_rect(r.grow(2), Color(gc.r, gc.g, gc.b, a * 0.45), false, 1)
		draw_rect(r.grow(-2), Color(gc.r, gc.g, gc.b, a * 0.35))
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
		# 시계 방향으로 걷히는 어두운 덮개 (12시에서 시작)
		var c := size / 2
		var rad := size.length() * 0.6
		var pts := PackedVector2Array([c])
		var steps := 24
		var a0 := -PI / 2 + TAU * (1.0 - cooldown)
		for i in steps + 1:
			var a := a0 + (TAU * cooldown) * i / steps
			pts.append(c + Vector2(cos(a), sin(a)) * rad)
		var clip := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		var cp := PackedVector2Array()
		for q in pts: cp.append(Vector2(clampf(q.x, clip.position.x, clip.end.x), clampf(q.y, clip.position.y, clip.end.y)))
		draw_colored_polygon(cp, Color(0.02, 0.02, 0.06, 0.68))
	if _flash > 0.0:
		draw_rect(r.grow(-1), Color(1, 1, 1, 0.55 * _flash))
		draw_rect(r.grow(1 + 2 * (1.0 - _flash)), Color(0.8, 0.97, 1.0, 0.8 * _flash), false, 1)
	# 테두리: 강조 > 등급색 > 기본
	if highlight: draw_style_box(UITheme.tex_box("slot_rim", 4, 0, UITheme.CRYSTAL), r)
	elif border != UITheme.GOLD_DIM: draw_style_box(UITheme.tex_box("slot_rim", 4, 0, border), r)
	UITheme.fonts()
	if count_text != "":
		var w := UITheme.font_small.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		_shadow_text(Vector2(size.x - w - 2, size.y - 2), count_text, Color.WHITE)
	if key_text != "":
		_shadow_text(Vector2(2, 9), key_text, UITheme.GOLD_HI)
	if corner_text != "":
		_shadow_text(Vector2(2, size.y - 2), corner_text, UITheme.CRYSTAL)
	if is_new:
		# 새 아이템: 반짝이는 별
		var k := 0.6 + 0.4 * sin(_t * 6.0)
		var sp := Vector2(size.x - 4, 4)
		var sc := Color(1, 0.9, 0.35, k)
		draw_rect(Rect2(sp - Vector2(0.5, 2.5), Vector2(1, 5)), sc)
		draw_rect(Rect2(sp - Vector2(2.5, 0.5), Vector2(5, 1)), sc)
		draw_rect(Rect2(sp - Vector2(0.5, 0.5), Vector2(1, 1)), Color(1, 1, 1, k))
	if locked:
		draw_rect(Rect2(1, 1, 5, 4), Color(0.9, 0.8, 0.4)); draw_rect(Rect2(2, -1, 3, 2), Color(0.9, 0.8, 0.4), false, 1)

func _shadow_text(p: Vector2, s: String, col: Color) -> void:
	draw_string(UITheme.font_small, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0, 0, 0.04, 0.85))
	draw_string(UITheme.font_small, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, col)
