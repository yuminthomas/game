class_name TreasureChest
extends Interactable
## 상자: 한 번만 열린다 (열린 상태는 Game.data.flags 에 기억).
## contents 예: "book:old:auto" (지금 무기군의 낡은 스킬서), "item:herb_bundle:3", "weapon:dg_hunting"

@export var chest_id := "chest"
## 쉼표로 구분 (배열 대신 문자열: 웹 내보내기에서 배열 값이 사라지는 문제를 피함)
@export var contents_list := ""
var contents: PackedStringArray:
	get: return contents_list.split(",", false)
var sprite: Sprite2D

func _ready() -> void:
	prompt = "열기"
	sprite = ZoneObjects.prop_sprite(self, "props/chest_closed")
	ZoneObjects.solid_rect(self, Vector2(16, 6))
	if opened(): sprite.texture = SpriteFactory.sprite("props/chest_open")

func opened() -> bool:
	return Game.data.flags.get("chest_" + chest_id, false)

func can_interact(_p: Node) -> bool:
	return not opened()

func interact(_p: Node) -> void:
	if opened(): return
	Game.data.flags["chest_" + chest_id] = true
	sprite.texture = SpriteFactory.sprite("props/chest_open")
	Fx.burst(global_position + Vector2(0, -8), Color(1, 0.9, 0.6), 16, 50, 0.6)
	for c in contents:
		var p := c.split(":")
		match p[0]:
			"book":
				var cls := p[2] if p[2] != "auto" else Game.data.weapon_class()
				LootDrop.spawn_book(global_position + Vector2(0, 10), p[1] + ":" + cls)
			"item": LootDrop.spawn_stack(global_position + Vector2(0, 10), p[1], int(p[2]) if p.size() > 2 else 1)
			"weapon": LootDrop.spawn_item(global_position + Vector2(0, 10), Items.make_weapon(p[1]))

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	_draw_prompt(-22)
