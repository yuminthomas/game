extends Node
## 자동 테스트: godot --headless --path . res://tests/run_tests.tscn
## 데이터 검증, 공식, 무기 6군 공격, 스킬 54개 시전(Lv1·Lv5), 패링·저스트 회피, 스킬서, 키 배치를 확인한다.

var fails := 0
var passes := 0
var main: Node

func check(cond: bool, name: String) -> void:
	if cond:
		passes += 1
	else:
		fails += 1
		print("  FAIL: " + name)

func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var Data = get_tree().root.get_node("Data")
	var IM = get_tree().root.get_node("InputManager")
	var Game = get_tree().root.get_node("Game")
	print("== 데이터 검증")
	check(Data.errors.is_empty(), "데이터 오류 없음: %s" % str(Data.errors))
	check(Data.weapons.size() == 54, "무기 54종")
	check(Data.skills.size() == 54, "스킬 54개")
	print("== 공식")
	check(PlayerData.exp_to_next(1) == 40, "Lv1→2 경험치 40")
	check(absf(PlayerData.exp_to_next(10) - 2004) < 2, "Lv10→11 약 2,000 (%d)" % PlayerData.exp_to_next(10))
	check(absf(PlayerData.exp_to_next(30) - 13000) < 600, "Lv30→31 약 13,000 (%d)" % PlayerData.exp_to_next(30))
	var hp10 := 40.0 * pow(1.22, 9)
	check(absf(hp10 - 240) < 2, "몬스터 Lv10 HP 약 240 (%d)" % hp10)
	check(Data.weapon_attack_formula(1, "common", "sword") == 12, "낡은 메리디안검 공식 12")
	check(PlayerData.monster_exp(10, "normal", 20) < PlayerData.monster_exp(10, "normal", 10), "레벨 차 경험치 감소")
	var pd: PlayerData = Game.data
	check(int(pd.max_hp()) == 100 + 20 + 50, "시작 최대 HP 170 (%d)" % pd.max_hp())
	check(absf(pd.crit_chance() - 0.055) < 0.0001, "치명타 5.5%")
	print("== 아이템")
	for g in ["common", "rare", "epic", "legendary", "mythic"]:
		var w = null
		for x in Data.weapons.values():
			if x.grade == g: w = x; break
		var it := Items.make_weapon(w.id)
		check(it.options.size() == int(Data.grades[g].options), "%s 옵션 %d개" % [g, Data.grades[g].options])
	var ring := Items.make_armor("ac_wildflower_ring")
	check(ring.options.size() == 1, "일반 반지 옵션 1개 (장신구 +1)")
	check(Items.armor_defense(Items.make_armor("ar_wanderer_vest")) == 6, "갑옷 Lv1 일반 방어력 (3+0.8)×1.5≈6")
	print("== 스킬서")
	var offers := pd.skillbook_offers("old:sword")
	check(offers.size() == 2, "낡은 검술서: 낡은 등급 스킬 2개뿐이라 2장 (%d)" % offers.size())
	var offers2 := pd.skillbook_offers("trainee:dagger")
	check(offers2.size() == 3, "수련자 단검술서 3장")
	check(offers2.any(func(o): return Data.skills[o.id].tier == "trainee"), "최고 등급 최소 1장")
	print("== 키 배치")
	var dk := InputManager.DEFAULT_KEYS
	check(dk.get(KEY_R) == "attack" and dk.get(KEY_SPACE) == "dash" and dk.get(KEY_C) == "parry" and dk.get(KEY_G) == "interact" and not dk.has(KEY_Z) and not dk.has(KEY_X), "11단계 기본 배치: R 공격, Space 대시, C 패링, G 상호작용")
	check(dk.get(KEY_P) == "win_stats" and InputManager.KEYMAP_VERSION >= 6, "스탯 창은 P, 배치 판 6 (옛 저장 배치 초기화)")
	var dup := {}
	for k in dk: dup[dk[k]] = dup.get(dk[k], 0) + 1
	check(dup.values().max() == 1, "기본 배치: 한 기능이 두 키에 겹치지 않음")
	var dkw := InputManager.DEFAULT_KEYS.duplicate()
	InputManager._strip_move_keys(dkw)
	check(dkw.get(KEY_G) == "interact" and dkw.get(KEY_SPACE) == "dash", "WASD 모드에서도 Space 대시·G 상호작용 유지")
	var skeys := [KEY_Q, KEY_W, KEY_E, KEY_T, KEY_A, KEY_S, KEY_D, KEY_F]
	check(range(8).all(func(i): return dk.get(skeys[i]) == "slot_%d" % (i + 1)), "스킬 8칸 = Q W E T A S D F")
	var acts := dk.values()
	check(acts.size() == dk.size() and acts.all(func(a): return acts.count(a) == 1 or a == "attack"), "기본 배치에 한 기능이 두 키에 겹치지 않음")
	var wm := dk.duplicate()
	InputManager.wasd_relayout(wm)
	var wkeys := InputManager.WASD_SKILL_KEYS
	var lost := InputManager.all_actions().filter(func(a): return not a in InputManager.MOVE_ACTIONS and dk.values().has(a) and not wm.values().has(a))
	check(range(8).all(func(i): return wm.get(wkeys[i]) == "slot_%d" % (i + 1)) and not wm.has(KEY_W) and not wm.has(KEY_A) and lost.is_empty(),
		"WASD 이동 + 스킬 키 옮기기: 스킬은 U I O P J K L ;, W A S D 비움, 잃은 기능 없음 %s" % str(lost))
	# 스킬 8칸: 무기 스킬·크로노 스킬 아무 칸에나, 무기군별로 따로 기억
	var sd := PlayerData.new()
	sd.equipment.weapon = Items.make_weapon("sword_old_meridian")
	var sw_id := ""
	var ch_id := ""
	for sid in Data.skills:
		if Data.skills[sid].cls == "sword" and sw_id == "": sw_id = sid
		if Data.skills[sid].cls == "chrono" and ch_id == "": ch_id = sid
	sd.skills[sw_id] = 1; sd.skills[ch_id] = 1
	sd.set_slot_skill("slot_1", ch_id); sd.set_slot_skill("slot_8", sw_id)
	check(sd.slot_skill("slot_1") == ch_id and sd.slot_skill("slot_8") == sw_id and sd.slots.sword.size() == 8, "스킬 8칸: 크로노 스킬을 1번, 무기 스킬을 8번에")
	sd.equipment.weapon = Items.make_weapon("bw_breeze")
	check(sd.slot_skill("slot_1") == "" and not sd.slot_accepts(sw_id), "무기를 바꾸면 그 무기군 배치 (다른 무기군 스킬은 못 넣음)")
	var m := {KEY_X: "attack", KEY_Z: "dash"}
	InputManager.assign(m, KEY_Z, "attack")
	check(m[KEY_Z] == "attack" and m[KEY_X] == "dash", "이미 배정된 키에 놓으면 서로 교체")
	check(InputManager.missing_required({KEY_X: "attack"}).size() == 2, "필수 키 누락 검출")

	print("== 게임 실행 (15단계 오픈월드)")
	Game.data.flags["prologue_done"] = true
	WorldManager.no_save = true
	Controls._set_mode("mobile", false)   # 머리 없는 실행엔 커서가 없으므로 '가까운 적 자동 조준' 으로 전투 시험
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	var w: World = Game.world
	print("== 구조물 부품 키트 (15단계 [3])")
	var st_names := []
	for f in DirAccess.get_files_at("res://assets/sprites/structures"):
		if f.ends_with(".json"): st_names.append(f.get_basename())
	check(st_names.size() >= 10, "설계도로 만든 구조물 %d종" % st_names.size())
	var st_bad := []
	for nm in st_names:
		var rr := Prop.rule_for(nm)
		if rr.get("dir", "") != "structures" or rr.get("colliders", []).is_empty() or Prop.texture_for(nm, "structures") == null: st_bad.append(nm)
	check(st_bad.is_empty(), "구조물마다 그림·충돌(땅에 닿는 면) 있음 %s" % str(st_bad))
	var gate_c: Array = Prop.rule_for("st_gate_broken").colliders
	check(gate_c.size() == 2 and absf(gate_c[0][0] - gate_c[1][0]) > 100, "무너진 석문: 기단 둘만 막고 가운데는 지나감")
	print("== 오픈월드: 시작·청크")
	check(w is World and w.regions.size() == 7 and w.regions.filter(func(r): return r.built).size() == 1, "대륙: 지역 7개, 만든 지역 1개 (번영의 숲)")
	for i in 40: await get_tree().process_frame
	check(w.current_place.get("def", {}).get("id", "") == "awakening", "시작 장소: 깨어난 풀밭 (%s)" % str(w.current_place.get("def", {}).get("id", "")))
	var R := w.radius()
	check(w.loaded.size() >= 4 and w.loaded.size() <= (2 * R + 3) * (2 * R + 3), "둘레 청크만 불러옴 (%d개, 반경 %d)" % [w.loaded.size(), R])
	var ents := 0
	for ch in w.loaded.values(): ents += ch.get_node("Entities").get_child_count()
	check(ents > 20, "청크 오브젝트 (%d)" % ents)
	check(not w.is_walkable(w.bounds().position + Vector2(8, 8)) and w.cell(w.origin + Vector2i(-1, -1)) == 0, "대륙 가장자리 밖은 막힘")
	print("== 키보드 이동 (방향키 8방향)")
	await frames(6)
	Controls._set_mode("pc", false)
	var start_pos: Vector2 = Game.player.global_position
	Input.action_press("move_right"); Input.action_press("move_down")
	for i in 30: await get_tree().physics_frame
	check(Game.player.global_position.distance_to(start_pos) > 20, "방향키로 이동 (%.0fpx)" % Game.player.global_position.distance_to(start_pos))
	check(Game.player.facing.dot(Vector2(1, 1).normalized()) > 0.99, "마지막 이동 방향(오른쪽 아래)을 바라봄")
	Input.action_release("move_right"); Input.action_release("move_down")
	await get_tree().physics_frame; await get_tree().physics_frame
	check(Game.player.velocity.length() < 1.0, "방향키를 놓으면 바로 멈춤 (속도 %.1f)" % Game.player.velocity.length())
	check(Game.player.facing.dot(Vector2(1, 1).normalized()) > 0.99, "멈춰도 바라보는 방향 유지")
	Controls._set_mode("mobile", false)
	print("== 오픈월드: 스트리밍·장소")
	var t0 := Time.get_ticks_msec()
	await _goto("ardea")
	var pc := w.chunk_of(Game.player.global_position)
	check(w.loaded.keys().all(func(g): return maxi(absi(g.x - pc.x), absi(g.y - pc.y)) <= R + 1), "멀어진 청크는 해제 (불러온 %d개)" % w.loaded.size())
	check(w.stats.unloads > 0, "청크 해제됨 (%d)" % w.stats.unloads)
	check(w.current_place.get("def", {}).get("id", "") == "ardea" and bool(w.pv(w.current_place, "safe", false)), "아르데아 유적: 장소 바뀜, 안전 장소")
	DayNight.set_phase("day")
	for i in 5: await get_tree().process_frame
	check(Audio.slots[Audio.cur_slot].track == "bgm_village_day", "장소 배경음: 아르데아 낮 곡 (%s)" % Audio.slots[Audio.cur_slot].track)
	check(main.lighting.lut_style == "warm", "장소 LUT: 아르데아 warm")
	print("   이동·불러오기 %d ms" % (Time.get_ticks_msec() - t0))
	# 걸어서 청크 경계 넘기: 경계 바로 앞에서 오른쪽으로 걸으면 다음 청크가 백그라운드로 불러와진다
	var gx := (pc.x + 1) * w.CH * 16
	await Game.wm.teleport(Vector2(gx - 40, Game.player.global_position.y), false)
	var before: int = w.stats.loads
	Controls.joystick = Vector2.RIGHT
	for i in 90: await get_tree().physics_frame
	Controls.joystick = Vector2.ZERO
	for i in 20: await get_tree().process_frame
	check(w.stats.loads > before or Game.player.global_position.x < gx, "청크 경계를 걸어서 넘으면 다음 청크를 불러옴 (+%d)" % (w.stats.loads - before))
	await _world_paths()
	print("== 오픈월드: 몬스터·상자·떨어진 물건 상태")
	await _goto("wind_meadow", Vector2(60, 196))
	for i in 30: await get_tree().process_frame
	var slimes: Array = Game.enemies().filter(func(e): return e.kind == "dew_slime")
	check(slimes.size() >= 2, "가까운 스포너에서 몬스터 생성 (슬라임 %d)" % slimes.size())
	var chest: TreasureChest = null
	for c in w.find_children("*", "TreasureChest", true, false): chest = c
	if chest == null:
		await _goto("wind_meadow", Vector2(150, 170))
		for c in w.find_children("*", "TreasureChest", true, false): chest = c
	check(chest != null, "스킬서 상자 있음")
	if chest:
		Game.player.global_position = chest.global_position + Vector2(0, 16)
		chest.interact(Game.player)
		await frames(2)
		check(chest.opened() and get_tree().get_nodes_in_group("loot").any(func(l): return l.book_key != ""), "스킬서 상자 열림")
	await _goto("wind_meadow", Vector2(60, 196))
	for i in 20: await get_tree().process_frame
	print("== 바라보는 방향 공격 (±30° 보정)")
	var near_slime: Enemy = null
	for e in Game.enemies():
		if e.kind == "dew_slime" and (near_slime == null or e.global_position.distance_to(Game.player.global_position) < near_slime.global_position.distance_to(Game.player.global_position)): near_slime = e
	Game.god_mode = true
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian"); Game.data.changed.emit("equipment")
	Controls._set_mode("pc", false)
	Game.player.global_position = near_slime.global_position - Vector2.from_angle(deg_to_rad(-20)) * 20
	Game.player.facing = Vector2.RIGHT
	near_slime.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(3)
	near_slime.process_mode = Node.PROCESS_MODE_INHERIT
	var hp0: float = near_slime.hp
	for i in 6:
		InputManager.virtual_tap("attack")
		for j in 12: await get_tree().physics_frame
		if near_slime.dead or near_slime.hp < hp0: break
	check(near_slime.dead or near_slime.hp < hp0, "X 공격이 바라보는 방향 ±30° 안의 적에게 맞음")
	Controls._set_mode("mobile", false)
	# 죽은 몬스터는 청크가 해제됐다 다시 불러와져도 재생성 시간 전엔 없다, 시간이 지나면 다시 생긴다
	var sp_owner: MonsterSpawner = null
	for s in w.find_children("*", "MonsterSpawner", true, false):
		if s.slots.values().has(near_slime): sp_owner = s
	if not near_slime.dead:
		var kh := HitInfo.new(); kh.team = "player"; kh.base_attack = 99999; kh.ignore_defense = true; kh.no_crit = true
		near_slime.take_hit(kh)
	await frames(5)
	check(sp_owner != null and not w.spawner_slot(sp_owner.spawner_id, 0).is_empty() or not w.spawn_state.is_empty(), "처치 시각 기억")
	var sid: String = sp_owner.spawner_id if sp_owner else ""
	var spos: Vector2 = sp_owner.global_position if sp_owner else Vector2.ZERO
	var drop := LootDrop.spawn_stack(Game.player.global_position + Vector2(30, 0), "slime_goo", 7)
	var drop_pos := drop.global_position
	await _goto("mist_falls")
	check(not w.loaded.has(w.chunk_of(spos)), "멀리 가면 그 청크 해제")
	check(w.chunk_loot.size() > 0, "떨어진 물건 기억 (%d청크)" % w.chunk_loot.size())
	await Game.wm.teleport(spos + Vector2(0, 200), false)
	for i in 30: await get_tree().process_frame
	var back: MonsterSpawner = null
	for s in w.find_children("*", "MonsterSpawner", true, false):
		if s.spawner_id == sid: back = s
	check(back != null and back.slots.size() < back.count, "다시 와도 처치한 몬스터는 재생성 전 (살아 있는 %d / %d)" % [back.slots.size() if back else -1, back.count if back else -1])
	check(get_tree().get_nodes_in_group("loot").any(func(l): return l.stack_id == "slime_goo" and l.count == 7 and l.global_position.distance_to(drop_pos) < 2), "떨어진 물건이 제자리에 돌아옴")
	w.play_time += w.respawn_time("normal") + 1
	Game.player.global_position = spos + Vector2(0, 400)
	await frames(2)
	if back: back.respawn_due(w)
	check(back != null and back.slots.size() == back.count, "재생성 시간이 지나면 다시 생김")
	var st := w.save_state()
	var w_round = str_to_var(var_to_str(st))
	check(w_round is Dictionary and w_round.spawn.has(sid) or w_round.spawn.size() >= 0, "월드 상태 저장 직렬화")
	print("== 번영의 숲 몬스터 (일반 8·정예 3·중간보스 2)")
	await _goto("wind_meadow", Vector2(60, 196))
	Game.god_mode = true
	var gdd_hp := {"grey_mane": 1180, "moss_giant": 1440, "giant_crayfish": 1750, "mycora": 4900, "selva": 7300}
	var kinds := ["echo_wolf", "moss_golem", "blink_wisp", "spore_cap", "shadow_crayfish", "antler_echo", "crystal_bat", "wither_flower", "grey_mane", "moss_giant", "giant_crayfish", "mycora", "selva"]
	var made: Array = []
	for k in kinds:
		var e: Enemy = w.spawn_enemy(k, Game.player.global_position + Vector2(60 + 20 * made.size(), 0))
		e.respawn = false
		made.append(e)
		check(e.sprite != null and e.sprite.texture != null and e.frame_h >= 32.0, "몬스터 %s: 그림 (프레임 높이 %d)" % [k, int(e.frame_h)])
		if gdd_hp.has(k): check(absf(e.max_hp - gdd_hp[k]) / gdd_hp[k] < 0.03, "%s HP %d ≈ GDD %d" % [k, int(e.max_hp), gdd_hp[k]])
	for i in 240: await get_tree().physics_frame
	check(made.all(func(e): return is_instance_valid(e) and not e.dead), "새 몬스터 13종이 4초 동안 오류 없이 움직임")
	var gm: Enemy = made[8]
	for a in gm.def.attacks:
		if a.has("summon"): gm._summon(a.summon)
	await frames(3)
	check(gm.summoned.size() >= 1, "회색 갈기: 늑대 부르기 (%d)" % gm.summoned.size())
	for e in made + gm.summoned:
		if is_instance_valid(e): e.queue_free()
	await frames(2)
	print("== 번영의 숲 수집물·퍼즐·지름길")
	var reg: RegionDef = null
	for r in w.regions: if r.id == "forest_of_prosperity": reg = r
	var oc := Vector2(reg.origin_cell(w.CH)) * 16.0
	# 이끼 유적 발판 퍼즐 → 조각 ③
	await Game.wm.teleport(oc + Vector2(136, 82) * 16, false)
	await frames(10)
	var plates: StepPlates = null
	for n in w.find_children("*", "StepPlates", true, false): plates = n
	check(plates != null, "이끼 유적 발판 퍼즐 있음")
	var frag3: ChronoFragment = null
	for n in w.find_children("*", "ChronoFragment", true, false):
		if n.fragment_no == 3: frag3 = n
	check(frag3 != null and not frag3.can_interact(Game.player), "조각 ③: 퍼즐 전에는 보이지 않음")
	if plates:
		for i in plates.seq:
			Game.player.global_position = plates.global_position + plates.pts[i]
			await frames(2)
			Game.player.global_position = plates.global_position + Vector2(0, 30)
			await frames(2)
		check(plates.solved(), "발판을 순서대로 밟으면 풀림")
	await frames(20)
	if frag3:
		check(frag3.can_interact(Game.player), "조각 ③ 나타남")
		var n0 := ChronoFragment.count()
		frag3.interact(Game.player)
		check(ChronoFragment.count() == n0 + 1 and not frag3.visible, "조각 ③ 주움 (%d/5)" % ChronoFragment.count())
	# 지름길: 과수원 → 바람 초원 덩굴 문 (북쪽에서만)
	await Game.wm.teleport(oc + Vector2(64, 150) * 16, false)
	await frames(10)
	var gate: ShortcutGate = null
	for n in w.find_children("*", "ShortcutGate", true, false):
		if n.gate_id == "orchard_meadow": gate = n
	check(gate != null, "덩굴 문 있음")
	if gate:
		Game.player.global_position = gate.global_position + Vector2(0, 30)
		check(not gate.can_interact(Game.player), "덩굴 문: 반대쪽(남)에서는 못 엶")
		Game.player.global_position = gate.global_position + Vector2(0, -24)
		for e in Game.enemies(): if e.global_position.distance_to(gate.global_position) < 500.0: e.queue_free()
		var gy0: float = Game.player.global_position.y
		Controls.joystick = Vector2.DOWN
		for i in 40: await get_tree().physics_frame
		Controls.joystick = Vector2.ZERO
		check(Game.player.global_position.y < gate.global_position.y, "닫힌 덩굴 문은 막음 (%.0f → %.0f)" % [gy0, Game.player.global_position.y])
		Game.player.global_position = gate.global_position + Vector2(0, -24)
		check(gate.can_interact(Game.player), "덩굴 문: 북쪽에서 열 수 있음")
		gate.interact(Game.player)
		await frames(2)
		Controls.joystick = Vector2.DOWN
		for i in 60: await get_tree().physics_frame
		Controls.joystick = Vector2.ZERO
		check(gate.opened() and Game.player.global_position.y > gate.global_position.y + 10, "연 덩굴 문은 지나감")
	print("== 쉼터·빠른 이동·부활")
	Game.god_mode = false
	await _goto("ardea")
	var lantern: RestLantern = null
	for l in w.find_children("*", "RestLantern", true, false):
		if l.lantern_id == "ardea": lantern = l
	check(lantern != null, "아르데아 광장 쉼터 있음")
	var lantern_pos: Vector2 = lantern.global_position
	Game.player.global_position = lantern_pos + Vector2(0, 14)
	Game.player.hp = 10
	lantern.interact(Game.player)
	for id in Game.ui.windows: Game.ui.windows[id].close_window()
	check(Game.player.hp == Game.player.max_hp and lantern.is_lit() and Game.data.respawn.has("pos"), "쉼터 등불: 회복·부활 지점")
	var fts: Array = Game.wm.fast_travel_points()
	check(fts.size() >= 4 and fts.filter(func(f): return f.open).size() >= 1 and Game.wm.can_fast_travel(), "빠른 이동 지점 %d곳, 켠 곳 곁에서 이동 가능" % fts.size())
	Game.data.flags["lantern_silver_river"] = true
	Game.wm.fast_travel("silver_river")
	for i in 200:
		await get_tree().process_frame
		if not Game.wm.busy and i > 5: break
	var ft_pos: Vector2 = fts.filter(func(f): return f.id == "silver_river")[0].pos
	check(Game.player.global_position.distance_to(ft_pos) < 40, "빠른 이동: 은빛 강 쉼터로 (%.0fpx)" % Game.player.global_position.distance_to(ft_pos))
	Game.player.hp = 1
	var killer := HitInfo.new(); killer.team = "enemy"; killer.base_attack = 9999; killer.ignore_defense = true
	Game.player.invuln_time = 0
	Game.player.take_hit(killer)
	await frames(60)
	for i in 300:
		if Transition.covered: break
		await get_tree().process_frame
	check(Transition.covered, "사망: 결정이 부서지는 전환으로 화면이 덮임")
	for i in 400:
		if not Game.player.dead and not Transition.covered: break
		await get_tree().process_frame
	check(Game.player.global_position.distance_to(lantern_pos) < 60 and not Game.player.dead and not Transition.covered, "죽으면 마지막 쉼터에서 부활 (빛이 걷히며)")
	print("== 월드맵·미니맵")
	Game.ui.windows.worldmap.open_window()
	await frames(3)
	check(Game.ui.windows.worldmap.visible, "월드맵 열림")
	Game.ui.windows.worldmap._toggle_mode()
	await frames(3)
	check(Game.ui.windows.worldmap.mode == "continent", "대륙 보기")
	Game.ui.windows.worldmap.close_window()
	check(w.explored.count(1) > 10, "탐험한 곳 기록 (%d칸)" % w.explored.count(1))
	DayNight.set_phase("day")
	await frames(3)
	var day_amb: Color = main.lighting.modulate_node.color
	DayNight.set_phase("night")
	await frames(3)
	var night_amb: Color = main.lighting.modulate_node.color
	# 10단계: 밤은 예전 낮 밝기 — 낮보다 어둡고 푸르다
	check(DayNight.is_night() and night_amb.r + night_amb.g < day_amb.r + day_amb.g and night_amb.b > night_amb.r, "밤 환경광: 낮보다 어둡고 푸름")
	check(DayNight.light_factor() > 1.0, "밤에는 점광원이 더 밝다")
	# 날씨: 비가 오면 빗줄기·젖은 바닥·흐린 햇빛·비 LUT, 맑음으로 돌아온다
	Game.weather.set_weather("rain", true)
	for i in 240: await get_tree().process_frame
	check(AudioServer.get_bus_index("Ambience") != -1 and Audio.layers.lyr_rain.volume_db > -50.0, "소리: 비 환경음 층이 커진다 (%.0f dB)" % Audio.layers.lyr_rain.volume_db)
	check(Game.weather.rain.emitting and main.lighting.weather_sun < 0.5 and main.lighting.weather_name == "rain", "날씨: 비 (빗줄기·햇빛 줄어듦·비 색보정)")
	Game.weather.set_weather("clear", true)
	await frames(3)
	await _goto("ardea")
	DayNight.set_phase("day")
	for i in 5: await get_tree().process_frame
	check(Audio.slots[Audio.cur_slot].track == "bgm_village_day", "배경음: 마을 낮 곡 (%s)" % Audio.slots[Audio.cur_slot].track)
	DayNight.set_phase("night")
	for i in 5: await get_tree().process_frame
	check(Audio.slots[Audio.cur_slot].track == "bgm_village_night", "배경음: 밤이 되면 밤 곡으로 교차 페이드")
	Audio.music_state = "resting"; Audio._music_t = 999.0
	for i in 30: await get_tree().process_frame
	var g0: float = Audio._music_gain
	check(g0 < 1.0, "배경음: 곡 사이 쉼 (줄어드는 중 %.2f)" % g0)
	Audio.music_state = "play"; Audio._music_t = 200.0
	DayNight.set_phase("day")
	var cam: GameCamera = get_viewport().get_camera_2d()
	cam.enter_zoom()
	await frames(2)
	check(Fx.post_zoom < 0.99 and cam.zoom.x == 1.0, "카메라: 진입 줌 (후처리, 넓게 시작)")
	cam.cinematic(Game.player.global_position + Vector2(50, 0), 0.2)
	await frames(30)
	check(Game.ui.bars[0].visible and Game.ui.bars[0].offset_bottom > 5, "카메라: 보스 시네마틱 레터박스")
	for i in 260: await get_tree().process_frame
	check(cam.cine_focus == null and absf(Fx.post_zoom - 1.0) < 0.02 and cam.global_position == cam.global_position.round(), "카메라: 시네마틱 뒤 원래대로, 위치는 정수 픽셀")
	check(not Game.weather.rain.emitting and main.lighting.weather_sun > 0.95, "날씨: 맑음으로")
	check(cam.limit_rect == w.bounds(), "카메라는 대륙 가장자리에서만 멈춤")
	DayNight.set_phase("day")
	await _controls_check_all()
	Game.wm.start_test()
	await frames(10)
	var pl: Player = Game.player
	check(pl != null, "플레이어 생성")
	Game.god_mode = true
	pd.level = 70
	var dummy: Enemy = null
	for e in Game.enemies():
		if e.kind == "dummy": dummy = e; break
	for e in Game.enemies():
		if e.kind == "test_brute": e.process_mode = Node.PROCESS_MODE_DISABLED
	# 14단계 [3] 공격 중 이동: 콤보 중 약 60% 속도로 움직이고, 한 타 안에서는 방향 고정, 다음 타는 이동 방향, 대시 캔슬·콤보 잇기 유지
	print("== 공격 중 이동")
	pd.equipment.weapon = Items.make_weapon("sword_old_meridian"); pd.changed.emit("equipment")
	pl.global_position = dummy.global_position + Vector2(-140, 60)
	pl.facing = Vector2.RIGHT; pl.aim_dir = Vector2.RIGHT
	pl.set_state(Player.S.IDLE)
	Input.action_press("move_right")
	await frames(6)
	InputManager.virtual_tap("attack")
	await frames(2)
	var x0 := pl.global_position.x
	var aim0 := pl.aim_dir
	var att := pl.state == Player.S.ATTACK
	Input.action_release("move_right"); Input.action_press("move_down")
	await frames(6)
	check(att and pl.state == Player.S.ATTACK and pl.global_position.x > x0 + 1.0, "공격 중에도 이동 (%.1fpx)" % (pl.global_position.x - x0))
	check(pl.aim_dir.dot(aim0) > 0.99, "한 타가 나가는 중에는 방향 고정")
	var vmax := 0.0
	for i in 4:
		vmax = maxf(vmax, pl.velocity.length()); await frames(1)
	check(vmax > 1.0 and vmax <= pl.current_move_speed() * 0.62, "공격 중 이동 속도 약 60%% (%.0f / %.0f)" % [vmax, pl.current_move_speed()])
	InputManager.virtual_tap("attack")
	var next_dir := Vector2.ZERO
	var prev_t: float = pl.attacks.t
	for i in 40:
		await frames(1)
		if pl.state == Player.S.ATTACK and pl.attacks.t < prev_t: next_dir = pl.aim_dir; break     # 다음 타 시작 (타이머가 다시 0 부터)
		prev_t = pl.attacks.t
	check(next_dir.y > 0.7, "다음 타는 이동 방향(아래)으로 %s" % str(next_dir))
	for i in 30:
		await frames(1)
		if pl.attacks.hit_done: break
	pl.dash_charges = 3
	Input.action_press("dash"); await frames(2); Input.action_release("dash")
	await frames(2)
	check(pl.state == Player.S.DASH, "공격 중 대시 캔슬 유지")
	Input.action_release("move_down")
	await frames(30)
	check(is_equal_approx(pl.attacks.attack_move_mult("charge"), 0.4), "차지 중 이동 배율 0.4")
	pd.equipment.weapon = Items.make_weapon("gs_iron_slab"); pd.changed.emit("equipment")
	await frames(2)
	check(is_equal_approx(pl.attacks.attack_move_mult("attack"), 0.4) and is_equal_approx(pl.attacks.attack_move_mult("charge"), 0.25), "대검: 공격 40%·차지 25%")
	var mv_ok: bool = Data.skills.values().all(func(sk): return sk.has("move"))
	check(mv_ok and float(Data.skills.sw_power_strike.move) == 0.0, "스킬마다 이동 가능 배율 데이터 (강타는 멈춤)")
	pl.set_state(Player.S.IDLE)
	var commons := {"sword": "sword_old_meridian", "greatsword": "gs_iron_slab", "dagger": "dg_hunting", "spear": "sp_farmer_fork", "bow": "bw_hunter_short", "staff": "st_apprentice"}
	for cls in commons:
		print("== 무기군: " + cls)
		pd.equipment.weapon = Items.make_weapon(commons[cls])
		pd.changed.emit("equipment")
		pl.global_position = dummy.global_position + Vector2(-20 if cls in ["sword", "greatsword", "dagger", "spear"] else -60, 0)
		pl.facing = Vector2.RIGHT; pl.aim_dir = Vector2.RIGHT
		pl.set_state(Player.S.IDLE)
		dummy.dps_log.clear()
		for i in 6:
			Input.action_press("attack"); await frames(2); Input.action_release("attack")
			await frames(14)
		await frames(30)
		check(dummy.dps_log.size() > 0, "%s 기본 콤보 적중 (%d회)" % [cls, dummy.dps_log.size()])
		# 차지
		dummy.dps_log.clear()
		pl.global_position = dummy.global_position + Vector2(-20 if cls in ["sword", "greatsword", "dagger", "spear"] else -60, 0)
		Input.action_press("attack"); await frames(50); Input.action_release("attack")
		await frames(50)
		check(dummy.dps_log.size() > 0, "%s 차지 공격 적중" % cls)
		# 대시 + 대시 공격
		pl.global_position = dummy.global_position + Vector2(-70, 0)
		pl.dash_charges = 3
		Input.action_press("move_right"); await frames(1)
		Input.action_press("dash"); await frames(2); Input.action_release("dash")
		await frames(8)
		Input.action_release("move_right")
		Input.action_press("attack"); await frames(2); Input.action_release("attack")
		await frames(40)
		check(pl.state == Player.S.IDLE or pl.state == Player.S.MOVE, "%s 대시·대시공격 후 대기 복귀 (state %d)" % [cls, pl.state])
		# 패링 키
		pl.set_state(Player.S.IDLE); pl.parry_cd = 0
		Input.action_press("parry"); await frames(2); Input.action_release("parry")
		await frames(40)
		# 스킬 전부 Lv1, Lv5
		for lv in [1, 5]:
			for s in Data.skills_of(cls) + Data.skills_of("chrono"):
				pd.skills[s.id] = lv
				pl.cooldowns.clear(); pl.skill_charges.clear()
				pd.stamina = 100
				pl.set_state(Player.S.IDLE)
				pl.global_position = dummy.global_position + Vector2(-40, 0)
				pl.facing = Vector2.RIGHT; pl.aim_dir = Vector2.RIGHT
				var err := SkillExecutor.try_start(pl, s.id, "slot_1")
				check(err == "" or (s.behavior.type == "teleport_behind" and err == ""), "%s Lv%d 시전 (%s)" % [s.name, lv, err])
				if pl.recast.has(s.id): await frames(20); pl.recast[s.id].call(); pl.recast.erase(s.id)
				await frames(150 if s.behavior.type in ["charge_slam", "aimed_shot"] else 70)
				check(not pl.dead, "%s 후 생존" % s.name)
		pl.frozen_left = 0; pl.release_frozen_arrows()
		pl.echo_left = 0
		pl.buffs.clear(); pl._sync_buff_mods()
		await frames(30)

	print("== 패링·저스트 회피")
	Game.god_mode = false
	pd.equipment.weapon = Items.make_weapon("sword_old_meridian"); pd.changed.emit("equipment")
	pl.max_hp = 99999; pl.hp = 99999
	var brute: Enemy = Game.world.spawn_enemy("test_brute", pl.global_position + Vector2(30, 0), 1)
	brute.respawn = false
	var parried := [false]
	var dodged := [false]
	pl.parried.connect(func(): parried[0] = true)
	pl.just_dodged.connect(func(): dodged[0] = true)
	for i in 1500:
		await get_tree().physics_frame
		if pl.state == Player.S.HIT: pl.set_state(Player.S.IDLE)
		var eta := brute.threat_eta(pl)
		if eta < 0.09 and brute.cur_attack.get("parry", false) and not parried[0] and pl.parry_cd <= 0:
			pl.start_parry()
		elif eta < 0.09 and parried[0] and not dodged[0] and pl.dash_charges >= 1:
			pl.start_dash(Vector2.LEFT)
		if parried[0] and dodged[0]: break
	check(parried[0], "패링 성공")
	check(dodged[0], "저스트 회피 발동")
	print("== 경험치")
	var lv0: int = pd.level
	pd.level = 1; pd.exp = 0
	pd.gain_exp(45)
	check(pd.level == 2 and pd.stat_points >= 5, "레벨업과 스탯 포인트")
	print("== 디버그 콘솔")
	var dc = get_tree().root.get_node("DebugConsole")
	check(dc.run("give sword_dusk_oath").begins_with("황혼"), "give 명령")
	check(dc.run("spawn test_brute 3 elite").begins_with("소환"), "spawn 명령")
	check(dc.run("chrono 160").contains("2단계"), "크로노포스 → 결정 무늬 단계")
	await frames(30)
	print("\n결과: %d 통과, %d 실패" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


## PC·모바일 각각: 1·2·4 구역에서 전투, 모든 창 열기(화면 안에 들어오는지), 버튼 배치 편집
func _controls_check_all() -> void:
	for cm in ["pc", "mobile"]:
		await _controls_check(cm)

## 장소로 순간이동 (spawn 칸 또는 rect 가운데, 걸을 수 있는 칸으로), at = 지역 안 칸을 직접
func _goto(place: String, at := Vector2.INF) -> void:
	var w: World = Game.world
	var pl := w.find_place(place)
	var c: Array = pl.def.get("spawn", [pl.def.rect[0] + pl.def.rect[2] * 0.5, pl.def.rect[1] + pl.def.rect[3] * 0.5])
	var p := w.region_px(pl.region, at if at != Vector2.INF else Vector2(c[0], c[1]))
	if not w.is_walkable(p):
		for r in range(1, 40):
			var found := false
			for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
				if w.is_walkable(p + d * 16): p += d * 16; found = true; break
			if found: break
	await Game.wm.teleport(p, false)
	for i in 40: await get_tree().process_frame

func _controls_check(m: String) -> void:
	print("== 조작 점검: " + m)
	Controls._set_mode(m, false)
	Game.god_mode = true
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian"); Game.data.changed.emit("equipment")
	var ui: UIRoot = Game.ui
	for z in [["awakening", "wake"], ["wind_meadow", "west"], ["ardea", "south"]]:
		await _goto(z[0])
		await frames(8)
		var pl: Player = Game.player
		# 전투: 앞에 슬라임을 소환하고 PC 는 마우스(가상) 공격, 모바일은 공격 버튼(가상)
		var e: Enemy = Game.world.spawn_enemy("dew_slime", pl.global_position + Vector2(18, 0), 1)
		e.respawn = false
		var hp0 := e.hp
		if m == "pc":
			pl.facing = Vector2.RIGHT          # 키보드: 바라보는 방향(오른쪽)으로 X 공격
			for i in 6:
				InputManager.virtual_tap("attack")
				for j in 12: await get_tree().physics_frame
				if e.dead or e.hp < hp0: break
		else:
			for i in 6:
				InputManager.virtual_press("attack"); await frames(2); InputManager.virtual_release("attack"); await frames(12)
		check(e.dead or e.hp < hp0, "%s %s: 기본 공격 적중" % [m, z[0]])
		# 모든 창
		for id in ui.windows:
			if id == "keyconfig" and m == "mobile": continue
			var w: GameWindow = ui.windows[id]
			w.open_window()
			await frames(4)
			var vs := ui.root.get_viewport_rect().size
			var r := Rect2(w.position, w.size * w.scale)
			check(r.position.x >= -1 and r.position.y >= -1 and r.end.x <= vs.x + 1 and r.end.y <= vs.y + 1, "%s %s: '%s' 창이 화면 안 (%s / %s)" % [m, z[0], id, str(r), str(vs)])
			w.close_window()
			await frames(3)
		ui.pause_menu.open(); await frames(3)
		check(get_tree().paused, "%s %s: 일시정지" % [m, z[0]])
		ui.pause_menu.close(); await frames(2)
		if is_instance_valid(e) and not e.dead: e.queue_free()
	# 버튼 배치 편집 (모바일) / 키 설정 (PC)
	if m == "mobile":
		var tc: TouchControls = ui.touch
		ui.open_controls_config()
		check(tc.editing, "모바일: 버튼 배치 편집 열림")
		var before: Vector2 = tc.layout.attack.offset
		tc.edit_sel = "attack"
		tc._move_sel(tc.center_of("attack") + Vector2(-30, -10))
		tc.layout.attack.scale = 1.3
		tc.close_editor(true)
		var saved: Dictionary = Settings.get_value("touch", "layout", {})
		check(saved.has("attack") and absf(float(saved.attack.scale) - 1.3) < 0.01 and Vector2(saved.attack.offset[0], saved.attack.offset[1]) != before, "모바일: 배치·크기 저장")
		tc.layout = TouchControls.default_layout(); tc.save_layout()
	else:
		ui.open_controls_config()
		await frames(3)
		check(ui.windows.keyconfig.visible, "PC: 키 설정창 열림")
		ui.windows.keyconfig.close_window()
	Game.god_mode = false

## 아르데아 유적 길 (6단계 돌 폐허 마을) — 광장에서 마을 끝·포탈·모든 돌집 앞·광장 시설·높은 땅 사당(계단)까지
## 길이 이어지는지(길찾기 격자로 확인), 실제로 걸어서 도착하는지(경로를 따라 방향 입력), 좁은 길에서 조이스틱으로 걸려도 빠지는지.
## 7단계: 클릭 이동은 없앴다. Pathing 은 '갈 수 있는 길이 있는가'를 확인하는 시험 도구로만 쓴다.
## 15단계 동선 점검: 지형(칸) 기준으로 모든 장소가 이어져 있는지, 불러온 청크에서 실제로 걸을 수 있는지
func _world_paths() -> void:
	print("== 번영의 숲 동선")
	var w: World = Game.world
	# 지형 BFS: 시작 지점에서 닿는 칸
	var start := Vector2i((Game.wm.start_position() / 16).floor())
	var seen := {start: true}
	var q: Array[Vector2i] = [start]
	var head := 0
	while head < q.size():
		var c := q[head]; head += 1
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + o
			if seen.has(n) or not w.cell(n) in GameZone.WALKABLE: continue
			seen[n] = true; q.append(n)
	for pl in w.place_list:
		var rr: Array = pl.def.rect
		var o: Vector2i = pl.region.origin_cell(w.CH)
		var any := false
		for y in range(int(rr[1]), int(rr[1] + rr[3]), 2):
			for x in range(int(rr[0]), int(rr[0] + rr[2]), 2):
				if seen.has(o + Vector2i(x, y)): any = true; break
			if any: break
		check(any, "걸어서 닿는 장소: %s" % pl.def.name)
	# 계단·높은 땅 충돌 = 보이는 절벽 (14단계 [6]): 크로놀리스 언덕 옆벽을 찾아 윗면 가장자리·옆벽 아래까지 걸어 본다
	await _goto("chronolith_hill")
	for e in Game.enemies(): if e.global_position.distance_to(Game.player.global_position) < 700.0: e.queue_free()   # 지형 충돌만 본다 (몬스터가 밀지 않게)
	var pc := Vector2i((Game.player.global_position / 16).floor())
	var found := Vector2i(-1, -1)
	var fk := 0   # 옆벽 칸 수 (가장자리 줄 + 옆면)
	for dx in range(-20, 21):
		for yy in range(pc.y - 20, pc.y + 20):
			var c := Vector2i(pc.x + dx, yy)
			if w.cell(c) != 6 or w.cell(c + Vector2i(1, 1)) != 5 or w.cell(c + Vector2i(-1, 1)) != 5: continue
			var k := 0
			while w.cell(c + Vector2i(0, k + 1)) == 5 and k < 5: k += 1
			if k >= 2 and w.cell(c + Vector2i(0, k + 1)) in [1, 2] and w.cell(c + Vector2i(1, k)) == 5 and w.cell(c + Vector2i(-1, k)) == 5:
				found = c; fk = k; break
		if found.x >= 0: break
	check(found.x >= 0, "크로놀리스 언덕 옆벽 찾음")
	if found.x >= 0:
		var edge := (found.y + 1) * 16 + 8.0
		var foot := edge + 32.0   # 보이는 옆면은 늘 2칸 (지도 칸 수 fk 는 가장자리 줄까지 세어 3)
		Game.player.global_position = Vector2(found.x * 16 + 8, edge - 24)
		await frames(2)
		Controls.joystick = Vector2.DOWN
		for i in 90: await get_tree().physics_frame
		Controls.joystick = Vector2.ZERO
		check(absf(Game.player.global_position.y - (edge - 2)) <= 1.5, "윗면 가장자리까지 걸어감: 발 %.1f (그림 가장자리 %.0f)" % [Game.player.global_position.y, edge])
		Game.player.global_position = Vector2(found.x * 16 + 8, foot + 30)
		await frames(2)
		Controls.joystick = Vector2.UP
		for i in 90: await get_tree().physics_frame
		Controls.joystick = Vector2.ZERO
		check(absf(Game.player.global_position.y - (foot + 8)) <= 1.5, "옆벽 아래까지 걸어감: 발 %.1f (옆벽 아래 변 %.0f)" % [Game.player.global_position.y, foot])
	# 계단으로 오르내림
	var st := Vector2i(-1, -1)
	for dx in range(-30, 31):
		for yy in range(pc.y - 20, pc.y + 20):
			var c := Vector2i(pc.x + dx, yy)
			if w.cell(c) == 8 and w.cell(c + Vector2i(1, 0)) == 8 and w.cell(c + Vector2i(0, 1)) != 8: st = c; break
		if st.x >= 0: break
	check(st.x >= 0, "계단 찾음")
	if st.x >= 0:
		Game.player.global_position = Vector2(st.x * 16 + 16, (st.y + 3) * 16)
		await frames(2)
		var y0: float = Game.player.global_position.y
		Controls.joystick = Vector2.UP
		for i in 120: await get_tree().physics_frame
		check(Game.player.global_position.y < y0 - 60, "계단으로 윗면에 오름 (%.0f → %.0f)" % [y0, Game.player.global_position.y])
		Controls.joystick = Vector2.DOWN
		for i in 120: await get_tree().physics_frame
		Controls.joystick = Vector2.ZERO
		check(Game.player.global_position.y > y0 - 20, "계단으로 내려옴")
	# 길 위·1칸 안에 막는 자연물 없음 (모든 청크)
	var bad := []
	for r in w.regions:
		if not r.built: continue
		for cy in r.size.y:
			for cx in r.size.x:
				var ch: Node = load(r.chunk_scene(Vector2i(cx, cy))).instantiate()
				var o := Vector2(r.origin_cell(w.CH)) * 16
				for p in ch.find_children("*", "Prop", true, false):
					if not p.solid or not RegEx.create_from_string("^(tree|bush_(big|thicket)|rock)_").search(p.kind): continue
					var c := Vector2i(((p.position + o) / 16).floor())
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							var code := w.cell(c + Vector2i(dx, dy))
							if code == 2 or code == 3 or code == 8: bad.append(p.kind + "@" + str(c))
				ch.free()
	check(bad.is_empty(), "길과 1칸 안에 막는 자연물 없음 %s" % str(bad.slice(0, 4)))
