extends Node
## 조작 방식 계층 (docs/CONTROLS.md): 7단계부터 PC 는 키보드 조작(방향키 8방향, 바라보는 방향으로 공격·스킬),
## 마우스는 창·메뉴·인벤토리 같은 UI 에만 쓴다. 모바일은 가상 조이스틱·터치 버튼.
## 전투 규칙(GDD 5장)은 그대로이고, 여기서는 '어느 쪽으로 움직이고 어느 쪽을 겨누는가'만 정한다.
## Player 는 movement() 와 intended_aim() / aim_point() 만 묻는다.

signal mode_changed(mode: String)

var mode := "pc"                  # pc / mobile
var joystick := Vector2.ZERO      # 모바일 조이스틱 (-1~1)
var aim_dir_override = null       # 모바일 스킬 드래그 조준 (한 번 쓰고 지움)
var aim_point_override = null
var _fps_low_t := 0.0
var _first_input := false
var _js_cb                        # 웹: visibilitychange 콜백 (가비지 컬렉션 방지)
var indicator: AimIndicator
var _ind_layer: CanvasLayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var forced: String = Settings.get_value("control", "input_mode", "auto")
	if forced == "mobile" or (forced == "auto" and _looks_mobile()): _set_mode("mobile", false)
	if OS.has_feature("web"): _hook_web_visibility()
	_ind_layer = CanvasLayer.new()
	_ind_layer.layer = 1
	_ind_layer.follow_viewport_enabled = true
	add_child(_ind_layer)
	indicator = AimIndicator.new()
	_ind_layer.add_child(indicator)

func _looks_mobile() -> bool:
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"): return true
	return DisplayServer.is_touchscreen_available() and OS.has_feature("web") and _web_is_mobile()

func _web_is_mobile() -> bool:
	if not OS.has_feature("web"): return false
	var ua = JavaScriptBridge.eval("navigator.userAgent", true)
	return ua is String and (ua.contains("Android") or ua.contains("iPhone") or ua.contains("iPad") or ua.contains("Mobile"))

## 노치·둥근 모서리를 피할 화면 여백 (뷰포트 픽셀). position = 왼쪽·위, end = 오른쪽·아래.
var _safe_cache := Rect2()
var _safe_t := -1.0
func safe_margins() -> Rect2:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _safe_t < 1.0: return _safe_cache
	_safe_t = now
	var vs := get_viewport().get_visible_rect().size
	var r := Rect2()
	if OS.has_feature("web"):
		var js = JavaScriptBridge.eval("(function(){var d=document.createElement('div');d.style.cssText='position:fixed;left:0;top:0;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';document.body.appendChild(d);var c=getComputedStyle(d);var v=[c.paddingLeft,c.paddingTop,c.paddingRight,c.paddingBottom].map(parseFloat);d.remove();return v.join(',')+','+window.innerWidth;})()", true)
		if js is String:
			var a: PackedStringArray = js.split(",")
			if a.size() == 5 and float(a[4]) > 0:
				var k := vs.x / float(a[4])
				r = Rect2(float(a[0]) * k, float(a[1]) * k, float(a[2]) * k, float(a[3]) * k)
	elif OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var scr := DisplayServer.screen_get_size()
		if scr.x > 0:
			var k := vs.x / float(scr.x)
			r = Rect2(safe.position.x * k, safe.position.y * k, (scr.x - safe.end.x) * k, (scr.y - safe.end.y) * k)
	_safe_cache = r
	return r

func is_mobile() -> bool:
	return mode == "mobile"

func _set_mode(m: String, notify := true) -> void:
	if m == mode: return
	mode = m
	InputManager.release_all_virtual()
	joystick = Vector2.ZERO
	# 모바일은 처음 한 번 그래픽 품질을 '낮음'으로 시작한다 (사용자가 바꾼 적이 없을 때)
	if m == "mobile" and not Settings.cfg.has_section_key("graphics", "quality"):
		Settings.set_value("graphics", "quality", "low")
		Settings.set_value("graphics", "auto_quality", true)
	mode_changed.emit(m)
	if notify and Game.ui: Game.ui.show_notice("모바일 조작으로 바꿨습니다" if m == "mobile" else "PC 조작으로 바꿨습니다", UITheme.CRYSTAL)

