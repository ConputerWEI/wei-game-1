extends RefCounted
## 钟楼两式系缆桩。foot 使用棋盘原脚点，right 区分横铜舌和穿缆铜环。

const INK := Color("#1b131d")
const IRON := Color("#35303a")
const STEEL := Color("#786462")
const WOOD := Color("#593026")
const GRAIN := Color("#93512e")
const OAK := Color("#bb7139")
const EDGE := Color("#efae60")
const RUST := Color("#764021")
const BRONZE := Color("#ba7434")
const BRASS := Color("#edab50")
const WEAR := Color("#ffe194")
const TWINE := Color("#c08a51")
const FLAX := Color("#ffd190")
const CORD := Color("#b52b22")
const RED := Color("#ee4b27")
const SILK := Color("#ff9661")
const SHADE := Color("#681d23")


static func post(c: CanvasItem, foot: Vector2, right: bool) -> void:
	# 与练功桩的脚点、投影和边界一致，含影 x ±26，y -53 至 11。
	var p: Vector2 = foot.round()
	c.draw_set_transform(p + Vector2(0, 3), 0.0, Vector2(1, 8.0 / 26.0))
	c.draw_circle(Vector2.ZERO, 26, Color("#110e2099"))
	c.draw_circle(Vector2.ZERO, 20, Color("#150f1bcc"))
	c.draw_set_transform(p)
	_timber(c)
	if right:
		_eye(c)
	else:
		_crossbar(c)
	_lash(c)
	if right:
		_right_rope(c)
	else:
		_left_rope(c)
	c.draw_set_transform(Vector2.ZERO)


static func _cord(c: CanvasItem, path: PackedVector2Array, tint: Color, width: float) -> void:
	c.draw_polyline(path, INK, width + 3.0)
	c.draw_polyline(path, tint, width)


# 铁脚压在木地板上，背光面压深，受力边沿留出铜钉。
static func _timber(c: CanvasItem) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-22, -2), Vector2(-15, -6), Vector2(13, -6), Vector2(22, -2),
		Vector2(23, 3), Vector2(16, 7), Vector2(-16, 7), Vector2(-23, 3)]), INK)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-21, -1), Vector2(-14, -4), Vector2(13, -4), Vector2(21, -1),
		Vector2(21, 2), Vector2(15, 5), Vector2(-15, 5), Vector2(-21, 2)]), IRON)
	c.draw_polyline(PackedVector2Array([
		Vector2(-20, -1), Vector2(-16, -4), Vector2(-12, -4)]), STEEL, 1.6)
	c.draw_circle(Vector2(-17, 1), 1.6, BRASS)
	c.draw_circle(Vector2(17, 1), 1.6, BRONZE)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-16, -36), Vector2(-11, -41), Vector2(12, -41), Vector2(16, -37),
		Vector2(16, -3), Vector2(11, 3), Vector2(-10, 3), Vector2(-16, -3)]), INK)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-14, -36), Vector2(-9, -39), Vector2(12, -39), Vector2(14, -35),
		Vector2(14, -4), Vector2(8, 1), Vector2(-8, 1), Vector2(-14, -4)]), WOOD)
	c.draw_rect(Rect2(-13, -35, 16, 30), GRAIN)
	c.draw_rect(Rect2(-11, -35, 5, 29), OAK)
	c.draw_rect(Rect2(9, -36, 4, 31), IRON)
	c.draw_line(Vector2(-12, -35), Vector2(-12, -28), EDGE, 1.8)
	c.draw_line(Vector2(-10, -15), Vector2(-10, -8), EDGE, 1.7)
	c.draw_line(Vector2(-5, -13), Vector2(-5, -5), WOOD, 1.8)
	c.draw_line(Vector2(6, -16), Vector2(6, -10), GRAIN, 2)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-18, -9), Vector2(-10, -6), Vector2(9, -6), Vector2(18, -9),
		Vector2(18, 0), Vector2(10, 5), Vector2(-10, 5), Vector2(-18, 0)]), INK)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-16, -6), Vector2(-9, -4), Vector2(8, -4), Vector2(16, -6),
		Vector2(16, -1), Vector2(8, 2), Vector2(-9, 2), Vector2(-16, -1)]), IRON)
	c.draw_polyline(PackedVector2Array([
		Vector2(-16, -6), Vector2(-9, -4), Vector2(7, -4), Vector2(14, -6)]), STEEL, 1.8)
	c.draw_circle(Vector2(-11, -2), 1.5, BRASS)
	c.draw_circle(Vector2(10, -2), 1.5, BRONZE)


