class_name ZoneBuilder
extends RefCounted
## 구역 장면 생성 도우미. tools/build_zones.tscn 이 쓴다.
## 지형은 꼭짓점 격자(칸 수 + 1)로 정의하고, 칸마다 네 꼭짓점으로 웡 오토타일 번호를 고른다.
## 오브젝트는 노이즈 밀도 + 포아송 디스크(최소 간격)로 불규칙하게 놓고, 모두 편집 가능한 노드로 저장한다.

const T := 16
const LAYERS := ["meadow", "dirt", "stone", "water"]
const SRC := {"grass": 0, "meadow": 1, "dirt": 2, "stone": 3, "water": 4}

var id := ""
var w := 60
var h := 40
var seed := 1
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var noise2 := FastNoiseLite.new()
var walk := PackedByteArray()      # 꼭짓점: 1 = 걸을 수 있는 땅 (밖은 숲)
var vmask := {}                    # 지형 이름 -> PackedByteArray (꼭짓점)
var root: GameZone
var entities: Node2D
var decor: Node2D
var placed: Array = []             # [pos, radius]
var grid := {}                     # 공간 해시
var stats := {}

func _init(zone_id: String, width: int, height: int, s: int) -> void:
	id = zone_id; w = width; h = height; seed = s
	rng.seed = s
	noise.seed = s; noise.frequency = 0.06; noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise2.seed = s * 7 + 3; noise2.frequency = 0.15
	walk.resize((w + 1) * (h + 1))
	for k in LAYERS:
		var a := PackedByteArray(); a.resize((w + 1) * (h + 1)); vmask[k] = a

# ---------- 꼭짓점 지형 ----------
func vi(x: int, y: int) -> int:
	return y * (w + 1) + x

func set_v(layer: String, x: int, y: int, on := true) -> void:
	if x < 0 or y < 0 or x > w or y > h: return
	if layer == "walk": walk[vi(x, y)] = 1 if on else 0
	else: vmask[layer][vi(x, y)] = 1 if on else 0

