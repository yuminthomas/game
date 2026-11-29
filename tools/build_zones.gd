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
	b.prop("chronolith_broken", Vector2(30.5, 8) * 16, true, null, 0.04, true)
	b.reserve(Vector2(25, 30) * 16, 50)
	b.prop("log_0", Vector2(25, 30.5) * 16, true)
	b.marker("wake", Vector2(18.5, 27))
	var sword := SwordPickup.new(); sword.name = "OldSword"; sword.position = Vector2(22, 25) * 16
	b.add(sword, b.entities); b.reserve(sword.position, 20)
	for kh in [[["move"], Vector2(18.5, 30.2)], [["attack"], Vector2(23, 22.6)], [["dash"], Vector2(37, 27.2)]]:
		var k := KeyHint.new(); k.action_list = ",".join(kh[0]); k.position = kh[1] * 16; k.name = "KeyHint_" + kh[0][0]
		b.add(k)
	var portal := Portal.new(); portal.name = "PortalEast"; portal.portal_id = "east"; portal.target_zone = "wind_meadow"; portal.target_portal = "west"
	portal.position = Vector2(59, 23.5) * 16; portal.spawn_offset = Vector2(-26, 0)
	b.add(portal, b.entities)
	var sp := MonsterSpawner.new(); sp.name = "Slimes"; sp.monster_id = "dew_slime"; sp.count = 2; sp.radius = 40; sp.position = Vector2(44, 18) * 16; sp.spawner_id = "aw_slime"
	b.add(sp, b.entities)
	b.keep_clear(Vector2(59, 23.5), 4.5)
	b.keep_clear(Vector2(18.5, 27), 3.0)
	b.scatter_forest(3, 1.0)
	b.scatter_groves(4, 0.4, keep)
	b.scatter_bushes(9, keep)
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
	b.prop("windmill_body", Vector2(104, 17) * 16, true, null, 0.04, true)
	var chest := TreasureChest.new(); chest.name = "FirstSkillbookChest"; chest.chest_id = "wind_first_book"
	chest.contents_list = "book:old:auto"; chest.position = Vector2(72, 30) * 16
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
	b.keep_clear(Vector2(1, 44), 4.5)
	b.keep_clear(Vector2(40, 1.5), 4.5)
	b.keep_clear(Vector2(72, 30), 2.0)
	b.scatter_forest(2, 0.9)
	b.scatter_groves(26, 0.3, keep)
	b.scatter_bushes(26, keep)
	b.scatter_small(["rock_0_0", "rock_1_0", "rock_2_0", "rock_3_1", "rock_0_1"], 26, 16, [1], 0.06, 0.05, null, true, keep)
	b.scatter_small(["log_1"], 3, 40, [1], 0.05, 0.2, null, true, keep)
	b.flowers(900, keep)
	b.foreground_branches(18)
	b.save("res://scenes/zones/wind_meadow.tscn")

