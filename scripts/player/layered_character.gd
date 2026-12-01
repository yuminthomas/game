class_name LayeredCharacter
extends Node2D
## 레이어 캐릭터 '간단한 기사' (GDD 11-3, docs/ART_STYLE.md 4장):
## 그림자 → 뒷망토 → 몸 → 신발 → 갑옷 → 장갑 → 결정 무늬 → 투구 → 눈 틈(발광) → 무기 → 앞망토. 원점은 발밑 중앙.
## 7단계: 사각형 기사 (tools/art/character.py). 무기는 프레임마다 player/hands.json 의 앞손 자리를 따른다.
## 시트 규격은 docs/ASSETS.md. 장비를 바꾸면 해당 레이어만 바뀐다.

const ORDER := ["cape_back", "body", "feet", "armor", "hands", "crystal", "helmet", "eye", "cape_front"]
const DIR_ROWS := [2, 1, 0, 1, 2, 3, 4, 3]       # 8방향(오른쪽부터 시계방향) → 시트 행
const DIR_FLIP := [false, false, false, true, true, true, false, false]
## 무기를 쥔 손 위치 (tools/art/character.py 의 기본 자세와 맞춘 값)
const HAND := [Vector2(2, -8), Vector2(3, -8), Vector2(6, -9), Vector2(-3, -8), Vector2(-2, -8), Vector2(-3, -9), Vector2(6, -9), Vector2(3, -9)]
## 무기군 → 공격 동작 시트
const ATTACK_POSE := {"sword": "attack_slash", "dagger": "attack_slash", "greatsword": "attack_smash", "spear": "attack_thrust", "bow": "attack_shoot", "staff": "attack_cast"}

var layers := {}
var variants := {}
var tints := {}
var shadow: Sprite2D
var weapon_sprite: Sprite2D
var hand_cap: Sprite2D          # 13단계 [3]: 무기 위에 한 번 더 그리는 손(주먹) — 손잡이를 감싸 쥔 것처럼 보이게
var anim := "idle"
var sheet_anim := "idle"
var anim_speed := 1.0
var anim_loop := true
var reverse := false           # 거꾸로 재생 (프롤로그에서 일어나기)
var frame_t := 0.0
var frame := 0
var frames := 4
var dir8 := 2                  # 0 오른쪽, 2 아래, 4 왼쪽, 6 위
var weapon_angle_override = null
var weapon_extend := 0.0
var weapon_class := "sword"
var _weapon_tex: Texture2D       # 곧은 무기 (공격 동작)
var _rest_tex: Texture2D         # 14단계 [7] 비스듬히 든 무기 (쉬는 자세)
var weapon_id := ""
## 7단계 [6]: 공격은 타이머가 아니라 공격 단계(준비·휘두름·잔심·복귀)가 프레임을 정한다 (-1 = 자동 재생)
var manual_frame := -1
var attack_sheet := ""          # 이번 타의 공격 시트 (attack_slash, attack_slash2, attack_smash …)

static var _rim_mat: ShaderMaterial
static var _hands := {}

## 지금 동작·프레임·방향의 앞손 자리 (발밑 기준). 표가 없으면 예전 고정값
func hand_pos() -> Vector2:
	if _hands.is_empty():
		var t := FileAccess.get_file_as_string("res://assets/sprites/player/hands.json")
		var d = JSON.parse_string(t) if t != "" else null
		_hands = d if d is Dictionary else {"_": []}
	var rows = _hands.get(sheet_anim)
	if rows == null or rows.is_empty(): return HAND[dir8]
	var fr: Array = rows[mini(frame, rows.size() - 1)]
	var v: Array = fr[DIR_ROWS[dir8]]
	return Vector2(-v[0] if DIR_FLIP[dir8] else v[0], v[1])

