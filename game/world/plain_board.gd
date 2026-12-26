extends Control
## 行棋、出手与回合结算的唯一画面入口。到达目标格后才允许出手，命中帧才结算。
signal finished(outcome: String)
const Battle := preload("res://systems/plain_battle.gd")
const Arts := preload("res://systems/plain_arts.gd")
const Paint := preload("res://world/wudang_paint.gd")
const Ink := preload("res://ui/ink.gd")
const Weapon := preload("res://world/weapon_ink.gd")
const Stroke := preload("res://world/martial_ink.gd")
const STAGES := {"ferry":preload("res://world/arena_ferry.png"),"cart":preload("res://world/arena_cart.png")}
const STREET := preload("res://world/qixi_street.gd")
const COURT := preload("res://world/wudang_gate.png")
const NAMES := {"ally_lu":"问枪 · 陆铮","ally_su":"问针 · 苏晚晴","ferry":"雁回渡","cart":"驿路护车","tower":"不许鸣的钟","sect":"山门会武"}
const IDENTITIES := {"mc_shen":"hero","left_monk":"staff_monk","right_monk":"staff_monk",
	"enemy_hook":"pole","enemy_bearer":"scholar","enemy_crossbow":"courier"}
# 保持功法分类与心法加成不变，仅将枪针从剑、指的表现中分开。
const STYLES := {"skill_hengjianglan":"spear","lu_spear":"spear","skill_xudengzhen":"needle","su_needle":"needle"}
const SEALS := {"spear":"skill_hengjianglan","needle":"skill_xudengzhen","sword":"basic","palm":"skill_koumen","finger":"skill_xudengzhen"}
const SOUNDS := {"spear":[preload("res://audio/plain/spear.wav"),-6.0],
	"needle":[preload("res://audio/plain/needle.wav"),-6.0],"sword":[preload("res://audio/plain/sword.wav"),-6.5],
	"palm":[preload("res://audio/plain/palm.wav"),-6.0],
	"finger":[preload("res://audio/plain/finger.wav"),-5.5]}
const SIZE := Vector2(1920,1080)
const FIELD := Rect2(90,284,1740,630)
const TILE := Vector2(116,70)
const AUTO := Rect2(1582,40,254,66)
const WAIT := Rect2(994,953,186,86)
const LEAVE := Rect2(1368,40,190,66)
const CONTINUE := Rect2(987,956,290,76)
const AGAIN := Rect2(644,956,290,76)
const HIT := 0.21
const STEP := 0.093
var battle := Battle.new()
var kind := ""
var companion := ""
var auto := false
var selected := 0
var cursor := Vector2i.ZERO
var phase := "off"
var _equipped := []
var _names := []
var _growth := ""
var _clue := ""
var _clock := 0.0
var _time := 0.0
var _lesson := false
var _ask := false
var _plan := {}
var _path := []
var _actor := 0
var _hit := {}
var _hint := ""
var _facing: Array[bool] = []
var _view := Control.new()
var _voice := -1
var _paused_view: Viewport


func _ready() -> void:
	hide()
	set_process(false)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_view)
	_view.size = SIZE
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	_view.draw.connect(_paint)
	resized.connect(_resize)
	_resize()


# 请教战的街景与棋盘都是全屏 2D。保留镇内角色和镜头，暂停被盖住的 3D 景深。
func _suspend_street() -> void:
	if kind in ["ally_lu","ally_su"] and not get_viewport().disable_3d:
		_paused_view = get_viewport()
		_paused_view.disable_3d = true


func _restore_street() -> void:
	if is_instance_valid(_paused_view):
		_paused_view.disable_3d = false
	_paused_view = null


func _exit_tree() -> void:
	_restore_street()


func _draw() -> void:
	# 非 16:9 窗口也遮住边缘，避免露出镇口的提示层。
	draw_rect(Rect2(Vector2.ZERO,size),Color("#111014"))


func _resize() -> void:
	_view.scale = Vector2.ONE * minf(size.x/SIZE.x,size.y/SIZE.y)
	_view.position = (size-SIZE*_view.scale)*0.5


static func style(art: Dictionary) -> String:
	return STYLES.get(art.get("id",""),art.kind)


