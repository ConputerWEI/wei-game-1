extends PanelContainer
## 标题、城镇和战场的输入归主场景。此处只操作两格招式和说明页。
signal closed

const Ink := preload("res://ui/ink.gd")
const Arts := preload("res://systems/martial_loadout.gd")
const Flight := preload("res://systems/footwork.gd")
const Wudang := preload("res://systems/wudang_case.gd")
const PAGE := Vector2(1510, 850)
const SLOTS := ["第一式", "第二式"]
const Scroll := preload("res://ui/scroll.gd")
const Seals := preload("res://ui/art_seals.gd")
const GOLD := Scroll.SEAL
const PAPER := Scroll.INK
const JADE := Scroll.PINE
const MUTED := Scroll.UMBER
const RULE := Scroll.RULE

var _page := Control.new()
var _details := Control.new()
var _catalog_state: Array = []
var _road_state: Array = []
var _focus_order: Array[Button] = []
var _other_arts: Array[Dictionary] = []
var _shown_slot := -1
var _serif := WuxiaTheme.serif_font()
var _slot_buttons: Array[Button] = []
var _art_buttons: Array[Button] = []
var _other_rows: Array[Control] = []
var _active_arts: Array[Dictionary] = []
var _other_ids: Array[String] = []
var _lesson := preload("res://world/lesson_book.gd").new()
var _practice: Button
var _road: Button
var _guard: Control
var _section: Label
var _section_tip: Label
var _close_button: Button
var _instruction: Label
var _feedback: Label
var _footwork: Label
var _slot: int = 0


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = WuxiaTheme.create_theme()
	var shade := StyleBoxFlat.new()
	shade.bg_color = Color("#140e08c8")
	add_theme_stylebox_override("panel", shade)
	var center := CenterContainer.new()
	add_child(center)
	_page.custom_minimum_size = PAGE
	_page.draw.connect(_paint_page)
	_details.mouse_filter = MOUSE_FILTER_IGNORE
	_details.size = PAGE
	_page.add_child(_details)
	_details.draw.connect(_paint_details)
	center.add_child(_page)
	center.add_child(_lesson)
	_lesson.return_to_book.connect(_return_to_book)
	_lesson.leave.connect(close)
	_build_slots()
	_heading("招式谱", Rect2(530, 32, 150, 62))
	_instruction = _label(_page, Rect2(684, 39, 391, 54), 23, MUTED)
	_practice = _button(Rect2(1078,36,202,56),24)
	_practice.text = "木人试招   T"
	_practice.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_practice.pressed.connect(practice)
	_close_button = _button(Rect2(1298, 36, 155, 56), 23)
	_close_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_close_button.text = "合卷  Esc"
	_close_button.pressed.connect(close)
	for id: String in Arts.MODES:
		if Arts.MODES[id] == "slot":
			_build_art(_art_buttons.size())
		else:
			_build_other(_other_rows.size())
	# 半响钟独立出手，不能装进两格主动招式。
	_build_other(_other_rows.size())
	_guard = _other_rows.back()
	_section = _heading("其余武学", Rect2(530, 451, 200, 56))
	_section_tip = _label(_page, Rect2(721, 456, 515, 50), 23, MUTED)
	_road = _button(Rect2(1240,453,214,54),24)
	_road.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_road.toggle_mode = true
	_road.pressed.connect(_refresh)
	_feedback = _label(_page, Rect2(61, 754, 686, 54), 24, JADE)
	_footwork = _label(_page, Rect2(755, 754, 467, 54), 22, GOLD)
	_footwork.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footwork.mouse_filter = Control.MOUSE_FILTER_PASS
	var notice := _label(_page, Rect2(1234, 754, 216, 54), 22, MUTED)
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	notice.text = "战斗中不可换招"
	EventBus.state_changed.connect(_state_changed)
	_select(0)


