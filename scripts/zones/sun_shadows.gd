class_name SunShadows
extends CanvasGroup
## 11단계 [3] 해 그림자 층 (구역마다 하나): 물체(Prop)마다 그림의 실루엣 사본을 이 묶음 아래에 두고,
## sun_shadow.gdshader 가 해 방향·높이로 바닥에 비추며, 묶음 전체를 shadow_group.gdshader 가 한 색·한 투명도로 칠한다.
## 실제 화면 해상도에서 그려지므로 도트 계단이 없고, 겹친 그림자는 더 진해지지 않는다.
## 해 방향·길이·세기는 WorldLighting 이 전역 셰이더 값 sun_shadow 와 이 묶음의 color 로 매 프레임 넣는다 (계산 가벼움).
## 품질: graphics.json presets 의 shadows(켜기)·shadow_soft(흐림 px). 값은 graphics.json sun_shadow.

static var _proj_mat: ShaderMaterial
static var group_mat: ShaderMaterial

static func proj_material() -> ShaderMaterial:
	if _proj_mat == null:
		_proj_mat = ShaderMaterial.new()
		_proj_mat.shader = load("res://assets/shaders/sun_shadow.gdshader")
	return _proj_mat

static func layer_for(n: Node) -> SunShadows:
	var z := n
	while z and not (z is GameZone): z = z.get_parent()
	if z == null: return null
	var l := z.get_node_or_null("SunShadows") as SunShadows
	if l == null:
		l = SunShadows.new()
		l.name = "SunShadows"
		if z.is_node_ready(): z.add_child(l)
		else: z.add_child.call_deferred(l)
	return l

## 물체 그림자 하나: 물체 그림(diffuse)과 같은 자리·같은 뒤집기의 사본 스프라이트
static func make_for(owner_node: Node2D, tex: Texture2D, offset: Vector2, flip: bool) -> Sprite2D:
	var l := layer_for(owner_node)
	if l == null: return null
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = offset
	s.flip_h = flip
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = proj_material()
	s.light_mask = 0
	# 구역 기준 자리 (물체는 Entities·Decor 아래에 있다)
	var p := owner_node.position
	var n := owner_node.get_parent()
	while n and not (n is GameZone):
		if n is Node2D: p += (n as Node2D).position
		n = n.get_parent()
	s.position = p
	l.add_child(s)
	return s

func _ready() -> void:
	z_index = -9
	z_as_relative = false
	light_mask = 0
	fit_margin = float(Data.raw.graphics.sun_shadow.fit_margin)
	clear_margin = fit_margin
	if group_mat == null:
		group_mat = ShaderMaterial.new()
		group_mat.shader = load("res://assets/shaders/shadow_group.gdshader")
	material = group_mat
	add_to_group("sun_shadows")
	visible = Gfx.on("shadows")
