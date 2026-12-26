extends RefCounted
## 青溪问招。at 是宣纸上的图心，留 75 × 60。t 为连续秒，停在任一帧也能辨招。
## 只用局部坐标偏移，不改调用方变换，不请求重绘。

const INK := Color("#2c231e")
const RED := Color("#9c3824")
const PINE := Color("#215447")
const GOLD := Color("#dba75b")
const SILK := Color("#fff1d2")


static func draw(c: Control, kind: String, at: Vector2, t: float) -> void:
	match kind:
		"spear":
			_spear(c, at, t)
		"needle":
			_needle(c, at, t)
		"read":
			_read(c, at, t)


static func _spear(c: Control, at: Vector2, t: float) -> void:
	# 右侧的师傅朝左压枪。蓄得慢、送得快，红缨滞后。
	var wind: float = sin(t * 4.5)
	var push: float = pow(0.5 + 0.5 * wind, 4.0)
	var p := at + Vector2(2.0 - 5.0 * push, 0)
	var lift: float = 3.0 * sin(t * 4.5 - 1.2)
	_mark(c, p, RED, [-10,-3, 1,-13, 13,-14-lift, 28,-19-lift,
			16,-10-lift, 4,-8, -5,0])
	_mark(c, p, RED, [-10,2, 0,7, 12,8+lift, 27,19+lift, 10,15+lift,
			4,13, 8,18, -3,13, -10,6])
	c.draw_line(p + Vector2(-11,0), p + Vector2(32,0), INK, 6.0, true)
	c.draw_line(p + Vector2(-4,-1), p + Vector2(31,-1), GOLD, 1.5, true)
	_mark(c, p, INK, [-32,0, -15,-9, -8,-5, -8,5, -15,9])
	_mark(c, p, SILK, [-26,0, -12,-1, -15,4])
	c.draw_line(p + Vector2(-8,-6), p + Vector2(-8,6), RED, 5.0, true)
	c.draw_line(p + Vector2(-5,-4), p + Vector2(-5,4), INK, 2.0, true)


static func _needle(c: Control, at: Vector2, t: float) -> void:
	# 三枚松青缠柄，针尖朝下依次轻落。落针处只留一道短墨痕。
	_pin(c, at, Vector2(-13,-21), Vector2(-22,12), t)
	_pin(c, at, Vector2(8,-24), Vector2(-13,18), t - 0.16)
	_pin(c, at, Vector2(26,-12), Vector2(-2,20), t - 0.32)
	_mark(c, at, PINE, [-31,20, -21,22, -6,24, 10,22, 3,26, -13,27, -24,25])


static func _pin(c: Control, at: Vector2, head: Vector2, tip: Vector2, t: float) -> void:
	var axis: Vector2 = (tip - head).normalized()
	var p := at + head + axis * (1.5 + 2.5 * sin(t * 4.8))
	var end := p + tip - head
	c.draw_line(p, end, INK, 2.5, true)
	c.draw_line(p, p + axis * 13.0, PINE, 6.0, true)
	c.draw_line(p + axis * 8.0, p + axis * 10.0, GOLD, 6.0, true)


static func _read(c: Control, at: Vector2, t: float) -> void:
	# 挑眉收眼，朱瞳回看。上下墨线始终敞开，避免眨眼误作提示结束。
	var p := at + Vector2(0, 2)
	var gaze := p + Vector2(-2.0 + 3.0 * sin(3.2 * t), 0)
	_mark(c, p, RED, [-29,-9, -17,-19, -3,-23, 12,-22, -5,-19, -16,-15])
	_mark(c, p, INK, [-33,2, -17,-11, -5,-15, 7,-15, 22,-10, 34,-12,
			26,-3, 30,1, 16,11, 3,15, -9,14, -23,7])
	_mark(c, p, SILK, [-24,1, -11,-7, 0,-10, 12,-8, 24,0, 12,9, 0,11, -13,8])
	c.draw_circle(gaze, 9.5, INK, true, -1.0, true)
	c.draw_circle(gaze, 6.5, RED, true, -1.0, true)
	c.draw_circle(gaze, 3.5, INK, true, -1.0, true)
	c.draw_circle(gaze + Vector2(-3,-3), 2.0, SILK, true, -1.0, true)
	_mark(c, p, RED, [3,20, 16,15, 29,8, 21,16, 12,19])


static func _mark(c: Control, p: Vector2, color: Color, xy: Array) -> void:
	var points := PackedVector2Array()
	for i: int in range(0, xy.size(), 2):
		points.append(p + Vector2(xy[i], xy[i + 1]))
	c.draw_colored_polygon(points, color)
