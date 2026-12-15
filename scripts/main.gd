extends Node
## 진입점: 오픈월드 관리자(대륙·플레이어·카메라), 광원·연출, UI 를 만들고 저장된 자리(없으면 깨어난 풀밭)에서 시작한다.

var wm: WorldManager
var lighting: WorldLighting

func _ready() -> void:
	Clock.reset()
	wm = WorldManager.new()
	wm.name = "WorldManager"
	add_child(wm)
	var ui = UIRoot.new()
	add_child(ui)
	lighting = WorldLighting.new()
	lighting.name = "Lighting"
	add_child(lighting)
	var weather := Weather.new()
	weather.name = "Weather"
	weather.lighting = lighting
	add_child(weather)
	wm.start(not OS.get_cmdline_user_args().has("--new"))
