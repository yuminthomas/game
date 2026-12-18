class_name World
extends GameZone
## 15단계 오픈월드: 대륙 하나 (docs/WORLD.md). 만든 지역(built)들의 지역 지도를 이어 붙여 칸 질의(cell·is_walkable)를 하고,
## 플레이어 둘레 청크 장면만 불러와 Entities(y 정렬 하나) 아래에 붙인다. 멀어지면 상태(몬스터·떨어진 물건)를 기억하고 지운다.
## GameZone 을 이어받아 예전 구역을 쓰던 코드(스킬·투사체·날씨·발소리·광원)가 그대로 동작한다.

signal place_changed(place: Dictionary)
signal region_changed(region: RegionDef)

var cfg := {}
var CH := 32                         # 청크 한 변 (칸)
var regions: Array = []              # RegionDef (built 아닌 것도: 월드맵)
var region_by_id := {}
var place_map := PackedByteArray()   # 칸마다 장소 번호 (place_list 순서 + 1)
var place_list: Array = []           # {region: RegionDef, def: Dictionary, idx}
var water_bits := PackedByteArray()
var meadow_bits := PackedByteArray()
var loaded := {}                     # 세계 청크 좌표 -> Chunk
var _pending := {}                   # 세계 청크 좌표 -> 장면 경로
var _scene_cache := {}               # 경로 -> PackedScene (최근 것 몇 개)
var _cache_order: Array = []
var _attach: Array = []              # [Chunk, 부모, 노드] — 한 프레임에 몇 개씩 붙인다
var spawn_state := {}                # spawner_id -> {slot: {dead_at, hp}}
var chunk_loot := {}                 # "x,y" -> [{pos, item/stack/book}]
var explored := PackedByteArray()    # 탐험 칸(explore_cell 칸 묶음)마다 0/1
var explore_size := Vector2i.ZERO
var explored_version := 0
var play_time := 0.0                 # 재생성 시각 기준 (저장됨)
var current_place := {}
var current_region: RegionDef
var _place_cand := -1
var _place_t := 0.0
var _respawn_t := 0.0
var debug_overlay: Node2D
var stats := {"loads": 0, "unloads": 0, "max_attach_ms": 0.0, "max_sync_ms": 0.0, "max_step_ms": 0.0}   # 걷다 붙인 청크 / 순간이동 때 한꺼번에 / 오브젝트 나눠 붙이기 한 프레임

func _ready() -> void:
	cfg = Data.raw.world
	CH = int(cfg.chunk)
	zone_id = "world"
	for e in cfg.regions:
		var r := RegionDef.from_entry(e)
		regions.append(r)
		region_by_id[r.id] = r
	_compose()
	super._ready()
	entities.y_sort_enabled = true
	zone_name = ""
	if Settings.get_value("debug", "debug_chunks", false) or Settings.get_value("debug", "debug_regions", false): WorldDebug.ensure(self)

## 만든 지역들의 지도를 세계 배열 하나로 (경계 상자 = 카메라가 멈추는 대륙 가장자리)
func _compose() -> void:
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-(1 << 20), -(1 << 20))
	for r in regions:
		if not r.built or r.map == null: continue
		var rc: Rect2i = r.rect_cells(CH)
		lo = Vector2i(mini(lo.x, rc.position.x), mini(lo.y, rc.position.y))
		hi = Vector2i(maxi(hi.x, rc.end.x), maxi(hi.y, rc.end.y))
	if hi.x < lo.x:
		push_error("[World] 만든 지역이 없다 (tools/build_world 를 돌릴 것)")
		lo = Vector2i.ZERO; hi = Vector2i(CH, CH)
	origin = lo
	size = hi - lo
	terrain = PackedByteArray(); terrain.resize(size.x * size.y)
	place_map = PackedByteArray(); place_map.resize(size.x * size.y)
	water_bits = PackedByteArray(); water_bits.resize(size.x * size.y)
	meadow_bits = PackedByteArray(); meadow_bits.resize(size.x * size.y)
	for r in regions:
		if not r.built or r.map == null: continue
		var base := place_list.size()
		for i in r.places.size():
			place_list.append({"region": r, "def": r.places[i], "idx": base + i + 1})
		var m: RegionMap = r.map
		var o: Vector2i = r.origin_cell(CH) - origin
		for y in m.size.y:
			var src := y * m.size.x
			var dst := (o.y + y) * size.x + o.x
			for x in m.size.x:
				terrain[dst + x] = m.terrain[src + x]
				var pv: int = m.places[src + x]
				place_map[dst + x] = base + pv if pv > 0 else 0
				if not m.water_bits.is_empty(): water_bits[dst + x] = m.water_bits[src + x]
				if not m.meadow.is_empty(): meadow_bits[dst + x] = m.meadow[src + x]
	var ec := int(cfg.explore_cell)
	explore_size = Vector2i(ceili(size.x / float(ec)), ceili(size.y / float(ec)))
	explored = PackedByteArray(); explored.resize(explore_size.x * explore_size.y)

