extends Control
## 青溪切磋。一次选择只向 GameState 交一手。先演出手，再演调息或还招。
signal finished(outcome: String)

const Training := preload("res://systems/companion_training.gd")
const Ink := preload("res://ui/ink.gd")
const Scroll := preload("res://ui/scroll.gd")
const Paint := preload("res://world/wudang_paint.gd")
const Blade := preload("res://world/sword_ink.gd")
const Tell := preload("res://world/tell_ink.gd")
const Sleeve := preload("res://world/sect_ink.gd")
const DESIGN := Vector2(1920,1080)
const HERO := Vector2(311,349)
const RIVAL := Vector2(649,349)
const CHEST := Vector2(0,82)
const HIT := 0.36
const RESTORE := 0.77
const EXIT := Rect2(1630,818,210,60)
const RETRY := Rect2(624,921,324,90)
const RETURN := Rect2(972,921,324,90)
const KEYS := ["attack","skill_boyu","skill_koumen","guard","yield"]
const SEALS := ["basic","skill_boyu","skill_koumen","skill_banxiangzhong","wait"]
const SOUNDS := {
	"tell_spear":[preload("res://audio/duel43/spear.wav"),-9.0],
	"tell_needle":[preload("res://audio/duel43/needle.wav"),-10.5],
	"draw":[preload("res://audio/combat/blade_draw_b.wav"),-10.0],
	"blade":[preload("res://audio/combat/blade_hit_b.wav"),-8.0],
	"palm_cast":[preload("res://audio/combat/palm_cast.wav"),-9.0],
	"palm":[preload("res://audio/combat/palm_hit.wav"),-7.0],
	"needle_cast":[preload("res://audio/combat/needle_cast.wav"),-9.5],
	"needle":[preload("res://audio/combat/needle_hit.wav"),-7.0],
	"thrust":[preload("res://audio/combat/thrust.wav"),-9.5],
	"pole":[preload("res://audio/combat/thrust_hit_b.wav"),-7.0],
	"break":[preload("res://audio/combat/guard_break.wav"),-8.0],
	"guard":[preload("res://audio/combat/guard.wav"),-8.0],
	"heal":[preload("res://audio/combat/heal.wav"),-9.0],
	"sleeve":[preload("res://audio/wudang32/sleeve.wav"),-9.0]}

var session: Dictionary = {}
var busy := false
var elapsed := 0.0
var selected := 0
var _paper: Control
var _stage: Control
var _hud: Control
var _clock := 0.0
var _action := ""
var _before: Dictionary = {}
var _contact: Dictionary = {}
var _intent: Dictionary = {}
var _heal := 0
var _reply := false
var _reply_time := 0.0
var _duration := 0.0
var _voices: Array[int] = []
var _hover := -1
var _su := false
var _info: Dictionary = {}
var teaching := false
var _yielding := false


func _ready() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_paper = _layer(self,_background)
	_stage = _layer(_paper,_actors)
	_stage.scale = Vector2.ONE*2
	_stage.size = DESIGN/2
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud = _layer(_paper,_readout)
	resized.connect(_fit)
	visibility_changed.connect(_visibility)
	_fit()
	_visibility()


func _layer(parent: Control, fn: Callable) -> Control:
	var layer := Control.new()
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	layer.size = DESIGN
	parent.add_child(layer)
	layer.draw.connect(fn)
	return layer


func _fit() -> void:
	_paper.scale = Vector2.ONE*minf(size.x/DESIGN.x,size.y/DESIGN.y)
	_paper.position = (size-DESIGN*_paper.scale)*0.5
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#181820"))


func begin(initial: Dictionary) -> void:
	_stop()
	session = initial
	_yielding = false
	_su = session.companion_id == "ally_su"
	_info = GameState.observe_companion(session.companion_id)
	_before = {}
	_contact = {}
	_intent = {}
	busy = false
	selected = 0
	_hover = -1
	elapsed = 0
	_clock = 0
	_action = ""
	show()
	_stage.queue_redraw()
	_hud.queue_redraw()


