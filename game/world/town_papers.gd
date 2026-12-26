extends RefCounted
## 陶记经手的两张干帖和一份湿拓。按小人手中的实际像素尺寸刻字、落印。
enum Kind { NOTICE, INVITATION, RUBBING, REVERSE }
const INK := Color("#392a27")
const SEAL := Color("#b32b23")
const SILK := Color("#fff1cf")
const STROKES := [
	[2,15,6,10,5], [13,6,10,15,8], [4,15,2,7,5],
	[10,7,8,14,5], [3,13,5,15,2], [4,14,5,6,9]
]
static var _cache: Dictionary = {}


static func texture(kind: Kind) -> Texture2D:
	if not _cache.has(kind):
		var img := _wet(kind == Kind.REVERSE) if kind >= Kind.RUBBING else _dry(kind == Kind.INVITATION)
		_cache[kind] = ImageTexture.create_from_image(img)
	return _cache[kind]


static func _script(img: Image, x: int, y: int, count: int, ink: Color) -> void:
	for i: int in count:
		var rows: Array = STROKES[(x+i*5)%STROKES.size()]
		for j: int in rows.size():
			for bit: int in 4:
				if int(rows[j]) & (1<<bit):
					img.set_pixel(x+bit,y+i*6+j,ink)


static func _seal(img: Image, x: int, y: int) -> void:
	img.fill_rect(Rect2i(x,y,9,9),SEAL)
	img.fill_rect(Rect2i(x+1,y+1,7,7),Color("#f5b889"))
	img.fill_rect(Rect2i(x+2,y+2,5,5),SEAL)
	for i: int in [3,5]:
		img.fill_rect(Rect2i(x+i,y+i-2,1,4),SILK)
	img.set_pixel(x,y+6,SILK)
	img.set_pixel(x+8,y+2,Color("#d88961"))


static func _dry(invitation: bool) -> Image:
	var img := Image.create_empty(24,31,false,Image.FORMAT_RGBA8)
	img.fill(INK)
	img.fill_rect(Rect2i(1,1,22,29),Color("#dcbe87"))
	img.fill_rect(Rect2i(1,1,21,28),SILK)
	var edge := Color("#b45537") if invitation else Color("#9e8055")
	img.fill_rect(Rect2i(2,2,19,26),edge)
	img.fill_rect(Rect2i(3,3,17,24),Color("#f9e7be"))
	for y: int in [10,21]:
		img.fill_rect(Rect2i(1,y,21,1),Color("#dfbf84"))
		img.fill_rect(Rect2i(1,y+1,21,1),SILK)
	_script(img,15,4,2,INK)
	_script(img,9,5,3 if invitation else 2,INK)
	_script(img,4,6,2,Color("#5f4634"))
	_seal(img,12,17)
	# 早先的讣帖和夜里送到的席帖都有纸折内的干灶灰。
	for p: Vector2i in [Vector2i(4,25),Vector2i(6,23),Vector2i(7,25),Vector2i(9,24),Vector2i(5,20)]:
		img.set_pixelv(p,Color("#716054"))
	img.fill_rect(Rect2i(21,0,3,2),Color.TRANSPARENT)
	img.fill_rect(Rect2i(20,2,3,2),Color("#b89060"))
	img.fill_rect(Rect2i(0,29,2,2),Color.TRANSPARENT)
	return img


static func _wet(reverse: bool) -> Image:
	var img := Image.create_empty(42,29,false,Image.FORMAT_RGBA8)
	# 边沿吸水的深浅随纸纤维变化。两面用同一条破口和水线，翻开后左右对调。
	for x: int in 42:
		var top := 1 if x < 3 or x in [16,17,39,40,41] else 0
		var end := 27 if x in [0,1,9,10,11,30,31,41] else 28
		var stain := 22+roundi(2*sin(x*0.38)+sin(x*0.95))
		for y: int in range(top,end+1):
			var col := Color("#f7dda0") if reverse else Color("#ded6b7")
			if y >= stain:
				col = Color("#ba9767") if reverse else Color("#97a193")
			elif y == stain-1 or y == 5+x%3 and x < 7:
				col = Color("#c99865") if reverse else Color("#afb9a7")
			if y == top or y == end or x == 0 or x == 41:
				col = INK
			img.set_pixel(41-x if reverse else x,y,col)
	if reverse:
		# 迎灯后显出的暗款。朱印从纸背透过来，位置与正面相反。
		img.fill_rect(Rect2i(3,3,9,9),Color("#d89969"))
		img.fill_rect(Rect2i(4,4,7,7),Color("#e9bf7b"))
		for x: int in [32,26,20,14]:
			_script(img,x,4,2,Color("#93704a"))
		img.fill_rect(Rect2i(5,17,32,1),Color("#b8894b"))
		for x: int in [29,23,17,11]:
			_script(img,x,19,1,INK)
	else:
		# 拓下来的阴文露出纸色，墨面沿边剥落，和干帖上的墨笔区别开。
		var soot := Color("#354044")
		img.fill_rect(Rect2i(3,3,20,18),soot)
		for i: int in 24:
			img.set_pixel(3+(i*7)%20,3+(i*5)%18,Color("#7a7d6c"))
		for x: int in [6,11,17]:
			_script(img,x,5,2,SILK)
		img.fill_rect(Rect2i(4,18,17,1),Color("#c5be9f"))
		_script(img,25,4,2,INK)
		_seal(img,30,3)
		# 印下的一枚指印，保留断续指脊和水洇。
		for y: int in range(-5,6):
			for x: int in range(-4,5):
				var d := x*x*1.4+y*y
				if d <= 27:
					var tint := Color("#ce7352") if d < 4 or d > 21 or (d > 9 and d < 15) else SEAL
					img.set_pixel(32+x+roundi(y*0.32),19+y,tint)
		for x: int in [4,8,16,21,25]:
			img.set_pixel(x,23+x%3,soot)
	return img