## 원경 띠: 지역마다 region.json barriers[].far(막힘 너머, silhouette = 모양)·edges[].far(대륙 가장자리) — 지역 안 칸 [x, y, 폭, 높이]
func far_bands() -> Array:
	var out := []
	for r in regions:
		if not r.built: continue
		var o := Vector2(r.origin_cell(CH)) * T
		var items: Array = []
		for bb in r.def.get("barriers", []):
			if bb.has("far") and not bool(bb.get("open", false)): items.append([bb.far, bb.get("silhouette", "ruins")])
		for e in r.def.get("edges", []):
			items.append([e.far, e.get("silhouette", "sea")])
		for it in items:
			var f: Array = it[0]
			out.append({"rect": Rect2(o + Vector2(f[0], f[1]) * T, Vector2(f[2], f[3]) * T), "style": it[1]})
	return out

# ---------------------------------------------------------------- 칸 질의
func _idx(c: Vector2i) -> int:
	c -= origin
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y: return -1
	return c.y * size.x + c.x

func in_water(p: Vector2) -> bool:
	var i := _idx(Vector2i(floor(p.x / T), floor(p.y / T)))
	return i >= 0 and (water_bits[i] & GameZone.quadrant_bit(p)) != 0

func is_meadow(p: Vector2) -> bool:
	var i := _idx(Vector2i(floor(p.x / T), floor(p.y / T)))
	return i >= 0 and meadow_bits[i] != 0

func region_at(p: Vector2) -> RegionDef:
	var gc := Vector2i(floor(p.x / (T * CH)), floor(p.y / (T * CH)))
	for r in regions:
		if r.has_chunk(gc): return r
	return null

## 그 자리의 장소 {region, def, idx} (없으면 빈 사전)
func place_at(p: Vector2) -> Dictionary:
	var i := _idx(Vector2i(floor(p.x / T), floor(p.y / T)))
	if i < 0 or place_map[i] == 0: return {}
	return place_list[place_map[i] - 1]

func find_place(id: String) -> Dictionary:
	for pl in place_list:
		if pl.def.id == id: return pl
	return {}

## 장소의 대표 자리 (세계 px): spawn 칸 또는 rect 가운데, 막힌 칸이면 가까운 걸을 수 있는 칸. at = 지역 안 칸을 직접
func place_point(id: String, at := Vector2.INF) -> Vector2:
	var pl := find_place(id)
	if pl.is_empty(): return Vector2.ZERO
	var c: Array = pl.def.get("spawn", [pl.def.rect[0] + pl.def.rect[2] * 0.5, pl.def.rect[1] + pl.def.rect[3] * 0.5])
	var p := region_px(pl.region, at if at != Vector2.INF else Vector2(c[0], c[1]))
	if is_walkable(p): return p
	for r in range(1, 40):
		for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2(r, r), Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r)]:
			if is_walkable(p + d * 16): return p + d * 16
	return p

## 장소 값 (장소 → 지역 기본값 → fallback)
func pv(place: Dictionary, key: String, fallback = null):
	if place.is_empty():
		return current_region.def.get("defaults", {}).get(key, fallback) if current_region else fallback
	return place.region.place_value(place.def, key, fallback)