func _ready() -> void:
	# 림라이트: 레이어들이 부모 재질을 쓴다 (assets/shaders/rim.gdshader)
	if _rim_mat == null:
		_rim_mat = ShaderMaterial.new()
		_rim_mat.shader = load("res://assets/shaders/rim.gdshader")
		_rim_mat.set_shader_parameter("rim", float(Data.raw.graphics.rim.character))
	if material == null and Gfx.on("rim"): material = _rim_mat
	shadow = Sprite2D.new()
	shadow.texture = _shadow_tex()
	shadow.position = Vector2(0, -1)
	shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow.modulate = Color(0.05, 0.03, 0.12, 0.4)
	add_child(shadow)
	for l in ORDER:
		var s := Sprite2D.new()
		s.centered = false
		s.position = Vector2(-24, -42)
		s.use_parent_material = true
		layers[l] = s
		add_child(s)
		variants[l] = "default"
		tints[l] = Color.WHITE
	weapon_sprite = Sprite2D.new()
	weapon_sprite.centered = false
	weapon_sprite.offset = -SpriteFactory.WEAPON_PIVOT
	weapon_sprite.use_parent_material = true
	add_child(weapon_sprite)
	move_child(weapon_sprite, get_child_count() - 2)   # 앞망토 바로 아래
	hand_cap = Sprite2D.new()
	hand_cap.centered = false
	hand_cap.position = Vector2(-24, -42)
	hand_cap.use_parent_material = true
	add_child(hand_cap)
	move_child(hand_cap, get_child_count() - 2)        # 무기 바로 위
	variants.helmet = "knight"; variants.crystal = "0"
	_refresh_all()

static var _shadow: Texture2D
func _shadow_tex() -> Texture2D:
	if _shadow == null:
		# 7단계: 평평한 직사각형 그림자 (가운데 넓은 판 + 위아래 한 칸 좁은 판 = 각진 모양)
		var img := Image.create(12, 4, false, Image.FORMAT_RGBA8)
		for x in 12:
			for y in 4:
				if (y == 0 or y == 3) and (x < 2 or x > 9): continue
				img.set_pixel(x, y, Color.WHITE)
		_shadow = ImageTexture.create_from_image(img)
	return _shadow

## 장비·외형 반영. look = {cape, cape_style, armor_color, helmet_style, helmet_color, gloves_color, boots_color, crystal, weapon_id}
func apply_look(look: Dictionary) -> void:
	# 망토는 남색으로 그려져 있다. 다른 망토색은 남색 위에 곱해 은은하게만 바뀐다 (docs/PROGRESS.md)
	var cape: Color = Color.WHITE if int(look.get("cape", 0)) == 0 else SpriteFactory.CAPE_COLORS[int(look.get("cape", 0)) % 6].lightened(0.45)
	tints.cape_back = cape; tints.cape_front = cape
	variants.cape_back = look.get("cape_style", "default"); variants.cape_front = variants.cape_back
	if look.get("armor_color") != null:
		variants.armor = "plate"; tints.armor = Color(look.armor_color).lightened(0.35)
	else:
		variants.armor = "default"; tints.armor = Color.WHITE
	var hs: String = look.get("helmet_style", "none")
	variants.helmet = "knight" if hs == "none" else hs
	tints.helmet = Color.WHITE if hs != "helm" else Color(look.get("helmet_color", "#ffffff")).lightened(0.4)
	tints.hands = Color(look.gloves_color).lightened(0.35) if look.get("gloves_color") != null else Color.WHITE
	tints.feet = Color(look.boots_color).lightened(0.35) if look.get("boots_color") != null else Color.WHITE
	variants.crystal = str(clampi(int(look.get("crystal", 0)), 0, 4))
	# 눈 틈: 청백 발광 (HDR 이면 1.0 넘게 → 블룸)
	var eg := float(Data.raw.graphics.get("knight_eye_glow", 1.8)) if Gfx.on("glow") else 1.0
	tints.eye = Color(eg, eg, eg)
	weapon_id = look.get("weapon_id", "")
	weapon_class = Data.weapons.get(weapon_id, {}).get("class", "sword")
	_weapon_tex = SpriteFactory.weapon_texture(weapon_id) if weapon_id != "" else null
	_rest_tex = SpriteFactory.weapon_rest_texture(weapon_id) if weapon_id != "" else null
	weapon_sprite.texture = _weapon_tex
	_refresh_all()

