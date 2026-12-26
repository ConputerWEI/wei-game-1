extends RefCounted
## 武当来客。每人一次烘成一张分层小图集，运行时以足、髋、肩、腕为轴做动作。
const INK := 0x171826
const HAIR := 0x282737
const SKIN := 0xc47b53
const FACE := 0xefab72
const PALE := 0xffd393
const GOLD := 0xd29a4e
const LIGHT := 0xffdd8d
const SNOW := 0xfff9e3
const RED := 0xa13928
const HIP := Vector2(45,44)
const SHOULDER := Vector2(40,30)
const GRIP := Vector2(54,37)
const ROBES := {
	"chief_monk":[0x542620,0x9d3728,0xcf5827,0xf8af53,0xd69237],
	"staff_monk":[0x3b3435,0x76604d,0xba8444,0xe7c38a,0x603125],
	"gu": [0x283145,0x485d78,0x728aa0,0xb2c3c7,0x754132],
	"host": [0x173345,0x265372,0x398796,0x92d6d6,0xc89d57],
	"monk": [0x562c2a,0x93432b,0xce6b32,0xf6b055,0x60222a],
	"pole": [0x382534,0x733b39,0x9b5440,0xd5935c,0x302838],
	"courier": [0x1d3339,0x305250,0x537e66,0xa4b685,0x8a3127],
	"scholar": [0x483651,0x735775,0xad8893,0xf2d2ae,0x2c374e],
	"elder": [0x402e33,0x795140,0xa27749,0xdab573,0x43503e],
	"cook": [0x343a4a,0x624334,0xb47840,0xd9b16e,0x812f23],
}
static var _people: Dictionary = {}
static var _lamp_texture: Texture2D
static var _glow_texture: Texture2D


# 沿用行路老人画法，轮廓以透明通道在原生图上印四次，不逐帧走像素。
class Brush:
	const Pixels := preload("res://world/road_people.gd")
	var im := Image.create_empty(96,74,false,Image.FORMAT_RGBA8)
	var ink := Image.create_empty(96,74,false,Image.FORMAT_RGBA8)
	var sheet: Image

	func _init(cells: int) -> void:
		sheet = Image.create_empty(96*cells,74,false,Image.FORMAT_RGBA8)
		sheet.fill(Color.TRANSPARENT)
		ink.fill(Color("#171826"))
		im.fill(Color.TRANSPARENT)

	func p(rgb: int, points: Array) -> void:
		Pixels._paint(im,rgb,points)

	func l(rgb: int, points: Array, width: int = 1) -> void:
		Pixels._pen(im,rgb,points,width)

	func r(rgb: int, x: int, y: int, w: int, h: int) -> void:
		im.fill_rect(Rect2i(x,y,w,h),Color.hex((rgb<<8)|255))

	func stamp(cell: int) -> void:
		var box := im.get_used_rect()
		var origin := Vector2i(96*cell,0)+box.position
		for delta: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT]:
			sheet.blit_rect_mask(ink,im,box,origin+delta)
		sheet.blend_rect(im,box,origin)
		im.fill(Color.TRANSPARENT)


static func _joint(xf: Transform2D, pivot: Vector2, angle: float, shift: Vector2 = Vector2.ZERO) -> Transform2D:
	return xf.translated_local(pivot+shift).rotated_local(angle).translated_local(-pivot)


static func _cell(c: CanvasItem, atlas: Texture2D, cell: int, xf: Transform2D, tint: Color = Color.WHITE) -> void:
	c.draw_set_transform_matrix(xf)
	c.draw_texture_rect_region(atlas,Rect2(0,0,96,74),Rect2(cell*96,0,96,74),tint)


static func prepare(who: String) -> void:
	if not _people.has(who):
		_people[who] = _bake(who)