# 双角横舌。磨损集中在两肩与正面的止退销。
static func _crossbar(c: CanvasItem) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-25, -52), Vector2(-15, -51), Vector2(-11, -47), Vector2(10, -47),
		Vector2(16, -51), Vector2(25, -52), Vector2(25, -43), Vector2(18, -37),
		Vector2(7, -35), Vector2(-8, -35), Vector2(-19, -38), Vector2(-25, -43)]), INK)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-23, -49), Vector2(-16, -49), Vector2(-11, -45), Vector2(11, -45),
		Vector2(17, -49), Vector2(23, -49), Vector2(23, -44), Vector2(17, -39),
		Vector2(-17, -39), Vector2(-23, -43)]), RUST)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-23, -49), Vector2(-16, -49), Vector2(-11, -45), Vector2(11, -45),
		Vector2(17, -49), Vector2(23, -49), Vector2(19, -43), Vector2(12, -41),
		Vector2(-15, -41), Vector2(-23, -45)]), BRONZE)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-23, -49), Vector2(-16, -49), Vector2(-11, -45), Vector2(12, -45),
		Vector2(18, -49), Vector2(23, -49), Vector2(17, -44), Vector2(10, -43),
		Vector2(-16, -43)]), BRASS)
	c.draw_polyline(PackedVector2Array([
		Vector2(-22, -49), Vector2(-17, -49), Vector2(-13, -45), Vector2(-6, -45)]), WEAR, 2)
	c.draw_polyline(PackedVector2Array([
		Vector2(13, -45), Vector2(18, -49), Vector2(22, -49)]), WEAR, 2)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-8, -42), Vector2(8, -42), Vector2(9, -34), Vector2(4, -30),
		Vector2(-5, -30), Vector2(-9, -34)]), INK)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-6, -41), Vector2(6, -41), Vector2(6, -35), Vector2(2, -32),
		Vector2(-4, -33), Vector2(-6, -35)]), BRONZE)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-6, -41), Vector2(2, -41), Vector2(-1, -34), Vector2(-5, -34)]), BRASS)
	c.draw_line(Vector2(-6, -40), Vector2(3, -40), WEAR, 2)
	c.draw_circle(Vector2(1, -37), 1.8, RUST)


# 竖环露出穿绳孔，右侧短舌扣在木颈上。
static func _eye(c: CanvasItem) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-13, -29), Vector2(-13, -42), Vector2(-9, -49), Vector2(-4, -53),
		Vector2(4, -53), Vector2(11, -49), Vector2(15, -42), Vector2(14, -31),
		Vector2(9, -27)]), INK)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-11, -30), Vector2(-11, -42), Vector2(-7, -48), Vector2(-3, -51),
		Vector2(4, -51), Vector2(9, -47), Vector2(13, -41), Vector2(12, -33),
		Vector2(6, -28)]), BRONZE)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-11, -34), Vector2(-11, -42), Vector2(-7, -48), Vector2(-3, -51),
		Vector2(4, -51), Vector2(9, -47), Vector2(10, -44), Vector2(0, -45),
		Vector2(-6, -37)]), BRASS)
	c.draw_polyline(PackedVector2Array([
		Vector2(-10, -41), Vector2(-7, -46), Vector2(-2, -50), Vector2(4, -50)]), WEAR, 2.4)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-7, -36), Vector2(-7, -41), Vector2(-3, -46), Vector2(4, -46),
		Vector2(9, -41), Vector2(9, -34), Vector2(4, -32), Vector2(-3, -32)]), INK)
	c.draw_polyline(PackedVector2Array([
		Vector2(-5, -36), Vector2(-5, -41), Vector2(-2, -44), Vector2(4, -44)]), RUST, 2)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-18, -34), Vector2(-11, -38), Vector2(13, -38), Vector2(20, -35),
		Vector2(21, -28), Vector2(13, -25), Vector2(-12, -25), Vector2(-18, -28)]), INK)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-16, -33), Vector2(-10, -36), Vector2(11, -36), Vector2(18, -33),
		Vector2(18, -30), Vector2(7, -27), Vector2(-11, -27), Vector2(-16, -29)]), GRAIN)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-15, -33), Vector2(-9, -36), Vector2(12, -36), Vector2(16, -33),
		Vector2(7, -31), Vector2(-9, -31)]), OAK)
	c.draw_polyline(PackedVector2Array([
		Vector2(-14, -33), Vector2(-7, -32), Vector2(0, -32)]), EDGE, 1.8)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(1, -38), Vector2(11, -38), Vector2(17, -34), Vector2(23, -35),
		Vector2(23, -28), Vector2(17, -25), Vector2(6, -26)]), INK)
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(4, -36), Vector2(10, -36), Vector2(16, -32), Vector2(21, -33),
		Vector2(21, -29), Vector2(16, -27), Vector2(8, -28)]), BRONZE)
	c.draw_polyline(PackedVector2Array([
		Vector2(5, -36), Vector2(10, -36), Vector2(16, -32), Vector2(21, -33)]), WEAR, 2.2)


# 两类共用朱绳，不能落脚的格子保留同一颜色。
static func _lash(c: CanvasItem) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(-18, -33), Vector2(-10, -31), Vector2(10, -31), Vector2(18, -33),
		Vector2(18, -19), Vector2(6, -14), Vector2(-9, -15), Vector2(-18, -18)]), INK)
	c.draw_polyline(PackedVector2Array([
		Vector2(-16, -25), Vector2(-6, -22), Vector2(8, -22), Vector2(16, -24)]), SHADE, 8)
	c.draw_polyline(PackedVector2Array([
		Vector2(-16, -29), Vector2(-8, -27), Vector2(8, -27), Vector2(16, -29)]), CORD, 4)
	c.draw_polyline(PackedVector2Array([
		Vector2(-16, -24), Vector2(-8, -22), Vector2(6, -22), Vector2(16, -24)]), RED, 4)
	c.draw_polyline(PackedVector2Array([
		Vector2(-15, -25), Vector2(-8, -23), Vector2(-3, -23)]), SILK, 1.7)
	c.draw_polyline(PackedVector2Array([
		Vector2(-16, -20), Vector2(-8, -18), Vector2(6, -17), Vector2(16, -20)]), CORD, 3)