func _sheet_name(name: String) -> String:
	if name == "attack": return attack_sheet if attack_sheet != "" else ATTACK_POSE.get(weapon_class, "attack_slash")
	return name

func _refresh_all() -> void:
	sheet_anim = _sheet_name(anim)
	frames = 1
	for l in ORDER:
		var s: Sprite2D = layers[l]
		var tex := SpriteFactory.player_sheet(l, variants[l], sheet_anim)
		s.texture = tex
		s.hframes = SpriteFactory.sheet_frames(tex)
		s.vframes = SpriteFactory.DIRS
		s.modulate = tints[l]
		frames = maxi(frames, s.hframes)
	if hand_cap:
		hand_cap.texture = layers.hands.texture
		hand_cap.hframes = layers.hands.hframes
		hand_cap.vframes = layers.hands.vframes
		hand_cap.modulate = tints.hands
	frame = mini(frame, frames - 1)
	_apply_frame()

func play(name: String, speed := 1.0, loop := true) -> void:
	anim_speed = speed
	anim_loop = loop
	if name == anim: return
	anim = name
	frame = 0; frame_t = 0.0
	_refresh_all()

## 한 번 재생 동작의 총 길이(초)를 맞추고 싶을 때: 프레임 수로 속도 계산
func play_for(name: String, seconds: float) -> void:
	var tex := SpriteFactory.player_sheet("body", "default", _sheet_name(name))
	var n := SpriteFactory.sheet_frames(tex)
	play(name, n / maxf(0.05, seconds) / 10.0, false)

func set_facing(v: Vector2) -> void:
	if v.length() < 0.01: return
	dir8 = posmod(int(round(v.angle() / (PI / 4))), 8)
	_apply_frame()

var _cape_x := 0.0
var _cape_v := 0.0
var _cape_t := 0.0

## 망토 흔들림: 움직이는 반대쪽으로 끌리는 스프링 (뒷망토·앞망토 기울기). 값은 data/graphics.json cape
func _cape(dt: float) -> void:
	var host := get_parent()
	var v = host.get("velocity") if host else null
	var c: Dictionary = Data.raw.graphics.cape
	_cape_t += dt
	var target := 0.0
	if v != null: target = clampf(-(v as Vector2).x * float(c.k), -float(c.max), float(c.max))
	target += sin(_cape_t * 1.7) * float(c.idle)
	var acc := (target - _cape_x) * float(c.stiff) - _cape_v * float(c.damp)
	_cape_v += acc * dt
	_cape_x += _cape_v * dt
	# 기울이면(skew) 직각이 깨지므로 망토를 픽셀 단위로 옆으로 민다
	if layers.has("cape_back"): layers.cape_back.position.x = -24 + roundf(_cape_x * 8.0)
	if layers.has("cape_front"): layers.cape_front.position.x = -24 + roundf(_cape_x * 6.0)

func _process(delta: float) -> void:
	var dt := Clock.dt(delta, true)
	_cape(minf(dt, 0.05))
	if manual_frame >= 0:
		frame = mini(manual_frame, frames - 1)
		_apply_frame()
		return
	frame_t += dt * 10.0 * anim_speed
	while frame_t >= 1.0:
		frame_t -= 1.0
		if reverse:
			frame = maxi(0, frame - 1)
			continue
		frame += 1
		if frame >= frames: frame = 0 if anim_loop else frames - 1
	_apply_frame()

