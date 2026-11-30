extends Node
## 구역 장면 생성: godot --headless --path . res://tools/build_zones.tscn [-- 구역id …]
## 시드가 고정이라 다시 돌려도 같은 결과. 만든 .tscn 은 에디터에서 열어 오브젝트를 손으로 옮길 수 있다.
## 주의: 다시 돌리면 손으로 고친 내용은 덮어써진다. 손으로 고친 구역은 인자로 다른 구역만 지정해 돌릴 것.
## 6단계: 원칙 0 (직선·직각) — 땅·길·물·높은 땅의 경계는 모두 ZoneBuilder 의 직교 함수(rect/area/path/plateau)로 만든다.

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
	# 순서는 ZoneBuilder.SRC 와 같아야 한다
	for k in ["meadow", "dirt", "stone", "water", "rim", "face", "void"]:
		srcs.append([k, "res://assets/sprites/tiles/wang_%s.png" % k, Vector2i(16, 4)])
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

# ---------------------------------------------------------------- 공용
func portal(b: ZoneBuilder, nm: String, pid: String, zone: String, target: String, cell: Vector2, off: Vector2) -> void:
	var p := Portal.new(); p.name = nm; p.portal_id = pid; p.target_zone = zone; p.target_portal = target
	p.position = cell * 16; p.spawn_offset = off
	b.add(p, b.entities)

## 큰 구조물 (폐허 집·벽·동상 …): 길 위 배치 금지 규칙 대신 경고만 하고 직접 놓는다. 둘레를 예약해 나무가 덮지 않게.
func structure(b: ZoneBuilder, kind: String, cell: Vector2, front_clear := true) -> Prop:
	var px := cell * 16
	var r := Prop.rule_for(kind)
	var tex: Texture2D = load("res://assets/sprites/%s/%s.png" % [r.get("dir", "props"), kind])
	var tw := tex.get_width() if tex else 32
	var th := tex.get_height() if tex else 32
	for xx in range(int(px.x - tw * 0.4), int(px.x + tw * 0.4) + 1, 4):
		if b.near_path(Vector2(xx, px.y - 4), 0): push_warning("[%s] %s 이(가) 길 위에 있다 (%s)" % [b.id, kind, str(cell)]); break
	var p := b.prop(kind, px, true, null, 0.02, true)
	for k in 5:
		b.reserve(px + Vector2(lerpf(-tw * 0.45, tw * 0.45, k / 4.0), -th * 0.35), maxf(18.0, th * 0.5))
	if front_clear: b.keep_clear(cell + Vector2(0, 1.2), 1.4)
	return p

func scatter_ruins(b: ZoneBuilder, n: int, avoid: Array, kinds := ["pillar_0", "pillar_1", "pillar_2", "pillar_3", "pillar_fallen_0", "pillar_fallen_1", "rubble_0", "rubble_1", "rubble_2", "ruin_wall_0", "ruin_wall_1", "fence_broken_0", "fence_broken_1", "fence_broken_2"]) -> void:
	b.scatter_small(kinds, n, 30, ZoneBuilder.GROUND, null, true, avoid, 3)

## 거대 유적 + 바로 옆 작은 잔해 (크기 대비가 드러나게). 아랫부분만 충돌, 둘레는 예약해 나무가 덮지 않게
func giant(b: ZoneBuilder, kind: String, cell: Vector2, debris: Array = []) -> void:
	var tex: Texture2D = load("res://assets/sprites/props/%s.png" % kind)
	var tw := tex.get_width()
	var th := tex.get_height()
	var px := cell * 16
	for k in 7:
		b.reserve(px + Vector2(lerpf(-tw * 0.5, tw * 0.5, k / 6.0), -minf(th, 96) * 0.3), maxf(30.0, minf(tw, th) * 0.45))
	b.prop(kind, px, true, null, 0.0, true)
	for dd in debris:
		var q: Vector2 = (cell + dd[1]) * 16
		if b.free_at(q, 12) and b.prop(dd[0], q, true, null, 0.02) != null: b.reserve(q, 12)

