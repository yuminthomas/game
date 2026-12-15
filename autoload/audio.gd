extends Node
## 소리 (GDD 10-10, 12-8)
## - 버스: Music, Ambience, SFX, UI (마스터 아래). Ambience·SFX 에는 리버브(동굴·유적·실내 구역에서 켬, region.json places[].reverb)
## - 배경음: 구역 곡 교차 페이드 + 전투 타악기 층 (8. 배경음악에서 확장)
## - 환경음: 구역 바탕음 + 시간대·날씨별로 섞이는 층(새·귀뚜라미·비·바람)
## - 위치 소리: 물·풍차·크로놀리스·불 (AudioStreamPlayer2D, 거리·좌우), 발소리, UI 효과음
## 값은 data/graphics.json sound. 브라우저는 첫 터치·클릭 전에는 소리를 낼 수 없어 그 전 요청은 기억했다 튼다.

## 배경음 두 칸(교차 페이드). 칸마다 [본곡, 전투 층] 을 같은 위치에서 함께 튼다
var slots := []               # [{main, combat, track}]
var cur_slot := 0
var zone_music := {}          # {day, night}
var music_state := "off"      # play / resting / off
var _music_t := 0.0           # 지금 상태가 끝나는 시각까지 남은 초
var _music_gain := 0.0        # 쉼 페이드 (0~1)
var amb: AudioStreamPlayer
var layers := {}              # 이름 -> AudioStreamPlayer
var cur_amb := ""
var _combat := 0.0
var weather_kind := "clear"
var _weather_prev := "clear"
var _weather_t := 1.0
var _sfx_pool: Array[AudioStreamPlayer2D] = []
var _ui: AudioStreamPlayer
var _streams := {}
var unlocked := not OS.has_feature("web")
var _pending := []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	for i in 2: slots.append({"main": _player("Music"), "combat": _player("Music"), "track": "", "gain": 0.0})
	amb = _player("Ambience")
	for k in Data.raw.graphics.sound.layers: layers[k] = _player("Ambience")
	for i in 8:
		var p := AudioStreamPlayer2D.new()
		p.bus = "SFX"
		p.max_distance = 360
		add_child(p)
		_sfx_pool.append(p)
	_ui = _player("UI")
	_ui.volume_db = 0

func _make_buses() -> void:
	for b in ["Music", "Ambience", "SFX", "UI"]:
		if AudioServer.get_bus_index(b) != -1: continue
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, "Master")
		if b in ["Ambience", "SFX"]:
			var rv := AudioEffectReverb.new()
			rv.room_size = 0.6; rv.wet = 0.0; rv.dry = 1.0; rv.damping = 0.6
			AudioServer.add_bus_effect(i, rv)
			AudioServer.set_bus_effect_enabled(i, 0, false)

func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = -80
	p.bus = bus
	add_child(p)
	return p

func _stream(name: String) -> AudioStream:
	if _streams.has(name): return _streams[name]
	var path := "res://assets/audio/%s.wav" % name
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		var w: AudioStreamWAV = load(path)
		# 반복은 가져오기 설정(edit/loop_mode)에서 켠다. 압축(QOA) 형식이라 길이를 직접 계산하지 않는다.
		if w.loop_mode == AudioStreamWAV.LOOP_DISABLED and w.format == AudioStreamWAV.FORMAT_16_BITS and (name.begins_with("bgm") or name.begins_with("amb") or name.begins_with("lyr") or name.begins_with("src")):
			w = w.duplicate()
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = w.data.size() / 2
		s = w
	_streams[name] = s
	return s

func vol(kind: String) -> float:
	var master := float(Settings.get_value("sound", "master", 0.8))
	var v := float(Settings.get_value("sound", kind, 0.7))
	return linear_to_db(maxf(0.0001, master * v))

func unlock() -> void:
	if unlocked: return
	unlocked = true
	if not _pending.is_empty():
		var p: Array = _pending
		_pending = []
		play_zone(p[0], p[1], p[2])

