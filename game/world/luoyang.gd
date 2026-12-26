extends Control
## 第三章《死人领钱》。只在完整一段落幕后推进存档。叫号、按模和交账由玩家决定。
const Fire := preload("res://world/luoyang_fire.gd")
const Paint := Fire.Paint
const Ink := Fire.Ink
const BANK := preload("res://world/luoyang_bank.png")
const STAMP := preload("res://audio/luoyang/stamp.wav")
const EMBER := preload("res://audio/luoyang/ember.wav")
const DESIGN := Vector2(1920,1080)
const FLOOR := Rect2(100,579,1720,287)
const GATE_LINES := ["after","teacher","letter","admit","where","hand","which","right","close"]
const SITES := {"queue":Vector2(954,605),"print":Vector2(750,546),"alarm":Vector2(1710,585),
	"won":Vector2(854,651),"testimony":Vector2(1544,620),"end":Vector2(923,551)}
const TITLES := {"queue":"替婆婆念号","print":"叠起领条","alarm":"进后库","won":"阮小秤 · 总账",
	"testimony":"墨渊 · 外闸","end":"阮小秤 · 回访"}
const PAPER := Color("#ecd5a5")
const RED := Color("#a43224")
const WOOD := Color("#663922")
const CHAR := Color("#221b21")
const HIT := 0.38
var fire: Fire
var line := ""
var decision := false
var choice := -1
var pending := false
var locked := false
var hero := Vector2(1140,698)
var target := hero
var walking := false
var left := true
var elapsed := 0.0
var age := 0.0
var lines: Array = []
var _after := ""
var _read := 0.0
var _scene := Control.new()
var _ember := AudioStreamPlayer.new()
var _voice := -1
var _calm := 0.0
var _prepare := 0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_scene.mouse_filter = MOUSE_FILTER_IGNORE
	_scene.size = DESIGN
	_scene.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_scene)
	_scene.draw.connect(_paint)
	_ember.stream = EMBER
	_ember.volume_db = -17.5
	add_child(_ember)
	resized.connect(_fit)
	_fit()
	match _stage():
		"queue": _talk([GameState.ferry_choice,"ask"])
		"alarm":
			hero = Vector2(1271,718)
			_burning(true)
		"won": hero = Vector2(1062,733)
		"testimony": hero = Vector2(1132,680)
	target = hero


func _stage() -> String:
	return GameState.luoyang.stage


func _site() -> Vector2:
	if _stage()=="end" and GameState.luoyang.ledger=="keep":
		return Vector2(477,657)
	return SITES[_stage()]


func _fit() -> void:
	_scene.scale = Vector2.ONE*minf(size.x/DESIGN.x,size.y/DESIGN.y)
	_scene.position = (size-DESIGN*_scene.scale)*0.5


func speaking() -> bool:
	return line!="" or decision or fire!=null


func _halt() -> void:
	pending = false
	walking = false
	target = hero


func set_input_locked(value: bool) -> void:
	locked = value
	_ember.stream_paused = value
	if value:
		_halt()


func _burning(on: bool) -> void:
	if not on:
		_ember.stop()
	elif not _ember.playing and DisplayServer.get_name()!="headless":
		_ember.play()


func _exit_tree() -> void:
	_burning(false)
	if fire:
		fire.stop()
	BattleAudio.stop_cue(_voice)
	BattleAudio.reading(false)


func _talk(ids: Array, effect := "") -> void:
	_halt()
	_after = effect
	lines = ids.duplicate()
	BattleAudio.reading(true)
	_next()
	EventBus.state_changed.emit()


func _next() -> void:
	age = 0
	if not lines.is_empty():
		line = lines.pop_front()
		_read = 1.4+str(DataLoader.luoyang[line][1]).length()*0.096
		if line=="fire":
			_burning(true)
		_scene.queue_redraw()
		return
	line = ""
	var effect := _after
	_after = ""
	match effect:
		"decision":
			decision = true
			choice = -1
		"rescue":
			fire = Fire.new()
		"print","alarm","end":
			GameState.luoyang_step(effect)
	BattleAudio.reading(speaking())
	EventBus.state_changed.emit()
	_scene.queue_redraw()