func begin(encounter: String, friend := "ally_lu", first := false) -> void:
	if kind != encounter:
		_restore_street()
	kind = encounter
	_suspend_street()
	selected = 0
	companion = friend
	_lesson = first
	_ask = false
	auto = false
	_clock = 0.0
	var kit := Arts.build(GameState)
	_equipped = kit.loadout.duplicate()
	_names = [kit.arts[0].name,kit.arts[1].name,kit.inner,kit.light]
	_growth = ""
	battle.begin(kind,kit,friend)
	_prior_choice()
	_facing.clear()
	for u in battle.units:
		_facing.append(u.side == 1)
	show()
	BattleAudio.fighting(true)
	set_process(true)
	_turn()


# 在每场新棋盘上只应用一次，不改配表和存档里的武功。
func _prior_choice() -> void:
	_clue = ""
	for unit in battle.units:
		if kind == "ferry":
			if unit.id=="enemy_hook" and GameState.flags.get("post_response")=="parry":
				unit.hp -= 10
			if unit.id=="enemy_crossbow" and GameState.ferry_tactic=="canvas":
				unit.arts[0].power -= 5
				_clue = "秦婆撑篷，弩箭威力减弱"
			if unit.id=="enemy_bearer" and GameState.ferry_tactic=="rope":
				unit.hp -= 10
				_clue = "匣绳缠身，押匣人已伤"
		if kind=="cart":
			if GameState.chapter.get("tactic")=="rope" and unit.id=="enemy_hook":
				unit.hp -= 12
				_clue = "悬棺落地，索钩手已伤"
			if GameState.chapter.get("tactic")=="whistle" and unit.id=="enemy_crossbow":
				unit.arts[0].power -= 6
				_clue = "铜哨乱令，伏弩威力减弱"
		if kind=="tower":
			_clue = "四回合内取胜可保钟不响" if battle.round_no<=4 else "钟已响，截住信鸽"
			if unit.id=="pole" and GameState.road_memories.get("bell")=="quiet":
				unit.hp -= 8


func _turn() -> void:
	_actor = battle.current
	cursor = battle.units[_actor].cell
	_plan = {}
	_path = []
	_hit = {}
	_time = 0
	_hint = ""
	phase = "ready"
	_view.queue_redraw()


func _finish(outcome: String) -> void:
	if phase == "off":
		return
	phase = "off"
	_restore_street()
	set_process(false)
	hide()
	if _voice >= 0:
		BattleAudio.stop_cue(_voice)
		_voice = -1
	BattleAudio.fighting(false)
	finished.emit(outcome)


func _walk(tile: Vector2i) -> void:
	var start: Vector2i = battle.units[_actor].cell
	_path = battle.move(tile)
	if _path.is_empty():
		return
	_path.push_front(start)
	_time = 0
	_hint = ""
	phase = "walk"


func _attack(index: int, target: int) -> void:
	if index != -1 and battle.preview(index,target).is_empty():
		_hint = "离得太远，先走近些或换一招"
		return
	_plan = {"index":index,"target":target}
	_time = 0
	if target >= 0:
		var other: Vector2i = battle.units[target].cell
		cursor = other
		var dx := other.x - int(battle.units[_actor].cell.x)
		if dx != 0:
			_facing[_actor] = dx < 0
			_facing[target] = dx > 0
	phase = "attack"


func _aim(index: int) -> void:
	selected = index
	_hint = ""
	if not battle.preview(index,battle.at(cursor)).is_empty():
		return
	_cycle()


func _cycle() -> void:
	var from := battle.at(cursor)
	for n in range(1,battle.units.size()+1):
		var i := (from+n)%battle.units.size()
		if not battle.preview(selected,i).is_empty():
			cursor = battle.units[i].cell
			return


