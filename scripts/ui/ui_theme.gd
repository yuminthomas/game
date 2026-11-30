class_name UITheme
## UI 스타일 (GDD 12-1, 6단계 docs/ART_STYLE.md 8장): 짙은 남색 반투명 판 + 1px 청록 선 + 꺾인 모서리, 청백 강조, 마젠타 포인트.
## 이름(GOLD…)은 예전 코드와 맞추려 남겼다: GOLD = 선 색(청록), GOLD_HI = 강조(청백), GOLD_DIM = 흐린 선.

const BG := Color(0.07, 0.08, 0.16, 0.9)
const BG2 := Color(0.1, 0.11, 0.23, 0.95)
const GOLD := Color(0.23, 0.6, 0.55)
const GOLD_DIM := Color(0.12, 0.28, 0.31)
const CRYSTAL := Color(0.56, 0.83, 0.94)
const ACCENT := Color(0.88, 0.31, 0.58)
const TEXT := Color(0.93, 0.95, 0.96)
const TEXT_DIM := Color(0.6, 0.66, 0.74)
const RED := Color(0.95, 0.35, 0.35)
const GREEN := Color(0.5, 1.0, 0.55)

const GOLD_HI := Color(0.84, 0.96, 1.0)
const SHADOW := Color(0.0, 0.0, 0.04, 0.6)

static var font: Font
static var font_small: Font
static var _theme: Theme
static var _tex := {}

## 9-슬라이스 틀 (assets/sprites/ui/<이름>.png, docs/ART_STYLE.md 8장)
static func tex_box(name: String, margin := 6, content := 5, tint := Color.WHITE) -> StyleBoxTexture:
	var key := "%s/%d/%d/%s" % [name, margin, content, tint.to_html()]
	if _tex.has(key): return _tex[key]
	var s := StyleBoxTexture.new()
	s.texture = load("res://assets/sprites/ui/%s.png" % name)
	s.set_texture_margin_all(margin)
	s.set_content_margin_all(content)
	s.modulate_color = tint
	_tex[key] = s
	return s

static func ui_tex(name: String) -> Texture2D:
	return load("res://assets/sprites/ui/%s.png" % name)

static func fonts() -> void:
	if font == null:
		font = load("res://assets/fonts/Galmuri11.ttf")
		font_small = load("res://assets/fonts/Galmuri9.ttf")

static func box(bg := BG, border := GOLD, width := 1, margin := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(margin)
	s.anti_aliasing = false
	return s

static func theme() -> Theme:
	if _theme: return _theme
	fonts()
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 12
	t.set_stylebox("panel", "PanelContainer", tex_box("panel", 6, 6))
	t.set_stylebox("panel", "Panel", tex_box("panel", 6, 6))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.8))
	# 글자: 두꺼운 테두리 대신 은은한 그림자 (1px 오른쪽 아래)
	t.set_color("font_shadow_color", "Label", SHADOW)
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("shadow_outline_size", "Label", 0)
	var bn := tex_box("btn_normal", 4, 3).duplicate(); bn.content_margin_left = 5; bn.content_margin_right = 5
	var bh := tex_box("btn_hover", 4, 3).duplicate(); bh.content_margin_left = 5; bh.content_margin_right = 5
	var bp := tex_box("btn_pressed", 4, 3).duplicate(); bp.content_margin_left = 5; bp.content_margin_right = 5
	bp.content_margin_top = 4; bp.content_margin_bottom = 2          # 눌리면 글자가 1px 내려간다
	var bd := tex_box("btn_disabled", 4, 3).duplicate(); bd.content_margin_left = 5; bd.content_margin_right = 5
	t.set_stylebox("normal", "Button", bn)
	t.set_stylebox("hover", "Button", bh)
	t.set_stylebox("pressed", "Button", bp)
	t.set_stylebox("hover_pressed", "Button", bp)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", bd)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GOLD_HI)
	t.set_color("font_pressed_color", "Button", CRYSTAL)
	t.set_color("font_disabled_color", "Button", TEXT_DIM)
	t.set_color("font_shadow_color", "Button", SHADOW)
	t.set_constant("shadow_offset_x", "Button", 1)
	t.set_constant("shadow_offset_y", "Button", 1)
	t.set_font_size("font_size", "Button", 12)
	t.set_stylebox("tab_selected", "TabBar", bp)
	t.set_stylebox("tab_unselected", "TabBar", bn)
	t.set_stylebox("tab_hovered", "TabBar", bh)
	t.set_color("font_selected_color", "TabBar", CRYSTAL)
	t.set_color("font_unselected_color", "TabBar", TEXT_DIM)
	t.set_font_size("font_size", "TabBar", 11)
	t.set_stylebox("panel", "TooltipPanel", tex_box("tip", 6, 6))
	t.set_stylebox("normal", "LineEdit", box(Color(0.03, 0.04, 0.08), GOLD_DIM, 1, 3))
	t.set_stylebox("slider", "HSlider", box(Color(0.15, 0.17, 0.28), GOLD_DIM, 1, 1))
	t.set_stylebox("grabber_area", "HSlider", box(CRYSTAL.darkened(0.3), CRYSTAL, 1, 1))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(CRYSTAL, CRYSTAL, 1, 1))
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_font_size("font_size", "CheckBox", 11)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	_theme = t
	return t

static func label(text: String, size := 12, color := TEXT) -> Label:
	fonts()
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if size >= 11 else font_small)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func button(text: String, cb: Callable, size := 11) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	if size < 11:
		fonts(); b.add_theme_font_override("font", font_small)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	# 올림·누름 소리 (UI 효과음)
	b.mouse_entered.connect(func(): if not b.disabled and not Controls.is_mobile(): Audio.ui("ui_hover"))
	b.button_down.connect(func(): Audio.ui("ui_click"))
	return b

## 제목 줄 장식: 결정 + 글자 + 결정
static func gem_rect(big := false) -> TextureRect:
	var r := TextureRect.new()
	r.texture = ui_tex("gem_big" if big else "gem")
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## 금 구분선 (가운데 결정, 양 끝이 흐려짐)
static func divider() -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = ui_tex("divider")
	n.patch_margin_left = 11; n.patch_margin_right = 11
	n.custom_minimum_size = Vector2(24, 3)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n

static func bar(fill: Color, bg := Color(0, 0, 0, 0.6)) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	var f := StyleBoxFlat.new(); f.bg_color = fill
	var b := StyleBoxFlat.new(); b.bg_color = bg; b.border_color = GOLD_DIM; b.set_border_width_all(1)
	p.add_theme_stylebox_override("fill", f)
	p.add_theme_stylebox_override("background", b)
	return p
