class_name HUD
extends Control
## 플레이 화면 HUD (GDD 12-2). 막대와 글자는 _draw 로 그리고, 퀵슬롯만 드롭을 받는 SlotBox 로 만든다.

const SLOTS := ["slot_1", "slot_2", "slot_3", "slot_4", "slot_5", "slot_6", "slot_7", "slot_8"]

var ui: UIRoot
var slot_boxes := {}
var potion_box: SlotBox
var bottom: Control
var logs: Array = []          # [text, color, t]
var big_minimap := false
var minimap_tex: ImageTexture
var visited := {}
var zone_title_t := 4.0
var levelup_t := 0.0
var fade := 1.0
var hp_ghost := 1.0          # 줄어든 HP 를 천천히 따라가는 잔상 막대
var st_ghost := 1.0
var _ghost_wait := [0.0, 0.0]
var _t := 0.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom = Control.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom)
	var x := 0.0
	for s in SLOTS:
		var b := SlotBox.new(Vector2(20, 20))
		b.ui = ui
		b.ready_sound = true
		b.position = Vector2(x, 0)
		var slot: String = s
		b.accept = func(d): return d is Dictionary and d.get("type") == "skill" and _slot_kind_ok(slot, d.id)
		b.on_drop = func(d): Game.data.set_slot_skill(slot, d.id)
		b.tooltip_fn = func(): return _skill_tip(Game.data.slot_skill(slot))
		b.on_click = func(btn, _dbl): if btn == MOUSE_BUTTON_RIGHT: Game.data.set_slot_skill(slot, "")
		bottom.add_child(b)
		slot_boxes[s] = b
		x += 22 if s != "slot_4" else 26           # Q W E T | A S D F
	potion_box = SlotBox.new(Vector2(20, 20))
	potion_box.ui = ui
	potion_box.icon = SpriteFactory.item_icon("potion")
	potion_box.position = Vector2(x + 6, 0)
	potion_box.tooltip_fn = func(): return [["회복 물약", Color(1, 0.6, 0.6)], ["최대 HP %d%% 회복 · %d/%d회" % [int(Data.bal("potion.heal_pct") * 100), Game.data.potion_charges, Game.data.potion_max], UITheme.TEXT_DIM]]
	bottom.add_child(potion_box)
	bottom.size = Vector2(x + 30, 20)
	Game.data.leveled_up.connect(func(_lv):
		levelup_t = 2.0
		Audio.ui("ui_levelup"))
	_apply_scale()
	Settings.changed.connect(func(_s, _k): _apply_scale())
	get_viewport().size_changed.connect(_apply_scale)
	Controls.mode_changed.connect(func(_m): _apply_scale())

func _apply_scale() -> void:
	var sc := float(Settings.get_value("gameplay", "hud_scale", 1.0))
	bottom.scale = Vector2(sc, sc)
	var vs := get_viewport_rect().size
	var m := Controls.safe_margins()
	bottom.position = Vector2(vs.x / 2 - bottom.size.x * sc / 2, vs.y - 30 * sc - m.end.y).round()
	bottom.visible = not Controls.is_mobile()      # 모바일은 터치 버튼이 퀵슬롯을 대신한다

func _slot_kind_ok(slot: String, skill_id: String) -> bool:
	var s: Dictionary = Data.skills.get(skill_id, {})
	if s.is_empty() or Game.data.skill_level(skill_id) <= 0: return false
	return Game.data.slot_accepts(skill_id)

func _skill_tip(id: String) -> Array:
	if id == "": return [["빈 슬롯", UITheme.TEXT_DIM], ["스킬창(K)에서 스킬을 끌어다 놓으세요", UITheme.TEXT_DIM]]
	return SkillsWindow.skill_tooltip(id)

func toggle_minimap() -> void:
	big_minimap = not big_minimap

func log_item(text: String, color: Color) -> void:
	logs.push_front([text, color, 3.0])
	Audio.ui("ui_pickup")
	if logs.size() > 6: logs.pop_back()

