extends Node
## 15단계 오픈월드 생성: godot --headless --path . res://tools/build_world.tscn [-- 지역id …]
## data/world.json 의 built 지역마다 data/regions/<id>/region.json·layout.json 을 읽어 지역 하나를 통째로 만든 뒤
## 32×32 칸 청크 장면(scenes/regions/<id>/chunk_<x>_<y>.tscn)과 지역 지도(region_map.res)로 나눠 저장한다.
## 코드에 지역 이름은 없다 — 모든 배치는 layout.json 의 명령(지형: area/rect/path/plateau/stairs …, 오브젝트: prop/structure/node/scatter …).
## 시드가 고정이라 다시 돌려도 같은 결과. 다시 돌리면 그 지역의 청크 장면을 덮어쓴다.

const TILESET := "res://assets/tiles/world_tileset.tres"
var ts: TileSet
var wcfg := {}
var b: ZoneBuilder
var region := {}        # world.json 의 지역 줄
var rdef := {}          # region.json
var barriers := {}      # 막힘 id -> 열림 여부
var index := {"fast_travel": [], "markers": {}, "chests": [], "fragments": [], "murals": [], "landmarks": []}
var chunk_butterflies := {}
var _classes := {}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/tiles")
	ts = make_tileset()
	ResourceSaver.save(ts, TILESET)
	ts = load(TILESET)
	wcfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	for c in ProjectSettings.get_global_class_list(): _classes[c["class"]] = c.path
	var only := OS.get_cmdline_user_args()
	for e in wcfg.regions:
		if not e.get("built", false): continue
		if not only.is_empty() and not e.id in only: continue
		var t0 := Time.get_ticks_msec()
		build_region(e)
		print("[world] %s: %.1f초" % [e.id, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit()

static func canvas_tex(path: String) -> Texture2D:
	var ct := CanvasTexture.new()
	ct.diffuse_texture = load(path)
	var n := path.replace(".png", "_n.png")
	if ResourceLoader.exists(n): ct.normal_texture = load(n)
	return ct

func make_tileset() -> TileSet:
	var t := TileSet.new()
	t.tile_size = Vector2i(16, 16)
	var srcs := [["grass", "res://assets/sprites/tiles/grass.png", Vector2i(4, 1)]]
	# 순서는 ZoneBuilder.SRC 와 같아야 한다
	for k in ["meadow", "dirt", "stone", "water", "rim", "face", "void"]:
		srcs.append([k, "res://assets/sprites/tiles/wang_%s.png" % k, Vector2i(16, 5 if k == "face" else 4)])     # 옆벽: 5번째 행 = 아래 그늘 가림막 (14단계 [6])
	for i in srcs.size():
		var s := TileSetAtlasSource.new()
		s.texture = canvas_tex(srcs[i][1])
		s.texture_region_size = Vector2i(16, 16)
		t.add_source(s, i)
		for y in srcs[i][2].y:
			for x in srcs[i][2].x:
				if i > 0 and x == 0: continue
				s.create_tile(Vector2i(x, y))
	return t

static func V(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

static func R(a) -> Rect2:
	return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))

func _rects(list) -> Array:
	var out := []
	for a in (list if list else []): out.append(R(a))
	return out

## 막힘 조건: "if_closed": id (막혀 있을 때만), "if_open": id (열렸을 때만)
func _active(op: Dictionary) -> bool:
	if not op.has("op"): return false        # {"_": 설명} 줄
	if op.has("if_closed") and barriers.get(op.if_closed, false): return false
	if op.has("if_open") and not barriers.get(op.if_open, false): return false
	return true

# ================================================================ 지역 하나
func build_region(e: Dictionary) -> void:
	region = e
	index = {"fast_travel": [], "markers": {}, "chests": [], "fragments": [], "murals": [], "landmarks": []}
	chunk_butterflies = {}
	var dir := "res://data/regions/%s/" % e.id
	rdef = JSON.parse_string(FileAccess.get_file_as_string(dir + "region.json"))
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "layout.json"))
	barriers.clear()
	for bb in rdef.get("barriers", []): barriers[bb.id] = bool(bb.get("open", false))
	var CH := int(wcfg.chunk)
	var W := int(e.size[0]) * CH
	var H := int(e.size[1]) * CH
	b = ZoneBuilder.new(e.id, W, H, int(layout.get("seed", 1)))
	if layout.has("tree_mix"): b.tree_mix = layout.tree_mix
	b.begin(e.id)
	for op in layout.get("terrain", []):
		if _active(op): terrain_op(op)
	b.build_tiles(ts)
	b.make_containers()
	for op in layout.get("objects", []):
		if _active(op): object_op(op)
	print("[world] 오브젝트 %s" % str(b.stats))
	var out := "res://scenes/regions/%s" % e.id
	DirAccess.make_dir_recursive_absolute(out)
	for f in DirAccess.get_files_at(out):
		if f.begins_with("chunk_"): DirAccess.remove_absolute(out + "/" + f)
	save_map(out)
	split_chunks(out, CH)