func _visit() -> void:
	_halt()
	left = hero.x > _site().x
	match _stage():
		"queue": _talk(["board","hesitate","name","answer","who","father","open"],"print")
		"print": _talk(["print","wood","doubt","stranger","rip","fire"],"alarm")
		"alarm": _talk(["shoulder","help"],"rescue")
		"won": _talk(["choose"],"decision")
		"testimony": _talk(GATE_LINES,"end")
		"end": _talk([GameState.luoyang.ledger])


func _approach() -> void:
	if hero.distance_to(_site()) < 188:
		_visit()
		return
	pending = true
	target = _site()+Vector2(-129 if hero.x<_site().x else 129,64)


func _process(delta: float) -> void:
	if locked or not visible:
		return
	if _prepare < 3:
		if _prepare==0:
			Paint.Cast.prepare("pole")
		else:
			Hd2dActor._gait(44 if _prepare==1 else 19)
		_prepare += 1
	elapsed += delta
	if line=="wood" and age < HIT and age+delta >= HIT:
		_voice = BattleAudio.cue(STAMP,1.0,-7.5)
	age += delta
	_calm += delta
	if speaking() or walking or target!=hero or _calm>=1.0/30.0:
		_calm = 0
		_scene.queue_redraw()
	if fire:
		if fire.advance(delta):
			fire.stop()
			fire = null
			_burning(false)
			BattleAudio.reading(false)
			hero = Vector2(1062,733)
			_halt()
			GameState.luoyang_step("won")
		return
	if speaking():
		if line!="" and line not in ["hesitate","print","shoulder"] and GameState.auto_read:
			if get_window().has_focus() or DisplayServer.get_name()=="headless":
				_read -= delta
				if _read <= 0:
					_next()
		return
	var axis := Input.get_vector("move_left","move_right","move_up","move_down")
	if axis != Vector2.ZERO:
		pending = false
		target = (hero+axis*520*delta).clamp(FLOOR.position,FLOOR.end)
	var before := hero
	hero = hero.move_toward(target,520*delta)
	walking = before!=hero
	if hero.x!=before.x:
		left = hero.x < before.x
	if pending and hero.is_equal_approx(target):
		_visit()


func _option(i: int) -> Rect2:
	return Rect2(323+660*i,851,615,102)


func _choose(index: int) -> void:
	if age<0.25:
		return
	var ledger := "keep" if index==0 else "release"
	if GameState.luoyang_step("testimony",ledger):
		decision = false
		_talk([ledger])


func _unhandled_input(event: InputEvent) -> void:
	if locked or not visible or not event.is_pressed() or event.is_echo():
		return
	var click: bool = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT
	if not click and not event is InputEventKey:
		return
	var code: int = 0 if click else (event.keycode if event.keycode else event.physical_keycode)
	if code in [KEY_F11,KEY_M]:
		return
	var pos: Vector2 = _scene.get_global_transform_with_canvas().affine_inverse()*event.position if click else Vector2.ZERO
	var enter := code in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
	if fire:
		fire.handle(code,click,pos)
	elif decision:
		if click:
			for i: int in 2:
				if _option(i).has_point(pos):
					_choose(i)
					break
		elif code in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
			choice = 0 if code in [KEY_LEFT,KEY_A] else 1
		elif code in [KEY_1,KEY_2]:
			_choose(code-KEY_1)
		elif enter and choice>=0:
			_choose(choice)
	elif line!="":
		if code==KEY_C:
			GameState.auto_read = not GameState.auto_read
		elif click or enter or (code==KEY_F and line not in ["hesitate","print","shoulder"]):
			if line!="wood" or age>=0.60:
				_next()
	elif enter:
		_approach()
	elif click:
		if Rect2(_site()-Vector2(154,382),Vector2(308,437)).has_point(pos) or _hint_box().has_point(pos):
			_approach()
		else:
			pending = false
			target = pos.clamp(FLOOR.position,FLOOR.end)
	else:
		return
	get_viewport().set_input_as_handled()


func _paint() -> void:
	if fire:
		fire.draw(_scene,elapsed)
		return
	if line in GATE_LINES:
		_gate()
	else:
		_bank()
	if line in ["print","wood","doubt"]:
		_receipts()
	if line!="":
		_dialogue()
	elif decision:
		Ink.wash(_scene,Rect2(241,713,1440,315),Paint.DARK)
		Ink.write(_scene,Vector2(260,806),"总账归谁？",43,Ink.SILK,1400)
		Paint.action(_scene,_option(0),"1　带走总账　·　凭账对质，票号停兑",choice==0,30)
		Paint.action(_scene,_option(1),"2　留下总账　·　凭人作证，粮道照走",choice==1,30)
		Ink.write(_scene,Vector2(250,992),"点选去向，或用左右键选择后按 E",24,Ink.GOLD,1420,true)
	else:
		_mark()


