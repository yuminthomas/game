class_name ZoneObjects
## 구역 안의 상호작용 물체들 (빛의 통로, 쉼터 등불, 제작대, 창고, 상자, 땅에 꽂힌 낡은 검).
## 각 클래스는 아래 내부 클래스가 아니라 같은 폴더의 개별 파일에 있다. 이 파일은 공용 도우미만 둔다.

static func light(parent: Node, radius: int, col: Color, energy: float, pos := Vector2.ZERO) -> PointLight2D:
	var pl := PointLight2D.new()
	pl.texture = SpriteFactory.soft_light(radius)
	pl.color = col
	pl.energy = energy
	pl.position = pos
	pl.add_to_group("dyn_light")
	parent.add_child(pl)
	return pl

static func prop_sprite(parent: Node, rel: String, bottom := 1) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = SpriteFactory.sprite(rel)
	s.centered = false
	if s.texture: s.offset = Vector2(-s.texture.get_width() / 2.0, -s.texture.get_height() + bottom)
	parent.add_child(s)
	return s

static func solid_rect(parent: Node, size: Vector2, offset := Vector2(0, -3)) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new(); r.size = size
	cs.shape = r; cs.position = offset
	body.add_child(cs)
	parent.add_child(body)
