class_name WorldMapWindow
extends GameWindow
## 월드맵 (M): 번영의 숲 구역 연결도 (GDD 10-3). 지금 있는 구역은 청백색, 가 본 구역은 밝게. 연결선 위 문틀 아이콘 = 포탈.
## 대륙 전체(7지역)·빠른 이동은 크로놀리스 복구 뒤 (7단계).

const NODES := {"awakening": Vector2(250, 120), "wind_meadow": Vector2(170, 120), "ardea": Vector2(110, 70)}
const LINKS := [["awakening", "wind_meadow"], ["wind_meadow", "ardea"]]
const PLANNED := {"3. 개울 둔덕": Vector2(110, 150), "5. 과수원": Vector2(50, 70), "6. 숲의 문턱": Vector2(60, 25), "14. 크로놀리스 언덕": Vector2(230, 30)}

var canvas: Control

func _init() -> void:
	super._init("worldmap", "지도 — 번영의 숲", Vector2(170, 40))

func _ready() -> void:
	super._ready()
	canvas = Control.new()
	canvas.custom_minimum_size = Vector2(300, 175)
	canvas.draw.connect(_draw_map)
	body.add_child(canvas)
	body.add_child(UITheme.label("대륙 지도와 빠른 이동은 크로놀리스를 고친 뒤 열립니다", 9, UITheme.TEXT_DIM))

func refresh() -> void:
	if Game.zones: Game.data.flags["visited_" + Game.zones.current_id] = true
	if canvas: canvas.queue_redraw()

func _draw_map() -> void:
	UITheme.fonts()
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.custom_minimum_size), Color(0.03, 0.05, 0.06, 0.8))
	for k in PLANNED:
		Ortho.disc(canvas, PLANNED[k], 4, Color(0.3, 0.3, 0.35))
		canvas.draw_string(UITheme.font_small, PLANNED[k] + Vector2(-30, 14), "? " + k, HORIZONTAL_ALIGNMENT_CENTER, 60, 9, Color(0.4, 0.4, 0.45))
	for l in LINKS:
		canvas.draw_line(NODES[l[0]], NODES[l[1]], Color(0.75, 0.95, 1.0, 0.5), 2)
		# 구역을 잇는 포탈: 연결선 가운데에 문틀 아이콘 (11단계 [6])
		HUD.portal_icon(canvas, (NODES[l[0]] + NODES[l[1]]) * 0.5 + Vector2(0, 6), 1.0, 1.5)
	for id in NODES:
		var cur: bool = Game.zones != null and Game.zones.current_id == id
		var seen: bool = Game.data.flags.get("visited_" + id, false) or cur
		var col := UITheme.CRYSTAL if cur else (Color(0.9, 0.85, 0.6) if seen else Color(0.4, 0.4, 0.45))
		Ortho.disc(canvas, NODES[id], 7 if cur else 5, col)
		var nm: String = Data.raw.zones.zones[id].name if seen else "???"
		canvas.draw_string(UITheme.font, NODES[id] + Vector2(-40, -10), nm, HORIZONTAL_ALIGNMENT_CENTER, 80, 11, col)