func _hint_box() -> Rect2:
	return Rect2(728,952,464,78)


func _mark() -> void:
	var at := _site()
	var label: String = TITLES[_stage()]
	var near := hero.distance_to(at) < 188
	if _stage()=="end" and GameState.luoyang.ledger=="release":
		at.y -= 120
	if _stage()=="print":
		at.y -= 48
	Ink.diamond(_scene,at-Vector2(0,199+3*sin(3*elapsed)),11,Ink.CINNABAR,Ink.GOLD,2.5)
	if pending:
		Ink.diamond(_scene,target,9,Ink.CINNABAR,Ink.GOLD)
	var box := _hint_box()
	Ink.wash(_scene,box,Paint.DARK)
	Ink.write(_scene,box.position+Vector2(0,49),"E　"+("" if near else "走近 · ")+label,28,Ink.SILK,box.size.x,true)


func _dialogue() -> void:
	var words: Array = DataLoader.luoyang[line]
	var y := 815+12*(1-smoothstep(0,0.19,age))
	var p := Vector2(238,y)
	Ink.wash(_scene,Rect2(108,y-11,1704,249),Paint.DARK)
	Ink.rule(_scene,p+Vector2(-29,3),1473,Ink.GOLD)
	Ink.diamond(_scene,p+Vector2(-28,50),10,Ink.CINNABAR,Ink.GOLD)
	Ink.write(_scene,p+Vector2(0,61),words[0],36,Ink.GOLD)
	Ink.write(_scene,p+Vector2(0,126),words[1],34,Ink.SILK,-1,true)
	var command := "C  停止连读" if GameState.auto_read else "C  连读"
	match line:
		"hesitate": command = "E  念出名字"
		"print": command = "E  按下木模"
		"shoulder": command = "E  搭把手"
		_: command += "　　 E  继续"
	Ink.write(_scene,p+Vector2(851,193),command+"     ◆",26,Ink.GOLD,622,true)


