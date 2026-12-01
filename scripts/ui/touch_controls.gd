class_name TouchControls
extends Control
## 모바일 터치 조작 (docs/CONTROLS.md): 왼쪽 아래 가상 조이스틱, 오른쪽 아래 공격(크게)·스킬 6·대시·패링·물약,
## 가까이 가면 뜨는 상호작용 버튼, 위쪽 메뉴 버튼. 여러 손가락을 동시에 처리하려고 터치를 직접 받는다.
## 스킬 버튼: 탭 = 가장 가까운 적 자동 조준, 누른 채 드래그 = 방향·위치 직접 조준(떼면 시전), 위쪽 '취소' 영역에서 떼면 취소.
## 편집 모드(버튼 배치 설정)에서는 끌어서 위치, 크기 60~150%, 투명도, 안내선·스냅, 겹침 경고, 프리셋 3개.

const ACTIONS := {"attack": "attack", "dash": "dash", "parry": "parry", "potion": "item_potion", "interact": "interact",
	"skill_1": "slot_1", "skill_2": "slot_2", "skill_3": "slot_3", "skill_4": "slot_4",
	"skill_5": "slot_5", "skill_6": "slot_6", "skill_7": "slot_7", "skill_8": "slot_8"}
const NAMES := {"joystick": "이동", "attack": "공격", "dash": "대시", "parry": "패링", "potion": "물약", "interact": "상호작용",
	"skill_1": "스킬1", "skill_2": "스킬2", "skill_3": "스킬3", "skill_4": "스킬4", "skill_5": "스킬5", "skill_6": "스킬6", "skill_7": "스킬7", "skill_8": "스킬8"}
const DRAG_DEADZONE := 10.0
const AIM_DRAG_FULL := 70.0           # 이만큼 끌면 스킬 최대 사거리

var ui: UIRoot
var layout := {}                      # id -> {anchor, offset(Vector2), r, scale, alpha}
var fingers := {}                     # 손가락 index -> {kind, id, start, pos, aiming}
var joy_center := Vector2.ZERO
var joy_active := false
var joy_knob := Vector2.ZERO
var menu_bar: HBoxContainer
var cancel_rect := Rect2()
var aiming_id := ""
var editing := false
var edit_sel := ""
var edit_drag := false
var edit_bar: PanelContainer
var size_slider: HSlider
var alpha_slider: HSlider
var warn_label: Label
var _guides: Array = []
var _blink := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_layout()
	_build_menu_bar()
	_build_edit_bar()
	Controls.mode_changed.connect(func(_m): _refresh_visible())
	_refresh_visible()

# ---------- 배치 데이터 ----------
static func default_layout() -> Dictionary:
	var d := {}
	d["joystick"] = {"anchor": "bl", "offset": Vector2(80, -80), "r": 42.0}
	var atk := Vector2(-62, -62)
	d["attack"] = {"anchor": "br", "offset": atk, "r": 30.0}
	# 7단계: 스킬 8칸 — 안쪽 고리 대시·스킬1~4·패링, 바깥 고리 스킬5~8·물약
	var ring1 := [["dash", 178.0, 19.0], ["skill_1", 202.0, 16.0], ["skill_2", 226.0, 16.0], ["skill_3", 250.0, 16.0], ["skill_4", 274.0, 16.0], ["parry", 298.0, 15.0]]
	for e in ring1: d[e[0]] = {"anchor": "br", "offset": atk + Vector2.from_angle(deg_to_rad(e[1])) * 80.0, "r": e[2]}
	var ring2 := [["skill_5", 192.0, 15.0], ["skill_6", 212.0, 15.0], ["skill_7", 232.0, 15.0], ["skill_8", 252.0, 15.0], ["potion", 274.0, 14.0]]
	for e in ring2: d[e[0]] = {"anchor": "br", "offset": atk + Vector2.from_angle(deg_to_rad(e[1])) * 124.0, "r": e[2]}
	d["interact"] = {"anchor": "bl", "offset": Vector2(160, -64), "r": 22.0}
	for k in d:
		d[k]["scale"] = 1.0
		d[k]["alpha"] = 0.85
	return d

