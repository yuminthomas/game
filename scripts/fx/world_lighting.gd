class_name WorldLighting
extends Node2D
## 광원과 연출 (GDD 12-5): 낮밤 환경광(CanvasModulate), 햇빛(DirectionalLight2D, 노멀맵에 반응),
## 해 방향 그림자, 동적 점광원 개수 제한, 품질 프리셋, 화면 후처리(색보정·구름 그림자·블룸·비네팅), 공기 입자.

var modulate_node: CanvasModulate
var sun: DirectionalLight2D
var post_layer: CanvasLayer
var post: ColorRect
var post_mat: ShaderMaterial
var particles: Array = []
var fireflies: Fireflies
var player_light: GlowLight
var quality := "high"
var env: Environment
var world_env: WorldEnvironment
var _budget_t := 0.0
var grade := [1.0, 1.0, 1.0, 1.0, 1.0]
var shade: Sprite2D          # 숲 그늘 (곱하기)
var mask_tex: ImageTexture   # 숲 마스크 (후처리: 빛줄기·나뭇잎 그림자)

func _ready() -> void:
	modulate_node = CanvasModulate.new()
	add_child(modulate_node)
	sun = DirectionalLight2D.new()
	sun.blend_mode = Light2D.BLEND_MODE_ADD
	sun.height = 0.6
	add_child(sun)
	post_layer = CanvasLayer.new()
	post_layer.layer = 5
	add_child(post_layer)
	post = ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_mat = ShaderMaterial.new()
	post_mat.shader = load("res://assets/shaders/post.gdshader")
	post.material = post_mat
	post_layer.add_child(post)
	_make_env()
	_make_particles()
	apply_quality()
	Gfx.changed.connect(apply_quality)
	if Game.wm:
		Game.wm.ready_world.connect(on_world_ready)
		Game.wm.place_changed.connect(_on_place)
		if Game.world: on_world_ready.call_deferred()

## 15단계: 장소가 바뀌면 색보정·안개·LUT 를 place_blend 초에 걸쳐 섞는다 (region.json places[] → defaults)
var grade_target := [1.0, 1.0, 1.0, 1.0, 1.0]
var fog_k := 1.0
var fog_target := 1.0
var lut_style := "default"
var lut_style_prev := "default"
func _on_place(pl: Dictionary) -> void:
	var w = Game.world
	if not (w is World): return
	grade_target = w.pv(pl, "grade", [1, 1, 1, 1, 1])
	fog_target = float(w.pv(pl, "fog", 1.0))
	var st: String = w.pv(pl, "lut_style", "default")
	if st != lut_style:
		lut_style_prev = lut_style
		lut_style = st
		weather_prev = weather_name
		weather_t = 0.0

func _blend_place(delta: float) -> void:
	var k := clampf(delta / float(Data.raw.world.place_blend), 0.0, 1.0)
	for i in 5: grade[i] = lerpf(float(grade[i]), float(grade_target[i]), k * 3.0)
	fog_k = lerpf(fog_k, fog_target, k * 3.0)
	post_mat.set_shader_parameter("tint", Vector3(grade[0], grade[1], grade[2]))
	post_mat.set_shader_parameter("saturation", float(grade[3]))
	post_mat.set_shader_parameter("contrast", float(grade[4]))

## 월드가 준비됐을 때 (시작·테스트 구역): 숲 그늘, 물에 잠김·발소리, 캐릭터 빛
func on_world_ready() -> void:
	_make_shade()
	if Game.player and Game.player.get_node_or_null("Wading") == null:
		var wd := Wading.new(); wd.name = "Wading"; Game.player.add_child(wd)
		var fs := Footsteps.new(); fs.name = "Footsteps"; Game.player.add_child(fs)
	# 크로노포스 결정 무늬 4단계: 캐릭터 자체가 약한 광원
	if player_light and is_instance_valid(player_light): player_light.queue_free()
	if Game.player:
		player_light = ZoneObjects.light(Game.player, 48, Color(0.75, 0.95, 1.0), 0.0, Vector2(0, -12))