func _bank() -> void:
	var stage := _stage()
	var pop := smoothstep(0,0.88,age)
	_scene.draw_texture_rect(BANK,Rect2(Vector2.ZERO,DESIGN),false)
	var paid := stage=="testimony" and line in ["keep","release"]
	var clerk: bool = stage in ["queue","print"] or (stage=="end" and GameState.luoyang.ledger=="release")
	if clerk:
		Fire.person(_scene,4,Vector2(959,436),elapsed,false)
		# 裁回同一块柜面，人物的腿在矮窗后，账本、钱串仍在窗前。
		var slab := Rect2(780,357,370,168)
		var uv := BANK.get_size()/DESIGN
		_scene.draw_texture_rect_region(BANK,slab,Rect2(slab.position*uv,slab.size*uv))
		_abacus(Vector2(969,359),0.74)
	var p := hero
	var pose := "walk" if walking else "idle"
	var face := left
	if stage=="queue":
		_queue()
		if line=="rescue" or line=="ledger":
			var start := Vector2(1380,780) if line=="rescue" else Vector2(1775,586)
			p = start.lerp(hero,pop)
			if line=="ledger":
				# 绕过掌柜与水盆，走近镜头后再转回矮窗。
				p.y += 153*sin(PI*sqrt(pop))
			pose = "walk" if pop<1 else "idle"
		if line in ["board","hesitate","name","answer","who","father","open"]:
			p = Vector2(1135,665)
			face = true
			pose = "idle"
	elif stage=="print":
		if line in ["stranger","rip","fire"]:
			_stranger()
			p = Vector2(839,690)
			face = false
		else:
			_slip(Vector2(744,362),-0.11)
			_slip(Vector2(805,365),0.12)
	elif stage=="alarm":
		_beam()
		if line in ["shoulder","help"]:
			p = hero.lerp(Vector2(1237,665),pop if line=="shoulder" else 1.0)
			face = false
			pose = "walk" if line=="shoulder" and pop<1 else "idle"
	elif stage=="won" or paid:
		_settle()
		if paid or line=="choose":
			p = Vector2(1062,687)
			face = true
			pose = "idle"
	elif stage=="testimony":
		Paint.actor(_scene,"pole",_site(),elapsed,true,"disarmed",2.72)
	elif stage=="end":
		if not clerk:
			_stall()
		else:
			Fire.book(_scene,Vector2(1102,352),0.72)
			Fire.person(_scene,5,Vector2(699,628),elapsed)
	Paint.actor(_scene,"hero",p,elapsed,face,pose,2.60)
	if line=="help":
		# 抬的是梁，人物的双脚始终在地上。掌根扣在绳结旁的梁底。
		var palm := _beam_tip()+Vector2(9,29)
		var grip := p+Vector2(14,-103)
		_support(grip,grip.lerp(palm,smoothstep(0,0.19,age)),true,0.72)
	if line in ["board","hesitate","name","answer","who","father"]:
		var toss := smoothstep(0,0.49,age) if line=="board" else 1.0
		var board := Vector2(984,333).lerp(p-Vector2(68,69),toss)-Vector2(0,133*sin(PI*toss))
		_scene.draw_set_transform(board,-0.29+0.28*sin(PI*toss))
		_scene.draw_rect(Rect2(-29,-48,58,97),CHAR)
		_scene.draw_rect(Rect2(-25,-45,50,90),Color("#b87839"))
		_scene.draw_rect(Rect2(-17,-40,34,78),PAPER)
		Ink.write(_scene,Vector2(-17,-7),"初",26,CHAR,34)
		Ink.write(_scene,Vector2(-17,24),"七",26,CHAR,34)
		_scene.draw_set_transform(Vector2.ZERO)
	if line in ["rescue","ask","ledger"]:
		_slip(p+Vector2(-39,-78),-0.25)
	if paid and line=="keep":
		Fire.book(_scene,p-Vector2(59,68),0.78)
	if line=="fire" or stage=="alarm":
		_scene.draw_rect(Rect2(0,0,1920,1080),Color(1,0.31,0.1,0.06+sin(elapsed*9)*0.025))
		Fire.ember(_scene,Vector2(1789,481),elapsed,pop*1.15 if line=="fire" else 1.15)


func _slip(p: Vector2, angle: float) -> void:
	_scene.draw_set_transform(p,angle)
	_scene.draw_rect(Rect2(-36,-17,73,37),CHAR)
	_scene.draw_rect(Rect2(-34,-15,69,33),PAPER)
	_scene.draw_rect(Rect2(-28,-9,57,21),Color("#b78449"),false,2)
	_scene.draw_dashed_line(Vector2(-21,-3),Vector2(6,-3),CHAR,3,6)
	_scene.draw_rect(Rect2(12,-5,12,13),RED)
	_scene.draw_set_transform(Vector2.ZERO)


func _abacus(p: Vector2, zoom: float) -> void:
	_scene.draw_set_transform(p,0,Vector2.ONE*zoom)
	_scene.draw_rect(Rect2(-70,-27,140,54),CHAR)
	_scene.draw_rect(Rect2(-67,-25,134,50),Color("#a96030"),false,5)
	for i: int in 10:
		var x := i*12-54
		_scene.draw_line(Vector2(x,-20),Vector2(x,20),Color("#915735"),2)
		_scene.draw_rect(Rect2(x-5,-19+(i%3)*3,10,6),Ink.GOLD)
		_scene.draw_rect(Rect2(x-5,6+(i%2)*5,10,6),PAPER)
	_scene.draw_line(Vector2(-67,0),Vector2(67,0),WOOD,4)
	_scene.draw_set_transform(Vector2.ZERO)