func _process(delta: float) -> void:
	if _ask:
		return
	_time += delta
	_clock += delta
	if phase == "ready" and (_actor != 0 or auto) and _time >= 0.28:
		_plan = battle.choose()
		if _plan.cell != battle.units[_actor].cell:
			_walk(_plan.cell)
		else:
			_attack(_plan.index,_plan.target)
	elif phase == "walk" and _time >= STEP*(_path.size()-1):
		if _plan.is_empty():
			phase = "ready"
			_time = 0
			_aim(selected)
		else:
			_attack(_plan.index,_plan.target)
	elif phase == "attack":
		if _time >= HIT and _hit.is_empty():
			_hit = battle.act(_plan.index,_plan.target)
			if _plan.index >= 0:
				var audio: Array = SOUNDS[style(battle.units[_actor].arts[_plan.index])]
				_voice = BattleAudio.cue(audio[0],1.0,audio[1])
		if _time >= (0.77 if _plan.index >= 0 else 0.38):
			if battle.result.is_empty():
				_turn()
			else:
				phase = "end"
				_time = 0
				auto = false
				_settle()
	_view.queue_redraw()


func _settle() -> void:
	var previous: Dictionary = GameState.lineage.wins.duplicate()
	GameState.record_match(kind,battle.result == "win",_equipped)
	var rows := PackedStringArray()
	for i in _equipped.size():
		var id: String = _equipped[i]
		var wins := int(GameState.lineage.wins.get(id,0))
		if wins != int(previous.get(id,0)) and wins in [1,3]:
			rows.append(_names[i]+("二重" if wins==1 else "三重"))
	_growth = "　".join(rows)
	if kind in ["ally_lu","ally_su","sect"]:
		for i in battle.units.size():
			_facing[i] = battle.units[i].side==1


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var key := 0
	var click := false
	var pos: Vector2 = _view.get_global_transform_with_canvas().affine_inverse()*event.position if event is InputEventMouse else Vector2.ZERO
	if event is InputEventMouseMotion:
		if FIELD.has_point(pos) and phase == "ready" and _actor == 0 and not _ask and not auto:
			cursor = Vector2i((pos-FIELD.position)/TILE)
		return
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return
		key = event.keycode if event.keycode else event.physical_keycode
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			key = KEY_ESCAPE
		else:
			click = event.button_index == MOUSE_BUTTON_LEFT
	else:
		return
	if key in [KEY_M,KEY_F11]:
		return
	get_viewport().set_input_as_handled()
	handle(key,click,pos)


func _compulsory() -> bool:
	return kind in ["ferry","cart"]


func _slot(i: int) -> Rect2:
	return Rect2(84+i*453,950,435,94)


func handle(code: int, click: bool, pos: Vector2) -> void:
	var confirm := code in [KEY_E,KEY_ENTER,KEY_KP_ENTER]
	var back := code == KEY_ESCAPE or (click and not _ask and phase!="end" and LEAVE.has_point(pos))
	if _ask:
		if confirm or (click and _continue_button().has_point(pos)):
			_finish("cancel")
		elif back or (click and AGAIN.has_point(pos)):
			_ask = false
			_view.queue_redraw()
		return
	if phase == "end":
		if _time < 0.22:
			return
		if battle.result=="loss" and _compulsory() and (back or (click and _continue_button().has_point(pos))):
			_finish("reset")
			return
		var retry := code == KEY_R or (click and AGAIN.has_point(pos))
		if battle.result == "loss" and (retry or (_compulsory() and confirm)):
			begin(kind,companion)
		elif (confirm or back or (click and _continue_button().has_point(pos))) and (battle.result == "win" or not _compulsory()):
			_finish(battle.result)
		return
	if back and not _compulsory() and battle.result.is_empty():
		_ask = true
		_view.queue_redraw()
		return
	if code == KEY_R or (click and AUTO.has_point(pos)):
		auto = not auto
		return
	if phase != "ready" or auto or _actor != 0:
		return
	if code in [KEY_1,KEY_2]:
		_aim(code-KEY_1)
	elif code == KEY_TAB:
		_cycle()
	elif code == KEY_SPACE or (click and WAIT.has_point(pos)):
		_attack(-1,-1)
	elif click or confirm:
		if click:
			for i in 2:
				if _slot(i).has_point(pos):
					_aim(i)
					return
			if not FIELD.has_point(pos):
				return
			cursor = Vector2i((pos-FIELD.position)/TILE)
		var rival := battle.at(cursor)
		if rival >= 0 and battle.units[rival].side == 1:
			_attack(selected,rival)
		elif battle.paths.has(cursor):
			_walk(cursor)
		else:
			_hint = "这一步走不到，点青格移动" if not battle.moved else "已经走过了，选招或待机"
	else:
		var offset: Vector2i = {KEY_W:Vector2i.UP,KEY_UP:Vector2i.UP,KEY_A:Vector2i.LEFT,KEY_LEFT:Vector2i.LEFT,
			KEY_S:Vector2i.DOWN,KEY_DOWN:Vector2i.DOWN,KEY_D:Vector2i.RIGHT,KEY_RIGHT:Vector2i.RIGHT}.get(code,Vector2i.ZERO)
		if Battle.BOARD.has_point(cursor+offset):
			cursor += offset
			_hint = ""


