class_name ZoneBuilder
extends RefCounted
## 지형·오브젝트 생성 도우미 (6단계, 원칙 0: 직선·직각). 15단계부터 tools/build_world 가 지역 하나(256×256 칸)를 통째로 만들 때 쓴다.
## 지형은 꼭짓점 격자(칸 수 + 1)로 정의하고, 칸마다 네 꼭짓점으로 웡 오토타일 번호를 고른다.
## 모든 영역·길은 직사각형 조각을 이어 붙여 만든다: 경계는 수평·수직으로 달리다 불규칙한 간격으로 직각으로 꺾인다.
## 높이: rim(높은 땅 윗면) 아래쪽에 face(절벽 옆면)가 face_h 칸 붙고, 계단(stairs)만 오르내릴 수 있다. void 는 낭떠러지.
## 오브젝트는 포아송 디스크(최소 간격)로 놓고, 모두 편집 가능한 Prop 노드로 저장한다.

const T := 16
const LAYERS := ["meadow", "dirt", "stone", "rim", "face", "void", "water"]
const SRC := {"grass": 0, "meadow": 1, "dirt": 2, "stone": 3, "water": 4, "rim": 5, "face": 6, "void": 7}
## 칸 코드 (GameZone.terrain): 0 막힘(숲) 1 풀 2 흙 3 돌 4 물 5 절벽(막힘) 6 높은 땅 7 낭떠러지(막힘) 8 계단
const WALKABLE := [1, 2, 3, 6, 8]
const GROUND := [1, 6]

var id := ""
var w := 60
var h := 40
var seed := 1
var rng := RandomNumberGenerator.new()
var walk := PackedByteArray()      # 꼭짓점: 1 = 걸을 수 있는 땅 (밖은 숲)
var vmask := {}                    # 지형 이름 -> PackedByteArray (꼭짓점)
var stair_cells := {}              # Vector2i -> true
var root: GameZone
var entities: Node2D
var decor: Node2D
var grid := {}                     # 공간 해시
var stats := {}
## 비워 둘 곳: [중심(px), 반지름(px)] — 포탈, 구역 입구, 마커 주변. 장애물이 여기 들어가지 않는다.
var keepout: Array = []
## 나무 색: 구역 분위기 (data 없이 구역마다 정함 (decided)). 나무 종류 → 색 번호 가중치
var tree_mix := {"round": 4, "tall": 2, "small": 2}
var leaf_pref := []                 # (8단계부터 쓰지 않음 — 색 조합 6개를 고르게)
var _codes := PackedByteArray()
## 15단계: 흩뿌리기 범위 (칸, 비면 전체) — 장소마다 밀도를 다르게
var scope := Rect2()
## 15단계: 걸을 수 있는 칸까지 거리 (칸, 최대 DWALK_MAX) — 화면에 보일 일 없는 깊은 숲에는 나무를 두지 않는다
var _dwalk := PackedByteArray()
const DWALK_MAX := 18

const TREE_COLOR_COUNT := 6       # 8단계 나무 색 조합 수 (tools/art/trees.py COLORS)
## 12단계 [3] 바닥 무늬 무리 (decided): 칸 수 TEX_CLUSTER_AREA 마다 무리 하나, 반지름 TEX_CLUSTER_R 칸, 무리 안 칸의 TEX_CLUSTER_FILL 만 무늬
## 13단계 [1]: 너무 비어 보여 무리를 늘림 (260 → 90칸마다), 무리 밖도 아주 조금. 흙은 가장자리 타일에 무늬가 더 자주
## 14단계 [1]: 풀밭·흙길 무늬를 조금 더 (무리 90 → 65칸마다, 무리 밖 4 → 7%, 흙 가장자리 55 → 70%·안쪽 20 → 30%)
const TEX_CLUSTER_AREA := 65.0
const TEX_CLUSTER_R := Vector2(2.0, 3.5)
const TEX_CLUSTER_FILL := 0.45
const TEX_SPARSE := 0.07
const TEX_DIRT_EDGE := 70
const TEX_DIRT_IN := 30

func _init(zone_id: String, width: int, height: int, s: int) -> void:
	id = zone_id; w = width; h = height; seed = s
	rng.seed = s
	walk.resize((w + 1) * (h + 1))
	for k in LAYERS:
		var a := PackedByteArray(); a.resize((w + 1) * (h + 1)); vmask[k] = a

## 흩뿌리기 자리 (px): scope 안
func rand_px() -> Vector2:
	var r := scope if scope.has_area() else Rect2(0, 0, w, h)
	return Vector2(rng.randf_range(r.position.x * T, r.end.x * T), rng.randf_range(r.position.y * T, r.end.y * T)).round()

func rand_cell_f(margin := 0.0) -> Vector2:
	var r := scope if scope.has_area() else Rect2(0, 0, w, h)
	return Vector2(rng.randf_range(r.position.x + margin, r.end.x - margin), rng.randf_range(r.position.y + margin, r.end.y - margin))