func _rand(key: String) -> float:
	var r: Array = Data.raw.graphics.music[key]
	return randf_range(float(r[0]), float(r[1]))

func _want_track() -> String:
	return zone_music.get("night" if DayNight.is_night() else "day", "")

## 다른 곡으로 교차 페이드 (같은 곡이면 그대로). restart 면 쉬는 중이어도 다시 튼다
func _switch_to(track: String, restart := false) -> void:
	var cur: Dictionary = slots[cur_slot]
	if track == cur.track and cur.main.playing: return
	if music_state == "resting" and not restart: return
	var other := 1 - cur_slot
	var to: Dictionary = slots[other]
	to.track = track
	to.main.stream = _stream(track)
	to.combat.stream = _stream(track + "_combat")
	if to.main.stream:
		to.main.volume_db = -80; to.main.play()
		if to.combat.stream: to.combat.volume_db = -80; to.combat.play()
	to.gain = 0.0
	cur_slot = other
	if restart and music_state == "resting":
		music_state = "play"; _music_t = _rand("play")

## 구역 소리: music = {day, night} 배경음, ambience = 바탕 환경음
## 15단계 오픈월드: 장소가 바뀔 때마다 부른다. 같은 곡이면 그대로(쉬는 중이면 계속 쉼), 다른 곡이면 교차 페이드
func play_zone(music, ambience: String, reverb := {}) -> void:
	if not unlocked:
		_pending = [music, ambience, reverb]
		return
	var new_music: Dictionary = music if music is Dictionary else {"day": str(music), "night": str(music)}
	var changed := new_music != zone_music
	zone_music = new_music
	zone_reverb = reverb
	if music_state == "off":
		music_state = "play"
		_music_t = _rand("play")
		changed = true
	_switch_to(_want_track(), changed)
	if ambience != cur_amb:
		cur_amb = ambience
		amb.stream = _stream(ambience)
		if amb.stream:
			amb.volume_db = -60; amb.play()
	for k in layers:
		var p: AudioStreamPlayer = layers[k]
		if not p.playing:
			p.stream = _stream(k)
			if p.stream: p.play(randf() * 10.0)
	_apply_reverb()

## 장소 리버브 (region.json places[].reverb: {room, wet}). 동굴·유적·실내용
var zone_reverb := {}
func _apply_reverb() -> void:
	var r: Dictionary = zone_reverb if not zone_reverb.is_empty() else Data.raw.graphics.sound.reverb_default
	for b in ["Ambience", "SFX"]:
		var i := AudioServer.get_bus_index(b)
		var rv: AudioEffectReverb = AudioServer.get_bus_effect(i, 0)
		rv.room_size = float(r.get("room", 0.0))
		rv.wet = float(r.get("wet", 0.0))
		AudioServer.set_bus_effect_enabled(i, 0, float(r.get("wet", 0.0)) > 0.0)

func set_weather(k: String) -> void:
	if k == weather_kind: return
	_weather_prev = weather_kind
	weather_kind = k
	_weather_t = 0.0

## 발소리 (Footsteps 가 부른다)
func footstep(kind: String, pos: Vector2) -> void:
	if not unlocked: return
	play_at("step_%s_%d" % [kind, randi() % 3], pos, float(Data.raw.graphics.sound.step_db))

## 한 번 나는 위치 소리
func play_at(name: String, pos: Vector2, db := 0.0) -> void:
	var s := _stream(name)
	if s == null: return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = s
			p.global_position = pos
			var pr: Array = Data.raw.graphics.sound.step_pitch
			p.pitch_scale = randf_range(float(pr[0]), float(pr[1]))
			p.volume_db = db + vol("sfx")
			p.play()
			return

## UI 효과음 (화면 소리)
func ui(name: String) -> void:
	if not unlocked: return
	var s := _stream(name)
	if s == null: return
	_ui.stream = s
	_ui.volume_db = vol("sfx") - 4.0
	_ui.play()

