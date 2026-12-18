class_name Enemy
extends Combatant
## 테스트 몬스터와 허수아비. AI 상태: 배회 → 추적 → 예고 → 공격 → 후퇴(쉬기), 그로기.
## 예고는 바닥에 공격 범위(EnemyTelegraph): 주황 → 빨강으로 차오름, 진한 빨강 깜빡임 = 패링·가드 불가 (대시로만 피함).

enum A { IDLE, CHASE, TELEGRAPH, ATTACK, RECOVER, STAGGER }

var kind := "test_brute"
var def := {}
var ai := A.IDLE
var ai_t := 0.0
var cur_attack := {}
var attack_cd := 1.0
var spawn_pos := Vector2.ZERO
var sprite: Sprite2D
var respawn := true
var exp_given := false
var dps_log: Array = []      # 허수아비: [시각, 피해]
var label: Label
var move_speed := 50.0
var lunge_vel := Vector2.ZERO
var _attack_hit := false
var home := Vector2.ZERO
var home_radius := 80.0
var anim_row := 0
var anim_t := 0.0
var wander_to := Vector2.ZERO
var wander_t := 0.0
const SHEET_FRAMES := [4, 4, 2, 3, 1]     # idle, move, windup, attack, hit (tools/art/character.py)
var frame_h := 32.0                       # 15단계 5: 프레임 높이 (정예 48, 중간보스 64 — tools/art/monsters.py)
var summoned: Array = []                  # 소환한 졸개 (살아 있는 것만 센다)

static func create(kind_id: String, lv := -1, rank_id := "") -> Enemy:
	var e := Enemy.new()
	e.kind = kind_id
	e.def = Data.monsters[kind_id]
	e.level = lv if lv > 0 else int(e.def.level)
	e.rank = rank_id if rank_id != "" else e.def.get("rank", "normal")
	return e

func _ready() -> void:
	# 보스 등장 시네마틱 (카메라 줌 + 레터박스)
	if rank == "boss" and not Engine.is_editor_hint():
		var cam := get_viewport().get_camera_2d()
		if cam is GameCamera: cam.cinematic.call_deferred(global_position + Vector2(0, -16))
	team = "enemy"
	add_to_group("enemy")
	var tg := EnemyTelegraph.new()       # 바닥 공격 예고 (11단계 [4])
	tg.enemy = self
	add_child(tg)
	hurt_radius = float(def.get("radius", 7))
	move_speed = float(def.get("speed", 50))
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new(); sh.radius = hurt_radius - 1
	col.shape = sh
	col.position = Vector2(0, -3)
	add_child(col)
	collision_layer = 2
	collision_mask = 4 | 2
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var holder := Node2D.new()
	add_child(holder)
	sprite = Sprite2D.new()
	if def.has("sheet"):
		sprite.texture = SpriteFactory.sprite("enemies/" + def.sheet)
		sprite.hframes = 4
		sprite.vframes = 5
		frame_h = sprite.texture.get_height() / 5.0
	else:
		sprite.texture = SpriteFactory.enemy_texture(kind)
	sprite.offset = Vector2(0, -roundf(frame_h * 0.5))
	sprite.use_parent_material = true
	holder.add_child(sprite)
	setup_visual(holder)
	if def.get("immovable", false):
		superarmor = 999
	spawn_pos = global_position
	Game.data.flags["seen_" + kind] = true
	if home == Vector2.ZERO: home = global_position
	wander_to = global_position
	recalc_stats()
	hp = max_hp
	facing = Vector2.DOWN
	if def.get("infinite", false):
		label = Label.new()
		label.add_theme_font_size_override("font_size", 9)
		label.add_theme_font_override("font", load("res://assets/fonts/Galmuri9.ttf"))
		label.position = Vector2(-30, -44)
		label.size = Vector2(60, 10)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 3)
		add_child(label)

func recalc_stats() -> void:
	var m: Dictionary = Data.balance.monster
	var r: Dictionary = m.rank.get(rank, {"hp": 1, "atk": 1})
	max_hp = round(float(m.hp_base) * pow(float(m.hp_growth), level - 1) * float(r.hp) * float(def.get("hp_mult", 1)))
	defense_value = level * float(m.def_per_level)
	groggy_max = 0.0
	if rank != "normal": groggy_max = float(def.get("groggy", {"elite": 100.0, "midboss": 160.0, "boss": 220.0}.get(rank, 100.0)))   # GDD 값이 있으면 그것 (미코라 120)

func attack_power() -> float:
	var m: Dictionary = Data.balance.monster
	var r: Dictionary = m.rank.get(rank, {"hp": 1, "atk": 1})
	return float(m.atk_base) * pow(float(m.atk_growth), level - 1) * float(r.atk) * float(def.get("atk_mult", 1))

