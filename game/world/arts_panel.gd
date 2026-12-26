extends Control
## 两式外功分别出手，内功、身法与佩兵在战前联动。翻卷和预览不写档。
signal closed

const Arts := preload("res://systems/plain_arts.gd")
const Ink := preload("res://ui/ink.gd")
const Scroll := preload("res://ui/scroll.gd")
const Seals := preload("res://ui/art_seals.gd")
const PAGE := Vector2(1620,850)
const PER_PAGE := 8
const LABELS := ["外功一","外功二","内功","轻功"]
const RANKS := ["","一重","二重","三重"]
const RED := Scroll.SEAL
const DARK := Scroll.INK
const PINE := Scroll.PINE
const BROWN := Scroll.UMBER
const LINE := Scroll.RULE

var _page := Control.new()
var _paper := Control.new()
var _slot_buttons: Array[Button] = []
var _art_buttons: Array[Button] = []
var _close_button: Button
var _records: Button
var _reset: Button
var _weapon: Button
var _pairs: Array[Button] = []
var _prev_button: Button
var _next_button: Button
var _slot := 0
var _index := 0
var _offset := 0
var _history := false
var _state: Dictionary = {}
var _build: Dictionary = {}
var _rows: Array[Dictionary] = []
var _preview: Array[Dictionary] = []
var _feedback := ""


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	add_child(_page)
	_page.size = PAGE
	_page.draw.connect(_frame)
	var portrait := Sprite2D.new()
	portrait.texture = preload("res://world/portraits.png")
	portrait.hframes = 3
	portrait.vframes = 3
	portrait.position = Vector2(242,216)
	portrait.scale = Vector2.ONE*0.64
	portrait.texture_filter = TEXTURE_FILTER_LINEAR
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://world/portrait.gdshader")
	portrait.material = ink
	_page.add_child(portrait)
	_page.add_child(_paper)
	_paper.size = PAGE
	_paper.mouse_filter = MOUSE_FILTER_IGNORE
	_paper.draw.connect(_contents)
	for i in 4:
		var slot := _button(Rect2(47,436+i*72,390,65),_select.bind(i))
		slot.draw.connect(_draw_slot.bind(slot,i))
		_slot_buttons.append(slot)
	for i in PER_PAGE:
		var row := _button(Rect2(523,151+i*71,1038,68),_press_row.bind(i))
		row.mouse_entered.connect(_hover_row.bind(i))
		row.draw.connect(_draw_entry.bind(row,i))
		_art_buttons.append(row)
	_weapon = _button(Rect2(48,374,181,47),_cycle_weapon)
	_weapon.draw.connect(_weapon_label)
	for i in 2:
		_pairs.append(_command(Rect2(49+i*204,742,190,54),"",_pair.bind(i)))
	_prev_button = _command(Rect2(680,35,92,58),"上页",_turn_page.bind(-1))
	_next_button = _command(Rect2(862,35,92,58),"下页",_turn_page.bind(1))
	_reset = _command(Rect2(969,35,183,58),"R   随行配招",_automatic)
	_records = _command(Rect2(1167,35,190,58),"Tab   战绩",_switch)
	_close_button = _command(Rect2(1373,35,184,58),"合卷  Esc",close)
	resized.connect(_fit)
	EventBus.state_changed.connect(_on_state)
	_fit()


func _fit() -> void:
	var ratio := minf(1.0,minf(size.x/(PAGE.x+32),size.y/(PAGE.y+32)))
	_page.scale = Vector2.ONE*ratio
	_page.position = ((size-PAGE*ratio)*0.5).round()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#140e08c8"))


func _button(box: Rect2, fn: Callable) -> Button:
	var b := Button.new()
	_page.add_child(b)
	Ink.bare(b)
	b.position = box.position
	b.size = box.size
	b.pressed.connect(fn)
	return b


