extends SceneTree
## godot --headless --path art/taoji --script ../taoji_lite/export.gd
## 每个姿势记录腰部横坐标。以脚底为基线，避免马尾、信件或剑长改变重心。
const TILE := Vector2i(128, 80)
const COLS := 8
const BASE := 76
const CAST_ROWS := [0, 284, 555, 843, 1122]
const CAST_COLS := [0, 262, 530, 821, 1136, 1402]
const CAST_HIPS := [
	172, 461, 711, 974, 1262,
	139, 430, 678, 965, 1267,
	138, 403, 697, 962, 1276,
	124, 427, 683, 973, 1246
]
const CAST_HEIGHT := [
	69, 70, 70, 70, 71, 64, 63, 67, 62, 64,
	67, 68, 73, 65, 69, 70, 69, 67, 65, 56
]
var _sheet := Image.create(TILE.x * COLS, TILE.y * 8, false, Image.FORMAT_RGBA8)
var _error := false


func _initialize() -> void:
	var base := ProjectSettings.globalize_path("res://").path_join("../..").simplify_path()
	var src := Image.load_from_file(base.path_join("art/taoji_lite/travellers.png"))
	var motion := Image.load_from_file(base.path_join("art/taoji_lite/footwork.png"))
	var company := Image.load_from_file(base.path_join("art/taoji_lite/company.png"))
	if not src or not motion or not company:
		quit(1)
		return
	_row_set(src, 0, CAST_ROWS, CAST_COLS, CAST_HIPS, CAST_HEIGHT)
	_motion(motion)
	_row_set(company, 44, [0, 318, 620, 930, 1247], [0, 300, 609, 931, 1261], [
		165, 482, 762, 1066, 164, 459, 723, 1088,
		150, 453, 778, 1067, 137, 437, 741, 1082
	], [
		67, 50, 68, 67, 73, 68, 53, 67,
		67, 65, 68, 54, 64, 62, 63, 57
	])
	if _error:
		quit(1)
		return
	_expressions()
	var prop_sheet := Image.create(72, 18, false, Image.FORMAT_RGBA8)
	var props := preload("res://review_pixel/props.gd")
	for i: int in range(3):
		var tex := props.make(["shards", "chipped", "rubbing"][i])
		prop_sheet.blit_rect(tex.get_image(), Rect2i(0, 0, 24, 18), Vector2i(24 * i, 0))
	var dest := base.path_join("game/world")
	var ok := _sheet.save_png(dest.path_join("travellers.png")) == OK
	ok = _sheet.save_png("res://review_pixel/cast.png") == OK and ok
	ok = prop_sheet.save_png(dest.path_join("inn_props.png")) == OK and ok
	quit(0 if ok else 1)


func _row_set(src: Image, first: int, rows: Array, cols: Array, hips: Array, heights: Array) -> void:
	if src.get_size() != Vector2i(cols.back(), rows.back()):
		push_error("图集原稿尺寸变动，需更新定位点")
		_error = true
		return
	src.convert(Image.FORMAT_RGBA8)
	# 清理透明边缘的噪点，避免用半透明孤点定脚底。
	for y in src.get_height():
		for x in src.get_width():
			if src.get_pixel(x, y).a < 0.48:
				src.set_pixel(x, y, Color.TRANSPARENT)
	var i := 0
	for y in rows.size() - 1:
		for x in cols.size() - 1:
			var rect := Rect2i(cols[x], rows[y], cols[x+1] - cols[x], rows[y+1] - rows[y])
			if first+i == 46:
				# 秦婆左侧留白里有相邻格的零星笔触。
				rect.position.x += 52
				rect.size.x -= 52
			var cell := src.get_region(rect)
			var bounds := cell.get_used_rect()
			if not bounds.has_area():
				push_error("缺失姿势 %d" % (first + i))
				_error = true
				return
			var glyph := cell.get_region(bounds)
			var hip: int = hips[i] - rect.position.x - bounds.position.x
			_place(first + i, glyph, hip, heights[i])
			i += 1