func prime_pages(c: Control) -> void:
	# 取真实控件的字体覆盖和字号。只借用标题下方已有的预热画布，不改可见性和焦点。
	for item in _page.get_children():
		_prime_label(c,item)
		for child in item.get_children():
			_prime_label(c,child)
	Ink.write(c,Vector2.ZERO,"护送 半响钟 飞掠 12345678 贴身卸力，前两拨震退，末拨反震削架。每战一次",22,Ink.GOLD,-1,true)
	Ink.write(c,Vector2.ZERO,"青溪留评 初识 得法 纯熟 钟楼末拨须破架或击倒",23,Ink.GOLD,-1,true)
	Ink.write(c,Vector2.ZERO,"行路心得 · 123",24)
	Ink.write(c,Vector2.ZERO,"归帆",31)


func _prime_label(c: Control, item: Node) -> void:
	if item is Label or item is Button:
		var control := item as Control
		var words: String = item.get("text")
		if not words.is_empty():
			c.draw_string(control.get_theme_font("font"),Vector2(0,149),words,HORIZONTAL_ALIGNMENT_LEFT,-1,control.get_theme_font_size("font_size"))


func _state_changed() -> void:
	if visible and _page.visible:
		_refresh()
	elif not GameState.in_combat() and not visible:
		# 习得和结算在场内发生，先同步卷内条目，开卷只处理焦点。
		_refresh()


func _build_slots() -> void:
	_heading("武 学", Rect2(61, 32, 165, 62))
	var hero := _label(_page, Rect2(232, 38, 196, 55), 27, PAPER)
	hero.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hero.text = GameState.player_name
	var portrait := Sprite2D.new()
	portrait.texture = preload("res://world/portraits.png")
	portrait.hframes = 3
	portrait.vframes = 3
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.position = Vector2(247, 278)
	portrait.scale = Vector2.ONE * 0.87
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://world/portrait.gdshader")
	portrait.material = ink
	_page.add_child(portrait)
	_heading("随身招式", Rect2(58, 447, 204, 58))
	_label(_page, Rect2(300, 455, 146, 46), 22, MUTED).text = "点选位置"
	for index: int in range(Arts.SLOT_COUNT):
		var button := _button(Rect2(56, 523 + index * 103, 380, 86), 29)
		_add_seal(button, index, true)
		button.toggle_mode = true
		button.pressed.connect(_select.bind(index))
		_slot_buttons.append(button)
		var state := _label(button, Rect2(310, 0, 60, 86), 22, Scroll.CREAM)
		state.name = "State"


func _build_art(index: int) -> void:
	var button := _button(Rect2(530, 114 + index * 108, 924, 96), 31)
	_add_seal(button, index, false)
	button.pressed.connect(_equip.bind(index))
	_art_buttons.append(button)
	_label(button, Rect2(153, 0, 60, 96), 22, MUTED).name = "Category"
	_label(button, Rect2(218, 6, 549, 42), 23, GOLD).name = "Stats"
	_label(button, Rect2(218, 47, 549, 40), 22, MUTED).name = "Usage"
	var state := _label(button, Rect2(771, 0, 125, 96), 24, JADE)
	state.name = "State"
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _add_seal(button: Button, index: int, slot: bool) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.get_theme_stylebox(state).content_margin_left = 78
	button.draw.connect(_paint_seal.bind(button, index, slot))


func _paint_seal(button: Button, index: int, slot: bool) -> void:
	var center := Vector2(39, button.size.y * 0.5)
	if slot:
		if index < GameState.equipped_arts.size():
			Seals.draw(button, GameState.equipped_arts[index], center, 54, index == _slot)
	elif index < _active_arts.size():
		var row := _active_arts[index]
		Seals.draw(button, row.id, center, 56, row.slot == _slot, not row.learned)


func _build_other(index: int) -> void:
	var row := Control.new()
	_page.add_child(row)
	row.position = Vector2(532, 515 + index * 67)
	row.size = Vector2(918, 66)
	_other_rows.append(row)
	_label(row, Rect2(56, 0, 92, 66), 26, PAPER).name = "Title"
	_label(row, Rect2(154, 0, 118, 66), 22, JADE).name = "State"
	_label(row, Rect2(278, 0, 640, 66), 22, MUTED).name = "Usage"


func open() -> void:
	_page.show()
	_road.set_pressed_no_signal(false)
	_select(0)
	show()
	_slot_buttons[0].grab_focus()


