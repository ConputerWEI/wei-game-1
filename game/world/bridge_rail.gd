extends RefCounted
## 三汊驿石桥。1920 × 1080 画布，y = 500 以上留给黎明河面。
## 石材以两像素为一笔，静景只烘一次。可在过场前调用 prepare()。

const WIDTH := 960
const HEIGHT := 290
const TOP := 500
const ROWS := [74, 85, 99, 122, 149, 180, 216, 259, 300]
const JOINTS := [0, 121, 267, 371, 586, 714, 852, 960]
const DARK := Color("#292634")
const SHALE := Color("#504959")
const RIM := Color("#b8a088")
const SUN := Color("#f1c386")
const MOSS := Color("#525542")
static var _stone: Texture2D


static func draw(c: Control, t: float) -> void:
	prepare()
	c.draw_texture_rect(_stone, Rect2(0, TOP, 1920, 580), false)
	# 五个洞口中的碎光随河面推进，两组笔划批量提交。
	var cool := PackedVector2Array()
	var amber := PackedVector2Array()
	var phase: float = floorf(t * 9.0) / 9.0
	for bay: int in 5:
		for i: int in 4:
			var shift: float = 3.7 * bay + i * 2.3
			var x: float = bay * 192 + 41 + 31 * i + roundf(6.0 * sin(phase * 1.7 + shift))
			var y: float = 43 + (bay * 5 + i * 7) % 14
			var length: float = 8.0 + roundf(5.0 * cos(phase * 2.4 + shift))
			var p := Vector2(x * 2.0, TOP + y * 2.0)
			var strokes: PackedVector2Array = amber if (bay + i) % 3 == 1 else cool
			strokes.append(p)
			strokes.append(p + Vector2(length * 2.0, 0))
	c.draw_multiline(cool, Color("#c4deec91"), 2.0)
	c.draw_multiline(amber, Color("#ffca86ae"), 2.0)


static func prepare() -> void:
	if _stone != null:
		return
	var im := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 37261
	_paving(im, rng)
	_water(im, rng)
	_rail(im, rng)
	_stone = ImageTexture.create_from_image(im)


static func _box(im: Image, x: int, y: int, w: int, h: int, tone: Color) -> void:
	var rect := Rect2i(x, y, w, h).intersection(Rect2i(0, 0, WIDTH, HEIGHT))
	if rect.has_area():
		im.fill_rect(rect, tone)


static func _paving(im: Image, rng: RandomNumberGenerator) -> void:
	im.fill(DARK)
	# 桥心磨得浅，近处背光。错缝的石板向画面底部逐排放大。
	for row: int in range(ROWS.size() - 1):
		var y: int = ROWS[row]
		var h: int = ROWS[row + 1] - y
		var x: int = -31 - (row % 2) * 58
		var index: int = 0
		while x < WIDTH:
			var w: int = rng.randi_range(87, 138) + row * 11
			var skew: int = roundi((x - 480.0) * h * 0.00105)
			var stone := Color("#797684").lerp(Color("#474354"), row * 0.113)
			var warm: float = maxf(0.0, 1.0 - absf(x + w * 0.5 - 375.0) / 252.0)
			stone = stone.lerp(Color("#cd9780"), warm * 0.27).lightened(rng.randf_range(0.0, 0.052))
			var lip: Color = stone.lightened(0.20)
			var shade: Color = stone.darkened(0.19)
			_box(im, x, y, w, h - 1, stone)
			_box(im, x, y, w, 1, shade)
			_box(im, x + 2, y + 1, w - 6, 1, lip)
			_box(im, x + 1, y + h - 3, w - 1, 2, shade)
			# 局部石纹、旧水印与石板崩角。
			for j: int in range(11 + row * 3):
				var px: int = x + rng.randi_range(3, w - 9)
				var py: int = y + rng.randi_range(1, h - 4)
				var chip: Color = stone.lerp(shade if j % 3 != 0 else lip, rng.randf_range(0.21, 0.75))
				_box(im, px, py, rng.randi_range(2, 7 + row), 1 + j % 2, chip)
			for j: int in 4:
				var notch: int = x + rng.randi_range(4, w - 10)
				_box(im, notch, y, rng.randi_range(3, 11), 2, stone)
				_box(im, notch, y + h - 2, rng.randi_range(2, 6), 1, DARK)
			if index > 0:
				for dy: int in range(h):
					var seam: int = x + roundi(float(dy) / h * skew)
					_box(im, seam, y + dy, 2, 1, DARK)
					_box(im, seam + 2, y + dy, 1, 1, lip if dy % 6 != 0 else shade)
				_box(im, x - 3, y, 7, 2, DARK)
				if (row + index) % 3 == 0:
					_box(im, x - 5, y + 1, 7, 2, MOSS)
					_box(im, x - 4, y, 3, 1, Color("#929052"))
			x += w
			index += 1
	# 河面返光压在磨亮的砖棱上，不在两位人物脚下画整条亮带。
	for i: int in 83:
		var y: int = rng.randi_range(87, 280)
		var x: int = 371 + rng.randi_range(-68, 68) + rng.randi_range(-23, 23)
		var glint := Color("#dda785").lerp(Color("#716277"), (y - 87) / 210.0)
		_box(im, x, y, rng.randi_range(2, 17), 1, glint)


