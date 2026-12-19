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
var rule := {}
var parts: Array = []
var _t := 0.0
var _phase := 0.0
var _rustle := 0.0

static var _rules: Array = []
static var _cfg := {}
static var _mats := {}

static func rules() -> Array:
	if _rules.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/props.json"))
		_cfg = d
		_rules = d.rules
	return _rules

static var _st_rules := {}

static func rule_for(k: String) -> Dictionary:
	# 15단계 [3] 부품 키트 구조물 (st_*): tools/art/kit.py 가 설계도(data/structures)에서 만든 옆 파일의 충돌·바닥을 쓴다
	if k.begins_with("st_"):
		if not _st_rules.has(k):
			var meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/structures/%s.json" % k))
			var r := {"dir": "structures", "shadow": true, "bottom": 1, "contact": true}
			if meta is Dictionary:
				r.bottom = int(meta.get("bottom", 1))
				r.colliders = meta.get("colliders", [])
				r.merge(meta.get("rule", {}), true)
			_st_rules[k] = r
		return _st_rules[k]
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

var shadow: Sprite2D      # 11단계 [3]: 구역 SunShadows 아래의 그림자 사본 (물체가 지워지면 같이 지움)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(shadow): shadow.queue_free()

func _ready() -> void:
	_build()
	_phase = fmod(global_position.x * 0.013 + global_position.y * 0.007, TAU)
	set_process(not Engine.is_editor_hint() and (not parts.is_empty() or rule.get("rustle", false)))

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
	# 11단계 [3] 해 그림자: 그림 실루엣을 해 방향으로 바닥에 비춘 사본 (구역의 SunShadows 묶음 아래, 화면 해상도로 매끈하게)
	if is_instance_valid(shadow): shadow.queue_free()
	shadow = null
	if rule.get("shadow", false) and not Engine.is_editor_hint():
		shadow = SunShadows.make_for(self, texture_for(kind, rule.get("dir", "props"), false), Vector2(-w / 2.0, -h + bottom), flip)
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
		if rule.get("flicker", false): pl.flicker = float(Data.raw.graphics.fire.flicker)     # 14단계 [4]: 불빛은 불규칙하게 일렁임
		add_child(pl)
	# 14단계 [4] 움직이는 불꽃 (횃불·화로): 불꽃 시트·불씨·아지랑이
	if rule.has("fire") and not Engine.is_editor_hint():
		var fx := FireFx.new()
		fx.set_meta("prop_part", true)
		var tl: Array = rule.fire.top_left
		var ftex := load("res://assets/sprites/%s.png" % rule.fire.sheet) as Texture2D
		add_child(fx)
		fx.setup(ftex, Vector2(-tl[0] - ftex.get_width() / int(Data.raw.graphics.fire.frames) if flip else tl[0], tl[1]), hash(position))
	if rule.has("sound") and not Engine.is_editor_hint():
		var snd: Node = Audio.make_source(self, rule.sound, Vector2(0, -h * 0.4))
		if snd: snd.set_meta("prop_part", true)
	if rule.get("aura", "") == "chronolith" and not Engine.is_editor_hint():
		var au := ChronolithAura.new()
		au.set_meta("prop_part", true)
		add_child(au)
	# 15단계 [3] 접지 그늘 (구조물 규칙 7): 땅에 닿는 면(충돌 사각형) 아래에 짧은 어두운 띠 — 떠 보이지 않게
	if rule.get("contact", false) and not rule.get("decor", false) and not Engine.is_editor_hint():
		var cc: Array = Data.raw.graphics.get("structure", {}).get("contact", [0.04, 0.05, 0.14, 0.4, 3])
		for cr in rule.get("colliders", []):
			var band := Polygon2D.new()
			band.set_meta("prop_part", true)
			var x0: float = (-cr[0] if flip else cr[0]) - cr[2] / 2.0
			band.polygon = PackedVector2Array([Vector2(x0, 0), Vector2(x0 + cr[2], 0), Vector2(x0 + cr[2], cc[4]), Vector2(x0, cc[4])])
			band.color = Color(cc[0], cc[1], cc[2], cc[3])
			band.z_index = -10
			band.z_as_relative = false
			add_child(band)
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