# ---------------------------------------------------------------- 지형 명령
func terrain_op(op: Dictionary) -> void:
	var layer: String = op.get("layer", "walk")
	var walkable: bool = op.get("walkable", not layer in ["water", "void"])
	# 낭떠러지(void)는 walk 꼭짓점이 있어야 칸 코드 7 이 된다 (없으면 0 = 숲으로 채워져 경계가 숲으로만 보였다).
	# 코드 7 은 WALKABLE 이 아니라 막힘은 그대로.
	if layer == "void" and op.get("on", true): walkable = true
	match op.op:
		"area": b.area(layer, V(op.c), V(op.r), 2, walkable, op.get("on", true))
		"rect": b.rect(layer, int(op.a[0]), int(op.a[1]), int(op.b[0]), int(op.b[1]), walkable, op.get("on", true))
		"path":
			var pts := []
			for p in op.pts: pts.append(V(p))
			b.path(layer, pts, int(op.get("width", 2)), walkable)
		"plateau": b.plateau(V(op.c), V(op.r), int(op.get("face_h", 2)))
		"stairs": b.stairs(int(op.x), b.rim_bottom(int(op.x) + 1), int(op.get("width", 2)))
		"forest_floor": b.forest_floor(int(op.get("band", 2)))
		"meadow_patches":
			b.scope = R(op["in"]) if op.has("in") else Rect2()
			b.meadow_patches(int(op.count), float(op.get("rmin", 2)), float(op.get("rmax", 5)), _rects(op.get("avoid")))
			b.scope = Rect2()
		"keep_clear": b.keep_clear(V(op.c), float(op.r))
		"ford":
			# 여울·다리 자리: 물 칸을 땅(흙)으로 바꿔 건널 수 있게
			b.rect("dirt", int(op.a[0]), int(op.a[1]), int(op.b[0]), int(op.b[1]))
			for y in range(int(op.a[1]), int(op.b[1]) + 1):
				for x in range(int(op.a[0]), int(op.b[0]) + 1): b.set_v("water", x, y, false)
		_: push_warning("[world] 모르는 지형 명령: %s" % op.op)