func display_name() -> String:
	var n: String = def.get("name", kind)
	if rank == "elite": n = "[정예] " + n
	elif rank == "midboss": n = "[중간보스] " + n
	elif rank == "boss": n = "[보스] " + n
	return n

func hittable() -> bool:
	return not dead

# ---------- 매 프레임 ----------
func _physics_process(delta: float) -> void:
	var dt := Clock.dt(delta)
	if dt <= 0: return
	if dead: return
	common_update(dt)
	if def.get("infinite", false):
		_dummy_update()
		return
	if statuses.disabled() or Clock.time_stopped:
		if ai in [A.TELEGRAPH, A.ATTACK]: _set_ai(A.RECOVER)
		velocity = Vector2.ZERO
		sprite.modulate = Color(0.8, 0.95, 1.0) if statuses.has("time_stop") or statuses.has("freeze") else Color.WHITE
		return
	sprite.modulate = Color.WHITE
	var tm := time_mult()
	var sdt := dt * tm
	ai_t += sdt
	attack_cd -= sdt
	var pl: Player = Game.player
	match ai:
		A.IDLE:
			_wander(sdt, tm)
			if pl and not pl.dead and pl.global_position.distance_to(global_position) < float(def.get("aggro", Data.bal("enemy.aggro_range", 120))) and _in_leash(pl.global_position): _set_ai(A.CHASE)
		A.CHASE:
			if pl == null or pl.dead or not _in_leash(pl.global_position):
				_set_ai(A.IDLE); wander_to = home; return
			var to := pl.global_position - global_position
			facing = to.normalized()
			_choose_attack(to.length())
			if ai != A.CHASE: return
			var want := 0.0 if to.length() < 22 else move_speed
			var dir := facing
			match def.get("ai", ""):
				"slime":   # 통통 튀어오다 멈추기
					want *= 1.0 if fmod(ai_t, 0.9) < 0.45 else 0.0
				"rabbit":  # 도망다니다 거리가 벌어지면 돌진 준비
					if to.length() < 56 and attack_cd > 0: dir = -facing
					elif to.length() < 46: want = 0.0
				"ranged":  # 15단계 5 깜빡불: 거리를 두고 쏜다 (가까우면 물러남)
					var keep := float(def.get("keep_distance", 70))
					if to.length() < keep * 0.8: dir = -facing
					elif to.length() < keep: want = 0.0
				"still":   # 시들꽃: 제자리
					want = 0.0
			if statuses.no_move(): want = 0
			velocity = dir * want * tm
			move_and_slide()
		A.TELEGRAPH:
			velocity = Vector2.ZERO
			if pl and cur_attack.get("track", true): facing = (pl.global_position - global_position).normalized()
			if ai_t >= float(cur_attack.telegraph): _begin_attack()
		A.ATTACK:
			_update_attack(sdt)
		A.RECOVER:
			velocity = Vector2.ZERO
			if ai_t >= 0.45: _set_ai(A.CHASE)
	sprite.flip_h = facing.x < 0
	_animate(dt)
	queue_redraw()

func _animate(dt: float) -> void:
	if not def.has("sheet"): return
	var row := 0
	match ai:
		A.TELEGRAPH: row = 2
		A.ATTACK: row = 3
		_: row = 1 if velocity.length() > 2 else 0
	if flash_frames > 0 or statuses.has("stagger"): row = 4
	if row != anim_row:
		anim_row = row; anim_t = 0.0
	anim_t += dt * (10.0 if row != 0 else 5.0)
	var n: int = SHEET_FRAMES[row]
	var f := int(anim_t) % n if row in [0, 1] else mini(int(anim_t), n - 1)
	sprite.frame = row * 4 + f

func _in_leash(p: Vector2) -> bool:
	return home.distance_to(p) < home_radius * 2.5 + 80 or def.get("immovable", false) or home == Vector2.ZERO

## 플레이어가 없을 때 집 근처를 느리게 거닌다
func _wander(dt: float, tm: float) -> void:
	wander_t -= dt
	if wander_t <= 0 or global_position.distance_to(wander_to) < 4:
		wander_t = randf_range(1.5, 3.5)
		wander_to = home + Vector2.from_angle(randf() * TAU) * randf_range(0, home_radius * 0.6)
	var d := wander_to - global_position
	var sp := move_speed * 0.35 * tm
	if def.get("ai", "") == "slime" and fmod(ai_t, 1.2) > 0.5: sp = 0.0
	velocity = d.normalized() * sp if d.length() > 4 else Vector2.ZERO
	if velocity.length() > 1: facing = velocity.normalized()
	move_and_slide()

