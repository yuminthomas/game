class_name Mural
extends Interactable
## 15단계 5: 벽화 비석 (GDD: 이야기는 벽화·동상·남겨진 물건으로만). 키트 비석(props/mural_slab) 앞면에 빛나는 그림.
## 살펴보면 lines 를 한 줄씩 알림으로 띄우고 Game.data.flags["mural_<id>"] (도감용).
## picture: "stones"(하늘에 떠 있는 7개의 돌), "plates"(발판 순서 힌트: order), "bloom"(피고 지는 꽃), "aurelian"(젊은 아우렐리안과 결정)

@export var mural_id := "mural"
@export var picture := "stones"
@export var lines := ""          ## '|' 로 줄 나눔
@export var order := ""          ## picture = plates 일 때 발판 순서 ("2,0,3,1")
var _t := 0.0

func _ready() -> void:
	prompt = "살펴보기"
	ZoneObjects.prop_sprite(self, "props/mural_slab")
	var g: Dictionary = Data.raw.graphics.mural
	ZoneObjects.solid_rect(self, Vector2(g.solid[0], g.solid[1]))

func interact(_p: Node) -> void:
	Game.data.flags["mural_" + mural_id] = true
	var i := 0
	for l in lines.split("|", false):
		get_tree().create_timer(i * 1.6, false).timeout.connect(Game.notify.bind(l, Color(0.75, 0.9, 1.0)))
		i += 1

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var g: Dictionary = Data.raw.graphics.mural
	var pr: Array = g.panel
	var o := Vector2(-25 + float(pr[0]), float(pr[1]))
	var W := float(pr[2]); var H := float(pr[3])
	var a := 0.75 + 0.25 * sin(_t * float(g.pulse))
	var ink := Color(g.ink[0], g.ink[1], g.ink[2]) * (float(g.ink_hdr) * a)
	ink.a = 1.0
	var dim := Color(g.dim[0], g.dim[1], g.dim[2])
	draw_rect(Rect2(o, Vector2(W, H)), dim, false, 1.0)                     # 그림 테두리
	match picture:
		"stones":
			draw_rect(Rect2(o + Vector2(2, H - 6), Vector2(W - 4, 1)), dim)       # 땅
			var xs := [3, 7, 11, 15, 19, 23, 26]
			var ys := [12, 6, 9, 4, 8, 5, 11]
			for i in 7: draw_rect(Rect2(o + Vector2(xs[i], ys[i]), Vector2(3, 3)), ink)
			draw_rect(Rect2(o + Vector2(13, H - 14), Vector2(4, 8)), dim)         # 그 아래 서 있는 크로놀리스
		"plates":
			var ord := order.split(",", false)
			for i in ord.size():
				var px := 3 + int(ord[i]) * 7
				draw_rect(Rect2(o + Vector2(px, H - 8), Vector2(5, 3)), dim)
				for d in i + 1: draw_rect(Rect2(o + Vector2(px + (d % 2) * 3, H - 12 - (d / 2) * 3), Vector2(2, 2)), ink)
			draw_rect(Rect2(o + Vector2(12, 4), Vector2(6, 10)), ink)             # 위에 조각
		"bloom":
			for i in 5:
				var x := 3 + i * 6
				var h := 4 + (i * 3 + int(_t)) % 7
				draw_rect(Rect2(o + Vector2(x + 1, H - 3 - h), Vector2(1, h)), dim)
				draw_rect(Rect2(o + Vector2(x, H - 5 - h), Vector2(3, 3)), ink if (i + int(_t)) % 2 == 0 else dim)
		"aurelian":
			draw_rect(Rect2(o + Vector2(8, 10), Vector2(4, 4)), dim)              # 사람 머리
			draw_rect(Rect2(o + Vector2(7, 14), Vector2(6, 12)), dim)
			draw_rect(Rect2(o + Vector2(18, 6), Vector2(6, 18)), ink)             # 결정
			draw_rect(Rect2(o + Vector2(13, 16), Vector2(5, 1)), ink)             # 뻗은 손
	_draw_prompt(-66)