func _foot(tile: Vector2i) -> Vector2:
	return FIELD.position+(Vector2(tile)+Vector2(0.5,0.85))*TILE


func _position(i: int) -> Vector2:
	var cell: Vector2i = battle.units[i].cell
	var p := _foot(cell)
	if phase=="end" and kind in ["ally_lu","ally_su","sect"]:
		# 同门比试后各退半步，先前倒地的同门若已被占格也要能起身。
		var side := 1 if battle.units[i].side==1 else -1
		if battle.units[i].hp<=0 and battle.at(cell)>=0:
			p.x += side*72
		return p+Vector2(side*36*smoothstep(0,0.32,_time),0)
	# 同一列前后两人错肩站立，脚下血条不扫过下一人的脸。
	if battle.at(cell+Vector2i.DOWN)>=0 or battle.at(cell+Vector2i.UP)>=0:
		p.x += 25 if cell.y%2 else -25
	if phase == "walk" and i == _actor:
		var n := mini(floori(_time/STEP),_path.size()-2)
		var part := clampf(_time/STEP-n,0,1)
		var a := _foot(_path[n])
		var b := _foot(_path[n+1])
		if b.x != a.x:
			_facing[i] = b.x < a.x
		if n==_path.size()-2:
			b = p
		return a.lerp(b,part)-Vector2(0,sin(part*PI)*4)
	if phase == "attack" and _plan.index >= 0:
		var delta := _time-HIT
		if i == _actor:
			var dir := p.direction_to(_foot(battle.units[_plan.target].cell))
			return p+dir*26*maxf(0,1-absf(delta)/0.2)
		for hit: Dictionary in _hit.get("hits",[]):
			if i == hit.index:
				return p+_foot(battle.units[_actor].cell).direction_to(p)*15*sin(clampf(delta/0.24,0,1)*PI)
	return p


func _person(c: Control, i: int) -> void:
	var u := battle.units[i]
	var p := _position(i)
	var pose := "idle"
	if i == _actor and phase == "walk":
		pose = "walk"
	elif phase == "attack" and _plan.index >= 0 and _time < HIT+0.27:
		if i == _actor:
			pose = "attack"
		elif i == _plan.target and _time >= HIT:
			pose = "hurt"
	if u.id in ["ally_lu","ally_su"]:
		var frame := (53 if pose=="attack" else 52) if u.id=="ally_su" else (51 if pose=="attack" else 12)
		c.draw_set_transform(p,0,Vector2(1,0.22))
		c.draw_circle(Vector2.ZERO,29,Color("#100f1866"))
		c.draw_set_transform(p,0.12 if pose=="hurt" else 0.0,Vector2(-1.4 if _facing[i] else 1.4,1.4+sin(_clock*4)*0.012))
		c.draw_texture_rect_region(Paint.HERO,Rect2(-64,-76,128,80),Rect2((frame%8)*128,(frame>>3)*80,128,80))
		c.draw_set_transform(Vector2.ZERO)
	else:
		Paint.actor(c,IDENTITIES.get(u.id,u.id),p,_clock,_facing[i],pose,1.41)