## 글로우(블룸): HDR 2D 에서 1.0 을 넘는 색만 번진다 (data/graphics.json glow)
func _make_env() -> void:
	var g: Dictionary = Data.raw.graphics.glow
	env = Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_hdr_threshold = float(g.threshold)
	env.glow_intensity = float(g.intensity)
	env.glow_strength = float(g.strength)
	env.glow_bloom = float(g.bloom)
	env.glow_hdr_scale = float(g.hdr_scale)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for i in 7: env.set_glow_level(i, float(g.levels[i]))
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

## 숲 그늘: 막힌 칸(숲)을 흐릿한 저해상도 그림으로 만들어 곱하기로 덮는다. 낮에도 숲 속은 어둡고 가장자리는 밝다
func _make_shade() -> void:
	if shade and is_instance_valid(shade): shade.queue_free()
	shade = null
	var z = Game.world
	post_mat.set_shader_parameter("has_mask", 0.0)
	if z == null or not (z is GameZone) or z.terrain.is_empty(): return
	var sz: Vector2i = z.size
	var o: Vector2 = Vector2(z.origin) * 16
	var cfg: Dictionary = Data.raw.graphics.forest_shade
	var pad := 4
	var img := Image.create(sz.x + pad * 2, sz.y + pad * 2, false, Image.FORMAT_L8)
	img.fill(Color(0, 0, 0))
	for y in sz.y:
		for x in sz.x:
			if z.terrain[y * sz.x + x] == 0: img.set_pixel(x + pad, y + pad, Color(1, 1, 1))
	# 바깥(구역 밖)도 숲
	for y in img.get_height():
		for x in img.get_width():
			if x < pad or y < pad or x >= sz.x + pad or y >= sz.y + pad: img.set_pixel(x, y, Color(1, 1, 1))
	var b := int(cfg.blur)
	img.resize(maxi(4, img.get_width() / 2), maxi(4, img.get_height() / 2), Image.INTERPOLATE_BILINEAR)
	# 같은 크기로 resize 하면 흐려지지 않아 가장자리가 딱 끊겼다 → 상자 흐림을 두 번 (가우스에 가깝게)
	for i in 2: img = _box_blur(img, b)
	mask_tex = ImageTexture.create_from_image(img)
	post_mat.set_shader_parameter("forest_mask", mask_tex)
	post_mat.set_shader_parameter("mask_origin", o + Vector2(-pad * 16, -pad * 16))
	post_mat.set_shader_parameter("mask_size", Vector2((sz.x + pad * 2) * 16, (sz.y + pad * 2) * 16))
	post_mat.set_shader_parameter("has_mask", 1.0)
	if not Gfx.on("forest_shade"): return
	shade = Sprite2D.new()
	shade.texture = mask_tex
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shade.centered = false
	shade.scale = Vector2(32, 32)
	shade.position = o + Vector2(-pad * 16, -pad * 16)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/shade.gdshader")
	shade.material = m
	shade.z_index = 40
	shade.z_as_relative = false
	z.add_child(shade)

## 가로·세로 상자 흐림 (반지름 r 칸, 가장자리는 끝 칸 값을 이어 씀)
func _box_blur(src: Image, r: int) -> Image:
	if r <= 0: return src
	var w := src.get_width()
	var h := src.get_height()
	var a := PackedFloat32Array(); a.resize(w * h)
	for y in h:
		for x in w: a[y * w + x] = src.get_pixel(x, y).r
	var t := PackedFloat32Array(); t.resize(w * h)
	var n := float(r * 2 + 1)
	for y in h:
		for x in w:
			var sum := 0.0
			for k in range(-r, r + 1): sum += a[y * w + clampi(x + k, 0, w - 1)]
			t[y * w + x] = sum / n
	var out := Image.create(w, h, false, Image.FORMAT_L8)
	for y in h:
		for x in w:
			var sum := 0.0
			for k in range(-r, r + 1): sum += t[clampi(y + k, 0, h - 1) * w + x]
			var v := sum / n
			out.set_pixel(x, y, Color(v, v, v))
	return out

