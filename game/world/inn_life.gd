extends RefCounted
## 与后排席客共用八帧时钟和绘图层。画面只读委托结果，读档或跳过对白均能还原。
const Street := preload("res://world/qixi_street.gd")
const CAST := preload("res://world/travellers.png")
const INK := Color("#2c1e20")
const WOOD := Color("#73402c")
const GOLD := Color("#e2ae61")
const PAPER := Color("#f0d9a7")
const SEAL := Color("#af3821")
static var _birds: Dictionary = {}


static func draw(layer: Node2D, page: String, clock: float, elapsed: float,
		feet: Vector2, chapter: Dictionary) -> void:
	# 认鸟与签簿时让出桌面，避开主线证物。支线做完后，回信和结案仍保留街景。
	if page not in ["hall","sides","s01","compare","token","end","ready"]:
		return
	var meal: String = chapter.get("s01","")
	var play: String = chapter.get("s02","")
	var ride: String = chapter.get("s03","")
	if not ride.is_empty():
		_coach(layer,clock,ride == "pass")
	if not play.is_empty():
		_theatre(layer,clock,play == "swallow")
	if not meal.is_empty():
		_supper(layer,clock,meal == "recipe")
	if page in ["s01","compare"]:
		_snatch(layer,page,clock,elapsed)
	elif page != "hall" or not meal.is_empty():
		_waddle(layer,clock,feet,meal)


# 翅膀、尾羽与脚蹼按像素落笔。只缓存实际用到的姿势，白鹅抬头、伸颈、啄食各有两步。
static func _oval(img: Image, x: int, y: int, rx: int, ry: int, color: Color) -> void:
	for j: int in range(-ry,ry+1):
		var w := roundi(rx*sqrt(1.0-float(j*j)/(ry*ry)))
		img.fill_rect(Rect2i(x-w,y+j,w*2+1,1),color)


static func _bird(pose: int, step: int) -> Texture2D:
	var key := pose*2+step
	if _birds.has(key):
		return _birds[key]
	var img := Image.create(48,36,false,Image.FORMAT_RGBA8)
	var lit := Color("#fff5d6")
	var mid := Color("#d8c9b4")
	var cool := Color("#918c8b")
	for i: int in 2:
		var x := 13+i*8
		var stir := (step+i)%2
		var y := 33-stir*2
		var off := (1-i*2)*(1-step*2)*2
		img.fill_rect(Rect2i(x,24,3,y-23),INK)
		img.fill_rect(Rect2i(x+1,25,1,y-25),Color("#ed923d"))
		img.fill_rect(Rect2i(x+off-1,y-1,8,3),INK)
		img.fill_rect(Rect2i(x+off,y,6,1),Color("#e88632"))
	# 颈根埋在翅下。弯颈啄食时喙尖够到地面。
	var head: Vector2i = [Vector2i(32,6),Vector2i(36,16),Vector2i(36,29)][pose]
	var root := Vector2(25,19)
	for edge: int in 2:
		for j: int in 15:
			var t := j/14.0
			var pos := root.lerp(Vector2(head),t)
			pos.y -= sin(t*PI)*(6.0 if pose == 2 else 3.0)
			_oval(img,roundi(pos.x),roundi(pos.y),4-edge,4-edge,INK if edge == 0 else lit)
	_oval(img,18,20,14,9,INK)
	_oval(img,18,20,13,8,cool)
	_oval(img,19,19,12,7,lit)
	for j: int in 6:
		img.fill_rect(Rect2i(1+j,12+j,10,3),INK)
		img.fill_rect(Rect2i(3+j,13+j,11,2),mid)
	_oval(img,15,19-step,11,6,INK)
	_oval(img,15,19-step,10,5,mid)
	_oval(img,16,17-step,8,3,lit)
	for i: int in 3:
		img.fill_rect(Rect2i(7+i*3,21-step,4,1),cool)
		img.fill_rect(Rect2i(10+i*3,20-step,2,1),cool)
	_oval(img,head.x,head.y,6,5,INK)
	_oval(img,head.x,head.y,5,4,lit)
	img.fill_rect(Rect2i(head.x,head.y-1,2,2),INK)
	img.fill_rect(Rect2i(head.x+4,head.y-1,7,4),INK)
	img.fill_rect(Rect2i(head.x+4,head.y-2,3,4),Color("#d95c21"))
	img.fill_rect(Rect2i(head.x+5,head.y,5,2),Color("#ffa838"))
	_birds[key] = ImageTexture.create_from_image(img)
	return _birds[key]


