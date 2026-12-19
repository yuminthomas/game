class_name WorldMapWindow
extends GameWindow
## 월드맵 (M, 15단계 오픈월드): '지역' 보기 = 지금 지역 지도(탐험한 곳만 밝음)와 장소 이름, 빠른 이동 지점, 크로놀리스, 발견한 조각·벽화.
## '대륙' 보기 = 링 모양 7지역 (만든 지역만 그려지고 나머지는 미탐험으로 어둡게). 켜 둔 빠른 이동 지점을 누르면 그리로 이동한다.

const VIEW := Vector2(300, 196)
var canvas: Control
var mode := "region"
var mode_btn: Button
var info: Label
var _hits: Array = []        # [Rect2, 빠른 이동 id]
var _hover := ""

func _init() -> void:
	super._init("worldmap", "지도", Vector2(150, 30))

func _ready() -> void:
	super._ready()
	var bar := HBoxContainer.new()
	body.add_child(bar)
	mode_btn = UITheme.button("대륙 보기", _toggle_mode, 10)
	bar.add_child(mode_btn)
	info = UITheme.label("", 9, UITheme.TEXT_DIM)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(info)
	canvas = Control.new()
	canvas.custom_minimum_size = VIEW
	canvas.draw.connect(_draw_map)
	canvas.gui_input.connect(_on_input)
	canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	body.add_child(canvas)

func _toggle_mode() -> void:
	mode = "continent" if mode == "region" else "region"
	mode_btn.text = "지역 보기" if mode == "continent" else "대륙 보기"
	refresh()

func refresh() -> void:
	var w = Game.world
	if info:
		var can: bool = Game.wm != null and Game.wm.can_fast_travel()
		info.text = ("빛나는 문틀을 눌러 빠른 이동" if can else "빠른 이동은 켜 둔 쉼터 곁에서") if w is World else "시험 구역"
	if canvas: canvas.queue_redraw()

func _process(_d: float) -> void:
	if visible and canvas: canvas.queue_redraw()

func _on_input(e: InputEvent) -> void:
	var p := Vector2.INF
	if e is InputEventMouseMotion:
		_hover = ""
		for h in _hits:
			if h[0].has_point(e.position): _hover = h[1]
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: p = e.position
	if e is InputEventScreenTouch and e.pressed: p = e.position
	if p == Vector2.INF: return
	for h in _hits:
		if h[0].has_point(p) and Game.wm:
			close_window()
			Game.wm.fast_travel(h[1])
			return

func _draw_map() -> void:
	UITheme.fonts()
	_hits.clear()
	canvas.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.03, 0.05, 0.07, 0.9))
	var w = Game.world
	if not (w is World):
		canvas.draw_string(UITheme.font_small, Vector2(10, 20), "오픈월드 밖 (시험 구역)", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UITheme.TEXT_DIM)
		return
	if mode == "continent": _draw_continent(w)
	else: _draw_region(w)

## 지도 그림 한 장 (지형 + 안개): 세계 칸 범위 cells 를 화면 사각형 dst 에
func _terrain(w: World, cells: Rect2, dst: Rect2) -> void:
	var src := Rect2(cells.position - Vector2(w.origin), cells.size)
	canvas.draw_texture_rect_region(w.minimap_texture(), dst, src)
	var hud = Game.ui.hud if Game.ui else null
	if hud:
		var ec := float(w.cfg.explore_cell)
		canvas.draw_texture_rect_region(hud._fog_texture(w), dst, Rect2(src.position / ec, src.size / ec))