func apply_quality() -> void:
	quality = Gfx.quality
	if (shade != null and is_instance_valid(shade)) != Gfx.on("forest_shade"): _make_shade()
	env.glow_enabled = Gfx.on("glow") and Gfx.on("hdr")
	post_mat.set_shader_parameter("linear_in", 1.0 if Gfx.on("hdr") else 0.0)
	Prop.set_sway_enabled(Gfx.on("sway"))
	var pk := Gfx.num("particles", 1.0)
	for pt in particles: pt.amount = maxi(2, int(pt.get_meta("base") * pk))
	for s in get_tree().get_nodes_in_group("sun_shadows"): s.visible = Gfx.on("shadows")
	for w in get_tree().get_nodes_in_group("water_layer"):
		if w.material: w.material.set_shader_parameter("quality", Gfx.num("water"))

## 시간대별 대기 입자: 새벽 물안개, 낮 꽃가루, 노을 금빛 먼지, 밤 반딧불, 광원 근처에서만 보이는 먼지(빛만 받는 재질).
## 카메라를 따라다니는 넓은 영역에서 생기고, 입자는 월드에 남는다. 값은 data/graphics.json particles
func _make_particles() -> void:
	var cfg: Dictionary = Data.raw.graphics.particles
	# 반딧불은 따로 (플레이어가 오면 흩어짐): scripts/fx/fireflies.gd
	var cl0 := CanvasLayer.new()
	cl0.layer = 1
	cl0.follow_viewport_enabled = true
	add_child(cl0)
	fireflies = Fireflies.new()
	cl0.add_child(fireflies)
	for k in ["mist", "pollen", "gold", "dust"]:
		var d: Array = cfg[k]
		var pt := CPUParticles2D.new()
		pt.set_meta("kind", k); pt.set_meta("base", int(d[0]))
		pt.amount = int(d[0])
		pt.lifetime = float(d[2])
		pt.preprocess = float(d[2])
		pt.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		pt.emission_rect_extents = Vector2(460, 260)
		pt.gravity = Vector2(6, -2) if k == "pollen" else (Vector2(3, -1) if k != "firefly" else Vector2(0, -2))
		pt.initial_velocity_min = 2; pt.initial_velocity_max = 8 if k != "mist" else 4
		pt.direction = Vector2(1, -0.3); pt.spread = 60
		var sz := float(d[3])
		pt.color = Color(d[1][0], d[1][1], d[1][2], d[1][3])
		var g := Gradient.new()
		if k == "firefly":
			# 깜박임: 켜졌다 꺼졌다를 두세 번
			g.set_color(0, Color(1, 1, 1, 0))
			for q in [[0.15, 1.0], [0.3, 0.15], [0.45, 1.0], [0.6, 0.2], [0.75, 0.9]]: g.add_point(q[0], Color(1, 1, 1, q[1]))
			g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
		else:
			g.set_color(0, Color(1, 1, 1, 0)); g.add_point(0.25, Color(1, 1, 1, 1)); g.add_point(0.75, Color(1, 1, 1, 1)); g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
		pt.color_ramp = g
		pt.z_index = 40
		var mat := CanvasItemMaterial.new()
		match k:
			"firefly", "gold": mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED; mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			"dust": mat.light_mode = CanvasItemMaterial.LIGHT_MODE_LIGHT_ONLY; mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			_: mat.light_mode = CanvasItemMaterial.LIGHT_MODE_NORMAL
		pt.material = mat
		# 원칙 0: 모든 입자는 1~3px 정사각형 (둥근 흐림 텍스처 없음)
		var px := int(clampf(roundf(sz), 1.0, 3.0))
		var img := Image.create(px, px, false, Image.FORMAT_RGBA8); img.fill(Color.WHITE)
		pt.texture = ImageTexture.create_from_image(img)
		add_child(pt)
		particles.append(pt)

