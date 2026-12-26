extends RefCounted
## 桑禾的四帧来自同一张透明图。驿馆和战场共用 128×80 格及 y=76 落脚线。
const SOURCE := preload("res://world/sang_he.png")
const FEET := [Vector2(340,573),Vector2(303,569),Vector2(313,570),Vector2(272,570)]
const HAMMER := 3
static var _sheet: ImageTexture


static func sheet() -> Texture2D:
	if _sheet:
		return _sheet
	var raw := SOURCE.get_image()
	if raw.is_compressed():
		raw.decompress()
	raw.convert(Image.FORMAT_RGBA8)
	var strip := Image.create(512,80,false,Image.FORMAT_RGBA8)
	var side := raw.get_width()/2
	# 一次性对齐每帧脚底，边缘取实色，避免小人在明暗背景上出现浅色毛边。
	for i: int in 4:
		var tile := raw.get_region(Rect2i((i%2)*side,(i>>1)*side,side,side))
		tile.resize(92,92,Image.INTERPOLATE_LANCZOS)
		var base := Vector2i((FEET[i]*(92.0/627.0)).round())
		for y: int in 80:
			var sy := y+base.y-76
			for x: int in 92:
				var dot := tile.get_pixel(x,sy)
				if dot.a >= 0.46:
					dot.a = 1.0
					strip.set_pixel(128*i+64+x-base.x,y,dot)
	_sheet = ImageTexture.create_from_image(strip)
	return _sheet


static func step(phase: float) -> int:
	return [1,0,2,0][posmod(floori(phase*4.0),4)]
