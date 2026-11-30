@tool
class_name Prop
extends Node2D
## 구역 오브젝트 하나 (나무, 덤불, 바위, 집, 우물, 그네 …). 에디터에서 옮기고 kind·tint 를 바꿀 수 있다.
## 규칙(충돌, 흔들림, 반투명, 그림자, 부속 애니메이션)은 data/props.json.

@export var kind := "tree_round_0_m_0":
	set(v):
		kind = v
		if is_inside_tree(): _build()
@export var tint := Color.WHITE:
	set(v):
		tint = v
		if sprite: sprite.modulate = tint
## false 면 충돌체를 만들지 않는다 (숲 띠처럼 바깥 충돌을 따로 두는 곳)
@export var solid := true
@export var flip := false:
	set(v):
		flip = v
		if is_inside_tree(): _build()

var sprite: Sprite2D
var shadow: Sprite2D
var rule := {}
var parts: Array = []
var _t := 0.0
var _phase := 0.0
var _rustle := 0.0

static var _rules: Array = []
static var _cfg := {}
static var _mats := {}
static var _shadow_mat: ShaderMaterial

static func rules() -> Array:
	if _rules.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/props.json"))
		_cfg = d
		_rules = d.rules
	return _rules

static func rule_for(k: String) -> Dictionary:
	for r in rules():
		var re := RegEx.create_from_string(r.match)
		if re.search(k): return r
	return {"dir": "props"}

static func sway_material(strength: float) -> ShaderMaterial:
	var key := snappedf(strength, 0.1)
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/sway.gdshader" if Gfx.on("rim") else "res://assets/shaders/sway_basic.gdshader")
		m.set_shader_parameter("strength", key)
		m.set_shader_parameter("speed", float(_cfg.get("sway_speed", 1.6)))
		_mats[key] = m
	return _mats[key]

## 해 그림자 공용 재질 (가장자리 흐림, 흐림 반경은 품질별로 WorldLighting 이 정한다)
static func shadow_material() -> ShaderMaterial:
	if _shadow_mat == null:
		_shadow_mat = ShaderMaterial.new()
		_shadow_mat.shader = load("res://assets/shaders/soft_shadow.gdshader")
	return _shadow_mat

static func set_sway_enabled(on: bool) -> void:
	var sh: Shader = load("res://assets/shaders/sway.gdshader" if Gfx.on("rim") else "res://assets/shaders/sway_basic.gdshader")
	for k in _mats:
		if _mats[k].shader != sh: _mats[k].shader = sh
		_mats[k].set_shader_parameter("enabled", 1.0 if on else 0.0)

static func texture_for(k: String, dir: String, lit := true) -> Texture2D:
	var path := "res://assets/sprites/%s/%s.png" % [dir, k]
	if not ResourceLoader.exists(path): return null
	var diffuse: Texture2D = load(path)
	var npath := path.replace(".png", "_n.png")
	if lit and ResourceLoader.exists(npath):
		var ct := CanvasTexture.new()
		ct.diffuse_texture = diffuse
		ct.normal_texture = load(npath)
		return ct
	return diffuse

func _ready() -> void:
	_build()
	_phase = fmod(global_position.x * 0.013 + global_position.y * 0.007, TAU)
	set_process(not Engine.is_editor_hint() and (not parts.is_empty() or rule.get("occlude", false) or rule.get("rustle", false)))

