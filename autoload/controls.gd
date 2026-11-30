extends Node
## 조작 방식 계층 (docs/CONTROLS.md): PC 는 AOS 방식, 모바일은 가상 조이스틱·터치 버튼.
## 전투 규칙(GDD 5장)은 그대로이고, 여기서는 '어느 쪽으로 움직이고 어느 쪽을 겨누는가'만 정한다.
## Player 는 movement() 와 intended_aim() / aim_point() 만 묻는다.

signal mode_changed(mode: String)

var mode := "pc"                  # pc / mobile
var joystick := Vector2.ZERO      # 모바일 조이스틱 (-1~1)
var path := PackedVector2Array()  # 클릭 이동 경로 (월드 좌표)
var target_enemy: Node = null     # 우클릭한 몬스터: 사거리까지 다가가 기본 공격
var move_held := false
var aim_dir_override = null       # 모바일 스킬 드래그 조준 (한 번 쓰고 지움)
var aim_point_override = null
var pathing := Pathing.new()
var _repath_t := 0.0
var _move_target := Vector2.ZERO
var _attack_tap_t := 0.0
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
	move_held = false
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

## UI 가 처리하지 않은 마우스만 여기로 온다 (창·버튼 위 클릭은 게임 입력이 아님)
func _unhandled_input(event: InputEvent) -> void:
	if mode != "pc" or not event is InputEventMouseButton or event.device == InputEvent.DEVICE_ID_EMULATION: return
	if get_tree().paused or InputManager.blocked or Game.player == null or not Game.player.is_inside_tree(): return
	# 6단계: 좌·우 클릭 모두 이동 (누르고 있으면 커서를 따라감), 몬스터 위면 다가가 공격. 공격은 Space.
	if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
		move_held = event.pressed
		if event.pressed:
			_order_at(cursor_world(), true)
		get_viewport().set_input_as_handled()

func cursor_world() -> Vector2:
	var vp := get_viewport()
	return vp.get_canvas_transform().affine_inverse() * vp.get_mouse_position()

## 클릭 명령: 몬스터 위면 공격 목표, 아니면 그 지점으로 이동
func _order_at(p: Vector2, show_marker: bool) -> void:
	var e := enemy_at(p)
	if e:
		target_enemy = e
		path = PackedVector2Array()
		if show_marker: Fx.marker(e.global_position, "enemy", e)
		return
	target_enemy = null
	move_to(p, show_marker)

func move_to(p: Vector2, show_marker := true) -> void:
	_move_target = p
	var pl: Node2D = Game.player
	path = pathing.find(pl.global_position, p) if pl else PackedVector2Array()
	if show_marker:
		# 갈 수 없는 곳을 누르면 갈 수 있는 가장 가까운 곳에 옅은 표시
		var end: Vector2 = path[path.size() - 1] if not path.is_empty() else p
		Fx.marker(p if end.distance_to(p) < 6.0 else end, "move" if end.distance_to(p) < 6.0 else "near")

func enemy_at(p: Vector2) -> Node:
	var best: Node = null
	var bd := 14.0
	for e in Game.enemies():
		if e.dead: continue
		var d: float = (e.global_position + e.hurt_offset()).distance_to(p)
		if d < bd: best = e; bd = d
	return best

func clear_path() -> void:
	path = PackedVector2Array()
	target_enemy = null

# ---------- 플레이어가 묻는 것 ----------
## 이번 프레임 이동 방향 (키보드·조이스틱이 우선, 없으면 클릭 경로)
func movement(p: Node2D) -> Vector2:
	var kb := InputManager.move_vector()
	var v := kb if kb != Vector2.ZERO else joystick
	if v != Vector2.ZERO:
		clear_path()
		return v.limit_length(1.0)
	if target_enemy != null:
		if not is_instance_valid(target_enemy) or target_enemy.dead:
			target_enemy = null
			return Vector2.ZERO
		var d := p.global_position.distance_to(target_enemy.global_position)
		if d <= attack_reach(p, target_enemy):
			path = PackedVector2Array()
			_attack_tap_t -= get_physics_process_delta_time()
			if _attack_tap_t <= 0.0 and not InputManager.buffered("attack"):
				_attack_tap_t = 0.12
				InputManager.virtual_tap("attack")
			return Vector2.ZERO
		_repath_t -= get_physics_process_delta_time()
		if _repath_t <= 0.0 or path.is_empty():
			_repath_t = 0.3
			path = pathing.find(p.global_position, target_enemy.global_position)
	if path.is_empty(): return Vector2.ZERO
	while not path.is_empty() and p.global_position.distance_to(path[0]) < 3.0:
		path.remove_at(0)
	if path.is_empty(): return Vector2.ZERO
	var to: Vector2 = path[0] - p.global_position
	# 마지막 지점에 가까우면 천천히 (지나치지 않게)
	return to.normalized() * (clampf(to.length() / 6.0, 0.35, 1.0) if path.size() == 1 else 1.0)