func _command(box: Rect2, words: String, fn: Callable) -> Button:
	var b := _button(box,fn)
	b.text = words
	b.draw.connect(_draw_command.bind(b))
	return b


func _draw_command(b: Button) -> void:
	var over := not b.disabled and (b.is_hovered() or b.is_pressed())
	if over:
		Ink.wash(b,Rect2(Vector2.ZERO,b.size),RED)
	else:
		b.draw_rect(Rect2(Vector2.ZERO,b.size).grow(-2),LINE,false,2)
	Ink.write(b,Vector2(0,39),b.text,25,LINE if b.disabled else (Scroll.CREAM if over else RED),b.size.x)


func prime_pages(c: Control) -> void:
	for group: String in ["outer","inner","light"]:
		for row in Arts.catalog(group,{}):
			Ink.write(c,Vector2(0,120),row.name,29)
			Ink.write(c,Vector2(0,120),row.source,23,BROWN,-1,true)
			Ink.write(c,Vector2(0,125),row.school,22,PINE,-1,true)
	Ink.write(c,Vector2(0,128),"外功一二内功轻功战绩随行配招",25)
	Ink.write(c,Vector2(0,128),"1234567890 威力 格 回血 群攻 单体 习得",23,DARK,-1,true)
	Ink.write(c,Vector2(0,128),"气血 步数 兵器 门派",24,DARK,-1,true)
	Ink.write(c,Vector2(0,128),"入门 上乘 绝学 一二三重 品质 门派",22,DARK,-1,true)
	Ink.write(c,Vector2(0,128),"上页 下页 拜师 研读",25)


func begin() -> void:
	open()


func open() -> void:
	_history = false
	_slot = 0
	_refresh()
	show()


func close() -> void:
	if visible:
		hide()
		closed.emit()


func _on_state() -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	_state = Arts.snapshot(GameState)
	_build = Arts.resolve(_state,GameState.loadout)
	_select(_slot,_history)


func _select(index: int, history := false) -> void:
	if index < 0 or index >= 4:
		return
	_slot = index
	_history = history
	_records.text = "Tab   配招" if history else "Tab   战绩"
	_reset.visible = not history
	_rows = Arts.catalog(Arts.SLOTS[_slot],_state)
	_index = 0
	_feedback = ""
	_preview.clear()
	for i in _rows.size():
		var row := _rows[i]
		row.action = GameState.art_source(row.id) if not row.known and row.id in Arts.LINEAGE_IDS else ""
		if row.id == _build.loadout[_slot]:
			_index = i
		_preview.append(Arts.resolve(_state,_candidate(row.id)) if row.known else {})
	for i in 4:
		var b := _slot_buttons[i]
		var title: String = _build.arts[i].name if i < 2 else (_build.inner if i == 2 else _build.light)
		b.text = title
		b.queue_redraw()
	_show_rows()


func _show_rows() -> void:
	_offset = _index - _index%PER_PAGE
	_prev_button.visible = not _history and _rows.size() > PER_PAGE
	_next_button.visible = _prev_button.visible
	_prev_button.disabled = _offset == 0
	_next_button.disabled = _offset+PER_PAGE >= _rows.size()
	for i in _art_buttons.size():
		var b := _art_buttons[i]
		b.visible = not _history and i+_offset < _rows.size()
		if b.visible:
			b.text = _rows[_offset+i].name
			b.queue_redraw()
	var carried := Arts.carried_weapons(GameState.inventory)
	_weapon.visible = not _history and (carried.size()>1 or (not carried.is_empty() and GameState.equipment.weapon not in carried))
	_weapon.queue_redraw()
	var choices := Arts.pair_slots(_state)
	for i in _pairs.size():
		var b := _pairs[i]
		b.visible = not _history and i < choices.size() and not choices[i].is_empty()
		if b.visible:
			b.text = ("Z  " if i == 0 else "X  ")+str(choices[i].name)
			b.queue_redraw()
	_page.queue_redraw()
	_paper.queue_redraw()