func _build() -> void:
	for c in get_children():
		if c.has_meta("prop_part"): c.queue_free()
	parts.clear()
	rule = rule_for(kind)
	var tex := texture_for(kind, rule.get("dir", "props"))
	if tex == null: return
	var w := tex.get_width()
	var h := tex.get_height()
	var bottom := int(rule.get("bottom", 2))
	# 7단계 나무: 잎 상자 자리를 따른 평평한 직사각형 그림자
	if rule.get("box_shadow", false):
		var rs := RectShadow.new()
		rs.set_meta("prop_part", true)
		rs.rects = RectShadow.rects_for(kind)
		if flip:
			var fl: Array = []
			for r in rs.rects: fl.append([-r[0] - r[2], r[1], r[2], r[3]])
			rs.rects = fl
		add_child(rs)
	# 해 방향 그림자 (가짜): 같은 그림을 납작하게 뒤집어 기울인다. 실제 기울기는 WorldLighting 이 바꾼다.
	if rule.get("shadow", false):
		shadow = Sprite2D.new()
		shadow.set_meta("prop_part", true)
		shadow.texture = texture_for(kind, rule.get("dir", "props"), false)
		shadow.centered = false
		shadow.offset = Vector2(-w / 2.0, -h + bottom)
		shadow.scale = Vector2(1, -0.42)
		shadow.modulate = Color(0.1, 0.06, 0.2, 0.32)
		shadow.flip_h = flip
		shadow.z_index = -9
		shadow.z_as_relative = false
		shadow.material = shadow_material()
		shadow.add_to_group("sun_shadow")
		add_child(shadow)
	sprite = Sprite2D.new()
	sprite.set_meta("prop_part", true)
	sprite.texture = tex
	sprite.centered = false
	sprite.offset = Vector2(-w / 2.0, -h + bottom)
	sprite.flip_h = flip
	sprite.modulate = tint
	if float(rule.get("sway", 0.0)) > 0.0:
		rules()
		sprite.material = sway_material(float(rule.sway))
	if rule.get("decor", false):
		z_index = int(rule.get("z", -8))
		z_as_relative = false
	add_child(sprite)
	# 부속 (그네 의자, 빨래, 풍차 날개)
	for pd in rule.get("parts", []):
		var ps := Sprite2D.new()
		ps.set_meta("prop_part", true)
		ps.texture = texture_for(pd.tex.get_file(), pd.tex.get_base_dir())
		ps.centered = false
		var pivot := Vector2(pd.pivot[0], pd.pivot[1])
		ps.offset = -pivot
		ps.position = Vector2(pd.pos[0], pd.pos[1]) + pivot
		ps.set_meta("anim", pd.anim)
		ps.set_meta("px", pivot.x)
		add_child(ps)
		parts.append(ps)
	# 점광원
	if rule.has("light") and not Engine.is_editor_hint():
		var L: Array = rule.light
		var pl := GlowLight.new()
		pl.set_meta("prop_part", true)
		pl.radius = float(L[0])
		pl.color = Color(L[1], L[2], L[3])
		pl.energy = float(L[4])
		pl.emissive = float(L[5]) if L.size() > 5 else 0.0
		var la: Array = rule.get("light_at", [0, -h * 0.5])
		pl.position = Vector2(la[0], la[1])
		add_child(pl)
	if rule.has("sound") and not Engine.is_editor_hint():
		var snd: Node = Audio.make_source(self, rule.sound, Vector2(0, -h * 0.4))
		if snd: snd.set_meta("prop_part", true)
	if rule.get("aura", "") == "chronolith" and not Engine.is_editor_hint():
		var au := ChronolithAura.new()
		au.set_meta("prop_part", true)
		add_child(au)
	# 충돌 (여러 개: 문 기둥처럼 가운데를 비우는 거대 구조물)
	if rule.has("colliders") and solid:
		var mb := StaticBody2D.new()
		mb.set_meta("prop_part", true)
		mb.collision_layer = 4
		mb.collision_mask = 0
		for cr in rule.colliders:
			var mcs := CollisionShape2D.new()
			var rr := RectangleShape2D.new(); rr.size = Vector2(cr[2], cr[3])
			mcs.shape = rr
			mcs.position = Vector2(-cr[0] if flip else cr[0], cr[1])
			mb.add_child(mcs)
		add_child(mb)
	# 충돌
	if rule.has("collider") and solid:
		var body := StaticBody2D.new()
		body.set_meta("prop_part", true)
		body.collision_layer = 4
		body.collision_mask = 0
		var cs := CollisionShape2D.new()
		var off: Array = rule.get("collider_offset", [0, -2])
		cs.position = Vector2(off[0], off[1])
		if rule.collider.has("circle"):
			var c := CircleShape2D.new(); c.radius = float(rule.collider.circle)
			cs.shape = c
		else:
			var rw := float(rule.collider.rect[0])
			if rule.collider.has("auto_w"): rw = roundf(w * float(rule.collider.auto_w))
			var r := RectangleShape2D.new(); r.size = Vector2(rw, rule.collider.rect[1])
			cs.shape = r
		body.add_child(cs)
		add_child(body)

func _process(delta: float) -> void:
	_t += delta
	if rule.get("rustle", false) and sprite and Game.player:
		# 지나갈 수 있는 덤불: 캐릭터가 스치면 잠깐 흔들린다 (세기·거리 data/props.json rustle_*)
		var d: float = Game.player.global_position.distance_to(global_position)
		var near := d < float(Prop._cfg.get("rustle_radius", 12.0)) + sprite.texture.get_width() * 0.3
		if near and Game.player.velocity.length() > 10.0: _rustle = 1.0
		_rustle = maxf(0.0, _rustle - delta * float(Prop._cfg.get("rustle_decay", 2.5)))
		# 기울이지 않고 1px 씩 좌우로 (원칙 0)
		sprite.position.x = roundf(sin(_t * 26.0) * _rustle * 1.4)
	for ps in parts:
		match ps.get_meta("anim"):
			# 원칙 0: 돌리지 않고 정수 픽셀로 밀어 흔들림을 낸다
			"swing": ps.offset.x = -ps.get_meta("px") + roundf(sin(_t * 1.7 + _phase) * 3.0)     # 아무도 없는데 혼자 흔들리는 그네
			"cloth": ps.offset.x = -ps.get_meta("px") + roundf(sin(_t * 2.3 + _phase + ps.position.x * 0.2) * 1.0)
	if rule.get("occlude", false) and sprite and Game.player:
		var pp: Vector2 = Game.player.global_position
		var r := Rect2(global_position + sprite.offset, sprite.texture.get_size())
		var behind := r.has_point(pp + Vector2(0, -10)) and pp.y < global_position.y - 2
		var target := float(Prop._cfg.get("occlude_alpha", 0.45)) if behind else 1.0
		if str(rule.occlude) == "roof":
			# 건물: 지붕(굴뚝 포함)만 반투명, 벽은 그대로
			for ps in parts:
				if ps.get_meta("anim") == "roof": ps.modulate.a = move_toward(ps.modulate.a, target, delta * 4.0)
		else:
			sprite.modulate.a = move_toward(sprite.modulate.a, target, delta * 4.0)
			for ps in parts: ps.modulate.a = sprite.modulate.a