# ---------- 입력 장치 판별 ----------
func _input(event: InputEvent) -> void:
	if not _first_input and (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey):
		_first_input = true
		Audio.unlock()      # 브라우저: 첫 터치·클릭 뒤에 소리를 켠다
	var forced: String = Settings.get_value("control", "input_mode", "auto")
	if forced != "auto":
		if forced != mode: _set_mode(forced)
		return
	if event is InputEventScreenTouch and event.pressed:
		InputManager.last_device = "touch"
		_set_mode("mobile")
	elif event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		InputManager.last_device = "mouse"
		_set_mode("pc")
	elif event is InputEventKey and event.pressed and not event.echo:
		InputManager.last_device = "keyboard"
		_set_mode("pc")

# ---------- 플레이어가 묻는 것 ----------
## 이번 프레임 이동 방향 (키보드 방향키·WASD, 모바일 조이스틱)
func movement(_p: Node2D) -> Vector2:
	var kb := InputManager.move_vector()
	var v := kb if kb != Vector2.ZERO else joystick
	return v.limit_length(1.0)

## 공격·스킬을 겨눌 방향: 누르고 있는 방향키 → 바라보는 방향 (fallback). 바라보는 방향 ±30° 안의 가장 가까운 적으로
## 보정하는 것은 공격·스킬 쪽(Combat.aim_target)에서. 모바일은 가까운 적을 PC 보다 넓게 자동으로 바라본다.
func intended_aim(p: Node2D, fallback: Vector2) -> Vector2:
	if aim_dir_override != null: return aim_dir_override
	if mode == "mobile":
		var e := Combat.nearest(p.global_position, float(Data.bal("control.mobile_target_range", 140)))
		if e: return (e.global_position - p.global_position).normalized()
	return fallback

## 범위 지정 스킬의 위치: 모바일 드래그 조준만 직접 정한다. 아니면 null → 스킬이 '조준 보정된 적 위치,
## 없으면 바라보는 방향 앞 일정 거리'로 정한다 (SkillRun._target_point)
func aim_point(p: Node2D, max_dist: float):
	if aim_point_override == null: return null
	var d: Vector2 = aim_point_override - p.global_position
	return p.global_position + d.limit_length(max_dist)

func aim_assist_angle() -> float:
	return float(Data.bal("control.mobile_aim_assist_angle", 60)) if mode == "mobile" else float(Data.bal("control.aim_assist_angle", 30))

func aim_assist_range(base: float) -> float:
	return maxf(base, float(Data.bal("control.mobile_target_range", 140))) if mode == "mobile" else base

func consume_aim_override() -> void:
	aim_dir_override = null
	aim_point_override = null


# ---------- 매 프레임 ----------
func _physics_process(delta: float) -> void:
	_auto_quality(delta)

## fps 가 낮으면 그래픽 품질을 한 단계 낮춘다 (설정 '자동 품질')
func _auto_quality(delta: float) -> void:
	if not Settings.get_value("graphics", "auto_quality", false) or get_tree().paused: return
	if Engine.get_frames_per_second() < int(Data.bal("control.auto_quality_fps", 40)):
		_fps_low_t += delta
	else:
		_fps_low_t = maxf(0.0, _fps_low_t - delta * 2.0)
	if _fps_low_t > 5.0:
		_fps_low_t = -10.0
		var q: String = Settings.get_value("graphics", "quality", "high")
		var lower := {"high": "mid", "mid": "low"}.get(q, "")
		if lower != "":
			Settings.set_value("graphics", "quality", lower)
			if Game.ui: Game.ui.show_notice("화면이 끊겨 그래픽 품질을 '%s'(으)로 낮췄습니다" % {"mid": "중간", "low": "낮음"}[lower], UITheme.TEXT_DIM)

# ---------- 백그라운드 자동 일시정지 ----------
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_auto_pause()

func _hook_web_visibility() -> void:
	_js_cb = JavaScriptBridge.create_callback(func(_args):
		var hidden = JavaScriptBridge.eval("document.hidden", true)
		if hidden: _auto_pause())
	var doc = JavaScriptBridge.get_interface("document")
	if doc: doc.addEventListener("visibilitychange", _js_cb)

func _auto_pause() -> void:
	InputManager.release_all_virtual()
	joystick = Vector2.ZERO
	if Game.ui and Game.ui.pause_menu and not get_tree().paused:
		Game.ui.pause_menu.open()
