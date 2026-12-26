extends Control
## 雁回渡战前拆招。上层只接收是否托管，学招、奖励和一次性标记均不在这里写入。
signal finished(automate: bool)

const Training := preload("res://systems/companion_training.gd")
const Combat := preload("res://combat/combat_math.gd")
const Paint := preload("res://world/wudang_paint.gd")
const Ink := Paint.Ink
const Sword := preload("res://world/sword_ink.gd")
const Staff := preload("res://world/counter_ink.gd")
const Ward := preload("res://world/sect_ink.gd")
const RIVER := preload("res://world/night_ferry.png")
const DOCK := preload("res://world/road_scenes.png")
const SIZE := Vector2(1920, 1080)
const PRESS := Rect2(1304, 861, 506, 130)
const SKIP := Rect2(1645, 22, 208, 64)
const GOLD_TILE := Rect2(685, 611, 271, 124)
const HERE := Vector2(530, 679)
const NEAR := Vector2(822, 679)
const OTHER := Vector2(1098, 679)
const CHEST := Vector2(0, 149)
const SHADE := Color("#11141af0")
const GOLD := Paint.GOLD
const SILK := Paint.SILK
const JADE := Paint.JADE
const CRIMSON := Color("#fa9c79")
const KEY_ORDER := [KEY_D, KEY_1, KEY_4, KEY_3, KEY_1]
const ACTIONS := ["move", "attack", "guard", "skill_koumen", "attack"]
const BUTTONS := ["D　贴近", "1　普攻", "4　守势", "3　叩门", "1　追击"]
const SEALS := ["move", "basic", "skill_tingchaojue", "skill_koumen", "basic"]
const TITLE := ["先走近一步", "普攻削架", "守势卸劲", "叩门破架", "趁隙出手"]
const LIFETIME := [1.25, 2.35, 2.20, 2.32, 2.35]
const HIT := 0.46
const RESPONSE := 1.28
const READ := 4.2
const VOICES := {
	"step": [preload("res://audio/flight33/land.wav"), -11.0],
	"pull": [preload("res://audio/combat/blade_draw_a.wav"), -9.5],
	"slice": [preload("res://audio/combat/blade_hit_a.wav"), -8.0],
	"palm": [preload("res://audio/combat/palm_cast.wav"), -9.0],
	"break": [preload("res://audio/combat/guard_break.wav"), -8.0],
	"staff": [preload("res://audio/flight33/staff_whoosh.wav"), -7.5],
	"hit": [preload("res://audio/combat/thrust_hit_b.wav"), -8.0],
	"ward": [preload("res://audio/combat/guard.wav"), -8.0]
}
var step := 0
var busy := false
var elapsed := 0.0
var _clock := 0.0
var _stage := Control.new()
var _session: Dictionary = {}
var _next: Dictionary = {}
var _voices: Array[int] = []
var _marked := false
var _tip := ""
var _note := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.size = SIZE
	_stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_stage.draw.connect(_paint)
	resized.connect(_fit)
	_fit()
	hide()
	set_process(false)
	set_process_input(false)


func _fit() -> void:
	_stage.scale = Vector2.ONE * minf(size.x / SIZE.x, size.y / SIZE.y)
	_stage.position = (size - SIZE * _stage.scale) * 0.5
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#10131a"))


func begin() -> void:
	_quiet()
	_clock = 0.0
	# 独立试手，用日后还枪的陆铮练影演示切磋；不把这份样例送回角色。
	var demo := {"quest_stage": "battle_won", "flags": {"q_spear_done": true},
		"learned_skills": ["skill_boyu", "skill_koumen"]}
	var start := Training.start_spar("ally_lu", demo, {}, DataLoader.martial_arts)
	show()
	set_process(true)
	set_process_input(true)
	if not start.ok:
		_leave(false)
		return
	_session = start.session
	_prompt(0)