func load_layout() -> void:
	layout = default_layout()
	var saved = Settings.get_value("touch", "layout", {})
	if saved is Dictionary: _merge(saved)

func _merge(saved: Dictionary) -> void:
	for k in saved:
		if not layout.has(k): continue
		var e: Dictionary = saved[k]
		if e.has("offset"): layout[k].offset = Vector2(e.offset[0], e.offset[1]) if e.offset is Array else e.offset
		layout[k].scale = clampf(float(e.get("scale", 1.0)), 0.6, 1.5)
		layout[k].alpha = clampf(float(e.get("alpha", 0.85)), 0.2, 1.0)

func serialize() -> Dictionary:
	var out := {}
	for k in layout:
		out[k] = {"offset": [layout[k].offset.x, layout[k].offset.y], "scale": layout[k].scale, "alpha": layout[k].alpha}
	return out

func save_layout() -> void:
	Settings.set_value("touch", "layout", serialize())

func center_of(id: String) -> Vector2:
	var e: Dictionary = layout[id]
	var vs := get_viewport_rect().size
	var m := Controls.safe_margins()
	var base := Vector2(m.position.x, vs.y - m.end.y) if e.anchor == "bl" else Vector2(vs.x - m.end.x, vs.y - m.end.y)
	return base + e.offset

func radius_of(id: String) -> float:
	return float(layout[id].r) * float(layout[id].scale)

func _refresh_visible() -> void:
	visible = Controls.is_mobile()
	if menu_bar: menu_bar.visible = visible and not editing
	queue_redraw()

func _blocked() -> bool:
	if editing or not visible or get_tree().paused: return true
	for w in ui.windows.values():
		if w.visible: return true
	return DebugConsole.panel.visible

# ---------- 위쪽 메뉴 버튼 ----------
func _build_menu_bar() -> void:
	menu_bar = HBoxContainer.new()
	menu_bar.add_theme_constant_override("separation", 3)
	add_child(menu_bar)
	for b in [["가방", "inventory"], ["장비", "equipment"], ["스킬", "skills"], ["스탯", "stats"], ["지도", "worldmap"], ["≡", "menu"]]:
		var btn := UITheme.button(b[0], func(): _menu(b[1]), 11)
		btn.custom_minimum_size = Vector2(38, 30)
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		menu_bar.add_child(btn)

func _menu(id: String) -> void:
	if id == "menu":
		ui.pause_menu.open(); return
	var w: GameWindow = ui.window(id)
	if w: w.toggle()

func _process(delta: float) -> void:
	_blink += delta
	if not visible: return
	var vs := get_viewport_rect().size
	var m := Controls.safe_margins()
	menu_bar.size = menu_bar.get_combined_minimum_size()
	menu_bar.position = Vector2(vs.x / 2 - menu_bar.size.x / 2, 4 + m.position.y).round()
	cancel_rect = Rect2(vs.x / 2 - 44, 40 + m.position.y, 88, 34)
	var any_window := ui.windows.values().any(func(w): return w.visible)
	modulate.a = 0.0 if any_window and not editing else 1.0     # 창이 열려 있으면 버튼을 숨긴다
	menu_bar.visible = not editing and not any_window
	if _blocked() and not editing:
		if not fingers.is_empty(): _release_all()
	queue_redraw()

func _release_all() -> void:
	fingers.clear()
	joy_active = false
	Controls.joystick = Vector2.ZERO
	InputManager.release_all_virtual()
	aiming_id = ""
	Controls.indicator.hide_it()

# ---------- 터치 처리 ----------
func _input(event: InputEvent) -> void:
	if editing:
		_edit_input(event); return
	if _blocked(): return
	if event is InputEventScreenTouch:
		if event.pressed: _touch_down(event.index, event.position)
		else: _touch_up(event.index, event.position)
	elif event is InputEventScreenDrag:
		_touch_move(event.index, event.position)