## 지역 안 칸 → 세계 px
func region_px(r: RegionDef, cell_v: Vector2) -> Vector2:
	return (Vector2(r.origin_cell(CH)) + cell_v) * T

## 지도 표시용 목록 (region_map index 의 kind 목록, 세계 px): landmarks, chests, fragments, murals …
var _index_cache := {}
func index_list(kind: String) -> Array:
	if _index_cache.has(kind): return _index_cache[kind]
	var out := []
	for r in regions:
		if not r.built or r.map == null: continue
		for e in r.map.index.get(kind, []):
			var d: Dictionary = e.duplicate()
			d.pos = Vector2(r.origin_cell(CH)) * T + Vector2(e.pos)
			d.region = r.id
			out.append(d)
	_index_cache[kind] = out
	return out

func landmarks() -> Array:
	return index_list("landmarks")

func chunk_of(p: Vector2) -> Vector2i:
	return Vector2i(floor(p.x / (T * CH)), floor(p.y / (T * CH)))

func chunk_rect_px(gc: Vector2i) -> Rect2:
	return Rect2(Vector2(gc) * T * CH, Vector2(T * CH, T * CH))

# ---------------------------------------------------------------- 청크 스트리밍
func radius() -> int:
	return int(Gfx.num("stream_radius", 1.0))

func _region_for_chunk(gc: Vector2i) -> RegionDef:
	for r in regions:
		if r.built and r.has_chunk(gc): return r
	return null

## 지금 자리 둘레를 바로 불러온다 (처음 시작·순간이동)
func load_around(p: Vector2) -> void:
	var c := chunk_of(p)
	var R := radius()
	for dy in range(-R, R + 1):
		for dx in range(-R, R + 1):
			var gc := c + Vector2i(dx, dy)
			if loaded.has(gc): continue
			var r := _region_for_chunk(gc)
			if r == null: continue
			var path := r.chunk_scene(gc - r.origin)
			if not ResourceLoader.exists(path): continue
			_pending.erase(gc)
			_add_chunk(gc, r, _get_scene(path), true)
	_unload_far(c)

func _get_scene(path: String) -> PackedScene:
	if _scene_cache.has(path): return _scene_cache[path]
	var ps: PackedScene
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ps = ResourceLoader.load_threaded_get(path)
	else:
		ps = load(path)
	_remember(path, ps)
	return ps

func _remember(path: String, ps: PackedScene) -> void:
	_scene_cache[path] = ps
	_cache_order.erase(path); _cache_order.append(path)
	var keep := (radius() * 2 + 3) * (radius() * 2 + 3)
	while _cache_order.size() > keep:
		_scene_cache.erase(_cache_order.pop_front())

func _stream(p: Vector2) -> void:
	var c := chunk_of(p)
	var R := radius()
	for dy in range(-R, R + 1):
		for dx in range(-R, R + 1):
			var gc := c + Vector2i(dx, dy)
			if loaded.has(gc) or _pending.has(gc): continue
			var r := _region_for_chunk(gc)
			if r == null: continue
			var path := r.chunk_scene(gc - r.origin)
			if _scene_cache.has(path) or not ResourceLoader.exists(path):
				_pending[gc] = path
				continue
			ResourceLoader.load_threaded_request(path)
			_pending[gc] = path
	# 다 읽힌 청크는 한 프레임에 하나만 붙인다
	for gc in _pending.keys():
		var path: String = _pending[gc]
		if maxi(absi(gc.x - c.x), absi(gc.y - c.y)) > R + 1:
			_pending.erase(gc); continue
		var ready: bool = _scene_cache.has(path) or ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED
		if not ready: continue
		_pending.erase(gc)
		if ResourceLoader.exists(path): _add_chunk(gc, _region_for_chunk(gc), _get_scene(path), false)
		break
	_unload_far(c)

func _unload_far(c: Vector2i) -> void:
	var R := radius()
	for gc in loaded.keys():
		if maxi(absi(gc.x - c.x), absi(gc.y - c.y)) > R + 1: unload_chunk(gc)

