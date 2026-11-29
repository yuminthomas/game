class_name MonsterSpawner
extends Node2D
## 몬스터 생성 지점. 구역에 들어올 때마다 다시 만든다 (GDD 10-2). 정예는 5분 쿨타임.

@export var monster_id := "dew_slime"
@export var count := 3
@export var radius := 64.0
@export var level_min := 1
@export var level_max := 1
@export var rank := "normal"
@export var spawner_id := ""

func spawn_all(zone: Node) -> void:
	if rank != "normal" and Game.zones and not Game.zones.elite_ready(spawner_id): return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count:
		var pos := global_position
		for tries in 12:
			var cand := global_position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0, radius)
			if zone.is_walkable(cand):
				pos = cand; break
		var e: Enemy = zone.spawn_enemy(monster_id, pos, rng.randi_range(level_min, level_max), rank)
		e.respawn = false
		e.home = global_position
		e.home_radius = radius
		if rank != "normal": e.died.connect(func(_w): if Game.zones: Game.zones.mark_elite_dead(spawner_id))