func _process(delta: float) -> void:
	var pl: Player = Game.player
	if pl == null: return
	for l in logs: l[2] -= delta
	logs = logs.filter(func(l): return l[2] > 0)
	zone_title_t = maxf(0, zone_title_t - delta)
	_t += delta
	# 잔상 막대: 줄면 0.5초 기다렸다 천천히, 늘면 바로
	var hr := pl.hp / maxf(1, pl.max_hp)
	var sr := Game.data.stamina / maxf(1, Game.data.stamina_max())
	var rs := [hr, sr]
	var gs := [hp_ghost, st_ghost]
	for i in 2:
		if rs[i] >= gs[i]: gs[i] = rs[i]; _ghost_wait[i] = 0.5
		else:
			_ghost_wait[i] -= delta
			if _ghost_wait[i] <= 0: gs[i] = move_toward(gs[i], rs[i], delta * 0.6)
	hp_ghost = gs[0]; st_ghost = gs[1]
	levelup_t = maxf(0, levelup_t - delta)
	# 자동 흐려짐 (탐험 중)
	var want := 1.0
	if Settings.get_value("gameplay", "hud_fade", false) and not pl.is_in_combat(): want = 0.35
	fade = move_toward(fade, want, delta * 2)
	modulate.a = fade
	# 퀵슬롯
	var pd := Game.data
	for s in SLOTS:
		var b: SlotBox = slot_boxes[s]
		var id := pd.slot_skill(s)
		b.icon = SpriteFactory.skill_icon(id) if id != "" else null
		b.key_text = InputManager.key_label(InputManager.key_for(s))
		b.empty_hint = "" if id != "" else "+"
		b.payload = {"type": "skill", "id": id} if id != "" else null
		if id != "":
			var cd: float = pl.cooldowns.get(id, 0.0)
			var tot: float = pl.cooldown_total.get(id, 1.0)
			b.cooldown = clampf(cd / maxf(tot, 0.01), 0, 1) if int(pl.skill_charges.get(id, 0)) <= 0 else 0.0
			b.dim = pd.stamina < float(Data.skills[id].stamina)
			b.count_text = str(pd.skill_level(id))
		else:
			b.cooldown = 0; b.dim = false; b.count_text = ""
		b.queue_redraw()
	potion_box.key_text = InputManager.key_label(InputManager.key_for("item_potion"))
	potion_box.count_text = str(pd.potion_charges)
	potion_box.dim = pd.potion_charges <= 0
	potion_box.queue_redraw()
	# 방문 기록 (미니맵 안개): 오픈월드는 World 가 탐험 칸을 기억한다 (저장됨). 예전 구역·시험 구역만 여기서
	if not (Game.world is World):
		var vc := Vector2i(pl.global_position / 64.0)
		for dy in range(-2, 3):
			for dx in range(-3, 4): visited[vc + Vector2i(dx, dy)] = true
	queue_redraw()