static func _goose(layer: Node2D, foot: Vector2, direction: float, pose: int,
		step: int, tied: bool, scrap: bool, clip_x := INF) -> void:
	# 钻进桌底时只保留桌沿左侧的部分，寄单也随脚一起被挡住。
	var width := clampf((clip_x-foot.x)/2.5+18,0,48)
	if width < 8:
		return
	layer.draw_set_transform(foot.round(),0,Vector2(2.5*direction,2.5))
	layer.draw_rect(Rect2(-14,-2,minf(29,width-4),3),Color("#16171c85"))
	layer.draw_texture_rect_region(_bird(pose,step),Rect2(-18,-35-step,width,36),Rect2(0,0,width,36))
	if tied and width > 16:
		layer.draw_rect(Rect2(-6,-7,5,2),SEAL)
		layer.draw_line(Vector2(-4,-6),Vector2(-11,-3),SEAL,1)
		layer.draw_rect(Rect2(-15,-4,7,5),INK)
		layer.draw_rect(Rect2(-14,-4,6,4),PAPER)
		layer.draw_rect(Rect2(-13,-3,2,2),SEAL)
	if scrap and width >= 47:
		var tip := Vector2(22,-28-step) if pose == 0 else Vector2(26,-18-step)
		layer.draw_rect(Rect2(tip,Vector2(7,9)),INK)
		layer.draw_rect(Rect2(tip+Vector2(1,0),Vector2(5,8)),PAPER)
		layer.draw_rect(Rect2(tip+Vector2(2,2),Vector2(3,1)),WOOD)
		layer.draw_rect(Rect2(tip+Vector2(3,5),Vector2(2,2)),SEAL)
	layer.draw_set_transform(Vector2.ZERO)


static func _snatch(layer: Node2D, page: String, clock: float, elapsed: float) -> void:
	var flee := page == "compare"
	var tug := 1.0 if flee else smoothstep(0.16,0.66,elapsed)
	var dash := smoothstep(0.24,0.72,elapsed) if flee else 0.0
	var x := 961-45*tug+354*dash
	var y := 670+14*sin(PI*dash)+17*dash
	var gait := int(clock*6)%2 if dash > 0 or tug < 1 else 0
	_book(layer,Vector2(1048,634),false)
	_goose(layer,Vector2(x,y),1.0,1 if tug < 0.53 or dash > 0.65 else 0,gait,true,
			tug > 0.31,1236 if flee else INF)


## 追到后厨。鹅先松嘴，厨娘再抽开活结；寄单留在手里，撕下的簿角落在地上。
static func kitchen(layer: Node2D, page: String, t: float, cook: Vector2) -> void:
	var u := t if page == "chase" else 1.0
	var dash := smoothstep(0.0, 0.39, u)
	var pull := smoothstep(0.39, 0.64, u)
	var slip := smoothstep(0.61, 0.82, u)
	var free := smoothstep(0.78, 1.0, u)
	var foot := cook + Vector2(286 - 381*dash - 18*free, 30 + 12*dash + 14*sin(PI*dash))
	var step := int(foot.x / 13) % 2 if dash < 1 or (free > 0 and free < 1) else 0
	var pose := 1 if dash < 1 else (2 if free > 0.74 else 0)
	_goose(layer, foot, -1.0, pose, step, u < 0.39, u < 0.28)
	if u < 0.28:
		return
	var drop := smoothstep(0.28, 0.46, u)
	var paper := (foot + Vector2(-69,-42)).lerp(cook + Vector2(-192,55), drop)
	paper.y -= 23 * sin(PI * drop)
	layer.draw_set_transform(paper, -0.09 + PI*drop)
	layer.draw_rect(Rect2(-9,-11,18,22), INK)
	layer.draw_rect(Rect2(-7,-9,14,18), PAPER)
	layer.draw_rect(Rect2(-5,-7,8,3), WOOD)
	layer.draw_set_transform(Vector2.ZERO)
	if u < 0.39:
		return
	var ankle := foot + Vector2(10,-15)
	var hand := cook + Vector2(-36,-68)
	var tag := (ankle + Vector2(18,11)).lerp(hand + Vector2(-8,21), pull)
	tag.x += 13*sin(PI*pull)
	var tip := ankle.lerp(hand + Vector2(13,26), slip)
	var bend := tip.lerp(tag, 0.54) + Vector2(12*pull, 8 + 17*slip)
	var thread := PackedVector2Array([tip,bend,tag])
	layer.draw_polyline(thread, INK, 5)
	layer.draw_polyline(thread, Color("#e03920"), 3)
	if slip == 0:
		layer.draw_rect(Rect2(ankle - Vector2(5,3),Vector2(12,6)), SEAL)
		layer.draw_arc(ankle, 8 - 5*pull, 0, TAU, 9, Color("#f06634"), 2)
	layer.draw_set_transform(tag, 0.16-0.4*sin(PI*pull))
	layer.draw_rect(Rect2(-10,-8,20,23), INK)
	layer.draw_rect(Rect2(-8,-6,16,19), PAPER)
	layer.draw_rect(Rect2(-5,-3,9,3), WOOD)
	layer.draw_rect(Rect2(-4,4,7,7), SEAL)
	layer.draw_set_transform(Vector2.ZERO)


