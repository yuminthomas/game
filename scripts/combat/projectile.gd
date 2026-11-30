class_name Projectile
extends Node2D
## 투사체 (화살, 마력탄, 단검, 적 탄환). 관통·폭발·튕김·정지(멈춘 화살들)를 지원한다.

var team := "player"
var hit_maker: Callable          # func() -> HitInfo  (적중마다 새로 만든다)
var on_hit: Callable             # func(target, result, proj)
var velocity := Vector2.ZERO
var max_dist := 160.0
var travelled := 0.0
var radius := 3.0
var pierce := 0
var explode := 0.0               # 폭발 반경(px). 0이면 단일 대상
var bounce := 0
var visual := "arrow"
var color := Color.WHITE
var frozen := false              # 멈춘 화살들: 공중에 정지
var hit_list: Array = []
var trail: Array = []
var life_extra := 0.0
var guardable := true
var unblockable := false
var is_enemy := false
var heavy := false               # 7단계 [7]: 차지 샷 — 더 굵고 긴 빛 꼬리

static func spawn(parent: Node, pos: Vector2, dir: Vector2, speed: float, dist: float, maker: Callable, opts := {}) -> Projectile:
	var p := Projectile.new()
	p.global_position = pos
	p.velocity = dir.normalized() * speed
	p.max_dist = dist
	p.hit_maker = maker
	for k in opts: p.set(k, opts[k])
	parent.add_child(p)
	return p

func _ready() -> void:
	z_index = 20
	is_enemy = team != "player"

func _physics_process(delta: float) -> void:
	var dt := Clock.dt(delta, not is_enemy)
	if dt <= 0: return
	if is_enemy and Clock.time_stopped: return
	if frozen:
		queue_redraw(); return
	var step := velocity * dt
	global_position += step
	travelled += step.length()
	trail.push_front(global_position)
	if trail.size() > 5: trail.pop_back()
	_check_hits()
	if travelled >= max_dist:
		if explode > 0: _explode()
		queue_free()
	queue_redraw()

func _check_hits() -> void:
	if is_enemy:
		var p: Node = Game.player
		if p and not p.dead and global_position.distance_to(p.global_position + p.hurt_offset()) <= radius + p.hurt_radius:
			_hit(p)
		return
	for t in Combat.targets_in(Combat.circle(global_position, radius), team):
		if t in hit_list: continue
		if explode > 0:
			_explode(); queue_free(); return
		_hit(t)
		if is_queued_for_deletion(): return

func _hit(t: Node) -> void:
	hit_list.append(t)
	var h: HitInfo = hit_maker.call()
	h.dir = velocity.normalized()
	h.projectile = true
	var r: Dictionary = _deliver(t, h)
	if on_hit.is_valid(): on_hit.call(t, r, self)
	if is_enemy:
		queue_free(); return
	if bounce > 0:
		bounce -= 1
		var nxt := Combat.nearest(global_position, 120, team, hit_list)
		if nxt:
			velocity = (nxt.global_position + nxt.hurt_offset() - global_position).normalized() * velocity.length()
			travelled = 0
			return
	if pierce > 0:
		pierce -= 1
	else:
		queue_free()

func _explode() -> void:
	Fx.square_wave(global_position, explode, color, 0.3)        # 사각형 고리가 퍼짐 (7단계 [7])
	Fx.flash(global_position, color, 1.1)
	Fx.burst(global_position, color, 10, 70, 0.35)
	# (7단계: 큰 원형 빛 대신 사각 충격파 + 섬광만)
	for t in Combat.targets_in(Combat.circle(global_position, explode), team):
		var h: HitInfo = hit_maker.call()
		h.dir = (t.global_position - global_position).normalized()
		h.projectile = true
		var r: Dictionary = _deliver(t, h)
		if on_hit.is_valid(): on_hit.call(t, r, self)
	Fx.debug_shape(Combat.circle(global_position, explode), Color(1, 0.6, 0.2))

func _deliver(t: Node, h: HitInfo) -> Dictionary:
	if team == "player" and Game.player: return Game.player.deal(t, h)
	return t.take_hit(h)

## 멈춘 화살 발사
func release() -> void:
	frozen = false

func _draw() -> void:
	var d := velocity.normalized()
	if d == Vector2.ZERO: d = Vector2.RIGHT
	match visual:
		"arrow", "dagger":
			var c := color if visual == "arrow" else Color("d8dce6")
			# 7단계 [7]: 화살 뒤 짧은 직선 빛 꼬리 (블룸), 차지 샷은 더 굵고 길게
			if not frozen and visual == "arrow":
				var tl := 22.0 if heavy else 12.0
				var tcol := Color(0.75, 0.95, 1.0, 0.55); var hc := Color(1.3, 1.5, 1.6, 0.85) if Gfx.on("glow") else Color(0.9, 1, 1, 0.85)
				Ortho.line(self, -d * (tl + 4), -d * 3, tcol, 3.0 if heavy else 2.0)
				Ortho.line(self, -d * (tl * 0.5 + 4), -d * 3, hc, 1.0)
			Ortho.line(self, -d * 7, d * 2, Color("8a5a34") if visual == "arrow" else c, 1.0)
			Ortho.line(self, d * 1, d * 4, c, 2.0)
			if frozen: Ortho.disc(self, Vector2.ZERO, 3, Color(0.75, 0.95, 1, 0.4))
		"bolt", "frost", "fireball", "sun", "orb":
			# 7단계 [7]: 사각형 마력탄 + 뒤로 흩어지는 1~2px 사각 알갱이
			var r := roundf(radius + (2.0 if visual in ["fireball", "sun"] else 0.0))
			for i in trail.size():
				var tc := color; tc.a = 0.5 * (1.0 - i / 5.0)
				var q: Vector2 = (trail[i] - global_position).round() + Vector2((i * 7) % 3 - 1, (i * 5) % 3 - 1)
				draw_rect(Rect2(q, Vector2(2 if i < 2 else 1, 2 if i < 2 else 1)), tc)
			var hot := Color(color.r * 1.6, color.g * 1.6, color.b * 1.6) if Gfx.on("glow") else color
			draw_rect(Rect2(Vector2(-r, -r), Vector2(2 * r, 2 * r)), hot)
			draw_rect(Rect2(Vector2(-roundf(r * 0.5), -roundf(r * 0.5)), Vector2(2 * roundf(r * 0.5), 2 * roundf(r * 0.5))), Color(1.4, 1.5, 1.5) if Gfx.on("glow") else Color.WHITE)
		"enemy_bolt":
			Ortho.disc(self, Vector2.ZERO, radius + 1, Color(0.3, 0.1, 0.3))
			Ortho.disc(self, Vector2.ZERO, radius, color)
		"beam_star":
			Ortho.line(self, -d * 14, d * 6, color, 4.0)
			Ortho.line(self, -d * 14, d * 6, Color.WHITE, 1.5)