func _draw_region(w: World) -> void:
	var r: RegionDef = w.current_region if w.current_region else w.region_at(Game.player.global_position)
	if r == null: return
	var rc := Rect2(r.rect_cells(w.CH))
	var k := minf(VIEW.x / rc.size.x, VIEW.y / rc.size.y)
	var dst := Rect2((VIEW - rc.size * k) * 0.5, rc.size * k)
	_terrain(w, rc, dst)
	var to_v := func(p: Vector2) -> Vector2: return (dst.position + (p / 16.0 - rc.position) * k).round()
	# 장소 이름 (가 본 곳만)
	for pl in w.place_list:
		if pl.region != r: continue
		var d: Dictionary = pl.def
		var known: bool = Game.data.flags.get("place_" + d.id, false)
		if d.get("hidden", false) and not known: continue
		var rr: Array = d.rect
		var c: Vector2 = to_v.call((Vector2(r.origin_cell(w.CH)) + Vector2(rr[0] + rr[2] * 0.5, rr[1] + rr[3] * 0.5)) * 16)
		var nm: String = d.name if known else "?"
		var tw := UITheme.font_small.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		canvas.draw_string_outline(UITheme.font_small, c - Vector2(tw / 2, 0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(0.02, 0.03, 0.06, 0.9))
		canvas.draw_string(UITheme.font_small, c - Vector2(tw / 2, 0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.95, 0.92, 0.8) if known else Color(0.5, 0.5, 0.55))
	# 발견한 조각·벽화·상자
	for kind in [["fragments", Color(0.6, 0.95, 1.0)], ["murals", Color(0.95, 0.8, 0.5)]]:
		for e in w.index_list(kind[0]):
			if e.region != r.id or not Game.data.flags.get(kind[0].trim_suffix("s") + "_" + e.id, false): continue
			var q: Vector2 = to_v.call(e.pos)
			canvas.draw_rect(Rect2(q - Vector2(1, 2), Vector2(2, 4)), kind[1])
			canvas.draw_rect(Rect2(q - Vector2(2, 1), Vector2(4, 2)), kind[1])
	# 크로놀리스(랜드마크 중 chronolith)
	for lm in w.landmarks():
		if lm.region != r.id or lm.get("kind", "") != "chronolith": continue
		var q: Vector2 = to_v.call(lm.pos)
		canvas.draw_rect(Rect2(q - Vector2(2, 6), Vector2(4, 8)), Color(0.75, 0.95, 1.0))
	# 빠른 이동
	if Game.wm:
		for f in Game.wm.fast_travel_points():
			if f.region != r.id or not (f.open or w.is_explored(f.pos)): continue
			var q: Vector2 = to_v.call(f.pos)
			var big: float = 1.6 if _hover == f.id else 1.3
			HUD.portal_icon(canvas, q + Vector2(0, 4), 1.0 if f.open else 0.45, big)
			if f.open: _hits.append([Rect2(q - Vector2(7, 8), Vector2(14, 14)), f.id])
			if _hover == f.id:
				canvas.draw_string_outline(UITheme.font_small, q + Vector2(6, -6), f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(0, 0, 0, 0.9))
				canvas.draw_string(UITheme.font_small, q + Vector2(6, -6), f.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, UITheme.CRYSTAL)
	var pp: Vector2 = to_v.call(Game.player.global_position)
	canvas.draw_rect(Rect2(pp - Vector2(2, 2), Vector2(4, 4)), UITheme.CRYSTAL)
	canvas.draw_string(UITheme.font_small, Vector2(6, 12), r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UITheme.GOLD_HI)

func _draw_continent(w: World) -> void:
	var cont: Array = w.cfg.continent
	var k := minf(VIEW.x / float(cont[0]), VIEW.y / float(cont[1]))
	var o := (VIEW - Vector2(cont[0], cont[1]) * k) * 0.5
	canvas.draw_rect(Rect2(o, Vector2(cont[0], cont[1]) * k), Color(0.05, 0.07, 0.1))
	for r in w.regions:
		var rr := Rect2(o + Vector2(r.origin) * k, Vector2(r.size) * k)
		if r.built:
			_terrain(w, Rect2(r.rect_cells(w.CH)), rr)
		else:
			canvas.draw_rect(rr, Color(r.color.r, r.color.g, r.color.b, 0.14))
		canvas.draw_rect(rr, Color(0.75, 0.85, 0.95, 0.35), false, 1.0)
		var nm: String = r.name if r.built else "%s (미탐험)" % r.name
		var tw := UITheme.font_small.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var c := rr.get_center() - Vector2(tw / 2, -3)
		canvas.draw_string_outline(UITheme.font_small, c, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(0, 0, 0, 0.9))
		canvas.draw_string(UITheme.font_small, c, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.95, 0.92, 0.8) if r.built else Color(0.5, 0.52, 0.58))
	var pp := o + Game.player.global_position / (16.0 * w.CH) * k
	canvas.draw_rect(Rect2(pp - Vector2(2, 2), Vector2(4, 4)), UITheme.CRYSTAL)
