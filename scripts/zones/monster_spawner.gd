class_name MonsterSpawner
extends Node2D
## 몬스터 생성 지점 (청크 안). 15단계 오픈월드: 청크가 불러와질 때 만들고 해제될 때 지운다.
## 칸(slot)마다 상태를 World 에 기억한다 — 죽은 시각(재생성까지 기다림: 일반 world.json respawn.normal, 정예 respawn.elite)과 남은 HP.
## 예전 구역(GameZone)·시험 구역에서는 spawn_all 로 한 번에 만든다.

@export var monster_id := "dew_slime"
@export var count := 3
@export var radius := 64.0
@export var level_min := 1
@export var level_max := 1
@export var rank := "normal"
@export var spawner_id := ""

var slots := {}        # slot -> Enemy

func _ready() -> void:
	if Game.world is World: _spawn_due.call_deferred(Game.world, true)

func _zone() -> Node:
	return Game.world

func _pos(zone: Node, rng: RandomNumberGenerator) -> Vector2:
	for tries in 12:
		var cand := global_position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0, radius)
		if zone.is_walkable(cand): return cand
	return global_position

func _make(zone: Node, slot: int, rng: RandomNumberGenerator, hp_ratio := 1.0) -> Enemy:
	var e: Enemy = zone.spawn_enemy(monster_id, _pos(zone, rng), rng.randi_range(level_min, level_max), rank)
	e.respawn = false
	e.home = global_position
	e.home_radius = radius
	if hp_ratio < 1.0: e.hp = maxf(1.0, e.max_hp * hp_ratio)
	e.died.connect(_on_died.bind(slot, e))
	slots[slot] = e
	return e

## 예전 구역: 들어올 때 모두 만든다
func spawn_all(zone: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count: _make(zone, i, rng)

## 오픈월드: 죽은 지 재생성 시간이 지난 칸만 만든다. first = 청크를 막 불러왔을 때 (플레이어가 가까워도 만든다)
func _spawn_due(w: World, first := false) -> void:
	if not is_inside_tree(): return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var near: bool = Game.player != null and Game.player.global_position.distance_to(global_position) < radius + 150.0
	for i in count:
		if slots.has(i) and is_instance_valid(slots[i]): continue
		var st := w.spawner_slot(spawner_id, i)
		if st.has("dead_at"):
			var rt := w.respawn_time(rank)
			if rt < 0.0 or w.play_time - float(st.dead_at) < rt: continue
			if near: continue                    # 눈앞에서 갑자기 생기지 않게
		elif near and not first: continue
		_make(w, i, rng, float(st.get("hp", 1.0)))
		w.set_spawner_slot(spawner_id, i, {})

func respawn_due(w: World) -> void:
	_spawn_due(w)

func _on_died(_who, slot: int, e: Enemy) -> void:
	if Game.world is World:
		Game.world.set_spawner_slot(spawner_id, slot, {"dead_at": Game.world.play_time})
	slots.erase(slot)
	# 사라지는 연출(0.5초)이 끝나면 지운다
	get_tree().create_timer(1.2, false).timeout.connect(func(): if is_instance_valid(e): e.queue_free())

## 살아 있는 몬스터의 HP 를 기억한다 (저장·해제 전)
func store_state() -> void:
	if not (Game.world is World): return
	for i in slots:
		var e: Enemy = slots[i]
		if is_instance_valid(e) and not e.dead and e.hp < e.max_hp:
			Game.world.set_spawner_slot(spawner_id, i, {"hp": e.hp / e.max_hp})

## 청크가 해제될 때: 상태를 기억하고 몬스터를 지운다
func store_and_clear() -> void:
	store_state()
	for i in slots:
		var e = slots[i]
		if is_instance_valid(e): e.queue_free()
	slots.clear()

func _exit_tree() -> void:
	for i in slots:
		var e = slots[i]
		if is_instance_valid(e) and not e.is_queued_for_deletion(): e.queue_free()