static func draw(c: CanvasItem, who: String, foot: Vector2, zoom: float, facing_left: bool, t: float, pose: String = "idle") -> void:
	if who != "gu_plain" and not ROBES.has(who):
		return
	prepare(who)
	var atlas: Texture2D = _people[who]
	if who == "gu_plain":
		who = "gu"
	if who in ["staff_monk","chief_monk"]:
		who = "pole"
	var root := Transform2D(0,Vector2(-zoom if facing_left else zoom,zoom),0,foot.round())
	c.draw_set_transform_matrix(root.scaled_local(Vector2(1,0.21)))
	c.draw_circle(Vector2.ZERO,19,Color("#110e1a6d"))
	c.draw_circle(Vector2.ZERO,13,Color("#0e0c184e"))
	root = root.translated_local(Vector2(-45,-70))
	var walking := pose == "walk"
	var guarding := pose == "block" or (pose == "attack" and who == "gu")
	var hit := pose == "hurt"
	var striking := pose == "attack" and not guarding
	var stride := sin(t*10.4) if walking else 0.0
	var lift := cos(t*10.4) if walking else 0.0
	var breath := sin(t*2.7+float(who.length()))
	var push := 0.77+0.23*sin(t*12.0) if striking else 0.0
	var stance := 0.17 if guarding or striking else 0.03
	# 左右脚交接时卸重，仅抬离地的一只脚，落腿时抵消旋转造成的悬空。
	for side: int in [1,-1]:
		var angle := -(stride*0.45+stance)*side
		var up := maxf(0,lift*side)*4.8
		var offset := Vector2(side*4,26*(1-cos(angle))-up)
		_cell(c,atlas,0,_joint(root,HIP,angle,offset),Color("#a1a4b1") if side == 1 else Color.WHITE)
	var lean := 0.11 if walking else 0.0
	var drop := 1.1*absf(stride)+0.38*breath
	if guarding:
		lean = 0.08
		drop += 2
	if hit:
		lean = -0.29
		drop += 2.5
	var body := _joint(root,HIP,lean+push*0.24,Vector2(push*3,drop))
	var swing := stride*0.37
	var writing := who == "scholar" and pose == "idle"
	var turn := -swing+0.046*breath-0.66*push
	if guarding:
		turn = -0.89+0.035*breath
	elif hit:
		turn = 0.42
	elif writing:
		turn = 0.03*sin(11*t)
	elif who == "gu" and pose == "idle":
		turn -= 0.07*sin(5*t)
	var reach := Vector2(4,1) if guarding or who == "pole" else Vector2(push*3,0)
	var arm := _joint(body,SHOULDER,turn,reach)
	var far_turn := swing*0.5-0.58*push-(0.69 if guarding else 0.0)
	var aim := 0.0
	if who == "pole":
		aim = lerpf(-1.18,-0.07,push)+swing*0.28
		if guarding:
			aim = -0.74
		if hit:
			aim = -1.62
		# 以远肩为圆心，杆轴与臂长圆的交点就是第二处握点。
		var shaft := Vector2.RIGHT.rotated(aim-lean-push*0.24)
		var delta := SHOULDER+reach+(GRIP-SHOULDER).rotated(turn)-Vector2(51,30)
		var forearm := Vector2(14,9)
		var along := shaft.dot(delta)
		var distance := sqrt(maxf(0,along*along+forearm.length_squared()-delta.length_squared()))-along
		far_turn = forearm.angle_to(delta+shaft*distance)
	_cell(c,atlas,3,_joint(body,Vector2(51,30),far_turn))
	_cell(c,atlas,1,body)
	var bow := 0.17+0.04*breath if writing else 0.016*breath
	_cell(c,atlas,2,_joint(body,Vector2(46,25),bow-lean*0.44-0.10*push))
	if who == "pole" and pose != "disarmed":
		_cell(c,atlas,5,_joint(arm,GRIP,aim-turn-lean-push*0.24))
	_cell(c,atlas,4,arm)
	if who in ["gu","monk","scholar","cook","elder"]:
		var twist := 0.08*sin(6*t) if who == "gu" else 0.0
		if who == "elder":
			twist = -turn-lean
		elif who == "cook":
			twist = 0.16*sin(t*3.5)
		if writing:
			twist = 0.2*sin(t*8.5)
		_cell(c,atlas,5,_joint(arm,GRIP,twist))
	c.draw_set_transform(Vector2.ZERO)