func _queue() -> void:
	var passed := line in ["board","hesitate","name","answer","who","father","open"]
	var move := smoothstep(0,0.91,age) if line=="board" else float(passed)
	var granny := Vector2(954,605).lerp(Vector2(248,607),move)
	Fire.person(_scene,5,granny,elapsed,move>0 and move<1,move>0 and move<1)
	_slip(granny+Vector2(37,-68-37*sin(move*PI)),0.28)
	if line=="ledger":
		# 柜后旧库进来先见一双洗红了的手。
		Paint.actor(_scene,"scholar",Vector2(1516,603),elapsed,true,"block",2.5)
		_scene.draw_set_transform(Vector2(1451,522),0,Vector2(1,0.39))
		_scene.draw_circle(Vector2.ZERO,67,CHAR)
		_scene.draw_circle(Vector2.ZERO,60,Color("#ad7d3e"))
		_scene.draw_circle(Vector2.ZERO,52,RED)
		_scene.draw_arc(Vector2.ZERO,30+7*sin(age*9),0,PI,24,Color("#fa9474"),3)
		_scene.draw_set_transform(Vector2.ZERO)
	var response := line=="answer"
	for i: int in 3:
		var p := Vector2(771-i*184,633+i*60)+Vector2(142,-27)*move
		var raised := sin(PI*smoothstep(0,0.87,age)) if response else 0.0
		p.y -= raised*(25 if i==2 else 7)
		var leave := smoothstep(0.09+i*0.17,1.68+i*0.2,age) if line=="open" else 0.0
		if leave>=1:
			continue
		p = p.lerp(Vector2(1798,506),leave)
		Fire.person(_scene,i,p,elapsed,false,(leave>0 or (move>0 and move<1)))
		if response:
			Ink.write(_scene,p-Vector2(85,195 if i!=2 else 145),"哎！",38,Ink.GOLD,170,false,6)


func _stranger() -> void:
	var rip := smoothstep(0.05,0.69,age) if line=="rip" else float(line=="fire")
	var off := smoothstep(0.26,1.63,age) if line=="rip" else float(line=="fire")
	Paint.actor(_scene,"scholar",Vector2(1051,605),elapsed,false,"block")
	var mo := Vector2(1316,651)+Vector2(180,16)*(smoothstep(0,0.88,age) if line=="fire" else 0.0)
	Paint.actor(_scene,"pole",mo,elapsed,line!="fire","disarmed",2.72)
	if off<1.0:
		var mother := Vector2(1576,715).lerp(Vector2(2060,762),off)
		Fire.person(_scene,3,mother,elapsed,off==0,off>0)
		# 女工怀里另有襁褓，与领钱的红衣孩子分开。
		var bundle := mother+Vector2(-25,-79)
		_scene.draw_line(bundle,bundle+Vector2(43,28),Color("#914838"),36)
		_scene.draw_line(bundle,bundle+Vector2(38,22),PAPER,30)
		_scene.draw_circle(bundle,12,Color("#edab75"))
		_scene.draw_arc(bundle,13,PI,TAU,14,CHAR,5)
		if rip>0:
			_scene.draw_circle(mother-Vector2(3,58),10,Ink.GOLD)
	if line!="fire":
		for j: int in [-1,1]:
			var paper := mo+Vector2(-49+j*(22+56*rip),-96+42*rip)
			_scene.draw_set_transform(paper,j*rip*0.86)
			_scene.draw_rect(Rect2(-22,-30,44,60),PAPER)
			_scene.draw_dashed_line(Vector2(0,-22),Vector2(0,23),CHAR,4,7)
			_scene.draw_line(Vector2(-j*21,6),Vector2(-j*9,6),RED,13)
			_scene.draw_set_transform(Vector2.ZERO)


func _support(from: Vector2, hand: Vector2, blue: bool, zoom: float) -> void:
	var length := from.distance_to(hand)
	if length<0.1:
		return
	var elbow := from.lerp(hand,0.35)+Vector2(0,minf(length*0.21,25*zoom))
	var axis := elbow.direction_to(hand)
	var side := axis.orthogonal()*zoom
	var cuff := hand-axis*minf(23*zoom,length*0.4)
	var coat := Color("#183367" if blue else "#633331")
	var fold := Color("#4279b5" if blue else "#ab5c45")
	var sleeve := PackedVector2Array([from,elbow,hand])
	_scene.draw_polyline(sleeve,CHAR,41*zoom)
	_scene.draw_polyline(sleeve,coat,34*zoom)
	_scene.draw_line(elbow+side*8,cuff+side*8,fold,8*zoom)
	_scene.draw_line(elbow+side*12,elbow-side*8+axis*11*zoom,fold,4*zoom)
	_scene.draw_line(cuff-side*16,cuff+side*16,Color("#d1984b"),7*zoom)
	_scene.draw_circle(hand,16*zoom,CHAR)
	_scene.draw_circle(hand,13*zoom,Color("#e6a16c"))
	_scene.draw_line(hand-Vector2(13,10)*zoom,hand+Vector2(18,-10)*zoom,Color("#ffc68b"),12*zoom)