# =====================================================================
# 4. 라일라 마을 (100×85, 거점·안전 구역): 텅 빈 메리디안 마을. 차려진 식탁, 널린 빨래, 혼자 흔들리는 그네,
#    빈 우물, 마을 광장의 젊은 아우렐리안 동상, 쉼터 등불, 메리디안 제작대, 창고.
#    4단계 재설계: 촘촘한 마을 한가운데(넓은 광장 + 사방 큰길 + 집 사이 골목) → 바깥은 밭(고랑·작물·울타리·
#    허수아비·건초·풍차). 큰길은 폭 4칸 이상, 골목은 2칸. 집은 앞(남쪽)이 길을 본다.
# =====================================================================
const LAILA_BUILDINGS := [
	# [건물, 발밑 중심(칸)]. 1열은 큰길(동서)을, 2열은 골목을 본다. 집 사이는 1~2칸, 남북 골목 자리는 비운다.
	# 북서: 1열(큰길) / 광장 북쪽 / 2열(골목 y27.6 을 봄)
	["small_0", Vector2(23.5, 34.3)], ["tall_0", Vector2(27.9, 34.3)], ["small_3", Vector2(36, 34.3)],
	["small_2", Vector2(42.5, 30.8)],
	["tall_1", Vector2(23.5, 25.3)], ["small_1", Vector2(29, 25.3)], ["small_4", Vector2(34.5, 25.3)], ["small_5", Vector2(40, 25.3)], ["tall_2", Vector2(45, 25.3)],
	# 북동: 1열 / 광장 북쪽 여관 / 2열
	["tall_3", Vector2(63, 34.3)], ["small_0", Vector2(71, 34.3)], ["tall_4", Vector2(76.5, 34.3)],
	["inn", Vector2(56.5, 30.8)],
	["small_3", Vector2(55, 25.3)], ["tall_0", Vector2(60.5, 25.3)], ["small_1", Vector2(66, 25.3)], ["small_2", Vector2(71.5, 25.3)], ["tall_1", Vector2(77, 25.3)],
	# 남서: 1열(골목 y50.5 를 봄, 대장간) / 2열(골목 y63 을 봄, 창고)
	["smithy", Vector2(25, 48.3)], ["small_0", Vector2(33.5, 48.3)], ["small_4", Vector2(38.5, 48.3)], ["tall_2", Vector2(44, 48.3)],
	["barn_0", Vector2(24.5, 60.2)], ["small_5", Vector2(33.5, 60.2)], ["tall_4", Vector2(39, 60.2)], ["small_1", Vector2(44.5, 60.2)],
	# 남동
	["tall_3", Vector2(56, 48.3)], ["small_2", Vector2(61.5, 48.3)], ["small_3", Vector2(69.6, 48.3)], ["small_0", Vector2(74, 48.3)],
	["barn_1", Vector2(57.5, 60.2)], ["small_4", Vector2(63, 60.2)], ["tall_0", Vector2(70, 60.2)], ["small_5", Vector2(76, 60.2)],
]

## 건물 하나: 충돌 영역이 길 위면 경고, 문 앞은 비워 둔다.
func building(b: ZoneBuilder, name: String, at: Vector2) -> void:
	var kind := "bld_" + name
	var r := Prop.rule_for(kind)
	var cw: float = r.collider.rect[0]
	var ch: float = r.collider.rect[1]
	var px := at * 16
	for yy in range(int(px.y - ch), int(px.y) + 1, 4):
		for xx in range(int(px.x - cw / 2), int(px.x + cw / 2) + 1, 4):
			if b.near_path(Vector2(xx, yy), 0): push_warning("[laila] %s 이(가) 길 위에 있다 (%d,%d)" % [name, xx / 16, yy / 16])
	b.prop(kind, px, true, null, 0.02, true)
	# 집 영역 예약: 나무·덤불이 지붕 위로 나지 않게
	for k in 5:
		b.reserve(px + Vector2(lerpf(-cw / 2, cw / 2, k / 4.0), -ch * 0.5), 20)
	b.keep_clear(at + Vector2(0, 1.2), 1.4)          # 문 앞

## 집 앞 소품: 문 옆·모퉁이에 통·상자·화분·우체통·바구니. 길 위면 ZoneBuilder 가 알아서 뺀다.
func house_props(b: ZoneBuilder, name: String, at: Vector2) -> void:
	var r := Prop.rule_for("bld_" + name)
	var half: float = r.collider.rect[0] / 32.0
	var pool := ["barrel_0", "barrel_1", "crate_0", "crate_1", "flower_pot_0", "flower_pot_1", "flower_pot_2", "flower_pot_3", "mailbox", "basket_0", "basket_1", "bucket"]
	for side in [-1, 1]:
		if b.rng.randf() < 0.75:
			var p := (at + Vector2(side * (half + 1.0), -0.3)) * 16
			if b.free_at(p, 12) and b.prop(pool[b.rng.randi() % pool.size()], p, true) != null: b.reserve(p, 12)
		if b.rng.randf() < 0.4:
			var p2 := (at + Vector2(side * (half - 0.6), 0.5)) * 16
			if not b.in_keepout(p2) and b.free_at(p2, 10) and b.prop(["flower_pot_%d" % (b.rng.randi() % 4), "mailbox", "bucket"][b.rng.randi() % 3], p2, true) != null: b.reserve(p2, 10)

