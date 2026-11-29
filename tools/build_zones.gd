extends Node
## 구역 장면 생성: godot --headless --path . res://tools/build_zones.tscn
## 시드가 고정이라 다시 돌려도 같은 결과. 만든 .tscn 은 에디터에서 열어 오브젝트를 손으로 옮길 수 있다.
## 주의: 다시 돌리면 손으로 고친 내용은 덮어써진다. 손으로 고친 구역은 이 스크립트에서 그 구역을 빼고 돌릴 것.

const TILESET := "res://assets/tiles/world_tileset.tres"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/tiles")
	DirAccess.make_dir_recursive_absolute("res://scenes/zones")
	var ts := make_tileset()
	ResourceSaver.save(ts, TILESET)
	ts = load(TILESET)
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "awakening" in only: awakening(ts)
	if only.is_empty() or "wind_meadow" in only: wind_meadow(ts)
	if only.is_empty() or "laila" in only: laila(ts)
	get_tree().quit()

static func canvas_tex(path: String) -> Texture2D:
	var ct := CanvasTexture.new()
	ct.diffuse_texture = load(path)
	var n := path.replace(".png", "_n.png")
	if ResourceLoader.exists(n): ct.normal_texture = load(n)
	return ct

func make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(16, 16)
	var srcs := [["grass", "res://assets/sprites/tiles/grass.png", Vector2i(4, 1)]]
	for k in ["meadow", "dirt", "stone", "water"]:
		srcs.append([k, "res://assets/sprites/tiles/wang_%s.png" % k, Vector2i(16, 2)])
	for i in srcs.size():
		var s := TileSetAtlasSource.new()
		s.texture = canvas_tex(srcs[i][1])
		s.texture_region_size = Vector2i(16, 16)
		ts.add_source(s, i)
		for y in srcs[i][2].y:
			for x in srcs[i][2].x:
				if i > 0 and x == 0: continue
				s.create_tile(Vector2i(x, y))
	return ts

# =====================================================================
# 1. 깨어난 풀밭 (60×45, Lv1): 낮은 언덕 아래 작은 풀밭, 이슬, 커다란 쓰러진 나무, 나비 두어 마리.
#    프롤로그, 낡은 메리디안 검, 이동·공격·대시 튜토리얼(바닥 키 아이콘만). 멀리 부서진 크로놀리스.
# =====================================================================
func awakening(ts: TileSet) -> void:
	var b := ZoneBuilder.new("awakening", 60, 45, 101)
	b.begin("awakening")
	b.carve_blob(Vector2(30, 25), Vector2(24, 16))
	b.paint_circle("walk", Vector2(30, 9), 5.5, 0.3)              # 크로놀리스가 보이는 북쪽 틈
	b.paint_path("dirt", [Vector2(17, 27), Vector2(25, 26), Vector2(34, 24), Vector2(44, 25), Vector2(52, 23), Vector2(60, 23)], 1.3)
	b.paint_path("dirt", [Vector2(34, 24), Vector2(31, 17), Vector2(30, 11)], 1.0)
	b.paint_path("water", [Vector2(43, 46), Vector2(45, 40), Vector2(48, 36), Vector2(54, 34), Vector2(61, 33)], 1.7, false)
	b.meadow_patches(0.2, 0.06)
	b.paint_circle("meadow", Vector2(19, 27), 3.0, 0.3)            # 깨어난 자리: 이슬 맺힌 풀
	b.build_tiles(ts)
	b.build_blockers()
	b.make_containers()
	b.root.butterflies = 3
	var keep := [Rect2(14, 22, 10, 9), Rect2(26, 5, 9, 9), Rect2(55, 19, 6, 8)]
	# 특별한 것 먼저 (자리 예약)
	b.reserve(Vector2(30, 7) * 16, 60)
	b.prop("chronolith_broken", Vector2(30.5, 8) * 16, true)
	b.reserve(Vector2(25, 30) * 16, 50)
	b.prop("log_0", Vector2(25, 30.5) * 16, true)
	b.marker("wake", Vector2(18.5, 27))
	var sword := SwordPickup.new(); sword.name = "OldSword"; sword.position = Vector2(22, 25) * 16
	b.add(sword, b.entities); b.reserve(sword.position, 20)
	for kh in [[["move"], Vector2(18.5, 30.2)], [["attack"], Vector2(23, 22.6)], [["dash"], Vector2(37, 27.2)]]:
		var k := KeyHint.new(); k.actions = PackedStringArray(kh[0]); k.position = kh[1] * 16; k.name = "KeyHint_" + kh[0][0]
		b.add(k)
	var portal := Portal.new(); portal.name = "PortalEast"; portal.portal_id = "east"; portal.target_zone = "wind_meadow"; portal.target_portal = "west"
	portal.position = Vector2(59, 23.5) * 16; portal.spawn_offset = Vector2(-26, 0)
	b.add(portal, b.entities)
	var sp := MonsterSpawner.new(); sp.name = "Slimes"; sp.monster_id = "dew_slime"; sp.count = 2; sp.radius = 40; sp.position = Vector2(44, 18) * 16; sp.spawner_id = "aw_slime"
	b.add(sp, b.entities)
	b.scatter_forest(3, 1.0)
	b.scatter_groves(4, 0.4, keep)
	b.scatter_small(["bush_0_0", "bush_1_1", "bush_2_0", "bush_3_2", "bush_1_0"], 22, 14, [1], 0.08, 0.0, null, false, keep)
	b.scatter_small(["rock_0_1", "rock_2_0", "rock_1_1", "rock_2_1"], 9, 14, [1], 0.1, 0.1, null, true, keep)
	b.flowers(240, [Rect2(16, 25, 6, 5)])
	b.foreground_branches(10)
	b.save("res://scenes/zones/awakening.tscn")

