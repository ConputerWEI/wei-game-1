extends RefCounted
## 三汊驿战场道具。每格底部 2 像素透明，脚底基线为 height - 2。
const INK := Color("#20191d")
const BARK := Color("#51302b")
const WOOD := Color("#975332")
const GRAIN := Color("#d38a46")
const IRON := Color("#474854")
const STEEL := Color("#969998")
const DARK_GOLD := Color("#9b5b25")
const GOLD := Color("#edaa42")
const LIGHT := Color("#ffea9b")
const ROPE := Color("#be8c52")
const RED := Color("#bb3026")
const SILK := Color("#ff6541")
const SIZES := {"rope": Vector2i(48, 64), "cart": Vector2i(64, 48), "whistle": Vector2i(32, 32)}
static var _cache: Dictionary[String, Texture2D] = {}


static func sprite(kind: String) -> Texture2D:
	if _cache.has(kind):
		return _cache[kind]
	if not SIZES.has(kind):
		return null
	var size: Vector2i = SIZES[kind]
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	match kind:
		"rope": _hoist(img)
		"cart": _carriage(img)
		"whistle": _whistle(img)
	_cache[kind] = ImageTexture.create_from_image(img)
	return _cache[kind]


static func _box(img: Image, x: int, y: int, w: int, h: int, tint: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), tint)


static func _line(img: Image, x: int, y: int, tx: int, ty: int, width: int, tint: Color) -> void:
	var n := maxi(absi(tx - x), absi(ty - y))
	for i: int in range(n + 1):
		var t := float(i) / maxi(n, 1)
		_box(img, roundi(lerpf(x, tx, t)), roundi(lerpf(y, ty, t)), width, width, tint)


static func _ring(img: Image, x: int, y: int, radius: int, width: int, tint: Color) -> void:
	var inner := maxi(0, radius - width + 1)
	for dy: int in range(-radius, radius + 1):
		var right := floori(sqrt(radius*radius - dy*dy))
		var left := ceili(sqrt(maxi(0, inner*inner - dy*dy)))
		if left <= right:
			_box(img, x + left, y + dy, right - left + 1, 1, tint)
			_box(img, x - right, y + dy, right - left + 1, 1, tint)


static func _hub(img: Image, x: int, y: int) -> void:
	_ring(img, x, y, 5, 6, INK)
	_ring(img, x, y, 4, 5, DARK_GOLD)
	_ring(img, x, y - 1, 3, 4, GOLD)
	_box(img, x - 2, y - 3, 3, 1, LIGHT)
	_box(img, x - 1, y - 1, 3, 3, IRON)
	_box(img, x - 1, y - 1, 2, 1, STEEL)


static func _hoist(img: Image) -> void:
	# 石础、斜撑、两道束铁和压在横梁上的麻绳。
	_line(img, 11, 32, 31, 12, 6, INK)
	_line(img, 12, 33, 32, 13, 4, WOOD)
	_line(img, 12, 33, 32, 13, 1, GRAIN)
	_box(img, 8, 2, 12, 57, INK)
	_box(img, 9, 3, 9, 54, BARK)
	_box(img, 9, 3, 6, 54, WOOD)
	_box(img, 9, 3, 2, 46, GRAIN)
	_box(img, 12, 22, 1, 20, BARK)
	_box(img, 4, 53, 20, 9, INK)
	_box(img, 5, 54, 18, 6, IRON)
	_box(img, 6, 54, 13, 2, STEEL)
	_box(img, 3, 6, 41, 10, INK)
	_box(img, 4, 7, 39, 7, BARK)
	_box(img, 4, 7, 37, 5, WOOD)
	_box(img, 4, 7, 36, 1, GRAIN)
	for y: int in [15, 46]:
		_box(img, 7, y, 14, 5, INK)
		_box(img, 8, y+1, 12, 3, IRON)
		_box(img, 10, y+1, 3, 2, STEEL)
		_box(img, 16, y+1, 2, 2, GOLD)
	for x: int in [10, 14, 31, 35]:
		_line(img, x, 5, x - 2, 15, 3, ROPE)
		_line(img, x, 5, x - 2, 15, 1, LIGHT)
	for x: int in [29, 36]:
		_box(img, x, 18, 4, 30, INK)
		_box(img, x + 1, 18, 2, 29, ROPE)
		for y: int in range(22, 46, 4):
			_box(img, x + 1, y, 2, 2, LIGHT)
	_ring(img, 34, 18, 7, 8, IRON)
	_ring(img, 34, 18, 7, 1, INK)
	_hub(img, 34, 18)
	_hub(img, 34, 48)
	_ring(img, 34, 55, 4, 2, STEEL)
	# 朱绳标出截断点，双尾迎风。
	_line(img, 33, 32, 23, 37, 4, RED)
	_line(img, 33, 32, 42, 39, 3, RED)
	_line(img, 33, 32, 23, 37, 1, SILK)
	_box(img, 28, 30, 13, 5, RED)
	_box(img, 29, 30, 10, 2, SILK)
	_box(img, 33, 31, 3, 3, LIGHT)


