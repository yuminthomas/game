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

	print("== 게임 실행")
	Game.data.flags["prologue_done"] = true
	Controls._set_mode("mobile", false)   # 머리 없는 실행엔 커서가 없으므로 '가까운 적 자동 조준' 으로 전투 시험
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(10)
	print("== 구역")
	check(Game.zones.current_id == "awakening", "시작 구역: 깨어난 풀밭")
	check(Game.world is GameZone and Game.world.entities.get_child_count() > 100, "구역 오브젝트 배치 (%d)" % Game.world.entities.get_child_count())
	var portal: Portal = Game.world.find_portal("east")
	check(portal != null, "빛의 통로 있음")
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
	await Game.zones.travel("wind_meadow", "west")
	await frames(5)
	check(Game.zones.current_id == "wind_meadow", "포탈로 바람 초원 이동")
	var slimes: Array = Game.enemies().filter(func(e): return e.kind == "dew_slime")
	var rabbits: Array = Game.enemies().filter(func(e): return e.kind == "thorn_rabbit")
	check(slimes.size() >= 10 and rabbits.size() >= 5, "몬스터 생성 (슬라임 %d, 토끼 %d)" % [slimes.size(), rabbits.size()])
	var sp_pos: Vector2 = Game.world.find_portal("west").spawn_position()
	check(Game.player.global_position.distance_to(sp_pos) < 12 and Game.world.is_walkable(sp_pos), "들어온 포탈 앞에 섬 (거리 %.1f)" % Game.player.global_position.distance_to(sp_pos))
	var chest: TreasureChest = Game.world.find_children("*", "TreasureChest", true, false)[0]
	chest.interact(Game.player)
	await frames(2)
	check(chest.opened() and get_tree().get_nodes_in_group("loot").any(func(l): return l.book_key != ""), "스킬서 상자 열림")
	print("== 바라보는 방향 공격 (±30° 보정)")
	var near_slime: Enemy = null
	for e in Game.enemies():
		if e.kind == "dew_slime" and (near_slime == null or e.global_position.distance_to(Game.player.global_position) < near_slime.global_position.distance_to(Game.player.global_position)): near_slime = e
	Game.god_mode = true
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian"); Game.data.changed.emit("equipment")
	Controls._set_mode("pc", false)
	# 적은 오른쪽에서 20° 위에, 캐릭터는 오른쪽을 바라봄 → 보정으로 맞아야 한다
	Game.player.global_position = near_slime.global_position - Vector2.from_angle(deg_to_rad(-20)) * 20
	Game.player.facing = Vector2.RIGHT
	await frames(3)
	var hp0: float = near_slime.hp
	for i in 6:
		InputManager.virtual_tap("attack")
		for j in 12: await get_tree().physics_frame
		if near_slime.dead or near_slime.hp < hp0: break
	check(near_slime.dead or near_slime.hp < hp0, "X 공격이 바라보는 방향 ±30° 안의 적에게 맞음")
	Controls._set_mode("mobile", false)
	Game.god_mode = false
	await Game.zones.travel("ardea", "south")
	await frames(5)
	check(Game.zones.current_id == "ardea" and Game.enemies().is_empty(), "아르데아 유적 (안전 구역)")
	await _village_paths()
	var lantern: RestLantern = Game.world.find_children("*", "RestLantern", true, false)[0]
	Game.player.hp = 10
	lantern.interact(Game.player)
	check(Game.player.hp == Game.player.max_hp and lantern.is_lit() and Game.data.respawn.zone == "ardea", "쉼터 등불: 회복·부활 지점")
	await Game.zones.travel("wind_meadow", "north")
	await frames(5)
	check(Game.enemies().filter(func(e): return e.kind == "dew_slime").size() >= 10, "재입장 시 몬스터 재생성")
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
	check(Game.zones.current_id == "ardea" and not Game.player.dead and not Transition.covered, "죽으면 마지막 쉼터에서 부활 (빛이 걷히며)")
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
	# 배경음: 구역·시간대 곡, 밤 곡으로 교차 페이드, 쉼(음악 없이 환경음만)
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
	# 카메라: 구역 진입 줌인, 시네마틱 레터박스
	var cam: GameCamera = get_viewport().get_camera_2d()
	cam.enter_zoom()
	await frames(2)
	check(Fx.post_zoom < 0.99 and cam.zoom.x == 1.0, "카메라: 구역 진입 줌 (후처리, 넓게 시작)")
	cam.cinematic(Game.player.global_position + Vector2(50, 0), 0.2)
	await frames(30)
	check(Game.ui.bars[0].visible and Game.ui.bars[0].offset_bottom > 5, "카메라: 보스 시네마틱 레터박스")
	for i in 260: await get_tree().process_frame
	check(cam.cine_focus == null and absf(Fx.post_zoom - 1.0) < 0.02 and cam.global_position == cam.global_position.round(), "카메라: 시네마틱 뒤 원래대로, 위치는 정수 픽셀")
	check(not Game.weather.rain.emitting and main.lighting.weather_sun > 0.95, "날씨: 맑음으로")
	DayNight.set_phase("day")
	Game.zones.start("test")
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
	for cm in ["pc", "mobile"]:
		await _controls_check(cm)
	print("\n결과: %d 통과, %d 실패" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


## PC·모바일 각각: 1·2·4 구역에서 전투, 모든 창 열기(화면 안에 들어오는지), 버튼 배치 편집
func _controls_check(m: String) -> void:
	print("== 조작 점검: " + m)
	Controls._set_mode(m, false)
	Game.god_mode = true
	Game.data.equipment.weapon = Items.make_weapon("sword_old_meridian"); Game.data.changed.emit("equipment")
	var ui: UIRoot = Game.ui
	for z in [["awakening", "wake"], ["wind_meadow", "west"], ["ardea", "south"]]:
		Game.zones.start(z[0], z[1])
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
func _village_paths() -> void:
	print("== 아르데아 유적 길")
	var z: GameZone = Game.world
	var pathing := Pathing.new()
	pathing.build(z, z.bounds())
	var plaza := Vector2(50, 44.5) * 16
	var goals := {"북쪽 끝": Vector2(50, 3), "서쪽 출구": Vector2(2, 40), "동쪽 끝": Vector2(97, 40), "남쪽 포탈": Vector2(50, 80),
		"사당(계단 위)": Vector2(68, 10.5), "북서 밭": Vector2(33, 10), "동쪽 밭": Vector2(89, 50), "서쪽 밭": Vector2(10, 51),
		"그네": Vector2(16, 67.5), "돌 식탁": Vector2(31, 48.5), "빨랫줄": Vector2(87, 27)}
	for n in ["RestLantern", "Workbench", "Storage"]:
		var node: Node2D = z.find_child(n, true, false)
		goals[n] = node.global_position / 16 + Vector2(0, 1.5)
	for k in goals:
		var to: Vector2 = goals[k] * 16
		var path := pathing.find(plaza, to)
		var ok := not path.is_empty() and path[path.size() - 1].distance_to(to) < 20
		check(ok, "광장 → %s 길 있음" % k)
	# 모든 건물 앞 (12단계 [5]: 덜 파괴된 큰 건물 v_*)
	var doors := 0
	var door_ok := 0
	for p in z.find_children("*", "Prop", true, false):
		if not p.kind.begins_with("v_"): continue
		doors += 1
		var to: Vector2 = p.global_position + Vector2(0, 14)
		var path := pathing.find(plaza, to)
		if not path.is_empty() and path[path.size() - 1].distance_to(to) < 20: door_ok += 1
		else: print("   건물 앞 길 없음: ", p.kind, " ", p.global_position / 16)
	check(doors >= 12 and door_ok == doors, "아르데아 건물 %d채 (12채 이상), 앞까지 모두 길 있음 (%d/%d)" % [doors, door_ok, doors])
	# 10단계 [4]: 큰 그림 뒤로 가도 투명해지지 않는다
	var house: Prop = null
	for p in z.find_children("*", "Prop", true, false):
		if p.kind == "v_hall" and house == null: house = p
	Game.player.global_position = house.global_position + Vector2(0, -24)
	for i in 40: await frames(1)
	check(house.sprite.modulate.a > 0.99, "큰 홀 뒤: 투명해지지 않음 (%.2f)" % house.sprite.modulate.a)
	Game.player.global_position = plaza
	# 실제로 걸어가기: 찾은 경로를 따라 방향 입력(조이스틱 값)을 준다 — 키보드로 길을 따라 걷는 것과 같다
	for k in ["남쪽 포탈", "서쪽 출구", "북쪽 끝", "동쪽 끝", "사당(계단 위)"]:
		Game.player.global_position = plaza
		await frames(2)
		var route := pathing.find(plaza, goals[k] * 16)
		var reached := false
		for i in 1500:
			await get_tree().physics_frame
			while not route.is_empty() and Game.player.global_position.distance_to(route[0]) < 4.0: route.remove_at(0)
			if Game.player.global_position.distance_to(goals[k] * 16) < 14: reached = true; break
			if route.is_empty(): break
			Controls.joystick = (route[0] - Game.player.global_position).normalized()
		Controls.joystick = Vector2.ZERO
		check(reached, "광장에서 %s 까지 걸어서 도착 (지금 %s)" % [k, str((Game.player.global_position / 16).round())])
	# 길 위·1칸 안에 나무·덤불·바위가 막고 있지 않다 (세 구역 모두)
	for zid in ["awakening", "wind_meadow", "ardea"]:
		var sc: GameZone = load("res://scenes/zones/%s.tscn" % zid).instantiate()
		var bad := []
		for p in sc.find_children("*", "Prop", true, false):
			if not p.solid or not RegEx.create_from_string("^(tree|bush_(big|thicket)|rock)_").search(p.kind): continue
			var c := Vector2i((p.position / 16).floor())
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var code := sc.cell(c + Vector2i(dx, dy))
					if code == 2 or code == 3 or code == 8: bad.append(p.kind + "@" + str(c))
		sc.free()
		check(bad.is_empty(), "%s: 길과 1칸 안에 막는 자연물 없음 %s" % [zid, str(bad.slice(0, 4))])
	# 모바일 조이스틱: 살짝 비스듬히 밀어도 계단 가장자리·아치 기둥에 걸리지 않고 빠져나간다
	var mode0: String = Controls.mode
	Controls._set_mode("mobile", false)
	for t in [[Vector2(65.5, 21), Vector2(0.25, -1), "y", 14.5], [Vector2(65.5, 21), Vector2(-0.25, -1), "y", 14.5],
			[Vector2(50.5, 31), Vector2(0.25, -1), "y", 21.0], [Vector2(40, 40), Vector2(-1, 0.2), "x_lt", 22.0]]:
		Game.player.global_position = t[0] * 16
		await frames(2)
		Controls.joystick = t[1].normalized()
		for i in 200: await get_tree().physics_frame
		Controls.joystick = Vector2.ZERO
		var pos: Vector2 = Game.player.global_position / 16
		var passed: bool = (pos.y < t[3] if t[1].y < 0 else pos.y > t[3]) if t[2] == "y" else (pos.x < t[3] if t[2] == "x_lt" else pos.x > t[3])
		check(passed, "모바일 조이스틱: 길 %s 에서 막힘 없이 통과 (지금 %s)" % [str(t[0]), str(pos.round())])
	Controls._set_mode(mode0, false)
	# 14단계 [6] 단차 충돌 = 보이는 절벽: 윗면에서 아래로 걸으면 윗면 가장자리(그림)에서, 아래에서 위로 걸으면 옆벽 아래 변에서 멈춘다
	# (예전엔 칸 단위로 막아 양쪽에 8px 보이지 않는 벽). 캐릭터 충돌 원 반지름 5·중심 -3 → 발 위치 = 경계 -2 / +8
	var zt: GameZone = Game.zones.current
	var sx := 72
	var ry := -1
	for yy in range(2, 30):
		if zt.cell(Vector2i(sx, yy)) == 6 and zt.cell(Vector2i(sx, yy + 1)) == 5: ry = yy + 1; break
	check(ry > 0, "아르데아 사당 높은 땅의 옆벽 칸 찾음 (열 %d)" % sx)
	if ry > 0:
		var edge := ry * 16 + 8.0          # 윗면 그림 아래 변 (= 옆벽 위 변)
		var foot := edge + 32.0            # 옆벽 아래 변 (높이 2칸 = 32px)
		Game.player.global_position = Vector2(sx * 16 + 8, edge - 24)
		await frames(2)
		Controls.joystick = Vector2.DOWN
		for i in 90: await get_tree().physics_frame
		Controls.joystick = Vector2.ZERO
		var y_top: float = Game.player.global_position.y
		check(absf(y_top - (edge - 2)) <= 1.5, "윗면 가장자리까지 걸어감: 발 %.1f (그림 가장자리 %.0f)" % [y_top, edge])
		Game.player.global_position = Vector2(sx * 16 + 8, foot + 30)
		await frames(2)
		Controls.joystick = Vector2.UP
		for i in 90: await get_tree().physics_frame
		Controls.joystick = Vector2.ZERO
		var y_bot: float = Game.player.global_position.y
		check(absf(y_bot - (foot + 8)) <= 1.5, "옆벽 아래까지 걸어감: 발 %.1f (옆벽 아래 변 %.0f)" % [y_bot, foot])
		# 계단으로 실제로 오르내림 (사당 계단 64~66열)
		Game.player.global_position = Vector2(65.5 * 16, foot + 30)
		await frames(2)
		Controls.joystick = Vector2.UP
		for i in 120: await get_tree().physics_frame
		check(Game.player.global_position.y < edge - 16, "계단으로 윗면에 오름 (발 %.0f)" % Game.player.global_position.y)
		Controls.joystick = Vector2.DOWN
		for i in 120: await get_tree().physics_frame
		Controls.joystick = Vector2.ZERO
		check(Game.player.global_position.y > foot + 16, "계단으로 내려옴 (발 %.0f)" % Game.player.global_position.y)