func _draw() -> void:
	var pl: Player = Game.player
	if pl == null: return
	var pd := Game.data
	UITheme.fonts()
	var f := UITheme.font
	var fs := UITheme.font_small
	var sc := float(Settings.get_value("gameplay", "hud_scale", 1.0))
	var vs := get_viewport_rect().size
	var sm := Controls.safe_margins()     # position = 왼쪽·위 여백, end = 오른쪽·아래 여백
	draw_set_transform(Vector2(4, 4) + sm.position, 0, Vector2(sc, sc))
	# --- 좌상단: 레벨, HP, 기력, 상태이상
	_text(f, Vector2(0, 10), "Lv %d" % pd.level, 12, UITheme.GOLD_HI)
	var bx := 42.0
	var hr := pl.hp / maxf(1, pl.max_hp)
	var low := hr < 0.25
	var pulse := (0.5 + 0.5 * sin(_t * 6.0)) if low else 0.0
	_fancy_bar(Rect2(bx, 1, 120, 8), hr, hp_ghost, Color(0.86, 0.2, 0.26).lerp(Color(1, 0.45, 0.4), pulse * 0.5), Color(0.22, 0.04, 0.08), Color(1, 0.9, 0.75))
	_text_c(fs, Rect2(bx, 1, 120, 8), "%d / %d" % [pl.hp, pl.max_hp], 9, Color.WHITE)
	_fancy_bar(Rect2(bx, 12, 120, 5), pd.stamina / pd.stamina_max(), st_ghost, UITheme.CRYSTAL.darkened(0.1), Color(0.06, 0.12, 0.18), Color(0.9, 1, 1))
	_text(fs, Vector2(bx + 125, 18), "%d" % pd.stamina, 9, UITheme.CRYSTAL)
	var buff_shield := pl.buff_data("mana_shield")
	if not buff_shield.is_empty() and buff_shield.left_amount > 0:
		_bar(Rect2(bx, -1, 120 * clampf(buff_shield.left_amount / pl.max_hp, 0, 1), 2), 1, Color(0.6, 0.8, 1), Color(0, 0, 0, 0))
	var ix := 0.0
	for s in pl.statuses.icons():
		var c := Color(Data.statuses[s.id].color)
		draw_rect(Rect2(bx + ix, 19, 10, 10), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bx + ix + 1, 20, 8, 8), c * Color(1, 1, 1, 0.8))
		_text(fs, Vector2(bx + ix + 2, 27), Data.statuses[s.id].name.left(1), 9, Color.BLACK)
		ix += 12
	for b in pl.buffs:
		draw_rect(Rect2(bx + ix, 19, 10, 10), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bx + ix + 1, 20, 8, 8), Color(1, 0.85, 0.4, 0.8))
		ix += 12
	# --- 우상단: 미니맵, 구역 이름, 시간, 크로노포스
	draw_set_transform(Vector2(vs.x - 4 - sm.end.x, 4 + sm.position.y), 0, Vector2(sc, sc))
	var mm := Vector2(150, 100) if big_minimap else Vector2(96, 64)
	if Game.world and Game.world.has_method("bounds") and not (Game.world is World):
		var bb: Rect2 = Game.world.bounds()
		var asp := bb.size.x / maxf(1, bb.size.y)
		mm.y = clampf(mm.x / asp, 40, 110)
	var mr := Rect2(Vector2(-mm.x, 0), mm)
	draw_style_box(UITheme.tex_box("panel", 6, 0), mr.grow(3))
	_draw_minimap(mr)
	var zn: String = Game.world.zone_name if Game.world else ""
	var icon := "☾" if DayNight.is_night() else ("☀" if DayNight.phase == "day" else "◐")
	_text_right(fs, Vector2(0, mm.y + 10), "%s %s · %s" % [icon, DayNight.label(), zn], 9, UITheme.TEXT)
	var cf := pd.chronoforce()
	var req := pd.region_requirement
	var cm := pd.chrono_mults()
	var ok := req <= 0 or cf >= req
	var cft := "크로노포스 %d / %d%s" % [cf, req, "" if ok else "  피해 ×%.1f" % cm[0]]
	_text_right(fs, Vector2(0, mm.y + 21), cft, 9, UITheme.CRYSTAL if ok else UITheme.RED)
	# 결정 아이콘 (천천히 빛남)
	var gw := fs.get_string_size(cft, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var gt := UITheme.ui_tex("gem")
	draw_texture(gt, Vector2(-gw - 10, mm.y + 13), Color(1, 1, 1, 0.8 + 0.2 * sin(_t * 2.0)))
	if Settings.get_value("graphics", "show_fps", false):
		_text_right(fs, Vector2(0, mm.y + 32), "%d FPS" % Engine.get_frames_per_second(), 9, UITheme.GREEN)
	# --- 상단 중앙: 보스·중간보스 HP
	draw_set_transform(Vector2.ZERO)
	var boss := _boss_target(pl)
	if boss:
		var w := 240.0
		var x := vs.x / 2 - w / 2
		var by := sm.position.y + (44.0 if Controls.is_mobile() else 0.0)
		draw_set_transform(Vector2(0, by))
		_text(f, Vector2(x, 14), boss.display_name(), 12, Color(1, 0.85, 0.7))
		_bar(Rect2(x, 18, w, 6), boss.hp / boss.max_hp, Color(0.8, 0.2, 0.2), Color(0.15, 0.03, 0.05))
		if boss.groggy_max > 0:
			_bar(Rect2(x, 25, w, 2), boss.groggy_value / boss.groggy_max if not boss.statuses.has("groggy") else 1.0, Color(1, 0.85, 0.2), Color(0.1, 0.1, 0.05))
	draw_set_transform(Vector2.ZERO)
	# --- 하단 스킬 바 받침 (장식 패널)
	if bottom.visible:
		var br := Rect2(bottom.position - Vector2(6, 6), bottom.size * sc + Vector2(12, 10))
		draw_style_box(UITheme.tex_box("panel", 6, 0), br)
	# --- 하단: 대시 충전(PC), 경험치
	var bpos := bottom.position + Vector2(bottom.size.x * sc + 4, 4)
	var mx := pl.max_dash_charges()
	for i in (int(mx) if bottom.visible else 0):
		var fill := clampf(pl.dash_charges - i, 0, 1)
		draw_rect(Rect2(bpos + Vector2(i * 7, 0), Vector2(5, 12)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(bpos + Vector2(i * 7, 12 - 12 * fill), Vector2(5, 12 * fill)), UITheme.CRYSTAL if fill >= 1 else UITheme.CRYSTAL.darkened(0.5))
	var need := PlayerData.exp_to_next(pd.level)
	var ratio := pd.exp / maxf(1, need)
	draw_rect(Rect2(0, vs.y - 3, vs.x, 3), Color(0.02, 0.02, 0.06, 0.8))
	draw_rect(Rect2(0, vs.y - 3, vs.x * ratio, 3), Color(0.95, 0.78, 0.32))
	draw_rect(Rect2(0, vs.y - 3, vs.x * ratio, 1), Color(1, 0.93, 0.62))
	_text(fs, Vector2(4 + sm.position.x, vs.y - 6), "EXP %.1f%%" % (ratio * 100), 9, Color(0.95, 0.85, 0.5))
	# --- 우측 중단: 획득 로그
	var ly := vs.y * 0.42
	for l in logs:
		var col: Color = l[1]; col.a = clampf(l[2], 0, 1)
		var tw := fs.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var slide := clampf((3.0 - l[2]) * 8.0, 0, 1)          # 오른쪽에서 미끄러져 들어옴
		var x0 := vs.x - 6 - sm.end.x - tw + (1.0 - slide) * 30.0
		draw_rect(Rect2(x0 - 6, ly - 8, tw + 10, 11), Color(0.03, 0.04, 0.1, 0.55 * col.a))
		draw_rect(Rect2(x0 - 6, ly - 8, 2, 11), Color(col.r, col.g, col.b, col.a))
		_text(fs, Vector2(x0, ly), l[0], 9, col)
		ly += 13
	# --- 화면 중앙: 구역 이름, 레벨업
	if zone_title_t > 0:
		# 구역 이름: 큰 글자 + 양옆 금 구분선 + 결정, 천천히 떠오르며 나타났다 사라짐
		var a := clampf(minf(zone_title_t, 4.0 - zone_title_t) * 1.2, 0, 1)
		var rise := (1.0 - clampf((4.0 - zone_title_t) * 1.5, 0, 1)) * 6.0
		var y := 112.0 + rise
		var w := f.get_string_size(zn, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var cx := vs.x / 2
		var line := clampf((4.0 - zone_title_t) * 0.8, 0, 1) * 70.0
		var dv := UITheme.ui_tex("divider")
		draw_texture_rect(dv, Rect2(cx - w / 2 - 12 - line, y - 8, line, 3), false, Color(1, 1, 1, a))
		draw_texture_rect(dv, Rect2(cx + w / 2 + 12, y - 8, line, 3), false, Color(1, 1, 1, a))
		_center_text(f, y, zn, 24, Color(1, 0.95, 0.85, a))
		var sub := DayNight.label()
		_center_text(fs, y + 13, sub, 9, Color(0.75, 0.95, 1.0, a * 0.8))
	if levelup_t > 0:
		# 레벨업: 금빛 띠 + 1.0 넘는 색(블룸) 글자, 처음에 살짝 커졌다 돌아옴
		var a := clampf(levelup_t, 0, 1)
		var k := 1.0 + 0.25 * clampf((levelup_t - 1.7) / 0.3, 0, 1)
		var y := 92.0
		draw_rect(Rect2(0, y - 22, vs.x, 30), Color(0.05, 0.04, 0.12, 0.45 * a))
		draw_rect(Rect2(0, y - 22, vs.x, 1), Color(1, 0.85, 0.4, 0.6 * a))
		draw_rect(Rect2(0, y + 7, vs.x, 1), Color(1, 0.85, 0.4, 0.6 * a))
		var hdr := 1.6 if Gfx.on("glow") else 1.0
		var txt := "LEVEL UP  Lv %d" % pd.level
		var tw2 := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x * k
		draw_set_transform(Vector2(vs.x / 2 - tw2 / 2, y), 0, Vector2(k, k))
		_text(f, Vector2.ZERO, txt, 24, Color(1.0 * hdr, 0.88 * hdr, 0.45 * hdr, a))
		draw_set_transform(Vector2.ZERO)
		if pd.stat_points > 0: _center_text(fs, y + 18, "스탯 포인트 %d (T)" % pd.stat_points, 10, Color(1, 0.95, 0.7, a))

func _boss_target(pl: Player) -> Enemy:
	for e in Game.enemies():
		if not e.dead and e.is_boss() and e.global_position.distance_to(pl.global_position) < 260: return e
	return null

func _draw_minimap(r: Rect2) -> void:
	var w = Game.world
	if w is World:
		_draw_world_minimap(r, w)
		return
	if w == null or not w.has_method("minimap_texture"): return
	var b: Rect2 = w.bounds()
	var tex: Texture2D = w.minimap_texture()
	draw_texture_rect(tex, r, false)
	var sx := r.size.x / b.size.x
	var sy := r.size.y / b.size.y
	# 방문하지 않은 곳은 가린다 (GDD 12-2 "방문한 곳만 보임")
	var cells := Vector2i(ceil(b.size.x / 64.0), ceil(b.size.y / 64.0))
	for cy in cells.y:
		for cx in cells.x:
			if not visited.has(Vector2i(cx, cy)):
				draw_rect(Rect2(r.position + Vector2(cx * 64 * sx, cy * 64 * sy), Vector2(64 * sx + 1, 64 * sy + 1)).intersection(r), Color(0.03, 0.04, 0.08, 1.0))
	for e in Game.enemies():
		if not e.dead and visited.has(Vector2i(e.global_position / 64.0)):
			draw_rect(Rect2(r.position + e.global_position * Vector2(sx, sy) - Vector2(1, 1), Vector2(2, 2)), Color(1, 0.4, 0.4) if not e.def.get("infinite", false) else Color(0.9, 0.8, 0.5))
	var pp: Vector2 = r.position + Game.player.global_position * Vector2(sx, sy)
	draw_rect(Rect2(pp - Vector2(1.5, 1.5), Vector2(3, 3)), UITheme.CRYSTAL)

## 15단계 오픈월드 미니맵: 플레이어 둘레 사각형 (칸 하나 = 1px), 탐험한 곳만 밝다. 빠른 이동 지점·적·랜드마크 방향
var _fog_tex: ImageTexture
var _fog_ver := -1
func _fog_texture(w: World) -> ImageTexture:
	if _fog_ver != w.explored_version or _fog_tex == null:
		_fog_ver = w.explored_version
		var data := PackedByteArray(); data.resize(w.explored.size() * 2)
		for i in w.explored.size():
			data[i * 2] = 8
			data[i * 2 + 1] = 0 if w.explored[i] != 0 else 255
		var img := Image.create_from_data(w.explore_size.x, w.explore_size.y, false, Image.FORMAT_LA8, data)
		if _fog_tex and _fog_tex.get_size() == Vector2(img.get_size()): _fog_tex.update(img)
		else: _fog_tex = ImageTexture.create_from_image(img)
	return _fog_tex

func _draw_world_minimap(r: Rect2, w: World) -> void:
	var o := Vector2(w.origin) * 16.0
	var pc: Vector2 = (Game.player.global_position - o) / 16.0          # 지형 그림 안 칸 좌표
	var src := Rect2((pc - r.size * 0.5).round(), r.size)
	draw_rect(r, Color(0.03, 0.04, 0.08, 1.0))
	var inter := src.intersection(Rect2(Vector2.ZERO, Vector2(w.size)))
	if inter.has_area():
		var dst := Rect2(r.position + inter.position - src.position, inter.size)
		draw_texture_rect_region(w.minimap_texture(), dst, inter)
		var ec := float(w.cfg.explore_cell)
		draw_texture_rect_region(_fog_texture(w), dst, Rect2(inter.position / ec, inter.size / ec))
	var to_mm := func(p: Vector2) -> Vector2: return r.position + (p - o) / 16.0 - src.position
	# 빠른 이동 지점 (켠 곳만 밝게)
	if Game.wm:
		for f in Game.wm.fast_travel_points():
			var q: Vector2 = to_mm.call(f.pos)
			if r.grow(-2).has_point(q) and (f.open or w.is_explored(f.pos)):
				portal_icon(self, q, 1.0 if f.open else 0.5)
	for e in Game.enemies():
		var q: Vector2 = to_mm.call(e.global_position)
		if not e.dead and r.has_point(q):
			draw_rect(Rect2(q - Vector2(1, 1), Vector2(2, 2)), Color(1, 0.4, 0.4) if e.rank == "normal" else Color(1, 0.75, 0.3))
	# 랜드마크: 미니맵 밖이면 가장자리에 작은 마름모
	for lm in w.landmarks():
		var q: Vector2 = to_mm.call(lm.pos)
		var inside := r.grow(-3).has_point(q)
		if not inside:
			var c := r.get_center()
			var d := q - c
			var k := minf((r.size.x * 0.5 - 3) / maxf(0.01, absf(d.x)), (r.size.y * 0.5 - 3) / maxf(0.01, absf(d.y)))
			q = c + d * k
		var lc := Color(0.75, 0.95, 1.0, 0.9 if inside else 0.6)
		q = q.round()
		draw_rect(Rect2(q + Vector2(-1, -2), Vector2(2, 4)), lc)
		draw_rect(Rect2(q + Vector2(-2, -1), Vector2(4, 2)), lc)
	var pp: Vector2 = r.position + r.size * 0.5
	draw_rect(Rect2(pp - Vector2(1.5, 1.5), Vector2(3, 3)), UITheme.CRYSTAL)

## 포탈 아이콘: 작은 문틀(기둥 둘 + 윗돌) + 안쪽 빛. p = 아이콘 밑 가운데
static func portal_icon(ci: CanvasItem, p: Vector2, a := 1.0, k := 1.0) -> void:
	var stone := Color(0.78, 0.82, 0.9, a)
	var lightc := Color(0.75, 0.95, 1.0, a)
	p = p.round()
	ci.draw_rect(Rect2(p + Vector2(-3, -7) * k, Vector2(7, 2) * k), stone)
	ci.draw_rect(Rect2(p + Vector2(-3, -5) * k, Vector2(2, 5) * k), stone)
	ci.draw_rect(Rect2(p + Vector2(2, -5) * k, Vector2(2, 5) * k), stone)
	ci.draw_rect(Rect2(p + Vector2(-1, -5) * k, Vector2(3, 5) * k), lightc)

func on_zone_changed() -> void:
	visited.clear()
	zone_title_t = 4.0

## 15단계: 장소가 바뀌면 화면 위에 장소 이름이 잠깐 (같은 이름이 금방 다시 뜨지 않게)
var _last_title := ""
var _last_title_t := -100.0
func on_place_changed(nm: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if nm == _last_title and now - _last_title_t < float(Data.raw.world.get("place_title_repeat", 30.0)): return
	_last_title = nm
	_last_title_t = now
	zone_title_t = 4.0

func _bar(r: Rect2, ratio: float, fill: Color, bg: Color) -> void:
	draw_rect(r.grow(1), Color(0, 0, 0, 0.7))
	draw_rect(r, bg)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ratio, 0, 1), r.size.y)), fill)

