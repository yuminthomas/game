class_name Chunk
extends Node2D
## 청크 하나 (32×32 칸, tools/build_world 가 만든 장면 scenes/regions/<지역>/chunk_<x>_<y>.tscn).
## 자식: 타일 층 9개(지역 안 칸 좌표), Blockers(반 칸 충돌), Decor(바닥 장식), Entities(y 정렬 — World.Entities 와 함께 정렬된다).
## 뿌리 위치 = 지역 원점(px). World 가 불러오고 해제한다.

@export var region_id := ""
@export var coord := Vector2i.ZERO      # 지역 안 청크 번호
@export var butterflies := 0

var gc := Vector2i.ZERO                  # 세계 청크 좌표 (World 가 넣음)
var region: RegionDef

const LAYERS := ["Ground", "Meadow", "Rim", "Dirt", "Stone", "Face", "FaceShade", "Void", "Water"]
static var _water_mat: ShaderMaterial

func _ready() -> void:
	y_sort_enabled = true
	var ents := get_node_or_null("Entities")
	if ents: ents.y_sort_enabled = true
	var q := int(Data.raw.graphics.tile_quadrant)
	for n in LAYERS:
		var l := get_node_or_null(n) as TileMapLayer
		if l == null: continue
		l.z_index = -20; l.z_as_relative = false
		l.rendering_quadrant_size = q
	var water := get_node_or_null("Water")
	if water:
		if _water_mat == null:
			_water_mat = ShaderMaterial.new()
			_water_mat.shader = load("res://assets/shaders/water.gdshader")
		water.material = _water_mat
		water.add_to_group("water_layer")
	var w = Game.world
	if w is World:
		var C: int = w.CH
		var cell0: Vector2i = (region.origin_cell(C) if region else Vector2i.ZERO) + coord * C
		w.place_sounds_in(self, Rect2i(cell0, Vector2i(C, C)), position)
		_butterflies(w, cell0)

func _butterflies(w: World, cell0: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(region_id) + coord.x * 7919 + coord.y
	var ents := get_node_or_null("Entities")
	for i in butterflies:
		for tries in 20:
			var c := cell0 + Vector2i(rng.randi_range(0, w.CH - 1), rng.randi_range(0, w.CH - 1))
			if w.cell(c) in [1, 2, 6]:
				var b := Butterfly.new()
				b.color_index = i
				b.position = Vector2(c) * 16 + Vector2(8, 8) - position
				ents.add_child(b)
				break