# ---------------------------------------------------------------- 오브젝트 명령
func object_op(op: Dictionary) -> void:
	b.scope = R(op["in"]) if op.has("in") else Rect2()
	var avoid := _rects(op.get("avoid"))
	match op.op:
		"prop":
			var p := b.prop(op.kind, V(op.at) * 16, op.get("solid", true), null, 0.02, op.get("on_path", false))
			if p and op.has("reserve"): b.reserve(p.position, float(op.reserve))
			if p and op.get("landmark", false): index.landmarks.append({"kind": op.get("landmark_kind", op.kind), "pos": p.position})
		"structure":
			var p := structure(op.kind, V(op.at), op.get("front_clear", true))
			if op.get("landmark", false): index.landmarks.append({"kind": op.get("landmark_kind", op.kind), "pos": p.position if p else V(op.at) * 16})
		"giant":
			giant(op.kind, V(op.at), op.get("debris", []))
			if op.get("landmark", false): index.landmarks.append({"kind": op.get("landmark_kind", op.kind), "pos": V(op.at) * 16})
		"lights": light_set(op.items)
		"reserve": b.reserve(V(op.at) * 16, float(op.r))
		"node": node_op(op)
		"spawner":
			var sp := MonsterSpawner.new()
			sp.monster_id = op.monster
			sp.position = V(op.at) * 16
			sp.count = int(op.get("count", 3))
			sp.radius = float(op.get("radius", 64))
			var lv: Array = op.get("lv", [1, 1])
			sp.level_min = int(lv[0]); sp.level_max = int(lv[1])
			sp.rank = op.get("rank", "normal")
			sp.spawner_id = "%s:%s" % [region.id, op.id]
			sp.name = "Spawner_" + str(op.id)
			b.add(sp, b.entities)
		"marker":
			index.markers[op.name] = V(op.at) * 16
		"forest": b.scatter_forest(int(op.get("edge", 2)), float(op.get("density", 1.0)))
		"groves": b.scatter_groves(int(op.count), avoid, Vector2i(op.get("per", [2, 4])[0], op.get("per", [2, 4])[1]))
		"bushes": b.scatter_bushes(int(op.count), avoid)
		"ruins": b.scatter_small(op.get("kinds", ["pillar_0", "pillar_1", "pillar_2", "pillar_3", "pillar_fallen_0", "pillar_fallen_1", "rubble_0", "rubble_1", "rubble_2"]), int(op.count), 30, ZoneBuilder.GROUND, null, true, avoid, 3)
		"small": b.scatter_small(op.kinds, int(op.count), float(op.get("radius", 18)), ZoneBuilder.GROUND, null, op.get("solid", true), avoid, int(op.get("cluster", 0)))
		"glow_flora": b.glow_flora(int(op.count), avoid)
		"butterflies":
			var r := R(op["in"]) if op.has("in") else Rect2(0, 0, b.w, b.h)
			for i in int(op.count):
				var c := Vector2i((r.position + Vector2(b.rng.randf() * r.size.x, b.rng.randf() * r.size.y)) / float(wcfg.chunk))
				chunk_butterflies[c] = chunk_butterflies.get(c, 0) + 1
		_: push_warning("[world] 모르는 오브젝트 명령: %s" % op.op)
	b.scope = Rect2()

## 이름으로 만드는 노드 (RestLantern, TreasureChest, PlazaCrystal, SwordPickup, KeyHint …): "set" 의 값을 그대로 넣는다
func node_op(op: Dictionary) -> void:
	var path: String = _classes.get(op.type, "")
	if path == "":
		push_warning("[world] 없는 노드 종류: %s" % op.type); return
	var n: Node2D = load(path).new()
	n.position = (V(op.at) * 16).round()
	for k in op.get("set", {}):
		var v = op.set[k]
		if typeof(n.get(k)) == TYPE_VECTOR2 and v is Array: v = Vector2(v[0], v[1])
		n.set(k, v)
	n.name = op.get("name", op.type + str(b.stats.get(op.type, 0)))
	b.stats[op.type] = b.stats.get(op.type, 0) + 1
	b.add(n, b.decor if op.get("decor", false) else b.entities)
	if op.has("reserve"): b.reserve(n.position, float(op.reserve))
	if op.has("keep_clear"): b.keep_clear(V(op.at), float(op.keep_clear))
	match op.type:
		"RestLantern": index.fast_travel.append({"id": n.get("lantern_id"), "name": op.get("label", "쉼터"), "pos": n.position, "kind": "lantern"})
		"TreasureChest": index.chests.append({"id": n.get("chest_id"), "pos": n.position})
	if op.has("index"): index[op.index].append({"id": op.get("id", n.name), "pos": n.position, "kind": op.get("landmark_kind", op.type)})

## 큰 구조물: 길 위 배치 금지 규칙 대신 경고만 하고 직접 놓는다. 둘레를 예약해 나무가 덮지 않게.
func structure(kind: String, cell: Vector2, front_clear := true) -> Prop:
	var px := cell * 16
	var r := Prop.rule_for(kind)
	var tpath := "res://assets/sprites/%s/%s.png" % [r.get("dir", "props"), kind]
	var tex: Texture2D = load(tpath) if ResourceLoader.exists(tpath) else null
	var tw := tex.get_width() if tex else 32
	var th := tex.get_height() if tex else 32
	for xx in range(int(px.x - tw * 0.4), int(px.x + tw * 0.4) + 1, 4):
		if b.near_path(Vector2(xx, px.y - 4), 0): push_warning("[%s] %s 이(가) 길 위에 있다 (%s)" % [b.id, kind, str(cell)]); break
	var p := b.prop(kind, px, true, null, 0.02, true)
	for k in 5:
		b.reserve(px + Vector2(lerpf(-tw * 0.45, tw * 0.45, k / 4.0), -th * 0.35), maxf(18.0, th * 0.5))
	if front_clear: b.keep_clear(cell + Vector2(0, 1.2), 1.4)
	return p