func _process(delta: float) -> void:
	_blend_place(delta)
	var s := DayNight.sample()
	modulate_node.color = s[0] * (0.82 + 0.18 * weather_sun)
	sun.energy = s[1] * weather_sun
	sun.color = s[2]
	var sd := DayNight.shadow_dir()
	sun.rotation = (-sd).angle() + PI / 2
	var night := DayNight.is_night()
	# 전역 셰이더 값: 해 방향·림라이트 (나무 sway, 캐릭터 rim 셰이더)
	RenderingServer.global_shader_parameter_set("sun_dir", sd)
	var rc: Dictionary = Data.raw.graphics.rim
	var sun_k := DayNight.sun_k
	RenderingServer.global_shader_parameter_set("rim_color", s[2])
	RenderingServer.global_shader_parameter_set("rim_strength", (lerpf(float(rc.night), float(rc.day), sun_k) if Gfx.on("rim") else 0.0))
	if shade and is_instance_valid(shade):
		var fc: Dictionary = Data.raw.graphics.forest_shade
		shade.material.set_shader_parameter("amount", 1.0 - lerpf(float(fc.night), float(fc.day), sun_k))
	_sun_shadows(sd, night)
	var cam := get_viewport().get_camera_2d()
	if cam:
		var center := cam.get_screen_center_position()
		for pt in particles:
			pt.global_position = center
			var k: String = pt.get_meta("kind")
			var wk: String = Game.weather.kind if Game.weather else "clear"
			var wet := wk == "rain"
			match k:
				"mist": pt.emitting = DayNight.phase == "dawn" or wk == "fog"
				"pollen": pt.emitting = DayNight.phase == "day" and not wet
				"gold": pt.emitting = DayNight.phase == "sunset" and not wet
				_: pt.emitting = true
		if fireflies and is_instance_valid(fireflies):
			var wk2: String = Game.weather.kind if Game.weather else "clear"
			fireflies.set_active((night or (DayNight.phase == "sunset" and DayNight.time > float(DayNight.cfg.dawn) + float(DayNight.cfg.day) + float(DayNight.cfg.sunset) * 0.67)) and wk2 != "rain")
		var vs: Vector2 = get_viewport().get_visible_rect().size / cam.zoom      # 카메라 줌(7단계)만큼 월드가 덜 보인다
		post_mat.set_shader_parameter("cam_origin", center - vs / 2)
		post_mat.set_shader_parameter("view_size", vs)
		post_mat.set_shader_parameter("clouds", 0.0 if night else 1.0)
		_air(center - vs / 2, vs, s)
	if player_light and is_instance_valid(player_light):
		player_light.energy = 0.45 if Game.data.crystal_stage() >= 4 else 0.0
	_budget_t -= delta
	if _budget_t <= 0:
		_budget_t = 0.4
		_light_budget()

## 11단계 [3] 해 그림자: 해 방향(아침 한쪽·저녁 반대쪽)과 높이(아침·저녁 길게, 한낮 짧게)로 '높이 1px 당 밀림'을 정해
## 전역 셰이더 값 sun_shadow 로 넣고(물체 그림자 사본이 이 값으로 기울어진다), 색·투명도·흐림은 SunShadows 묶음 재질에.
## 밤은 달빛 방향으로 아주 옅게. 매 프레임 값 몇 개만 바꾼다.
func _sun_shadows(sd: Vector2, night: bool) -> void:
	var c: Dictionary = Data.raw.graphics.sun_shadow
	var v: Vector2
	var a: float
	if night:
		v = Vector2(float(c.moon[0]), float(c.moon[1]))
		a = float(c.night_alpha)
	else:
		var low := clampf(absf(sd.x) / float(c.sd_max), 0.0, 1.0)     # 0 한낮 ~ 1 해가 낮음
		var L := lerpf(float(c.len_noon), float(c.len_low), low)
		var dir := Vector2(sd.x, float(c.down)).normalized()
		v = Vector2(dir.x * L, dir.y * L * float(c.y_squash))
		a = lerpf(float(c.night_alpha), float(c.alpha), clampf(DayNight.sun_k * 1.6, 0.0, 1.0))
	RenderingServer.global_shader_parameter_set("sun_shadow", Vector4(v.x, v.y, 0.0, 1.0))
	if SunShadows.group_mat:
		var col: Array = c.color
		SunShadows.group_mat.set_shader_parameter("color", Color(col[0], col[1], col[2], a))
		SunShadows.group_mat.set_shader_parameter("soft", Gfx.num("shadow_soft", 1.0))
		SunShadows.group_mat.set_shader_parameter("taps", int(Gfx.num("shadow_taps", 5)))

