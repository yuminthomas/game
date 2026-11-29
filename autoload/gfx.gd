extends Node
## 그래픽 품질과 화면 효과 켜고 끄기의 한 창구.
## 효과 값 = 설정 graphics/fx_<키> (auto 가 아니면) → 아니면 현재 품질 프리셋(data/graphics.json) 값.
## 렌더링 구조도 여기서 바꾼다: pixel(640×360 정수배 확대) / smooth(화면 해상도로 그리고 후처리, canvas_items).

signal changed

var quality := "high"
var preset := {}
var eff := {}                # 계산해 둔 효과 값 (매 프레임 설정 파일을 읽지 않도록)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.changed.connect(func(s, k): if s == "graphics": apply())
	apply.call_deferred()

func apply() -> void:
	quality = Settings.get_value("graphics", "quality", "high")
	var ps: Dictionary = Data.raw.graphics.presets
	preset = ps.get(quality, ps.high)
	eff.clear()
	for k in preset: eff[k] = _resolve(k, preset[k])
	var root := get_tree().root
	if val("render", "smooth") == "smooth":
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	else:
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	root.use_hdr_2d = on("hdr")
	changed.emit()

## 설정이 'auto' 가 아니면 설정 값, 아니면 프리셋 값
func val(key: String, default = null):
	if eff.has(key): return eff[key]
	return _resolve(key, preset.get(key, default))

func _resolve(key: String, pv):
	var o = Settings.get_value("graphics", "fx_" + key, "auto")
	if not (o is String and o == "auto"): return o
	return pv

func on(key: String) -> bool:
	var v = val(key, false)
	if v is bool: return v
	return float(v) > 0.0

func num(key: String, default := 0.0) -> float:
	var v = val(key, default)
	if v is bool: return 1.0 if v else 0.0
	return float(v)

## 화면 픽셀 / 게임 픽셀 배율 (smooth 에서 2, 3 …, pixel 에서 1)
func screen_scale() -> float:
	var root := get_tree().root
	if root.content_scale_mode != Window.CONTENT_SCALE_MODE_CANVAS_ITEMS: return 1.0
	return maxf(1.0, root.get_final_transform().get_scale().x)
