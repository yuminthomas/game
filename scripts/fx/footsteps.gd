class_name Footsteps
extends Node
## 발걸음 입자: 걸은 거리가 일정해지면 바닥(흙·돌·풀·들풀) 색 먼지·풀잎을 조금 튀긴다. 물은 Wading 이 맡는다.
## 값은 data/graphics.json footsteps, 끄기는 설정 fx_footsteps. 발소리도 여기서 낸다 (Audio.footstep).

var host: Node2D
var _acc := 0.0
var _last := Vector2.ZERO

func _ready() -> void:
	host = get_parent()
	_last = host.global_position

func _process(_delta: float) -> void:
	var p := host.global_position
	var d := p.distance_to(_last)
	_last = p
	if d > 20.0 or d < 0.05: return             # 순간이동·제자리
	_acc += d
	var cfg: Dictionary = Data.raw.graphics.footsteps
	if _acc < float(cfg.every): return
	_acc = 0.0
	var z = Game.world
	if not (z is GameZone): return
	var wd = host.get_node_or_null("Wading")
	if wd and wd.depth > 0.5: return
	var code: int = z.cell(Vector2i(floor(p.x / 16), floor(p.y / 16)))
	var kind := ""
	match code:
		2: kind = "dirt"
		3, 8: kind = "stone"
		6: kind = "grass"
		1:
			var m = z.get_node_or_null("Meadow")
			kind = "meadow" if (m and m.get_cell_source_id(Vector2i(floor(p.x / 16), floor(p.y / 16))) != -1) else "grass"
	if kind == "": return
	if Audio.has_method("footstep"): Audio.footstep(kind, p)
	if not Gfx.on("footsteps"): return
	var c: Array = cfg[kind]
	var col := Color(c[0], c[1], c[2], 0.85)
	Fx.burst(p + Vector2(randf_range(-2, 2), -1), col, 3 if kind != "stone" else 2, 22.0 if kind in ["dirt", "stone"] else 30.0, 0.35, 1.0)