func _focus_links() -> void:
	# Tab 只遍历卷内可操作的控件，避免焦点落到遮罩后方。
	var order: Array[Button] = _slot_buttons.duplicate()
	for button: Button in _art_buttons:
		if button.visible and not button.disabled:
			order.append(button)
	if _road.visible:
		order.append(_road)
	if not _practice.disabled:
		order.append(_practice)
	order.append(_close_button)
	if _focus_order == order:
		return
	_focus_order = order
	for i: int in range(order.size()):
		order[i].focus_previous = order[i].get_path_to(order[i - 1])
		order[i].focus_next = order[i].get_path_to(order[(i + 1) % order.size()])


func practice() -> void:
	if visible and not GameState.in_combat() and not _lesson.visible:
		_page.hide()
		_lesson.begin(GameState.current_map == "posthouse" and GameState.chapter.get("stage") == "plan")


func _return_to_book() -> void:
	_lesson.end()
	_page.show()
	_select(_slot)
	_slot_buttons[_slot].grab_focus()


func close() -> void:
	if visible:
		_lesson.end()
		hide()
		closed.emit()


func _select(index: int) -> void:
	_slot = index
	_refresh()
	_feedback.text = "可在战斗结束后调整随身招式。" if GameState.in_combat() else "先选左侧位置，再点右侧招式。选择「互换」可对调两式。"


func _equip(index: int) -> void:
	if not visible or index >= _active_arts.size() or _art_buttons[index].disabled:
		return
	var row := _active_arts[index]
	if row.slot == _slot:
		_feedback.text = "%s已装备「%s」。" % [SLOTS[_slot], row.name]
	elif GameState.equip_art(_slot, row.id):
		_feedback.text = "两式已互换，%s为「%s」。" % [SLOTS[_slot], row.name] if row.slot >= 0 else "%s已换为「%s」。" % [SLOTS[_slot], row.name]
	else:
		_feedback.text = "暂时无法换招，原有招式已保留。"
	_refresh()


func _refresh() -> void:
	var locked := GameState.in_combat()
	var done: bool = GameState.chapter.get("finished",false)
	# 读档和换招都会原地改数组。只保留值的快照，留评次数也要随胜场更新。
	var state := [locked,done,GameState.learned_skills.duplicate(),GameState.equipped_arts.duplicate(),
		GameState.study_count("skill_boyu"),GameState.study_count("skill_koumen"),
		GameState.study_count("skill_guifan"),DataLoader.martial_arts.hash()]
	var changed := state != _catalog_state
	if changed:
		_catalog_state = state
		_catalog(locked)
	if changed or _shown_slot != _slot:
		_shown_slot = _slot
		_selection(locked,done)
	elif not _slot_buttons[_slot].button_pressed:
		_slot_buttons[_slot].set_pressed_no_signal(true)
	if GameState.road_memories.is_empty():
		_road.set_pressed_no_signal(false)
	var road := [_road.button_pressed,GameState.road_memories.duplicate()]
	if changed or road != _road_state:
		_road_state = road
		_lower_page()
		_focus_links()


func _catalog(locked: bool) -> void:
	var movement := PackedStringArray()
	for skill_id: String in ["skill_zheyan", "skill_zhiyan"]:
		if skill_id in GameState.learned_skills and DataLoader.martial_arts.has(skill_id):
			movement.append(DataLoader.martial_arts[skill_id].name)
	_footwork.visible = not movement.is_empty()
	var tooltip := "两门轻功同时习得时，移动加成不叠加。"
	if "skill_zheyan" in GameState.learned_skills:
		var reach := Flight.radius("skill_zhiyan" in GameState.learned_skills)
		_footwork.text = "Q 折檐步 · 飞掠 %d 格　移动 +1" % reach
		tooltip += "\n钟楼每拨可越人越桩一次，先按 Q 再点空格。纸燕翻墙额外增加一格飞掠距离。"
	else:
		_footwork.text = "轻功　%s · 移动 +1" % " / ".join(movement)
	_footwork.tooltip_text = tooltip
	_practice.disabled = locked
	for i: int in range(_slot_buttons.size()):
		var slot := _slot_buttons[i]
		var id := GameState.equipped_arts[i] if i < GameState.equipped_arts.size() else ""
		var info: Dictionary = DataLoader.martial_arts.get(id, {})
		slot.text = "%d　%s　%s" % [i+2, SLOTS[i], info.get("name", "未装")]
	_active_arts.clear()
	_other_arts.clear()
	_other_ids.clear()
	for row: Dictionary in Arts.catalog(GameState.learned_skills, GameState.equipped_arts, DataLoader.martial_arts):
		if row.mode == "slot":
			_active_arts.append(row)
			_show_art(_art_buttons[_active_arts.size() - 1], row, locked)
		else:
			_other_arts.append(row)
			_other_ids.append(row.id)
	for i: int in range(_art_buttons.size()):
		_art_buttons[i].visible = i < _active_arts.size()