static func _bake(who: String) -> Texture2D:
	var b := Brush.new(6)
	var colors: Array = ROBES["gu" if who == "gu_plain" else who]
	# 行缠、靴底。两脚复用同一原件，后脚压暗。
	b.p(colors[0],[41,42,50,42,50,54,48,61,48,66,53,68,53,70,41,70,42,62,40,55])
	b.p(colors[1],[43,45,49,46,47,57,43,58])
	b.r(0x534349,42,57,6,8)
	for y in [58,61,64]:
		b.l(0xad8e6e,[42,y,47,y-2])
	b.l(HAIR,[42,65,47,65,51,67],2)
	b.l(0x857571,[45,66,47,66,50,67])
	b.r(0xc69c71,42,69,11,1)
	b.stamp(0)
	var staff := who in ["staff_monk","chief_monk"]
	if staff:
		who = "monk"
	_body(b,who,colors)
	b.stamp(1)
	if who == "gu_plain":
		who = "gu"
	_head(b,who)
	b.stamp(2)
	# 远手，持书人以左手托纸。
	b.p(colors[0],[49,27,54,28,58,37,64,37,65,43,58,47,51,43])
	b.l(colors[1],[54,31,58,39,63,39],3)
	b.l(colors[3],[55,32,58,37,63,37])
	b.r(SKIN,63,37,5,5)
	b.r(FACE,64,37,4,3)
	if who == "scholar":
		b.p(0xad744a,[49,45,66,37,72,39,55,49])
		b.p(SNOW,[48,43,65,36,71,38,54,47])
		for i in range(3):
			b.l(HAIR,[59+2*i,41-i,61+2*i,42-i])
		b.r(RED,65,38,2,2)
	b.stamp(3)
	_arm(b,who,colors)
	b.stamp(4)
	_prop(b,"pole" if staff else who)
	if who in ["gu","monk","pole","scholar","cook","elder"]:
		b.stamp(5)
	return ImageTexture.create_from_image(b.sheet)


static func _body(b: Brush, who: String, dye: Array) -> void:
	var long_robe := who != "pole" and who != "courier"
	var hem := 60 if long_robe else 51
	if who == "monk":
		# 背负窄书箧，侧板打开，匣内不放经卷。
		b.p(0x57332c,[20,23,35,20,39,44,25,48])
		b.p(0x9a5930,[21,24,27,24,31,46,25,47])
		b.p(0x32252b,[23,24,34,22,37,41,29,44])
		b.p(0x171a25,[24,26,32,24,35,40,29,42])
		b.l(GOLD,[23,24,34,22,36,26])
		b.l(GOLD,[24,42,26,46,34,44])
		b.l(0xbe8740,[19,26,23,44],2)
		b.l(LIGHT,[19,26,20,31])
		b.r(0xe9ae49,23,33,3,3)
	elif who == "courier":
		_cage(b)
	elif who == "gu":
		# 鞘口横在背后，柄尾只留缚穗的空环。
		b.l(INK,[20,52,39,36],4)
		b.l(0x355461,[21,52,40,36],2)
		b.l(GOLD,[20,52,22,54],2)
		b.l(HAIR,[27,18,39,30],3)
		b.l(0x977550,[28,18,38,28])
		b.l(GOLD,[26,18,27,16,29,17,28,19,26,18])
		b.l(GOLD,[29,26,35,20],2)
	elif who == "pole":
		b.p(0x715039,[26,30,32,26,44,29,37,41,27,39])
		b.l(0xa98150,[27,31,28,37,35,38],2)
		b.l(0xe1b366,[29,31,36,33,35,36])
	b.p(dye[0],[40,23,50,23,55,28,56,34,53,41,56,49,60,hem,46,hem+1,43,hem-2,33,hem+1,26,hem-1,32,48,34,34])
	b.p(dye[1],[40,25,51,25,54,31,51,42,58,hem-1,48,hem,44,hem-6,38,hem,30,hem-2,36,46,37,32])
	b.p(dye[2],[49,26,53,31,50,41,55,hem-1,51,hem-1,45,46,41,hem-4,35,hem-2,40,40])
	b.l(dye[3],[48,44,51,hem-3])
	b.l(dye[0],[43,45,40,hem-2])
	b.l(dye[3],[36,47,31,hem-2])
	b.l(dye[3],[30,hem-1,37,hem,43,hem-2,48,hem,58,hem-1])
	b.l(dye[0],[39,24,49,35,53,27],3)
	b.l(dye[3],[41,24,49,33,52,27])
	b.l(0xe3dfc9,[51,26,44,36],2)
	b.r(INK,34,39,20,5)
	b.r(dye[4],35,40,18,3)
	b.r(GOLD,47,40,4,3)
	b.r(LIGHT,48,40,2,1)
	b.l(dye[4],[45,43,42,49,43,54],2)
	if who == "monk":
		b.l(0xae3923,[38,25,49,35,54,37],4)
		b.l(GOLD,[38,25,50,36,54,37])
		for i in range(5):
			b.r(0x512827,43+2*i,27+i,3,3)
			b.r(0xf6be68,44+2*i,27+i,1,1)
	elif who == "gu" or who == "gu_plain":
		b.l(0x394758,[32,56,36,55,37,57,40,56])
		b.l(0x425161,[49,52,50,54,52,54],2)
	elif who == "cook":
		b.p(0xaaa18a,[42,29,51,28,54,41,60,56,39,57,41,44])
		b.p(0xebe0bf,[46,30,51,30,52,40,57,54,44,56])
		b.l(0xb89669,[47,46,45,52,48,50])
		b.r(RED,38,40,17,2)
		b.l(0xaf502d,[35,41,30,44,27,42],2)
	elif who == "courier":
		b.l(0xe2b071,[40,27,52,37],2)
		b.l(RED,[36,42,30,47,23,46],2)


