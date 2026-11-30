extends Node
## 타격감 연출 창구: 히트스톱, 화면 흔들림, 데미지 숫자, 파티클, 궤적, 디버그 히트박스. GDD 5-6.
## 실제 그리기는 월드에 붙은 FxLayer 가 한다.

var layer: FxLayer
var shake_strength := 0.0
## 짧은 화면 충격(색수차·방사 블러). WorldLighting 이 후처리 셰이더에 넣는다
var impact_chroma := 0.0
var impact_radial := 0.0
var impact_focus := Vector2(0.5, 0.5)
## 후처리 줌 (카메라 대신, 구역 진입·보스 시네마틱). 1 = 원래 크기
var post_zoom := 1.0

func _physics_process(delta: float) -> void:
	shake_strength = move_toward(shake_strength, 0.0, float(Data.bal("shake.decay", 12.0)) * delta)
	var it := float(Data.raw.graphics.impact.time)
	impact_chroma = move_toward(impact_chroma, 0.0, delta / it * 1.6)
	impact_radial = move_toward(impact_radial, 0.0, delta / it * 0.6)

func hitstop(kind: String) -> void:
	Clock.hitstop(int(Data.bal("hitstop_frames." + kind, 3)))

func shake(kind_or_amount) -> void:
	var a: float = float(kind_or_amount) if (kind_or_amount is float or kind_or_amount is int) else float(Data.bal("shake." + str(kind_or_amount), 2.0))
	a *= float(Settings.get_value("gameplay", "shake", 1.0))
	shake_strength = maxf(shake_strength, a)
	var ic: Dictionary = Data.raw.graphics.impact
	if a >= float(ic.shake_min): impact(a / 4.0)

## 스킬·보스 순간 연출: 짧은 색수차 + 방사 블러 (설정 fx_chroma 로 끔). world_pos 를 주면 그곳을 중심으로
func impact(strength := 1.0, world_pos = null) -> void:
	if not Gfx.on("chroma"): return
	var ic: Dictionary = Data.raw.graphics.impact
	impact_chroma = maxf(impact_chroma, float(ic.chroma) * strength)
	impact_radial = maxf(impact_radial, float(ic.radial) * strength)
	impact_focus = Vector2(0.5, 0.5)
	var vp := get_viewport()
	if world_pos != null and vp and vp.get_camera_2d():
		var cam := vp.get_camera_2d()
		var vs: Vector2 = vp.get_visible_rect().size / cam.zoom
		impact_focus = ((world_pos as Vector2) - (cam.get_screen_center_position() - vs / 2)) / vs

func number(pos: Vector2, value: float, kind := "normal") -> void:
	if layer == null: return
	if kind != "taken" and not Settings.get_value("gameplay", "damage_numbers", true): return
	layer.add_number(pos, str(int(round(value))), kind)

func text(pos: Vector2, s: String, color := Color.WHITE) -> void:
	if layer: layer.add_text(pos, s, color)

func burst(pos: Vector2, color: Color, count := 8, speed := 60.0, life := 0.4, size := 1.0) -> void:
	if layer: layer.add_burst(pos, color, count, speed, life, size)

func sparks(pos: Vector2, dir: Vector2, color := Color(1, 0.9, 0.5)) -> void:
	if layer: layer.add_sparks(pos, dir, color)

## 베기 궤적 = 각진 반달 (7단계 [7]). 예전 호출(스킬 등)도 모두 반달로 그린다
func swoosh(center: Vector2, radius: float, from_angle: float, to_angle: float, color: Color, width := 3.0, life := 0.16) -> void:
	if layer == null: return
	var mid := (from_angle + to_angle) * 0.5
	var half := absf(to_angle - from_angle) * 0.5
	layer.add_crescent(center, radius, mid, half, maxf(4.0, width * 2.0), color, minf(life, float(Data.raw.graphics.attack_fx.life)), 3.0 if radius > 36 else 2.0)

## 7단계 [7] 각진 공격 이펙트 + 짧은 섬광
func crescent(center: Vector2, radius: float, ang: float, half: float, thick: float, color: Color, big := false) -> void:
	if layer == null: return
	var c: Dictionary = Data.raw.graphics.attack_fx
	layer.add_crescent(center, radius, ang, half, thick, color, float(c.life), 3.0 if big else 2.0)
	flash(center + Vector2.from_angle(ang) * radius * 0.7, color, 1.3 if big else 1.0)

func beam(a: Vector2, dir: Vector2, length: float, width: float, color: Color, big := false) -> void:
	if layer == null: return
	var c: Dictionary = Data.raw.graphics.attack_fx
	layer.add_beam(a, dir, length, width, color, float(c.life) * (1.2 if big else 1.0), 2.0)
	flash(a + dir.normalized() * length * 0.6, color, 1.3 if big else 1.0)

func square_wave(center: Vector2, radius: float, color: Color, life := 0.3) -> void:
	if layer: layer.add_square_wave(center, radius, color, life)

## 공격 순간 0.1초 섬광 (주변 바닥·적을 잠깐 밝힘). 개수는 품질 프리셋 attack_lights
var _flashes: Array = []
static var _flash_tex: Texture2D
func flash(pos: Vector2, color: Color, k := 1.0) -> void:
	var cap := int(Gfx.num("attack_lights", 0))
	if cap <= 0 or layer == null or not is_instance_valid(layer): return
	_flashes = _flashes.filter(func(l): return is_instance_valid(l))
	if _flashes.size() >= cap: return
	var c: Dictionary = Data.raw.graphics.attack_fx
	if _flash_tex == null:
		# 빛 텍스처만 부드러운 원 (원칙 0 의 예외: 빛 번짐). 가장자리는 검정 (빛은 RGB 로 더해진다)
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
				var v := clampf(1.0 - d, 0.0, 1.0)
				v = v * v
				img.set_pixel(x, y, Color(v, v, v, v))
		_flash_tex = ImageTexture.create_from_image(img)
	var l := PointLight2D.new()
	l.texture = _flash_tex
	l.texture_scale = float(c.light_radius) * k / 32.0
	l.color = Color(1, 1, 1).lerp(color, 0.5)
	l.energy = float(c.light_energy) * k
	l.height = 12.0
	l.global_position = pos
	layer.get_parent().add_child(l)
	_flashes.append(l)
	var tw := l.create_tween()
	tw.tween_property(l, "energy", 0.0, float(c.light_time))
	tw.tween_callback(l.queue_free)

func ring(center: Vector2, radius: float, color: Color, life := 0.3, width := 2.0) -> void:
	if layer: layer.add_ring(center, radius, color, life, width)

func line(a: Vector2, b: Vector2, color: Color, width := 3.0, life := 0.2) -> void:
	if layer: layer.add_line(a, b, color, width, life)

func glow(pos: Vector2, radius: float, color: Color, life := 0.2) -> void:
	if layer: layer.add_glow(pos, radius, color, life)

## 디버그 히트박스 표시 (Settings debug/hitboxes)
func debug_shape(shape: Dictionary, color: Color) -> void:
	if layer and Settings.get_value("debug", "hitboxes", false): layer.add_debug(shape, color)