# =====================================================================
# 2. 바람 초원 (130×80, Lv1~3): 넓게 트인 초원, 키 큰 풀, 들꽃 군락, 구름 그림자, 멀리 풍차.
#    이슬 슬라임, 가시 토끼. 첫 스킬서 확정 상자.
# =====================================================================
func wind_meadow(ts: TileSet) -> void:
	var b := ZoneBuilder.new("wind_meadow", 130, 80, 202)
	b.begin("wind_meadow")
	b.carve_blob(Vector2(65, 41), Vector2(60, 36), 0.22)
	b.paint_path("dirt", [Vector2(-1, 44), Vector2(12, 44), Vector2(28, 40), Vector2(45, 38), Vector2(62, 41), Vector2(80, 38), Vector2(96, 30), Vector2(104, 20)], 1.4)
	b.paint_path("dirt", [Vector2(45, 38), Vector2(43, 26), Vector2(40, 14), Vector2(40, -1)], 1.2)
	b.paint_path("dirt", [Vector2(62, 41), Vector2(66, 54), Vector2(75, 62)], 1.0)
	b.paint_circle("water", Vector2(88, 56), 5.5, 0.35, false)
	b.paint_circle("meadow", Vector2(88, 56), 8.0, 0.3)
	b.meadow_patches(0.05, 0.045)
	b.build_tiles(ts)
	b.build_blockers()
	b.make_containers()
	b.root.butterflies = 7
	var keep := [Rect2(0, 40, 8, 8), Rect2(36, 0, 9, 8), Rect2(68, 26, 8, 8), Rect2(96, 8, 14, 16)]
	b.reserve(Vector2(104, 16) * 16, 80)
	b.prop("windmill_body", Vector2(104, 17) * 16, true)
	var chest := TreasureChest.new(); chest.name = "FirstSkillbookChest"; chest.chest_id = "wind_first_book"
	chest.contents = PackedStringArray(["book:old:auto"]); chest.position = Vector2(72, 30) * 16
	b.add(chest, b.entities); b.reserve(chest.position, 30)
	var pw := Portal.new(); pw.name = "PortalWest"; pw.portal_id = "west"; pw.target_zone = "awakening"; pw.target_portal = "east"
	pw.position = Vector2(1, 44) * 16; pw.spawn_offset = Vector2(26, 0)
	b.add(pw, b.entities)
	var pn := Portal.new(); pn.name = "PortalNorth"; pn.portal_id = "north"; pn.target_zone = "laila"; pn.target_portal = "south"
	pn.position = Vector2(40, 1.5) * 16; pn.spawn_offset = Vector2(0, 30)
	b.add(pn, b.entities)
	var spawns := [["dew_slime", Vector2(30, 46), 3, 1, 2], ["dew_slime", Vector2(58, 50), 4, 1, 3], ["dew_slime", Vector2(84, 42), 3, 2, 3],
		["thorn_rabbit", Vector2(50, 28), 2, 2, 3], ["thorn_rabbit", Vector2(78, 52), 3, 2, 3], ["dew_slime", Vector2(100, 40), 3, 2, 3], ["thorn_rabbit", Vector2(20, 30), 2, 2, 2]]
	for i in spawns.size():
		var s: Array = spawns[i]
		var sp := MonsterSpawner.new(); sp.name = "Spawner%d" % i; sp.monster_id = s[0]; sp.position = s[1] * 16; sp.count = s[2]
		sp.level_min = s[3]; sp.level_max = s[4]; sp.radius = 72; sp.spawner_id = "wm_%d" % i
		b.add(sp, b.entities)
	b.scatter_forest(2, 0.9)
	b.scatter_groves(26, 0.3, keep)
	b.scatter_small(["bush_0_1", "bush_1_1", "bush_2_2", "bush_3_1", "bush_0_0", "bush_2_0"], 60, 14, [1], 0.07, -0.05, null, false, keep)
	b.scatter_small(["rock_0_0", "rock_1_0", "rock_2_0", "rock_3_1", "rock_0_1"], 26, 16, [1], 0.06, 0.05, null, true, keep)
	b.scatter_small(["log_1"], 3, 40, [1], 0.05, 0.2, null, true, keep)
	b.flowers(900, keep)
	b.foreground_branches(18)
	b.save("res://scenes/zones/wind_meadow.tscn")