func _prompt(index: int) -> void:
	_marked = false
	step = index
	busy = false
	elapsed = 0.0
	_note = ""
	_next = {}
	if step > 0 and step < ACTIONS.size():
		var result := Training.step_spar(_session, ACTIONS[step], DataLoader.martial_arts)
		if not result.ok:
			_leave(false)
			return
		_next = result.session
	match step:
		0:
			_tip = "点金格走到练影身前。渡口每手可移动一次，走完还能出招。"
			_note = "实战按方向键选格，E 确认。练习不消耗气血，不计胜负。"
		1:
			_tip = "红条是气血，金条是架势。用普攻削掉对手 %d 点架势。" % _lost("opponent", "posture")
			_note = "请教切磋中，双方各出一招。留意他还手后，你的两条读数。"
		2:
			var intent := Training._opponent_intent("ally_lu", int(_session.round),
					int(_session.opponent.hp), int(_session.opponent.max_hp), DataLoader.martial_arts)
			var raw := Combat.damage(intent.damage, 1, _session.player.defense, "front",
					_session.opponent.element, _session.player.element)
			_tip = "横江拦要来了！守势先回架，再把这招的气血伤害从 %d 降到 %d。" % [raw, _lost("player", "hp")]
			_note = "渡口也能按 4 守势。收招防住下一击，受到约三成半伤害。"
		3:
			_tip = "你卸开重招，他露出了背门。叩门削架 %d，正好打散余下的架势。" % int(DataLoader.martial_arts.skill_koumen.posture)
			_note = "看金条归零。切磋对手要停一手调息，这次不能还击。"
		4:
			_tip = "他刚才只顾调息，没能还击。趁你先出手，再攻一剑！"
			_note = "切磋会回架。渡口的敌人一旦破架就退场，直接换下一个目标。"
		_:
			var slot := GameState.equipped_arts.find("skill_koumen")
			var alternative := "或 %d 选叩门" % (slot + 2) if slot >= 0 else ""
			_tip = "点金格移动，按 1 选普攻%s，再点敌人。" % alternative
			_note = "Tab 换目标，E 出手。4 守势，空格待机，R 自动。"
	_stage.queue_redraw()


func _lost(who: String, stat: String) -> int:
	return int(_session[who][stat]) - int(_next[who][stat])


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var key := 0
	var click := false
	var pos := Vector2.ZERO
	if event is InputEventKey:
		key = event.keycode if event.keycode else event.physical_keycode
		if key in [KEY_M, KEY_F11]:
			return
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		click = event is InputEventScreenTouch or event.button_index == MOUSE_BUTTON_LEFT
		pos = _stage.get_global_transform_with_canvas().affine_inverse() * event.position
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if key in [KEY_F, KEY_ESCAPE] or (click and SKIP.has_point(pos)):
		_leave(false)
	elif not busy and step < KEY_ORDER.size() and elapsed >= 0.28:
		var pointed := click and (PRESS.has_point(pos) or (step == 0 and GOLD_TILE.has_point(pos)))
		if step == 0 and key in [KEY_D, KEY_RIGHT]:
			_marked = true
			_tip = "金格已选中。按 E 确认走位，走完还能出招。"
			_stage.queue_redraw()
			return
		if (step == 0 and _marked and key in [KEY_E,KEY_ENTER,KEY_KP_ENTER]) or (step > 0 and key == KEY_ORDER[step]) or pointed:
			busy = true
			elapsed = 0.0
			_stage.queue_redraw()


func _leave(automate: bool) -> void:
	if not visible:
		return
	hide()
	set_process(false)
	set_process_input(false)
	_quiet()
	finished.emit(automate)


func _quiet() -> void:
	for voice: int in _voices:
		BattleAudio.stop_cue(voice)
	_voices.clear()


func _exit_tree() -> void:
	_quiet()


func _cue(id: String) -> void:
	_voices.append(BattleAudio.cue(VOICES[id][0], 1.0, VOICES[id][1]))