func _beam_tip() -> Vector2:
	var lift := smoothstep(0.18,0.68,age) if line=="help" else 0.0
	return Vector2(1334,567-53*lift)


func _beam() -> void:
	var end := _beam_tip()
	var right := Vector2(1841,391)
	_scene.draw_line(end,right,CHAR,68)
	_scene.draw_line(end,right,WOOD,56)
	_scene.draw_line(end-Vector2(0,23),right-Vector2(0,23),Color("#ab723b"),6)
	for i: int in 3:
		var knot := end.lerp(right,0.13+0.045*i)
		_scene.draw_line(knot-Vector2(11,33),knot+Vector2(11,33),Ink.GOLD,7)
	_support(Vector2(1402,554),end.lerp(right,0.24)+Vector2(0,28),false,0.71)
	Paint.actor(_scene,"pole",Vector2(1388,661),elapsed,true,"disarmed",2.65)
	Fire.person(_scene,4,Vector2(958,607),elapsed)


func _settle() -> void:
	Fire.person(_scene,4,Vector2(854,651),elapsed)
	var give := smoothstep(0,0.81,age)
	if line!="keep":
		var place := Vector2(912,569)
		if line=="release":
			place = place.lerp(Vector2(1102,352),give)-Vector2(0,112*sin(PI*give))
		Fire.book(_scene,place,0.78)
	for i: int in 3:
		var p := Vector2(288+i*160,654+i*43)
		Fire.person(_scene,i,p,elapsed)
		if line=="release":
			_slip(Vector2(873,576).lerp(p+Vector2(29,-53),give),0.19)


func _stall() -> void:
	Fire.person(_scene,4,Vector2(477,657),elapsed)
	Fire.person(_scene,5,Vector2(272,707),elapsed)
	for x: int in [363,584]:
		_scene.draw_rect(Rect2(x,604,21,92),CHAR)
	_scene.draw_rect(Rect2(311,573,334,51),CHAR)
	_scene.draw_rect(Rect2(315,577,326,30),WOOD)
	_scene.draw_line(Vector2(315,577),Vector2(641,577),Color("#bf9155"),5)
	_abacus(Vector2(465,569),0.85)
	_slip(Vector2(574,579),-0.12)


# 验印近景。先将两年的印迎光重合，再在另一张纸上重现木模上的同一处缺口。
func _receipts() -> void:
	var overlay := smoothstep(0.02,0.78,age) if line=="print" else 1.0
	var stamped := line=="doubt" or (line=="wood" and age>=HIT)
	_scene.draw_rect(Rect2(Vector2.ZERO,DESIGN),Color("#100f16ba"))
	_scene.draw_rect(Rect2(307,92,1306,680),Color("#231a18"))
	_scene.draw_rect(Rect2(314,99,1292,666),Color("#573524"))
	_scene.draw_rect(Rect2(325,110,1270,644),Color("#b18353"),false,2)
	for i: int in 17:
		var p := Vector2(342+(i*193)%552,136+i*36)
		_scene.draw_line(p,p+Vector2(661,-3),Color("#361c1769"),3)
	var a := Vector2(689,425)
	var b := Vector2(1242,425)
	_sheet_of_paper(a-Vector2(16,14),true,"旧领条")
	_sheet_of_paper(a+Vector2(-134,40)*(1-overlay),true,"历年领条")
	_sheet_of_paper(b,stamped,"验印")
	if not stamped or (line=="wood" and age<0.93):
		var down := smoothstep(0.0,HIT,age)-smoothstep(HIT+0.08,0.89,age) if line=="wood" else 0.0
		var origin := b+Vector2(132,-125)*(1-down)
		_scene.draw_set_transform(origin,-0.17*(1-down))
		_scene.draw_rect(Rect2(-143,-105,287,294),Color("#35201d6a"))
		_scene.draw_rect(Rect2(-156,-144,302,298),CHAR)
		_scene.draw_rect(Rect2(-151,-139,292,288),RED)
		_scene.draw_rect(Rect2(-151,-160,292,289),Color("#936039"))
		_scene.draw_rect(Rect2(-140,-150,273,270),Color("#bb8453"),false,6)
		for i: int in 13:
			var p := Vector2(-123+i*18,-135)
			_scene.draw_line(p,p+Vector2(7*sin(i*5),215+i%3*12),Color("#71422c9c"),2)
		_scene.draw_rect(Rect2(-84,-84,167,112),CHAR)
		_scene.draw_rect(Rect2(-81,-80,161,99),Color("#bc8457"))
		_scene.draw_rect(Rect2(-72,-72,144,83),WOOD)
		Ink.write(_scene,Vector2(-71,-20),"木 模",34,Ink.SILK,142)
		_scene.draw_set_transform(Vector2.ZERO)
	if stamped:
		var reveal := smoothstep(0.64,1.26,age) if line=="wood" else 1.0
		for center: Vector2 in [a,b]:
			if reveal > 0.01:
				_scene.draw_arc(center+Vector2(23,-26),36,0,TAU*reveal,34,RED,4,true)
		if reveal>0.1:
			_scene.draw_dashed_line(a+Vector2(59,-26),a+Vector2(59+481*reveal,-26),Color("#ffca69"),3,10)


