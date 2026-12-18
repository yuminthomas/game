class_name ShortcutGate
extends Interactable
## 15단계 5: 지름길 (WORLD.md 지름길: 덩굴 문 자르기, 무너진 돌다리 내리기). 한쪽(open_side)에서만 열린다.
## 열면 Game.data.flags["shortcut_<id>"] — 다시 들어와도 열려 있다. 닫힌 동안 size 만큼 막힌다(충돌).
## kind: "vine" = 길을 덮은 덩굴 (자르면 흩어짐), "bridge" = 빈 틈 + 건너편에 세워진 돌판 (내리면 길이 이어짐).

@export var gate_id := "gate"
@export var kind := "vine"
@export var size := Vector2(48, 12)
@export var open_side := "s"          ## n/s/e/w: 이쪽에 선 플레이어만 열 수 있다
var _body: StaticBody2D
var _drop := -1.0

func _ready() -> void:
	prompt = "덩굴 자르기" if kind == "vine" else "돌다리 내리기"
	radius = maxf(size.x, size.y) * 0.5 + 18.0
	z_index = 0 if kind == "vine" else -9
	if not opened():
		ZoneObjects.solid_rect(self, size, Vector2.ZERO)
		_body = get_child(get_child_count() - 1)

func opened() -> bool:
	return Game.data.flags.get("shortcut_" + gate_id, false)

func _on_open_side(p: Node) -> bool:
	var d: Vector2 = p.global_position - global_position
	match open_side:
		"n": return d.y < 0
		"s": return d.y > 0
		"e": return d.x > 0
		"w": return d.x < 0
	return true

func player_near() -> bool:
	if Game.player == null: return false
	var d: Vector2 = (Game.player.global_position - global_position).abs()
	return d.x < size.x * 0.5 + 16.0 and d.y < size.y * 0.5 + 16.0

func can_interact(p: Node) -> bool:
	return not opened() and _on_open_side(p)

func interact(p: Node) -> void:
	if not can_interact(p): return
	Game.data.flags["shortcut_" + gate_id] = true
	if _body: _body.queue_free(); _body = null
	_drop = 0.0
	Fx.burst(global_position, Color(0.4, 0.75, 0.55) if kind == "vine" else Color(0.7, 0.75, 0.85), 26, 60, 0.7)
	Game.notify("지름길이 열렸다", Color(0.8, 0.95, 1.0))

func _process(delta: float) -> void:
	if _drop >= 0.0: _drop += delta
	if not opened() or _drop >= 0.0: queue_redraw()

func _draw() -> void:
	var g: Dictionary = Data.raw.graphics.shortcut
	var r := Rect2(-size / 2.0, size).abs()
	var fade := 1.0
	if opened():
		if _drop < 0.0: return
		fade = 1.0 - clampf(_drop / float(g.drop_time), 0.0, 1.0)
		if fade <= 0.0: return
	if kind == "vine":
		var h := float(g.vine_height) + (r.size.y if r.size.y > r.size.x else 0.0)   # 세로로 긴 문(가로 길을 막음)은 문 높이만큼 더
		var x := r.position.x
		var i := 0
		while x < r.end.x:
			var c: Array = g.vine[i % 3]
			var top := r.end.y - h + float((i * 7) % 11) - roundf((1.0 - fade) * -h)
			draw_rect(Rect2(x, top, 2, r.end.y - top), Color(c[0], c[1], c[2], fade))
			if i % 2 == 0: draw_rect(Rect2(x - 1, top + float((i * 5) % 13) + 4, 4, 3), Color(g.leaf[0], g.leaf[1], g.leaf[2], fade))
			x += 3.0 + float(i % 2)
			i += 1
	else:
		var gc: Array = g.gap
		draw_rect(r, Color(gc[0], gc[1], gc[2], gc[3] * fade))                 # 빈 틈 (내리면 사라짐)
		var sh := float(g.slab_height) * fade                                   # 여는 쪽에 세워진 돌판이 내려앉는다
		var sr: Rect2
		match open_side:
			"e": sr = Rect2(r.end.x - 14, r.end.y - sh - 6, 14, sh + 6)
			"w": sr = Rect2(r.position.x, r.end.y - sh - 6, 14, sh + 6)
			"n": sr = Rect2(r.position.x, r.position.y - sh, r.size.x, sh)
			_: sr = Rect2(r.position.x, r.end.y - sh, r.size.x, sh)
		draw_rect(sr, Color(g.slab_side[0], g.slab_side[1], g.slab_side[2]))                        # 세워진 돌판 앞면
		draw_rect(Rect2(sr.position, Vector2(sr.size.x, minf(4.0, sr.size.y))), Color(g.slab[0], g.slab[1], g.slab[2]))   # 윗면
		for jy in range(int(sr.position.y) + 10, int(sr.end.y) - 2, 10): draw_rect(Rect2(sr.position.x, jy, sr.size.x, 1), Color(g.slab_side[0], g.slab_side[1], g.slab_side[2]).darkened(0.3))
	_draw_prompt(r.position.y - 8)