func _weapon_label() -> void:
	if _build.is_empty():
		return
	var box := Rect2(Vector2.ZERO,_weapon.size).grow(-2)
	if _weapon.is_hovered():
		Ink.wash(_weapon,box,RED)
	else:
		_weapon.draw_rect(box,LINE,false,2)
	Ink.write(_weapon,Vector2(0,32),"B  "+str(_build.weapon)+"  ›",24,Scroll.CREAM if _weapon.is_hovered() else RED,181,true)


func _cycle_weapon() -> void:
	if not visible or _history or GameState.in_combat() or not _weapon.visible:
		return
	var carried := Arts.carried_weapons(GameState.inventory)
	if carried.is_empty():
		return
	var current: String = GameState.equipment.weapon
	var next := carried[(carried.find(current)+1)%carried.size()]
	var old := _index
	var before: Array = _build.arts
	if next != current and GameState.equip_gear(next):
		_hover(old)
		var a: Dictionary = _build.arts[0]
		var b: Dictionary = _build.arts[1]
		_message("%s    %s %d → %d     %s %d → %d"%[_build.weapon,a.name,before[0].power,a.power,b.name,before[1].power,b.power])


func _pair(i: int) -> void:
	if _history or not visible or GameState.in_combat():
		return
	var state := Arts.snapshot(GameState)
	var choices := Arts.pair_slots(state)
	if i<0 or i>=choices.size() or choices[i].is_empty():
		return
	var slots: Array = Arts.resolve(state,GameState.loadout).loadout
	slots[0] = choices[i].action
	slots[1] = choices[i].partner
	if Arts.valid(slots,state):
		GameState.loadout.assign(slots)
		_slot = 0
		EventBus.state_changed.emit()
		_message(_build.pair_note)


func _candidate(id: String) -> Array[String]:
	var slots: Array[String] = _build.loadout.duplicate()
	var previous := slots.find(id)
	if previous >= 0:
		slots[previous] = slots[_slot]
	slots[_slot] = id
	return slots


func _switch() -> void:
	_history = not _history
	_records.text = "Tab   配招" if _history else "Tab   战绩"
	_reset.visible = not _history
	for b in _slot_buttons:
		b.queue_redraw()
	_show_rows()


func _turn_page(delta: int) -> void:
	var target := _offset + delta*PER_PAGE
	if _history or target < 0 or target >= _rows.size():
		return
	_hover(target)


func _hover_row(i: int) -> void:
	_hover(_offset+i)


func _press_row(i: int) -> void:
	_equip(_offset+i)


func _hover(i: int) -> void:
	if _history or i == _index or i >= _rows.size():
		return
	var old := _index
	_index = i
	_feedback = ""
	if i < _offset or i >= _offset+PER_PAGE:
		_show_rows()
		return
	_art_buttons[old-_offset].queue_redraw()
	_art_buttons[i-_offset].queue_redraw()
	_paper.queue_redraw()


func _message(words: String) -> void:
	_feedback = words
	_paper.queue_redraw()


func _equip(index: int) -> void:
	if _history or not visible or index < 0 or index >= _rows.size():
		return
	if GameState.in_combat():
		_message("交手中不可改换武学。")
		return
	_hover(index)
	var row := _rows[index]
	if not row.known and row.action != "":
		# 授艺与配招分两次确认。状态信号可能在 study_art 返回前就刷新整页。
		var reply: String = GameState.study_art(row.id)
		_hover(index)
		_message(reply)
		return
	var slots := _candidate(row.id)
	if not Arts.valid(slots,Arts.snapshot(GameState)):
		_message("尚未习得    ·    "+str(row.name))
		return
	var swapped: bool = row.id in _build.loadout and row.id != _build.loadout[_slot]
	GameState.loadout.assign(slots)
	EventBus.state_changed.emit()
	_message(("两式已互换" if swapped else "已选定"+LABELS[_slot])+"    ·    "+str(row.name))


