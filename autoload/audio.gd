extends Node
## 소리 (GDD 10-10, 12-8): 구역별 환경음, 배경음 교차 페이드, 전투 시 타악기 레이어가 더해지는 적응형 음악.

var bgm_a: AudioStreamPlayer
var bgm_b: AudioStreamPlayer
var perc: AudioStreamPlayer
var amb: AudioStreamPlayer
var cur_bgm := ""
var cur_amb := ""
var _use_a := true
var _combat := 0.0
## 브라우저는 첫 터치·클릭 전에는 소리를 낼 수 없다. 그 전에 요청된 구역 소리는 기억했다가 튼다.
var unlocked := not OS.has_feature("web")
var _pending := []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bgm_a = _player(); bgm_b = _player(); perc = _player(); amb = _player()

func _player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = -80
	add_child(p)
	return p

func _stream(name: String) -> AudioStream:
	var path := "res://assets/audio/%s.wav" % name
	if not ResourceLoader.exists(path): return null
	var s: AudioStreamWAV = load(path)
	# 반복은 가져오기 설정(edit/loop_mode=정방향, 전체)에서 켠다. 압축(QOA) 형식이라 길이를 직접 계산하지 않는다.
	if s.loop_mode == AudioStreamWAV.LOOP_DISABLED and s.format == AudioStreamWAV.FORMAT_16_BITS:
		s = s.duplicate()
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = s.data.size() / 2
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
		play_zone(p[0], p[1])

func play_zone(bgm: String, ambience: String) -> void:
	if not unlocked:
		_pending = [bgm, ambience]
		return
	if bgm != cur_bgm:
		cur_bgm = bgm
		var from := bgm_a if _use_a else bgm_b
		var to := bgm_b if _use_a else bgm_a
		_use_a = not _use_a
		to.stream = _stream(bgm)
		if to.stream:
			to.volume_db = -60
			to.play()
			var perc_stream := _stream(bgm + "_perc")
			perc.stream = perc_stream
			if perc_stream: perc.play(); perc.volume_db = -80
		var tw := create_tween().set_parallel(true)
		tw.tween_property(to, "volume_db", vol("bgm"), 2.0)
		tw.tween_property(from, "volume_db", -80.0, 2.0)
		tw.chain().tween_callback(from.stop)
	if ambience != cur_amb:
		cur_amb = ambience
		amb.stream = _stream(ambience)
		if amb.stream:
			amb.volume_db = -60; amb.play()
			create_tween().tween_property(amb, "volume_db", vol("ambience"), 2.0)

func _process(delta: float) -> void:
	# 전투 중이면 타악기 레이어를 올린다. 밤에는 배경음을 조금 낮춘다 (더 느리고 쓸쓸하게).
	var want := 1.0 if Game.in_combat() else 0.0
	_combat = move_toward(_combat, want, delta * (0.8 if want > _combat else 0.3))
	if perc.playing:
		perc.volume_db = lerpf(-60.0, vol("bgm") + 1.0, _combat) if _combat > 0.01 else -80.0
	var cur := bgm_b if not _use_a else bgm_a     # 방금 페이드 인한 쪽
	if cur.playing and not get_tree().paused:
		var night := -4.0 if DayNight.is_night() else 0.0
		cur.volume_db = move_toward(cur.volume_db, vol("bgm") + night, delta * 6.0)
		cur.pitch_scale = move_toward(cur.pitch_scale, 0.94 if DayNight.is_night() else 1.0, delta * 0.05)
	if amb.playing: amb.volume_db = move_toward(amb.volume_db, vol("ambience"), delta * 6.0)