func _sheet_of_paper(center: Vector2, has_print: bool, title: String) -> void:
	_scene.draw_set_transform(center)
	_scene.draw_rect(Rect2(-220,-251,457,542),Color("#18131e88"))
	_scene.draw_rect(Rect2(-226,-263,452,540),PAPER)
	_scene.draw_rect(Rect2(-211,-249,422,511),Color("#b68352"),false,2)
	_scene.draw_rect(Rect2(-205,-243,410,498),Color("#a86a43"),false,1)
	Ink.write(_scene,Vector2(-190,-178),title,36,WOOD,380)
	_scene.draw_line(Vector2(-183,-153),Vector2(183,-153),Color("#bb8c55"),2)
	for i: int in 6:
		var x := -168+i*65
		_scene.draw_line(Vector2(x,-150),Vector2(x,164),Color("#caa576"),1.5)
		_scene.draw_dashed_line(Vector2(x-12,202),Vector2(x+27,202),Color("#94623d"),4,7)
	_scene.draw_rect(Rect2(128,164,48,60),RED,false,4)
	Ink.write(_scene,Vector2(127,205),"兑",31,RED,50)
	if has_print:
		_handprint()
	_scene.draw_set_transform(Vector2.ZERO)


func _handprint() -> void:
	var ink := Color("#ab392ac7")
	_scene.draw_colored_polygon(PackedVector2Array([Vector2(-86,-11),Vector2(-54,-29),Vector2(-26,-17),
		Vector2(20,-26),Vector2(79,-16),Vector2(97,12),Vector2(78,85),Vector2(39,133),
		Vector2(-36,130),Vector2(-79,86),Vector2(-91,49)]),ink)
	for i: int in 4:
		var x := i*43-65
		var h: int = [90,116,127,105][i]
		var d := Vector2((i-1.6)*10,-h)
		var start := Vector2(x,-22)
		var end := start+d*0.75
		_scene.draw_line(start,end,ink,32)
		_scene.draw_circle(end,16,ink)
		_scene.draw_line(start+d*0.36-Vector2(13,1),start+d*0.36+Vector2(13,1),PAPER,2)
	_scene.draw_line(Vector2(75,60),Vector2(133,-7),ink,36)
	_scene.draw_circle(Vector2(133,-7),18,ink)
	_scene.draw_arc(Vector2(-43,91),86,-1.7,-0.22,22,PAPER,3,true)
	_scene.draw_arc(Vector2(107,78),77,PI*0.86,PI*1.33,22,PAPER,4,true)
	for i: int in 49:
		var p := Vector2((i*29)%141-71,(i*53)%110)
		_scene.draw_line(p,p+Vector2(1+i%4,0),Color("#efc5899e"),2)
	# 发丝擦出的细白线由同一套点刻在三枚手印上。
	_scene.draw_polyline(PackedVector2Array([Vector2(8,-77),Vector2(20,-55),Vector2(22,-39),
		Vector2(18,-26),Vector2(24,-15),Vector2(44,-10),Vector2(51,2)]),Color("#fff2bd"),5,true)