func _process(delta: float) -> void:
	_clock += delta
	var previous := elapsed
	elapsed += delta
	if step == ACTIONS.size():
		if elapsed >= READ:
			_leave(false)
			return
	elif busy:
		if step == 0:
			if previous < 0.72 and elapsed >= 0.72:
				_cue("step")
		else:
			if step != 2:
				if previous < HIT - 0.105 and elapsed >= HIT - 0.105 and elapsed < HIT:
					_cue("palm" if step == 3 else "pull")
				if previous < HIT and elapsed >= HIT:
					_cue("break" if step == 3 else "slice")
			if step in [1, 2, 4]:
				if previous < RESPONSE - 0.12 and elapsed >= RESPONSE - 0.12 and elapsed < RESPONSE:
					_cue("staff")
				if previous < RESPONSE and elapsed >= RESPONSE:
					_cue("ward" if step == 2 else "hit")
		if elapsed >= LIFETIME[step]:
			if step > 0:
				_session = _next
			_prompt(step + 1)
	_stage.queue_redraw()


func _paint() -> void:
	if _session.is_empty():
		return
	_stage.draw_texture_rect(RIVER, Rect2(Vector2.ZERO, SIZE), false, Color("#c2d1e4"))
	_stage.draw_texture_rect_region(DOCK, Rect2(0, 565, 1920, 275), Rect2(838, 857, 831, 80), Color("#b1c4de"))
	_stage.draw_line(Vector2(0, 566), Vector2(1920, 566), Color("#d6a06b"), 4)
	var drops := PackedVector2Array()
	for i: int in 58:
		var at := Vector2(fposmod(i * 173 - _clock * 62, 1920), fmod(i * 47 + _clock * 518, 775))
		drops.append(at)
		drops.append(at + Vector2(-2, 13))
	_stage.draw_multiline(drops, Color("#c8dfff50"), 2)
	_floor()
	_fighters()
	_hud()


func _floor() -> void:
	for i: int in range(-1, 4):
		var cell := GOLD_TILE
		cell.position.x += i * 280
		var focus := step == 0 and i == 0
		var fill := Color(GOLD, 0.32 + 0.12 * sin(_clock * 5)) if focus else Color("#12253669")
		_stage.draw_rect(cell, fill)
		_stage.draw_rect(cell, GOLD if focus else Color("#d1bda972"), false, 4 if focus else 2)
		if focus and not busy:
			Ink.write(_stage, cell.position + Vector2(0, 79), "点此贴近", 33, SILK, cell.size.x, false, 6)