static func _waddle(layer: Node2D, clock: float, feet: Vector2, meal: String) -> void:
	var chase := meal == "recipe"
	var x := 953+145*sin(clock*0.81)
	var y := 713+13*sin(clock*1.62)
	var run := absf(cos(clock*0.81)) > 0.34
	var direction := 1.0 if cos(clock*0.81) > 0 else -1.0
	if chase:
		# 得到食谱后，鹅沿席前的空地追着客人的脚步跑。停下来才低头啄米。
		var prev: Vector2 = layer.get_meta("goose_at",Vector2(982,756))
		var dt := clampf(clock-float(layer.get_meta("goose_time",clock)),0.0,0.18)
		var goal := Vector2(clampf(feet.x,275,1686),clampf(feet.y+107,754,849))
		var dist := prev.distance_to(goal)
		var to := prev.move_toward(goal,minf(maxf(0,dist-82),dt*245))
		layer.set_meta("goose_time",clock)
		layer.set_meta("goose_at",to)
		direction = 1.0 if to.x < feet.x else -1.0
		run = dist > 88
		x = to.x
		y = to.y
	# 人与鹅交错时，鹅向席前绕半步，让出玩家鞋尖。
	var near := (1.0-smoothstep(54,136,absf(x-feet.x)))*(1.0-smoothstep(0,92,feet.y-y))
	y += clampf(feet.y+102-y,0,58)*near
	var pose := 1 if run and chase else 0
	if not run and sin(clock*8)>-0.4:
		pose = 2
	_goose(layer,Vector2(x,y),direction,pose,int(clock*6)%2 if run else 0,meal.is_empty(),false)


static func _book(layer: Node2D, p: Vector2, copper: bool) -> void:
	layer.draw_set_transform(p,-0.07,Vector2(1,0.86))
	layer.draw_rect(Rect2(-40,-15,83,43),Color("#130f149b"))
	layer.draw_rect(Rect2(-39,-19,78,42),INK)
	layer.draw_rect(Rect2(-37,-18,74,38),Color("#794d30"))
	for x: int in [-34,1]:
		layer.draw_rect(Rect2(x,-17,33,34),PAPER)
		layer.draw_rect(Rect2(x,-17,33,3),GOLD)
		for j: int in 3:
			layer.draw_rect(Rect2(x+6+j*9,-10,2,15+j%2*6),WOOD)
	if copper:
		for x: int in [15,30]:
			var p_coin := Vector2(x,10+x%9)
			layer.draw_circle(p_coin,11,INK)
			layer.draw_circle(p_coin,9,GOLD)
			layer.draw_arc(p_coin,7,PI,TAU,8,PAPER,2)
			layer.draw_rect(Rect2(p_coin-Vector2(3,3),Vector2(6,6)),WOOD)
	else:
		layer.draw_rect(Rect2(21,6,9,9),SEAL)
	layer.draw_set_transform(Vector2.ZERO)


