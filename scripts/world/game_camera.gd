class_name GameCamera
extends Camera2D
## 부드러운 추적, 구역 경계에서 멈춤, 화면 흔들림 (GDD 12-8).
## 원칙 0: 카메라 위치는 정수 픽셀로 스냅(도트가 번지거나 흔들리지 않게), 줌은 카메라가 아니라 후처리(Fx.post_zoom)에서.
## 분위기: 아주 미세한 숨쉬기 흔들림, 이동 방향으로 살짝 앞서 보기, 구역 진입 시 천천히 줌인,
## 보스 등장 시네마틱(목표로 줌 + 레터박스). 값은 data/graphics.json camera, 끄기는 설정 fx_camera_motion.

var target: Node2D
var limit_rect := Rect2()
var _look := Vector2.ZERO
var _t := 0.0
var _zoom_tw: Tween
var cine_focus = null        # 시네마틱 중 바라보는 월드 좌표 (없으면 플레이어)
var _cine_k := 0.0

var _pos := Vector2.ZERO        # 부드럽게 따라가는 실제 위치 (그리는 위치는 이걸 반올림)
var _snap_ready := false

func _ready() -> void:
	position_smoothing_enabled = false
	limit_left = int(limit_rect.position.x); limit_top = int(limit_rect.position.y)
	limit_right = int(limit_rect.end.x); limit_bottom = int(limit_rect.end.y)
	if target: global_position = target.global_position
	_pos = global_position
	_apply_zoom()
	Gfx.changed.connect(_apply_zoom)
	get_tree().root.size_changed.connect(_apply_zoom)

## 7단계: 정수 배율을 지키는 카메라 줌 (Gfx.world_zoom)
func _apply_zoom() -> void:
	var z := Gfx.world_zoom()
	zoom = Vector2(z, z)
	_snap_ready = true
	_t = randf() * 20.0

func cfg() -> Dictionary:
	return Data.raw.graphics.camera

## 구역에 들어올 때: 조금 넓게 보이다가 천천히 줌인
func enter_zoom() -> void:
	if not Gfx.on("camera_motion"): Fx.post_zoom = 1.0; return
	var c := cfg()
	Fx.post_zoom = 1.0 / float(c.enter_zoom)
	_tween_zoom(1.0, float(c.enter_time))

## 줌은 후처리에서 (도트 그림은 정수배로 그린 뒤 화면을 확대·축소) → 그림의 직각이 깨지지 않는다
func _tween_zoom(z: float, t: float) -> void:
	if _zoom_tw: _zoom_tw.kill()
	_zoom_tw = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_zoom_tw.tween_property(Fx, "post_zoom", z, t)

func reset_smoothing_snap() -> void:
	if target: _pos = target.global_position + Vector2(0, -8)
	global_position = _pos.round()

## 보스 등장: 보스 쪽으로 천천히 다가가며 줌, 레터박스. hold 초 뒤 돌아온다
func cinematic(world_pos: Vector2, hold := 1.6) -> void:
	var c := cfg()
	cine_focus = world_pos
	if Game.ui and Game.ui.has_method("letterbox"): Game.ui.letterbox(true, float(c.letterbox))
	if Gfx.on("camera_motion"): _tween_zoom(float(c.cine_zoom), float(c.cine_time) * 0.5)
	await get_tree().create_timer(float(c.cine_time) * 0.5 + hold).timeout
	cine_focus = null
	_tween_zoom(1.0, float(c.cine_time) * 0.5)
	if Game.ui and Game.ui.has_method("letterbox"): Game.ui.letterbox(false, float(c.letterbox))

func _process(delta: float) -> void:
	_t += delta
	var c := cfg()
	var motion := Gfx.on("camera_motion")
	_cine_k = move_toward(_cine_k, 1.0 if cine_focus != null else 0.0, delta * 0.8)
	if target and is_instance_valid(target):
		var want := Vector2.ZERO
		var v = target.get("velocity")
		if motion and v != null:
			want = (v as Vector2) * float(c.lookahead_time)
			want = want.limit_length(float(c.lookahead_max))
		_look = _look.lerp(want, clampf(delta * float(c.lookahead_speed), 0, 1))
		var base: Vector2 = target.global_position + Vector2(0, -8) + _look
		if cine_focus != null or _cine_k > 0.0:
			var f: Vector2 = cine_focus if cine_focus != null else base
			base = base.lerp(f, smoothstep(0.0, 1.0, _cine_k))
		if not _snap_ready: _pos = base; _snap_ready = true
		_pos = _pos.lerp(base, clampf(delta * 8.0, 0, 1))
		global_position = _pos.round()
	var off := Vector2.ZERO
	if motion:
		var bp: Array = c.breathe_period
		var a := float(c.breathe_px)
		off = Vector2(sin(_t * TAU / float(bp[0])), sin(_t * TAU / float(bp[1]) + 1.3)) * a
	var s := Fx.shake_strength
	if s > 0.2: off += Vector2(randf_range(-s, s), randf_range(-s, s))
	offset = off.round()
