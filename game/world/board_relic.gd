extends RefCounted
## 白鹭号舱板和断开的领木牌。第一次见到时刻好两面，翻板和揭纸只改投影及裁切。
const INK := Color("#39281c")
const EDGE := Color("#291a17")
const CRACK := Color("#57301f")
const CUT := Color("#e5ac65")
const SOLE := [
	"............##...",
	".........##.##...",
	".......#####..##.",
	".###..#######.##.",
	"#############....",
	"#####.#######.##.",
	"#####..######.##.",
	".###....####.....",
	".........###.###.",
	".............###.",
]
static var _boards: Array[ImageTexture] = []
static var _edge: ImageTexture
static var _prints: ImageTexture
static var _halves: Array[ImageTexture] = []


static func grain() -> Texture2D:
	if _boards.is_empty():
		_carve_board()
	return _boards[0]


static func draw_plank(layer: Node2D, p: Vector2, flip: float, take: float) -> void:
	if _boards.is_empty():
		_carve_board()
	var turn := clampf(flip,0.0,1.0)*PI
	var flat := absf(cos(turn))
	var depth := roundf(10.0+9.0*sin(turn))
	var h := roundf(106.0*flat)
	var face := Rect2(p.round()-Vector2(130,roundf((h+depth)*0.5)),Vector2(260,h))
	var side := Rect2(face.position+Vector2(-1,h-2),Vector2(262,depth+2))
	layer.draw_texture_rect(_edge,side,false)
	if h < 2:
		return
	var back := flip > 0.5
	layer.draw_texture_rect(_boards[1 if back else 0],face,false,Color.WHITE.darkened(0.28*(1-flat)))
	if not back or take <= 0:
		return
	var width := roundf(130*clampf(take,0.0,1.0))
	if width > 0:
		layer.draw_texture_rect_region(_prints,Rect2(face.position,Vector2(width*2,h)),Rect2(0,0,width,53))


# 角度取绝对弧度，左右两半绕同一块整牌的中心转。p、angle 相等时断口正好相接。
static func draw_half(layer: Node2D, p: Vector2, angle: float, side: int) -> void:
	if _halves.is_empty():
		_split_tally()
	layer.draw_set_transform(p,angle)
	layer.draw_texture(_halves[0 if side < 0 else 1],Vector2(-19,-36))
	layer.draw_set_transform(Vector2.ZERO)


static func _stroke(img: Image, path: Array[int], color: Color) -> void:
	for i: int in range(2,path.size(),2):
		var a := Vector2(path[i-2],path[i-1])
		var b := Vector2(path[i],path[i+1])
		var steps := maxi(absi(path[i]-path[i-2]),absi(path[i+1]-path[i-1]))
		for j: int in steps+1:
			var at := a.lerp(b,float(j)/maxi(1,steps)).round()
			img.set_pixel(int(at.x),int(at.y),color)