static func _supper(layer: Node2D, clock: float, shared_meal: bool) -> void:
	if not shared_meal:
		_book(layer,Vector2(1325,594),true)
		return
	for i: int in 3:
		var p := Vector2(1296+i*30,589+i%2*11)
		layer.draw_set_transform(p,0,Vector2(1,0.6))
		layer.draw_circle(Vector2.ZERO,20,INK)
		layer.draw_circle(Vector2(0,-3),18,Color("#91aab2"))
		layer.draw_circle(Vector2(0,-10),18,Color("#344e5c"))
		layer.draw_circle(Vector2(0,-12),15,Color("#ffefd5"))
		for j: int in 3:
			layer.draw_rect(Rect2(-8+6*j,-13+4*(j%2),4,4),Color("#778040"))
		var age := fmod(clock*0.64+i*0.36,1.0)
		layer.draw_circle(Vector2(roundf(sin(age*TAU)*6),-37-56*age),5+6*age,Color(1,0.95,0.83,0.48*sin(age*PI)))
	layer.draw_set_transform(Vector2.ZERO)


# 巷口小戏台。上方只有帷幔和牵线，下方留出原本的后排客席。
static func _theatre(layer: Node2D, clock: float, strings: bool) -> void:
	var beat := fmod(clock,3.75)
	var knock := smoothstep(1.24,1.38,beat)-smoothstep(1.78,2.16,beat)
	layer.draw_set_transform(Vector2(1796,461),0,Vector2(1,0.14))
	layer.draw_circle(Vector2.ZERO,84,Color("#13152091"))
	layer.draw_set_transform(Vector2(1791,457))
	layer.draw_rect(Rect2(-79,-134,158,140),INK)
	layer.draw_rect(Rect2(-74,-131,148,125),WOOD)
	layer.draw_rect(Rect2(-64,-120,128,97),Color("#efc486") if not strings else Color("#57312a"))
	layer.draw_rect(Rect2(-81,-26,162,6),GOLD)
	layer.draw_rect(Rect2(-71,-15,142,10),Color("#43251e"))
	layer.draw_rect(Rect2(-71,-11,142,2),WOOD)
	for x: int in [-64,62]:
		layer.draw_rect(Rect2(x-8,-118,15,92),Color("#9d3023"))
		layer.draw_rect(Rect2(x-6,-109,4,73),Color("#ce5734"))
		layer.draw_rect(Rect2(x+4,-109,3,80),Color("#622323"))
		layer.draw_rect(Rect2(x-9,-81,19,6),GOLD)
		layer.draw_rect(Rect2(x-3,-21,6,7),GOLD)
		layer.draw_rect(Rect2(x-7,2,14,8),INK)
		layer.draw_rect(Rect2(x-4,3,7,5),WOOD)
	layer.draw_texture_rect_region(Street.GARDEN,Rect2(-95,-173,190,77),Rect2(836,439,418,166),Color("#dcbfa8"))
	# 红袍判官，双翅帽和墨须。落槌时脑袋跟着点一下。
	var bow := roundf(6*knock+2*sin(clock*3))
	layer.draw_rect(Rect2(-31,-58,53,31),SEAL)
	layer.draw_rect(Rect2(-29,-54,4,28),Color("#712820"))
	layer.draw_rect(Rect2(11,-46,3,20),Color("#70211c"))
	layer.draw_rect(Rect2(-34,-41,57,4),GOLD)
	layer.draw_rect(Rect2(-22,-85+bow,33,31),INK)
	layer.draw_rect(Rect2(-18,-83+bow,26,23),PAPER)
	layer.draw_rect(Rect2(-38,-88+bow,66,7),INK)
	layer.draw_rect(Rect2(-20,-100+bow,29,14),INK)
	layer.draw_rect(Rect2(-8,-97+bow,6,6),GOLD)
	layer.draw_line(Vector2(-28,-54),Vector2(-9,-42),GOLD,3)
	layer.draw_line(Vector2(15,-54),Vector2(-8,-39),GOLD,3)
	for x: int in [-13,0]:
		layer.draw_rect(Rect2(x,-76+bow,6,4),INK)
	layer.draw_rect(Rect2(-11,-64+bow,12,16),INK)
	layer.draw_rect(Rect2(-7,-50+bow,5,6),INK)
	var palm := Vector2(34,-60+roundf(26*knock))
	layer.draw_line(Vector2(16,-52),palm,SEAL,14)
	layer.draw_line(Vector2(36,-107),palm,Color("#f8de9cb9"),2)
	layer.draw_rect(Rect2(palm-Vector2(11,0),Vector2(23,8)),INK)
	layer.draw_rect(Rect2(palm-Vector2(10,0),Vector2(21,5)),GOLD)
	if strings:
		# 惊堂木一响，牵线先紧再松，檐边纸燕扑一下翅。
		var bird := Vector2(-85,-75+roundf(knock*12+3*sin(clock*2)))
		var fold := roundf(6*sin(beat*11)*knock)
		layer.draw_line(Vector2(-83,-126),bird,PAPER,1)
		layer.draw_colored_polygon(PackedVector2Array([bird+Vector2(-19,-12+fold),
				bird+Vector2(5,-2),bird+Vector2(15,-6),bird+Vector2(2,5)]),PAPER)
		layer.draw_colored_polygon(PackedVector2Array([bird+Vector2(-9,10-fold),
				bird+Vector2(6,-2),bird+Vector2(2,5)]),GOLD)
	else:
		layer.draw_rect(Rect2(-49,-63,16,32),PAPER)
		layer.draw_rect(Rect2(-44,-57,3,15),WOOD)
		layer.draw_rect(Rect2(-42,-40,6,6),SEAL)
	layer.draw_set_transform(Vector2.ZERO)


