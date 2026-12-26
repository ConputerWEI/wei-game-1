extends PanelContainer
## 由主场景处理热键、场景锁和存档。这里只读人物快照，换装与邀请一律交给 GameState。
signal closed

const PAGE := Vector2(1510, 850)
const Scroll := preload("res://ui/scroll.gd")
const GOLD := Scroll.SEAL
const PAPER := Scroll.INK
const JADE := Scroll.PINE
const MUTED := Scroll.UMBER
const RULE := Scroll.RULE
const SLOT_NAMES := {"weapon": "兵器", "armor": "防具", "accessory": "饰物"}
const TITLES := ["装备", "行囊", "同行"]
const PER_PAGE := [4, 8, 2]

var _page := Control.new()
var _rows := Control.new()
var _serif := WuxiaTheme.serif_font()
var _tab := 0
var _index := 0
var _pages := 1
var _summary: Dictionary[String, Label] = {}
var _experience: ProgressBar
var _heading: Label
var _note: Label
var _counter: Label
var _feedback: Label
var _tabs: Array[Button] = []
var _close_button: Button
var _prev_button: Button
var _next_button: Button
# 当前页的操作以物品或角色 ID 索引，已入队的角色只提供出战操作。
var _gear_buttons: Dictionary[String, Button] = {}
var _invite_buttons: Dictionary[String, Button] = {}
var _deploy_buttons: Dictionary[String, Button] = {}
var _bag_labels: Array[Label] = []
var _quest_labels: Array[Label] = []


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
	center.add_child(_page)
	_page.draw.connect(_paint)
	_build_summary()
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_rows)
	_rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i: int in TITLES.size():
		var tab := _button(_page, Rect2(528 + 176 * i, 35, 160, 60), TITLES[i], _select.bind(i))
		tab.toggle_mode = true
		_tabs.append(tab)
	_close_button = _button(_page, Rect2(1298, 36, 155, 56), "合卷  Esc", close)
	_heading = _label(_page, Rect2(529, 118, 268, 66), "", 33, GOLD)
	_heading.add_theme_font_override("font", _serif)
	_note = _label(_page, Rect2(802, 125, 646, 52), "", 23, MUTED, true)
	_feedback = _label(_page, Rect2(56, 755, 968, 54), "", 24, JADE)
	_prev_button = _button(_page, Rect2(1045, 755, 140, 54), "上一页", _turn.bind(-1))
	_next_button = _button(_page, Rect2(1312, 755, 140, 54), "下一页", _turn.bind(1))
	_counter = _label(_page, Rect2(1190, 755, 118, 54), "", 23, PAPER)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_summary() -> void:
	_label(_page, Rect2(62, 31, 137, 60), "侠 客", 37, GOLD).add_theme_font_override("font", _serif)
	_summary.name = _label(_page, Rect2(202, 37, 234, 51), "", 30, PAPER, true)
	_portrait(_page, 0, Vector2(246, 261), 0.77)
	_summary.level = _label(_page, Rect2(54, 423, 145, 46), "", 26, GOLD)
	_summary.xp = _label(_page, Rect2(205, 423, 230, 46), "", 23, PAPER, true)
	_experience = _bar(_page, Rect2(54, 474, 382, 8), GOLD)
	for i: int in 4:
		var x := 54 + 201 * (i % 2)
		var y := 493 if i < 2 else 538
		var key: String = ["hp", "move", "posture", "heal"][i]
		_label(_page, Rect2(x, y, 94, 44), ["气血", "移动", "一式", "二式"][i], 23, MUTED)
		_summary[key] = _label(_page, Rect2(x + 94, y, 86, 44), "", 25, JADE, true)
	var row := 0
	for slot: String in SLOT_NAMES:
		var y := 598 + 42 * row
		_label(_page, Rect2(54, y, 90, 42), SLOT_NAMES[slot], 22, MUTED)
		_summary[slot] = _label(_page, Rect2(153, y, 282, 42), "", 23, PAPER, true)
		row += 1


func open() -> void:
	show()
	_select(0)


func close() -> void:
	if visible:
		hide()
		closed.emit()


func _select(index: int) -> void:
	_tab = index
	_index = 0
	_refresh()
	_tabs[_tab].grab_focus()


func _turn(direction: int) -> void:
	_index = clampi(_index + direction, 0, _pages - 1)
	_refresh()
	var control := _next_button if _index == 0 or (direction > 0 and _index < _pages - 1) else _prev_button
	control.grab_focus()


