extends Node
## 진입점: 구역 관리자, 광원·연출, UI 를 만들고 시작 구역(깨어난 풀밭)을 연다.

var zones: ZoneManager
var lighting: WorldLighting

func _ready() -> void:
	Clock.reset()
	zones = ZoneManager.new()
	zones.name = "Zones"
	add_child(zones)
	var ui = UIRoot.new()
	add_child(ui)
	lighting = WorldLighting.new()
	lighting.name = "Lighting"
	add_child(lighting)
	var weather := Weather.new()
	weather.name = "Weather"
	weather.lighting = lighting
	add_child(weather)
	zones.zone_changed.connect(_on_zone)
	var start: Dictionary = Data.raw.zones.start
	zones.start(start.zone, start.portal)     # 10단계 [3]: 깨어남 연출 없이 바로 조작 가능한 상태로 시작

func _on_zone(id: String) -> void:
	var z: Dictionary = Data.raw.zones.zones.get(id, {})
	Audio.play_zone(z.get("music", {}), z.get("ambience", ""))