func _add_chunk(gc: Vector2i, r: RegionDef, ps: PackedScene, immediate: bool) -> void:
	var t0 := Time.get_ticks_usec()
	var ch: Chunk = ps.instantiate()
	ch.gc = gc
	ch.region = r
	ch.position = Vector2(r.origin_cell(CH)) * T
	# 오브젝트는 나눠서 붙인다 (한 프레임에 다 붙이면 그림자·광원·충돌을 한꺼번에 만들어 프레임이 튄다)
	var queued: Array = []
	if not immediate:
		for holder in [ch.get_node_or_null("Entities"), ch.get_node_or_null("Decor")]:
			if holder == null: continue
			for n in holder.get_children():
				n.owner = null
				holder.remove_child(n)
				queued.append([ch, holder, n])
	entities.add_child(ch)
	loaded[gc] = ch
	_attach.append_array(queued)
	_restore_loot(gc)
	stats.loads += 1
	var key := "max_sync_ms" if immediate else "max_attach_ms"
	stats[key] = maxf(stats[key], (Time.get_ticks_usec() - t0) / 1000.0)

func _attach_some() -> void:
	if _attach.is_empty(): return
	var t0 := Time.get_ticks_usec()
	var budget := float(cfg.get("attach_ms", 2.0)) * 1000.0
	var n := 0
	while not _attach.is_empty():
		var it: Array = _attach.pop_front()
		if is_instance_valid(it[0]) and is_instance_valid(it[1]) and not it[0].is_queued_for_deletion():
			it[1].add_child(it[2])
		elif is_instance_valid(it[2]):
			it[2].free()
		n += 1
		if Time.get_ticks_usec() - t0 > budget and n >= 4: break
	stats.max_step_ms = maxf(stats.max_step_ms, (Time.get_ticks_usec() - t0) / 1000.0)

func unload_chunk(gc: Vector2i) -> void:
	var ch: Chunk = loaded.get(gc)
	loaded.erase(gc)
	if ch == null or not is_instance_valid(ch): return
	for s in ch.find_children("*", "MonsterSpawner", true, false):
		s.store_and_clear()
	_store_loot(gc)
	# 아직 붙이지 못한 오브젝트도 지운다
	for it in _attach:
		if it[0] == ch and is_instance_valid(it[2]): it[2].free()
	_attach = _attach.filter(func(it): return it[0] != ch)
	ch.queue_free()
	stats.unloads += 1

## 떨어진 물건: 청크가 해제될 때 목록으로 기억했다가 다시 불러오면 놓는다
func _store_loot(gc: Vector2i) -> void:
	var r := chunk_rect_px(gc)
	var keep: Array = []
	for d in get_tree().get_nodes_in_group("loot"):
		if d is LootDrop and r.has_point(d.global_position):
			keep.append({"pos": d.global_position, "item": d.item, "stack": d.stack_id, "count": d.count, "book": d.book_key})
			d.queue_free()
	var k := "%d,%d" % [gc.x, gc.y]
	if keep.is_empty(): chunk_loot.erase(k)
	else: chunk_loot[k] = keep

func _restore_loot(gc: Vector2i) -> void:
	var k := "%d,%d" % [gc.x, gc.y]
	for e in chunk_loot.get(k, []):
		LootDrop.restore(e)
	chunk_loot.erase(k)

# ---------------------------------------------------------------- 몬스터 상태
func spawner_slot(sid: String, slot: int) -> Dictionary:
	return spawn_state.get(sid, {}).get(str(slot), {})

func set_spawner_slot(sid: String, slot: int, v: Dictionary) -> void:
	if not spawn_state.has(sid): spawn_state[sid] = {}
	if v.is_empty(): spawn_state[sid].erase(str(slot))
	else: spawn_state[sid][str(slot)] = v

func respawn_time(rank: String) -> float:
	return float(cfg.respawn.normal if rank == "normal" else cfg.respawn.elite)