func get_v(layer: String, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x > w or y > h: return false
	if layer == "walk": return walk[vi(x, y)] == 1
	return vmask[layer][vi(x, y)] == 1

## 걸을 수 있는 땅: 중심 기준 타원 + 노이즈로 일그러진 경계 (사각형 벽이 아닌 자연스러운 모양)
func carve_blob(c: Vector2, r: Vector2, wobble := 0.28) -> void:
	for y in h + 1:
		for x in w + 1:
			var d := Vector2(x - c.x, y - c.y) / r
			var n := noise.get_noise_2d(x * 1.3, y * 1.3) * wobble
			if d.length() < 1.0 + n: set_v("walk", x, y)

func paint_circle(layer: String, c: Vector2, r: float, wobble := 0.0, walkable := true) -> void:
	for y in range(int(c.y - r - 2), int(c.y + r + 3)):
		for x in range(int(c.x - r - 2), int(c.x + r + 3)):
			var n := noise2.get_noise_2d(x * 2.0, y * 2.0) * wobble
			if Vector2(x, y).distance_to(c) <= r * (1.0 + n):
				set_v(layer, x, y)
				if walkable: set_v("walk", x, y)

## 구불구불한 길 (점 목록을 이어 폭만큼)
func paint_path(layer: String, pts: Array, width := 1.6, walkable := true) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var steps := int(a.distance_to(b) * 2) + 1
		for s in steps + 1:
			var p := a.lerp(b, s / float(steps))
			var wob := noise2.get_noise_2d(p.x * 3, p.y * 3) * 0.6
			paint_circle(layer, p + Vector2(wob, -wob), width + wob * 0.5, 0.0, walkable)

func meadow_patches(threshold := 0.25, freq := 0.05) -> void:
	var n := FastNoiseLite.new(); n.seed = seed + 11; n.frequency = freq
	for y in h + 1:
		for x in w + 1:
			if n.get_noise_2d(x, y) > threshold: set_v("meadow", x, y)

# ---------- 칸 판정 ----------
func corners(layer: String, x: int, y: int) -> int:
	return int(get_v(layer, x, y)) | int(get_v(layer, x + 1, y)) << 1 | int(get_v(layer, x + 1, y + 1)) << 2 | int(get_v(layer, x, y + 1)) << 3

func cell_code(x: int, y: int) -> int:
	if bit_count(corners("water", x, y)) >= 3: return 4
	if bit_count(corners("walk", x, y)) < 2: return 0
	if bit_count(corners("stone", x, y)) >= 2: return 3
	if bit_count(corners("dirt", x, y)) >= 2: return 2
	return 1

static func bit_count(m: int) -> int:
	return (m & 1) + (m >> 1 & 1) + (m >> 2 & 1) + (m >> 3 & 1)

func walkable_cell(c: Vector2i) -> bool:
	var v := cell_code(c.x, c.y)
	return v != 0 and v != 4

func dist_to_forest(c: Vector2i, maxd := 6) -> int:
	for d in range(0, maxd + 1):
		for dy in range(-d, d + 1):
			for dx in range(-d, d + 1):
				if absi(dx) != d and absi(dy) != d: continue
				var cc := c + Vector2i(dx, dy)
				if cc.x < 0 or cc.y < 0 or cc.x >= w or cc.y >= h or cell_code(cc.x, cc.y) == 0: return d
	return maxd + 1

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
	var names := ["Ground", "Meadow", "Dirt", "Stone", "Water"]
	var layers := {}
	for nm in names:
		var l := TileMapLayer.new()
		l.name = nm
		l.tile_set = tileset
		l.z_index = -20
		l.z_as_relative = false
		add(l)
		layers[nm] = l
	for y in h:
		for x in w:
			var hv := absi(hash(Vector2i(x, y) * seed)) % 10
			layers.Ground.set_cell(Vector2i(x, y), SRC.grass, Vector2i([0, 0, 0, 1, 1, 1, 2, 2, 2, 3][hv], 0))
			for k in LAYERS:
				var m := corners(k, x, y)
				if m != 0:
					layers[k.capitalize()].set_cell(Vector2i(x, y), SRC[k], Vector2i(m, (x * 7 + y * 13 + seed) % 2))
	var terr := PackedByteArray(); terr.resize(w * h)
	for y in h:
		for x in w: terr[y * w + x] = cell_code(x, y)
	root.size = Vector2i(w, h)
	root.terrain = terr

func build_blockers() -> void:
	var body := StaticBody2D.new()
	body.name = "Blockers"
	body.collision_layer = 4
	body.collision_mask = 0
	add(body)
	for y in h:
		var x := 0
		while x < w:
			if walkable_cell(Vector2i(x, y)):
				x += 1; continue
			var x0 := x
			while x < w and not walkable_cell(Vector2i(x, y)): x += 1
			var cs := CollisionShape2D.new()
			var r := RectangleShape2D.new(); r.size = Vector2((x - x0) * T, T)
			cs.shape = r
			cs.position = Vector2((x0 + x) * T / 2.0, y * T + T / 2.0)
			add(cs, body)
	# 바깥 테두리
	for rr in [Rect2(-T, -T, (w + 2) * T, T), Rect2(-T, h * T, (w + 2) * T, T), Rect2(-T, 0, T, h * T), Rect2(w * T, 0, T, h * T)]:
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new(); r.size = rr.size
		cs.shape = r; cs.position = rr.get_center()
		add(cs, body)

func make_containers() -> void:
	decor = Node2D.new(); decor.name = "Decor"; add(decor)
	entities = Node2D.new(); entities.name = "Entities"; entities.y_sort_enabled = true; add(entities)
	var mk := Node2D.new(); mk.name = "Markers"; add(mk)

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
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			for q in grid.get(k + Vector2i(dx, dy), []):
				if p.distance_to(q[0]) < (r + q[1]) * 0.5: return false
	return true

func reserve(p: Vector2, r: float) -> void:
	var k := _hash_key(p)
	if not grid.has(k): grid[k] = []
	grid[k].append([p, r])

## 오브젝트를 놓는다 (편집 가능한 Prop 노드)
func prop(kind: String, pos: Vector2, solid := true, parent: Node = null, tint_amount := 0.04) -> Prop:
	var p := Prop.new()
	p.kind = kind
	p.position = pos.round()
	p.solid = solid
	p.flip = rng.randf() < 0.5 and not kind.begins_with("house") and not kind.begins_with("windmill") and not kind.begins_with("statue")
	# 개체마다 아주 약한 색 보정: 명도 ±, 노랑/청록 치우침
	var v := 1.0 + rng.randf_range(-tint_amount, tint_amount)
	var hue := rng.randf_range(-1, 1) * tint_amount * 0.8
	p.tint = Color(v + maxf(hue, 0) * 0.6, v + absf(hue) * 0.2, v - maxf(hue, 0) + maxf(-hue, 0) * 0.5)
	p.name = kind.split("_")[0].capitalize() + str(stats.get(kind.split("_")[0], 0))
	stats[kind.split("_")[0]] = stats.get(kind.split("_")[0], 0) + 1
	add(p, parent if parent else entities)
	return p

const TREE_TYPES := ["broadleaf", "round", "conifer"]

func tree_kind(at: Vector2, size: String) -> String:
	var n := noise.get_noise_2d(at.x * 0.02, at.y * 0.02)
	var t: String
	if n > 0.2: t = "conifer"
	elif n < -0.2: t = "round"
	else: t = TREE_TYPES[rng.randi() % 3]
	var col := rng.randi() % 3
	return "tree_%s_%d_%s_%d" % [t, rng.randi() % 4, size, col]

## 숲: 막힌 칸과 가장자리에 나무를 빽빽하게, 안쪽으로 갈수록 듬성하게
func scatter_forest(edge_spill := 3, density := 1.0) -> void:
	var tries := int(w * h * 1.6 * density)
	for i in tries:
		var p := Vector2(rng.randf_range(0, w * T), rng.randf_range(0, h * T))
		var c := Vector2i(p / T)
		var inside := cell_code(c.x, c.y) == 0
		var df := 0 if inside else dist_to_forest(c, edge_spill + 1)
		if not inside and df > edge_spill: continue
		if not inside and cell_code(c.x, c.y) == 4: continue
		# 숲 가장자리는 자연스럽게 듬성해지게
		var keep := 1.0 if inside else 0.35 / df
		var dens := 0.55 + 0.45 * noise.get_noise_2d(p.x * 0.05, p.y * 0.05)
		if rng.randf() > keep * dens: continue
		var size := "l" if rng.randf() < (0.55 if inside else 0.3) else ("m" if rng.randf() < 0.65 else "s")
		var r: float = {"l": 30.0, "m": 24.0, "s": 17.0}[size]
		if not free_at(p, r): continue
		reserve(p, r)
		prop(tree_kind(p, size), p, not inside)
		if inside and rng.randf() < 0.35:
			var bp := p + Vector2(rng.randf_range(-14, 14), rng.randf_range(6, 14))
			if free_at(bp, 10):
				reserve(bp, 10)
				prop("bush_%d_%d" % [rng.randi() % 4, rng.randi() % 3], bp, false)

## 들판 안쪽의 나무 무리 (노이즈가 높은 곳에 모여 서고, 나머지는 빈터)
func scatter_groves(count: int, threshold := 0.35, avoid: Array = []) -> void:
	var n := FastNoiseLite.new(); n.seed = seed + 5; n.frequency = 0.035
	var placed_n := 0
	for i in count * 40:
		if placed_n >= count: break
		var p := Vector2(rng.randf_range(0, w * T), rng.randf_range(0, h * T))
		var c := Vector2i(p / T)
		if cell_code(c.x, c.y) != 1 or dist_to_forest(c, 3) < 3: continue
		if n.get_noise_2d(p.x / T, p.y / T) < threshold: continue
		if avoid.any(func(r): return r.has_point(p / T)): continue
		var size := "m" if rng.randf() < 0.6 else ("l" if rng.randf() < 0.5 else "s")
		var r: float = {"l": 34.0, "m": 26.0, "s": 18.0}[size]
		if not free_at(p, r): continue
		reserve(p, r)
		prop(tree_kind(p, size), p, true)
		placed_n += 1

func scatter_small(kinds: Array, count: int, radius: float, where := [1], cluster_freq := 0.08, threshold := -0.1, parent: Node = null, solid := true, avoid: Array = []) -> void:
	var n := FastNoiseLite.new(); n.seed = seed + hash(kinds[0]) % 1000; n.frequency = cluster_freq
	var done := 0
	for i in count * 30:
		if done >= count: break
		var p := Vector2(rng.randf_range(0, w * T), rng.randf_range(0, h * T))
		var c := Vector2i(p / T)
		if not cell_code(c.x, c.y) in where: continue
		if n.get_noise_2d(p.x / T, p.y / T) < threshold: continue
		if avoid.any(func(r): return r.has_point(p / T)): continue
		if not free_at(p, radius): continue
		reserve(p, radius)
		var k: String = kinds[rng.randi() % kinds.size()]
		prop(k, p, solid, parent)
		done += 1

func flowers(count: int, avoid: Array = []) -> void:
	var cols := ["white", "yellow", "pink", "violet", "blue"]
	var n := FastNoiseLite.new(); n.seed = seed + 99; n.frequency = 0.09
	var n2 := FastNoiseLite.new(); n2.seed = seed + 98; n2.frequency = 0.03
	var done := 0
	for i in count * 20:
		if done >= count: break
		var p := Vector2(rng.randf_range(0, w * T), rng.randf_range(0, h * T))
		var c := Vector2i(p / T)
		if cell_code(c.x, c.y) != 1 or avoid.any(func(r): return r.has_point(p / T)): continue
		if n.get_noise_2d(p.x / T, p.y / T) < 0.05: continue
		# 군락마다 한 가지 색
		var col: String = cols[int((n2.get_noise_2d(p.x / T, p.y / T) + 1.0) * 2.5) % 5]
		var p2 := Prop.new()
		p2.kind = "flower_%s_%d" % [col, rng.randi() % 3]
		p2.position = p.round()
		p2.name = "Flower%d" % done
		add(p2, decor)
		done += 1
	for i in count:
		var p := Vector2(rng.randf_range(0, w * T), rng.randf_range(0, h * T))
		var c := Vector2i(p / T)
		if cell_code(c.x, c.y) != 1 or avoid.any(func(r): return r.has_point(p / T)): continue
		var p3 := Prop.new()
		p3.kind = "tuft_%d" % (rng.randi() % 4)
		p3.position = p.round()
		p3.name = "Tuft%d" % i
		add(p3, decor)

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
			0: pos = Vector2(along * w * T, h * T + rng.randf_range(10, 40))
			1: pos = Vector2(-rng.randf_range(0, 20), along * h * T)
			_: pos = Vector2(w * T + rng.randf_range(0, 20), along * h * T)
		var s := Sprite2D.new()
		s.texture = load("res://assets/sprites/nature/tree_%s_%d_l_%d.png" % [["broadleaf", "round", "conifer"][rng.randi() % 3], rng.randi() % 4, 2])
		s.position = pos.round()
		s.offset = Vector2(-s.texture.get_width() / 2.0, -s.texture.get_height() + 10)
		s.name = "Branch%d" % i
		add(s, fg)

func save(path: String) -> void:
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK: push_error("pack 실패 %d" % err)
	err = ResourceSaver.save(ps, path)
	if err != OK: push_error("저장 실패 %d" % err)
	print("[zones] %s: %d×%d, 오브젝트 %s" % [path, w, h, str(stats)])