# =====================================================================
# 4. 라일라 마을 (100×85, 거점·안전 구역): 텅 빈 메리디안 마을. 차려진 식탁, 널린 빨래, 혼자 흔들리는 그네,
#    빈 우물, 마을 광장의 젊은 아우렐리안 동상, 쉼터 등불, 메리디안 제작대, 창고.
# =====================================================================
func laila(ts: TileSet) -> void:
	var b := ZoneBuilder.new("laila", 100, 85, 404)
	b.begin("laila")
	b.carve_blob(Vector2(50, 44), Vector2(42, 37), 0.2)
	var plaza := Vector2(50, 42)
	b.paint_circle("stone", plaza, 8.5, 0.12)
	var houses := [[Vector2(33, 30), 0], [Vector2(64, 28), 1], [Vector2(28, 52), 1], [Vector2(70, 54), 0], [Vector2(48, 64), 0], [Vector2(78, 40), 1], [Vector2(22, 38), 0]]
	for hs in houses:
		b.paint_path("dirt", [plaza, hs[0] + Vector2(0, 1.5)], 1.0)
	b.paint_path("dirt", [plaza, Vector2(51, 60), Vector2(50, 72), Vector2(50, 86)], 1.3)
	b.paint_path("stone", [plaza + Vector2(0, 8), Vector2(50, 52)], 1.4)
	b.meadow_patches(0.35, 0.05)
	b.build_tiles(ts)
	b.build_blockers()
	b.make_containers()
	b.root.butterflies = 3
	var keep := [Rect2(plaza.x - 10, plaza.y - 10, 20, 20), Rect2(45, 78, 10, 8)]
	# 광장: 동상, 쉼터(등불·제작대·창고)
	b.reserve(plaza * 16, 40); b.prop("statue", plaza * 16 + Vector2(0, -8), true)
	var lantern := RestLantern.new(); lantern.name = "RestLantern"; lantern.lantern_id = "laila"; lantern.position = (plaza + Vector2(-4, 5)) * 16
	b.add(lantern, b.entities); b.reserve(lantern.position, 30)
	var bench := Workbench.new(); bench.name = "Workbench"; bench.position = (plaza + Vector2(-7.5, 4)) * 16
	b.add(bench, b.entities); b.reserve(bench.position, 40)
	var store := StorageBox.new(); store.name = "Storage"; store.position = (plaza + Vector2(5, 5)) * 16
	b.add(store, b.entities); b.reserve(store.position, 30)
	for i in houses.size():
		var hs: Array = houses[i]
		var p: Vector2 = hs[0] * 16
		b.reserve(p + Vector2(0, -20), 90)
		b.prop("house_%d" % hs[1], p, true, null, 0.02)
	# 차려진 식탁 (한 집 앞), 널린 빨래, 혼자 흔들리는 그네, 빈 우물, 울타리
	b.reserve(Vector2(36, 35) * 16, 40); b.prop("dining_table", Vector2(36.5, 35.5) * 16, true)
	b.reserve(Vector2(67, 34) * 16, 70); b.prop("laundry_posts", Vector2(67, 34) * 16, true)
	b.reserve(Vector2(19, 46) * 16, 60); b.prop("tree_broadleaf_2_l_0", Vector2(17, 45) * 16, true)
	b.prop("swing_frame", Vector2(20.5, 47) * 16, true)
	b.reserve(Vector2(60, 50) * 16, 40); b.prop("well", Vector2(60, 50) * 16, true)
	for fx in range(0, 7):
		var fp := Vector2(23 + fx, 57.5) * 16
		b.reserve(fp, 12); b.prop("fence_h", fp, true)
	for fx in range(0, 6):
		var fp := Vector2(73 + fx, 60) * 16
		b.reserve(fp, 12); b.prop("fence_h", fp, true)
	var ps := Portal.new(); ps.name = "PortalSouth"; ps.portal_id = "south"; ps.target_zone = "wind_meadow"; ps.target_portal = "north"
	ps.position = Vector2(50, 83.5) * 16; ps.spawn_offset = Vector2(0, -30)
	b.add(ps, b.entities)
	b.scatter_forest(2, 1.0)
	b.scatter_groves(12, 0.35, keep)
	b.scatter_small(["bush_0_0", "bush_1_2", "bush_2_1", "bush_3_0"], 30, 14, [1], 0.08, 0.0, null, false, keep)
	b.scatter_small(["rock_2_1", "rock_0_0", "rock_1_1"], 10, 14, [1], 0.08, 0.1, null, true, keep)
	b.flowers(420, keep)
	b.foreground_branches(12)
	b.save("res://scenes/zones/laila.tscn")