## 동적 점광원은 화면 가까운 것부터 품질별 최대 개수만 켠다 (GDD 12-6)
func _light_budget() -> void:
	var n := int(Gfx.num("lights", 16))
	var cam := get_viewport().get_camera_2d()
	if cam == null: return
	var c := cam.get_screen_center_position()
	var ls := get_tree().get_nodes_in_group("dyn_light")
	ls.sort_custom(func(a, b): return a.global_position.distance_squared_to(c) < b.global_position.distance_squared_to(c))
	for i in ls.size():
		ls[i].enabled = i < n

## 시간대 사이를 부드럽게: 지금 시각의 [이전 단계, 다음 단계, 비율]
func _phase_blend() -> Array:
	var c: Dictionary = DayNight.cfg
	var dawn := float(c.dawn); var day := float(c.day); var sunset := float(c.sunset)
	var t := DayNight.time
	var marks := [[0.0, "night"], [dawn * 0.5, "dawn"], [dawn + 60.0, "day"], [dawn + day - 30.0, "day"], [dawn + day + sunset * 0.4, "sunset"], [dawn + day + sunset + 40.0, "night"], [DayNight.cycle, "night"]]
	for i in marks.size() - 1:
		if t >= marks[i][0] and t <= marks[i + 1][0]:
			return [marks[i][1], marks[i + 1][1], (t - marks[i][0]) / maxf(1.0, marks[i + 1][0] - marks[i][0])]
	return ["night", "night", 0.0]

func _pv(table: Dictionary, pb: Array):
	var a = table.get(pb[0], 0.0)
	var b = table.get(pb[1], 0.0)
	if a is Array: return Vector3(a[0], a[1], a[2]).lerp(Vector3(b[0], b[1], b[2]), pb[2])
	return lerpf(float(a), float(b), pb[2])

## 공기: 안개·빛줄기·나뭇잎 그림자·아지랑이·틸트시프트·색수차를 후처리에 넣는다
var weather_fog := 0.0        # 날씨가 더하는 안개 (Weather 가 정한다)
var weather_name := "clear"   # 지금 날씨 (LUT)
var weather_prev := "clear"
var weather_t := 1.0          # 이전 → 지금 날씨 LUT 비율
var _lut_cache := {}
func lut_tex(style: String, phase: String, w: String) -> Texture2D:
	var k := "%s_%s_%s" % [style, phase, w]
	if not _lut_cache.has(k):
		var path := "res://assets/luts/%s.png" % k
		_lut_cache[k] = load(path) if ResourceLoader.exists(path) else load("res://assets/luts/default_day_clear.png")
	return _lut_cache[k]

func _lut(pb: Array, delta: float) -> void:
	if not Gfx.on("lut"):
		post_mat.set_shader_parameter("lut_amount", 0.0); return
	weather_t = move_toward(weather_t, 1.0, delta / float(Data.raw.graphics.lut.weather_fade))
	if weather_t >= 1.0: lut_style_prev = lut_style
	var pa: String = pb[0]; var pbn: String = pb[1]
	post_mat.set_shader_parameter("lut_amount", float(Data.raw.graphics.lut.amount))
	post_mat.set_shader_parameter("lut_c", lut_tex(lut_style, pa, weather_name))
	post_mat.set_shader_parameter("lut_d", lut_tex(lut_style, pbn, weather_name))
	post_mat.set_shader_parameter("lut_a", lut_tex(lut_style_prev, pa, weather_prev))
	post_mat.set_shader_parameter("lut_b", lut_tex(lut_style_prev, pbn, weather_prev))
	post_mat.set_shader_parameter("lut_t", float(pb[2]))
	post_mat.set_shader_parameter("lut_w", weather_t)
	post_mat.set_shader_parameter("lut_single", 1.0 if Gfx.quality == "low" else 0.0)