func _visibility() -> void:
	var active := is_visible_in_tree()
	set_process(active)
	set_process_input(active)
	if not active:
		_stop()


func _stop() -> void:
	for id in _voices:
		BattleAudio.stop_cue(id)
	_voices.clear()


func _exit_tree() -> void:
	_stop()


func _cue(key: String) -> void:
	if _voices.size() >= 8:
		_voices.pop_front()
	_voices.append(BattleAudio.cue(SOUNDS[key][0],1.0,SOUNDS[key][1]))


func _leave() -> void:
	hide()
	finished.emit(session.outcome if session.finished else "cancel")


func _retry() -> void:
	var fresh := GameState.begin_training(session.companion_id)
	if fresh.ok:
		begin(fresh.session)
	else:
		_leave()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or session.is_empty():
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if not click and not event is InputEventKey:
		return
	var code: int = 0 if click else (event.keycode if event.keycode else event.physical_keycode)
	if code in [KEY_M,KEY_F11]:
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	var pos: Vector2 = _paper.get_global_transform_with_canvas().affine_inverse()*event.position if click else Vector2.ZERO
	if _yielding:
		_yielding = false
		if code in [KEY_E,KEY_ENTER,KEY_KP_ENTER] or (click and _slot(4).has_point(pos)):
			_play(4)
		elif code >= KEY_1 and code <= KEY_4:
			_play(code-KEY_1)
		elif click:
			for i in 4:
				if _slot(i).has_point(pos):
					_play(i)
					break
		_hud.queue_redraw()
		return
	if code == KEY_ESCAPE or (click and EXIT.has_point(pos)):
		_leave()
		return
	if busy:
		return
	var confirm := code in [KEY_E,KEY_ENTER,KEY_KP_ENTER]
	if session.finished:
		if confirm or (click and RETURN.has_point(pos)):
			_leave()
		elif not (teaching and session.outcome == "win") and (code == KEY_R or (click and RETRY.has_point(pos))):
			_retry()
		return
	if click:
		for i in KEYS.size():
			if _slot(i).has_point(pos):
				if i == 4:
					_yielding = true
					_hud.queue_redraw()
				else:
					_play(i)
				break
	elif code >= KEY_1 and code <= KEY_4:
		_play(code-KEY_1)
	elif confirm:
		_play(selected)
	elif code in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
		var dir := -1 if code in [KEY_LEFT,KEY_A] else 1
		for i in KEYS.size():
			selected = posmod(selected+dir,4)
			if KEYS[selected] in session.available_actions:
				break
		_hud.queue_redraw()


func _play(index: int) -> void:
	var action: String = KEYS[index]
	if busy or session.finished or action not in session.available_actions:
		return
	var result := GameState.play_training_move(session,action)
	if not result.ok:
		_leave()
		return
	selected = index
	_before = session
	session = result.session
	_action = action
	_contact = Training.preview_strike(_before,action,DataLoader.martial_arts)
	_reply = action != "yield" and _contact.hp > 0 and not _contact.breaks
	_heal = maxi(0,session.opponent.hp-_contact.hp)
	_intent = Training._opponent_intent(_before.companion_id,_before.round,_contact.hp,_before.opponent.max_hp,DataLoader.martial_arts)
	_reply_time = 1.41 if _heal > 0 else 1.13
	_duration = _reply_time+0.49 if _reply else (0.55 if action == "yield" else 1.12)
	elapsed = 0
	busy = true
	_hud.queue_redraw()


