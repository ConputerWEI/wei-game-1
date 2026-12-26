extends RefCounted
## 钟楼迎击。a、b 为出手前的敌我胸点，t 为 elapsed - 0.43 秒。

const BRONZE := Color("#996231")
const EDGE := Color("#e9bc70")
const LIGHT := Color("#fff0bb")
const JADE := Color("#81cfae")


static func jab(c: CanvasItem, a: Vector2, b: Vector2, t: float, guarded: bool) -> void:
	var span: float = a.distance_to(b)
	if t <= -0.12 or t >= 0.24 or span < 1.0:
		return
	var axis: Vector2 = (b - a) / span
	var across := Vector2(-axis.y, axis.x)
	if across.y < 0.0:
		across = -across
	# 局部 x 沿杆指向主角。竖向从人物肩外过，斜邻格稍向下让开脸。
	var offset: float = 3.0 + 26.0 * axis.y * axis.y
	c.draw_set_transform_matrix(Transform2D(axis, across, b + across * offset))
	var drive: float = smoothstep(-0.12, 0.0, t)
	var slip: float = smoothstep(0.0, 0.115, t)
	var stop: float = -16.0 if guarded else -10.0
	var tip := Vector2(lerpf(-span + 25.0, stop, drive), 3.5 * (1.0 - drive))
	if guarded:
		tip += Vector2(-3, 17) * slip
	else:
		tip.x -= 9.0 * slip
	if t < 0.115:
		var opacity: float = smoothstep(-0.12, -0.058, t) * (1.0 - slip)
		var length: float = minf(88.0, span * 0.64) * (1.0 - 0.72 * slip)
		var back := Vector2(maxf(-span + 20.0, tip.x - length), 4.0 + slip * 3.0)
		_thrust(c, back, tip, opacity)
	if guarded:
		_turn(c, t)
	elif t >= 0.0 and t < 0.115:
		# 未卸开时只留两片擦开的铜屑。
		var edge := Color(EDGE, 1.0 - slip)
		var hit := Vector2(-11.0 - 5.0 * slip, 0.0)
		c.draw_line(hit + Vector2(-3, -2), hit + Vector2(-9, -6 - 2 * slip), edge, 2.0, true)
		c.draw_line(hit + Vector2(-2, 3), hit + Vector2(-5, 8 + 6 * slip), edge, 1.6, true)
	c.draw_set_transform(Vector2.ZERO)


static func _thrust(c: CanvasItem, back: Vector2, tip: Vector2, alpha: float) -> void:
	if alpha < 0.02 or tip.x - back.x < 4.0:
		return
	# 留一寸亮锋。隔两格只画随杆头行进的一截气痕。
	var shoulder: Vector2 = tip.lerp(back, 0.24)
	var tail: Vector2 = back.lerp(tip, 0.35)
	c.draw_polygon(PackedVector2Array([
		back, shoulder + Vector2(0, -2), tip, shoulder + Vector2(0, 2.5)]),
		PackedColorArray([Color(BRONZE, 0), Color(EDGE, alpha), Color(LIGHT, alpha), Color(BRONZE, alpha)]))
	c.draw_line(tail, tip, Color(EDGE, 0.85 * alpha), 1.7, true)
	c.draw_line(shoulder, tip, Color(LIGHT, alpha), 2.0, true)


static func _turn(c: CanvasItem, t: float) -> void:
	if t <= -0.04 or t >= 0.204:
		return
	var brace: float = smoothstep(-0.04, 0.0, t)
	var roll: float = smoothstep(0.0, 0.204, t)
	var alpha: float = brace * (1.0 - roll)
	if alpha < 0.02:
		return
	# 青锋从腕外托住枪尖，再顺势下带。尾部收得比杆头稍晚。
	var top := Vector2(-35.0 + 12.0 * roll, -8.0 + 17.0 * roll)
	var pivot := Vector2(-15.0 - 5.0 * roll, 1.0 + 16.0 * roll)
	var heel := Vector2(-24.0 - 17.0 * roll, 18.0 + 9.0 * roll)
	var upper := Vector2(pivot.x - 7.0, pivot.y - 7.0 + 3.0 * roll)
	var lower := Vector2(pivot.x - 1.0, pivot.y + 9.0 - 3.0 * roll)
	var turn := PackedVector2Array([top, upper, pivot, lower, heel])
	c.draw_colored_polygon(PackedVector2Array([
		top, upper, pivot, lower, heel, lower - Vector2(4, 2),
		pivot - Vector2(6, 0), upper - Vector2(3, -2)]), Color(JADE, alpha * 0.81))
	c.draw_polyline(turn, Color(0.81, 0.98, 0.84, alpha), 2.1, true)
