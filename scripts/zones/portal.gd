class_name Portal
extends Interactable
## 구역을 잇는 포탈 (GDD 10-2, 11단계 [6] 다시 만듦): 메리디안 유적의 돌 문틀(직각 상자 기둥 둘 + 부서진 윗돌, props/portal_gate)
## 사이에 청백색 빛의 막이 은은하게 일렁이고, 문 앞 바닥에 사각 빛 문양, 1~2px 사각 빛 알갱이가 천천히 떠오른다. 작은 광원.
## 가까이 가면 빛이 밝아지고 윗돌 위에 다음 구역 이름이 뜬다 → 상호작용 키(기본 G)로 이동 (빛이 번지는 화면 전환).
## '빛 막에 걸어 들어가기'가 아니라 G 로 정한 이유: 길을 따라 지나가다 실수로 넘어가지 않게, 다른 상호작용 물체와 같은 규칙.
## 기둥 밑만 막히고 문 안은 지나갈 수 있다. 값은 data/graphics.json portal.

@export var portal_id := "east"
@export var target_zone := ""
@export var target_portal := ""
@export var spawn_offset := Vector2(0, 22)     # 이 포탈로 들어왔을 때 서는 위치 (문 앞)

## 문틀 그림 안쪽 빈 곳 (발밑 가운데 기준, tools/art/giants.py portal_gate 와 맞춤)
const OPENING := Rect2(-11, -51, 22, 42)
const GATE_W := 52
const GATE_H := 70

var _t := 0.0
var _glow := 0.0
var motes: Array = []
var light_node: GlowLight
var veil: ColorRect
var front: Node2D
var label_node: Node2D
var glyph: Node2D
var shadow: Sprite2D

func _ready() -> void:
	prompt = "이동"
	var cfg: Dictionary = Data.raw.graphics.portal
	radius = float(cfg.radius)
	# 문틀
	var gate := Sprite2D.new()
	gate.texture = Prop.texture_for("portal_gate", "props")
	gate.centered = false
	gate.offset = Vector2(-GATE_W / 2.0, -GATE_H + 1)
	add_child(gate)
	if not Engine.is_editor_hint():
		shadow = SunShadows.make_for(self, Prop.texture_for("portal_gate", "props", false), gate.offset, false)
	# 기둥 밑만 막는다 (문 안은 지나갈 수 있다)
	var body := StaticBody2D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	for cx in [-16.5, 17.5]:
		var cs := CollisionShape2D.new()
		var r := RectangleShape2D.new(); r.size = Vector2(13, 8)
		cs.shape = r; cs.position = Vector2(cx, -5)
		body.add_child(cs)
	add_child(body)
	# 빛의 막
	veil = ColorRect.new()
	veil.position = OPENING.position
	veil.size = OPENING.size
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/portal_veil.gdshader")
	var vc: Array = cfg.color
	m.set_shader_parameter("color", Vector3(vc[0], vc[1], vc[2]))
	veil.material = m
	add_child(veil)
	# 떠오르는 알갱이 + 이름 (문틀 위에 그린다)
	front = Node2D.new()
	front.draw.connect(_draw_front)
	front.material = _unshaded()
	add_child(front)
	# 이름·키 안내는 다른 물체(큰 유적 등)에 가리지 않게 맨 위 층에
	label_node = Node2D.new()
	label_node.z_index = int(cfg.label_z)
	label_node.z_as_relative = false
	label_node.material = _unshaded()
	label_node.draw.connect(_draw_label)
	add_child(label_node)
	# 바닥 문양 (바닥 층)
	glyph = Node2D.new()
	glyph.z_index = int(Data.raw.graphics.telegraph.z)
	glyph.z_as_relative = false
	glyph.material = _unshaded()
	glyph.draw.connect(_draw_glyph)
	add_child(glyph)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(portal_id + target_zone)
	for i in int(cfg.motes):
		motes.append([rng.randf_range(OPENING.position.x + 2, OPENING.end.x - 2), rng.randf(), rng.randf_range(0.5, 1.0), 1 + rng.randi() % 2])
	light_node = ZoneObjects.light(self, int(cfg.light_radius), Color(vc[0], vc[1], vc[2]), float(cfg.light_energy[0]), Vector2(0, OPENING.get_center().y), 0.0)

func _unshaded() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return m

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(shadow): shadow.queue_free()

