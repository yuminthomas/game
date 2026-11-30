extends CanvasLayer
## 화면 전환 연출: 빛으로 번지는 페이드(구역 이동·깨어남), 결정이 부서지는 전환(사망).
## UI 위에 그려진다. 시간 값은 data/graphics.json transition.

var rect: ColorRect
var mat: ShaderMaterial
var covered := false

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/transition.gdshader")
	rect.material = mat
	rect.visible = false
	add_child(rect)

func cfg() -> Dictionary:
	return Data.raw.graphics.transition

func _setup(mode: int) -> void:
	var vs := get_viewport().get_visible_rect().size
	mat.set_shader_parameter("mode", mode)
	mat.set_shader_parameter("aspect", Vector2(vs.x / vs.y, 1.0))
	mat.set_shader_parameter("px_size", Vector2(640.0, 360.0))
	mat.set_shader_parameter("hdr", 1.3 if Gfx.on("glow") else 1.0)
	rect.visible = true

func _run(from: float, to: float, t: float) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(p): mat.set_shader_parameter("progress", p), from, to, t)
	await tw.finished

## 빛이 가운데에서 퍼져 화면을 덮는다
func light_out(t := -1.0) -> void:
	_setup(0)
	await _run(0.0, 1.0, t if t > 0 else float(cfg().light))
	covered = true

## 덮인 빛이 걷힌다
func light_in(t := -1.0) -> void:
	_setup(0)
	await _run(1.0, 0.0, t if t > 0 else float(cfg().light))
	covered = false
	rect.visible = false

## 지금 화면을 멈춰 결정 조각으로 깨뜨리고 어둠만 남긴다 (그 뒤 light_in 으로 걷음)
func shatter(t := -1.0) -> void:
	# 머리 없는 실행(자동 테스트)에서는 그리지 않으므로 화면을 잡지 않는다
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img:
			img.convert(Image.FORMAT_RGBA8)
			mat.set_shader_parameter("frozen", ImageTexture.create_from_image(img))
	_setup(1)
	Audio.ui("ui_close")
	await _run(0.0, 1.0, t if t > 0 else float(cfg().shatter))
	covered = true

## 사망: 잠시 쓰러진 모습을 보여 준 뒤 부서진다. 부활하면 ZoneManager 가 light_in 을 부른다
func death() -> void:
	await get_tree().create_timer(float(cfg().death_wait)).timeout
	await shatter()