## 걸을 수 있는 칸까지 거리 (다중 시작 BFS, 지형이 바뀌면 다시)
func dist_walk(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h: return DWALK_MAX
	if _dwalk.is_empty():
		_dwalk.resize(w * h)
		_dwalk.fill(DWALK_MAX)
		var q: Array[Vector2i] = []
		for y in h:
			for x in w:
				if cell_code(x, y) != 0 and cell_code(x, y) != 7:
					_dwalk[y * w + x] = 0; q.append(Vector2i(x, y))
		var head := 0
		while head < q.size():
			var cur := q[head]; head += 1
			var d := _dwalk[cur.y * w + cur.x] + 1
			if d >= DWALK_MAX: continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = cur + o
				if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h: continue
				if _dwalk[n.y * w + n.x] > d:
					_dwalk[n.y * w + n.x] = d; q.append(n)
	return _dwalk[c.y * w + c.x]

# ---------- 꼭짓점 지형 ----------
func vi(x: int, y: int) -> int:
	return y * (w + 1) + x

func set_v(layer: String, x: int, y: int, on := true) -> void:
	if x < 0 or y < 0 or x > w or y > h: return
	_codes = PackedByteArray()
	_dwalk = PackedByteArray()
	if layer == "walk": walk[vi(x, y)] = 1 if on else 0
	else: vmask[layer][vi(x, y)] = 1 if on else 0

func get_v(layer: String, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x > w or y > h: return false
	if layer == "walk": return walk[vi(x, y)] == 1
	return vmask[layer][vi(x, y)] == 1

## 꼭짓점 직사각형 (양 끝 포함)
func rect(layer: String, x0: int, y0: int, x1: int, y1: int, walkable := true, on := true) -> void:
	for y in range(mini(y0, y1), maxi(y0, y1) + 1):
		for x in range(mini(x0, x1), maxi(x0, x1) + 1):
			set_v(layer, x, y, on)
			if walkable and layer != "walk" and on: set_v("walk", x, y)

## 직교 덩어리 (11단계 [2]): 타원 윤곽을 4~7줄 묶음마다 같은 폭으로 붙잡고, 폭은 2칸 단위로 맞춰
## 경계가 길게 곧게 달리다 큰 직각 계단으로만 꺾인다 (작은 톱니·좌우 흔들기 없음). jitter 는 예전 호출 호환용(쓰지 않음).
func area(layer: String, c: Vector2, r: Vector2, jitter := 2, walkable := true, on := true) -> void:
	var y := int(c.y - r.y)
	var y_end := int(c.y + r.y)
	while y <= y_end:
		var L := rng.randi_range(4, 7)
		if y_end - (y + L - 1) < 3: L = y_end - y + 1        # 끝에 짧은 줄이 남지 않게 합친다
		var mid := y + L * 0.5
		var t := clampf((mid - c.y) / r.y, -1.0, 1.0)
		var hw := r.x * sqrt(maxf(0.0, 1.0 - t * t))
		hw = maxf(hw, r.x * 0.45)
		hw = maxf(2.0, roundf(hw / 2.0) * 2.0)
		rect(layer, int(round(c.x - hw)), y, int(round(c.x + hw)), mini(y + L - 1, y_end), walkable, on)
		y += L

## 직교 길: 점 사이를 가로→세로 (또는 세로→가로) 두 다리로 잇는다. width = 칸 수.
## 11단계 [2]: 기본 jitter 0 — 다리는 곧은 직선, 꺾이는 곳은 모퉁이의 직각뿐.
func path(layer: String, pts: Array, width := 2, walkable := true, jitter := 0) -> void:
	for i in pts.size() - 1:
		var a := Vector2i(pts[i])
		var b := Vector2i(pts[i + 1])
		var corner := Vector2i(b.x, a.y) if (i % 2 == 0) == (rng.randf() < 0.75) else Vector2i(a.x, b.y)
		_leg(layer, a, corner, width, walkable, jitter)
		_leg(layer, corner, b, width, walkable, jitter)

func _leg(layer: String, a: Vector2i, b: Vector2i, width: int, walkable: bool, jitter: int) -> void:
	var lo := -(width / 2)
	var hi := lo + width
	if a == b:
		rect(layer, a.x + lo, a.y + lo, a.x + hi, a.y + hi, walkable)
		return
	var horiz := a.y == b.y
	var s0 := a.x if horiz else a.y
	var s1 := b.x if horiz else b.y
	var dir := 1 if s1 >= s0 else -1
	var n := absi(s1 - s0)
	var pos := 0
	var off := 0
	while pos <= n:
		var L := rng.randi_range(3, 8)
		var last := pos + L >= n
		var first := pos == 0
		off = 0 if (first or last) else clampi(off + rng.randi_range(-1, 1), -jitter, jitter)
		var p0 := s0 + dir * pos
		var p1 := s0 + dir * mini(pos + L, n)
		if horiz: rect(layer, p0 + lo * dir, a.y + lo + off, p1 - lo * dir, a.y + hi + off, walkable)
		else: rect(layer, a.x + lo + off, p0 + lo * dir, a.x + hi + off, p1 - lo * dir, walkable)
		pos += L

## 풀밭 무늬 대신 숲 바닥 조각 (직교 덩어리 몇 개)
func meadow_patches(count: int, rmin := 2.0, rmax := 5.0, avoid: Array = []) -> void:
	for i in count:
		var c := rand_cell_f(2)
		if avoid.any(func(r): return r.has_point(c)): continue
		area("meadow", c, Vector2(rng.randf_range(rmin, rmax), rng.randf_range(rmin * 0.6, rmax * 0.7)), 1, false)

## 숲 그늘 띠: 숲(걸을 수 없는 곳) 가장자리에서 band 칸 안의 땅을 한 단계 어두운 숲 바닥으로.
## 숲 경계가 이미 직각 계단이라 띠도 그대로 따라간다 (얼룩 무늬 없이 넓고 평평한 색면 유지).
func forest_floor(band := 2) -> void:
	var on := []
	for y in h + 1:
		for x in w + 1:
			if not get_v("walk", x, y): continue
			var near := false
			for dy in range(-band, band + 1):
				for dx in range(-band, band + 1):
					var xx := x + dx
					var yy := y + dy
					if xx >= 0 and yy >= 0 and xx <= w and yy <= h and not get_v("walk", xx, yy): near = true
			if near: on.append(Vector2i(x, y))
	for v in on: set_v("meadow", v.x, v.y)

## 높은 땅: 윗면(rim) + 아래쪽 절벽 옆면(face, face_h 칸). 덩어리 모양은 area 와 같다.
func plateau(c: Vector2, r: Vector2, face_h := 2) -> void:
	var before: PackedByteArray = vmask["rim"].duplicate()
	area("rim", c, r, 2, true)
	# 아래 가장자리 정리: 열마다 윗면을 '가장 낮은 끝 - (0~2칸, 3~7열 구간마다)' 까지 채운다.
	# 위가 넓고 아래가 좁은 줄 때문에 옆면이 윗면 한가운데 떠 보이던 문제(6단계 점검 1회차) 수정
	# 14단계 [6]: 이 높은 땅의 꼭짓점만 본다 — 예전엔 구역 전체의 윗면 열을 훑어 두 번째 높은 땅이 첫 번째 것의 몇 열을
	# 한 칸 더 내려 채웠고, 그 열은 옛 옆벽 꼭짓점 위에 윗면이 겹쳐 옆벽이 3칸으로 늘어나고 윗면 테두리가 끊겼다.
	var mine := func(x: int, y: int) -> bool: return get_v("rim", x, y) and before[vi(x, y)] == 0
	var yb := -1
	var x_lo := w
	var x_hi := -1
	for px in w + 1:
		for y in range(h, -1, -1):
			if mine.call(px, y):
				yb = maxi(yb, y); x_lo = mini(x_lo, px); x_hi = maxi(x_hi, px)
				break
	var cx := x_lo
	while cx <= x_hi:
		var L := rng.randi_range(3, 7)
		var off := rng.randi_range(0, 2) if (cx > x_lo + 1 and cx + L < x_hi - 1) else 2
		for xx in range(cx, mini(cx + L, x_hi + 1)):
			var top := -1
			for y in h + 1:
				if mine.call(xx, y): top = y; break
			if top < 0: continue
			for y in range(top, yb - off + 1): set_v("rim", xx, y); set_v("walk", xx, y); set_v("face", xx, y, false)
		cx += L
	for x in w + 1:
		for y in range(h, -1, -1):
			if get_v("rim", x, y) and not get_v("rim", x, y + 1):
				for k in range(1, face_h + 1):
					if not get_v("rim", x, y + k): set_v("face", x, y + k); set_v("walk", x, y + k)

## 계단: 높은 땅 아래 가장자리 (x, rim_bottom 꼭짓점 줄) 에 폭 width 칸. 지나는 칸을 걸을 수 있게 표시하고 그림을 놓는다.
func stairs(x: int, y_bottom_vertex: int, width := 2, face_h := 2) -> void:
	# 계단 폭 안에서 가장 낮은 절벽 끝까지 덮는다 (열마다 높은 땅 끝이 다를 수 있다)
	var low := y_bottom_vertex
	for cx in range(x, x + width + 1): low = maxi(low, rim_bottom(cx))
	for cy in range(y_bottom_vertex - 1, low + face_h + 1):
		for cx in range(x, x + width):
			stair_cells[Vector2i(cx, cy)] = true
			set_v("walk", cx, cy); set_v("walk", cx + 1, cy); set_v("walk", cx, cy + 1); set_v("walk", cx + 1, cy + 1)
	_codes = PackedByteArray()
	var pos := Vector2((x + width * 0.5) * T, (y_bottom_vertex + face_h + 0.5) * T)
	var s := Prop.new()
	s.kind = "stairs_%d" % (0 if width <= 2 else 1)
	s.position = pos.round()
	s.name = "Stairs%d" % stair_cells.size()
	stats["stairs"] = stats.get("stairs", 0) + 1
	_pending_stairs.append(s)
	keep_clear(Vector2(x + width * 0.5, y_bottom_vertex + face_h + 1), 2.0)
	keep_clear(Vector2(x + width * 0.5, y_bottom_vertex - 1.5), 2.0)
var _pending_stairs: Array = []

## 높은 땅 아래 가장자리 꼭짓점 줄 (x 열에서)
func rim_bottom(x: int) -> int:
	for y in range(h, -1, -1):
		if get_v("rim", x, y): return y
	return -1

# ---------- 칸 판정 ----------
func corners(layer: String, x: int, y: int) -> int:
	return int(get_v(layer, x, y)) | int(get_v(layer, x + 1, y)) << 1 | int(get_v(layer, x + 1, y + 1)) << 2 | int(get_v(layer, x, y + 1)) << 3

func _compute_code(x: int, y: int) -> int:
	if bit_count(corners("water", x, y)) >= 3: return 4
	if stair_cells.has(Vector2i(x, y)): return 8
	if bit_count(corners("walk", x, y)) < 2: return 0
	if bit_count(corners("void", x, y)) >= 2: return 7
	if bit_count(corners("face", x, y)) >= 2: return 5
	var rc := bit_count(corners("rim", x, y))
	if rc == 4: return 3 if bit_count(corners("stone", x, y)) >= 2 else (2 if bit_count(corners("dirt", x, y)) >= 2 else 6)
	if rc > 0: return 5                      # 높은 땅 가장자리: 오르내릴 수 없음 (계단만)
	if bit_count(corners("stone", x, y)) >= 2: return 3
	if bit_count(corners("dirt", x, y)) >= 2: return 2
	return 1

func cell_code(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= w or y >= h: return 0
	if _codes.is_empty():
		_codes.resize(w * h)
		for yy in h:
			for xx in w: _codes[yy * w + xx] = _compute_code(xx, yy)
	return _codes[y * w + x]

static func bit_count(m: int) -> int:
	return (m & 1) + (m >> 1 & 1) + (m >> 2 & 1) + (m >> 3 & 1)

func walkable_cell(c: Vector2i) -> bool:
	return cell_code(c.x, c.y) in WALKABLE

func dist_to_forest(c: Vector2i, maxd := 6) -> int:
	for d in range(0, maxd + 1):
		for dy in range(-d, d + 1):
			for dx in range(-d, d + 1):
				if absi(dx) != d and absi(dy) != d: continue
				var cc := c + Vector2i(dx, dy)
				if cc.x < 0 or cc.y < 0 or cc.x >= w or cc.y >= h or cell_code(cc.x, cc.y) == 0: return d
	return maxd + 1

func near_blocked_terrain(c: Vector2i, m := 1) -> bool:
	for dy in range(-m, m + 1):
		for dx in range(-m, m + 1):
			if cell_code(c.x + dx, c.y + dy) in [4, 5, 7, 8]: return true
	return false

# ---------- 장면 만들기 ----------
func begin(zone_id: String) -> void:
	root = GameZone.new()
	root.name = zone_id.capitalize().replace(" ", "")
	root.zone_id = zone_id

func own(n: Node) -> void:
	n.owner = root
	for c in n.get_children(): own(c)

func add(n: Node, parent: Node = null) -> Node:
	(parent if parent else root).add_child(n)
	own(n)
	return n

func build_tiles(tileset: TileSet) -> void:
	var names := ["Ground", "Meadow", "Rim", "Dirt", "Stone", "Face", "FaceShade", "Void", "Water"]
	var layers := {}
	for nm in names:
		var l := TileMapLayer.new()
		l.name = nm
		l.tile_set = tileset
		l.z_index = -20
		l.z_as_relative = false
		add(l)
		layers[nm] = l
	# 14단계 [6]: 옆벽 아래 짧은 그늘 — 흰 가림막 타일을 반투명 어두운 색으로 곱해 풀·흙·돌 어느 땅 위에서도 한 단계 어둡게
	var sc: Array = Data.raw.graphics.terrain.face_shade
	layers.FaceShade.self_modulate = Color(sc[0], sc[1], sc[2], sc[3])
	# 12단계 [3]: 바닥 무늬(잡초·들꽃 점, 흙의 작은 돌·진한 점)는 고르게 흩지 않고 몇 군데 작은 무리에만.
	# 무리 자리는 따로 쓰는 난수로 정해 오브젝트 배치 난수 순서는 그대로.
	var crng := RandomNumberGenerator.new()
	crng.seed = seed * 7919 + 11
	# 15단계: 무리를 8칸 칸막이에 나눠 두고 둘레 칸막이만 본다 (256×256 지역에서 무리 1000개를 칸마다 다 보면 너무 느림)
	var buckets := {}
	for i in maxi(3, int(w * h / TEX_CLUSTER_AREA)):
		var cc := Vector2(crng.randf_range(0, w), crng.randf_range(0, h))
		var bk := Vector2i(cc / 8.0)
		if not buckets.has(bk): buckets[bk] = []
		buckets[bk].append([cc, crng.randf_range(TEX_CLUSTER_R.x, TEX_CLUSTER_R.y)])
	for y in h:
		for x in w:
			var hv := absi(hash(Vector2i(x, y) * seed)) % 100
			var in_cluster := false
			var here := Vector2(x + 0.5, y + 0.5)
			var hb := Vector2i(here / 8.0)
			for by in range(-1, 2):
				for bx in range(-1, 2):
					for c in buckets.get(hb + Vector2i(bx, by), []):
						if (c[0] as Vector2).distance_to(here) < c[1]: in_cluster = true
			# 풀: 무리 안 TEX_CLUSTER_FILL, 무리 밖은 TEX_SPARSE 만 무늬 (넓은 빈 곳이 남는다)
			var marked := hv < int((TEX_CLUSTER_FILL if in_cluster else TEX_SPARSE) * 100)
			var variant := 1 + hv % 3 if marked else 0
			if cell_code(x, y) != 7:          # 낭떠러지 칸은 바닥을 비워 원경 층이 보이게
				layers.Ground.set_cell(Vector2i(x, y), SRC.grass, Vector2i(variant, 0))
			for k in LAYERS:
				var m := corners(k, x, y)
				if m != 0:
					var row := 0
					var h2 := absi(hash(Vector2i(x * 7 + 3, y * 13 + 5) * seed)) % 100
					if k == "dirt":           # 흙: 가장자리 타일에 무늬가 더 자주
						row = 1 + h2 % 3 if h2 < (TEX_DIRT_EDGE if m != 15 else TEX_DIRT_IN) else 0
					elif k == "stone": row = h2 % 4      # 돌바닥: 변형 넷을 고르게 섞는다
					elif k == "water": row = shore_row(x, y)
					elif k == "face":                 # 14단계 [6]: 옆벽 이음매 변형 넷을 섞고, 그늘 가림막(행 4)을 따로 층에
						row = h2 % 4
						layers.FaceShade.set_cell(Vector2i(x, y), SRC.face, Vector2i(m, 4))
					layers[k.capitalize()].set_cell(Vector2i(x, y), SRC[k], Vector2i(m, row))
	var terr := PackedByteArray(); terr.resize(w * h)
	for y in h:
		for x in w: terr[y * w + x] = cell_code(x, y)
	root.size = Vector2i(w, h)
	root.terrain = terr

## 12단계 [7] 물가 젖은 땅 띠 색: 이 칸 둘레 땅 종류 (돌 3 > 흙 2 > 숲 바닥 1 > 풀 0)
func shore_row(x: int, y: int) -> int:
	if corners("stone", x, y) != 0: return 3
	if corners("dirt", x, y) != 0: return 2
	if corners("meadow", x, y) != 0: return 1
	return 0

## 충돌 사분면 지도 (반 칸 = 8px, 1 = 막힘). 14단계 [6]: 칸 단위로 막으면 윗면 가장자리·옆벽 아래에 8px 씩 '보이지 않는 벽'이 생겼다 —
## 그림(웡 타일)은 칸을 네 사분면으로 나눠 꼭짓점 값대로 칠하므로 충돌도 사분면마다. 절벽 칸(5)은 사분면마다:
## 옆벽 꼭짓점이면 막힘, 윗면과 땅이 섞인 칸에서는 땅 쪽 사분면을 막아 윗면↔땅 사이 벽을 그림 경계에 둔다.
func blocker_quads() -> PackedByteArray:
	var blk := PackedByteArray(); blk.resize(w * 2 * h * 2)
	for y in h:
		for x in w:
			var code := cell_code(x, y)
			if code in WALKABLE: continue
			var vs := [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x, y + 1), Vector2i(x + 1, y + 1)]
			var qs := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]
			var has_rim := corners("rim", x, y) != 0
			for i in 4:
				var v: Vector2i = vs[i]
				var b2 := true
				if code == 5:
					var on_face := get_v("face", v.x, v.y) and not get_v("rim", v.x, v.y)
					var on_rim := get_v("rim", v.x, v.y)
					if on_face or not get_v("walk", v.x, v.y): b2 = true
					elif on_rim: b2 = false
					else: b2 = has_rim               # 땅 쪽: 윗면과 맞닿은 칸이면 막음 (옆 가장자리 벽), 옆벽 아래·옆이면 열림
				if b2: blk[(y * 2 + qs[i].y) * w * 2 + x * 2 + qs[i].x] = 1
	return blk

## 사분면 지도의 칸 범위 r(칸) 안만 가로 줄로 묶어 충돌 모양을 body 에 넣는다
func emit_blockers(blk: PackedByteArray, body: Node, r: Rect2i) -> void:
	var H := T / 2
	for qy in range(r.position.y * 2, r.end.y * 2):
		var qx := r.position.x * 2
		while qx < r.end.x * 2:
			if blk[qy * w * 2 + qx] == 0:
				qx += 1; continue
			var q0 := qx
			while qx < r.end.x * 2 and blk[qy * w * 2 + qx] == 1: qx += 1
			var cs := CollisionShape2D.new()
			var rs := RectangleShape2D.new(); rs.size = Vector2((qx - q0) * H, H)
			cs.shape = rs
			cs.position = Vector2((q0 + qx) * H / 2.0, qy * H + H / 2.0)
			body.add_child(cs)

func build_blockers() -> void:
	var body := StaticBody2D.new()
	body.name = "Blockers"
	body.collision_layer = 4
	body.collision_mask = 0
	add(body)
	emit_blockers(blocker_quads(), body, Rect2i(0, 0, w, h))
	for rr in [Rect2(-T, -T, (w + 2) * T, T), Rect2(-T, h * T, (w + 2) * T, T), Rect2(-T, 0, T, h * T), Rect2(w * T, 0, T, h * T)]:
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new(); r.size = rr.size
		cs.shape = r; cs.position = rr.get_center()
		body.add_child(cs)
	own(body)

func make_containers() -> void:
	decor = Node2D.new(); decor.name = "Decor"; add(decor)
	entities = Node2D.new(); entities.name = "Entities"; entities.y_sort_enabled = true; add(entities)
	var mk := Node2D.new(); mk.name = "Markers"; add(mk)
	for s in _pending_stairs: add(s, decor)
	_pending_stairs.clear()

func marker(name: String, cell: Vector2) -> void:
	var m := Marker2D.new()
	m.name = name
	m.position = cell * T
	add(m, root.get_node("Markers"))

# ---------- 포아송 배치 ----------
func _hash_key(p: Vector2) -> Vector2i:
	return Vector2i(floor(p.x / 32), floor(p.y / 32))

func free_at(p: Vector2, r: float) -> bool:
	var k := _hash_key(p)
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			for q in grid.get(k + Vector2i(dx, dy), []):
				if p.distance_to(q[0]) < (r + q[1]) * 0.5: return false
	return true

func reserve(p: Vector2, r: float) -> void:
	var k := _hash_key(p)
	if not grid.has(k): grid[k] = []
	grid[k].append([p, r])

# ---------- 길 위 배치 금지 (모든 구역 공통) ----------
## 길(흙 2·돌 3·계단 8) 칸에서 margin 칸 안이면 true
func near_path(p: Vector2, margin := 1) -> bool:
	var c := Vector2i(floor(p.x / T), floor(p.y / T))
	for dy in range(-margin, margin + 1):
		for dx in range(-margin, margin + 1):
			var cc := c + Vector2i(dx, dy)
			if cc.x < 0 or cc.y < 0 or cc.x >= w or cc.y >= h: continue
			var code := cell_code(cc.x, cc.y)
			if code == 2 or code == 3 or code == 8: return true
	return false

func in_keepout(p: Vector2, extra := 0.0) -> bool:
	for k in keepout:
		if p.distance_to(k[0]) < k[1] + extra: return true
	return false

## 비울 곳 등록 (칸 좌표, 반지름 칸)
func keep_clear(cell: Vector2, radius_cells: float) -> void:
	keepout.append([cell * T, radius_cells * T])

const NATURE_RE := "^(tree|bush|rock)_"
## 배치 규칙: 나무·덤불·바위는 길에서 1칸 안 금지, 그 밖의 놓을 것(소품)은 길 칸 위 금지.
## 포탈·입구 주변(keepout)은 모두 금지. 장식(decor)과 on_path=true 로 놓는 것(광장 동상 등)은 예외.
## 절벽·계단·물 바로 곁에도 막는 물체를 두지 않는다 (계단 입구가 막히지 않게).
func placement_ok(kind: String, pos_in: Vector2) -> bool:
	var pos := pos_in.round()
	var rule := Prop.rule_for(kind)
	if rule.get("decor", false): return true
	var nature := RegEx.create_from_string(NATURE_RE).search(kind) != null
	if in_keepout(pos, 10.0 if nature else 0.0): return false
	var c := Vector2i(floor(pos.x / T), floor(pos.y / T))
	if not cell_code(c.x, c.y) in WALKABLE and cell_code(c.x, c.y) != 0: return false
	if rule.has("collider") and cell_code(c.x, c.y) != 0 and near_blocked_terrain(c, 0): return false
	if nature: return not near_path(pos, 1)
	for dx in [-8.0, 0.0, 8.0]:
		if near_path(pos + Vector2(dx, -2), 0): return false
	return true

static var _NO_FLIP := RegEx.create_from_string("^(st_|v_|giant_|pillar|ruin_wall|arch|block|rubble|statue|stairs|windmill|torch|device|chronolith|meridian|rock|well|fountain|stone_|fence|plaza|brazier|lantern)")

## 오브젝트를 놓는다 (편집 가능한 Prop 노드). 배치 규칙에 걸리면 놓지 않고 null.
func prop(kind: String, pos: Vector2, solid := true, parent: Node = null, tint_amount := 0.03, on_path := false) -> Prop:
	if not on_path and not placement_ok(kind, pos):
		stats["skip"] = stats.get("skip", 0) + 1
		return null
	var p := Prop.new()
	p.kind = kind
	p.position = pos.round()
	p.solid = solid
	# 돌·구조물·바위는 오른쪽 옆면이 어둡게 그려져 있어 좌우로 뒤집으면 명암 규칙(ART_STYLE 10장 3)이 깨진다 → 뒤집지 않음
	p.flip = rng.randf() < 0.5 and not _NO_FLIP.search(kind)
	# 개체마다 아주 약한 명도 차이 (색상은 팔레트 그대로)
	var v := 1.0 + rng.randf_range(-tint_amount, tint_amount)
	p.tint = Color(v, v, v)
	var base := kind.split("_")[0]
	p.name = base.capitalize() + str(stats.get(base, 0))
	stats[base] = stats.get(base, 0) + 1
	add(p, parent if parent else entities)
	return p

## 나무 종류 (8단계): round / tall / small × 변형 0~3 × 색 조합 0~5 (tools/art/trees.py).
## 같은 색 조합의 나무가 바로 옆(56px 안)에 붙어 반복되지 않게 고른다.
var _tree_cols: Array = []          # [위치, 색 조합]
const DEEP_TREE_COLORS := [1, 2, 5]   # 숲 안쪽: 짙은 숲 초록·청록·짙은 남청 (10단계)
func tree_kind(size: String, at := Vector2.INF, deep := false) -> String:
	var total := 0
	for k in tree_mix: total += tree_mix[k]
	var r := rng.randi() % total
	var t := "round"
	for k in tree_mix:
		r -= tree_mix[k]
		if r < 0: t = k; break
	var near := []
	if at != Vector2.INF:
		for e in _tree_cols:
			if (e[0] as Vector2).distance_to(at) < 56.0: near.append(e[1])
	# 숲 안쪽(막힌 칸) 나무는 어두운 색 조합만 — 밝은 나무가 어두운 나무 틈으로 사각형 조각처럼 튀어 보이지 않게 (10단계 [1])
	var pool: Array = DEEP_TREE_COLORS if deep else range(TREE_COLOR_COUNT)
	var opts := []
	for c in pool:
		if not c in near: opts.append(c)
	if opts.is_empty(): opts = pool.duplicate()
	var ci: int = opts[rng.randi() % opts.size()]
	if at != Vector2.INF: _tree_cols.append([at, ci])
	rng.randf()                       # 예전과 같은 수만큼 난수를 써서 다른 오브젝트 배치가 바뀌지 않게
	return "tree_%s_%d_%s_%d" % [t, rng.randi() % 4, size, ci]

## 12단계 [1]: 덤불은 큼직하고 깔끔한 big·thicket 만 (low·fern·flower 같은 작은 조각은 쓰지 않음)
const BUSH_PASS := ["big", "thicket"]
const BUSH_BLOCK := ["big", "thicket"]

func bush_kind(blocking := false) -> String:
	var k: String = (BUSH_BLOCK if blocking else BUSH_PASS)[rng.randi() % 2]
	return "bush_%s_%d_%d" % [k, rng.randi() % 4, rng.randi() % 3]

## 덤불 무리: 숲 가장자리·나무 밑동 둘레에 2~3개씩 (11단계: 적게). 막는 덤불은 숲 가장자리 1칸 안에서만.
func scatter_bushes(clusters: int, avoid: Array = []) -> void:
	var done := 0
	for i in clusters * 30:
		if done >= clusters: break
		var p := rand_px()
		var c := Vector2i(p / T)
		if not cell_code(c.x, c.y) in GROUND: continue
		if dist_to_forest(c, 4) > 3: continue
		if avoid.any(func(r): return r.has_point(p / T)): continue
		var n := 1                                # 12단계 [1]: 숲 가장자리에 한 그루씩 드물게
		var put := 0
		for j in n * 3:
			if put >= n: break
			var q := p + Vector2(rng.randi_range(-24, 24), rng.randi_range(-12, 12))
			var qc := Vector2i(q / T)
			if not cell_code(qc.x, qc.y) in GROUND: continue
			var block := dist_to_forest(qc, 2) <= 1 and rng.randf() < 0.4
			var rad := 18.0 if block else 12.0
			if not free_at(q, rad): continue
			if prop(bush_kind(block), q, block) != null:
				reserve(q, rad)
				put += 1
		if put > 0: done += 1

## 숲: 막힌 칸과 가장자리에 나무를 빽빽하게, 안쪽으로 갈수록 듬성하게
func scatter_forest(edge_spill := 2, density := 1.0) -> void:
	var sr := scope if scope.has_area() else Rect2(0, 0, w, h)
	var tries := int(sr.size.x * sr.size.y * 0.75 * density)          # 7단계: 상자 나무는 크고 또렷해 덜 빽빽하게
	for i in tries:
		var p := rand_px()
		var c := Vector2i(p / T)
		var code := cell_code(c.x, c.y)
		var inside := code == 0
		if inside and dist_walk(c) >= DWALK_MAX - 2: continue      # 15단계: 어디서도 보이지 않는 깊은 숲은 비운다
		if not inside and not code in GROUND: continue
		var df := 0 if inside else dist_to_forest(c, edge_spill + 1)
		if not inside and df > edge_spill: continue
		var keep := 1.0 if inside else 0.3 / df
		if rng.randf() > keep: continue
		var size := "l" if rng.randf() < (0.6 if inside else 0.3) else ("m" if rng.randf() < 0.6 else "s")
		var r: float = {"l": 34.0, "m": 27.0, "s": 19.0}[size]
		if not free_at(p, r): continue
		var tp := prop(tree_kind(size, p, inside), p, not inside)
		if tp == null: continue
		if inside: tp.tint = Color(0.84, 0.87, 0.92)       # 숲 덩어리는 한 단계 어둡게 (난수 안 씀)
		reserve(p, r)
		if rng.randf() < 0.12 and not inside:          # 12단계 [1]: 덤불은 숲 가장자리 나무 밑동에만, 드물게
			var bp := p + Vector2(rng.randi_range(-16, 16), rng.randi_range(6, 14))
			if free_at(bp, 10) and prop(bush_kind(false), bp, false) != null: reserve(bp, 10)

## 들판 안쪽의 나무 무리 (몇 곳에 모여 서고 나머지는 빈터)
func scatter_groves(count: int, avoid: Array = [], per := Vector2i(2, 4)) -> void:
	var placed_n := 0
	for i in count * 40:
		if placed_n >= count: break
		var c0 := rand_cell_f(4)
		if not cell_code(int(c0.x), int(c0.y)) in GROUND or dist_to_forest(Vector2i(c0), 3) < 3: continue
		if avoid.any(func(r): return r.has_point(c0)): continue
		var n := rng.randi_range(per.x, per.y)
		var any := false
		for j in n * 4:
			if n <= 0: break
			var p := (c0 + Vector2(rng.randf_range(-3, 3), rng.randf_range(-2, 2))) * T
			var size := "m" if rng.randf() < 0.55 else ("l" if rng.randf() < 0.5 else "s")
			var r: float = {"l": 36.0, "m": 28.0, "s": 20.0}[size]
			if not free_at(p, r): continue
			if prop(tree_kind(size, p), p, true) == null: continue
			reserve(p, r); n -= 1; any = true
			for k in (1 if rng.randf() < 0.3 else 0):
				var bp := p + Vector2(rng.randi_range(-18, 18), rng.randi_range(4, 12))
				if free_at(bp, 10) and prop(bush_kind(false), bp, false) != null: reserve(bp, 10)
		if any: placed_n += 1

func scatter_small(kinds: Array, count: int, radius: float, where := GROUND, parent: Node = null, solid := true, avoid: Array = [], cluster := 0) -> void:
	## cluster > 0 이면 자리 하나를 고르고 그 둘레에 cluster 개까지 모아 놓는다 (자리마다 시도 횟수 제한)
	var done := 0
	var per: int = maxi(1, cluster)
	for i in count * 30:
		if done >= count: break
		var center := rand_px()
		var put := 0
		for j in (per * 6 if cluster > 0 else 1):
			if put >= per or done >= count: break
			var p := center if j == 0 else center + Vector2(rng.randi_range(-30, 30), rng.randi_range(-16, 16))
			var c := Vector2i(p / T)
			if not cell_code(c.x, c.y) in where: continue
			if avoid.any(func(r): return r.has_point(p / T)): continue
			if not free_at(p, radius): continue
			var k: String = kinds[rng.randi() % kinds.size()]
			if prop(k, p, solid, parent) == null: continue
			reserve(p, radius)
			put += 1; done += 1

## 바닥 장식 오브젝트(풀·풀숲·꽃·자갈·낙엽 조각)는 12단계 [1]에서 없앴다 — 작은 사각 덩어리가 흩어져 지저분했다.
## 풀밭·흙길의 은은한 무늬는 바닥 타일 안에 넣는다 (tools/art/ground.py, 12단계 [3]).

## 빛나는 식물·버섯 무리 (물가·숲 가장자리)
func glow_flora(count: int, avoid: Array = []) -> void:
	var done := 0
	for i in count * 40:
		if done >= count: break
		var p := rand_px()
		var c := Vector2i(p / T)
		if not cell_code(c.x, c.y) in GROUND or avoid.any(func(r): return r.has_point(p / T)): continue
		var near_water := false
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if cell_code(c.x + dx, c.y + dy) == 4: near_water = true
		if not near_water and dist_to_forest(c, 2) > 1: continue
		if not free_at(p, 14): continue
		var kind := "glowplant_%d" % (rng.randi() % 4) if near_water or rng.randf() < 0.5 else "mushroom_%d" % (2 + rng.randi() % 2)
		if prop(kind, p, false, decor) != null:
			reserve(p, 14); done += 1

## 화면 가장자리 앞쪽 나뭇가지 (어두운 실루엣). 새 나무 그림을 쓴다.
func foreground_branches(count: int) -> void:
	var fg := Node2D.new()
	fg.name = "Foreground"
	fg.set_script(load("res://scripts/zones/foreground.gd"))
	add(fg)
	for i in count:
		var along := rng.randf()
		var side := rng.randi() % 3      # 0 아래, 1 왼쪽, 2 오른쪽
		var pos: Vector2
		match side:
			0: pos = Vector2(along * w * T, h * T + rng.randi_range(10, 40))
			1: pos = Vector2(-rng.randi_range(0, 20), along * h * T)
			_: pos = Vector2(w * T + rng.randi_range(0, 20), along * h * T)
		var s := Sprite2D.new()
		s.texture = load("res://assets/sprites/nature/tree_%s_%d_l_%d.png" % [["round", "tall", "small"][rng.randi() % 3], rng.randi() % 4, rng.randi() % TREE_COLOR_COUNT])
		s.position = pos.round()
		s.offset = Vector2(-s.texture.get_width() / 2, -s.texture.get_height() + 10)
		s.name = "Branch%d" % i
		add(s, fg)

func save(p: String) -> void:
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK: push_error("pack 실패 %d" % err)
	err = ResourceSaver.save(ps, p)
	if err != OK: push_error("저장 실패 %d" % err)
	print("[zones] %s: %d×%d, 오브젝트 %s" % [p, w, h, str(stats)])
