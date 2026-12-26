extends RefCounted
## 招式印。所有路径共用直径 48 的局部坐标，原点在印心，静态顶点只建一次。

static var _blade: PackedVector2Array = PackedVector2Array([
	Vector2(-8, 3), Vector2(7, -12), Vector2(14, -14), Vector2(12, -7),
	Vector2(-3, 8)])
static var _bevel: PackedVector2Array = PackedVector2Array([
	Vector2(-5, 6), Vector2(13, -13), Vector2(12, -7), Vector2(-3, 8)])
static var _sweep: PackedVector2Array = PackedVector2Array([
	Vector2(-17, 5), Vector2(-9, 6), Vector2(1, 4), Vector2(11, -2),
	Vector2(16, -8), Vector2(13, 0), Vector2(8, 6), Vector2(-3, 11),
	Vector2(-10, 11)])
static var _glint: PackedVector2Array = PackedVector2Array([
	Vector2(-6, 15), Vector2(4, 10), Vector2(11, 6), Vector2(6, 13)])
static var _drop_left: PackedVector2Array = PackedVector2Array([
	Vector2(-6, -12), Vector2(-7, -3), Vector2(-10, 0), Vector2(-13, -2),
	Vector2(-12, -5)])
static var _drop_high: PackedVector2Array = PackedVector2Array([
	Vector2(4, -16), Vector2(2, -6), Vector2(-1, -3), Vector2(-4, -5),
	Vector2(-3, -9)])
static var _drop_right: PackedVector2Array = PackedVector2Array([
	Vector2(11, -11), Vector2(10, -6), Vector2(7, -3), Vector2(5, -5),
	Vector2(6, -8)])
static var _palm: PackedVector2Array = PackedVector2Array([
	Vector2(-8, -2), Vector2(11, -2), Vector2(11, 5), Vector2(7, 11),
	Vector2(6, 14), Vector2(-5, 14), Vector2(-6, 10), Vector2(-15, 1),
	Vector2(-15, -2), Vector2(-12, -3), Vector2(-8, 1)])
static var _crease: PackedVector2Array = PackedVector2Array([
	Vector2(-8, 1), Vector2(-2, 3), Vector2(1, 7), Vector2(-1, 8),
	Vector2(-4, 5)])
static var _sail: PackedVector2Array = PackedVector2Array([
	Vector2(-2, -16), Vector2(6, -9), Vector2(11, -2), Vector2(13, 5),
	Vector2(-2, 5)])
static var _jib: PackedVector2Array = PackedVector2Array([
	Vector2(-5, -9), Vector2(-5, 5), Vector2(-15, 5), Vector2(-9, -1)])
static var _hull: PackedVector2Array = PackedVector2Array([
	Vector2(-16, 7), Vector2(-9, 9), Vector2(8, 9), Vector2(16, 6),
	Vector2(10, 13), Vector2(-9, 13)])
static var _bell: PackedVector2Array = PackedVector2Array([
	Vector2(-12, 10), Vector2(-10, 5), Vector2(-8, -6), Vector2(-4, -10),
	Vector2(4, -10), Vector2(8, -6), Vector2(10, 5), Vector2(12, 10)])
static var _boss: PackedVector2Array = PackedVector2Array([
	Vector2(0, -6), Vector2(3.5, -2), Vector2(0, 2), Vector2(-3.5, -2)])
static var _flame: PackedVector2Array = PackedVector2Array([
	Vector2(-6, -16), Vector2(-3, -8), Vector2(-2, -5), Vector2(0, -8),
	Vector2(1, -3), Vector2(-2, 2), Vector2(-7, 5), Vector2(-12, 3),
	Vector2(-14, -2), Vector2(-13, -7), Vector2(-10, -4), Vector2(-8, -8)])
static var _wick: PackedVector2Array = PackedVector2Array([
	Vector2(-8, -4), Vector2(-5, 0), Vector2(-6, 4), Vector2(-9, 3),
	Vector2(-10, 1)])
static var _needle: PackedVector2Array = PackedVector2Array([
	Vector2(-10, 15), Vector2(8, -10), Vector2(13, -6)])
static var _spear: PackedVector2Array = PackedVector2Array([
	Vector2(5, -9), Vector2(18, -3), Vector2(5, 3), Vector2(7, -3)])
static var _tassel: PackedVector2Array = PackedVector2Array([
	Vector2(0, -7), Vector2(4, -7), Vector2(3, 3), Vector2(-1, 9),
	Vector2(-11, 12), Vector2(-5, 6), Vector2(-12, 7), Vector2(-3, 1)])
static var _wave: PackedVector2Array = PackedVector2Array([
	Vector2(-17, 6), Vector2(-11, 5), Vector2(-7, 2), Vector2(0, -9),
	Vector2(5, -12), Vector2(10, -11), Vector2(14, -7), Vector2(15, -2),
	Vector2(12, -5), Vector2(8, -5), Vector2(5, -2), Vector2(5, 2),
	Vector2(10, 6), Vector2(16, 6), Vector2(11, 10), Vector2(5, 10),
	Vector2(0, 7), Vector2(-2, 3), Vector2(-6, 7), Vector2(-11, 9)])
