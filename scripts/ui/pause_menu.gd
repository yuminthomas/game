class_name PauseMenu
extends Control
## 일시정지 메뉴 (Esc): 계속 / 설정 / 키 설정 / 처음부터. 싱글에서는 게임이 멈춘다.

var ui: UIRoot
var main_box: VBoxContainer
var settings_box: VBoxContainer
var panel: PanelContainer
var dim: ColorRect
var settings_scroll: ScrollContainer
var controls_btn: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	dim = ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(220, 0)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	var trow := HBoxContainer.new()
	trow.alignment = BoxContainer.ALIGNMENT_CENTER
	trow.add_child(UITheme.gem_rect())
	var title := UITheme.label("일시정지", 12, UITheme.GOLD_HI)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trow.add_child(title)
	trow.add_child(UITheme.gem_rect())
	v.add_child(trow)
	v.add_child(UITheme.divider())
	main_box = VBoxContainer.new()
	main_box.add_theme_constant_override("separation", 3)
	v.add_child(main_box)
	main_box.add_child(UITheme.button("계속", close, 12))
	main_box.add_child(UITheme.button("설정", func(): main_box.visible = false; settings_scroll.visible = true; _place.call_deferred(), 12))
	controls_btn = UITheme.button("키 설정", func(): close(); ui.open_controls_config(), 12)
	main_box.add_child(controls_btn)
	main_box.add_child(UITheme.button("처음부터 (타이틀 화면은 이후 단계)", _restart, 11))
	settings_scroll = ScrollContainer.new()
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_scroll.visible = false
	v.add_child(settings_scroll)
	settings_box = VBoxContainer.new()
	settings_box.add_theme_constant_override("separation", 3)
	settings_scroll.add_child(settings_box)
	settings_box.add_child(UITheme.label("조작", 11, UITheme.GOLD.lightened(0.3)))
	_choice("조작 방식", "control", "input_mode", [["auto", "자동"], ["pc", "PC"], ["mobile", "모바일"]])
	_move_keys_row()
	_choice("조이스틱", "control", "joystick", [["floating", "손가락 위치"], ["fixed", "고정"]])
	_check("fps 가 낮으면 그래픽 품질 자동으로 낮추기", "graphics", "auto_quality")
	settings_box.add_child(UITheme.label("화면·소리", 11, UITheme.GOLD.lightened(0.3)))
	_choice("카메라 거리", "graphics", "camera_distance", [["near", "가깝게"], ["default", "기본"], ["far", "멀게"]])
	_slider("화면 흔들림", "gameplay", "shake", 0.0, 2.0, 0.1)
	_slider("HUD 크기", "gameplay", "hud_scale", 0.8, 1.2, 0.05)
	_slider("선입력 허용 시간(초)", "control", "input_buffer", 0.0, 0.3, 0.01)
	_quality_row()
	settings_box.add_child(UITheme.label("화면 효과 (품질대로 · 켬 · 끔)", 11, UITheme.GOLD.lightened(0.3)))
	for fx in [["블룸(빛 번짐)", "glow"], ["안개", "fog"], ["빛줄기", "god_rays"], ["나뭇잎 그림자", "leaf_shadows"], ["테두리 빛(림라이트)", "rim"],
			["색보정(LUT)", "lut"], ["스킬 색수차", "chroma"], ["카메라 움직임", "camera_motion"], ["발걸음 입자", "footsteps"], ["전역 조명(실험)", "gi"]]:
		_choice(fx[0], "graphics", "fx_" + fx[1], [["auto", "품질대로"], [true, "켬"], [false, "끔"]])
	_slider("틸트시프트 세기", "graphics", "tilt_strength", 0.0, 1.5, 0.05, 1.0)
	_check("날씨가 바뀜 (끄면 늘 맑음)", "graphics", "weather")
	_slider("전체 음량", "sound", "master", 0.0, 1.0, 0.05, 0.8)
	_slider("배경음", "sound", "bgm", 0.0, 1.0, 0.05, 0.7)
	_slider("환경음", "sound", "ambience", 0.0, 1.0, 0.05, 0.7)
	_slider("효과음", "sound", "sfx", 0.0, 1.0, 0.05, 0.7)
	_check("FPS 표시", "graphics", "show_fps")
	_check("데미지 숫자 표시", "gameplay", "damage_numbers")
	_check("조준 보정", "gameplay", "aim_assist")
	_check("HUD 자동 흐려짐 (탐험 중)", "gameplay", "hud_fade")
	_check("히트박스 표시 (디버그)", "debug", "hitboxes")
	settings_box.add_child(UITheme.button("뒤로", func(): settings_scroll.visible = false; main_box.visible = true; _place.call_deferred(), 11))
	get_viewport().size_changed.connect(_place)

func _slider(label: String, sec: String, key: String, lo: float, hi: float, step: float, default = null) -> void:
	var row := HBoxContainer.new()
	var l := UITheme.label(label, 10)
	l.custom_minimum_size.x = 100
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo; s.max_value = hi; s.step = step
	s.custom_minimum_size = Vector2(70, 12)
	s.focus_mode = Control.FOCUS_NONE
	s.value = float(Settings.get_value(sec, key, default))
	var val := UITheme.label("%.2f" % s.value, 10, UITheme.CRYSTAL)
	s.value_changed.connect(func(v): Settings.set_value(sec, key, v); val.text = "%.2f" % v)
	row.add_child(s)
	row.add_child(val)
	settings_box.add_child(row)

