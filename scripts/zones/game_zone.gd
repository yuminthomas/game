class_name GameZone
extends Node2D
## 구역 장면의 뿌리. tools/build_zones 가 만든 .tscn 에 붙어 있다.
## 자식: Ground·Meadow·Rim·Dirt·Stone·Face·Void·Water (TileMapLayer), Decor, Entities (y 정렬: 오브젝트·스포너·포탈·물체), Blockers, Foreground.

@export var zone_id := ""
@export var size := Vector2i(60, 40)              # 칸
@export var terrain := PackedByteArray()          # 칸마다 0 막힘(숲) 1 풀 2 흙 3 돌 4 물 5 절벽 6 높은 땅 7 낭떠러지 8 계단 (ZoneBuilder)
@export var butterflies := 0
## 15단계: 세계 좌표에서 terrain 의 왼쪽 위 칸 (오픈월드 World 는 만든 지역들의 경계 상자, 예전 구역·시험 구역은 0)
var origin := Vector2i.ZERO

const T := 16
const WALKABLE := [1, 2, 3, 6, 8]
var entities: Node2D
var zone_name := ""
var _minimap: ImageTexture

func _ready() -> void:
	entities = get_node_or_null("Entities")
	if entities == null:
		entities = Node2D.new(); entities.name = "Entities"; entities.y_sort_enabled = true
		add_child(entities)
	# 연출층 (데미지 숫자·파티클·공격 이펙트): 6단계까지 TestZone 에만 있어 실제 구역에서는 연출이 그려지지 않았다 (7단계에서 고침)
	if find_children("*", "FxLayer", false, false).is_empty():
		var fx := FxLayer.new()
		fx.name = "FxLayer"
		add_child(fx)
	# 원경 층: 낭떠러지 칸이 있으면 그 너머로 먼 유적 실루엣 (7단계 [8])
	if not terrain.is_empty() and terrain.has(7) and find_children("*", "FarLayer", false, false).is_empty():
		var far := FarLayer.new()
		far.name = "FarLayer"
		far.setup(bounds(), zone_id, far_bands())
		add_child(far)
		move_child(far, 0)
	zone_name = Data.raw.get("zones", {}).get("zones", {}).get(zone_id, {}).get("name", zone_id) if Data.raw.has("zones") else zone_id
	var water := get_node_or_null("Water")
	if water:
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/water.gdshader")
		water.material = m
		water.add_to_group("water_layer")
	for n in ["Ground", "Meadow", "Rim", "Dirt", "Stone", "Face", "Void", "Water"]:
		var l := get_node_or_null(n)
		if l:
			l.z_index = -20; l.z_as_relative = false
			# 12단계: GL Compatibility 는 그림 하나(타일 묶음)에 비추는 2D 광원 수가 제한돼, 광원이 많은 광장에서 묶음 경계가
			# 세로·가로 밝기 띠로 보였다 → 묶음을 작게(기본 16칸 → 8칸) 해 묶음마다 닿는 광원 수를 줄인다
			l.rendering_quadrant_size = int(Data.raw.graphics.tile_quadrant)

## 원경 띠 [{"rect": Rect2(세계 px), "style": 종류}] — 비어 있으면 원경을 구역 전체에 흩뿌린다 (World 가 경계마다 준다)
func far_bands() -> Array:
	return []

## 위치 소리: 물(물 칸이 4개 넘는 12×12 칸 묶음마다 하나, 물 칸 가운데)
func place_sounds() -> void:
	place_sounds_in(self, Rect2i(origin, size), Vector2.ZERO)

## 칸 범위 r(세계 칸) 안의 물 소리를 parent 아래에 놓는다 (offset = parent 의 세계 위치). 청크도 이것을 쓴다
func place_sounds_in(parent: Node, r: Rect2i, offset: Vector2) -> void:
	var B := 12
	for by in range(r.position.y, r.end.y, B):
		for bx in range(r.position.x, r.end.x, B):
			var sum := Vector2.ZERO
			var n := 0
			for y in range(by, mini(by + B, r.end.y)):
				for x in range(bx, mini(bx + B, r.end.x)):
					if cell(Vector2i(x, y)) == 4: sum += Vector2(x, y); n += 1
			if n >= 4: Audio.make_source(parent, "water", (sum / n) * T + Vector2(8, 8) - offset)

## 구역에 들어올 때 ZoneManager 가 부른다: 몬스터 생성, 나비, 위치 소리
func populate() -> void:
	if not terrain.is_empty(): place_sounds()
	for s in find_children("*", "MonsterSpawner", true, false):
		s.spawn_all(self)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(zone_id)
	for i in butterflies:
		for tries in 20:
			var c := Vector2i(rng.randi_range(0, size.x - 1), rng.randi_range(0, size.y - 1))
			if cell(c) in [1, 2, 6]:
				var b := Butterfly.new()
				b.color_index = i
				b.position = Vector2(c) * T + Vector2(8, 8)
				entities.add_child(b)
				break

func bounds() -> Rect2:
	return Rect2(Vector2(origin) * T, Vector2(size) * T)

func cell(c: Vector2i) -> int:
	c -= origin
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y or terrain.is_empty(): return 0
	return terrain[c.y * size.x + c.x]

## 그 자리가 물에 잠기는지 (웡 물 타일의 사분면). 예전 구역은 Water 층, 오픈월드는 World 가 덮어쓴다
func in_water(p: Vector2) -> bool:
	var wl := get_node_or_null("Water") as TileMapLayer
	if wl == null: return false
	var c := Vector2i(floor(p.x / T), floor(p.y / T))
	if wl.get_cell_source_id(c) == -1: return false
	return (wl.get_cell_atlas_coords(c).x & quadrant_bit(p)) != 0

## 발밑 사분면 비트: 왼위 1, 오위 2, 오아래 4, 왼아래 8
static func quadrant_bit(p: Vector2) -> int:
	var lx := fposmod(p.x, 16.0); var ly := fposmod(p.y, 16.0)
	return (1 if lx < 8 else 2) if ly < 8 else (8 if lx < 8 else 4)

## 숲 바닥(meadow) 타일인지 (발소리)
func is_meadow(p: Vector2) -> bool:
	var m := get_node_or_null("Meadow") as TileMapLayer
	return m != null and m.get_cell_source_id(Vector2i(floor(p.x / T), floor(p.y / T))) != -1

func is_walkable(p: Vector2) -> bool:
	return cell(Vector2i(floor(p.x / T), floor(p.y / T))) in WALKABLE

func spawn_enemy(kind: String, pos: Vector2, lv := -1, rank := "") -> Enemy:
	var e := Enemy.create(kind, lv, rank)
	e.global_position = pos
	entities.add_child(e)
	e.spawn_pos = pos
	return e

func minimap_texture() -> Texture2D:
	if _minimap: return _minimap
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	# 새 팔레트 (청록·남색·모브): 숲 풀 흙 돌 물 절벽 높은땅 낭떠러지 계단
	var cols := [Color("0f2a33e6"), Color("2c7a74e6"), Color("8a6a7ae6"), Color("6a7a8ee6"), Color("5ac8e8e6"), Color("1a2648e6"), Color("3e9a8ae6"), Color("0a1024e6"), Color("8a9aaee6")]
	for y in size.y:
		for x in size.x:
			img.set_pixel(x, y, cols[terrain[y * size.x + x]])
	_minimap = ImageTexture.create_from_image(img)
	return _minimap
