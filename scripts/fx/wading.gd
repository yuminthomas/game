class_name Wading
extends Node2D
## 물에 들어가면 하체가 잠긴 듯: 발밑에 반투명 물 띠와 잔물결을 캐릭터 위에 그린다. 움직이면 물결 고리가 퍼진다.
## 물 판정은 GameZone.in_water (웡 물 타일의 모서리 비트로 발이 있는 사분면이 물인지, 오픈월드는 지역 지도).

var host: Node2D
var depth := 0.0
var _t := 0.0
var _ring_t := 0.0

func _ready() -> void:
	host = get_parent()
	z_index = 1
	show_behind_parent = false

func in_water(p: Vector2) -> bool:
	return Game.world is GameZone and Game.world.in_water(p)

func _process(delta: float) -> void:
	_t += delta
	var want := 1.0 if in_water(host.global_position) else 0.0
	depth = move_toward(depth, want, delta * 5.0)
	visible = depth > 0.01
	if not visible: return
	var moving: bool = host.get("velocity") != null and host.velocity.length() > 10.0
	_ring_t -= delta
	if moving and _ring_t <= 0.0:
		_ring_t = 0.28
		Fx.ring(host.global_position + Vector2(0, -1), 9, Color(0.75, 0.95, 1.0, 0.7), 0.5, 1)
		if Gfx.on("footsteps"): Fx.burst(host.global_position + Vector2(0, -2), Color(0.8, 0.95, 1.0), 3, 30, 0.3)
	queue_redraw()

func _draw() -> void:
	var a := depth
	# 잠긴 아랫부분: 물빛 반투명 띠 (발 위 5px)
	draw_rect(Rect2(-8, -5, 16, 5), Color(0.16, 0.42, 0.55, 0.72 * a))
	draw_rect(Rect2(-7, -6, 14, 1), Color(0.6, 0.88, 0.9, 0.55 * a))
	# 둘레 잔물결
	var w := 9.0 + sin(_t * 4.0) * 1.0
	Ortho.ring(self, Vector2(0, -2), w, Color(0.75, 0.95, 1.0, 0.5 * a), 1.0)