# ---------------------------------------------------------------- 매 프레임
func _process(delta: float) -> void:
	play_time += delta
	var pl := Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var p: Vector2 = pl.global_position
	_stream(p)
	_attach_some()
	_explore(p)
	_track_place(p, delta)
	_respawn_t -= delta
	if _respawn_t <= 0.0:
		_respawn_t = float(cfg.get("respawn_check", 2.0))
		for ch in loaded.values():
			if not is_instance_valid(ch): continue
			for s in ch.find_children("*", "MonsterSpawner", true, false):
				s.respawn_due(self)

func _explore(p: Vector2) -> void:
	var ec := float(cfg.explore_cell) * T
	var c := Vector2i(floor((p.x - origin.x * T) / ec), floor((p.y - origin.y * T) / ec))
	var r := int(cfg.get("explore_radius", 2))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := c + Vector2i(dx, dy)
			if q.x < 0 or q.y < 0 or q.x >= explore_size.x or q.y >= explore_size.y: continue
			var i := q.y * explore_size.x + q.x
			if explored[i] == 0:
				explored[i] = 1
				explored_version += 1

func is_explored(p: Vector2) -> bool:
	var ec := float(cfg.explore_cell) * T
	var q := Vector2i(floor((p.x - origin.x * T) / ec), floor((p.y - origin.y * T) / ec))
	if q.x < 0 or q.y < 0 or q.x >= explore_size.x or q.y >= explore_size.y: return false
	return explored[q.y * explore_size.x + q.x] != 0

## 장소가 바뀌면 (경계에서 왔다 갔다 해도 place_hold 초 동안 머물러야) 알린다
func _track_place(p: Vector2, delta: float) -> void:
	var pl := place_at(p)
	var idx: int = pl.get("idx", 0)
	var r := region_at(p)
	if r != current_region and r != null:
		current_region = r
		region_changed.emit(r)
	if idx == current_place.get("idx", 0):
		_place_cand = -1
		return
	if idx != _place_cand:
		_place_cand = idx; _place_t = 0.0
	_place_t += delta
	if _place_t >= float(cfg.place_hold) or current_place.is_empty():
		current_place = pl
		_place_cand = -1
		if not pl.is_empty():
			Game.data.flags["place_" + pl.def.id] = true
			zone_name = pl.def.name
		place_changed.emit(pl)

## 몬스터는 플레이어 근처 청크에서만: 해제된 청크의 스포너는 위 store_and_clear 가 정리한다
func spawn_enemy(kind: String, pos: Vector2, lv := -1, rank := "") -> Enemy:
	return super.spawn_enemy(kind, pos, lv, rank)

func minimap_texture() -> Texture2D:
	if _minimap: return _minimap
	var cols: Array = Data.raw.world.get("minimap_colors", [])
	var pal := PackedByteArray()
	for i in 9:
		var c := Color(cols[i]) if i < cols.size() else Color.MAGENTA
		pal.append_array([c.r8, c.g8, c.b8, c.a8])
	var data := PackedByteArray(); data.resize(size.x * size.y * 4)
	for i in terrain.size():
		var k: int = terrain[i] * 4
		data[i * 4] = pal[k]; data[i * 4 + 1] = pal[k + 1]; data[i * 4 + 2] = pal[k + 2]; data[i * 4 + 3] = pal[k + 3]
	_minimap = ImageTexture.create_from_image(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data))
	return _minimap

## 저장: 탐험·몬스터·떨어진 물건·시간
func save_state() -> Dictionary:
	for gc in loaded.keys():
		var ch = loaded[gc]
		if is_instance_valid(ch):
			for s in ch.find_children("*", "MonsterSpawner", true, false): s.store_state()
	return {"explored": Marshalls.raw_to_base64(explored), "explored_origin": origin, "explored_size": explore_size,
		"spawn": spawn_state, "loot": chunk_loot, "play_time": play_time}

func load_state(d: Dictionary) -> void:
	if d.is_empty(): return
	if d.get("explored_origin", origin) == origin and d.get("explored_size", explore_size) == explore_size:
		var ex := Marshalls.base64_to_raw(d.get("explored", ""))
		if ex.size() == explored.size(): explored = ex
	spawn_state = d.get("spawn", {})
	chunk_loot = d.get("loot", {})
	play_time = float(d.get("play_time", 0.0))
	explored_version += 1
