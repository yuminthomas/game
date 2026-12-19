class_name RestLantern
extends Interactable
## 쉼터 등불 (GDD 5-9): 쉬면 HP·물약이 다시 차고, 죽으면 여기서 부활한다.
## 15단계: 빠른 이동 지점 — 켠 등불끼리 지도(M)에서 골라 순간이동한다. 쉬면 저장하고 지도를 연다.

@export var lantern_id := "ardea"
var sprite: Sprite2D
var light_node: GlowLight
var _t := 0.0

func _ready() -> void:
	prompt = "쉬기"
	sprite = ZoneObjects.prop_sprite(self, "props/lantern_off")
	ZoneObjects.solid_rect(self, Vector2(6, 4))
	light_node = ZoneObjects.light(self, 96, Color(1.0, 0.6, 0.28), 0.0, Vector2(0, -24), 1.4)
	_refresh()

var _fire_snd: AudioStreamPlayer2D
func is_lit() -> bool:
	return Game.data.flags.get("lantern_" + lantern_id, false)

func _refresh() -> void:
	sprite.texture = SpriteFactory.sprite("props/lantern_on" if is_lit() else "props/lantern_off")
	# 켜진 등불: 작게 타닥이는 불 소리
	if is_lit() and _fire_snd == null: _fire_snd = Audio.make_source(self, "fire", Vector2(0, -24))

func interact(p: Node) -> void:
	var first := not is_lit()
	Game.data.flags["lantern_" + lantern_id] = true
	Game.data.respawn = {"pos": global_position + Vector2(0, 14)}
	p.hp = p.max_hp
	Game.data.potion_charges = Game.data.potion_max
	p.statuses.clear()
	Game.data.changed.emit("inventory")
	Fx.burst(global_position + Vector2(0, -30), Color(1, 0.8, 0.4), 18, 40, 0.8)
	UiFx.spawn(get_parent(), global_position, "activate", Color(1, 0.82, 0.45))     # 14단계 [5]: 쉼터 활성화 (매끈한 고리)
	Fx.text(global_position + Vector2(0, -40), "쉼터" if not first else "등불에 불이 켜졌다", Color(1, 0.9, 0.6))
	_refresh()
	if Game.wm: Game.wm.save_game()
	if not first and Game.ui and Game.ui.windows.has("worldmap"): Game.ui.windows.worldmap.open_window()

func _process(delta: float) -> void:
	_t += delta
	var target := 1.2 + 0.08 * sin(_t * 7.0) + 0.05 * sin(_t * 13.0) if is_lit() else 0.0
	light_node.energy = move_toward(light_node.energy, target, delta * 2.0)
	queue_redraw()

func _draw() -> void:
	_draw_prompt(-44)