func light_set(b: ZoneBuilder, items: Array) -> void:
	for it in items:
		var pp: Vector2 = it[1] * 16
		if b.free_at(pp, 14) and b.prop(it[0], pp, true, null, 0.02, it.size() > 2) != null: b.reserve(pp, 14)

# =====================================================================
# 1. 깨어난 풀밭 (60×45, Lv1): 낮은 언덕 아래 작은 풀밭. 멀리 부서진 크로놀리스, 빛나는 개울, 무너진 기둥.
# =====================================================================
func awakening(ts: TileSet) -> void:
	var b := ZoneBuilder.new("awakening", 60, 45, 101)
	b.tree_mix = {"target": 5, "broad": 2, "tall": 1, "old": 1}
	b.leaf_pref = ["green", "teal"]
	b.begin("awakening")
	b.area("walk", Vector2(30, 26), Vector2(24, 15), 2)
	b.area("walk", Vector2(30, 10), Vector2(10, 7), 2)          # 7단계: 크로놀리스(300px) 둘레를 넓게
	b.area("stone", Vector2(30, 12), Vector2(5, 2), 1)          # 결정화된 바닥
	b.rect("walk", 54, 20, 60, 27)
	b.plateau(Vector2(46, 13), Vector2(8, 4))
	var sx := 44
	b.stairs(sx, b.rim_bottom(sx + 1), 2)
	b.path("dirt", [Vector2(17, 27), Vector2(34, 26), Vector2(60, 23)], 2)
	b.path("dirt", [Vector2(34, 26), Vector2(31, 12)], 2)
	b.path("dirt", [Vector2(45, b.rim_bottom(sx + 1) + 3), Vector2(45, 24)], 2)
	b.path("water", [Vector2(41, 46), Vector2(46, 37), Vector2(61, 33)], 3, false)
	b.forest_floor(2)
	b.area("meadow", Vector2(19, 27), Vector2(3, 2), 1, false)
	b.keep_clear(Vector2(59, 23.5), 4.5)
	b.keep_clear(Vector2(18.5, 27), 3.0)
	b.build_tiles(ts)
	b.build_blockers()
	b.make_containers()
	b.root.butterflies = 3
	var keep := [Rect2(14, 22, 10, 9), Rect2(25, 3, 11, 10), Rect2(54, 19, 7, 9)]
	giant(b, "chronolith_broken", Vector2(30.5, 12.5), [["chrono_shard_0", Vector2(-4.5, 0.6)], ["chrono_shard_2", Vector2(4, 1.2)], ["chrono_shard_1", Vector2(-6.5, -2)],
		["chrono_shard_3", Vector2(6.5, -1.5)], ["block_1", Vector2(-8, 1)], ["rubble_1", Vector2(8.5, 1.5)], ["pillar_2", Vector2(-9, -3.5)]])
	# 높은 땅 위: 오래된 장치와 기둥
	structure(b, "relic_0", Vector2(47, 11.5), false)
	light_set(b, [["device_0", Vector2(51, 12)], ["pillar_1", Vector2(41.5, 11)], ["crystal_1", Vector2(52.5, 14.5)]])
	b.marker("wake", Vector2(18.5, 27))
	var sword := SwordPickup.new(); sword.name = "OldSword"; sword.position = Vector2(22, 25) * 16
	b.add(sword, b.entities); b.reserve(sword.position, 20)
	for kh in [[["move"], Vector2(18.5, 30.2)], [["attack"], Vector2(23, 22.6)], [["dash"], Vector2(37, 28.2)]]:
		var k := KeyHint.new(); k.action_list = ",".join(kh[0]); k.position = kh[1] * 16; k.name = "KeyHint_" + kh[0][0]
		b.add(k)
	portal(b, "PortalEast", "east", "wind_meadow", "west", Vector2(59, 23.5), Vector2(-26, 0))
	var sp := MonsterSpawner.new(); sp.name = "Slimes"; sp.monster_id = "dew_slime"; sp.count = 2; sp.radius = 40; sp.position = Vector2(40, 31) * 16; sp.spawner_id = "aw_slime"
	b.add(sp, b.entities)
	b.scatter_forest(2, 1.0)
	b.scatter_groves(3, keep)
	b.scatter_bushes(10, keep)
	scatter_ruins(b, 6, keep)
	b.scatter_small(["rock_s_0_0", "rock_s_1_1", "rock_m_0_1", "rock_m_2_0", "rock_l_1_1"], 8, 18, ZoneBuilder.GROUND, null, true, keep)
	b.glow_flora(10, keep)
	b.ground_decor(110, 30, [Rect2(16, 25, 6, 5)])
	b.foreground_branches(10)
	b.save("res://scenes/zones/awakening.tscn")