func _process(dt: float) -> void:
	if session.is_empty():
		return
	_clock += dt
	var pos := _paper.get_local_mouse_position()
	var hover := -1
	for i in KEYS.size():
		if _slot(i).has_point(pos):
			hover = i
	if session.finished:
		hover = 6 if RETRY.has_point(pos) else (7 if RETURN.has_point(pos) else -1)
	if hover != _hover:
		_hover = hover
		_hud.queue_redraw()
	_stage.queue_redraw()
	if not busy:
		return
	var last := elapsed
	elapsed += dt
	if last < HIT-0.105 and elapsed >= HIT-0.105 and elapsed < HIT and _action not in ["guard","yield"]:
		_cue("palm_cast" if _action == "skill_koumen" else "draw")
	if last < HIT and elapsed >= HIT:
		if _action in ["guard","yield"] or (_contact.read and not _contact.breaks):
			_cue("sleeve")
		elif _contact.breaks:
			_cue("break")
		else:
			_cue("palm" if _action == "skill_koumen" else "blade")
		_hud.queue_redraw()
	if last < RESTORE and elapsed >= RESTORE:
		if _heal > 0:
			_cue("heal")
		_hud.queue_redraw()
	if _reply and ((last < 0.60 and elapsed >= 0.60) or (last < _reply_time-0.28 and elapsed >= _reply_time-0.28)):
		_hud.queue_redraw()
	var launch := _reply_time-(0.18 if _su else 0.10)
	if _reply and last < launch and elapsed >= launch and elapsed < _reply_time:
		_cue("needle_cast" if _su else "thrust")
	if _reply and last < _reply_time and elapsed >= _reply_time:
		var broken: bool = session.player.posture == 0 and _before.player.posture > 0
		_cue("guard" if _action == "guard" else ("break" if broken else ("needle" if _su else "pole")))
		_hud.queue_redraw()
	if elapsed >= _duration:
		busy = false
		# 只在下一手真正交还控制时提示，悬停与重绘不重放。
		if not session.finished and session.tell != "":
			_cue("tell_"+session.tell)
		_hud.queue_redraw()


func _background() -> void:
	var c := _paper
	c.draw_texture_rect(Scroll.PAPER,Rect2(Vector2.ZERO,DESIGN),false)
	# 远峰与山脚取自纸上两处留白，近处铺石台。石缝依纵深收束。
	c.draw_texture_rect_region(Scroll.PAPER,Rect2(0,496,1920,146),Rect2(479,828,1192,113),Color("#f4e9d199"))
	c.draw_rect(Rect2(0,628,1920,8),Color("#826d54"))
	c.draw_rect(Rect2(0,636,1920,281),Color("#d5bb92"))
	c.draw_texture_rect_region(Scroll.PAPER,Rect2(0,636,1920,270),Rect2(572,323,1020,278),Color("#ecdac4b9"))
	for i in range(-5,6):
		c.draw_line(Vector2(960+i*197,636),Vector2(960+i*296,737),Scroll.RULE,2)
	for y: int in [641,669,713,737,880]:
		c.draw_line(Vector2(0,y),Vector2(1920,y),Scroll.RULE,2)
		c.draw_line(Vector2(0,y+3),Vector2(1920,y+3),Color("#ffedc88f"),2)
	for side: int in [-1,1]:
		for j in 2:
			var base := Vector2(960+side*(719+j*179),652)
			c.draw_rect(Rect2(base-Vector2(14,106),Vector2(28,106)),Scroll.WOOD)
			c.draw_rect(Rect2(base-Vector2(11,105),Vector2(10,104)),Scroll.UMBER)
			c.draw_rect(Rect2(base-Vector2(17,111),Vector2(34,10)),Scroll.BRASS)
			c.draw_rect(Rect2(base-Vector2(14,92),Vector2(28,13)),Scroll.SEAL)
			c.draw_rect(Rect2(base-Vector2(22,13),Vector2(44,18)),Scroll.WOOD)
			for y: int in [73,37]:
				c.draw_line(base-Vector2(0,y),base+Vector2(side*179,-y),Scroll.WOOD,11)
				c.draw_line(base-Vector2(0,y+5),base+Vector2(side*179,-y-5),Scroll.BRASS,2)
	# 提示区收在石台题签里，砖缝避开数值。
	c.draw_rect(Rect2(0,738,1920,142),Color("#faeac766"))
	c.draw_rect(Rect2(0,888,1920,192),Color("#241d20"))
	for y: int in [888,894,1064]:
		c.draw_line(Vector2(0,y),Vector2(1920,y),Scroll.BRASS,2)


