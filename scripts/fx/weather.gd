class_name Weather
extends Node2D
## 날씨 (맑음·흐림·비·안개): 무작위로 바뀌고 빛(햇빛·빛줄기)·안개·색보정 LUT·구름 그림자·젖은 바닥·소리와 함께 넘어간다.
## 비: 화면을 따라다니는 빗줄기 입자 + 바닥 웅덩이 파문(직접 그림) + 후처리의 젖은 바닥 반사. 값은 data/graphics.json weather.
## 설정 graphics/weather = false 면 늘 맑음.

signal weather_changed(kind: String)

var kind := "clear"
var prev := "clear"
var t := 1.0                  # 이전 → 지금 (0~1)
var timer := 200.0
var rain: CPUParticles2D
var ripples: Array = []       # [월드 위치, 나이]
var lighting: WorldLighting

func _ready() -> void:
	Game.set("weather", self)
	z_index = -15
	z_as_relative = false
	timer = _next_time()
	rain = CPUParticles2D.new()
	rain.amount = 300
	rain.lifetime = 0.7
	rain.preprocess = 0.7
	rain.emitting = false
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(420, 260)
	var c: Dictionary = Data.raw.graphics.weather
	rain.direction = Vector2(float(c.wind[0]), float(c.rain_speed)).normalized()
	rain.spread = 3
	rain.initial_velocity_min = float(c.rain_speed) * 0.85
	rain.initial_velocity_max = float(c.rain_speed) * 1.15
	rain.gravity = Vector2.ZERO
	rain.particle_flag_align_y = true
	var img := Image.create(1, 9, false, Image.FORMAT_RGBA8)
	for y in 9: img.set_pixel(0, y, Color(0.85, 0.92, 1.0, 0.3 + 0.07 * y))
	rain.texture = ImageTexture.create_from_image(img)
	rain.z_index = 48
	rain.z_as_relative = false
	add_child(rain)

func _next_time() -> float:
	var c: Dictionary = Data.raw.graphics.weather
	return randf_range(float(c.min_time), float(c.max_time))

func _pick() -> String:
	var w: Dictionary = Data.raw.graphics.weather.weights
	var total := 0.0
	for k in w: total += float(w[k])
	var r := randf() * total
	for k in w:
		r -= float(w[k])
		if r <= 0: return k
	return "clear"

func enabled() -> bool:
	return Settings.get_value("graphics", "weather", true)

## 날씨 바꾸기. instant 면 바로 (캡처·디버그용)
func set_weather(k: String, instant := false) -> void:
	if not Data.raw.graphics.weather.kinds.has(k): return
	if k == kind and t >= 1.0: return
	prev = kind if not instant else k
	kind = k
	t = 1.0 if instant else 0.0
	timer = _next_time()
	if lighting:
		lighting.set_weather_lut(k)
		if instant: lighting.weather_t = 1.0
	if Audio.has_method("set_weather"): Audio.set_weather(k)
	weather_changed.emit(k)

## 지금 날씨 값 (이전과 섞음)
func value(key: String) -> float:
	var ks: Dictionary = Data.raw.graphics.weather.kinds
	return lerpf(float(ks[prev][key]), float(ks[kind][key]), smoothstep(0.0, 1.0, t))

func _process(delta: float) -> void:
	if not enabled() and kind != "clear": set_weather("clear")
	t = minf(1.0, t + delta / float(Data.raw.graphics.weather.fade))
	if enabled():
		timer -= delta
		if timer <= 0: set_weather(_pick())
	if lighting:
		lighting.weather_sun = value("sun")
		lighting.weather_fog = value("fog")
		lighting.post_mat.set_shader_parameter("cloud_strength", value("clouds"))
		lighting.post_mat.set_shader_parameter("wet", value("wet") if Gfx.num("weather_fx") > 0 else 0.0)
	var cam := get_viewport().get_camera_2d()
	if cam == null: return
	var center := cam.get_screen_center_position()
	var rk := value("rain") * Gfx.num("weather_fx", 1.0)
	rain.emitting = rk > 5
	if rain.emitting:
		var amt := maxi(8, int(rk / 20.0) * 20)        # amount 를 바꾸면 입자가 다시 시작되므로 20 단위로만
		if amt != rain.amount: rain.amount = amt
		rain.global_position = center + Vector2(-60, -40)
	# 웅덩이 파문
	var want := int(float(Data.raw.graphics.weather.ripples) * clampf(rk / 300.0, 0, 1))
	for r in ripples: r[1] += delta
	ripples = ripples.filter(func(r): return r[1] < 0.7)
	if ripples.size() < want and Game.world is GameZone:
		for i in 3:
			var p := center + Vector2(randf_range(-330, 330), randf_range(-190, 190))
			var cell: int = Game.world.cell(Vector2i(floor(p.x / 16), floor(p.y / 16)))
			if cell in [1, 2, 3, 6, 8]: ripples.append([p.round(), randf() * 0.1])
	queue_redraw()

func _draw() -> void:
	for r in ripples:
		var k: float = r[1] / 0.7
		var rad := 1.0 + k * 5.0
		var col := Color(0.8, 0.9, 1.0, 0.55 * (1.0 - k))
		draw_set_transform(r[0], 0, Vector2(1, 0.45))
		draw_arc(Vector2.ZERO, rad, 0, TAU, 12, col, 1.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