# 交叉缆从右边落地，余绳在铁脚前收一圈。
static func _left_rope(c: CanvasItem) -> void:
	_cord(c, PackedVector2Array([
		Vector2(-13, -34), Vector2(-5, -28), Vector2(9, -19)]), TWINE, 3.6)
	c.draw_line(Vector2(-14, -34), Vector2(-5, -27), FLAX, 1.6)
	c.draw_line(Vector2(-9, -33), Vector2(-9, -29), RUST, 1.4)
	_cord(c, PackedVector2Array([
		Vector2(12, -34), Vector2(-1, -24), Vector2(-10, -16)]), TWINE, 4)
	c.draw_polyline(PackedVector2Array([
		Vector2(10, -34), Vector2(0, -26), Vector2(-7, -20)]), FLAX, 1.8)
	c.draw_line(Vector2(6, -27), Vector2(6, -31), RUST, 1.5)
	c.draw_line(Vector2(-3, -20), Vector2(-3, -24), RUST, 1.5)
	_cord(c, PackedVector2Array([
		Vector2(11, -21), Vector2(18, -12), Vector2(20, -4), Vector2(19, 3),
		Vector2(12, 7), Vector2(0, 7), Vector2(-4, 4), Vector2(1, 1),
		Vector2(11, 2), Vector2(14, 5), Vector2(11, 7), Vector2(5, 7)]), TWINE, 3.5)
	c.draw_polyline(PackedVector2Array([
		Vector2(12, -19), Vector2(17, -12), Vector2(18, -5)]), FLAX, 1.6)
	c.draw_polyline(PackedVector2Array([
		Vector2(17, 3), Vector2(11, 6), Vector2(2, 6)]), FLAX, 1.6)
	c.draw_circle(Vector2(10, -21), 7, INK)
	c.draw_circle(Vector2(10, -21), 5.5, SHADE)
	c.draw_line(Vector2(6, -19), Vector2(13, -24), RED, 4)
	c.draw_line(Vector2(7, -20), Vector2(12, -24), SILK, 1.6)
	c.draw_line(Vector2(7, -17), Vector2(4, -10), RED, 3)
	c.draw_line(Vector2(8, -25), Vector2(13, -20), SILK, 1.2)


# 麻缆穿过铜环，绕左侧红结垂落在本格。
static func _right_rope(c: CanvasItem) -> void:
	_cord(c, PackedVector2Array([
		Vector2(1, -42), Vector2(-4, -41), Vector2(-10, -33), Vector2(-14, -18),
		Vector2(-20, -6), Vector2(-20, 2), Vector2(-15, 6), Vector2(-7, 7),
		Vector2(0, 5), Vector2(0, 2), Vector2(-6, 0), Vector2(-13, 1),
		Vector2(-14, 4), Vector2(-10, 6)]), TWINE, 4)
	c.draw_polyline(PackedVector2Array([
		Vector2(0, -43), Vector2(-5, -41), Vector2(-10, -32), Vector2(-13, -21)]), FLAX, 1.8)
	c.draw_polyline(PackedVector2Array([
		Vector2(-18, -7), Vector2(-19, 0), Vector2(-14, 4), Vector2(-10, 5)]), FLAX, 1.8)
	_cord(c, PackedVector2Array([
		Vector2(15, -23), Vector2(4, -20), Vector2(-12, -19)]), TWINE, 3.8)
	c.draw_line(Vector2(9, -22), Vector2(-6, -20), FLAX, 1.7)
	_cord(c, PackedVector2Array([
		Vector2(-13, -21), Vector2(1, -15), Vector2(10, -17), Vector2(15, -19)]), CORD, 4)
	c.draw_polyline(PackedVector2Array([
		Vector2(-10, -21), Vector2(2, -16), Vector2(9, -17)]), RED, 1.8)
	c.draw_circle(Vector2(-12, -21), 7, INK)
	c.draw_circle(Vector2(-12, -21), 5.5, SHADE)
	c.draw_line(Vector2(-15, -24), Vector2(-9, -18), RED, 4)
	c.draw_line(Vector2(-15, -25), Vector2(-10, -21), SILK, 1.5)
	c.draw_line(Vector2(-10, -17), Vector2(-6, -11), RED, 3.2)
	c.draw_line(Vector2(-14, -18), Vector2(-8, -23), SILK, 1.2)
	c.draw_line(Vector2(-10, -36), Vector2(-6, -36), RUST, 1.5)
	c.draw_line(Vector2(5, -22), Vector2(6, -19), RUST, 1.5)
