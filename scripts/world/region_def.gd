class_name RegionDef
extends RefCounted
## 지역 하나의 정의 (data/world.json regions 의 한 줄 + data/regions/<id>/region.json).
## 코드에는 지역 이름이 없다: 새 지역은 데이터 폴더를 복사해 채우면 된다 (docs/WORLD.md 10장).

var id := ""
var name := ""
var num := 0
var origin := Vector2i.ZERO        # 청크
var size := Vector2i(8, 8)         # 청크
var built := false
var color := Color.GRAY
var def := {}                       # region.json 전체
var places: Array = []              # region.json places (번호 = 순서 + 1)
var map: RegionMap

static func from_entry(e: Dictionary) -> RegionDef:
	var r := RegionDef.new()
	r.id = e.id
	r.name = e.name
	r.num = int(e.get("num", 0))
	r.origin = Vector2i(int(e.origin[0]), int(e.origin[1]))
	r.size = Vector2i(int(e.size[0]), int(e.size[1]))
	r.built = bool(e.get("built", false))
	r.color = Color(e.get("color", "808080"))
	if r.built:
		var path := "res://data/regions/%s/region.json" % r.id
		var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		if d is Dictionary:
			r.def = d
			r.places = d.get("places", [])
		var mp := "res://scenes/regions/%s/region_map.res" % r.id
		if ResourceLoader.exists(mp): r.map = load(mp)
	return r

## 지역 왼쪽 위 (칸, 세계 좌표)
func origin_cell(chunk_cells: int) -> Vector2i:
	return origin * chunk_cells

func rect_cells(chunk_cells: int) -> Rect2i:
	return Rect2i(origin * chunk_cells, size * chunk_cells)

func has_chunk(gc: Vector2i) -> bool:
	return Rect2i(origin, size).has_point(gc)

func chunk_scene(local: Vector2i) -> String:
	return "res://scenes/regions/%s/chunk_%d_%d.scn" % [id, local.x, local.y]

## 장소 값 (없으면 지역 기본값 region.json defaults)
func place_value(place: Dictionary, key: String, fallback = null):
	if place.has(key): return place[key]
	return def.get("defaults", {}).get(key, fallback)