static func _cage(b: Brush) -> void:
	# 藤笼透空，白鸽朝来路探头，脚下有一节递信竹管。
	b.l(GOLD,[24,23,23,18,25,16,28,17,28,22])
	b.l(0x603a2e,[15,44,14,30,18,24,26,21,33,23,37,32,37,45,15,45],2)
	b.p(0xc7ccbc,[18,35,21,32,23,30,26,31,27,35,35,38,32,39,36,41,22,42,19,39])
	b.l(SNOW,[20,36,21,33,23,32,25,32,25,35,30,37],2)
	b.l(0x76918e,[24,38,26,36,29,37,32,39,26,39])
	b.r(INK,22,33,1,1)
	b.r(GOLD,18,34,3,1)
	b.r(RED,21,41,5,2)
	for x in range(15,37,5):
		b.l(0x945832,[x,44,x,30,x+2,26,25,22])
		b.r(0xe8ab5e,x,31,1,5)
	b.l(GOLD,[14,29,22,30,36,29],2)
	b.r(0x87402a,14,43,24,4)
	b.l(LIGHT,[15,43,23,44,35,43])
	b.l(GOLD,[15,29,19,24,26,22,33,24,36,29])
	b.r(RED,24,20,5,3)


static func _head(b: Brush, who: String) -> void:
	var monk := who == "monk" or who == "cook"
	var old := who == "gu" or who == "elder"
	var bright := 0x9ca4a6 if old else 0x525164
	if not monk:
		b.p(HAIR,[36,12,40,8,48,7,54,10,57,14,55,19,47,23,39,25,34,22])
		b.l(0x444051,[37,15,40,11,46,9,52,11])
		b.l(bright,[36,17,40,13,47,11,51,12])
		b.l(INK,[37,17,37,21,34,25,30,26])
		b.l(bright,[36,18,35,22,32,24])
	else:
		b.p(0x985435,[36,17,38,12,42,9,49,9,54,11,56,15,54,22,43,25,38,22])
		b.p(0xe3955c,[39,17,39,13,43,10,50,10,54,12,55,19,42,21])
		b.l(PALE,[41,12,45,10,49,10,52,11])
		for x in [43,46,49]:
			b.r(0xaa5c43,x,12,1,1)
			b.r(0xbd6a45,x-1,14,1,1)
	b.p(SKIN,[43,17,50,12,54,13,55,18,57,20,55,21,55,24,51,27,45,26,42,23,40,22,40,18])
	b.p(FACE,[45,17,50,13,54,14,54,19,56,20,54,21,54,24,51,25,47,24,45,21])
	b.l(PALE,[52,19,54,20,55,20])
	b.l(FACE,[41,19,42,19,42,21])
	b.l(0x954e3f,[51,23,54,23])
	b.l(INK,[49,18,52,18,52,19])
	b.r(SNOW,49,19,2,1)
	b.l(bright if old else HAIR,[48,16,51,16,53,17])
	if not monk:
		b.l(HAIR,[53,12,47,13,44,16,44,20,45,22],2)
		b.l(bright,[46,14,44,16,44,19])
	match who:
		"elder":
			b.p(0x514339,[32,16,34,11,39,7,46,7,52,10,56,14,49,12,43,13,37,17,29,19])
			b.l(0xb19663,[35,13,40,9,46,9,51,11])
			b.l(0x96754b,[32,16,46,11,55,13],2)
			b.l(0x403129,[35,16,31,21,26,23],3)
			b.l(INK,[29,21,26,22,25,24])
			b.l(0xffc783,[29,20,28,21])
			b.l(0xbab99e,[36,16,37,23,34,25],2)
			b.l(0xddceb2,[44,20,47,24,54,25],2)
			b.l(0xefdbba,[50,22,55,22,57,24])
			b.l(SNOW,[48,25,51,29,55,30,54,26],2)
		"cook":
			b.l(0x9e7851,[36,14,43,12,55,14],3)
			b.l(SNOW,[36,13,46,12,55,13],2)
			b.l(0xe3cfad,[36,13,31,12,28,15],2)
			b.l(SNOW,[36,13,33,20,30,23])
			b.l(0x7a3a30,[50,23,52,24,54,23])
		"gu":
			b.l(bright,[40,14,38,18,39,22,36,25])
			b.l(0xc0bcae,[45,20,46,23,50,25,55,25],2)
			b.l(0x858587,[48,24,50,28,53,30,54,27])
			b.l(0xe6e1c6,[48,24,50,26,54,26,54,28])
			b.l(0xc8c3b1,[51,22,54,22,56,24])
			b.p(HAIR,[39,9,37,6,39,3,45,3,48,6,45,10])
			b.l(0x858792,[39,6,40,4,44,4])
			b.l(0x627885,[38,8,46,8],2)
			b.l(GOLD,[35,9,49,7])
		"host":
			b.p(HAIR,[39,9,39,4,42,2,48,3,49,8,46,9])
			b.l(0x588c99,[40,6,42,3,45,3])
			b.l(LIGHT,[36,9,51,7])
			b.l(0x99cabc,[34,9,30,15,30,21,25,26],2)
			b.l(SNOW,[36,9,32,13,31,19])
			b.l(0x59424a,[50,25,52,27,54,25])
		"pole":
			b.p(0x5b3133,[32,16,37,9,42,7,50,8,55,11,55,14,44,12,33,18])
			b.l(0xb66342,[34,15,40,11,47,10,54,12],2)
			b.l(0xeea460,[40,11,46,10,52,11])
			b.l(0x8d3930,[35,16,31,16,27,21,23,21],2)
			b.l(HAIR,[47,22,49,25,53,26,55,24])
			b.l(INK,[48,15,52,17])
		"courier":
			b.p(0x484139,[33,17,34,11,40,7,48,7,55,11,56,15,44,12])
			b.l(0x9c8c58,[35,13,41,9,46,9,54,12])
			b.l(0x618267,[55,13,45,11,37,14,32,18],2)
			b.l(0x953528,[43,23,49,26,56,25],3)
			b.l(0xe7683d,[44,23,50,26,56,25])
		"scholar":
			b.p(0x2a283d,[35,13,34,6,37,4,52,5,55,7,53,12,44,10])
			b.l(0x695c6f,[35,7,39,5,51,6])
			b.l(0x8a7288,[34,13,44,10,54,11])
			b.l(0x3b334e,[37,12,33,25,27,29],2)
			b.r(GOLD,50,9,3,3)
			b.r(LIGHT,51,9,1,2)
			b.l(HAIR,[48,18,51,19,53,19])