func _hit(p: Vector2) -> String:
	var best := ""
	var bd := 9999.0
	for id in layout:
		if id == "joystick": continue
		if id == "interact" and not _interact_available(): continue
		var d := p.distance_to(center_of(id))
		if d <= radius_of(id) + 6 and d < bd: best = id; bd = d
	return best

func _on_menu_bar(p: Vector2) -> bool:
	return menu_bar.visible and Rect2(menu_bar.position, menu_bar.size).grow(2).has_point(p)

func _touch_down(i: int, p: Vector2) -> void:
	if _on_menu_bar(p): return
	var id := _hit(p)
	if id != "":
		fingers[i] = {"kind": "button", "id": id, "start": p, "pos": p, "aiming": false}
		match id:
			"attack": InputManager.virtual_press("attack")
			"dash", "parry", "potion", "interact": InputManager.virtual_tap(ACTIONS[id])
		get_viewport().set_input_as_handled()
		return
	# 조이스틱: 따라오는 방식(왼쪽 절반 아무 곳) / 고정 방식(그 자리 근처)
	var vs := get_viewport_rect().size
	var floating: bool = Settings.get_value("control", "joystick", "floating") == "floating"
	var jc := center_of("joystick")
	if (floating and p.x < vs.x * 0.45 and p.y > vs.y * 0.3) or p.distance_to(jc) <= radius_of("joystick") * 1.5:
		fingers[i] = {"kind": "joy", "id": "joystick", "start": p, "pos": p}
		joy_active = true
		joy_center = p if floating else jc
		_update_joy(p)
		get_viewport().set_input_as_handled()

func _touch_move(i: int, p: Vector2) -> void:
	if not fingers.has(i): return
	var f: Dictionary = fingers[i]
	f.pos = p
	if f.kind == "joy":
		_update_joy(p)
	elif f.id.begins_with("skill") or f.id.begins_with("chrono"):
		if not f.aiming and p.distance_to(f.start) > DRAG_DEADZONE:
			f.aiming = true
			aiming_id = f.id
		if f.aiming: _update_aim(f)
	get_viewport().set_input_as_handled()

func _touch_up(i: int, p: Vector2) -> void:
	if not fingers.has(i): return
	var f: Dictionary = fingers[i]
	fingers.erase(i)
	if f.kind == "joy":
		joy_active = false
		Controls.joystick = Vector2.ZERO
	elif f.id == "attack":
		InputManager.virtual_release("attack")
	elif f.id.begins_with("skill") or f.id.begins_with("chrono"):
		_release_skill(f, p)
	get_viewport().set_input_as_handled()

func _update_joy(p: Vector2) -> void:
	var r := radius_of("joystick")
	var v := p - joy_center
	if v.length() > r: v = v.normalized() * r
	joy_knob = v
	Controls.joystick = v / r if v.length() > r * 0.18 else Vector2.ZERO

func _skill_of(id: String) -> String:
	return Game.data.slot_skill(ACTIONS[id])

func _skill_reach(sid: String) -> float:
	var tile := float(Data.bal("tile", 16))
	var s: Dictionary = Data.skills.get(sid, {})
	var prm := SkillExecutor.params_for(s, maxi(1, Game.data.skill_level(sid)))
	return (float(prm.get("distance", prm.get("range", prm.get("length", 5)))) + 1.0) * tile

func _update_aim(f: Dictionary) -> void:
	var pl: Player = Game.player
	var sid := _skill_of(f.id)
	if pl == null or sid == "": return
	var v: Vector2 = f.pos - center_of(f.id)
	Controls.indicator.cancel = cancel_rect.has_point(f.pos)
	if SkillExecutor.is_targeted(sid):
		var reach := _skill_reach(sid)
		var pt := pl.global_position + v / AIM_DRAG_FULL * reach
		if pt.distance_to(pl.global_position) > reach: pt = pl.global_position + (pt - pl.global_position).normalized() * reach
		var prm := SkillExecutor.params_for(Data.skills[sid], maxi(1, Game.data.skill_level(sid)))
		Controls.indicator.show_point(pl.global_position, pt, float(prm.get("radius", 1.5)) * 16.0)
	else:
		Controls.indicator.show_dir(pl.global_position, v, minf(_skill_reach(sid), 110.0))