## 밭 한 뙈기: 고랑 조각을 깔고 작물 줄을 얹고, 둘레에 울타리 (입구 한 칸은 비운다)
func farm_plot(b: ZoneBuilder, rect: Rect2, crop: String, fence_gap_x := -1.0) -> void:
	var x0 := rect.position.x * 16
	var y0 := rect.position.y * 16
	var nx := int(rect.size.x * 16 / 32)
	var ny := int(rect.size.y * 16 / 24)
	for j in ny:
		for i in nx:
			var p := Vector2(x0 + 16 + i * 32, y0 + 24 + j * 24)
			b.prop("field_%d" % ((i + j) % 2), p, false, b.decor, 0.03)
			for row in 2:
				b.prop("crop_" + crop, p + Vector2(0, -12 + row * 12), false, b.decor, 0.05)
	b.reserve(Vector2(x0 + nx * 16, y0 + ny * 12), maxf(nx * 32, ny * 24) * 1.2)
	# 울타리: 위·아래는 가로, 양옆은 세로
	var fy0 := y0 - 2
	var fy1 := y0 + ny * 24 + 8
	for i in range(0, nx * 2 + 1):
		var fx := x0 + i * 16 + 8
		if absf(fx / 16 - fence_gap_x) < 1.2: continue
		b.prop("fence_h", Vector2(fx, fy0), true, null, 0.02)
		b.prop("fence_h", Vector2(fx, fy1), true, null, 0.02)
	for k in range(0, int((fy1 - fy0) / 18)):
		b.prop("fence_v", Vector2(x0 - 2, fy0 + 18 + k * 18), true, null, 0.02)
		b.prop("fence_v", Vector2(x0 + nx * 32 + 18, fy0 + 18 + k * 18), true, null, 0.02)

