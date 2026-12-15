class_name WorldDebug
extends Node2D
## 디버그 표시 (콘솔 chunks / regions): 카메라 둘레의 청크 경계(불러온 청크는 초록, 불러오는 중은 노랑),
## 지역 경계(굵은 선)와 장소 경계(장소 번호가 바뀌는 칸 가장자리)를 그린다.

var world: World

static func ensure(w: World) -> void:
	if w.debug_overlay and is_instance_valid(w.debug_overlay): return
	var d := WorldDebug.new()
	d.world = w
	d.z_index = 60
	d.z_as_relative = false
	w.add_child(d)
	w.debug_overlay = d

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or world == null: return
	var c := cam.get_screen_center_position()
	var view := Rect2(c - Vector2(260, 150), Vector2(520, 300))
	var C := world.CH * 16
	if Settings.get_value("debug", "debug_chunks", false):
		var g0 := world.chunk_of(view.position)
		var g1 := world.chunk_of(view.end)
		for gy in range(g0.y, g1.y + 1):
			for gx in range(g0.x, g1.x + 1):
				var gc := Vector2i(gx, gy)
				var col := Color(0.3, 1, 0.4, 0.8) if world.loaded.has(gc) else (Color(1, 0.9, 0.3, 0.8) if world._pending.has(gc) else Color(1, 0.3, 0.3, 0.5))
				var r := Rect2(Vector2(gc) * C, Vector2(C, C))
				draw_rect(r, col, false, 1.0)
				draw_string(ThemeDB.fallback_font, r.position + Vector2(4, 12), "%d,%d" % [gx, gy], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, col)
	if Settings.get_value("debug", "debug_regions", false):
		var c0 := Vector2i(floor(view.position.x / 16), floor(view.position.y / 16))
		var c1 := Vector2i(ceil(view.end.x / 16), ceil(view.end.y / 16))
		for y in range(c0.y, c1.y):
			for x in range(c0.x, c1.x):
				var i := world._idx(Vector2i(x, y))
				if i < 0: continue
				var a: int = world.place_map[i]
				var right := world._idx(Vector2i(x + 1, y))
				var down := world._idx(Vector2i(x, y + 1))
				if right >= 0 and world.place_map[right] != a: draw_rect(Rect2((x + 1) * 16 - 1, y * 16, 2, 16), Color(0.6, 0.8, 1, 0.8))
				if down >= 0 and world.place_map[down] != a: draw_rect(Rect2(x * 16, (y + 1) * 16 - 1, 16, 2), Color(0.6, 0.8, 1, 0.8))
		for r in world.regions:
			var rr := Rect2(Vector2(r.rect_cells(world.CH).position) * 16, Vector2(r.rect_cells(world.CH).size) * 16)
			draw_rect(rr, Color(1, 0.5, 0.9, 0.9), false, 3.0)
		var pl := world.place_at(c)
		if not pl.is_empty():
			draw_string(ThemeDB.fallback_font, c + Vector2(-100, -120), "%s · %s" % [pl.region.name, pl.def.name], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.8, 0.9, 1))