func _refresh() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_gear_buttons.clear()
	_invite_buttons.clear()
	_deploy_buttons.clear()
	_bag_labels.clear()
	_quest_labels.clear()
	var sheet := GameState.hero_sheet()
	_summary.name.text = sheet.name
	_summary.level.text = "等级  %d" % sheet.level
	_summary.xp.text = "阅历  %d / %d" % [sheet.xp, sheet.next_xp] if sheet.next_xp > 0 else "阅历  %d · 满级" % sheet.xp
	_experience.max_value = maxi(1, sheet.next_xp)
	_experience.value = sheet.xp if sheet.next_xp > 0 else _experience.max_value
	var kit := preload("res://systems/plain_arts.gd").build(GameState)
	_summary.hp.text = str(kit.hp)
	_summary.move.text = "%d 格" % kit.steps
	_summary.posture.text = str(kit.arts[0].power)
	_summary.heal.text = str(kit.arts[1].power)
	for slot: String in SLOT_NAMES:
		_summary[slot].text = "未装备"
	for item: Dictionary in sheet.gear:
		if sheet.equipment.get(item.slot) == item.id:
			_summary[item.slot].text = item.name
	for i: int in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == _tab)
	var entries: Array = [sheet.gear, sheet.bag, sheet.companions][_tab]
	var count: int = PER_PAGE[_tab]
	_pages = maxi(1, ceili(float(entries.size()) / count))
	_index = mini(_index, _pages - 1)
	_prev_button.visible = _pages > 1
	_next_button.visible = _pages > 1
	_prev_button.disabled = _index <= 0
	_next_button.disabled = _index >= _pages - 1
	_counter.text = "%d / %d" % [_index + 1, _pages] if _pages > 1 else ""
	_heading.text = ["随身装备", "随行物件", "同行侠客"][_tab]
	_note.text = ["每个部位可装备一件", "共 %d 件　·　装备另列" % entries.size(), "好感达到 80 可邀同行"][_tab]
	_feedback.text = ["点选装备或卸下，左侧数值会随之变化。", "支线进度随当前章节更新。", "可选一名已入队的同伴出战。"][_tab]
	if GameState.in_combat():
		_feedback.text = "战斗中仅可查看。"
	if entries.is_empty():
		_label(_rows, Rect2(534, 210, 875, 66), ["尚无装备", "行囊空空", "暂未结识同伴"][_tab], 26, MUTED)
	for i: int in mini(count, entries.size() - _index * count):
		var entry: Variant = entries[_index * count + i]
		match _tab:
			0: _gear_row(i, entry, sheet.equipment.get(entry.slot) == entry.id)
			1: _bag_row(i, entry)
			2: _companion_row(i, entry)
	if _tab == 1:
		_label(_rows, Rect2(530, 462, 390, 52), "支线进度", 29, GOLD).add_theme_font_override("font", _serif)
		for i: int in mini(3, sheet.quests.size()):
			var quest := _label(_rows, Rect2(535, 520 + i * 64, 907, 62), sheet.quests[i], 23, PAPER)
			quest.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			quest.max_lines_visible = 2
			_quest_labels.append(quest)
	_cycle_focus()


func _gear_row(i: int, item: Dictionary, worn: bool) -> void:
	var y := 197 + i * 130
	_card(Rect2(528, y, 926, 118), worn)
	_label(_rows, Rect2(552, y + 9, 183, 57), item.name, 28, PAPER)
	_label(_rows, Rect2(553, y + 62, 177, 41), SLOT_NAMES[item.slot], 22, MUTED)
	_label(_rows, Rect2(745, y + 10, 502, 51), item.desc, 23, GOLD)
	_label(_rows, Rect2(745, y + 60, 502, 43), item.source, 22, MUTED)
	var action := "卸下" if worn else ("装备" if item.owned else "未取得")
	var button := _button(_rows, Rect2(1269, y + 30, 159, 58), action, _equip.bind(item, worn))
	button.disabled = not item.owned or GameState.in_combat()
	_gear_buttons[item.id] = button


func _bag_row(i: int, item: String) -> void:
	var x := 528 + (i % 2) * 472
	var y := 197 + floori(i / 2.0) * 65
	_card(Rect2(x, y, 454, 57), false)
	_bag_labels.append(_label(_rows, Rect2(x + 20, y, 411, 57), item, 24, PAPER))


