class_name FireFx
extends Node2D
## 14단계 [4] 움직이는 불 (유적의 횃불·화로): 불꽃 시트 6 프레임(props/fire_*, 끝이 흔들리고 높이가 조금씩 바뀜)을
## 불마다 다른 시작 프레임·속도로 돌리고, 1~2px 불씨가 위로 떠오르다 사라지며, (높음 품질) 불꽃 위 아지랑이가 일렁인다.
## 광원의 불규칙한 일렁임은 GlowLight.flicker. 값은 data/graphics.json fire.
## 예전에는 불꽃이 횃불·화로 그림 안에 박혀 있어(프레임 없음) 멈춰 있었다 — docs/PROGRESS.md 14단계 [4].

var sheet: Texture2D
var frames := 6
var fps := 9.0
var _t := 0.0
var _phase := 0.0
var flame: Sprite2D
var embers: Array = []          # [x, y, 수명, 나이, 크기]
var _ember_t := 0.0
var _rng := RandomNumberGenerator.new()
var haze: ColorRect

static var _haze_shader: Shader

func setup(tex: Texture2D, top_left: Vector2, seed_v: int) -> void:
	sheet = tex
	_rng.seed = seed_v
	var c: Dictionary = Data.raw.graphics.fire
	frames = int(c.frames)
	fps = float(c.fps) * _rng.randf_range(0.8, 1.25)     # 불마다 속도가 조금씩 다르게
	_phase = _rng.randf() * frames                       # 불마다 시작 프레임이 다르게
	flame = Sprite2D.new()
	flame.texture = tex
	flame.hframes = frames
	flame.centered = false
	flame.position = top_left
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	flame.material = m
	var hdr := float(c.hdr)
	flame.modulate = Color(hdr, hdr, hdr, 1.0)
	add_child(flame)
	material = m
	if Gfx.on("fire_haze"):
		if _haze_shader == null: _haze_shader = load("res://assets/shaders/heat_haze.gdshader")
		var fw := tex.get_width() / frames
		haze = ColorRect.new()
		haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
		haze.position = top_left + Vector2(-2, -float(c.haze_height))
		haze.size = Vector2(fw + 4, float(c.haze_height) + 4)
		var hm := ShaderMaterial.new()
		hm.shader = _haze_shader
		hm.set_shader_parameter("strength", float(c.haze_strength))
		hm.set_shader_parameter("phase", _rng.randf() * 10.0)
		haze.material = hm
		add_child(haze)
		move_child(haze, 0)

func _process(delta: float) -> void:
	_t += delta
	var c: Dictionary = Data.raw.graphics.fire
	flame.frame = int(_phase + _t * fps) % frames
	# 불씨: 가끔 하나씩 생겨 위로 떠오르며 옆으로 살짝 흔들리다 사라진다
	_ember_t -= delta
	if _ember_t <= 0.0 and embers.size() < int(c.embers_max):
		_ember_t = _rng.randf_range(float(c.ember_gap[0]), float(c.ember_gap[1]))
		var fw := float(sheet.get_width()) / frames
		embers.append([flame.position.x + _rng.randf_range(2, fw - 2), flame.position.y + 3.0, _rng.randf_range(0.6, 1.2), 0.0, 1 + (1 if _rng.randf() < 0.3 else 0), _rng.randf() * TAU])
	var keep := []
	for e in embers:
		e[3] += delta
		if e[3] < e[2]: keep.append(e)
	embers = keep
	queue_redraw()

func _draw() -> void:
	var c: Dictionary = Data.raw.graphics.fire
	var rise := float(c.ember_rise)
	var hdr := float(c.ember_hdr)
	for e in embers:
		var k: float = e[3] / e[2]
		var p := Vector2(e[0] + sin(_t * 3.0 + e[5]) * 1.5, e[1] - k * rise).round()
		var col := Color(1.0 * hdr, lerpf(0.75, 0.4, k) * hdr, 0.25 * hdr, 1.0 - k)
		draw_rect(Rect2(p, Vector2(e[4], e[4])), col)
