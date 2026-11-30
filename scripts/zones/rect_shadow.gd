class_name RectShadow
extends Node2D
## 10단계 [7] 해 그림자: 물체를 '높이 상자' 몇 개로 보고([x, 폭, 아래 높이, 위 높이, 바닥 깊이], 발밑 기준),
## 해 방향·길이에 따라 땅에 비춘 자리를 평평한 짙은 남색 반투명 직사각형들로 그린다 (원칙 0: 기울이지 않고 큰 계단).
## - 나무: tools/art/trees.py 가 만든 assets/sprites/nature/tree_shadows.json (줄기 + 잎 직사각형마다 한 상자)
## - 유적·바위·소품: 그림의 불투명 열 높이를 4px 묶음으로 읽어 상자로 (처음 한 번, 종류별로 기억)
## 높이 0 인 상자는 발밑에서 시작하므로 그림자가 밑동·바닥면에 붙는다. 겹친 곳이 진해지지 않게 줄 단위로 합쳐 한 색으로 그린다.
## 해 방향·세기는 WorldLighting 이 단계로 끊어(sun_step) 바뀔 때만 모두 다시 그린다 — 매 프레임 계산 없음.

static var _data := {}
static var _alpha_cache := {}
static var sun_v := Vector2(0.0, 0.1)       # 높이 1px 당 그림자가 땅에서 밀리는 양 (x 옆, y 아래)
static var alpha := 0.3
var boxes: Array = []

static func rects_for(kind: String) -> Array:
	if _data.is_empty():
		var t := FileAccess.get_file_as_string("res://assets/sprites/nature/tree_shadows.json")
		var d = JSON.parse_string(t) if t != "" else null
		_data = d if d is Dictionary else {"_": []}
	return _data.get(kind, [])

## 그림의 열마다 가장 위 불투명 픽셀 높이 → 비슷한 높이의 열을 묶어 상자로. origin_y = 발밑(그림 안 y)
static func boxes_from_texture(kind: String, tex: Texture2D, origin_y: int) -> Array:
	if _alpha_cache.has(kind): return _alpha_cache[kind]
	var out: Array = []
	var img := tex.get_image()
	if img == null:
		_alpha_cache[kind] = out
		return out
	if img.is_compressed(): img.decompress()
	var w := img.get_width()
	var q := int(Data.raw.graphics.sun_shadow.column_px)
	var cx := w / 2.0
	# 열 묶음(q px)마다 가장 높은 불투명 픽셀의 높이 (4px 단위로 반올림)
	var zs: Array[int] = []
	for gx in range(0, w, q):
		var z := 0
		for xx in range(gx, mini(gx + q, w)):
			for y in origin_y:
				if img.get_pixel(xx, y).a > 0.5:
					z = maxi(z, origin_y - y)
					break
		zs.append(int(roundf(z / 4.0)) * 4)
	# 같은 높이로 이어진 묶음을 상자 하나로
	var i := 0
	while i < zs.size():
		var j := i
		while j + 1 < zs.size() and zs[j + 1] == zs[i]: j += 1
		if zs[i] > 0:
			var x0 := i * q
			var bw := mini((j + 1) * q, w) - x0
			out.append([x0 - cx, bw, 0, zs[i], clampi(int(bw * 0.25), 3, 10)])
		i = j + 1
	_alpha_cache[kind] = out
	return out

func _ready() -> void:
	z_index = -9
	z_as_relative = false
	add_to_group("rect_shadow")

func _draw() -> void:
	if boxes.is_empty() or alpha < 0.01: return
	var col := Color(0.06, 0.07, 0.18, alpha)
	var step_px := float(Data.raw.graphics.sun_shadow.step_px)
	# 상자마다: 높이를 몇 단으로 나눠 단마다 옆으로 밀린 직사각형 (비스듬한 선 대신 큰 직각 계단)
	var merged := {}
	for b in boxes:
		var x0: float = b[0]; var bw: float = b[1]; var z0: float = b[2]; var z1: float = b[3]; var d: float = b[4]
		var n := clampi(int(ceil(absf(sun_v.x) * (z1 - z0) / step_px)), 1, 8)
		for k in n:
			var za := lerpf(z0, z1, float(k) / n)
			var zb := lerpf(z0, z1, float(k + 1) / n)
			var x := int(roundf(x0 + sun_v.x * (za + zb) * 0.5))
			var ya := int(roundf(sun_v.y * za - d))
			var yb := maxi(ya + 1, int(roundf(sun_v.y * zb)))
			for y in range(ya, yb):
				var spans: Array = merged.get(y, [])
				spans.append(Vector2i(x, x + int(bw)))
				merged[y] = spans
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