static func _carve_board() -> void:
	var wood := Image.create(130,53,false,Image.FORMAT_RGBA8)
	# 断角、斧痕与船舷的水线。两面翻过来，边上的缺口也跟着翻。
	wood.fill_rect(Rect2i(3,0,123,53),EDGE)
	wood.fill_rect(Rect2i(0,3,130,46),EDGE)
	wood.fill_rect(Rect2i(2,4,126,44),Color("#945936"))
	wood.fill_rect(Rect2i(4,2,121,48),Color("#b97441"))
	wood.fill_rect(Rect2i(3,34,124,13),Color("#a3653a"))
	wood.fill_rect(Rect2i(2,44,125,5),Color("#79452c"))
	_stroke(wood,[4,2,35,2,42,3,69,2,106,2,111,3,124,2],CUT)
	_stroke(wood,[124,48,98,48,90,47,51,47,38,45,19,46,4,45],Color("#c68853"))
	_stroke(wood,[3,9,18,9,32,7,60,7,74,9,96,9],Color("#95562f"))
	_stroke(wood,[32,10,48,9,67,10,78,12,104,11,113,12],Color("#ce8e51"))
	_stroke(wood,[4,22,31,21,39,18,49,17,65,21,85,22,106,20,125,21],Color("#9e5f35"))
	_stroke(wood,[9,24,37,23,45,20,53,21,59,23,78,24],Color("#d58f54"))
	_stroke(wood,[5,32,31,32,47,35,56,35,65,33,91,33,109,32],Color("#8f5232"))
	_stroke(wood,[16,39,28,38,61,39,78,38,95,40,118,39],Color("#bd7d4a"))
	_stroke(wood,[74,26,93,26,108,24,123,25],Color("#db9655"))
	# 木节下的阴影和断茬处反光。
	_stroke(wood,[34,26,42,23,50,23,57,26,49,28,43,28,34,26],Color("#874825"))
	_stroke(wood,[42,26,47,25,51,26,46,26],CRACK)
	_stroke(wood,[1,16,13,14,23,15,33,14,47,15],CUT)
	_stroke(wood,[0,14,7,13,22,14,28,13,45,14],EDGE)
	_stroke(wood,[0,15,9,13,14,12,20,11],CRACK)
	_stroke(wood,[129,37,116,37,110,36,98,37,89,36],CUT)
	_stroke(wood,[129,35,116,36,110,35,101,36,91,35],EDGE)
	_stroke(wood,[127,36,119,35,109,30,103,30],CRACK)
	_stroke(wood,[81,0,77,5,70,6,66,8],CRACK)
	wood.fill_rect(Rect2i(79,0,5,2),Color.TRANSPARENT)
	wood.fill_rect(Rect2i(16,51,11,2),Color.TRANSPARENT)
	for back: int in 2:
		if back:
			wood.flip_y()
		var img := wood.duplicate() as Image
		# 铁钉的锈圈与水珠用冷光，避免和印迹混在一起。
		for x: int in [8,120]:
			for y: int in [7,44]:
				img.fill_rect(Rect2i(x-4,y-3,9,8),Color("#764027"))
				img.fill_rect(Rect2i(x-3,y-3,7,7),EDGE)
				img.fill_rect(Rect2i(x-2,y-2,5,5),Color("#625748"))
				img.fill_rect(Rect2i(x-2,y-2,4,2),Color("#e0c6a0"))
				img.fill_rect(Rect2i(x+1,y+1,2,1),Color("#928577"))
		_stroke(img,[20,5,31,5,33,4,44,4],Color("#f4cf91"))
		_stroke(img,[98,46,103,45,112,45],Color("#c8b791"))
		_stroke(img,[65,26,71,26,73,27,81,27],Color("#ecc78a"))
		_boards.append(ImageTexture.create_from_image(img))
	var rim := Image.create(131,7,false,Image.FORMAT_RGBA8)
	rim.fill(EDGE)
	rim.fill_rect(Rect2i(2,1,127,4),Color("#633321"))
	_stroke(rim,[2,1,15,1,22,2,39,2,45,1,88,1],Color("#97603a"))
	_stroke(rim,[50,4,70,3,83,4,101,4,117,3],Color("#402419"))
	_edge = ImageTexture.create_from_image(rim)
	var marks := Image.create(130,53,false,Image.FORMAT_RGBA8)
	for i: int in 5:
		# 左右脚从脚跟到足趾方向一致；第二行步幅更小，压在第一行后面。
		_sole(marks,14+i*21,8+(i%2)*5,i%2 == 0,16)
	for i: int in 6:
		_sole(marks,16+i*17,29+(1-i%2)*5,i%2 == 1,13)
	_prints = ImageTexture.create_from_image(marks)


static func _sole(img: Image, x: int, y: int, left: bool, width: int) -> void:
	for j: int in 10:
		var row: String = SOLE[j if left else 9-j]
		for i: int in row.length():
			if row[i] != "#":
				continue
			var u := x+roundi(i*width/16.0)
			var v := y+roundi((j+i*0.13*(1 if left else -1))*width/16.0)
			img.set_pixel(u,v+1,Color("#edb979ce"))
			img.set_pixel(u,v,Color("#291b16") if i > 4 else Color("#42291c"))


static func _split_tally() -> void:
	var tag := Image.create(38,72,false,Image.FORMAT_RGBA8)
	tag.fill(INK)
	tag.fill_rect(Rect2i(2,2,34,68),Color("#edbd75"))
	tag.fill_rect(Rect2i(4,4,30,64),Color("#905432"))
	tag.fill_rect(Rect2i(6,6,26,60),Color("#edbd75"))
	tag.fill_rect(Rect2i(16,10,6,4),INK)
	tag.fill_rect(Rect2i(17,9,4,6),INK)
	for x: int in [11,19,27]:
		tag.fill_rect(Rect2i(x-1,26,3,26),INK)
	for y: int in [24,43,49]:
		tag.fill_rect(Rect2i(8,y-1,22,3),INK)
	var left := Image.create(38,72,false,Image.FORMAT_RGBA8)
	var right := Image.create(38,72,false,Image.FORMAT_RGBA8)
	for y: int in 72:
		var cut := 19
		if y > 14 and y < 30:
			cut += roundi((y-14)*0.28)
		elif y >= 30 and y < 48:
			cut -= roundi((y-27)*0.20)
		elif y >= 48:
			cut += roundi((62-y)*0.23)
		left.blit_rect(tag,Rect2i(0,y,cut,1),Vector2i(0,y))
		right.blit_rect(tag,Rect2i(cut,y,38-cut,1),Vector2i(cut,y))
		if tag.get_pixel(cut-1,y).r > 0.5:
			left.set_pixel(cut-1,y,Color("#ae6c3b"))
		if tag.get_pixel(cut,y).r > 0.5:
			right.set_pixel(cut,y,Color("#f9d991"))
	_halves.append(ImageTexture.create_from_image(left))
	_halves.append(ImageTexture.create_from_image(right))