static func _water(im: Image, rng: RandomNumberGenerator) -> void:
	_box(im, 0, 0, WIDTH, 74, Color("#43516a"))
	_box(im, 0, 37, WIDTH, 27, Color("#546780"))
	for i: int in 385:
		var x: int = rng.randi_range(0, 958)
		var y: int = rng.randi_range(35, 61)
		var tone := Color("#364966").lerp(Color("#89a5bb"), rng.randf())
		if absi(x - 376) < 76 or absi(x - 790) < 19 or absi(x - 154) < 24:
			tone = tone.lerp(Color("#ffb777"), rng.randf_range(0.32, 0.92))
		_box(im, x, y, rng.randi_range(3, 29), 1 + i % 2, tone)


static func _rail(im: Image, rng: RandomNumberGenerator) -> void:
	# 底槛、短柱和外挑石托。柱顶不越过压纸平面。
	_box(im, 0, 61, WIDTH, 21, DARK)
	_box(im, 0, 62, WIDTH, 3, RIM)
	_box(im, 0, 65, WIDTH, 7, Color("#655e66"))
	_box(im, 0, 72, WIDTH, 5, SHALE)
	_box(im, 0, 76, WIDTH, 2, Color("#38303a"))
	for i: int in 6:
		var x: int = i * 192
		_box(im, x - 31, 71, 75, 11, DARK)
		_box(im, x - 29, 63, 58, 14, DARK)
		_box(im, x - 27, 65, 53, 9, SHALE)
		_box(im, x - 26, 64, 44, 3, RIM)
		_box(im, x - 21, 53, 42, 11, DARK)
		_box(im, x - 19, 55, 38, 7, Color("#827476"))
		_box(im, x - 16, 31, 32, 27, DARK)
		_box(im, x - 14, 33, 26, 22, Color("#625967"))
		_box(im, x - 13, 36, 4, 19, RIM)
		_box(im, x + 8, 35, 4, 19, Color("#423847"))
		_box(im, x - 7, 37, 13, 16, SHALE)
		_box(im, x - 5, 39, 9, 12, Color("#797080"))
		for j: int in 3:
			_box(im, x - 27 + 4 * j, 30 + 3 * j, 54 - 8 * j, 4, DARK)
			_box(im, x - 25 + 4 * j, 30 + 3 * j, 47 - 8 * j, 2, Color("#807076"))
		for j: int in 10:
			var mx: int = x + rng.randi_range(-29, 29)
			var my: int = rng.randi_range(71, 80)
			_box(im, mx, my, rng.randi_range(3, 8), 2, MOSS)
			_box(im, mx + 1, my - 1, 2, 1, Color("#949260"))
	# 整石栏顶。纸角落在 x = 485（画布 970）的长石中段。
	_box(im, 0, 0, WIDTH, 32, DARK)
	for i: int in range(JOINTS.size() - 1):
		var x: int = JOINTS[i]
		var w: int = JOINTS[i + 1] - x - 1
		var top := Color("#97877b").lerp(Color("#bd9f83"), rng.randf_range(0.0, 0.52))
		_box(im, x, 1, w, 14, top)
		_box(im, x, 2, w, 2, Color("#d6b38d"))
		_box(im, x + 2, 1, w - 6, 1, SUN)
		_box(im, x, 14, w, 2, RIM)
		_box(im, x + 1, 16, w - 1, 9, Color("#71646a"))
		_box(im, x + 1, 17, w - 4, 2, Color("#8c7a75"))
		_box(im, x + 2, 26, w - 3, 3, SHALE)
		for j: int in 29:
			var px: int = x + rng.randi_range(3, w - 10)
			var py: int = rng.randi_range(3, 23)
			if py < 16 and absi(px - 485) < 46:
				continue
			_box(im, px, py, rng.randi_range(2, 9), 1, RIM if py < 15 else SHALE)
		_box(im, x + w - 4, 0, 4, 3, DARK)
		_box(im, x + w - 7, 14, 7, 3, SHALE)
		_box(im, x + 1, 6, 1, 9, SUN)