## 글자: 얇은 어두운 테두리 + 1px 그림자 (docs/ART_STYLE.md 8-2)
func _text(font: Font, p: Vector2, s: String, size: int, col: Color) -> void:
	draw_string(font, p + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0.04, col.a * 0.7))
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 2, Color(0.02, 0.02, 0.06, col.a * 0.55))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _text_c(font: Font, r: Rect2, s: String, size: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_text(font, Vector2(r.position.x + r.size.x / 2 - w / 2, r.position.y + r.size.y - 1).round(), s, size, col)

## 장식 틀 안 막대 + 잔상 + 윗줄 밝은 띠
func _fancy_bar(r: Rect2, ratio: float, ghost: float, fill: Color, bg: Color, ghost_col: Color) -> void:
	draw_style_box(UITheme.tex_box("bar", 4, 0), r.grow(2))
	draw_rect(r, bg)
	var gw := r.size.x * clampf(ghost, 0, 1)
	var w := r.size.x * clampf(ratio, 0, 1)
	if gw > w: draw_rect(Rect2(r.position + Vector2(w, 0), Vector2(gw - w, r.size.y)), Color(ghost_col.r, ghost_col.g, ghost_col.b, 0.75))
	draw_rect(Rect2(r.position, Vector2(w, r.size.y)), fill)
	draw_rect(Rect2(r.position, Vector2(w, 1)), fill.lightened(0.35))
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(w, 1)), fill.darkened(0.3))

func _text_right(font: Font, p: Vector2, s: String, size: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_text(font, p - Vector2(w, 0), s, size, col)

func _center_text(font: Font, y: float, s: String, size: int, col: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_text(font, Vector2(get_viewport_rect().size.x / 2 - w / 2, y), s, size, col)