func _companion_row(i: int, actor: Dictionary) -> void:
	var y := 205 + 244 * i
	# 未正式入队时，渡口临时同伴仍可被邀请。
	var active: bool = actor.joined and actor.get("active", false)
	_card(Rect2(528, y, 926, 222), active)
	_portrait(_rows, 5 if actor.id == "ally_lu" else 4, Vector2(643, y + 111), 0.48)
	_label(_rows, Rect2(764, y + 23, 220, 54), actor.name, 32, PAPER)
	_label(_rows, Rect2(986, y + 26, 244, 51), "好感  %d / 100" % actor.affection, 23, GOLD, true)
	_bar(_rows, Rect2(765, y + 89, 464, 7), JADE).value = actor.affection
	var tip := _label(_rows, Rect2(765, y + 110, 465, 84), actor.tip, 23, MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.max_lines_visible = 2
	var action := "出战中" if active else ("设为出战" if actor.joined else "邀请同行")
	var button := _button(_rows, Rect2(1269, y + 81, 159, 60), action, _partner.bind(actor))
	button.disabled = active or GameState.in_combat() or (not actor.joined and actor.affection < 80)
	if actor.joined:
		_deploy_buttons[actor.id] = button
	else:
		_invite_buttons[actor.id] = button


func _equip(item: Dictionary, worn: bool) -> void:
	if not visible or GameState.in_combat() or not item.owned:
		return
	var ok := GameState.equip_gear(item.id)
	_refresh()
	_feedback.text = ("已卸下" if worn else "已装备") + item.name if ok else "暂时无法更换装备。"
	_gear_buttons[item.id].grab_focus()


func _partner(actor: Dictionary) -> void:
	if not visible or GameState.in_combat() or (actor.joined and actor.get("active", false)):
		return
	var ok: bool = GameState.deploy_ally(actor.id) if actor.joined else GameState.invite_companion(actor.id).ok
	_refresh()
	if ok:
		_feedback.text = "%s已出战。" % actor.name if actor.joined else "%s已加入队伍。" % actor.name
	else:
		_feedback.text = "暂时无法调整同行人选。"
	_tabs[2].grab_focus()


func _cycle_focus() -> void:
	var order: Array[Button] = _tabs.duplicate()
	for button: Node in _rows.get_children():
		if button is Button and not button.disabled:
			order.append(button)
	for button: Button in [_prev_button, _next_button, _close_button]:
		if button.visible and not button.disabled:
			order.append(button)
	for i: int in order.size():
		order[i].focus_previous = order[i].get_path_to(order[i - 1])
		order[i].focus_next = order[i].get_path_to(order[(i + 1) % order.size()])


func _portrait(parent: Control, frame: int, center: Vector2, scale_factor: float) -> void:
	var art := Sprite2D.new()
	art.texture = preload("res://world/portraits.png")
	art.hframes = 3
	art.vframes = 3
	art.frame = frame
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.position = center
	art.scale = Vector2.ONE * scale_factor
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://world/portrait.gdshader")
	art.material = ink
	parent.add_child(art)


func _bar(parent: Control, rect: Rect2, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for style: String in ["background", "fill"]:
		var box := StyleBoxFlat.new()
		box.bg_color = color if style == "fill" else Color("#8b654b50")
		box.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(style, box)
	parent.add_child(bar)
	bar.position = rect.position
	bar.size = rect.size
	return bar


func _card(rect: Rect2, lit: bool) -> void:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", Scroll.line_style(lit))
	_rows.add_child(panel)
	panel.position = rect.position
	panel.size = rect.size


func _label(parent: Control, rect: Rect2, text: String, size_px: int, color: Color, right: bool = false) -> Label:
	var label := Label.new()
	parent.add_child(label)
	label.position = rect.position
	label.size = rect.size
	label.text = text
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if right:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	return label


func _button(parent: Control, rect: Rect2, text: String, action: Callable) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.position = rect.position
	button.size = rect.size
	button.text = text
	button.add_theme_font_size_override("font_size", 26)
	Scroll.mark(button)
	button.pressed.connect(action)
	return button


func _paint() -> void:
	Scroll.frame(_page, Rect2(Vector2.ZERO, PAGE), true)
	for y: int in [98, 589]:
		_page.draw_line(Vector2(54, y), Vector2(436, y), RULE)
	_page.draw_line(Vector2(528, 111), Vector2(1454, 111), RULE)
	_page.draw_line(Vector2(39, 734), Vector2(1471, 734), RULE)