## 기본 공격 사거리 (근접은 붙어서, 활·지팡이는 사거리 안에서)
func attack_reach(p: Node, e: Node) -> float:
	var cd: Dictionary = Game.data.class_data()
	var tile := float(Data.bal("tile", 16))
	var r := float(cd.range) * tile
	if Game.data.weapon_class() in ["bow", "staff"]: return r * 0.85
	return r + float(e.hurt_radius) + 2.0

## 공격·스킬을 겨눌 방향
func intended_aim(p: Node2D, fallback: Vector2) -> Vector2:
	if aim_dir_override != null: return aim_dir_override
	if target_enemy != null and is_instance_valid(target_enemy) and not target_enemy.dead:
		return (target_enemy.global_position - p.global_position).normalized()
	if mode == "pc":
		var to := cursor_world() - (p.global_position + Vector2(0, -8))
		if to.length() > 4.0: return to.normalized()
		return fallback
	# 모바일: 근처 적을 PC 보다 넓게 자동으로 바라본다
	var e := Combat.nearest(p.global_position, float(Data.bal("control.mobile_target_range", 140)))
	if e: return (e.global_position - p.global_position).normalized()
	return fallback

## 범위 지정 스킬의 위치 (없으면 null → 스킬이 스스로 정함)
func aim_point(p: Node2D, max_dist: float):
	var pt = null
	if aim_point_override != null: pt = aim_point_override
	elif mode == "pc": pt = cursor_world()
	elif target_enemy != null and is_instance_valid(target_enemy): pt = target_enemy.global_position
	if pt == null: return null
	var d: Vector2 = pt - p.global_position
	return p.global_position + d.limit_length(max_dist)

func aim_assist_angle() -> float:
	return float(Data.bal("control.mobile_aim_assist_angle", 60)) if mode == "mobile" else float(Data.bal("control.aim_assist_angle", 30))

func aim_assist_range(base: float) -> float:
	return maxf(base, float(Data.bal("control.mobile_target_range", 140))) if mode == "mobile" else base

func consume_aim_override() -> void:
	aim_dir_override = null
	aim_point_override = null

## PC '키를 누르면 범위 표시, 떼면 시전' 설정이고 위치 지정 스킬이면 true
func wants_release_cast(skill_id: String) -> bool:
	return mode == "pc" and Settings.get_value("control", "cast_mode", "instant") == "release" and SkillExecutor.is_targeted(skill_id)

## 캐릭터가 항상 커서를 바라보는 옵션
func face_cursor() -> bool:
	return mode == "pc" and Settings.get_value("control", "face_cursor", false)

# ---------- 매 프레임 ----------
func _physics_process(delta: float) -> void:
	if mode == "pc" and move_held and Game.player and not get_tree().paused:
		_repath_t -= delta
		if _repath_t <= 0.0 and target_enemy == null:
			_repath_t = 0.12
			_order_at(cursor_world(), false)
	_auto_quality(delta)
	_update_pending_indicator()
	_update_cursor()

## 픽셀 커서 (원칙 0): 보통 = 계단 화살표, 몬스터 위 = 마젠타 괄호. 화면 배율만큼 최근접으로 키운다.
var _cursor_kind := ""
var _cursor_scale := 0
func _update_cursor() -> void:
	if mode != "pc" or DisplayServer.get_name() == "headless": return
	var k := "cursor"
	if Game.player and not get_tree().paused and enemy_at(cursor_world()) != null: k = "cursor_attack"
	var sc := clampi(int(floor(float(get_window().size.y) / 360.0)), 1, 4)
	if k == _cursor_kind and sc == _cursor_scale: return
	_cursor_kind = k; _cursor_scale = sc
	var img: Image = load("res://assets/sprites/ui/%s.png" % k).get_image()
	img.resize(img.get_width() * sc, img.get_height() * sc, Image.INTERPOLATE_NEAREST)
	var hot := Vector2.ZERO if k == "cursor" else Vector2(img.get_width(), img.get_height()) / 2
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), Input.CURSOR_ARROW, hot)

## PC '누르면 범위 표시, 떼면 시전': 누르고 있는 동안 커서 위치에 범위 원
func _update_pending_indicator() -> void:
	var pl = Game.player
	if mode != "pc" or pl == null or not is_instance_valid(pl) or not "pending_cast" in pl or pl.pending_cast.is_empty():
		if mode == "pc": indicator.hide_it()
		return
	var s: Dictionary = Data.skills[pl.pending_cast.id]
	var prm := SkillExecutor.params_for(s, Game.data.skill_level(s.id))
	var tile := float(Data.bal("tile", 16))
	var dist := (float(prm.get("distance", 4)) + 2.0) * tile
	var pt = aim_point(pl, dist)
	indicator.show_point(pl.global_position, pt, float(prm.get("radius", 1.5)) * tile)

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
	move_held = false
	if Game.ui and Game.ui.pause_menu and not get_tree().paused:
		Game.ui.pause_menu.open()

## 구역이 바뀌면 길찾기 격자를 다시 굽는다 (오브젝트 충돌체가 생긴 뒤)
func rebuild_pathing() -> void:
	clear_path()
	await get_tree().process_frame
	await get_tree().physics_frame
	if Game.world and Game.world.has_method("bounds"):
		pathing.build(Game.world, Game.world.bounds())