static func _carriage(img: Image) -> void:
	# 后轮先画，长辕穿过车厢下面，近轮露出八根车辐。
	_ring(img, 39, 23, 13, 5, INK)
	_ring(img, 39, 23, 12, 3, WOOD)
	for y: int in [13, 22]:
		_line(img, 32, y, 58, y + 6, 4, INK)
		_line(img, 32, y, 58, y + 6, 2, GRAIN)
		_box(img, 55, y + 5, 5, 3, IRON)
		_box(img, 56, y + 5, 2, 1, LIGHT)
	_box(img, 4, 8, 38, 19, INK)
	for y: int in [9, 15, 21]:
		_box(img, 5, y, 36, 5, WOOD)
		_box(img, 5, y, 35, 1, GRAIN)
		_box(img, 8, y + 3, 14, 1, BARK)
	_box(img, 2, 24, 43, 5, INK)
	_box(img, 3, 25, 41, 2, GRAIN)
	for x: int in [6, 35]:
		_box(img, x, 3, 5, 24, INK)
		_box(img, x + 1, 4, 3, 21, IRON)
		_box(img, x + 1, 4, 1, 14, STEEL)
		_box(img, x + 1, 8, 2, 2, LIGHT)
	_box(img, 34, 11, 7, 4, RED)
	_line(img, 39, 12, 48, 14, 3, RED)
	_line(img, 39, 12, 48, 14, 1, SILK)
	for i: int in range(8):
		var x := 20 + roundi(14 * cos(i * PI / 4))
		var y := 28 + roundi(14 * sin(i * PI / 4))
		_line(img, 20, 28, x, y, 3, INK)
		_line(img, 20, 28, x, y, 2, GRAIN if i % 2 == 0 else WOOD)
	_ring(img, 22, 29, 16, 6, INK)
	_ring(img, 21, 29, 15, 4, BARK)
	_ring(img, 21, 28, 15, 3, WOOD)
	_ring(img, 21, 28, 14, 1, GRAIN)
	for bolt: Vector2i in [Vector2i(20,14), Vector2i(7,27), Vector2i(34,27), Vector2i(20,41)]:
		_box(img, bolt.x, bolt.y, 2, 2, GOLD)
	_hub(img, 21, 29)


static func _whistle(img: Image) -> void:
	# 铜哨开口朝左下，右端结一根旧朱绦。
	_ring(img, 23, 7, 5, 3, RED)
	_ring(img, 23, 7, 4, 1, SILK)
	_line(img, 20, 10, 27, 21, 3, RED)
	_line(img, 20, 10, 27, 21, 1, SILK)
	_line(img, 19, 12, 23, 26, 3, RED)
	_line(img, 19, 12, 23, 26, 1, SILK)
	_line(img, 4, 19, 16, 7, 9, INK)
	_line(img, 5, 20, 17, 8, 7, DARK_GOLD)
	_line(img, 5, 20, 17, 8, 5, GOLD)
	_line(img, 6, 19, 16, 9, 2, LIGHT)
	_line(img, 15, 8, 22, 15, 2, GOLD)
	_box(img, 13, 15, 4, 4, BARK)
	_box(img, 13, 15, 3, 3, INK)
	_ring(img, 8, 24, 5, 6, INK)
	_ring(img, 8, 24, 4, 2, GOLD)
	_box(img, 5, 21, 4, 1, LIGHT)