## 거대 유적 + 바로 옆 작은 잔해 (크기 대비가 드러나게)
func giant(kind: String, cell: Vector2, debris: Array = []) -> void:
	var tex: Texture2D = load("res://assets/sprites/props/%s.png" % kind)
	var tw := tex.get_width()
	var th := tex.get_height()
	var px := cell * 16
	for k in 7:
		b.reserve(px + Vector2(lerpf(-tw * 0.5, tw * 0.5, k / 6.0), -minf(th, 96) * 0.3), maxf(30.0, minf(tw, th) * 0.45))
	b.prop(kind, px, true, null, 0.0, true)
	for dd in debris:
		var q: Vector2 = (cell + V(dd[1])) * 16
		if b.free_at(q, 12) and b.prop(dd[0], q, true, null, 0.02) != null: b.reserve(q, 12)

func light_set(items: Array) -> void:
	for it in items:
		var pp: Vector2 = V(it[1]) * 16
		if b.free_at(pp, 14) and b.prop(it[0], pp, true, null, 0.02, it.size() > 2 and it[2]) != null: b.reserve(pp, 14)

# ================================================================ 저장
## 지역 지도: 지형 코드·장소 번호·물 모서리·숲 바닥 + 지도 표시용 목록
func save_map(out: String) -> void:
	var m := RegionMap.new()
	m.size = Vector2i(b.w, b.h)
	m.terrain = b.root.terrain
	var places := PackedByteArray(); places.resize(b.w * b.h)
	var pl: Array = rdef.get("places", [])
	for i in pl.size():
		var r: Array = pl[i].rect
		for y in range(maxi(0, int(r[1])), mini(b.h, int(r[1] + r[3]))):
			for x in range(maxi(0, int(r[0])), mini(b.w, int(r[0] + r[2]))):
				places[y * b.w + x] = i + 1
	# 장소가 없는 칸은 가장 가까운 장소로 (다중 시작 BFS)
	var q: Array[Vector2i] = []
	for y in b.h:
		for x in b.w:
			if places[y * b.w + x] != 0: q.append(Vector2i(x, y))
	var head := 0
	while head < q.size():
		var c := q[head]; head += 1
		var v := places[c.y * b.w + c.x]
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + o
			if n.x < 0 or n.y < 0 or n.x >= b.w or n.y >= b.h or places[n.y * b.w + n.x] != 0: continue
			places[n.y * b.w + n.x] = v; q.append(n)
	m.places = places
	var wb := PackedByteArray(); wb.resize(b.w * b.h)
	var mb := PackedByteArray(); mb.resize(b.w * b.h)
	for y in b.h:
		for x in b.w:
			wb[y * b.w + x] = b.corners("water", x, y)
			mb[y * b.w + x] = 1 if b.corners("meadow", x, y) != 0 else 0
	m.water_bits = wb
	m.meadow = mb
	m.index = index
	var err := ResourceSaver.save(m, out + "/region_map.res")
	if err != OK: push_error("지역 지도 저장 실패 %d" % err)

func _unown(n: Node) -> void:
	n.owner = null
	for c in n.get_children(): _unown(c)

func own_to(n: Node, owner_node: Node) -> void:
	if n != owner_node: n.owner = owner_node
	for c in n.get_children(): own_to(c, owner_node)