func _fighters() -> void:
	var t := elapsed if busy else -1.0
	var walk := smoothstep(0.04, 0.72, t) if step == 0 else 1.0
	var hero := HERE.lerp(NEAR, walk)
	var foe := OTHER
	var h_pose := "walk" if walk > 0 and walk < 1 else "idle"
	var frame := 12
	var lean := 0.0
	var strike := t - HIT
	var reply := t - RESPONSE
	var attacking := busy and step in [1, 3, 4]
	var counter := busy and step in [1, 2, 4]
	var exposed := (step == 2 and reply > 0.22) or (step == 3 and strike < 1.10)
	if attacking:
		var advance := smoothstep(-0.36, -0.02, strike) - smoothstep(0.12, 0.47, strike)
		hero += Vector2((162 if step == 3 else 137) * advance, -8 * sin(advance * PI))
		if strike < -0.16:
			h_pose = "block"
		elif strike < 0.12:
			h_pose = "palm" if step == 3 else "attack"
		elif strike < 0.37:
			h_pose = "block" if step == 3 else "cut"
		var away := smoothstep(0, 0.11, strike) - smoothstep(0.26, 0.56, strike)
		foe.x += 42 * away
		lean = away * 0.27
		if step == 3:
			lean += 0.38 * (smoothstep(0.19, 0.48, strike) - smoothstep(0.98, 1.42, strike))
	if counter:
		var lunge := smoothstep(-0.41, -0.03, reply) - smoothstep(0.12, 0.54, reply)
		foe.x -= 91 * lunge
		if reply > -0.20 and reply < 0.18:
			frame = 51
		elif reply > -0.52 and reply < -0.20:
			frame = 50
		var rock := smoothstep(0, 0.12, reply) - smoothstep(0.24, 0.52, reply)
		hero.x -= rock * (16 if step == 2 else 46)
		if step == 2 and reply < 0.31:
			h_pose = "guard"
		elif rock > 0:
			h_pose = "block"
	if h_pose == "palm":
		# 第三格取伸臂与掌缘，裁掉递帖用的信封。
		_stage.draw_set_transform(hero, 0, Vector2(1, 0.19))
		_stage.draw_circle(Vector2.ZERO, 86, Color("#0b111a86"))
		_stage.draw_set_transform(hero.round(), 0, Vector2.ONE * 4.08)
		_stage.draw_texture_rect_region(Paint.HERO, Rect2(-64, -76, 87, 80), Rect2(384, 0, 87, 80))
		_stage.draw_set_transform(Vector2.ZERO)
	else:
		Paint.actor(_stage, "hero", hero, _clock, false, h_pose, 4.08)
	_stage.draw_set_transform(foe, 0, Vector2(1, 0.2))
	_stage.draw_circle(Vector2.ZERO, 87, Color("#0b111a86"))
	_stage.draw_set_transform(foe.round(), lean, Vector2(3.9 if exposed else -3.9, 3.9))
	var breath := 1.0 + 0.009 * sin(3.6 * _clock)
	_stage.draw_texture_rect_region(Paint.HERO, Rect2(-64, -76 * breath, 128, 80 * breath),
			Rect2((frame % 8) * 128, (frame >> 3) * 80, 128, 80), Color("#dce3f2"))
	_stage.draw_set_transform(Vector2.ZERO)
	if attacking:
		Sword.cut(_stage, ACTIONS[step], hero - CHEST, foe - CHEST, strike, step == 3)
		_float(OTHER, strike, "背击破架" if step == 3 else "普攻",
				_lost("opponent", "hp"), int(_session.opponent.posture) if step == 3 else _lost("opponent", "posture"))
	if counter:
		Staff.jab(_stage, foe - CHEST, hero - CHEST, reply, step == 2)
		if step == 2:
			Ward.cast(_stage, "ward", foe - CHEST, hero - CHEST, reply)
			_float(NEAR, t - 0.16, "守势", 0, -Training.GUARD_POSTURE_RECOVER)
		var loss := _lost("player", "posture") + (Training.GUARD_POSTURE_RECOVER if step == 2 else 0)
		_float(NEAR, reply, "卸劲" if step == 2 else "还击", _lost("player", "hp"), loss)


func _float(foot: Vector2, t: float, move: String, hp: int, posture: int) -> void:
	if t < 0 or t > 1.0:
		return
	var p := foot + Vector2(-248, -341 - 44 * smoothstep(0, 0.64, t))
	var opacity := 1.0 - smoothstep(0.67, 1.0, t)
	var tint := JADE if move in ["守势", "卸劲"] else CRIMSON
	var words := "%s   −%d 气血" % [move, hp] if hp else move
	Ink.write(_stage, p, words, 38, Color(tint, opacity), 496, false, 6)
	var msg := "架势  %s%d" % ["+" if posture < 0 else "−", absi(posture)]
	Ink.write(_stage, p + Vector2(0, 42), msg, 31, Color(GOLD, opacity), 496, true, 5)