func _body(frame: int, foot: Vector2, left: bool, lean: float, tint := Color.WHITE) -> void:
	var c := _stage
	c.draw_set_transform(foot,0,Vector2(1,0.16))
	c.draw_circle(Vector2.ZERO,51,Color("#39242a47"))
	c.draw_circle(Vector2.ZERO,33,Color("#321d2247"))
	c.draw_set_transform(foot.round(),lean,Vector2(-2.24 if left else 2.24,2.24))
	c.draw_texture_rect_region(Paint.HERO,Rect2(-64,-76,128,80),Rect2((frame%8)*128,(frame>>3)*80,128,80),tint)
	c.draw_set_transform(Vector2.ZERO)


func _actors() -> void:
	if session.is_empty():
		return
	var c := _stage
	var h := HERO
	var e := RIVAL
	var hero_pose := 42
	var enemy_pose := 52 if _su else 12
	var hurt := 0.0
	var recoil := 0.0
	var t := elapsed-HIT
	var r := elapsed-_reply_time
	var incoming := busy and _reply
	var guard := _action == "guard"
	var attack := busy and _action not in ["guard","yield"]
	var palm := _action == "skill_koumen"
	var angle := 0.0
	if attack:
		var advance := smoothstep(-0.265,0,t)-smoothstep(0.096,0.425,t)
		h.x += (254 if palm else 203)*advance-13*sin(PI*clampf(elapsed/0.144,0,1))
		if t < -0.18:
			hero_pose = 39
		elif t < -0.07:
			hero_pose = 20+int(elapsed*27)%6
		elif t < 0.105:
			hero_pose = 3 if palm else 40
		elif t < 0.32:
			hero_pose = 39 if palm else 41
		hurt = sin(PI*clampf(t/0.275,0,1))
		e.x += hurt*(7 if _contact.read else 21)
		if _contact.breaks:
			angle = 0.16*(smoothstep(0,0.16,t)-smoothstep(0.32,0.63,t))
	elif busy:
		hero_pose = 43 if _action == "yield" else 42
		h.y += 4*sin(PI*clampf(elapsed/0.55,0,1))
	if not busy and not session.finished and session.tell != "":
		# 抬腕捻针或稍稍前倾压枪。预兆和角色同层，文字层无需逐帧更新。
		var breath := 0.5+0.5*sin(_clock*3.6)
		if _su:
			enemy_pose = 54
			e.y -= 1.5*breath
		else:
			e.x -= 6+3*breath
			e.y += 4
			angle = -0.085-0.02*breath
		c.draw_set_transform(Vector2(530,227),0,Vector2.ONE*0.68)
		Tell.draw(c,session.tell,Vector2.ZERO,_clock)
		c.draw_set_transform(Vector2.ZERO)
	if incoming:
		var thrust := smoothstep(-0.27,-0.02,r)-smoothstep(0.096,0.40,r)
		e.x -= (60 if _su else 206)*thrust
		if _heal > 0 and elapsed > 0.58 and r < -0.32:
			enemy_pose = 54
		elif r >= (-0.19 if _su else -0.10) and r < 0.14:
			enemy_pose = 53 if _su else 51
		if r >= 0:
			recoil = sin(PI*clampf(r/0.29,0,1))
			h.x -= recoil*(9 if guard else 26)
			hero_pose = 42 if guard else 39
	_body(hero_pose,h,false,-0.084*recoil+0.005*sin(_clock*3.0))
	_body(enemy_pose,e,true,angle+0.095*hurt+0.005*sin(_clock*2.7))
	if attack:
		Blade.cut(c,_action,HERO-CHEST,RIVAL-CHEST,t,_contact.breaks)
		if _contact.read:
			Sleeve.cast(c,"ward",HERO-CHEST,RIVAL-CHEST,t)
		_float(RIVAL,"−%d" % _contact.damage,t,Paint.RED)
	elif busy and guard:
		Sleeve.cast(c,"ward",HERO-CHEST,HERO-CHEST,t)
	if incoming:
		if _heal > 0:
			_float(RIVAL,"＋%d" % _heal,elapsed-RESTORE,Paint.JADE)
		if _su and r > -0.18 and r < 0.04:
			var point := (e-CHEST-Vector2(86,12)).lerp(HERO-CHEST,clampf((r+0.18)/0.18,0,1))
			c.draw_line(point,point+Vector2(45,-2),Scroll.PINE,2.5,true)
			c.draw_line(point,point+Vector2(38,-2),Ink.SILK,1,true)
			Ink.diamond(c,point,3,Ink.SILK,Scroll.PINE)
		if guard:
			Sleeve.cast(c,"ward",RIVAL-CHEST,HERO-CHEST,r)
		elif not _su:
			Blade.cut(c,"skill_guifan",RIVAL-CHEST,HERO-CHEST,r,session.player.posture == 0)
		_float(HERO,"−%d" % (_before.player.hp-session.player.hp),r,Paint.JADE if guard else Paint.RED)
	for i in 12:
		var x := fposmod(128*i+_clock*(12+i%5),1040)-40
		var y := 208+fposmod(i*61+_clock*(13+i%4)+sin(_clock+i)*4,186)
		if absf(x-480) > 296:
			c.draw_line(Vector2(x,y),Vector2(x+5,y+2*sin(i+_clock)),Color("#94582c7b"),1.6,true)