func _place(index: int, glyph: Image, hip: int, height: int) -> void:
	var ratio := float(height) / glyph.get_height()
	var width := roundi(glyph.get_width() * ratio)
	var top := Vector2i((TILE.x >> 1) - roundi(hip * ratio), BASE - height)
	if top.x < 1 or top.y < 1 or top.x + width >= TILE.x:
		push_error("姿势 %d 越界" % index)
		_error = true
		return
	glyph.fix_alpha_edges()
	glyph.resize(width, height, Image.INTERPOLATE_LANCZOS)
	# 与三维剪裁阈值一致。轻量街景也用实色像素，不在轮廓上混入底色。
	for y in height:
		for x in width:
			var pixel := glyph.get_pixel(x, y)
			pixel.a = 1.0 if pixel.a >= 0.45 else 0.0
			glyph.set_pixel(x, y, pixel)
	var cell := Vector2i(index % COLS, floori(float(index) / COLS)) * TILE
	_sheet.blit_rect(glyph, Rect2i(Vector2i.ZERO, glyph.get_size()), cell + top)


func _motion(src: Image) -> void:
	_row_set(src, 20, [0, 252, 510, 768, 1024], [0, 267, 500, 777, 1035, 1296, 1536], [
		157, 430, 659, 912, 1167, 1407,
		149, 403, 654, 909, 1163, 1420,
		149, 406, 662, 917, 1174, 1427,
		138, 391, 614, 871, 1154, 1411
	], [
		67, 69, 71, 68, 69, 71, 70, 69, 71, 70, 69, 71,
		70, 69, 71, 70, 69, 71, 70, 68, 64, 64, 68, 70
	])


# 小于三像素的眉眼不能依赖缩图取样。把游戏里的眼线、瞳色和唇线作为表情层画在图集上。
const INK := Color("181327")
const IRIS := Color("35435a")
const LIGHT := Color("fff7de")
const SKIN := Color("ffdaa3")
const LIP := Color("a54e39")
const SHADE := Color("dc885b")
const FACE := {
	2: [69,21], 3: [67,21], 20: [77,27], 21: [75,24], 22: [82,21],
	23: [77,25], 24: [77,25], 25: [81,23], 39: [71,26], 42: [68,25]
}


func _expressions() -> void:
	for i: int in FACE:
		var at := _cell(i) + Vector2i(FACE[i][0], FACE[i][1])
		_eye(at)
		_mouth(at + Vector2i(1,4))
	for data: Array in [[4, 64, 21, 5], [10, 64, 24, 5], [11, 63, 24, 6],
			[32,62,27,6], [33,62,27,6], [34,61,26,6], [35,61,27,6], [36,61,27,6], [37,61,25,6]]:
		var at := _cell(data[0]) + Vector2i(data[1], data[2])
		_eye(at)
		_eye(at + Vector2i(data[3],0), true)
		_mouth(at + Vector2i(2,4))


func _cell(i: int) -> Vector2i:
	return Vector2i(i % COLS, floori(float(i) / COLS)) * TILE


func _eye(at: Vector2i, opposite: bool = false) -> void:
	var dir := -1 if opposite else 1
	for i in [-1,0,1]:
		_sheet.set_pixelv(at + Vector2i(i, -1), INK)
	_sheet.set_pixelv(at + Vector2i(-dir,-2), Color("593327"))
	_sheet.set_pixelv(at + Vector2i(-dir,0), LIGHT)
	_sheet.set_pixelv(at, INK)
	_sheet.set_pixelv(at + Vector2i(0,1), IRIS)
	_sheet.set_pixelv(at + Vector2i(-dir,1), SKIN)


func _mouth(at: Vector2i) -> void:
	_sheet.set_pixelv(at, LIP)
	_sheet.set_pixelv(at + Vector2i.RIGHT, SHADE)