func _apply_frame() -> void:
	var row: int = DIR_ROWS[dir8]
	var flip: bool = DIR_FLIP[dir8]
	for l in ORDER:
		var s: Sprite2D = layers[l]
		s.frame = row * s.hframes + mini(frame, s.hframes - 1)
		s.flip_h = flip
	if hand_cap:
		hand_cap.frame = layers.hands.frame
		hand_cap.flip_h = flip
	_update_weapon()

func _update_weapon() -> void:
	if weapon_sprite == null: return
	var resting := weapon_angle_override == null
	var up := dir8 in [5, 6, 7]
	# 14단계 [7] 쉬는 자세(대기·이동): 앞손에 쥐고 칼끝이 위쪽 바깥(손이 있는 쪽)으로 45도 — 미리 그린 1:1 대각선 그림(직각 규칙의 예외).
	# 돌리지 않고 좌우만 뒤집는다. 공격이 시작되면 곧은 그림 + 90도 단위 각도(휘두름 표)로 바뀐다 — 첫 프레임이 위로 든 준비 자세라
	# 비스듬한 자세에서 45도만 더 들어 올리는 것처럼 이어진다. 활은 활대를 세로로 옆에 든다.
	if resting and _rest_tex != null and weapon_class != "bow":
		var hp := hand_pos()
		var out_left: bool = hp.x < 0.0 or (hp.x == 0.0 and DIR_FLIP[dir8])
		weapon_sprite.texture = _rest_tex
		weapon_sprite.rotation = 0.0
		weapon_sprite.flip_v = false
		weapon_sprite.flip_h = out_left
		var pv := SpriteFactory.WEAPON_REST_PIVOT
		weapon_sprite.offset = -Vector2(SpriteFactory.WEAPON_REST_SIZE - pv.x if out_left else pv.x, pv.y)
		weapon_sprite.position = hp.round()
		weapon_sprite.z_index = -1 if up else 0
		if hand_cap: hand_cap.visible = not up
		return
	if weapon_sprite.texture != _weapon_tex: weapon_sprite.texture = _weapon_tex
	weapon_sprite.flip_h = false
	weapon_sprite.offset = -SpriteFactory.WEAPON_PIVOT
	weapon_sprite.position = (hand_pos() + Vector2.from_angle(weapon_sprite.rotation) * weapon_extend).round()
	var ang: float
	if not resting: ang = weapon_angle_override
	# 13단계 [3]: 활은 활대를 세로로 옆에 든다. 그 밖(비스듬한 그림이 없을 때)은 위로 세워 든다
	elif weapon_class == "bow": ang = 0.0 if not DIR_FLIP[dir8] else PI
	else: ang = -PI / 2
	# 원칙 0: 월드 스프라이트는 비스듬히 돌리지 않는다 → 90도 단위로만 (도트 직각 유지)
	ang = snappedf(ang, PI / 2)
	weapon_sprite.rotation = ang
	weapon_sprite.flip_v = cos(ang) < -0.1 and weapon_class != "bow"
	# 레이어: 위(뒷모습)를 볼 때는 무기가 몸 뒤로 — 쉬는 자세면 늘, 공격 중이면 무기가 아래를 가리킬 때만 앞으로
	var behind := up if resting else (up and sin(ang) < 0.5)
	weapon_sprite.z_index = -1 if behind else 0
	# 손(주먹)을 무기 위에 한 번 더 그려 손잡이를 감싼다 (무기가 몸 뒤일 땐 필요 없음)
	if hand_cap: hand_cap.visible = not behind and weapon_sprite.texture != null

## 대시 잔상 (청백색 반투명)
func make_ghost() -> Node2D:
	var g := Node2D.new()
	g.global_position = global_position
	g.z_index = z_index - 1
	for l in ORDER:
		var s: Sprite2D = layers[l].duplicate()
		s.use_parent_material = false
		s.material = null
		g.add_child(s)
	g.modulate = Color(0.7, 0.95, 1.0, 0.55)
	return g