# 沿用青溪街景的图集，横向铺开自家门前的空场。
func _yard(c: Control) -> void:
	c.draw_texture_rect(STAGES.cart,Rect2(Vector2.ZERO,SIZE),false)
	var su := kind=="ally_su"
	var house := 2 if su else 3
	var tree := STREET.WILLOW if su else STREET.MAPLE
	for x in [0,310,620,930,1240,1550,1860]:
		c.draw_texture_rect_region(STREET.GARDEN,Rect2(x-85,5,333,268),STREET.GARDEN_RECTS[STREET.WALL])
	c.draw_texture_rect_region(STREET.GARDEN,Rect2(-64,-232,490,496),STREET.GARDEN_RECTS[tree])
	c.draw_texture_rect_region(STREET.GARDEN,Rect2(1490,-220,527,474),STREET.GARDEN_RECTS[STREET.BAMBOO])
	c.draw_texture_rect_region(STREET.SHOPS,Rect2(618,-134,681,420),STREET.SHOP_RECTS[house])
	c.draw_texture_rect_region(STREET.GARDEN,Rect2(1380,106,255,177),STREET.GARDEN_RECTS[STREET.ROCK])
	c.draw_texture_rect_region(STREET.GARDEN,Rect2(262,135,237,150),STREET.GARDEN_RECTS[STREET.FENCE])


# 光标落在可直接出手的敌人时才标出这次的受击者，含射程外的邻敌。
func _forecast() -> Dictionary:
	var damage := {}
	for hit: Dictionary in battle.preview(selected,battle.at(cursor)).get("hits",[]):
		damage[hit.index] = hit.damage
	return damage


func _paint() -> void:
	if phase == "off":
		return
	var c := _view
	if kind in ["ally_lu","ally_su"]:
		_yard(c)
	elif kind=="sect":
		var split := COURT.get_size()*Vector2(1,0.53)
		var top := split.y-split.x*284.0/1920.0
		c.draw_texture_rect_region(COURT,Rect2(0,0,1920,284),Rect2(Vector2(0,top),split-Vector2(0,top)))
		c.draw_texture_rect_region(COURT,Rect2(0,284,1920,796),Rect2(Vector2(0,split.y),COURT.get_size()-Vector2(0,split.y)))
	else:
		c.draw_texture_rect(STAGES.get(kind,Paint.NIGHT),Rect2(Vector2.ZERO,SIZE),false)
	c.draw_rect(Rect2(0,0,1920,205),Color("#140f1925"))
	var manual := phase=="ready" and _actor==0 and not auto and not _ask
	var active := _position(_actor)
	var forecast := _forecast() if manual else {}
	if phase != "end":
		c.draw_rect(FIELD.grow(7),Color("#191b2440"))
		c.draw_rect(FIELD.grow(5),Color("#eed9a688"),false,2)
		if manual:
			for cell: Vector2i in battle.paths:
				if cell != battle.units[0].cell:
					c.draw_rect(Rect2(FIELD.position+Vector2(cell)*TILE,TILE).grow(-2),Color("#2396817e"))
			if battle.paths.has(cursor):
				for step: Vector2i in battle.paths[cursor]:
					var point := FIELD.position+(Vector2(step)+Vector2(0.5,0.5))*TILE
					c.draw_circle(point,5,Paint.SILK)
			for i in battle.units.size():
				var box := Rect2(FIELD.position+Vector2(battle.units[i].cell)*TILE,TILE)
				if forecast.has(i) and battle.units[i].cell != cursor:
					c.draw_rect(box.grow(-3),Color("#e79b3199"))
					c.draw_rect(box.grow(-5),Paint.GOLD,false,3)
				elif not battle.preview(selected,i).is_empty():
					if forecast.is_empty() or forecast.has(i):
						c.draw_rect(box,Color("#d6473094"))
					c.draw_rect(box.grow(-3),Paint.RED,false,3)
				elif _can_reach_from_cursor(i):
					var tile := FIELD.position+Vector2(battle.units[i].cell)*TILE
					c.draw_rect(Rect2(tile,TILE).grow(-4),Paint.GOLD,false,3)
		for x in 16:
			var at := FIELD.position+Vector2(TILE.x*x,0)
			c.draw_line(at,at+Vector2(0,FIELD.size.y),Color("#f8ddb34c"),1.5)
		for y in 10:
			var at := FIELD.position+Vector2(0,TILE.y*y)
			c.draw_line(at,at+Vector2(FIELD.size.x,0),Color("#f8ddb34c"),1.5)
		if manual:
			c.draw_rect(Rect2(FIELD.position+Vector2(cursor)*TILE,TILE).grow(-2),Paint.GOLD,false,4)
		c.draw_arc(active,32,0,TAU,32,Paint.GOLD,3,true)
	var order := []
	for i in battle.units.size():
		var standing: bool = battle.units[i].hp > 0
		var salute := phase=="end" and kind in ["sect","ally_su","ally_lu"]
		if standing or salute or (phase=="attack" and _time<HIT+0.25):
			if standing or salute or _hit.get("hits",[]).any(func(h:Dictionary)->bool: return h.index==i):
				order.append(i)
	order.sort_custom(func(a:int,b:int)->bool: return _position(a).y < _position(b).y)
	for i: int in order:
		_person(c,i)
	if phase != "end":
		for i: int in order:
			var u := battle.units[i]
			var foot := _position(i)
			var tint := Paint.JADE if u.side==0 else Paint.RED
			c.draw_rect(Rect2(foot+Vector2(-39,6),Vector2(78,10)),Paint.DARK)
			var hp_width: float = 74.0*u.hp/u.max_hp
			c.draw_rect(Rect2(foot+Vector2(-37,8),Vector2(hp_width,6)),tint)
			if forecast.has(i):
				var loss: float = 74.0*forecast[i]/u.max_hp
				c.draw_rect(Rect2(foot+Vector2(hp_width-loss-37,8),Vector2(loss,6)),Paint.GOLD)
				if u.cell != cursor:
					var tag := foot + Vector2(13,-46)
					c.draw_rect(Rect2(tag,Vector2(44,29)),Paint.DARK)
					Ink.write(c,tag+Vector2(0,23),"−"+str(forecast[i]),21,Paint.GOLD,44,true)
	if phase=="attack" and _plan.index >= 0:
		var a := active-Vector2(0,48)
		var b := _position(_plan.target)-Vector2(0,48)
		var fx := style(battle.units[_actor].arts[_plan.index])
		if fx in ["spear","needle"]:
			Weapon.cast(c,fx,a,b,_time-HIT)
		else:
			Stroke.cast(c,fx,a,b,_time-HIT)
		for hit: Dictionary in _hit.get("hits",[]):
			_float(c,_position(hit.index),"-"+str(hit.damage),Paint.RED)
		if _hit.get("heal",0)>0:
			_float(c,active,"+"+str(_hit.heal),Paint.JADE)
	if _ask or phase=="end":
		_result(c)
	else:
		_hud(c,manual)