static func _arm(b: Brush, who: String, dye: Array) -> void:
	var broad := who in ["gu","host","monk","scholar"]
	var low := 48 if broad else 43
	b.p(dye[0],[35,30,39,27,43,28,47,34,51,32,55,40,46,low,38,low-2,34,40])
	b.p(dye[1],[36,30,40,28,43,30,46,35,51,33,53,40,45,low-1,38,low-4,35,39])
	b.p(dye[2],[37,31,39,29,43,30,46,36,51,34,51,38,44,low-5,38,low-6,37,36])
	b.l(dye[3],[37,33,39,29,42,29,44,32])
	b.l(dye[1],[39,34,41,38,45,36])
	b.l(dye[3],[38,37,40,39,45,38])
	if who == "host":
		b.p(0xb3cad8,[34,39,45,36,50,32,55,41,44,50,35,47])
		b.p(SNOW,[35,39,42,38,49,33,53,41,42,47,36,46])
		b.l(0x7398ab,[35,42,40,44,45,42])
		b.l(GOLD,[49,33,53,41])
	elif who == "gu":
		# 六处不规则烫眼，灰边内留赭色焦核。
		for p: Vector2i in [Vector2i(37,34),Vector2i(41,32),Vector2i(44,35),Vector2i(39,38),Vector2i(43,41),Vector2i(47,39)]:
			b.r(0xc28a50,p.x,p.y,3,3)
			b.r(0x341f23,p.x,p.y,2,2)
		b.l(0xb9c9c8,[50,34,53,40,47,45])
	else:
		b.l(dye[0],[49,34,52,40],3)
		b.l(dye[3],[50,33,53,39])
	b.r(SKIN,52,35,6,5)
	b.r(FACE,52,35,5,4)
	b.r(PALE,53,35,4,2)
	b.r(0xa25a3a,55,38,3,1)