func _release_skill(f: Dictionary, p: Vector2) -> void:
	var sid := _skill_of(f.id)
	var ind := Controls.indicator
	aiming_id = ""
	if f.aiming:
		var cancelled := cancel_rect.has_point(p)
		var was_point = ind.point
		var was_dir: Vector2 = ind.dir
		ind.hide_it()
		ind.cancel = false
		if cancelled or sid == "": return
		if was_point != null: Controls.aim_point_override = was_point
		Controls.aim_dir_override = was_dir if was_point == null else (was_point - Game.player.global_position).normalized()
	elif sid != "":
		# 탭: 가장 가까운 적에게 자동 조준
		var e := Combat.nearest(Game.player.global_position, maxf(_skill_reach(sid), float(Data.bal("control.mobile_target_range", 140))))
		if e:
			Controls.aim_dir_override = (e.global_position - Game.player.global_position).normalized()
			if SkillExecutor.is_targeted(sid): Controls.aim_point_override = e.global_position
	InputManager.virtual_tap(ACTIONS[f.id])

func _interact_available() -> bool:
	return Game.player != null and is_instance_valid(Game.player) and Game.player.is_inside_tree() and Game.player.find_interact_target() != null

# ---------- 그리기 ----------
func _draw() -> void:
	if not visible: return
	UITheme.fonts()
	var pd := Game.data
	var pl: Player = Game.player
	for id in layout:
		if id == "joystick":
			_draw_joystick()
			continue
		if id == "interact" and not editing and not _interact_available(): continue
		var c := center_of(id)
		var r := radius_of(id)
		var a: float = layout[id].alpha
		var pressed := fingers.values().any(func(f): return f.id == id)
		_relic_button(c, r, a, pressed)
		var icon: Texture2D = null
		var dim := false
		var cd_ratio := 0.0
		var count := ""
		match id:
			"attack":
				var w := pd.weapon()
				icon = SpriteFactory.item_icon(w.id) if not w.is_empty() else SpriteFactory.action_icon("attack")
			"dash":
				icon = SpriteFactory.action_icon("dash")
				if pl:
					count = str(int(pl.dash_charges))
					dim = pl.dash_charges < 1.0
					cd_ratio = 1.0 - fmod(pl.dash_charges, 1.0) if pl.dash_charges < pl.max_dash_charges() else 0.0
			"parry":
				icon = SpriteFactory.action_icon("parry")
				if pl: cd_ratio = pl.parry_cd / float(Data.bal("control.parry.cooldown"))
			"potion":
				icon = SpriteFactory.item_icon("potion"); count = str(pd.potion_charges); dim = pd.potion_charges <= 0
			"interact":
				icon = SpriteFactory.action_icon("interact")
			_:
				var sid := _skill_of(id)
				if sid != "":
					icon = SpriteFactory.skill_icon(sid)
					dim = pd.stamina < float(Data.skills[sid].stamina)
					if pl:
						var left: float = pl.cooldowns.get(sid, 0.0)
						var charges := int(pl.skill_charges.get(sid, 0))
						if left > 0 and charges <= 0: cd_ratio = left / maxf(0.01, pl.cooldown_total.get(sid, 1.0))
						if charges > 0: count = str(charges + 1)
		if icon:
			var k := clampf(r / 12.0, 1.0, 2.5)
			var isz := icon.get_size() * k
			draw_texture_rect(icon, Rect2(c - isz / 2, isz), false, Color(1, 1, 1, a) if not dim else Color(0.4, 0.4, 0.45, a))
		if cd_ratio > 0.001:
			# 사각 덮개 (팔각 버튼 안쪽 정사각형, 위에서 아래로 줄어듦)
			var side := roundf(r * 1.4)
			var hgt := roundf(side * cd_ratio)
			var top := (c + Vector2(-side / 2, side / 2 - hgt)).round()
			draw_rect(Rect2(top, Vector2(side, hgt)), Color(0, 0, 0, 0.55))
			draw_rect(Rect2(top, Vector2(side, 1)), Color(0.34, 0.85, 0.78, 0.7))
		if count != "":
			var cp := c + Vector2(r * 0.35, r * 0.85)
			draw_string(UITheme.font_small, cp + Vector2(1, 1), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0.04, 0.8))
			draw_string_outline(UITheme.font_small, cp, count, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, Color(0.02, 0.02, 0.06, 0.7))
			draw_string(UITheme.font_small, cp, count, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
		if editing: _draw_edit_marks(id, c, r)
	if aiming_id != "" and not editing:
		var hot := Controls.indicator.cancel
		draw_style_box(UITheme.tex_box("tip", 6, 0, Color(1, 0.6, 0.6) if hot else Color.WHITE), cancel_rect)
		draw_rect(cancel_rect.grow(-3), Color(0.6, 0.1, 0.1, 0.45 if hot else 0.2))
		draw_string(UITheme.font, cancel_rect.position + Vector2(0, 22), "✕ 취소", HORIZONTAL_ALIGNMENT_CENTER, cancel_rect.size.x, 12, Color.WHITE)
	if editing: _draw_guides()

## 메리디안 유물 버튼 (14단계 [5]: 도트가 아니라 화면 해상도의 매끈한 각진 사각 — 모서리 깎은 팔각):
## 반투명 남색 채움 + 어두운 바깥선 + 얇은 청록 테두리 + 안쪽 남색 선, 네 모서리에 작은 마름모 빛.
## 누르면 테두리가 결정빛이 되고 안쪽에 부드러운 빛이 퍼진다. 크기·터치 영역은 그대로
func _relic_button(c: Vector2, r: float, a: float, pressed: bool, fill_a := 0.55) -> void:
	var cut := r * 0.38
	Smooth.fill(self, Smooth.chamfer_pts(c, r, cut), Color(0.07, 0.08, 0.2, (fill_a if not pressed else 0.82) * a))
	if pressed: Smooth.glow(self, func(k): return Smooth.chamfer_pts(c, r * 0.7 * k, cut * 0.7 * k), Color(0.75, 0.95, 1.0, 0.5 * a))
	Smooth.outline(self, Smooth.chamfer_pts(c, r + 1.5, cut + 0.6), Color(0.02, 0.02, 0.06, 0.6 * a), 1.0)
	Smooth.outline(self, Smooth.chamfer_pts(c, r, cut), (Color(0.84, 0.96, 1.0, 0.95 * a) if pressed else Color(0.34, 0.85, 0.78, 0.85 * a)), 1.5)
	Smooth.outline(self, Smooth.chamfer_pts(c, r - 3.0, maxf(1.0, cut - 1.2)), Color(0.3, 0.36, 0.62, 0.55 * a), 1.0)
	for k in 4:
		var p := c + Vector2.from_angle(k * PI / 2 - PI / 2) * r
		Smooth.fill(self, Smooth.diamond_pts(p, 1.8, 1.8), Color(0.8, 0.97, 1.0, 0.9 * a))

func _draw_joystick() -> void:
	var r := radius_of("joystick")
	var a: float = layout.joystick.alpha
	var floating: bool = Settings.get_value("control", "joystick", "floating") == "floating"
	var c := joy_center if joy_active else center_of("joystick")
	if floating and not joy_active and not editing: a *= 0.45
	_relic_button(c, r, a * 0.75, false, 0.35)
	var knob := c + (joy_knob if joy_active else Vector2.ZERO)
	# 손잡이: 마름모 (매끈한 선, 안쪽에 부드러운 빛)
	var kr := r * 0.42
	Smooth.fill(self, Smooth.diamond_pts(knob, kr, kr), Color(0.3, 0.45, 0.7, 0.4 * a))
	Smooth.glow(self, func(k): return Smooth.diamond_pts(knob, kr * 0.6 * k, kr * 0.6 * k), Color(0.75, 0.95, 1.0, 0.35 * a), 3)
	Smooth.outline(self, Smooth.diamond_pts(knob, kr + 1.5, kr + 1.5), Color(0.02, 0.02, 0.06, 0.6 * a), 1.0)
	Smooth.outline(self, Smooth.diamond_pts(knob, kr, kr), Color(0.75, 0.95, 1.0, 0.9 * a), 1.5)
	if editing: _draw_edit_marks("joystick", center_of("joystick"), r)

# ---------- 편집 모드 (버튼 배치 설정) ----------
func open_editor() -> void:
	editing = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_release_all()
	edit_bar.visible = true
	menu_bar.visible = false
	edit_sel = ""
	_sync_sliders()
	move_to_front()
	queue_redraw()

func close_editor(save: bool) -> void:
	if save: save_layout()
	else: load_layout()
	editing = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	edit_bar.visible = false
	_refresh_visible()

func _build_edit_bar() -> void:
	edit_bar = PanelContainer.new()
	edit_bar.visible = false
	edit_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	edit_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	edit_bar.position = Vector2(140, 6)
	add_child(edit_bar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	edit_bar.add_child(v)
	var title := UITheme.label("버튼 배치 — 끌어서 옮기기, 눌러서 선택", 11, UITheme.GOLD.lightened(0.3))
	v.add_child(title)
	var r1 := HBoxContainer.new(); v.add_child(r1)
	r1.add_child(UITheme.label("크기", 10)); size_slider = _slider(0.6, 1.5, func(x): _set_sel("scale", x)); r1.add_child(size_slider)
	r1.add_child(UITheme.label("투명도", 10)); alpha_slider = _slider(0.2, 1.0, func(x): _set_sel("alpha", x)); r1.add_child(alpha_slider)
	var r2 := HBoxContainer.new(); v.add_child(r2)
	for i in 3:
		var n := i + 1
		r2.add_child(_big_button("프리셋%d 저장" % n, func(): Settings.set_value("touch", "preset_%d" % n, serialize()); ui.show_notice("프리셋 %d 에 저장" % n, UITheme.CRYSTAL)))
		r2.add_child(_big_button("불러오기", func(): _load_preset(n)))
	var r3 := HBoxContainer.new(); v.add_child(r3)
	r3.add_child(_big_button("기본값", func(): layout = default_layout(); _sync_sliders(); queue_redraw()))
	r3.add_child(_big_button("취소", func(): close_editor(false)))
	r3.add_child(_big_button("저장", func():
		if _overlaps().is_empty() or warn_label.has_meta("confirm"):
			warn_label.remove_meta("confirm"); close_editor(true); ui.show_notice("버튼 배치를 저장했습니다", UITheme.CRYSTAL)
		else:
			warn_label.set_meta("confirm", true); warn_label.text = "겹친 버튼이 있습니다. 그래도 저장하려면 한 번 더 누르세요"))
	warn_label = UITheme.label("", 10, UITheme.RED)
	v.add_child(warn_label)

func _big_button(t: String, cb: Callable) -> Button:
	var b := UITheme.button(t, cb, 10)
	b.custom_minimum_size = Vector2(0, 26)
	return b

func _slider(lo: float, hi: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo; s.max_value = hi; s.step = 0.05
	s.custom_minimum_size = Vector2(80, 22)
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(cb)
	return s

func _load_preset(n: int) -> void:
	var p = Settings.get_value("touch", "preset_%d" % n, null)
	if not p is Dictionary:
		ui.show_notice("프리셋 %d 이 비어 있습니다" % n, UITheme.TEXT_DIM); return
	layout = default_layout()
	_merge(p)
	_sync_sliders()
	queue_redraw()

func _set_sel(key: String, v: float) -> void:
	if edit_sel == "": return
	layout[edit_sel][key] = v
	queue_redraw()

func _sync_sliders() -> void:
	var has := edit_sel != ""
	size_slider.editable = has; alpha_slider.editable = has
	if has:
		size_slider.set_value_no_signal(layout[edit_sel].scale)
		alpha_slider.set_value_no_signal(layout[edit_sel].alpha)

func _edit_input(event: InputEvent) -> void:
	var bar_rect := Rect2(edit_bar.global_position, edit_bar.size)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if bar_rect.has_point(event.position): return
		if event.pressed:
			var best := ""
			var bd := 9999.0
			for id in layout:
				var d: float = event.position.distance_to(center_of(id))
				if d <= radius_of(id) + 8 and d < bd: best = id; bd = d
			edit_sel = best
			edit_drag = best != ""
			_sync_sliders()
		else:
			edit_drag = false
			_guides.clear()
		get_viewport().set_input_as_handled()
		queue_redraw()
	elif event is InputEventMouseMotion and edit_drag and edit_sel != "":
		_move_sel(event.position)
		get_viewport().set_input_as_handled()

## 끌기: 4px 격자 스냅 + 화면 가운데선·다른 버튼 중심선에 6px 안이면 붙는다 (안내선 표시)
func _move_sel(p: Vector2) -> void:
	var vs := get_viewport_rect().size
	var guides_x := [vs.x / 2, vs.x * 0.25, vs.x * 0.75]
	var guides_y := [vs.y / 2, vs.y - 60]
	for id in layout:
		if id == edit_sel: continue
		var c := center_of(id)
		guides_x.append(c.x); guides_y.append(c.y)
	_guides.clear()
	var q := p.snapped(Vector2(4, 4))
	for gx in guides_x:
		if absf(p.x - gx) < 6: q.x = gx; _guides.append([Vector2(gx, 0), Vector2(gx, vs.y)])
	for gy in guides_y:
		if absf(p.y - gy) < 6: q.y = gy; _guides.append([Vector2(0, gy), Vector2(vs.x, gy)])
	var r := radius_of(edit_sel)
	q.x = clampf(q.x, r, vs.x - r); q.y = clampf(q.y, r, vs.y - r)
	var e: Dictionary = layout[edit_sel]
	var m := Controls.safe_margins()
	var base := Vector2(m.position.x, vs.y - m.end.y) if e.anchor == "bl" else Vector2(vs.x - m.end.x, vs.y - m.end.y)
	e.offset = q - base
	queue_redraw()

func _overlaps() -> Array:
	var out := []
	var ids := layout.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var a: String = ids[i]
			var b: String = ids[j]
			if center_of(a).distance_to(center_of(b)) < radius_of(a) + radius_of(b) - 1:
				out.append([a, b])
	return out

func _draw_edit_marks(id: String, c: Vector2, r: float) -> void:
	var over := _overlaps().any(func(p): return id in p)
	var col := Color(1, 0.3, 0.3) if over else (UITheme.CRYSTAL if id == edit_sel else Color(1, 1, 1, 0.6))
	Smooth.outline(self, Smooth.chamfer_pts(c, r + 3, r * 0.4), col, 2.0 if id == edit_sel or over else 1.0)
	draw_string(UITheme.font_small, c + Vector2(-r, r + 11), NAMES.get(id, id), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 9, col)

func _draw_guides() -> void:
	var vs := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.25))
	for g in _guides:
		draw_line(g[0], g[1], Color(0.75, 0.95, 1.0, 0.6), 1.0, true)
	var ov := _overlaps()
	if not ov.is_empty() and not warn_label.has_meta("confirm"):
		warn_label.text = "겹침: " + ", ".join(ov.map(func(p): return "%s·%s" % [NAMES[p[0]], NAMES[p[1]]]))
	elif ov.is_empty():
		warn_label.text = ""
		warn_label.remove_meta("confirm")