## 날씨가 바뀔 때 LUT 를 천천히 넘긴다 (장소 LUT 가 섞이는 중이면 그 시작점을 이어받는다)
func set_weather_lut(w: String) -> void:
	if w == weather_name: return
	lut_style_prev = lut_style
	weather_prev = weather_name
	weather_name = w
	weather_t = 0.0
var weather_sun := 1.0        # 흐림·비에서 햇빛·빛줄기를 줄이는 배율
func _air(origin: Vector2, vs: Vector2, s: Array) -> void:
	var air: Dictionary = Data.raw.graphics.air
	var pb := _phase_blend()
	var zfog := fog_k
	var f: float = (float(_pv(air.fog, pb)) * zfog + weather_fog) if Gfx.on("fog") else 0.0
	post_mat.set_shader_parameter("fog", f)
	post_mat.set_shader_parameter("fog_color", _pv(air.fog_color, pb))
	post_mat.set_shader_parameter("fog_light", float(air.fog_light))
	var wet_now := float(post_mat.get_shader_parameter("wet")) if post_mat.get_shader_parameter("wet") != null else 0.0
	if f > 0.001 or wet_now > 0.001:
		var cnt := 0
		var lp := PackedVector4Array()
		var lc := PackedVector3Array()
		var rr := float(air.light_fog_radius)
		for gl in get_tree().get_nodes_in_group("dyn_light"):
			if cnt >= 8: break
			if not (gl is GlowLight) or not gl.enabled or gl.energy < 0.05: continue
			var uv: Vector2 = (gl.global_position - origin) / vs
			if uv.x < -0.3 or uv.x > 1.3 or uv.y < -0.3 or uv.y > 1.3: continue
			lp.append(Vector4(uv.x, uv.y, gl.radius * rr / vs.y, minf(gl.energy, 1.5) * 0.5))
			lc.append(Vector3(gl.color.r, gl.color.g, gl.color.b))
			cnt += 1
		for i in range(cnt, 8):
			lp.append(Vector4.ZERO); lc.append(Vector3.ZERO)
		post_mat.set_shader_parameter("light_count", cnt)
		post_mat.set_shader_parameter("lights", lp)
		post_mat.set_shader_parameter("light_cols", lc)
	var sd := DayNight.shadow_dir()
	post_mat.set_shader_parameter("rays", float(_pv(air.rays, pb)) * weather_sun if Gfx.on("god_rays") else 0.0)
	post_mat.set_shader_parameter("ray_color", _pv(air.ray_color, pb))
	post_mat.set_shader_parameter("ray_dir", Vector2(sd.x, 1.0))
	post_mat.set_shader_parameter("dapple", float(_pv(air.dapple, pb)) * weather_sun if Gfx.on("leaf_shadows") else 0.0)
	var hz: float = float(air.haze.day) * Gfx.screen_scale() * weather_sun if (Gfx.on("heat_haze") and DayNight.phase == "day") else 0.0
	post_mat.set_shader_parameter("haze", hz)
	post_mat.set_shader_parameter("tilt", Gfx.num("tilt_shift") * float(Settings.get_value("graphics", "tilt_strength", 1.0)))
	post_mat.set_shader_parameter("tilt_band", float(air.tilt_band))
	post_mat.set_shader_parameter("vignette", float(air.vignette) if Gfx.on("vignette") else 0.0)
	post_mat.set_shader_parameter("chroma", Fx.impact_chroma)
	post_mat.set_shader_parameter("radial", Fx.impact_radial)
	post_mat.set_shader_parameter("focus", Fx.impact_focus)
	post_mat.set_shader_parameter("zoom", Fx.post_zoom)
	_lut(pb, get_process_delta_time())
