class_name FarLayer
extends Node2D
## 원경 층 (7단계 [8]): 낭떠러지 너머 멀리 더 거대한 메리디안 유적의 실루엣이 안개 속에 희미하게.
## 바닥 타일 뒤(z -30)에 그려져 낭떠러지 칸(바닥을 비운 곳)으로만 보인다. 카메라보다 느리게 움직여(패럴랙스 0.5) 멀어 보인다.
## 상자 규칙 그대로: 실루엣은 어둡고 채도 낮은 윗면 + 앞면 두 색, 위는 큰 계단으로 부서짐. 값은 data/graphics.json far_layer.

var shapes: Array = []        # [Rect2 (원경 좌표), 윗면 높이, 부서진 계단 [[x, w, d]…]]
var zone_rect := Rect2()
var _last := Vector2(INF, INF)

func setup(bounds: Rect2, seed_key: String) -> void:
	zone_rect = bounds
	z_index = -30
	z_as_relative = false
	var cfg: Dictionary = Data.raw.graphics.far_layer
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_key + "far")
	for i in int(cfg.count):
		var w := rng.randf_range(float(cfg.w[0]), float(cfg.w[1]))
		var h := rng.randf_range(float(cfg.h[0]), float(cfg.h[1]))
		var x := rng.randf_range(bounds.position.x - 100, bounds.end.x + 100)
		var y := rng.randf_range(bounds.position.y + h, bounds.end.y + 200)
		var steps := []
		var sx := 0.0
		while sx < w:
			var L := rng.randf_range(8, 30)
			steps.append([sx, minf(L, w - sx), rng.randf_range(0, h * 0.25) if rng.randf() < 0.6 else 0.0])
			sx += L
		shapes.append([Rect2(x, y - h, w, h).abs(), roundf(w * 0.12), steps])

func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null: return
	var c := cam.get_screen_center_position()
	var k := float(Data.raw.graphics.far_layer.parallax)
	var off := ((c - zone_rect.get_center()) * k).round()
	if off != _last:
		_last = off
		position = off
		queue_redraw()

func _draw() -> void:
	var cfg: Dictionary = Data.raw.graphics.far_layer
	var bg: Array = cfg.bg; var front: Array = cfg.front; var top: Array = cfg.top; var fog: Array = cfg.fog
	draw_rect(zone_rect.grow(600), Color(bg[0], bg[1], bg[2]))
	for s in shapes:
		var r: Rect2 = s[0]
		var th: float = s[1]
		for st in s[2]:
			var x: float = r.position.x + st[0]
			var y: float = r.position.y + st[2]
			draw_rect(Rect2(x, y, st[1], th), Color(top[0], top[1], top[2]))
			draw_rect(Rect2(x, y + th, st[1], r.end.y - y - th), Color(front[0], front[1], front[2]))
	# 안개: 아래로 갈수록 짙어지는 평평한 띠 3단 (그라데이션 대신 계단)
	var zr := zone_rect.grow(600)
	for i in 3:
		var a := float(fog[3]) * (i + 1) / 3.0
		draw_rect(Rect2(zr.position.x, zr.position.y + zr.size.y * (0.25 + 0.25 * i), zr.size.x, zr.size.y * 0.25), Color(fog[0], fog[1], fog[2], a))