# =====================================================================
# 2. 바람 초원 (130×80, Lv1~3): 넓게 트인 초원, 높은 땅 위 부서진 풍차, 빛나는 개울과 연못, 낭떠러지.
#    이슬 슬라임, 가시 토끼. 첫 스킬서 확정 상자.
# =====================================================================
func wind_meadow(ts: TileSet) -> void:
	var b := ZoneBuilder.new("wind_meadow", 130, 80, 202)
	b.tree_mix = {"target": 4, "broad": 3, "tall": 1, "old": 1}
	b.leaf_pref = ["green", "teal"]
	b.begin("wind_meadow")
	b.area("walk", Vector2(65, 41), Vector2(60, 35), 3)
	b.rect("walk", 0, 41, 6, 47)
	b.rect("walk", 37, 0, 43, 6)
	# 높은 땅: 북동(풍차), 서쪽(옛 석상)
	b.plateau(Vector2(104, 18), Vector2(13, 7))
	b.plateau(Vector2(22, 22), Vector2(8, 4))
	var s1 := 99
	var rb1 := b.rim_bottom(s1 + 1)
	b.stairs(s1, rb1, 3)
	var s2 := 24
	var rb2 := b.rim_bottom(s2 + 1)
	b.stairs(s2, rb2, 2)
	b.path("dirt", [Vector2(0, 44), Vector2(28, 40), Vector2(45, 38), Vector2(62, 41), Vector2(80, 38), Vector2(100, rb1 + 4)], 2)
	b.path("dirt", [Vector2(100, rb1 - 2), Vector2(104, 17)], 2)
	b.path("dirt", [Vector2(45, 38), Vector2(40, 14), Vector2(40, 0)], 2)
	b.path("dirt", [Vector2(62, 41), Vector2(66, 54), Vector2(75, 62)], 2)
	b.path("dirt", [Vector2(25, rb2 + 4), Vector2(28, 40)], 2)
	# 물: 연못 + 남쪽 개울
	b.area("water", Vector2(88, 54), Vector2(5, 3), 1, false)
	b.path("water", [Vector2(58, 81), Vector2(62, 70), Vector2(96, 66), Vector2(131, 63)], 3, false)
	b.rect("dirt", 74, 64, 77, 70)              # 개울을 건너는 얕은 여울 (흙)
	for y in range(63, 72):
		for x in range(73, 79): b.set_v("water", x, y, false)
	# 낭떠러지: 남서
	b.area("void", Vector2(14, 64), Vector2(6, 5), 1, false)
	b.forest_floor(2)
	b.keep_clear(Vector2(1, 44), 4.5)
	b.keep_clear(Vector2(40, 1.5), 4.5)
	b.keep_clear(Vector2(72, 30), 2.0)
	b.build_tiles(ts)
	b.build_blockers()
	b.make_containers()
	b.root.butterflies = 7
	var keep := [Rect2(0, 40, 8, 8), Rect2(36, 0, 9, 8), Rect2(68, 26, 8, 8), Rect2(97, 9, 15, 13), Rect2(57, 15, 19, 9), Rect2(34, 2, 13, 12)]
	b.reserve(Vector2(104, 14) * 16, 80)
	structure(b, "windmill_ruin", Vector2(104, 15), false)
	light_set(b, [["brazier", Vector2(101, 18.5)], ["brazier", Vector2(107.5, 18.5)], ["crystal_2", Vector2(112, 13)]])
	structure(b, "statue_head_0", Vector2(21, 21), false)
	giant(b, "giant_statue_fallen", Vector2(66, 22.5), [["block_0", Vector2(-9.5, 0.6)], ["rubble_2", Vector2(9.8, 0.4)], ["block_2", Vector2(-7, 1.6)]])
	giant(b, "giant_gate", Vector2(40.5, 13), [["block_1", Vector2(-7.5, 0.8)], ["rubble_0", Vector2(7.5, 1.0)]])
	light_set(b, [["crystal_3", Vector2(17, 22)], ["pillar_0", Vector2(27, 20.5)]])
	# 낭떠러지 둘레 부서진 울타리
	for it in [["fence_broken_0", Vector2(10, 58)], ["fence_broken_2", Vector2(18, 58.5)], ["fence_broken_1", Vector2(21.5, 63)]]:
		b.prop(it[0], it[1] * 16, true, null, 0.02)
	var chest := TreasureChest.new(); chest.name = "FirstSkillbookChest"; chest.chest_id = "wind_first_book"
	chest.contents_list = "book:old:auto"; chest.position = Vector2(72, 30) * 16
	b.add(chest, b.entities); b.reserve(chest.position, 30)
	structure(b, "ruin_wall_2", Vector2(72, 28.4), false)
	portal(b, "PortalWest", "west", "awakening", "east", Vector2(1, 44), Vector2(26, 0))
	portal(b, "PortalNorth", "north", "laila", "south", Vector2(40, 1.5), Vector2(0, 30))
	var spawns := [["dew_slime", Vector2(30, 46), 3, 1, 2], ["dew_slime", Vector2(58, 50), 4, 1, 3], ["dew_slime", Vector2(84, 42), 3, 2, 3],
		["thorn_rabbit", Vector2(50, 28), 2, 2, 3], ["thorn_rabbit", Vector2(80, 52), 3, 2, 3], ["dew_slime", Vector2(108, 42), 3, 2, 3], ["thorn_rabbit", Vector2(20, 32), 2, 2, 2]]
	for i in spawns.size():
		var s: Array = spawns[i]
		var sp := MonsterSpawner.new(); sp.name = "Spawner%d" % i; sp.monster_id = s[0]; sp.position = s[1] * 16; sp.count = s[2]
		sp.level_min = s[3]; sp.level_max = s[4]; sp.radius = 72; sp.spawner_id = "wm_%d" % i
		b.add(sp, b.entities)
	b.scatter_forest(2, 0.9)
	b.scatter_groves(18, keep)
	b.scatter_bushes(28, keep)
	scatter_ruins(b, 24, keep)
	light_set(b, [["crystal_0", Vector2(64, 68)], ["crystal_1", Vector2(92, 61)], ["device_1", Vector2(48, 58)], ["torch_wall_0", Vector2(38.5, 9)], ["torch_wall_1", Vector2(42.5, 9)]])
	b.scatter_small(["rock_s_0_0", "rock_s_2_1", "rock_m_1_0", "rock_m_0_1", "rock_l_2_1", "rock_l_0_0"], 26, 20, ZoneBuilder.GROUND, null, true, keep)
	b.glow_flora(26, keep)
	b.ground_decor(380, 110, keep)
	b.foreground_branches(18)
	b.save("res://scenes/zones/wind_meadow.tscn")