func _automatic() -> void:
	if not visible or _history or GameState.in_combat():
		return
	GameState.loadout.clear()
	EventBus.state_changed.emit()
	_message("已启用随行配招，随剧情进度更新。")


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		get_viewport().set_input_as_handled()
		_turn_page(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		return
	if not event is InputEventKey or not event.pressed:
		return
	var code: int = event.keycode if event.keycode else event.physical_keycode
	if code in [KEY_F11,KEY_M]:
		return
	get_viewport().set_input_as_handled()
	if event.echo:
		return
	if code in [KEY_ESCAPE,KEY_K,KEY_I]:
		close()
	elif code == KEY_TAB:
		_switch()
	elif code >= KEY_1 and code <= KEY_4:
		_select(code-KEY_1)
	elif code in [KEY_PAGEUP,KEY_PAGEDOWN,KEY_LEFT,KEY_RIGHT]:
		_turn_page(-1 if code in [KEY_LEFT,KEY_PAGEUP] else 1)
	elif code in [KEY_A,KEY_D]:
		_select(posmod(_slot+(-1 if code == KEY_A else 1),4))
	elif _history:
		return
	elif code == KEY_B:
		_cycle_weapon()
	elif code in [KEY_Z,KEY_X]:
		_pair(0 if code == KEY_Z else 1)
	elif code == KEY_R:
		_automatic()
	elif code in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
		_hover(posmod(_index+(-1 if code in [KEY_UP,KEY_W] else 1),_rows.size()))
	elif code in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		_equip(_index)


func _frame() -> void:
	Scroll.frame(_page,Rect2(Vector2.ZERO,PAGE),true)
	Ink.write(_page,Vector2(52,72),"武 学",42,RED)
	Ink.write(_page,Vector2(222,69),GameState.player_name,32,DARK,207)
	_page.draw_line(Vector2(51,92),Vector2(433,92),LINE,2)
	_page.draw_line(Vector2(524,105),Vector2(1559,105),LINE,2)
	_page.draw_line(Vector2(51,732),Vector2(1561,732),LINE,2)
	if _pairs[0].visible or _pairs[1].visible:
		Ink.write(_page,Vector2(63,817),"1–4 选位   ↑↓ 选招   E 装入   ←→ 翻页",21,BROWN,-1,true)
		return
	Ink.write(_page,Vector2(61,778),"1–4  选位    ↑ ↓  选招",24,DARK,-1,true)
	Ink.write(_page,Vector2(61,817),"E  习得或装入    ← →  翻页",24,BROWN,-1,true)


func _contents() -> void:
	if _build.is_empty():
		return
	var c := _paper
	Ink.wash(c,Rect2(37,327,418,98),Color("#f9edcfe2"))
	Ink.write(c,Vector2(63,365),"气血 %d" % _build.hp,26,RED,-1,true)
	Ink.write(c,Vector2(242,365),"移动 %d 格" % _build.steps,26,PINE,-1,true)
	if not _weapon.visible:
		Ink.write(c,Vector2(63,406),"兵器  "+str(_build.weapon),23,BROWN,-1,true)
	Ink.write(c,Vector2(242,406),"心法  "+str(_build.school),23,BROWN,-1,true)
	if _history:
		_results()
		return
	if _rows.size() > PER_PAGE:
		Ink.write(c,Vector2(535,77),LABELS[_slot],38,RED)
		var page_no := floori(float(_offset)/PER_PAGE)+1
		Ink.write(c,Vector2(773,74),"%d / %d" % [page_no,ceili(float(_rows.size())/PER_PAGE)],22,BROWN,88,true)
	else:
		Ink.write(c,Vector2(535,77),LABELS[_slot]+"   ·   武学谱",38,RED)
	Ink.write(c,Vector2(545,139),"招式" if _slot < 2 else LABELS[_slot],22,BROWN,-1,true)
	Ink.write(c,Vector2(757,139),"门派",22,BROWN,-1,true)
	Ink.write(c,Vector2(839,139),"品质  重数",22,BROWN,-1,true)
	Ink.write(c,Vector2(975,139),"配招后的效果" if _slot<2 else "随身效果",22,BROWN,-1,true)
	Ink.write(c,Vector2(1422,139),"状态",22,BROWN,125,true)
	if _rows.size()-_offset <= 6:
		_summary()
	_footer()


func _draw_slot(b: Button, index: int) -> void:
	if _build.is_empty():
		return
	var active := index == _slot and not _history
	var box := Rect2(Vector2.ZERO,b.size)
	if active:
		Ink.wash(b,box,RED)
	elif b.is_hovered():
		Ink.wash(b,box,Color("#b9782721"))
	b.draw_line(Vector2(6,64),Vector2(382,64),LINE)
	Ink.write(b,Vector2(13,42),"%d  %s" % [index+1,LABELS[index]],23,Ink.GOLD if active else BROWN,-1,true)
	Ink.write(b,Vector2(151,44),b.text,29,Ink.SILK if active else DARK)
	if active:
		Ink.diamond(b,Vector2(357,32),7,Ink.GOLD,Ink.SILK)


func _draw_entry(b: Button, local: int) -> void:
	var i := _offset+local
	if i >= _rows.size() or _history:
		return
	var row := _rows[i]
	var focus := i == _index
	var worn: int = _build.loadout.find(row.id)
	if focus:
		Ink.wash(b,Rect2(Vector2.ZERO,b.size),Color("#ae56272d"))
		b.draw_rect(Rect2(0,5,4,58),RED)
	Seals.draw(b,row.seal,Vector2(39,34),49,worn>=0,not row.known)
	Ink.write(b,Vector2(74,44),row.name,29,DARK if row.known else BROWN)
	Ink.write(b,Vector2(234,43),row.school,22,PINE,-1,true)
	var grade_color := RED if row.grade == "绝学" else (PINE if row.grade == "上乘" else BROWN)
	Ink.write(b,Vector2(316,43),row.grade,22,grade_color,-1,true)
	if row.known:
		Ink.write(b,Vector2(375,43),RANKS[row.rank],22,BROWN,-1,true)
	var desc: String = row.source
	if row.known:
		desc = _stats(_preview[i].arts[_slot]) if _slot < 2 else _passive(row)
	elif row.action != "":
		desc = row.action
	Ink.write(b,Vector2(452,43),desc,23,DARK if row.known else (PINE if row.action != "" else BROWN),-1,true)
	var status := "装入" if row.known else "未习得"
	if worn == _slot:
		status = "已装入"
	elif worn >= 0:
		status = "互换"
	elif row.action != "":
		status = "可习得"
	Ink.write(b,Vector2(899,44),status,24,RED if worn >= 0 or row.action != "" else (PINE if row.known else BROWN),125,true)
	b.draw_line(Vector2(12,67),Vector2(1022,67),LINE)


func _stats(art: Dictionary) -> String:
	var info := "威力 %d    %d 格    %s" % [art.power,art.reach,"群攻" if art.area else "单体"]
	if art.heal > 0:
		info += "    回血 %d" % art.heal
	return info


func _passive(row: Dictionary) -> String:
	var perks := PackedStringArray()
	if row.get("move",0):
		perks.append("移动 +%d 格" % row.move)
	if row.get("hp",0):
		perks.append("气血 +%d" % row.hp)
	if row.power > 0:
		var kind: String = {"sword":"刀剑长兵","palm":"拳掌","finger":"指针"}[row.boost]
		perks.append("%s +%d" % [kind,row.power])
	if row.heal > 0:
		perks.append("命中回血 %d" % row.heal)
	return "    ".join(perks)


func _summary() -> void:
	var c := _paper
	var show_preview: bool = _rows[_index].known
	var trial: Dictionary = _preview[_index] if show_preview else _build
	var compact := _rows.size()-_offset >= 5
	var top := 582 if compact else 499
	var y := top+(37 if compact else 51)
	var spacing := 43 if compact else 54
	Ink.wash(c,Rect2(527,top,1027,137 if compact else 192),Color("#97703b1e"))
	Ink.write(c,Vector2(566,y),"配招预览" if show_preview else "当前配招",29,RED)
	Ink.write(c,Vector2(923,y-2),"气血 %d    移动 %d 格" % [trial.hp,trial.steps],25,PINE,-1,true)
	for i in 2:
		var art: Dictionary = trial.arts[i]
		y += spacing
		Ink.write(c,Vector2(569,y),art.name,28,DARK)
		Ink.write(c,Vector2(919,y),_stats(art),24,BROWN,-1,true)


func _footer() -> void:
	var c := _paper
	var row := _rows[_index]
	var text := _feedback
	var source := "随行配招" if GameState.loadout.is_empty() else "手动配招"
	var line := "每升一重，两式命中后各多回 1 点气血。"
	if not row.known:
		line = "习得途径    ·    "+str(row.source) if row.action == "" else str(row.action)+"    ·    习得后可手动装入。"
	elif _slot < 2:
		var art: Dictionary = _preview[_index].arts[_slot]
		line = art.note if art.note != "" else "未触发额外联动"
		if _preview[_index].pair_note != "":
			if text.is_empty():
				text = "联动    ·    "+str(_preview[_index].pair_note)
		elif row.pair_hint != "" and text.is_empty():
			text = "可搭配    ·    "+str(row.pair_hint)
		if art.area:
			line += " · 邻敌半伤"
		if line.length() > 42:
			line = line.replace(" · ","  ").replace(" +","+")
	elif _slot == 2:
		line = "同门外功威力另增 %d 点。心法每升一重，气血上限增加 4 点。" % _build.same_school
	if text.is_empty():
		text = "%s    ·    %s" % [source,row.name]
		if row.known:
			text += "    ·    "+RANKS[row.rank]+("    每升一重威力 +2" if _slot<2 else "")
	Ink.write(c,Vector2(530,778),text,27,RED)
	Ink.write(c,Vector2(530,817),line,23,PINE,-1,true)


func _results() -> void:
	var c := _paper
	Ink.write(c,Vector2(535,77),"江 湖 战 绩",38,RED)
	Ink.write(c,Vector2(584,148),"交手记录",24,BROWN,-1,true)
	Ink.write(c,Vector2(1068,148),"胜",24,PINE,171,true)
	Ink.write(c,Vector2(1293,148),"负",24,RED,171,true)
	var records := Arts.record_names()
	var wins := 0
	var losses := 0
	var i := 0
	for id: String in records:
		var score: Dictionary = GameState.record_book.get(id,{})
		var won := int(score.get("wins",0))
		var lost := int(score.get("losses",0))
		var y := 220+i*82
		Ink.diamond(c,Vector2(553,y-9),7,RED if won else Scroll.CREAM,Scroll.BRASS)
		Ink.write(c,Vector2(586,y),records[id],30,DARK)
		Ink.write(c,Vector2(1068,y),str(won),29,PINE,171,true)
		Ink.write(c,Vector2(1293,y),str(lost),29,RED,171,true)
		c.draw_line(Vector2(536,y+27),Vector2(1537,y+27),LINE)
		wins += won
		losses += lost
		i += 1
	Ink.write(c,Vector2(530,778),"合计   %d 胜    %d 负" % [wins,losses],29,RED)
	Ink.write(c,Vector2(530,817),"会武取胜可习易筋经" if not GameState.record_book.get("sect",{}).get("wins",0) else "会武已胜，可在内功中选用易筋经",24,PINE,-1,true)