## 공격 판정 모양 (11단계 [4]: 판정과 바닥 예고가 같은 값을 쓴다, data/balance.json enemy.attack_shape)
## reach·radius(부채꼴 반지름)·arc_deg·lunge(밀려 나가는 속도)·active(판정 시간)·travel(밀려 나가는 거리), 투사체는 speed·length·width
func attack_geom(a: Dictionary) -> Dictionary:
	var c: Dictionary = Data.bal("enemy.attack_shape")
	var id: String = a.get("id", "")
	var reach := float(c.reach.get(id, c.reach.default))
	var lunge := float(a.get("lunge", c.lunge_speed.get(id, c.lunge_speed.default)))
	var active := float(a.get("dash_time", c.active_time))
	var g := {"reach": reach, "radius": reach + float(c.pad), "arc_deg": float(c.arc_deg.get(id, c.arc_deg.default)),
		"lunge": lunge, "active": active, "travel": lunge * active}
	if a.get("projectile", false):
		g.speed = float(c.projectile_speed)
		g.length = float(a.get("range", 100)) * float(c.projectile_range_mult)
		g.width = float(c.projectile_radius) * 2.0
	return g

func _set_ai(s: int) -> void:
	ai = s
	ai_t = 0.0

func _choose_attack(dist: float) -> void:
	if attack_cd > 0: return
	var choices := []
	var total := 0.0
	for a in def.get("attacks", []):
		if dist <= float(a.range) + 6:
			choices.append(a); total += float(a.get("weight", 1))
	if choices.is_empty(): return
	var r := randf() * total
	for a in choices:
		r -= float(a.get("weight", 1))
		if r <= 0:
			cur_attack = a; break
	_set_ai(A.TELEGRAPH)

## 저스트 회피 판정용: 지금 준비 중인 공격이 target 에게 닿기까지 남은 시간
func threat_eta(target: Node) -> float:
	if ai != A.TELEGRAPH or cur_attack.get("projectile", false): return INF
	if target.global_position.distance_to(global_position) > float(cur_attack.range) + 12: return INF
	return (float(cur_attack.telegraph) - ai_t) / maxf(0.05, time_mult() * Clock.world_slow) + 0.06

func _begin_attack() -> void:
	_set_ai(A.ATTACK)
	_attack_hit = false
	var cd: Array = def.get("attack_cooldown", [1.0, 1.5])
	attack_cd = randf_range(float(cd[0]), float(cd[1]))
	if cur_attack.has("summon"):
		_summon(cur_attack.summon)
		return
	if cur_attack.get("projectile", false):
		var dir := facing
		var maker := func():
			var h := HitInfo.make(self, float(cur_attack.damage), "enemy")
			h.knockback = 30
			return h
		var g := attack_geom(cur_attack)
		var pr := Projectile.spawn(Game.world.entities, global_position + Vector2(0, -12), dir, float(g.speed), float(g.length), maker,
			{"team": "enemy", "visual": "enemy_bolt", "color": Color(0.9, 0.5, 1.0), "radius": float(g.width) * 0.5})
		pr.add_to_group("enemy_projectile")
	else:
		lunge_vel = facing * float(attack_geom(cur_attack).lunge)

## 15단계 5: 졸개 부르기 {"monster", "count", "max"} — 정예 회색 갈기(늑대), 미코라(포자 버섯). 졸개는 재생성하지 않는다
func _summon(sm: Dictionary) -> void:
	summoned = summoned.filter(func(e): return is_instance_valid(e) and not e.dead)
	var n := mini(int(sm.get("count", 2)), int(sm.get("max", 4)) - summoned.size())
	for i in n:
		var p := global_position + Vector2.from_angle(TAU * i / maxf(1.0, n) + randf()) * float(sm.get("radius", 28))
		if Game.world and not Game.world.is_walkable(p): p = global_position
		var e: Enemy = Game.world.spawn_enemy(sm.monster, p, maxi(1, level - int(sm.get("level_minus", 1))), "normal")
		e.respawn = false
		e.home = home; e.home_radius = home_radius
		e.call_deferred("_set_ai", A.CHASE)
		summoned.append(e)
		Fx.burst(p + Vector2(0, -8), Color(0.7, 0.9, 1.0), 10, 40, 0.5)