func _selection(locked: bool, done: bool) -> void:
	if locked:
		_instruction.text = "战斗中仅可查看"
	else:
		_instruction.text = "钟楼末拨须破架或击倒" if done else "点选招式装入%s" % SLOTS[_slot]
	for i in _slot_buttons.size():
		var slot := _slot_buttons[i]
		slot.set_pressed_no_signal(i == _slot)
		slot.queue_redraw()
		(slot.get_node("State") as Label).text = "选中" if i == _slot else ""
	for i in _active_arts.size():
		var row := _active_arts[i]
		var text := "装入"
		if not row.learned:
			text = "尚未习得"
		elif row.slot == _slot:
			text = "已装入"
		elif row.slot >= 0:
			text = SLOTS[row.slot] if locked else "互换"
		elif locked:
			text = "未装入"
		var button := _art_buttons[i]
		(button.get_node("State") as Label).text = text
		button.queue_redraw()


func _lower_page() -> void:
	_road.visible = not GameState.road_memories.is_empty()
	_road.text = "其余武学" if _road.button_pressed else "行路心得 · %d" % GameState.road_memories.size()
	if _road.visible and _road.button_pressed:
		_show_road(GameState.road_memories)
	else:
		_section.text = "其余武学"
		_section_tip.text = "习得后即可使用，不占招式位"
		for i in range(_other_rows.size()-1):
			_other_rows[i].visible = i < _other_arts.size()
			if i < _other_arts.size():
				_show_other(_other_rows[i],_other_arts[i])
		_guard.visible = Wudang.ART in GameState.learned_skills
		if _guard.visible:
			(_guard.get_node("Title") as Label).text = "半响钟"
			(_guard.get_node("State") as Label).text = "防守式"
			(_guard.get_node("Usage") as Label).text = "再战按 4 贴身卸力，前两拨震退，末拨反震削架。每战一次"
	var step := 52 if _guard.visible else 67
	for i: int in _other_rows.size():
		var line := _other_rows[i]
		(line.get_node("Title") as Label).position.x = 0 if _road.button_pressed else 56
		line.position.y = 515 + i * step
		line.size.y = step-1
		for child: Control in line.get_children():
			child.size.y = line.size.y
	_details.queue_redraw()


func _show_road(memories: Dictionary) -> void:
	_section.text = "行路心得"
	_section_tip.text = "初次领悟所得修为，可用于点通经脉"
	var entries: Array[Array] = []
	if memories.has("reed"):
		entries.append(["芦花汀","修为 +1","观绳　活结留有余地，听钟岭上能早一步接槌。"])
	if memories.has("wick"):
		entries.append(["留灯祠","修为 +1","察风　灯芯先觉风动，能早些看准时机接槌。"])
	match memories.get("bell",""):
		"quiet":
			entries.append(["听钟岭","修为 +2","接生婆过了渡。武当守钟时，每拨多一回合。"])
		"rung":
			entries.append(["听钟岭","修为 +2","樵夫背娘下山。武当截信时限多一手，仍须拦住放鸽人。"])
	for i: int in _other_rows.size():
		var line := _other_rows[i]
		line.visible = i < entries.size()
		if not line.visible:
			continue
		(line.get_node("Title") as Label).text = entries[i][0]
		var state := line.get_node("State") as Label
		state.text = entries[i][1]
		state.add_theme_color_override("font_color",GOLD)
		(line.get_node("Usage") as Label).text = entries[i][2]