## 그래픽 품질 프리셋 3종 (GDD 12-6)
func _quality_row() -> void:
	var row := HBoxContainer.new()
	var l := UITheme.label("그래픽 품질", 10)
	l.custom_minimum_size.x = 100
	row.add_child(l)
	for q in [["low", "낮음"], ["mid", "중간"], ["high", "높음"]]:
		var b := UITheme.button(q[1], func(): Settings.set_value("graphics", "quality", q[0]); _mark_quality(row), 10)
		b.set_meta("q", q[0])
		row.add_child(b)
	settings_box.add_child(row)
	_mark_quality(row)

func _mark_quality(row: Control) -> void:
	var cur = Settings.get_value("graphics", "quality", "high")
	for c in row.get_children():
		if c is Button: c.add_theme_color_override("font_color", UITheme.CRYSTAL if c.get_meta("q") == cur else UITheme.TEXT_DIM)

## 여러 값 중 하나 고르기 (버튼 줄)
func _choice(label: String, sec: String, key: String, opts: Array) -> void:
	var row := HBoxContainer.new()
	var l := UITheme.label(label, 10)
	l.custom_minimum_size.x = 70
	row.add_child(l)
	for o in opts:
		var b := UITheme.button(o[1], func(): Settings.set_value(sec, key, o[0]); _mark_choice(row, sec, key), 10)
		b.set_meta("v", o[0])
		row.add_child(b)
	settings_box.add_child(row)
	_mark_choice(row, sec, key)

func _mark_choice(row: Control, sec: String, key: String) -> void:
	var cur = Settings.get_value(sec, key, row.get_child(1).get_meta("v"))
	for c in row.get_children():
		if c is Button: c.add_theme_color_override("font_color", UITheme.CRYSTAL if str(c.get_meta("v")) == str(cur) else UITheme.TEXT_DIM)

## 이동 키: 방향키 / WASD. WASD 를 고르면 스킬 키(A S D)와 겹치므로 스킬 키를 옮길지 묻는다 (7단계)
func _move_keys_row() -> void:
	var row := HBoxContainer.new()
	var l := UITheme.label("이동 키", 10)
	l.custom_minimum_size.x = 70
	row.add_child(l)
	var mark := func():
		for c in row.get_children():
			if c is Button: c.add_theme_color_override("font_color", UITheme.CRYSTAL if bool(c.get_meta("v")) == InputManager.wasd else UITheme.TEXT_DIM)
	var b1 := UITheme.button("방향키", func(): Settings.set_value("control", "wasd", false); InputManager.set_wasd(false); mark.call(), 10)
	b1.set_meta("v", false)
	var b2 := UITheme.button("WASD", func(): if not InputManager.wasd: _ask_wasd(mark), 10)
	b2.set_meta("v", true)
	row.add_child(b1); row.add_child(b2)
	settings_box.add_child(row)
	mark.call()

func _ask_wasd(mark: Callable) -> void:
	var d := ConfirmationDialog.new()
	d.process_mode = Node.PROCESS_MODE_ALWAYS
	d.title = "이동 키: WASD"
	d.dialog_text = "WASD 는 스킬 키(A S D)와 겹칩니다.\n스킬 키를 U I O P J K L ; 로 옮길까요?\n(아니오: W A S D 에 있던 기능만 빈 키로 옮김)"
	d.ok_button_text = "옮기기"
	d.cancel_button_text = "아니오"
	d.theme = UITheme.theme()
	add_child(d)
	var done := func(move_skills: bool):
		Settings.set_value("control", "wasd", true)
		InputManager.set_wasd(true, move_skills)
		mark.call()
		d.queue_free()
	d.confirmed.connect(func(): done.call(true))
	d.canceled.connect(func(): done.call(false))
	d.popup_centered()

func _check_cb(label: String, sec: String, key: String, cb: Callable) -> void:
	var c := CheckBox.new()
	c.text = label
	c.focus_mode = Control.FOCUS_NONE
	c.button_pressed = bool(Settings.get_value(sec, key, Settings.DEFAULTS.get(sec, {}).get(key, false)))
	c.toggled.connect(func(on): Settings.set_value(sec, key, on); cb.call(on))
	settings_box.add_child(c)

## 화면 가운데에. 모바일은 크게, 설정 목록은 화면 높이에 맞춰 스크롤
func _place() -> void:
	var vs := get_viewport_rect().size
	position = Vector2.ZERO
	size = vs
	dim.position = Vector2.ZERO
	dim.size = vs
	var k := 1.6 if Controls.is_mobile() else 1.0
	controls_btn.text = "버튼 배치" if Controls.is_mobile() else "키 설정"
	settings_scroll.custom_minimum_size = Vector2(settings_box.get_combined_minimum_size().x + 10, minf(settings_box.get_combined_minimum_size().y, (vs.y - 40) / k - 40))
	panel.reset_size()
	panel.scale = Vector2(k, k)
	panel.position = ((vs - panel.size * k) / 2).round()

func _check(label: String, sec: String, key: String) -> void:
	var c := CheckBox.new()
	c.text = label
	c.focus_mode = Control.FOCUS_NONE
	c.button_pressed = bool(Settings.get_value(sec, key))
	c.toggled.connect(func(on): Settings.set_value(sec, key, on))
	settings_box.add_child(c)

func open() -> void:
	visible = true
	move_to_front()
	main_box.visible = true; settings_scroll.visible = false
	get_tree().paused = true
	_place.call_deferred()
	Audio.ui("ui_open")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.16)

func close() -> void:
	visible = false
	get_tree().paused = false
	Audio.ui("ui_close")

func _restart() -> void:
	get_tree().paused = false
	Game.new_game(false)
	Clock.reset()
	get_tree().reload_current_scene()