# =====================================================================
# 4. 라일라 마을 (100×85, 거점·안전 구역): 텅 빈 메리디안 마을 — 6단계에서 돌 폐허 마을로 다시 그림.
#    가운데 돌 광장(젊은 아우렐리안 동상, 쉼터 등불, 제작대, 창고, 마른 분수·우물, 화로), 사방 큰길(폭 4칸),
#    광장 둘레 무너진 돌집, 바깥은 버려진 밭과 부서진 울타리. 기억의 장면: 그네 틀, 깨진 그릇이 놓인 돌 식탁, 끊어진 빨랫줄.
#    북쪽 높은 땅에 옛 사당(아치·기둥·장치), 남동쪽 낭떠러지. 기획서와 다른 점은 docs/PROGRESS.md.
# =====================================================================
const LAILA_HOUSES := [
	# [그림, 발밑 중심(칸)] — 큰길을 바라보는 첫 줄
	["ruin_house_0", Vector2(25.5, 35.2)], ["ruin_house_2", Vector2(33.5, 35.8)], ["ruin_house_1", Vector2(66.5, 35.4)], ["ruin_house_3", Vector2(75, 35.0)],
	["ruin_house_3", Vector2(26, 54.4)], ["ruin_house_1", Vector2(35.5, 53.8)], ["ruin_house_0", Vector2(64.5, 54.6)], ["ruin_house_2", Vector2(74, 53.6)],
	# 바깥 고리 길 너머
	["ruin_house_1", Vector2(13, 35.6)], ["ruin_house_0", Vector2(87, 35.6)], ["ruin_house_2", Vector2(28, 24.6)], ["ruin_house_3", Vector2(72, 24.6)],
]