func _float(foot: Vector2, words: String, age: float, color: Color) -> void:
	if age >= 0 and age < 0.40:
		Ink.write(_stage,foot-Vector2(58,170+37*age),words,25,color,116,false,3)


func _slot(i: int) -> Rect2:
	return Rect2(136+i*332,920,318,92)


func _name(action: String) -> String:
	if DataLoader.martial_arts.has(action):
		return DataLoader.martial_arts[action].name
	return {"attack":"普攻","guard":"守势","yield":"收招"}[action]


func _meter(unit: Dictionary, x: float, tint: Color) -> void:
	var c := _hud
	Ink.wash(c,Rect2(x-53,24,740,165),Color("#241d20f6"))
	Ink.write(c,Vector2(x,87),unit.name,42,tint)
	for i in 2:
		var value: int = unit.hp if i == 0 else unit.posture
		var total: int = unit.max_hp if i == 0 else unit.max_posture
		var tone := tint if i == 0 else Ink.GOLD
		var y := 109+i*39
		Ink.write(c,Vector2(x,y+11),"气血" if i == 0 else "架势",25,Ink.SILK,-1,true)
		c.draw_rect(Rect2(x+80,y-8,376,12),Color("#705544"))
		c.draw_rect(Rect2(x+80,y-8,376.0*value/total,12),tone)
		Ink.write(c,Vector2(x+476,y+10),"%d / %d" % [value,total],25,tone,125,true)
		if i == 1 and value == 0 and unit.hp > 0:
			Ink.write(c,Vector2(x+226,y+6),"破架",22,Paint.RED,84,true,3)