func _show_art(button: Button, row: Dictionary, locked: bool) -> void:
	button.disabled = locked or not row.equippable
	button.text = row.name
	(button.get_node("Category") as Label).text = row.category
	var stats := button.get_node("Stats") as Label
	var tip: String = row.usage if row.learned else row.source
	if row.learned:
		var rank := GameState.study_rank(row.id)
		var label: String = ["","初识","得法","纯熟"][rank]
		var gain := GameState.study_count(row.id)
		var extra := "　实战留评「%s」%d 次　胜后记功" % [label,gain]
		if GameState.chapter.get("finished",false):
			extra = "　青溪留评「%s」%d 次" % [label,gain]
		button.tooltip_text = "渡口与护车每战每招至多记两次。一次得法，两次纯熟。\n" + _tower_usage(row,rank) + "。钟楼末拨须破架或击倒。"
		stats.text = "伤 %d　削架 %d" % [row.damage,row.posture] + extra
		if GameState.chapter.get("finished",false):
			tip = _tower_usage(row,rank)
	else:
		stats.text = "伤害 %d　 削架 %d　 距离 %d 格" % [row.damage,row.posture,row.range]
		button.tooltip_text = ""
		if row.id == "skill_guifan":
			tip = "前往驿站找陈伯，听他托付。"
	(button.get_node("Usage") as Label).text = tip
	var state := button.get_node("State") as Label
	state.add_theme_color_override("font_color",JADE if row.learned else MUTED)


func _tower_usage(row: Dictionary, rank: int) -> String:
	var bonus := 2 * (rank-1)
	match row.id:
		"skill_boyu":
			return "前两拨可推离红线，正面卸力免推" + ("，伤害 +%d" % bonus if bonus else "")
		"skill_koumen":
			return "正面破守，前两拨架势压到 8 以内缴杆" + ("，削架 +%d" % bonus if bonus else "")
		"skill_guifan":
			return "钟楼　侧击或背击，另追伤 %d 点" % (4+bonus)
	return row.usage


func _show_other(line: Control, row: Dictionary) -> void:
	(line.get_node("Title") as Label).text = row.name
	var state := line.get_node("State") as Label
	state.text = row.category if row.learned else "尚未习得"
	state.add_theme_color_override("font_color", JADE if row.learned else MUTED)
	var usage := line.get_node("Usage") as Label
	usage.text = row.usage if row.learned else row.source
	if row.learned and row.heal > 0:
		usage.text += "，回复 %d 点气血" % row.heal


func _heading(text: String, rect: Rect2) -> Label:
	var label := _label(_page, rect, 36, GOLD)
	label.text = text
	label.add_theme_font_override("font", _serif)
	return label


func _label(parent: Control, rect: Rect2, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	return label


func _button(rect: Rect2, font_size: int) -> Button:
	var button := Button.new()
	_page.add_child(button)
	button.position = rect.position
	button.size = rect.size
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.add_theme_font_size_override("font_size", font_size)
	Scroll.mark(button,rect.size.x > 500)
	return button


func _paint_page() -> void:
	Scroll.frame(_page, Rect2(Vector2.ZERO, PAGE), true)
	_page.draw_line(Vector2(39, 734), Vector2(1471, 734), RULE)
	_page.draw_line(Vector2(61, 97), Vector2(436, 97), RULE)


func _paint_details() -> void:
	for y: int in ([566,618,670] if _guard.visible else [581,648]):
		_details.draw_line(Vector2(531, y), Vector2(1453, y), RULE)
	if not _road.button_pressed:
		for i: int in _other_rows.size():
			var row := _other_rows[i]
			if row.visible and (row == _guard or i < _other_ids.size()):
				var id: String = Wudang.ART if row == _guard else _other_ids[i]
				Seals.draw(_details, id, row.position + Vector2(24, row.size.y * 0.5), 44, false, id not in GameState.learned_skills)
