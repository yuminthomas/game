class_name RectShadow
extends Node2D
## 7단계 나무 그림자: 잎 상자 자리를 따른 짙은 남색 반투명 직사각형 여러 개 + 밑동 작은 직사각형 (평평, 원칙 0).
## 직사각형 목록은 tools/art/trees.py 가 만든 assets/sprites/nature/tree_shadows.json (발밑 기준 [x, y, w, h]).
## 겹친 곳이 진해지지 않게 한 번에 합쳐서(같은 알파) 그린다. 밤에는 숨긴다 (WorldLighting 의 sun_shadow 묶음).

static var _data := {}
var rects: Array = []

static func rects_for(kind: String) -> Array:
	if _data.is_empty():
		var t := FileAccess.get_file_as_string("res://assets/sprites/nature/tree_shadows.json")
		var d = JSON.parse_string(t) if t != "" else null
		_data = d if d is Dictionary else {"_": []}
	return _data.get(kind, [])

func _ready() -> void:
	z_index = -9
	z_as_relative = false
	add_to_group("rect_shadow")

func _draw() -> void:
	if rects.is_empty(): return
	# 직사각형들을 2px 격자 마스크로 합쳐 겹침 없이 한 색으로
	var col := Color(0.06, 0.07, 0.18, 0.35)
	var merged := {}
	for r in rects:
		for y in range(int(r[1]), int(r[1] + r[3])):
			var key := y
			var spans: Array = merged.get(key, [])
			spans.append(Vector2i(int(r[0]), int(r[0] + r[2])))
			merged[key] = spans
	for y in merged:
		var spans: Array = merged[y]
		spans.sort_custom(func(a, b): return a.x < b.x)
		var cur: Vector2i = spans[0]
		for i in range(1, spans.size()):
			var s: Vector2i = spans[i]
			if s.x <= cur.y: cur.y = maxi(cur.y, s.y)
			else:
				draw_rect(Rect2(cur.x, y, cur.y - cur.x, 1), col); cur = s
		draw_rect(Rect2(cur.x, y, cur.y - cur.x, 1), col)
