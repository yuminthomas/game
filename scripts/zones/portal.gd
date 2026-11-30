class_name Portal
extends Interactable
## 빛의 통로 (GDD 10-2): 부유하는 빛 알갱이와 아지랑이. 가까이 가면 밝아지고 상호작용 키(기본 G)로 이동 (페이드 0.4초).

@export var portal_id := "east"
@export var target_zone := ""
@export var target_portal := ""
@export var spawn_offset := Vector2(0, 0)      # 이 포탈로 들어왔을 때 서는 위치 (안쪽으로)
@export var size := Vector2(28, 40)

var _t := 0.0
var _glow := 0.0
var motes: Array = []
var light_node: GlowLight

func _ready() -> void:
	prompt = ""
	radius = 26.0
	z_index = 5
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(portal_id + target_zone)
	for i in 18:
		motes.append([Vector2(rng.randf_range(-size.x / 2, size.x / 2), rng.randf_range(-size.y, 0)), rng.randf_range(0.0, TAU), rng.randf_range(0.4, 1.0)])
	light_node = ZoneObjects.light(self, 40, Color(0.85, 0.97, 1.0), 0.35, Vector2(0, -size.y / 2), 0.8)

func can_interact(_p: Node) -> bool:
	return target_zone != ""

func interact(_p: Node) -> void:
	if Game.zones: Game.zones.travel(target_zone, target_portal)

func spawn_position() -> Vector2:
	return global_position + spawn_offset

func _process(delta: float) -> void:
	_t += delta
	var near := 1.0 if player_near() else 0.0
	_glow = move_toward(_glow, near, delta * 3.0)
	light_node.energy = 0.3 + 0.5 * _glow
	queue_redraw()

func _draw() -> void:
	# 아지랑이: 흔들리는 세로 띠
	for i in 5:
		var x := -size.x / 2 + size.x * (i + 0.5) / 5.0 + sin(_t * 1.3 + i) * 2.0
		var a := 0.05 + 0.06 * _glow
		draw_rect(Rect2(x - 2, -size.y, 4, size.y), Color(0.85, 0.97, 1.0, a))
	for m in motes:
		var p: Vector2 = m[0]
		var y := -fposmod(-p.y + _t * 10.0 * m[2], size.y)
		var x := p.x + sin(_t * 1.7 + m[1]) * 3.0
		var a := (0.45 + 0.45 * _glow) * (0.5 + 0.5 * sin(_t * 3.0 + m[1]))
		draw_rect(Rect2(Vector2(x, y).round(), Vector2(1, 1)), Color(0.9, 0.98, 1.0, a))
	draw_rect(Rect2(-size.x / 2, -2, size.x, 3), Color(0.85, 0.97, 1.0, 0.12 + 0.15 * _glow))
	_draw_prompt(-size.y - 6)