func _hud() -> void:
	_stage.draw_rect(Rect2(0, 0, 1920, 96), SHADE)
	Ink.write(_stage, Vector2(65, 64), "雁回渡  ·  初次拆招", 38, GOLD)
	Ink.write(_stage, Vector2(647, 60), "请教预演   /   不计胜负" if step < 5 else "渡口实战", 28, SILK, 626, true)
	Paint.action(_stage, SKIP, "F   略过" if step < 5 else "F   入战", false, 26)

	_bars(true, Vector2(76, 131))
	_bars(false, Vector2(1276, 131))
	_stage.draw_rect(Rect2(0, 809, 1920, 271), Color("#201a17fb"))
	Ink.rule(_stage, Vector2(62, 818), 1770)
	var over := step >= ACTIONS.size()
	var title: String = "渡口实战" if over else TITLE[step]
	var count := "收招" if over else "%d / %d" % [step + 1, ACTIONS.size()]
	Ink.write(_stage, Vector2(80, 900), count, 33, JADE, 135, true)
	Ink.write(_stage, Vector2(247, 901), title, 43, GOLD)
	Ink.write(_stage, Vector2(89, 968), _tip, 33, SILK, -1, true)
	Ink.write(_stage, Vector2(89, 1027), _note, 28, GOLD, -1, true)
	if over:
		Ink.write(_stage, Vector2(PRESS.position.x, 939), "收招入战", 35, GOLD, PRESS.size.x)
		_stage.draw_rect(Rect2(PRESS.position.x, 981, PRESS.size.x * (1.0 - elapsed / READ), 4), JADE)
	else:
		if not busy:
			_stage.draw_rect(PRESS.grow(6 + 3 * sin(_clock * 5)), Color(GOLD, 0.54), false, 3)
		var command: String = TITLE[step] if busy else ("E　确认" if _marked else BUTTONS[step])
		var ready_now := not busy and elapsed >= 0.28
		Paint.action(_stage, PRESS, command, ready_now, 39, SEALS[step], not ready_now)


func _bars(player: bool, p: Vector2) -> void:
	var who := "player" if player else "opponent"
	var row: Dictionary = _session[who]
	var hp := int(row.hp)
	var posture := int(row.posture)
	if busy and step != 0:
		if player:
			if step == 2 and elapsed >= 0.16:
				posture = mini(row.max_posture, posture + Training.GUARD_POSTURE_RECOVER)
			if step in [1, 2, 4] and elapsed >= RESPONSE:
				hp = int(_next.player.hp)
				posture = int(_next.player.posture)
		elif elapsed >= HIT:
			hp = int(_next.opponent.hp)
			posture = 0 if step == 3 and elapsed < HIT + 1.10 else int(_next.opponent.posture)
	_stage.draw_rect(Rect2(p, Vector2(568, 149)), Color("#0b111bdb"))
	Ink.write(_stage, p + Vector2(20, 38), "沈清尘" if player else "陆铮  ·  练影", 30, SILK)
	if not player and busy and step == 3 and elapsed >= HIT:
		Ink.write(_stage, p + Vector2(313, 38), "破架  ·  停手" if not posture else "调息回架", 27, GOLD, 231)
	elif not player and step == 3:
		Ink.write(_stage, p + Vector2(313, 38), "背门已露", 27, GOLD, 231)
	_bar(p + Vector2(18, 80), "气血", hp, row.max_hp, CRIMSON)
	_bar(p + Vector2(18, 125), "架势", posture, row.max_posture, GOLD)


func _bar(p: Vector2, title: String, value: int, maximum: int, tint: Color) -> void:
	Ink.write(_stage, p, title, 25, SILK, -1, true)
	var base := Rect2(p + Vector2(72, -19), Vector2(308, 18))
	_stage.draw_rect(base, Color("#433e40"))
	base.size.x *= clampf(float(value) / maximum, 0, 1)
	_stage.draw_rect(base, tint)
	Ink.write(_stage, p + Vector2(390, 0), "%d / %d" % [value, maximum], 25, tint, 147, true)