func _readout() -> void:
	if session.is_empty():
		return
	var c := _hud
	var state := _before if busy else session
	var player: Dictionary = state.player.duplicate()
	var other: Dictionary = state.opponent.duplicate()
	if busy and elapsed >= HIT:
		other.hp = _contact.hp
		other.posture = _contact.posture
		if _action == "guard":
			player.posture += _contact.restore
		if elapsed >= RESTORE:
			other = session.opponent
		if elapsed >= _reply_time:
			player = session.player
	_meter(player,88,Paint.JADE)
	_meter(other,1236,Paint.RED)
	Ink.write(c,Vector2(786,92),"青 溪   ·   切 磋",40,Scroll.INK,348)
	Ink.write(c,Vector2(786,148),"第 %d / %d 合" % [state.round,state.max_rounds],31,Scroll.SEAL,348,true)
	for i in state.max_rounds:
		var p := Vector2(870+i*36,176)
		Ink.diamond(c,p,7,Scroll.SEAL if i < state.round else Scroll.CREAM,Scroll.SEAL)
	if session.finished and not busy:
		_result()
		return
	var words: String = "来招    " + state.next_opponent_intent
	var clue: String = {"front":"","flank":"侧身有隙","back":"背门大开"}[other.exposed]
	if busy:
		words = _beat()
		clue = ""
	Ink.wash(c,Rect2(514,219,892,82),Color("#f6e5c4ec"))
	Ink.write(c,Vector2(544,273),words,33,Scroll.SEAL,832,true)
	if clue != "":
		Ink.wash(c,Rect2(1440,231,235,62),Scroll.SEAL)
		Ink.write(c,Vector2(1440,272),clue,26,Ink.SILK,235,true)
	Ink.write(c,Vector2(274,786),_advice(),30,Scroll.INK,1372,true)
	Ink.write(c,Vector2(98,856),"好感  %d / %d    ·    %s" % [_info.affection,_info.min_teach_affection,_info.teach_skill_name],26,Scroll.PINE,-1,true)
	if not busy and session.expected != "":
		Tell.draw(c,"read",Vector2(608,845),_clock)
		Ink.write(c,Vector2(654,856),"对手正防「%s」    ·    换招多削架 6，守势多回架 6" % _name(session.expected),25,Scroll.SEAL,720,true)
	elif busy and _contact.read:
		Ink.write(c,Vector2(569,856),_line("read"),25,Scroll.SEAL,782,true)
	else:
		Ink.write(c,Vector2(569,856),"六招内击倒对手，或六招后余血占比更高即胜",25,Scroll.UMBER,782,true)
	Ink.write(c,EXIT.position+Vector2(0,38),"Esc   离场",25,Scroll.SEAL,EXIT.size.x,true)
	for i in KEYS.size():
		var action: String = KEYS[i]
		var learned: bool = action in state.available_actions
		var label := _name(action) if learned else "尚未习得"
		Paint.action(c,_slot(i),("确认收招" if _yielding else "收招") if i == 4 else "%d    %s" % [i+1,label],i==selected,30,SEALS[i],busy or not learned)
	Ink.write(c,Vector2(383,1051),"E 确认认输    ·    Esc 继续比试" if _yielding else "1 至 4 出招    ·    左右选招    ·    E 确认    ·    收招即认输",24,Ink.GOLD,1154,true)


func _beat() -> String:
	if _action == "yield":
		return "收招抱拳"
	if elapsed < HIT:
		return _before.player.name + "    ·    " + _name(_action)
	if _contact.hp == 0:
		return "点到为止"
	if _contact.breaks:
		if _contact.read:
			return "卸劲    ·    仍被破架" if elapsed < RESTORE else "识破来路    ·    架势回满"
		return "破架    ·    来招中断" if elapsed < RESTORE else "调息稳住身形"
	if _heal > 0 and elapsed >= 0.60 and elapsed < _reply_time-0.28:
		return "续灯针    ·    自愈"
	if elapsed >= _reply_time-0.28:
		if elapsed >= _reply_time and _action == "guard":
			return "守势卸力" + ("    ·    对方露出破绽" if _intent.heavy else "")
		return _before.opponent.name + "    ·    " + _intent.name
	if _action == "guard":
		return "变招    ·    沉气守势" if _contact.changed else "沉气守势"
	if _contact.read:
		return "看破    ·    卸劲"
	if _contact.changed:
		return "虚晃一招    ·    " + _name(_action)
	var angle: String = {"front":"正击","flank":"侧击","back":"背击"}[_contact.angle]
	return _name(_action) + "    ·    " + angle