func _float(c: Control,p: Vector2,words: String,tint: Color) -> void:
	Ink.write(c,p-Vector2(76,94+(_time-HIT)*89),words,37,tint,152,false,6)


func _can_reach_from_cursor(i: int) -> bool:
	var unit := battle.units[i]
	return unit.side==1 and unit.hp>0 and battle.paths.has(cursor) and Battle.distance(cursor,unit.cell)<=battle.units[0].arts[selected].reach


func _hud(c: Control, manual: bool) -> void:
	var u := battle.units[_actor]
	var hero := battle.units[0]
	Ink.wash(c,Rect2(58,24,780,102),Paint.DARK)
	Ink.write(c,Vector2(93,88),NAMES[kind],42,Paint.GOLD)
	Ink.write(c,Vector2(437,86),"第 %d 回合    %s"%[battle.round_no,u.name],29,Paint.SILK,-1,true)
	if not _compulsory():
		Paint.action(c,LEAVE,"退场  Esc",false,25)
	Paint.action(c,AUTO,"R    "+("接管" if auto else "自动战斗"),auto,26)
	var text := ""
	if phase=="attack":
		text = "待机" if _plan.index < 0 else u.name+"    ·    "+u.arts[_plan.index].name
	elif phase=="walk":
		text = u.name+"    ·    移步"
	elif manual:
		var target := battle.at(cursor)
		var check := battle.preview(selected,target)
		if not check.is_empty():
			var foe := battle.units[target]
			text = "%s    气血 %d    预计伤害 %d"%[foe.name,foe.hp,check.hits[0].damage]
			if check.hits.size()>1:
				text += "    波及 %d 人"%(check.hits.size()-1)
		elif _hint!="":
			text = _hint
		elif _lesson and battle.round_no==1:
			text = "点青格走位    选下方武功    点红格出招    够不着就待机"
		elif target>=0:
			var unit := battle.units[target]
			text = "%s    气血 %d / %d    步数 %d"%[unit.name,unit.hp,unit.max_hp,unit.steps]
		elif battle.paths.has(cursor):
			text = "移动    %d / %d 步"%[battle.paths[cursor].size(),hero.steps]
			for i in battle.units.size():
				if _can_reach_from_cursor(i):
					text += "    ·    此处可打到"+battle.units[i].name
					break
	if kind=="tower" and battle.round_no>4:
		_clue = "钟已响，截住信鸽"
	if _clue!="" and (kind=="tower" or battle.round_no==1):
		Ink.write(c,Vector2(842,83),_clue,24,Paint.GOLD,512,true,5)
	if text!="":
		var span := clampf(text.length()*31+92,430,1356)
		Ink.wash(c,Rect2(960-span*0.5,131,span,68),Color("#130f19b8"))
		Ink.write(c,Vector2(282,178),text,31,Paint.SILK,1356,true,6)
	c.draw_rect(Rect2(0,933,1920,147),Paint.DARK)
	c.draw_line(Vector2(0,934),Vector2(1920,934),Paint.GOLD,2)
	for i in 2:
		var art: Dictionary = hero.arts[i]
		var seal: String = SEALS[style(art)]
		var label := "%d   %s   ·   %d 格"%[i+1,art.name,art.reach]
		var bonus := battle.change_bonus(i) if manual else 0
		if bonus:
			label = "%d  %s  %d 格  变招 +%d"%[i+1,art.name,art.reach,bonus]
		Paint.action(c,_slot(i),label,selected==i,24 if bonus else 28,seal,not manual)
	Paint.action(c,WAIT,"待机  空格",false,24,"",not manual)
	var choice: Dictionary = hero.arts[selected]
	var power: int = choice.power + (battle.change_bonus(selected) if manual else 0)
	Ink.write(c,Vector2(1220,987),"气血 %d / %d     威力 %d    %s"%[hero.hp,hero.max_hp,power,"群攻" if choice.area else "单体"],27,Paint.SILK,-1,true)
	Ink.write(c,Vector2(1220,1030),choice.note,21,Paint.JADE,-1,true)
	Ink.write(c,Vector2(89,1071),"方向键移动光标      E 确认      Tab 切换目标",20,Paint.SILK,-1,true)