static var _tide: PackedVector2Array = PackedVector2Array([
	Vector2(-11, 12), Vector2(-4, 10), Vector2(0, 10), Vector2(6, 13),
	Vector2(10, 13), Vector2(4, 16), Vector2(0, 15), Vector2(-5, 13)])
static var _glass: PackedVector2Array = PackedVector2Array([
	Vector2(-9, -11), Vector2(9, -11), Vector2(8, -6), Vector2(2, 0),
	Vector2(8, 6), Vector2(9, 11), Vector2(-9, 11), Vector2(-8, 6),
	Vector2(-2, 0), Vector2(-8, -6)])
static var _sand: PackedVector2Array = PackedVector2Array([
	Vector2(-6, -8), Vector2(6, -8), Vector2(4, -6), Vector2(-4, -6)])
static var _sand_heap: PackedVector2Array = PackedVector2Array([
	Vector2(-6, 8), Vector2(0, 3), Vector2(6, 8)])
static var _turn_right: PackedVector2Array = PackedVector2Array([
	Vector2(12, -3), Vector2(2, -6), Vector2(12, -13)])
static var _turn_left: PackedVector2Array = PackedVector2Array([
	Vector2(-12, 3), Vector2(-2, 6), Vector2(-12, 13)])
static var _play: PackedVector2Array = PackedVector2Array([
	Vector2(-3, -6), Vector2(7, 0), Vector2(-3, 6)])
static var _arrow: PackedVector2Array = PackedVector2Array([
	Vector2(-3, -12), Vector2(17, 0), Vector2(-3, 12), Vector2(1, 3),
	Vector2(-15, 2), Vector2(-15, -2), Vector2(1, -3)])
static var _sole_left: PackedVector2Array = PackedVector2Array([
	Vector2(-13, -4), Vector2(-11, -8), Vector2(-6, -8), Vector2(-4, -5),
	Vector2(-5, 4), Vector2(-11, 6)])
static var _heel_left: PackedVector2Array = PackedVector2Array([
	Vector2(-11, 9), Vector2(-5, 7), Vector2(-4, 12), Vector2(-8, 14),
	Vector2(-10, 13)])
static var _sole_right: PackedVector2Array = PackedVector2Array([
	Vector2(3, -12), Vector2(7, -15), Vector2(11, -13), Vector2(13, -8),
	Vector2(9, -1), Vector2(3, -3)])
static var _heel_right: PackedVector2Array = PackedVector2Array([
	Vector2(3, 0), Vector2(9, 2), Vector2(8, 7), Vector2(3, 6),
	Vector2(2, 4)])
static var _lozenge: PackedVector2Array = PackedVector2Array([
	Vector2(0, -13), Vector2(12, 0), Vector2(0, 13), Vector2(-12, 0)])
static var _cut: PackedVector2Array = PackedVector2Array([
	Vector2(0, -7), Vector2(6, 0), Vector2(0, 7), Vector2(-6, 0)])


