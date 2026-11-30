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
		var vs := vp.get_visible_rect().size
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

func swoosh(center: Vector2, radius: float, from_angle: float, to_angle: float, color: Color, width := 3.0, life := 0.16) -> void:
	if layer: layer.add_arc(center, radius, from_angle, to_angle, color, width, life)

## 클릭 표시: "move" 청록 각진 마름모 파동 + 결정·사각 알갱이, "enemy" 마젠타 각진 모서리, "near" 갈 수 있는 가장 가까운 곳(옅게)
func marker(pos: Vector2, kind := "move", target: Node2D = null) -> void:
	if layer: layer.add_marker(pos, kind, target)

func ring(center: Vector2, radius: float, color: Color, life := 0.3, width := 2.0) -> void:
	if layer: layer.add_ring(center, radius, color, life, width)

func line(a: Vector2, b: Vector2, color: Color, width := 3.0, life := 0.2) -> void:
	if layer: layer.add_line(a, b, color, width, life)

func glow(pos: Vector2, radius: float, color: Color, life := 0.2) -> void:
	if layer: layer.add_glow(pos, radius, color, life)

## 디버그 히트박스 표시 (Settings debug/hitboxes)
func debug_shape(shape: Dictionary, color: Color) -> void:
	if layer and Settings.get_value("debug", "hitboxes", false): layer.add_debug(shape, color)