# 外闸换手。墨渊托的是门，逃出的三户仍在门下通过。
func _gate() -> void:
	var finish := line=="close"
	var turn := smoothstep(0.57,1.19,age) if finish else 0.0
	var pass_gate := smoothstep(1.02,2.06,age) if finish else 0.0
	var angle := GATE_LINES.find(line)
	_scene.draw_texture_rect_region(BANK,Rect2(0,0,1920,1080),Rect2(0,70,1672,871))
	_scene.draw_rect(Rect2(0,0,1920,1080),Color("#17111d61"))
	var shoulder := smoothstep(1.16,1.67,age) if finish else 0.0
	var gate_y := 414.0+5*sin(4*elapsed)-8*sin(turn*PI)+94*shoulder
	# 闸底有铁皮包边、嵌钉和磨亮的托手处。
	_scene.draw_rect(Rect2(95,-82,1730,gate_y+82),CHAR)
	for i: int in 20:
		var x := 105+i*85
		_scene.draw_rect(Rect2(x,0,81,gate_y-28),Color("#663725" if i%3 else "#553027"))
		_scene.draw_line(Vector2(x+2,0),Vector2(x+2,gate_y),Color("#975635"),4)
		for j: int in 3:
			var p := Vector2(x+11+j*23,30+(i*41+j*9)%132)
			_scene.draw_line(p,p+Vector2(8*sin(j+i),160),Color("#46252296"),4)
	for level: float in [gate_y-211,gate_y-45]:
		_scene.draw_rect(Rect2(98,level,1720,42),Color("#303039"))
		_scene.draw_line(Vector2(99,level),Vector2(1817,level),Color("#947758"),5)
		for j: int in 13:
			var nail := Vector2(167+j*130,level+17)
			_scene.draw_circle(nail,9,CHAR)
			_scene.draw_circle(nail-Vector2(0,2),6,Color("#b5844c"))
	for j: int in [78,1746]:
		_scene.draw_rect(Rect2(j,0,93,729),CHAR)
		_scene.draw_rect(Rect2(j+8,0,77,712),WOOD)
		_scene.draw_rect(Rect2(j+10,647,72,64),Color("#4e4a49"))
	var page := minf(age/3.7,0.96)+angle
	for i: int in 3:
		var u := clampf((page-2.7*i)/3.2,0,1)
		if u<1:
			Fire.person(_scene,i,Vector2(539-387*u,623+i*47),elapsed,true,u>0)
	var mo := Vector2(1231,689).lerp(Vector2(1990,717),pass_gate)
	Paint.actor(_scene,"pole",mo,elapsed,pass_gate==0,"disarmed",3.8)
	var wrist := Vector2(1101,gate_y+20)
	var handoff := smoothstep(0.65,1,turn)
	var elbow := mo-Vector2(62,123)
	if handoff<1:
		_support(elbow,wrist.lerp(elbow,handoff),false,1.0)
	var shen := Vector2(793,689).lerp(Vector2(1004,674),turn)+Vector2(42,0)*shoulder
	Paint.actor(_scene,"hero",shen,elapsed,false,"walk" if turn>0.05 and turn<0.54 else "idle",3.69)
	if finish:
		var extend := smoothstep(0,0.27,age)*(1-smoothstep(0.49,0.74,age))
		var grip := shen+Vector2(60,-119)
		if extend>0:
			var fist := grip-Vector2(19,-11)
			_scene.draw_line(shen+Vector2(19,-103),fist,CHAR,28)
			_scene.draw_line(shen+Vector2(19,-103),fist,Color("#275185"),22)
			_scene.draw_line(grip,fist-Vector2(22,-13),CHAR,17)
			_scene.draw_circle(fist,12,CHAR)
			_scene.draw_circle(fist,9,Color("#ffbd85"))
			var tip := grip.lerp(wrist-Vector2(15,0),extend)
			_scene.draw_line(grip,tip,CHAR,16)
			_scene.draw_line(grip,tip,Color("#dae8e0"),8)
			_scene.draw_line(grip-Vector2(9,16),grip+Vector2(9,16),Ink.GOLD,8)
		if turn>0.23:
			var arm := shen+Vector2(21,-138)
			var palm := arm.lerp(wrist+Vector2(-35+54*shoulder,0),smoothstep(0.23,0.65,turn))
			_support(arm,palm,true,1.0)