static func _coach(layer: Node2D, clock: float, ticket: bool) -> void:
	layer.draw_set_transform(Vector2(98,434),0,Vector2(1,0.16))
	layer.draw_circle(Vector2.ZERO,89,Color("#12181d83"))
	layer.draw_set_transform(Vector2(108,435))
	# 沿用花园图集车轮与车辕，把货筐上半换成驿车篷。老镖师的下身藏在车栏后。
	layer.draw_rect(Rect2(-80,-154,128,88),INK)
	layer.draw_rect(Rect2(-73,-148,113,78),Color("#422824"))
	layer.draw_texture_rect_region(CAST,Rect2(-86,-144,168,74),Rect2(512,400,128,56),Color("#d2baab"))
	layer.draw_texture_rect_region(Street.GARDEN,Rect2(-86,-77,198,80),Rect2(0,1026,412,166),Color("#d6bca3"))
	var lift := roundf(7*sin(clock*1.8))
	layer.draw_rect(Rect2(-83,-153,138,10),INK)
	layer.draw_rect(Rect2(-81,-150,134,3),GOLD)
	layer.draw_rect(Rect2(-72,-144,40,70),Color("#324d50"))
	layer.draw_rect(Rect2(-68,-144,6,68),Color("#57807a"))
	layer.draw_rect(Rect2(-58,-144,10,68),Color("#253738"))
	layer.draw_rect(Rect2(-74,-98,43,6),GOLD)
	layer.draw_rect(Rect2(-82,-144,133,10),Color("#63867a"))
	# 篷面沿用旧铺油布，留出掀帘时老镖师的眉眼。
	layer.draw_texture_rect_region(Street.GARDEN,Rect2(-99,-181,167,43),Rect2(836,447,418,128),Color("#c8ab8b"))
	layer.draw_line(Vector2(41,-144),Vector2(46+lift,-79),Color("#344848"),14)
	layer.draw_line(Vector2(41,-118),Vector2(46+lift,-79),Color("#789385"),4)
	layer.draw_rect(Rect2(31+lift,-95,26,5),GOLD)
	var hand := Vector2(35+lift,-101)
	layer.draw_line(Vector2(8,-87),hand,INK,14)
	layer.draw_line(Vector2(9,-89),hand,Color("#967751"),9)
	layer.draw_rect(Rect2(hand-Vector2(5,5),Vector2(10,11)),INK)
	layer.draw_rect(Rect2(hand-Vector2(4,4),Vector2(7,7)),Color("#e4af75"))
	if ticket:
		layer.draw_rect(Rect2(35+lift,-86,13,25),PAPER)
		layer.draw_rect(Rect2(38+lift,-71,7,7),SEAL)
	layer.draw_set_transform(Vector2.ZERO)