## 위치 소리 하나 만들기 (구역에 붙는다): 물, 풍차, 크로놀리스, 불
static func make_source(parent: Node, kind: String, pos: Vector2) -> AudioStreamPlayer2D:
	var d: Array = Data.raw.graphics.sound.sources.get(kind, [])
	if d.is_empty(): return null
	var p := AudioStreamPlayer2D.new()
	p.name = "Sound_" + kind
	p.stream = Audio._stream(d[0])
	p.max_distance = float(d[1])
	p.attenuation = float(d[2])
	p.bus = "Ambience"
	p.position = pos
	p.set_meta("db", float(d[3]))
	p.add_to_group("sound_source")
	parent.add_child(p)
	if Audio.unlocked and p.stream: p.play(randf() * 8.0)
	return p

func _pv(table: Dictionary, a: String, b: String, t: float) -> float:
	return lerpf(float(table.get(a, 0.0)), float(table.get(b, 0.0)), t)

func _process(delta: float) -> void:
	_music(delta)
	var av := vol("ambience")
	if amb.playing: amb.volume_db = move_toward(amb.volume_db, av, delta * 6.0)
	# 환경음 층: 시간대(이전→다음)와 날씨(이전→지금)를 섞은 세기
	_weather_t = minf(1.0, _weather_t + delta / 8.0)
	var pb := [DayNight.phase, DayNight.phase, 0.0]
	var lt = get_tree().root.find_child("Lighting", true, false)
	if lt and lt.has_method("_phase_blend"): pb = lt._phase_blend()
	var cfg: Dictionary = Data.raw.graphics.sound.layers
	for k in layers:
		var p: AudioStreamPlayer = layers[k]
		if not p.playing: continue
		var c: Dictionary = cfg[k]
		var w := _pv(c.time, pb[0], pb[1], pb[2]) * _pv(c.weather, _weather_prev, weather_kind, _weather_t)
		var target := -80.0 if w < 0.01 else av + float(c.db) + linear_to_db(w)
		p.volume_db = move_toward(p.volume_db, target, delta * 20.0)
	for s in get_tree().get_nodes_in_group("sound_source"):
		s.volume_db = av + float(s.get_meta("db", 0.0))
		if unlocked and not s.playing and s.stream: s.play(randf() * 8.0)

## 배경음: 곡 교차 페이드(시간대·구역), 곡 사이 음악 없는 쉼, 전투 층(템포 그대로 낮은 북·현 저음)
func _music(delta: float) -> void:
	if get_tree().paused: return
	var mc: Dictionary = Data.raw.graphics.music
	var in_combat := Game.in_combat()
	_combat = move_toward(_combat, 1.0 if in_combat else 0.0, delta * (0.6 if in_combat else 0.25))
	if music_state != "off":
		_music_t -= delta
		if music_state == "play" and _music_t <= 0:
			music_state = "resting"; _music_t = _rand("rest")
		elif music_state == "resting" and (_music_t <= 0 or in_combat):
			_switch_to(_want_track(), true)
			music_state = "play"; _music_t = _rand("play")
		elif music_state == "play":
			_switch_to(_want_track())
	var rest_target := 0.0 if music_state == "resting" else 1.0
	_music_gain = move_toward(_music_gain, rest_target, delta / float(mc.rest_fade))
	var base := vol("bgm") + (float(mc.night_db) if DayNight.is_night() else 0.0)
	for i in 2:
		var sl: Dictionary = slots[i]
		sl.gain = move_toward(sl.gain, 1.0 if i == cur_slot else 0.0, delta / float(mc.fade))
		var g: float = sl.gain * _music_gain
		var m: AudioStreamPlayer = sl.main
		var c: AudioStreamPlayer = sl.combat
		if g < 0.002:
			if i != cur_slot and m.playing: m.stop(); c.stop()
			m.volume_db = -80; c.volume_db = -80
			continue
		m.volume_db = base + linear_to_db(g)
		c.volume_db = (base + float(mc.combat_db) + linear_to_db(g * _combat)) if _combat > 0.01 else -80.0