static func draw(c: CanvasItem, id: String, center: Vector2, diameter: float, active: bool = false, dim: bool = false) -> void:
	if diameter <= 0.0:
		return
	var lit: bool = active and not dim
	var base: Color = Color("#262525") if dim else (Color("#9b301f") if lit else Color("#181b23"))
	var rim: Color = Color("#746c60") if dim else (Color("#ffd276") if lit else Color("#bb884c"))
	var gold: Color = Color("#918777") if dim else (Color("#ffdb77") if lit else Color("#edac50"))
	var ivory: Color = Color("#aaa395") if dim else (Color("#fff9dd") if lit else Color("#ffebbe"))
	c.draw_set_transform(center, 0.0, Vector2.ONE * (diameter / 48.0))
	c.draw_circle(Vector2.ZERO, 24, Color("#100f13"), true, -1.0, true)
	c.draw_circle(Vector2.ZERO, 22.8, rim, true, -1.0, true)
	c.draw_circle(Vector2.ZERO, 20.0 if lit else 20.8, base, true, -1.0, true)
	if not dim:
		c.draw_arc(Vector2.ZERO, 21.8, 3.55, 5.12, 16, ivory, 1.6, true)
	match id:
		"basic":  # 平斩 · 斜锋与剑格
			c.draw_colored_polygon(_blade, ivory)
			c.draw_colored_polygon(_bevel, gold)
			c.draw_line(Vector2(-11, 1), Vector2(-1, 11), gold, 3.6, true)
			c.draw_line(Vector2(-6, 6), Vector2(-12, 12), ivory, 4, true)
		"skill_boyu":  # 拨雨 · 撩弧托起三滴雨
			c.draw_colored_polygon(_sweep, ivory)
			c.draw_colored_polygon(_glint, gold)
			c.draw_colored_polygon(_drop_left, ivory)
			c.draw_colored_polygon(_drop_high, ivory)
			c.draw_colored_polygon(_drop_right, gold)
		"skill_koumen":  # 叩门 · 立掌破守
			c.draw_colored_polygon(_palm, ivory)
			c.draw_line(Vector2(-6, 0), Vector2(-6, -11), ivory, 3.5, true)
			c.draw_line(Vector2(-0.8, 0), Vector2(-0.8, -15), ivory, 3.5, true)
			c.draw_line(Vector2(4.4, 0), Vector2(4.4, -12), ivory, 3.5, true)
			c.draw_line(Vector2(9.6, 0), Vector2(9.6, -8), ivory, 3.5, true)
			c.draw_colored_polygon(_crease, base)
			c.draw_line(Vector2(-6, 13), Vector2(7, 13), gold, 3, true)
		"skill_guifan":  # 归帆 · 两叶帆与翘首小舟
			c.draw_colored_polygon(_sail, ivory)
			c.draw_colored_polygon(_jib, gold)
			c.draw_colored_polygon(_hull, ivory)
		"skill_banxiangzhong":  # 半响钟 · 钟钮、铜身与半圈余韵
			c.draw_circle(Vector2(0, -12), 4, gold, true, -1.0, true)
			c.draw_colored_polygon(_bell, ivory)
			c.draw_line(Vector2(-11, 4), Vector2(11, 4), base, 2.4, true)
			c.draw_colored_polygon(_boss, gold)
			c.draw_circle(Vector2(0, 13), 3, gold, true, -1.0, true)
			c.draw_arc(Vector2.ZERO, 16, -0.73, 0.15, 16, gold, 2.5, true)
			c.draw_arc(Vector2.ZERO, 16, 2.99, 3.87, 16, gold, 2.5, true)
		"skill_xudengzhen":  # 续灯针 · 悬焰与银针
			c.draw_colored_polygon(_flame, gold)
			c.draw_colored_polygon(_wick, ivory)
			c.draw_colored_polygon(_needle, ivory)
			c.draw_line(Vector2(8, -5), Vector2(13, -10), ivory, 4, true)
			c.draw_line(Vector2(-3, 11), Vector2(9, 11), gold, 3, true)
			c.draw_line(Vector2(3, 5), Vector2(3, 17), gold, 3, true)
		"skill_hengjianglan":  # 横江拦 · 横枪与缨尾
			c.draw_line(Vector2(-17, -3), Vector2(8, -3), ivory, 4, true)
			c.draw_colored_polygon(_spear, ivory)
			c.draw_colored_polygon(_tassel, gold)
			c.draw_line(Vector2(-14, 2), Vector2(-9, 2), gold, 2.7, true)
		"skill_tingchaojue":  # 听潮诀 · 一轮月与回卷浪头
			c.draw_circle(Vector2(-8, -9), 4, gold, true, -1.0, true)
			c.draw_colored_polygon(_wave, ivory)
			c.draw_colored_polygon(_tide, gold)
		"wait":  # 待机 · 沙漏
			c.draw_line(Vector2(-11, -12), Vector2(11, -12), gold, 3.5, true)
			c.draw_line(Vector2(-11, 12), Vector2(11, 12), gold, 3.5, true)
			c.draw_colored_polygon(_glass, ivory)
			c.draw_colored_polygon(_sand, base)
			c.draw_colored_polygon(_sand_heap, base)
		"auto":  # 自动 · 双向回环与行令
			c.draw_arc(Vector2.ZERO, 13, -3.04, -0.79, 16, ivory, 3.4, true)
			c.draw_colored_polygon(_turn_right, ivory)
			c.draw_arc(Vector2.ZERO, 13, 0.1, 2.35, 16, ivory, 3.4, true)
			c.draw_colored_polygon(_turn_left, ivory)
			c.draw_colored_polygon(_play, gold)
		"confirm":  # 出招 · 令箭
			c.draw_colored_polygon(_arrow, ivory)
			c.draw_line(Vector2(-15, -7), Vector2(-7, -7), gold, 2.8, true)
			c.draw_line(Vector2(-15, 7), Vector2(-7, 7), gold, 2.8, true)
		"flight":  # 折檐步 · 翻飞燕羽
			c.draw_line(Vector2(-14,14),Vector2(13,-13),ivory,2.8,true)
			for i in 4:
				var at := Vector2(7-i*4,-7+i*4)
				c.draw_line(at,at+Vector2(1,-7+i),gold,3.2,true)
				c.draw_line(at,at+Vector2(7-i,-1),ivory,3.5,true)
			c.draw_arc(Vector2(-8,-6),19,0.34,1.68,16,gold,2.2,true)
		"move":  # 移动 · 错步靴印
			c.draw_colored_polygon(_sole_left, ivory)
			c.draw_colored_polygon(_heel_left, gold)
			c.draw_colored_polygon(_sole_right, ivory)
			c.draw_colored_polygon(_heel_right, gold)
		_:  # 未收录 · 空心菱花
			c.draw_colored_polygon(_lozenge, gold)
			c.draw_colored_polygon(_cut, base)
	c.draw_set_transform(Vector2.ZERO)