func _update_attack(dt: float) -> void:
	if cur_attack.has("summon"):
		if ai_t > 0.4: _set_ai(A.RECOVER)
		return
	if cur_attack.get("projectile", false):
		if ai_t > 0.3: _set_ai(A.RECOVER)
		return
	var g := attack_geom(cur_attack)
	var active_end := float(g.active)
	if ai_t <= active_end:
		move_and_collide(lunge_vel * dt)
		if not _attack_hit:
			var pl: Player = Game.player
			var reach := float(g.reach)
			var shape := Combat.arc(global_position + Vector2(0, -6), float(g.radius), facing.angle(), float(g.arc_deg))
			Fx.debug_shape(shape, Color(1, 0.2, 0.2))
			if pl and not pl.dead and Combat.overlaps(shape, pl.global_position + pl.hurt_offset(), pl.hurt_radius):
				_attack_hit = true
				var h := HitInfo.make(self, float(cur_attack.damage), "enemy")
				h.dir = facing
				h.can_parry = bool(cur_attack.get("parry", false))
				h.unblockable = bool(cur_attack.get("unblockable", false))
				h.knockback = 40 if not h.unblockable else 90
				pl.take_hit(h)
			if cur_attack.id == "heavy" and ai_t < dt * 1.5:
				Fx.swoosh(global_position + Vector2(0, -6), reach, facing.angle() - 1.7, facing.angle() + 1.7, Color(1, 0.3, 0.3), 4, 0.2)
			elif ai_t < dt * 1.5:
				Fx.swoosh(global_position + Vector2(0, -6), reach, facing.angle() - 1.0, facing.angle() + 1.0, Color(1, 0.9, 0.8), 3, 0.15)
	elif ai_t > active_end + 0.35:
		_set_ai(A.RECOVER)

func on_parried() -> void:
	_set_ai(A.STAGGER)
	ai = A.RECOVER
	ai_t = -0.6

func _on_stagger(_hit: HitInfo) -> void:
	if ai == A.TELEGRAPH and not is_boss() and rank == "normal":
		_set_ai(A.RECOVER)   # 일반 몬스터는 맞으면 공격 준비가 끊긴다

# ---------- 허수아비 ----------
func _dummy_update() -> void:
	hp = max_hp
	knock_vel = Vector2.ZERO
	var now := Clock.game_time
	dps_log = dps_log.filter(func(e): return now - e[0] <= 5.0)
	var total := 0.0
	for e in dps_log: total += e[1]
	var span := 5.0
	if not dps_log.is_empty(): span = clampf(now - dps_log[0][0], 1.0, 5.0)
	if label: label.text = "DPS %d" % int(total / span) if total > 0 else "허수아비 Lv%d" % level

func _apply_damage(dmg: float, hit: HitInfo, crit: bool) -> void:
	if def.get("infinite", false):
		dps_log.append([Clock.game_time, dmg])
		hp = max_hp + dmg   # 죽지 않게
	super._apply_damage(dmg, hit, crit)
	if not def.get("infinite", false) and not dead and ai == A.IDLE: _set_ai(A.CHASE)

func _die(hit: HitInfo) -> void:
	super._die(hit)
	collision_layer = 0
	Fx.burst(global_position + Vector2(0, -10), Color(0.8, 0.95, 1.0), 26, 70, 0.9)   # 빛 가루
	Fx.glow(global_position + Vector2(0, -10), 18, Color(0.8, 0.95, 1.0), 0.4)
	if not exp_given:
		exp_given = true
		var e := PlayerData.monster_exp(level, rank, Game.data.level)
		Game.data.gain_exp(e, true)
		Fx.text(global_position + Vector2(0, -26), "+%d EXP" % int(e), Color(0.7, 1.0, 0.7))
		LootDrop.roll_drops(self)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): visible = false)
	if respawn:
		get_tree().create_timer(4.0, false).timeout.connect(_respawn)

func _respawn() -> void:
	if not is_inside_tree(): return
	dead = false
	exp_given = false
	statuses.clear()
	groggy_value = 0
	global_position = spawn_pos
	recalc_stats()
	hp = max_hp
	modulate.a = 1.0
	visible = true
	collision_layer = 2
	_set_ai(A.IDLE)
	Fx.burst(global_position + Vector2(0, -10), Color(0.7, 0.5, 1.0), 16, 50, 0.6)

func _draw() -> void:
	if dead: return
	# 예고 표시는 바닥 층의 EnemyTelegraph 가 그린다 (11단계 [4])
	# 그림자
	draw_set_transform(Vector2(0, -1), 0, Vector2(1, 0.35))
	Ortho.disc(self, Vector2.ZERO, hurt_radius, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	# 머리 위 작은 HP 바 (일반·정예)
	if not def.get("infinite", false) and (hp < max_hp or rank != "normal") and not is_boss():
		var w := 20.0 if rank == "normal" else 28.0
		var y := -frame_h - 4.0 - air_height
		draw_rect(Rect2(-w / 2 - 1, y - 1, w + 2, 4), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w / 2, y, w * hp / max_hp, 2), Color(0.9, 0.25, 0.25))
		if groggy_max > 0:
			draw_rect(Rect2(-w / 2, y + 3, w * groggy_value / groggy_max, 1), Color(1, 0.85, 0.2))
	# 상태 아이콘 (작은 점)
	var i := 0
	for s in statuses.icons():
		draw_rect(Rect2(-12 + i * 5, -44 - air_height, 4, 4), Color(Data.statuses[s.id].color))
		i += 1
