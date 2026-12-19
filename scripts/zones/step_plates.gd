class_name StepPlates
extends Node2D
## 15단계 5: 이끼 유적 발판 퍼즐 (GDD 10-4 ⑨ "발판 4개를 밟는 순서 퍼즐 → 조각 ③").
## 발판 위치 = spots ("x,y;x,y;…" 노드 기준 px), 밟는 순서 = order (발판 번호). 다 맞으면 Game.data.flags["puzzle_<id>"].
## 틀리면 모두 꺼진다. 순서 힌트는 곁의 벽화(Mural picture = plates).

@export var puzzle_id := "moss"
@export var spots := ""
@export var order := ""
var pts: Array[Vector2] = []
var seq: Array[int] = []
var step := 0
var _on_plate := -1
var _fail_t := 0.0

func _ready() -> void:
	z_index = -9
	for s in spots.split(";", false):
		var xy := s.split(",")
		pts.append(Vector2(float(xy[0]), float(xy[1])))
	for o in order.split(",", false): seq.append(int(o))

func solved() -> bool:
	return Game.data.flags.get("puzzle_" + puzzle_id, false)

func _process(delta: float) -> void:
	_fail_t = maxf(0.0, _fail_t - delta)
	queue_redraw()
	if solved() or Game.player == null: return
	var r := float(Data.raw.graphics.step_plates.radius)
	var cur := -1
	for i in pts.size():
		if Game.player.global_position.distance_to(global_position + pts[i]) < r: cur = i
	if cur == _on_plate: return
	_on_plate = cur
	if cur < 0: return
	if step < seq.size() and seq[step] == cur:
		step += 1
		Fx.burst(global_position + pts[cur], Color(0.6, 0.95, 1.0), 8, 30, 0.4)
		if step >= seq.size():
			Game.data.flags["puzzle_" + puzzle_id] = true
			Fx.glow(global_position, 60, Color(0.7, 0.95, 1.0), 0.6)
			Game.notify("발판이 모두 빛난다 — 무언가 나타났다", Color(0.75, 0.95, 1.0))
	elif step > 0 and seq[step - 1] == cur:
		pass
	else:
		step = 0
		_fail_t = float(Data.raw.graphics.step_plates.fail_flash)

func lit(i: int) -> bool:
	if solved(): return true
	for k in step:
		if seq[k] == i: return true
	return false

func _draw() -> void:
	var g: Dictionary = Data.raw.graphics.step_plates
	var sz := Vector2(g.size[0], g.size[1])
	for i in pts.size():
		var p := (pts[i] - sz / 2.0).round()
		var c := Color(g.off[0], g.off[1], g.off[2])
		if lit(i): c = Color(g.on[0], g.on[1], g.on[2]) * float(g.on_hdr); c.a = 1.0
		elif _fail_t > 0.0 and fmod(_fail_t, 0.2) < 0.1: c = c.lightened(0.3)
		draw_rect(Rect2(p, sz), c.darkened(0.35))                    # 앞면(그늘)
		draw_rect(Rect2(p, sz - Vector2(0, 2)), c)                   # 윗면
		draw_rect(Rect2(p + Vector2(3, 3), sz - Vector2(6, 7)), c.darkened(0.15), false, 1.0)   # 새긴 사각형