func laila(ts: TileSet) -> void:
	var b := ZoneBuilder.new("laila", 100, 85, 404)
	b.tree_mix = {"target": 3, "old": 3, "tall": 1, "broad": 1}
	b.leaf_pref = ["teal", "deep", "green"]
	b.begin("laila")
	b.area("walk", Vector2(50, 43), Vector2(47, 40), 2)
	var P := Vector2(50, 40)
	# 북쪽 높은 땅 (옛 사당) — 큰길 동쪽
	b.plateau(Vector2(68, 11), Vector2(10, 5))
	var sx := 64
	var rb := b.rim_bottom(sx + 1)
	b.stairs(sx, rb, 3)
	# 큰길 (폭 4칸): 마을 안은 돌길, 밖은 흙길
	b.path("dirt", [P, Vector2(50, 0)], 4)
	b.path("dirt", [P, Vector2(50, 85)], 4)
	b.path("dirt", [P, Vector2(100, 40)], 4)
	b.path("dirt", [P, Vector2(0, 40)], 4)
	b.path("stone", [P, Vector2(50, 22)], 4, true, 1)
	b.path("stone", [P, Vector2(50, 60)], 4, true, 1)
	b.path("stone", [P, Vector2(82, 40)], 4, true, 1)
	b.path("stone", [P, Vector2(18, 40)], 4, true, 1)
	b.area("stone", P + Vector2(0, 1), Vector2(12, 7), 2)
	b.area("stone", P + Vector2(-5, -3), Vector2(5, 3), 1)
	# 고리 길 (폭 2칸, 꺾이는 자리가 제각각) + 사당 계단으로 가는 길
	for seg in [[Vector2(21, 30), Vector2(36, 28), Vector2(64, 28), Vector2(79, 30)], [Vector2(79, 30), Vector2(81, 44), Vector2(79, 58)],
			[Vector2(79, 58), Vector2(62, 60), Vector2(38, 59), Vector2(21, 58)], [Vector2(21, 58), Vector2(19, 43), Vector2(21, 30)],
			[Vector2(65, 28), Vector2(65, rb + 4)], [Vector2(65, rb - 2), Vector2(68, 9)]]:
		b.path("dirt", seg, 2, true, 1)
	# 남동 낭떠러지
	b.area("void", Vector2(88, 74), Vector2(6, 4), 1, false)
	# 버려진 밭 (흙 바닥에 풀이 다시 자람)
	var fields := [Rect2(24, 6, 18, 9), Rect2(5, 46, 11, 10), Rect2(84, 46, 11, 8), Rect2(58, 66, 14, 8)]
	for f in fields:
		b.area("dirt", f.get_center(), f.size * 0.5, 1)
	b.forest_floor(2)
	b.keep_clear(Vector2(50, 83.5), 4.5)
	b.keep_clear(Vector2(1, 40), 4.5)
	b.keep_clear(Vector2(49, 3), 3.5)
	b.keep_clear(Vector2(99, 40), 3.5)
	b.build_tiles(ts)
	b.build_blockers()
	b.make_containers()
	b.root.butterflies = 4
	var core := Rect2(18, 20, 64, 42)
	# 광장: 동상(가운데), 쉼터 등불·제작대·창고(둘레), 마른 분수, 화로 넷
	b.reserve(P * 16, 44); b.prop("statue_aurelian", P * 16 + Vector2(0, -2), true, null, 0.02, true)
	var lantern := RestLantern.new(); lantern.name = "RestLantern"; lantern.lantern_id = "laila"; lantern.position = (P + Vector2(-4.5, 4.5)) * 16
	b.add(lantern, b.entities); b.reserve(lantern.position, 30)
	var bench := Workbench.new(); bench.name = "Workbench"; bench.position = (P + Vector2(-7.5, 3)) * 16
	b.add(bench, b.entities); b.reserve(bench.position, 40)
	var store := StorageBox.new(); store.name = "Storage"; store.position = (P + Vector2(7.5, 3)) * 16
	b.add(store, b.entities); b.reserve(store.position, 30)
	for it in [["fountain_dry", Vector2(6.5, -3.5)], ["brazier", Vector2(-8, -4.5)], ["brazier", Vector2(8.5, -4.5)], ["brazier", Vector2(-8, 5.5)], ["brazier", Vector2(8.5, 5.5)],
			["pillar_3", Vector2(-6, -4.8)], ["rubble_0", Vector2(3.5, 4.8)]]:
		var pp: Vector2 = (P + it[1]) * 16
		b.reserve(pp, 22); b.prop(it[0], pp, true, null, 0.02, true)
	b.keep_clear(P + Vector2(-4.5, 5.6), 1.2)
	# 무너진 돌집 + 집 둘레 돌담·기둥·횃불
	for hd in LAILA_HOUSES:
		structure(b, hd[0], hd[1])
	for hd in LAILA_HOUSES:
		var at: Vector2 = hd[1]
		for side in [-1, 1]:
			if b.rng.randf() < 0.6:
				var k: String = ["pillar_0", "pillar_1", "rubble_2", "torch_wall_0", "torch_wall_1"][b.rng.randi() % 5]
				var p: Vector2 = (at + Vector2(side * 3.4, 0.2)) * 16
				if b.free_at(p, 14) and b.prop(k, p, true) != null: b.reserve(p, 14)
	for it in [["ruin_wall_1", Vector2(40.5, 32.4)], ["ruin_wall_3", Vector2(59.5, 32.4)], ["ruin_wall_0", Vector2(42, 52)], ["ruin_wall_2", Vector2(58.5, 52)],
			]:
		structure(b, it[0], it[1], false)
	# 아치: 길을 가로지르는 문 (지나갈 수 있음, 충돌 없음)
	for it in [["arch_0", Vector2(50, 24.2)], ["arch_1", Vector2(50, 57.4)], ["arch_1", Vector2(68, 8.6)]]:
		b.reserve(it[1] * 16, 30); b.prop(it[0], it[1] * 16, false, null, 0.02, true)
	# 기억의 장면: 그네 틀(큰 나무 옆), 깨진 그릇 놓인 돌 식탁, 끊어진 빨랫줄, 빈 우물
	b.reserve(Vector2(12, 63) * 16, 70); b.prop("tree_target_3_l_0", Vector2(12, 63) * 16, true, null, 0.02, true)
	b.reserve(Vector2(16, 65) * 16, 30); b.prop("swing_frame", Vector2(16, 65.5) * 16, true, null, 0.02, true)
	b.reserve(Vector2(31, 46.5) * 16, 30); b.prop("stone_table", Vector2(31, 46.6) * 16, true, null, 0.02, true)
	b.reserve(Vector2(87, 25) * 16, 60); b.prop("laundry_posts", Vector2(87, 25) * 16, true, null, 0.02, true)
	b.reserve(Vector2(70, 46.5) * 16, 30); b.prop("well", Vector2(70, 46.6) * 16, true, null, 0.02, true)
	# 북쪽 사당 (높은 땅 위)
	structure(b, "relic_1", Vector2(72.5, 11.5), false)
	light_set(b, [["device_1", Vector2(63, 10)], ["crystal_2", Vector2(75, 9)], ["pillar_2", Vector2(60.5, 12.5)], ["pillar_0", Vector2(75.5, 13.5)], ["torch_wall_0", Vector2(65.5, 8)], ["torch_wall_1", Vector2(70.5, 8)]])
	# 풍차 폐허 (동쪽 밭 옆), 남쪽 포탈 둘레 횃불
	structure(b, "windmill_ruin", Vector2(90, 44), false)
	# 7단계 [8] 거대 유적: 북서 탑의 밑동, 남서 반쯤 묻힌 구조물 (+ 옆에 작은 잔해)
	giant(b, "giant_tower", Vector2(12, 22), [["block_0", Vector2(7.5, 0.5)], ["rubble_1", Vector2(-6.5, 1)], ["pillar_fallen_1", Vector2(8, 3)]])
	giant(b, "giant_buried", Vector2(30, 75), [["block_2", Vector2(-8.5, -0.2)], ["rubble_0", Vector2(8.8, 0.4)]])
	light_set(b, [["torch_wall_0", Vector2(46.5, 79)], ["torch_wall_1", Vector2(53.5, 79)], ["crystal_3", Vector2(83, 70)]])
	# 버려진 밭: 부서진 울타리를 군데군데 (입구 쪽은 비움), 밭 안은 풀
	for f in fields:
		var x: float = f.position.x + 1.0
		while x < f.end.x - 1:
			if b.rng.randf() < 0.55: b.prop("fence_broken_%d" % (b.rng.randi() % 3), Vector2(x, f.position.y - 0.3) * 16, true, null, 0.02, true)
			x += 2.2
	for f in fields:
		for i in int(f.get_area() * 0.8):
			var pp := Vector2(b.rng.randf_range(f.position.x + 1, f.end.x - 1), b.rng.randf_range(f.position.y + 1, f.end.y - 1)) * 16
			var g := Prop.new(); g.kind = ("grass_%d" % (b.rng.randi() % 6)) if b.rng.randf() < 0.7 else ("tuft_%d" % (b.rng.randi() % 4))
			g.position = pp.round(); g.name = "FieldGrass%d" % b.stats.get("fg", 0); b.stats["fg"] = b.stats.get("fg", 0) + 1
			b.add(g, b.decor)
	# 낭떠러지 둘레
	for it in [["fence_broken_1", Vector2(83, 69.5)], ["fence_broken_0", Vector2(91, 69.4)]]:
		b.prop(it[0], it[1] * 16, true, null, 0.02)
	portal(b, "PortalSouth", "south", "wind_meadow", "north", Vector2(50, 83.5), Vector2(0, -30))
	var avoid := fields.duplicate(); avoid.append(core)
	b.scatter_forest(2, 1.0)
	b.scatter_groves(8, avoid)
	b.scatter_groves(10, fields + [Rect2(36, 30, 28, 20)], Vector2i(1, 2))       # 폐허 사이로 자란 나무
	b.scatter_bushes(20, avoid)
	scatter_ruins(b, 30, fields + [Rect2(38, 32, 24, 16)])
	b.scatter_small(["rock_s_0_1", "rock_m_1_1", "rock_m_2_0", "rock_l_0_1"], 10, 18, ZoneBuilder.GROUND, null, true, avoid)
	# 마을 안 작은 덤불 (지나갈 수 있는 것만)
	for i in 50:
		var p := Vector2(b.rng.randi_range(int(core.position.x * 16), int(core.end.x * 16)), b.rng.randi_range(int(core.position.y * 16), int(core.end.y * 16)))
		if b.free_at(p, 14) and b.prop(b.bush_kind(false), p, false) != null: b.reserve(p, 14)
	b.glow_flora(10, avoid)
	b.ground_decor(340, 60, fields + [Rect2(38, 32, 24, 16)])
	b.foreground_branches(12)
	b.save("res://scenes/zones/laila.tscn")
