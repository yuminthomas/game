class_name FarLayer
extends Node2D
## 원경 층 (7단계 [8]): 낭떠러지 너머 멀리 더 거대한 메리디안 유적의 실루엣이 안개 속에 희미하게.
## 바닥 타일 뒤(z -30)에 그려져 낭떠러지 칸(바닥을 비운 곳)으로만 보인다. 카메라보다 느리게 움직여(패럴랙스 0.5) 멀어 보인다.
## 상자 규칙 그대로: 실루엣은 어둡고 채도 낮은 윗면 + 앞면 두 색, 위는 큰 계단으로 부서짐. 값은 data/graphics.json far_layer.
## 15단계 5: 오픈월드는 경계마다 '띠'(세계 px 사각형 + 모양 종류)를 받아 그 경계 너머에만 실루엣을 둔다
##   ruins(먼 유적) dunes(모래 언덕, 사막 쪽) smoke(연기 기둥, 평원 쪽) islands(떠 있는 땅 조각, 영겁의 틈 쪽) sea(바다 쪽 낮은 바위).
##   패럴랙스 때문에 실루엣은 그 경계에 카메라가 왔을 때 그 자리에 보이도록 미리 옮겨 둔다. 안개도 띠마다 짙게.

var shapes: Array = []        # [Rect2 (원경 좌표), 윗면 높이, 부서진 계단 [[x, w, d]…], 모양 종류]
var bands: Array = []         # [Rect2 (원경 좌표로 옮긴 띠), 종류]
var zone_rect := Rect2()
var _last := Vector2(INF, INF)

## band_list: [{"rect": Rect2 (세계 px), "style": "dunes" …}] — 비어 있으면 예전처럼 구역 전체에 흩뿌린다
func setup(bounds: Rect2, seed_key: String, band_list: Array = []) -> void:
	zone_rect = bounds
	z_index = -30
	z_as_relative = false
	var cfg: Dictionary = Data.raw.graphics.far_layer
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_key + "far")
	if band_list.is_empty():
		for i in int(cfg.count):
			var w := rng.randf_range(float(cfg.w[0]), float(cfg.w[1]))
			var h := rng.randf_range(float(cfg.h[0]), float(cfg.h[1]))
			var x := rng.randf_range(bounds.position.x - 100, bounds.end.x + 100)
			var y := rng.randf_range(bounds.position.y + h, bounds.end.y + 200)
			shapes.append(_shape(rng, Rect2(x, y - h, w, h).abs(), "ruins"))
		return
	var k := float(cfg.parallax)
	var c := bounds.get_center()
	for b in band_list:
		var br: Rect2 = b.rect
		var style: String = b.style
		var st: Dictionary = cfg.styles.get(style, cfg.styles.ruins)
		# 카메라가 띠 가운데 T 에 있을 때 그 자리에 보이게: P = T - (T - C)·k
		var shift: Vector2 = -(br.get_center() - c) * k
		bands.append([Rect2(br.position + shift, br.size), style])
		var n := int(br.size.x * br.size.y / float(st.area_per))
		for i in maxi(2, n):
			var w := rng.randf_range(float(st.w[0]), float(st.w[1]))
			var h := rng.randf_range(float(st.h[0]), float(st.h[1]))
			var x := rng.randf_range(br.position.x - w * 0.3, br.end.x - w * 0.7)
			var y := rng.randf_range(br.position.y + h * float(st.get("lift", 0.0)), br.end.y + float(st.get("sink", 40)))
			shapes.append(_shape(rng, Rect2(Vector2(x + shift.x, y - h + shift.y).round(), Vector2(w, h).round()), style))
	# 먼 것(위쪽)부터 그려 가까운 것이 덮게
	shapes.sort_custom(func(a, b): return a[0].end.y < b[0].end.y)

func _shape(rng: RandomNumberGenerator, r: Rect2, style: String) -> Array:
	var cfg: Dictionary = Data.raw.graphics.far_layer
	var st: Dictionary = cfg.styles.get(style, cfg.styles.ruins)
	var steps := []
	var sx := 0.0
	var smin := float(st.step[0]); var smax := float(st.step[1])
	while sx < r.size.x:
		var L := roundf(rng.randf_range(smin, smax))
		var d := 0.0
		if rng.randf() < float(st.break_chance): d = roundf(rng.randf_range(0, r.size.y * float(st.break_depth)))
		steps.append([sx, minf(L, r.size.x - sx), d])
		sx += L
	return [r, roundf(maxf(2.0, r.size.x * float(st.top_k))), steps, style]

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

func _col(a: Array) -> Color:
	return Color(a[0], a[1], a[2], a[3] if a.size() > 3 else 1.0)

func _draw() -> void:
	var cfg: Dictionary = Data.raw.graphics.far_layer
	var bg: Array = cfg.bg; var fog: Array = cfg.fog
	draw_rect(zone_rect.grow(1200), Color(bg[0], bg[1], bg[2]))
	for s in shapes:
		var r: Rect2 = s[0]
		var th: float = s[1]
		var st: Dictionary = cfg.styles.get(s[3], cfg.styles.ruins)
		var top := _col(st.top); var front := _col(st.front)
		for stp in s[2]:
			var x: float = r.position.x + stp[0]
			var y: float = r.position.y + stp[2]
			draw_rect(Rect2(x, y, stp[1], th), top)
			draw_rect(Rect2(x, y + th, stp[1], r.end.y - y - th), front)
		if st.get("float", false):
			# 떠 있는 땅 조각: 아래가 좁아지는 큰 계단 두 단 (밑동)
			var w1 := roundf(r.size.x * 0.6)
			draw_rect(Rect2(r.position.x + roundf((r.size.x - w1) * 0.5), r.end.y, w1, roundf(r.size.y * 0.5)), front.darkened(0.15))
			var w2 := roundf(r.size.x * 0.25)
			draw_rect(Rect2(r.position.x + roundf((r.size.x - w2) * 0.5), r.end.y + roundf(r.size.y * 0.5), w2, roundf(r.size.y * 0.4)), front.darkened(0.3))
	if bands.is_empty():
		# 안개: 아래로 갈수록 짙어지는 평평한 띠 3단 (그라데이션 대신 계단)
		var zr := zone_rect.grow(600)
		for i in 3:
			var a := float(fog[3]) * (i + 1) / 3.0
			draw_rect(Rect2(zr.position.x, zr.position.y + zr.size.y * (0.25 + 0.25 * i), zr.size.x, zr.size.y * 0.25), Color(fog[0], fog[1], fog[2], a))
		return
	# 띠마다 짙은 안개 3겹 (가장자리에서 멀어질수록 짙게 — 계단)
	for b in bands:
		var st: Dictionary = cfg.styles.get(b[1], cfg.styles.ruins)
		var fc: Array = st.get("fog", fog)
		var br: Rect2 = b[0]
		for i in 3:
			draw_rect(br.grow(float(cfg.band_fog_grow) * (2 - i)), Color(fc[0], fc[1], fc[2], float(fc[3]) / 3.0))