static func _prop(b: Brush, who: String) -> void:
	match who:
		"elder":
			b.p(0x839897,[54,31,71,31,68,37,65,39,60,39,57,37])
			b.p(0xe6e4d6,[54,31,70,31,67,36,59,36])
			b.r(0x314558,55,32,15,1)
			b.r(0x765030,55,30,15,2)
			b.r(0xd0bb76,57,30,11,1)
			b.r(0x5a7678,60,38,6,2)
		"cook":
			b.l(0x74391f,[52,39,68,24],2)
			b.l(GOLD,[53,38,68,23])
			b.l(0xa4acaa,[63,28,69,23],2)
			b.p(0x627578,[66,22,78,20,77,25,74,28,70,27])
			b.l(0xe6e6d7,[66,22,77,20])
			b.l(0xb4cdca,[69,24,71,26,74,26])
		"pole":
			b.r(0x573129,29,36,64,3)
			b.r(0xb8703c,29,36,64,2)
			b.r(0xf2b75f,30,36,62,1)
			for x in [29,35,66,85,90]:
				b.r(0x4c3032,x,36,3,3)
				b.r(0xe0ba79,x,36,1,2)
			b.l(RED,[84,38,83,42,78,46,74,45],2)
			b.l(0xe6653d,[84,38,83,42,78,46])
		"gu":
			b.l(0xba6941,[54,37,58,34,60,30,62,30])
			b.l(0xf1d098,[55,37,59,34,60,31])
			b.l(0xad4428,[55,38,58,44,58,47],2)
			b.l(LIGHT,[55,38,57,42,58,47])
			b.l(0xd78b44,[56,39,55,44,56,46])
			b.r(0x502c2b,61,29,2,2)
		"monk":
			b.p(0xb88753,[55,35,71,30,73,39,57,44])
			b.p(0xf5db99,[55,34,71,29,73,38,57,43])
			b.p(0xaa7049,[56,35,64,37,71,30,64,35])
			b.r(RED,63,35,3,3)
			b.r(LIGHT,64,36,1,1)
		"scholar":
			b.l(0xae6735,[51,26,56,40],2)
			b.l(LIGHT,[51,26,56,40])
			b.l(INK,[56,39,57,42])
			b.r(0xe9e2c5,55,39,2,2)


