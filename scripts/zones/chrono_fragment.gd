class_name ChronoFragment
extends Interactable
## 15단계 5: 크로놀리스 조각 (GDD 10-4, 총 5개). 회전하는 작은 결정, 바닥에 부드러운 빛.
## 주우면 Game.data.flags["fragment_<번호>"]. requires 가 채워지기 전에는 보이지 않는다:
##   ""             늘 보임
##   "dead:<칸 id>" 그 스포너(지역id:op id)의 첫 몬스터가 쓰러진 뒤 (중간보스 보상)
##   "flag:<이름>"  Game.data.flags 가 켜진 뒤 (퍼즐)
##   "bloom"        피고 지는 나무 주기 가운데 꽃이 핀 동안만 (graphics fragment.bloom_cycle·bloom_show)

@export var fragment_no := 1
@export var requires := ""
var _t := 0.0
var _light: GlowLight
var _shown := false

static func count() -> int:
	var n := 0
	for k in Game.data.flags:
		if str(k).begins_with("fragment_") and Game.data.flags[k]: n += 1
	return n

func _ready() -> void:
	prompt = "줍기"
	var g: Dictionary = Data.raw.graphics.fragment
	var c: Array = g.color
	_light = ZoneObjects.light(self, int(g.light_radius), Color(c[0], c[1], c[2]), float(g.light_energy), Vector2(0, -float(g.lift)), 1.2)
	z_index = 1
	_update_shown()

func taken() -> bool:
	return Game.data.flags.get("fragment_%d" % fragment_no, false)

func available() -> bool:
	if taken(): return false
	if requires == "": return true
	var p := requires.split(":", true, 1)
	match p[0]:
		"flag": return Game.data.flags.get(p[1], false)
		"dead":
			if not (Game.world is World): return false
			return Game.world.spawner_slot(p[1], 0).has("dead_at")
		"bloom":
			var g: Dictionary = Data.raw.graphics.fragment
			return fmod(Time.get_ticks_msec() / 1000.0, float(g.bloom_cycle)) < float(g.bloom_cycle) * float(g.bloom_show)
	return true

func can_interact(_p: Node) -> bool:
	return _shown

func interact(_p: Node) -> void:
	if not _shown: return
	Game.data.flags["fragment_%d" % fragment_no] = true
	var pos := global_position + Vector2(0, -float(Data.raw.graphics.fragment.lift))
	Fx.burst(pos, Color(0.7, 0.95, 1.0), 24, 60, 0.8)
	Fx.glow(pos, 28, Color(0.8, 0.97, 1.0), 0.5)
	Game.notify("크로놀리스 조각 %d/5" % count(), Color(0.7, 0.95, 1.0))
	_update_shown()

func _update_shown() -> void:
	_shown = available()
	visible = _shown
	_light.visible = _shown

func _process(delta: float) -> void:
	_t += delta
	if int(_t * 4.0) != int((_t - delta) * 4.0): _update_shown()     # 0.25초마다 보일지 다시 본다
	if _shown: queue_redraw()

func _draw() -> void:
	var g: Dictionary = Data.raw.graphics.fragment
	var c: Array = g.color; var k: Array = g.core
	var col := Color(c[0], c[1], c[2])
	Smooth.soft_disc(self, Vector2(0, -1), 10, Color(col, 0.22 + 0.08 * sin(_t * 2.0)))   # 바닥에 드리운 빛
	var hw := float(g.size[0]); var hh := int(g.size[1])
	var y0 := -float(g.lift) - roundf(sin(_t * float(g.bob_speed)) * float(g.bob))
	# 회전: 보이는 폭이 cos 로 줄었다 늘어남 — 2px 계단으로 (원칙 0: 가로 줄만)
	var wk := absf(cos(_t * float(g.spin)))
	for dy in range(-hh, hh + 1):
		var w := roundf(hw * wk * (1.0 - absf(dy) / float(hh + 1)) / 2.0) * 2.0
		if w < 2.0 and absf(dy) < hh: w = 2.0
		if w <= 0.0: continue
		var shade := col.lightened(0.25) if dy < 0 else col.darkened(0.15)
		draw_rect(Rect2(-w / 2.0, y0 + dy, w / 2.0, 1), shade)
		draw_rect(Rect2(0, y0 + dy, w / 2.0, 1), shade.darkened(0.2) if wk > 0.5 else shade.lightened(0.1))
	draw_rect(Rect2(-1, y0 - 2, 2, 4), Color(k[0], k[1], k[2]))                       # 가운데 HDR (블룸)
	_draw_prompt(y0 - hh - 8)