## 청크로 나누기: 타일 층·충돌은 칸 범위로 잘라 복사, 오브젝트는 발밑 위치가 속한 청크로 옮긴다
func split_chunks(out: String, CH: int) -> void:
	var nx := b.w / CH
	var ny := b.h / CH
	var chunks := {}
	var blk := b.blocker_quads()
	var built := {}
	for e in wcfg.regions:
		if e.get("built", false): built[e.id] = Rect2i(int(e.origin[0]), int(e.origin[1]), int(e.size[0]), int(e.size[1]))
	var origin := Vector2i(int(region.origin[0]), int(region.origin[1]))
	for cy in ny:
		for cx in nx:
			var ch := Chunk.new()
			ch.name = "Chunk_%d_%d" % [cx, cy]
			ch.region_id = region.id
			ch.coord = Vector2i(cx, cy)
			ch.butterflies = chunk_butterflies.get(Vector2i(cx, cy), 0)
			ch.y_sort_enabled = true
			var cr := Rect2i(cx * CH, cy * CH, CH, CH)
			for nm in Chunk.LAYERS:
				var src := b.root.get_node(nm) as TileMapLayer
				var l := TileMapLayer.new()
				l.name = nm
				l.tile_set = ts
				l.z_index = -20
				l.z_as_relative = false
				l.self_modulate = src.self_modulate
				for y in range(cr.position.y, cr.end.y):
					for x in range(cr.position.x, cr.end.x):
						var sid := src.get_cell_source_id(Vector2i(x, y))
						if sid != -1: l.set_cell(Vector2i(x, y), sid, src.get_cell_atlas_coords(Vector2i(x, y)))
				ch.add_child(l)
			var body := StaticBody2D.new()
			body.name = "Blockers"
			body.collision_layer = 4
			body.collision_mask = 0
			ch.add_child(body)
			b.emit_blockers(blk, body, cr)
			# 이웃 지역이 없는(만들지 않은) 쪽 지역 가장자리: 벽 (지형도 낭떠러지·숲으로 막혀 있지만 혹시 모를 빈틈)
			var gc := origin + Vector2i(cx, cy)
			for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var inside := Rect2i(origin, Vector2i(nx, ny)).has_point(gc + d)
				if inside: continue
				var any_built := false
				for k in built:
					if built[k].has_point(gc + d): any_built = true
				if any_built: continue
				var rr := Rect2(Vector2(cr.position) * 16, Vector2(cr.size) * 16)
				var wall: Rect2
				match d:
					Vector2i(-1, 0): wall = Rect2(rr.position.x - 16, rr.position.y, 16, rr.size.y)
					Vector2i(1, 0): wall = Rect2(rr.end.x, rr.position.y, 16, rr.size.y)
					Vector2i(0, -1): wall = Rect2(rr.position.x, rr.position.y - 16, rr.size.x, 16)
					_: wall = Rect2(rr.position.x, rr.end.y, rr.size.x, 16)
				var cs := CollisionShape2D.new()
				var rs := RectangleShape2D.new(); rs.size = wall.size
				cs.shape = rs; cs.position = wall.get_center()
				body.add_child(cs)
			var decor := Node2D.new(); decor.name = "Decor"; ch.add_child(decor)
			var ents := Node2D.new(); ents.name = "Entities"; ents.y_sort_enabled = true; ch.add_child(ents)
			chunks[Vector2i(cx, cy)] = ch
	for holder_name in ["Decor", "Entities"]:
		var holder: Node = b.root.get_node(holder_name)
		for n in holder.get_children():
			var c := Vector2i(clampi(int(floor(n.position.x / 16.0 / CH)), 0, nx - 1), clampi(int(floor(n.position.y / 16.0 / CH)), 0, ny - 1))
			_unown(n)
			holder.remove_child(n)
			chunks[c].get_node(holder_name).add_child(n)
	var counts := []
	for c in chunks:
		var ch: Chunk = chunks[c]
		own_to(ch, ch)
		counts.append(ch.get_node("Entities").get_child_count() + ch.get_node("Decor").get_child_count())
		var ps := PackedScene.new()
		var err := ps.pack(ch)
		if err != OK: push_error("pack 실패 %s %d" % [str(c), err])
		err = ResourceSaver.save(ps, "%s/chunk_%d_%d.scn" % [out, c.x, c.y])
		if err != OK: push_error("청크 저장 실패 %s %d" % [str(c), err])
		ch.free()
	counts.sort()
	print("[world] 청크 %d개, 청크당 오브젝트 최소 %d 가운데 %d 최대 %d" % [counts.size(), counts[0], counts[counts.size() / 2], counts[-1]])