func laila(ts: TileSet) -> void:
	var b := ZoneBuilder.new("laila", 100, 85, 404)
	b.begin("laila")
	b.carve_blob(Vector2(50, 43), Vector2(50, 43), 0.12)
	var P := Vector2(50, 38)
	# 큰길(흙, 폭 4~5칸): 북쪽 밭, 동쪽 밭·풍차, 남쪽 포탈(바람 초원), 서쪽 출구(과수원 쪽, 아직 포탈 없음)
	b.paint_path("dirt", [P, Vector2(50, 16), Vector2(49, 3)], 2.4)
	b.paint_path("dirt", [P, Vector2(50, 62), Vector2(51, 74), Vector2(50, 86)], 2.4)
	b.paint_path("dirt", [P, Vector2(80, 38), Vector2(101, 37)], 2.4)
	b.paint_path("dirt", [P, Vector2(18, 39), Vector2(-2, 40)], 2.4)
	# 골목(폭 2칸): 블록 뒤 동서 골목 + 큰길과 잇는 남북 골목 → 고리 모양이라 막다른 길이 없다
	for al in [[Vector2(19.5, 27.6), Vector2(48, 27.6)], [Vector2(52, 27.6), Vector2(80.5, 27.6)],      # 북쪽 동서 골목
			[Vector2(19.5, 50.5), Vector2(48, 50.5)], [Vector2(52, 50.5), Vector2(80.5, 50.5)],              # 가운데 아래 동서 골목
			[Vector2(19.5, 63), Vector2(48, 63)], [Vector2(52, 63), Vector2(80.5, 63)],                      # 남쪽 동서 골목
			[Vector2(31.5, 37), Vector2(31.5, 27.6)], [Vector2(67.5, 37), Vector2(67.5, 27.6)],              # 남북 골목
			[Vector2(29.5, 40), Vector2(29.5, 63)], [Vector2(66, 40), Vector2(66, 63)],
			[Vector2(19.5, 27.6), Vector2(19.5, 63)], [Vector2(80.5, 27.6), Vector2(80.5, 63)]]:              # 바깥 고리
		b.paint_path("dirt", al, 1.05)
	# 마을 안쪽 큰길은 돌길, 광장은 넓은 돌바닥
	b.paint_path("stone", [P, Vector2(50, 25)], 2.4)
	b.paint_path("stone", [P, Vector2(50, 52)], 2.4)
	b.paint_path("stone", [P, Vector2(68, 38)], 2.4)
	b.paint_path("stone", [P, Vector2(32, 38.5)], 2.4)
	b.paint_circle("stone", P, 7.5, 0.1)
	b.paint_circle("stone", P + Vector2(-6, 0.5), 6.0, 0.1)
	b.paint_circle("stone", P + Vector2(6, 0.5), 6.0, 0.1)
	b.meadow_patches(0.3, 0.05)
	b.build_tiles(ts)
	b.build_blockers()
	b.make_containers()
	b.root.butterflies = 4
	# 비울 곳: 포탈, 서쪽 출구, 광장 시설
	b.keep_clear(Vector2(50, 83.5), 4.5)
	b.keep_clear(Vector2(1, 40), 4.5)
	b.keep_clear(Vector2(49, 3), 3.5)
	b.keep_clear(Vector2(99, 37), 3.5)
	var fields := [Rect2(24, 6, 20, 8), Rect2(55, 6, 20, 8), Rect2(84, 43, 12, 14), Rect2(4, 45, 12, 12), Rect2(84, 18, 12, 8)]
	var core := Rect2(18, 14, 64, 52)
	# 광장: 동상(가운데), 쉼터 등불·제작대·창고(둘레), 빈 우물
	b.reserve(P * 16, 44); b.prop("statue", P * 16 + Vector2(0, -2), true, null, 0.02, true)
	var lantern := RestLantern.new(); lantern.name = "RestLantern"; lantern.lantern_id = "laila"; lantern.position = (P + Vector2(-4.5, 5.5)) * 16
	b.add(lantern, b.entities); b.reserve(lantern.position, 30)
	var bench := Workbench.new(); bench.name = "Workbench"; bench.position = (P + Vector2(-9.5, 4)) * 16
	b.add(bench, b.entities); b.reserve(bench.position, 40)
	var store := StorageBox.new(); store.name = "Storage"; store.position = (P + Vector2(9.5, 4)) * 16
	b.add(store, b.entities); b.reserve(store.position, 30)
	b.reserve((P + Vector2(7, -3.5)) * 16, 36); b.prop("well", (P + Vector2(7, -3.5)) * 16, true, null, 0.02, true)
	b.prop("bucket", (P + Vector2(8.6, -2.6)) * 16, false, null, 0.02, true)
	# 광장 가장자리: 벤치, 꺼진 가로등, 화단, 빈 표지판
	for it in [["bench", Vector2(-8, -3.8)], ["bench", Vector2(4.5, 6.8)], ["lamp_post", Vector2(-6.5, -5.5)], ["lamp_post", Vector2(6.5, 6.5)], ["lamp_post", Vector2(-6.5, 6.5)],
			["flowerbed_0", Vector2(-3.5, -6.8)], ["flowerbed_1", Vector2(3.5, -6.8)], ["signpost_1", Vector2(3.2, 7.2)]]:
		var pp: Vector2 = (P + it[1]) * 16
		b.reserve(pp, 20); b.prop(it[0], pp, true, null, 0.02, true)
	b.keep_clear(P + Vector2(-4.5, 6.6), 1.2)      # 등불 앞
	# 건물 22채
	for bd in LAILA_BUILDINGS: building(b, bd[0], bd[1])
	for bd in LAILA_BUILDINGS: house_props(b, bd[0], bd[1])
	# 기획서 장면: 차려진 식탁(집 앞 마당), 널어둔 빨래, 혼자 흔들리는 그네, 빈 우물(광장)
	b.reserve(Vector2(15, 33) * 16, 40); b.prop("dining_table", Vector2(15, 33) * 16, true, null, 0.02)
	b.reserve(Vector2(85, 24) * 16, 70); b.prop("laundry_posts", Vector2(85, 24) * 16, true, null, 0.02)
	b.reserve(Vector2(39, 70) * 16, 60); b.prop("tree_oak_2_l_0", Vector2(39, 70) * 16, true, null, 0.02, true)
	b.prop("swing_frame", Vector2(42, 71.5) * 16, true, null, 0.02)
	# 마을 속 소품: 수레, 장작더미, 닭장, 바구니, 표지판
	for it in [["cart", Vector2(14.5, 44)], ["woodpile", Vector2(28.4, 47.8)], ["chicken_coop", Vector2(85, 45)], ["woodpile", Vector2(17, 47)],
			["cart", Vector2(84.5, 31.5)], ["signpost_0", Vector2(46, 66)], ["signpost_0", Vector2(83.5, 34.6)], ["signpost_0", Vector2(16.5, 34.8)], ["basket_1", Vector2(87.5, 27)],
			["barrel_0", Vector2(21.6, 47.6)], ["crate_0", Vector2(21.4, 46.2)], ["woodpile", Vector2(60.5, 64.5)], ["chicken_coop", Vector2(84, 65)], ["haystack_0", Vector2(20.5, 66)]]:
		var pp: Vector2 = it[1] * 16
		if b.free_at(pp, 18) and b.prop(it[0], pp, true) != null: b.reserve(pp, 18)
	# 밭: 북쪽 두 뙈기(밀·양배추), 동쪽(당근), 서쪽(밀), 풍차 옆(양배추)
	farm_plot(b, fields[0], "wheat", 36)
	farm_plot(b, fields[1], "cabbage", 63)
	farm_plot(b, fields[2], "carrot", 89)
	farm_plot(b, fields[3], "wheat", 10)
	b.reserve(Vector2(90, 31) * 16, 60); b.prop("windmill_body", Vector2(90, 32.5) * 16, true, null, 0.02)
	for it in [["scarecrow", Vector2(34, 10.5)], ["scarecrow", Vector2(90, 50)], ["haystack_0", Vector2(46, 9)], ["haystack_1", Vector2(78, 11)], ["haystack_0", Vector2(18, 48)],
			["haystack_1", Vector2(81.5, 58)], ["cart", Vector2(21, 12)], ["basket_1", Vector2(53, 12)], ["woodpile", Vector2(96, 30)]]:
		var pp: Vector2 = it[1] * 16
		if b.free_at(pp, 20) and b.prop(it[0], pp, true, null, 0.03, it[0] == "scarecrow") != null: b.reserve(pp, 20)
	var ps := Portal.new(); ps.name = "PortalSouth"; ps.portal_id = "south"; ps.target_zone = "wind_meadow"; ps.target_portal = "north"
	ps.position = Vector2(50, 83.5) * 16; ps.spawn_offset = Vector2(0, -30)
	b.add(ps, b.entities)
	var avoid := fields.duplicate(); avoid.append(core)
	b.scatter_forest(2, 1.0)
	b.scatter_groves(10, 0.3, avoid)
	b.scatter_bushes(22, avoid)
	b.scatter_small(["rock_2_1", "rock_0_0", "rock_1_1"], 8, 14, [1], 0.08, 0.1, null, true, avoid)
	# 마을 안 작은 덤불 (지나갈 수 있는 것만): 집 모퉁이·골목 끝
	for i in 40:
		var p := Vector2(b.rng.randf_range(core.position.x, core.end.x), b.rng.randf_range(core.position.y, core.end.y)) * 16
		if b.free_at(p, 14) and b.prop(b.bush_kind(false), p, false) != null: b.reserve(p, 14)
	b.flowers(380, fields + [Rect2(38, 30, 24, 16)])
	b.foreground_branches(12)
	b.save("res://scenes/zones/laila.tscn")