func _result(c: Control) -> void:
	var win := battle.result == "win"
	var title := "切磋到此为止？" if _ask else ("胜" if win else "惜败")
	var row: Dictionary = GameState.record_book.get(kind,{"wins":0,"losses":0})
	var info := "本次不计入战绩" if _ask else "%s   ·   %d 回合     战绩  %d 胜  %d 负"%[NAMES[kind],battle.round_no,row.wins,row.losses]
	Ink.wash(c,Rect2(392,20,1136,211),Paint.DARK)
	Ink.write(c,Vector2(405,101),title,56,Paint.GOLD,1110)
	Ink.write(c,Vector2(405,158),info,29,Paint.SILK,1110,true)
	if not _growth.is_empty():
		Ink.write(c,Vector2(405,202),_growth,25,Paint.JADE,1110,true)
	else:
		Ink.diamond(c,Vector2(960,195),7,Paint.GOLD,Paint.DARK)
	Ink.wash(c,Rect2(0,929,1920,151),Paint.DARK)
	if _ask or not win:
		Paint.action(c,AGAIN,"Esc   继续交手" if _ask else "R    重来")
	if not _ask and not win and _compulsory():
		Paint.action(c,CONTINUE,"Esc    回到战前",false,25)
	elif _ask or win or not _compulsory():
		Paint.action(c,_continue_button(),"E    退场" if _ask else "E    继续",true)



func _continue_button() -> Rect2:
	return Rect2(815,956,290,76) if not _ask and battle.result=="win" else CONTINUE