func _advice() -> String:
	if busy:
		if elapsed < HIT:
			return ""
		if _action == "yield":
			return "点到为止"
		if _reply and elapsed >= _reply_time:
			var loss: int = _before.player.hp-session.player.hp
			var state := "    ·    我方破架" if session.player.posture == 0 else ""
			return "我方损血 %d%s" % [loss,state]
		if _action == "guard":
			return "守势    ·    架势回复 %d" % _contact.restore
		return "%s损血 %d    ·    削架 %d" % [_before.opponent.name,_contact.damage,_contact.posture_loss]
	var pick := _hover if _hover >= 0 and _hover < KEYS.size() else selected
	var action: String = KEYS[pick]
	if action not in session.available_actions:
		return "尚未习得此招"
	if action == "yield":
		return "收招认输，无惩罚，可再试"
	var trial := Training.preview_strike(session,action,DataLoader.martial_arts)
	if action == "guard":
		return "守势    ·    回复架势 %d    ·    守住重式可令对方露出破绽" % trial.restore
	var angle: String = {"front":"正击","flank":"侧击","back":"背击"}[trial.angle]
	var note := "    ·    破架打断" if trial.breaks else ""
	if trial.hp == 0:
		note = "    ·    可取胜"
	elif trial.read:
		note = "    ·    卸劲后破架，对方回满架势" if trial.breaks else "    ·    对方卸劲，削架不减"
		if trial.heal > 0:
			note += "    ·    回气 %d" % trial.heal
	elif trial.heal > 0:
		note = "    ·    对方将回气 %d" % trial.heal
	elif trial.changed:
		note = "    ·    变招" + note
	return "%s    ·    %s    损血 %d    削架 %d%s" % [_name(action),angle,trial.damage,trial.posture_loss,note]


func _line(key: String) -> String:
	var id := "practice_" + ("su" if _su else "lu") + "_" + key
	return DataLoader.get_dialogue(id).lines[0]


func _result() -> void:
	var c := _hud
	var won: bool = session.outcome == "win"
	var title := "切磋得胜" if won else ("抱拳收招" if _action == "yield" else "惜败一招")
	Ink.wash(c,Rect2(673,207,574,107),Scroll.SEAL if won else Scroll.WOOD)
	Ink.write(c,Vector2(700,279),title,48,Ink.SILK,520)
	var advice := ""
	if _action != "yield":
		if session.countered:
			advice = _line("counter" if won else "near")
		elif not won and session.missed:
			advice = _line("miss")
	if advice != "":
		Ink.write(c,Vector2(468,361),"「" + advice + "」",29,Scroll.INK,984,true)
	var info := GameState.observe_companion(session.companion_id)
	var note := "切磋不扣好感，可再试一场"
	if won:
		note = "已习得" + info.teach_skill_name if info.already_learned else "已胜一场，尚需好感 %d" % maxi(0,info.min_teach_affection-info.affection)
		if info.can_teach.ok and not info.already_learned:
			note = ("回去领悟" if teaching else "已可请教") + info.teach_skill_name
	Ink.write(c,Vector2(306,782),note,32,Scroll.SEAL,1308,true)
	Ink.write(c,Vector2(306,851),"%s    好感 %d / %d" % [info.name,info.affection,info.min_teach_affection],27,Scroll.PINE,1308,true)
	if not (teaching and won):
		Paint.action(c,RETRY,"R    再试一场",false,30)
	Paint.action(c,RETURN,"E    返回",true,30)