func can_interact(_p: Node) -> bool:
	return target_zone != ""

func interact(_p: Node) -> void:
	if Game.zones: Game.zones.travel(target_zone, target_portal)

func spawn_position() -> Vector2:
	return global_position + spawn_offset

func target_name() -> String:
	return Data.raw.zones.zones.get(target_zone, {}).get("name", target_zone)

func _process(delta: float) -> void:
	_t += delta
	var near := 1.0 if player_near() else 0.0
	if near > 0.0 and _glow <= 0.0: UiFx.spawn(get_parent(), global_position, "activate", Color(0.75, 0.95, 1.0))     # 14단계 [5]: 포탈 활성화 (매끈한 고리)
	_glow = move_toward(_glow, near, delta * 2.5)
	var cfg: Dictionary = Data.raw.graphics.portal
	light_node.energy = lerpf(float(cfg.light_energy[0]), float(cfg.light_energy[1]), _glow)
	(veil.material as ShaderMaterial).set_shader_parameter("glow", _glow)
	front.queue_redraw()
	label_node.queue_redraw()
	glyph.queue_redraw()

func _draw_front() -> void:
	var cfg: Dictionary = Data.raw.graphics.portal
	var hdr := float(cfg.mote_hdr)
	var vc: Array = cfg.color
	# 1~2px 사각 빛 알갱이: 문 안에서 천천히 위로, 위로 갈수록 옅게
	for m in motes:
		var f := fposmod(m[1] + _t * float(cfg.mote_speed) * m[2], 1.0)
		var y := lerpf(OPENING.end.y + 4, OPENING.position.y - 6, f)
		var a := (0.35 + 0.65 * _glow) * (1.0 - f) * minf(1.0, f * 6.0)
		var sz: int = m[3]
		front.draw_rect(Rect2(Vector2(m[0], y).round(), Vector2(sz, sz)), Color(vc[0] * hdr, vc[1] * hdr, vc[2] * hdr, a))

func _draw_label() -> void:
	# 다음 구역 이름 (가까이 오면 윗돌 위에) + 키 안내
	if _glow > 0.02 and target_zone != "":
		UITheme.fonts()
		var s := target_name()
		var y0 := -GATE_H - 6.0
		var w := UITheme.font_small.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		label_node.draw_string_outline(UITheme.font_small, Vector2(-w / 2, y0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(0.03, 0.05, 0.12, 0.85 * _glow))
		label_node.draw_string(UITheme.font_small, Vector2(-w / 2, y0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.85, 0.97, 1.0, _glow))
		_draw_prompt_on(label_node, y0 + 11)

func _draw_prompt_on(ci: CanvasItem, y: float) -> void:
	if not player_near() or not can_interact(Game.player): return
	var key := InputManager.key_label(InputManager.key_for("interact"))
	var s := "[%s] %s" % [key, prompt]
	var w := UITheme.font_small.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	ci.draw_string_outline(UITheme.font_small, Vector2(-w / 2, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, 3, Color(0.05, 0.03, 0.1, 0.9))
	ci.draw_string(UITheme.font_small, Vector2(-w / 2, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 0.97, 0.85))

func _draw_glyph() -> void:
	# 문 앞 바닥 사각 빛 문양: 겉 테두리 + 안쪽 사각 + 네 모서리 점, 숨쉬듯 아주 천천히
	var cfg: Dictionary = Data.raw.graphics.portal
	var vc: Array = cfg.color
	var br := (0.35 + 0.5 * _glow) * (0.85 + 0.15 * sin(_t * 1.6))
	var hdr := float(cfg.glyph_hdr) * br
	var c := Color(vc[0] * hdr, vc[1] * hdr, vc[2] * hdr, 0.75 * br)
	var g: Array = cfg.glyph
	var outer := Rect2(-g[0] / 2.0, -g[1] / 2.0 + 2, g[0], g[1])
	glyph.draw_rect(outer, Color(c.r, c.g, c.b, c.a * 0.25))
	glyph.draw_rect(outer, c, false, 1.0)
	glyph.draw_rect(outer.grow(-4), c, false, 1.0)
	for p in [outer.position, Vector2(outer.end.x - 2, outer.position.y), Vector2(outer.position.x, outer.end.y - 2), outer.end - Vector2(2, 2)]:
		glyph.draw_rect(Rect2(p, Vector2(2, 2)), c)
