class_name SwordPickup
extends Interactable
## 프롤로그: 깨어난 자리 근처 땅에 꽂힌 낡은 메리디안검.

@export var weapon_id := "sword_old_meridian"
var sprite: Sprite2D
var _t := 0.0

func _ready() -> void:
	prompt = ""
	sprite = ZoneObjects.prop_sprite(self, "props/sword_in_ground", 2)
	if Game.data.flags.get("got_first_sword", false): queue_free()

func interact(p: Node) -> void:
	Game.data.flags["got_first_sword"] = true
	var it := Items.make_weapon(weapon_id)
	it.new = false
	if Game.data.equipment.weapon == null:
		Game.data.equipment.weapon = it
		Game.data.changed.emit("equipment"); Game.data.changed.emit("stats")
	else:
		Game.data.add_item(it)
	Game.data.item_logged.emit(Items.name_of(it), Data.grade_color(it.grade))
	Fx.burst(global_position + Vector2(0, -10), Color(0.85, 0.95, 1.0), 20, 50, 0.7)
	Fx.glow(global_position + Vector2(0, -10), 20, Color(0.9, 0.97, 1.0), 0.4)
	queue_free()

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var a := 0.25 + 0.2 * sin(_t * 3.0)
	Smooth.soft_disc(self, Vector2(0, -10), 8, Color(0.85, 0.95, 1.0, a * 0.45))     # 14단계 [5]: 상호작용 표시 빛은 매끈하게
	if fmod(_t, 2.0) < 0.15: draw_rect(Rect2(-1, -22, 2, 2), Color(1, 1, 1, 0.9))
	_draw_prompt(-30)
