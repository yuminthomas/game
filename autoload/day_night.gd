extends Node
## 낮과 밤 (GDD 10-1, 길이는 data/zones.json day_night): 실제 30분 주기 (새벽 5분, 낮 10분, 노을 5분, 밤 10분 — 낮:밤 1:1, 기획서 24분에서 바꿈).
## 시각 0 = 새벽 시작. 환경광 색·햇빛 세기·해 방향을 data/zones.json 의 day_night.keys 로 보간한다.

signal phase_changed(phase: String)

var time := 150.0
var cycle := 1440.0
var paused := false
var phase := "day"
var cfg := {}
var sun_max := 1.0          # keys 중 가장 센 햇빛 (해 세기 비율 sun_k 의 기준)
var sun_min := 0.0
var sun_k := 1.0            # 지금 햇빛을 가장 약한 햇빛(밤 달빛) 0 ~ 가장 센 햇빛(한낮) 1 로. 점광원·림라이트·숲 그늘이 쓴다

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	cfg = Data.raw.zones.day_night
	cycle = float(cfg.cycle)
	time = float(cfg.start_time)
	phase = phase_at(time)
	sun_max = 0.0
	sun_min = INF
	for k in cfg["keys"]:
		sun_max = maxf(sun_max, float(k[2]))
		sun_min = minf(sun_min, float(k[2]))
	_update_k()

func _update_k() -> void:
	sun_k = clampf((float(sample()[1]) - sun_min) / maxf(0.01, sun_max - sun_min), 0.0, 1.0)

## 점광원 세기 배율: 한낮엔 은은하게, 밤엔 돋보이게 (data/graphics.json lights.time_factor)
func light_factor() -> float:
	var tf: Array = Data.raw.graphics.lights.time_factor
	return lerpf(float(tf[1]), float(tf[0]), sun_k)

func _process(delta: float) -> void:
	_update_k()
	if paused: return
	time = fposmod(time + delta, cycle)
	var p := phase_at(time)
	if p != phase:
		phase = p
		phase_changed.emit(p)

func phase_at(t: float) -> String:
	var dawn := float(cfg.dawn)
	var day := float(cfg.day)
	var sunset := float(cfg.sunset)
	if t < dawn: return "dawn"
	if t < dawn + day: return "day"
	if t < dawn + day + sunset: return "sunset"
	return "night"

func is_day() -> bool:
	return phase in ["day", "dawn"] and time > 60

func is_night() -> bool:
	return phase == "night"

## [환경광 Color, 햇빛 세기, 햇빛 Color]
func sample() -> Array:
	var keys: Array = cfg["keys"]
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if time >= float(a[0]) and time <= float(b[0]):
			var k := (time - float(a[0])) / maxf(1.0, float(b[0]) - float(a[0]))
			return [_c(a[1]).lerp(_c(b[1]), k), lerpf(float(a[2]), float(b[2]), k), _c(a[3]).lerp(_c(b[3]), k)]
	var l: Array = keys[-1]
	return [_c(l[1]), float(l[2]), _c(l[3])]

func _c(a: Array) -> Color:
	return Color(a[0], a[1], a[2])

## 해 방향 (그림자가 지는 쪽, 화면 좌표). 아침엔 오른쪽 아래로 길게, 한낮엔 짧게, 저녁엔 왼쪽 아래.
func shadow_dir() -> Vector2:
	var day_start := float(cfg.dawn)
	var day_end := float(cfg.dawn) + float(cfg.day) + float(cfg.sunset)
	var k := clampf((time - day_start) / (day_end - day_start), 0, 1)
	var x := lerpf(1.1, -1.1, k)
	var len := 0.35 + 0.65 * absf(x)
	return Vector2(x * 0.6, 0.45 + 0.1 * len)

func set_phase(name: String) -> void:
	# 구간 안의 대표 시각 (구간 길이에 비례 — 주기를 바꿔도 같은 느낌의 순간)
	var dw := float(cfg.dawn); var dy := float(cfg.day); var ss := float(cfg.sunset); var nt := float(cfg.night)
	var t: float = {"dawn": dw * 0.25, "day": dw + dy * 0.29, "sunset": dw + dy + ss * 0.5, "night": dw + dy + ss + nt * 0.42}.get(name, dw + dy * 0.29)
	time = t
	phase = phase_at(time)
	_update_k()
	phase_changed.emit(phase)

func label() -> String:
	return {"dawn": "새벽", "day": "낮", "sunset": "노을", "night": "밤"}[phase]