## 灯芯在底座上方 100 像素，静焰高约 26 像素。受风时焰根不移，烟、焰与穗尾同向。
static func lamp(c: CanvasItem, base: Vector2, t: float, blown: bool, dark: bool, scale_factor: float = 1.0) -> void:
	if not _lamp_texture:
		_make_lamp()
	var root := Transform2D(0,Vector2.ONE*scale_factor,0,base.round())
	c.draw_set_transform_matrix(root.scaled_local(Vector2(1,0.22)))
	c.draw_circle(Vector2.ZERO,32,Color("#140c187e"))
	c.draw_set_transform_matrix(root)
	var phase := t+base.x*0.021
	var flutter := sin(phase*9.7)+0.48*cos(phase*16.3)
	if not dark:
		var radius := 74.0+flutter*3.0
		var glow := Vector2(15 if blown else 0,-112)
		c.draw_texture_rect(_glow_texture,Rect2(glow-Vector2.ONE*radius,Vector2.ONE*2*radius),false,Color("#ff852ab0"))
	c.draw_texture_rect(_lamp_texture,Rect2(-96,-140,192,148),false,Color("#94a7c7") if dark else Color.WHITE)
	var wick := Vector2(0,-100)
	var end := Vector2(20,-74)+Vector2(16+3*flutter,5+flutter) if blown else Vector2(12+sin(phase*3)*2,-56)
	c.draw_line(Vector2(17,-84),Vector2(20,-74),Color("#56222a"),4)
	c.draw_line(Vector2(20,-74),end,Color("#9f3923"),5)
	c.draw_line(Vector2(19,-74),end,Color("#ea7242"),1.5)
	if blown or dark:
		for i in range(5):
			var age := fposmod(phase*0.9+0.2*i,1.0)
			var drift := 5*sin(phase*2+age*7)
			var p := Vector2(30+age*44+drift,-18-age*22) if blown else Vector2((drift-13)*age,-3-age*36)
			if dark and blown:
				p *= 0.58
			var smoke := Color("#deebf5",0.44*(1.0-age))
			c.draw_line(wick+p,wick+p+Vector2(8 if blown else drift,-5),smoke,2.4+age*2)
	if dark:
		c.draw_rect(Rect2(-2,-101,4,5),Color("#271f2d"))
		c.draw_set_transform(Vector2.ZERO)
		return
	# 用同一条剪切轴弯折三层焰心，火苗只从捻尖长出。
	var slant := 1.8+0.16*flutter if blown else -0.39+0.09*flutter
	var height := 0.75+0.04*flutter if blown else 1.0+0.08*flutter
	var shear := Transform2D(Vector2.RIGHT,Vector2(-slant*height,height),wick)
	c.draw_set_transform_matrix(root*shear)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-1,2),Vector2(-7,-2),Vector2(-8,-9),Vector2(-4,-15),Vector2(-1,-26),Vector2(3,-16),Vector2(8,-10),Vector2(7,-3),Vector2(3,1)]),Color("#ff7426"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-2,1),Vector2(-5,-4),Vector2(-4,-10),Vector2(1,-19),Vector2(2,-12),Vector2(6,-7),Vector2(4,-1)]),Color("#ffce50"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(-3,0),Vector2(-3,-5),Vector2(0,-11),Vector2(3,-4),Vector2(2,0)]),Color("#fffadd"))
	c.draw_set_transform(Vector2.ZERO)


static func _make_lamp() -> void:
	var b := Brush.new(1)
	b.p(0x443039,[34,69,36,66,42,64,44,59,45,36,42,32,42,29,54,29,54,32,51,36,52,59,55,64,60,66,62,69])
	b.p(0x997044,[37,68,44,64,46,59,46,34,50,34,50,60,53,65,59,68])
	b.r(0x49262b,44,37,8,20)
	b.r(0x95412a,45,37,5,20)
	b.r(0xd97535,45,37,2,20)
	b.r(0x491e24,49,37,1,20)
	for y in [34,39,54,59]:
		b.r(0x281f28,43,y,10,3)
		b.r(0x986835,43,y,10,2)
		b.r(LIGHT,44,y,4,1)
	b.l(GOLD,[37,67,43,65,53,65,59,67])
	b.r(LIGHT,36,68,8,1)
	b.p(0x452634,[34,23,62,23,59,27,53,30,51,33,45,33,43,30,37,27])
	b.p(0xb97432,[36,24,60,24,56,27,49,30,40,28])
	b.l(LIGHT,[36,24,44,25,54,25,60,24])
	for x in [40,46,52]:
		b.l(0x672c27,[x,26,x+2,28,x+4,26])
		b.r(0xffb749,x+2,27,1,1)
	b.r(0x482829,34,22,28,2)
	b.r(GOLD,35,22,26,1)
	b.r(0x36262c,47,20,2,4)
	b.r(LIGHT,42,31,11,1)
	b.stamp(0)
	_lamp_texture = ImageTexture.create_from_image(b.sheet)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0,0.26,0.64,1.0])
	gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.48),Color(1,1,1,0.1),Color(1,1,1,0)])
	var glow := GradientTexture2D.new()
	glow.width = 96
	glow.height = 96
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5,0.5)
	glow.fill_to = Vector2(1.0,0.5)
	_glow_texture = glow
