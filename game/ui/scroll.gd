extends RefCounted
## 书卷只用一张共享底图。题签、装裱、纸上行线按窗口尺寸静态绘制。
const Seals := preload("res://ui/art_seals.gd")
const PAPER := preload("res://ui/landscape.png")
const INK := Color("#2c231e")
const SEAL := Color("#9c3824")
const UMBER := Color("#674b35")
const PINE := Color("#315142")
const RULE := Color("#91633569")
const CREAM := Color("#fff1d2")
const WOOD := Color("#442e21")
const BRASS := Color("#c09a5e")


static func frame(c: Control, r: Rect2, book: bool) -> void:
	c.draw_rect(r.grow(8), Color("#20170e96"))
	c.draw_rect(r.grow(4), WOOD)
	c.draw_rect(r.grow(1), BRASS, false, 2)
	if book:
		c.draw_texture_rect(PAPER, r, false)
		# 远山透出立绘，下方白地留给人物数值。
		c.draw_rect(Rect2(0, 0, 484, 738), Color("#ffefcf55"))
		c.draw_rect(Rect2(15, 17, 456, 82), Color("#f1e4c9da"))
		c.draw_rect(Rect2(15, 421, 456, 309), Color("#f3e7cfea"))
		c.draw_rect(Rect2(0, 734, r.size.x, 116), Color("#e6d4afd9"))
		for x: int in range(12):
			c.draw_rect(Rect2(476 + x * 2, 13, 2, 720), Color(0.31,0.16,0.07,0.13 - x*0.01))
		c.draw_line(Vector2(476,14), Vector2(476,731), RULE,2)
	else:
		# 扉页保留水墨山脚。标题上方留白，避开山峰墨色。
		c.draw_rect(r, Color("#f3e9d4"))
		var region := Rect2(Vector2.ZERO, r.size * (PAPER.get_height() / r.size.y))
		c.draw_texture_rect_region(PAPER, r, region)
		c.draw_rect(r, Color("#fbedd67d"))
	c.draw_rect(r.grow(-9), RULE, false, 2)
	c.draw_rect(r.grow(-14), RULE, false, 1)
	for x: int in [21, int(r.size.x) - 21]:
		for y: int in [21, int(r.size.y) - 21]:
			var s := Vector2(1 if x == 21 else -1, 1 if y == 21 else -1)
			var p := Vector2(x, y)
			var path := PackedVector2Array()
			for k: Vector2 in [Vector2(0,47), Vector2(0,13), Vector2(13,13), Vector2(13,0), Vector2(0,0), Vector2(0,7), Vector2(7,7), Vector2(7,0), Vector2(48,0)]:
				path.append(p + k * s)
			c.draw_polyline(path, UMBER, 2, true)


static func roll(c: Control, width: float, y: float) -> void:
	for i: int in range(7):
		c.draw_rect(Rect2(-11,y-9+i*3,width+22,3),[Color("#382114"),Color("#70452c"),Color("#97603d"),Color("#bc8752"),Color("#845538"),Color("#65402b"),Color("#39251b")][i])
	for x: float in [-27.0, width+8]:
		c.draw_rect(Rect2(x, y-12, 19, 25), WOOD)
		c.draw_rect(Rect2(x+5, y-12, 5,25), BRASS)
		c.draw_rect(Rect2(x+1, y-7, 17,4), Color("#c9997177"))


static func title(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	frame(c, Rect2(Vector2.ZERO, c.size), false)
	roll(c,w,0)
	roll(c,w,h)
	var f := WuxiaTheme.title_font()
	c.draw_string(f,Vector2(35,159),"江湖问道",HORIZONTAL_ALIGNMENT_CENTER,w-120,103,INK)
	var seal := Rect2(w-96,61,41,112)
	c.draw_rect(seal,SEAL)
	c.draw_rect(seal.grow(-4),CREAM,false,1)
	for i: int in 3:
		c.draw_string(f,Vector2(w-96,96+i*32),"群侠纪"[i],HORIZONTAL_ALIGNMENT_CENTER,41,29,CREAM)
	for i: int in 2:
		c.draw_line(Vector2(59+280*i,246),Vector2(272+280*i,246),RULE,2)
		c.draw_line(Vector2(57+381*i,479),Vector2(162+381*i,479),UMBER,1.5)
	var p := Vector2(w*0.5,246)
	c.draw_colored_polygon(PackedVector2Array([p+Vector2.LEFT*9, p+Vector2.UP*6, p+Vector2.RIGHT*9, p+Vector2.DOWN*6]), SEAL)


static func line_style(active: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#b9782721") if active else Color("#7a51280a")
	sb.border_width_bottom = 1
	sb.border_color = RULE
	if active:
		sb.border_color = Color("#b69057")
		sb.border_width_left = 5
	return sb


static func mark(button: Button, row: bool = false) -> void:
	var font := WuxiaTheme.title_font()
	button.add_theme_font_override("font",font)
	for state: String in ["normal","hover","pressed","hover_pressed","disabled"]:
		var chosen := state in ["pressed","hover_pressed"] and not row
		var hover := state == "hover"
		var off := state == "disabled"
		var tint := CREAM if chosen else (Color("#76654d") if off else (SEAL if hover else INK))
		var box := line_style(hover or chosen)
		if not row:
			box.bg_color = SEAL if chosen else (Color("#b78b5648") if hover else Color("#97693817"))
			box.border_color = SEAL if chosen else RULE
			box.set_border_width_all(1 if not off else 0)
		box.content_margin_left = 26 if row else 10
		button.add_theme_stylebox_override(state,box)
		button.add_theme_color_override("font_color" if state == "normal" else "font_"+state+"_color",tint)
	button.add_theme_color_override("font_focus_color", SEAL)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_width_bottom = 3
	focus.border_color = SEAL
	button.add_theme_stylebox_override("focus",focus)



static func dialog(panel: PanelContainer, width: int, height: int) -> void:
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -width / 2.0
	panel.offset_right = width / 2.0
	panel.offset_top = -height / 2.0
	panel.offset_bottom = height / 2.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var margin := StyleBoxEmpty.new()
	for side: int in [SIDE_LEFT,SIDE_TOP,SIDE_BOTTOM,SIDE_RIGHT]:
		margin.set_content_margin(side,48)
	panel.add_theme_stylebox_override("panel",margin)
	panel.draw.connect(func() -> void:
		frame(panel,Rect2(Vector2.ZERO,panel.size),false)
		panel.draw_rect(Rect2(23,23,panel.size.x-46,panel.size.y-46),Color("#f9ebcfb8"))
	)


static func caption(line: String, points: int = 24, color: Color = INK) -> Label:
	var label := Label.new()
	label.text = line
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_color_override("font_color",color)
	if points >= 30:
		label.add_theme_font_override("font",WuxiaTheme.title_font())
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


static func action(line: String, fn: Callable, width: int = 154) -> Button:
	var btn := Button.new()
	btn.text = line
	btn.custom_minimum_size = Vector2(width,54)
	mark(btn)
	btn.add_theme_font_size_override("font_size",26)
	btn.pressed.connect(fn)
	return btn



# 金线角花和招式图记在控件重绘时描一次，不增加每帧逻辑。
static func rail(panel: PanelContainer) -> void:
	var w := panel.size.x
	var h := panel.size.y
	var line := Color("#ddac6663")
	panel.draw_rect(Rect2(6,6,w-12,h-12),line,false,1.0)
	for x: float in [6.0, w-6]:
		for y: float in [6.0, h-6]:
			var s := Vector2(1 if x == 6 else -1,1 if y == 6 else -1)
			var p := Vector2(x,y)
			panel.draw_polyline(PackedVector2Array([p+s*Vector2(0,17),p,p+s*Vector2(24,0)]),BRASS,2)
			panel.draw_rect(Rect2(p+s*6-Vector2(2.5,2.5),Vector2(5,5)),BRASS)


# 所有状态都给招印留同样的左边距。样式只属于本按钮，不改动公共主题。
static func command_style(btn: Button, compact: bool = false) -> void:
	for state: String in ["normal","pressed","hover","hover_pressed","disabled"]:
		var fill := Color("#503729")
		var edge := BRASS
		match state:
			"hover": fill = Color("#733d24")
			"pressed","hover_pressed":
				fill = Color("#a0371e") if state == "pressed" else Color("#b04427")
				edge = Color("#ffe4a2")
			"disabled":
				fill = Color("#282422")
				edge = Color("#695d4a")
		var box := WuxiaTheme.create_button_style(fill,edge)
		box.content_margin_left = 56 if compact else 66
		box.content_margin_right = 10
		btn.add_theme_stylebox_override(state,box)


static func skill_mark(btn: Button, seal_id: String) -> void:
	var compact := seal_id == "auto"
	var center := Vector2(29 if compact else 34,btn.size.y*0.5)
	var active := btn.button_pressed or btn.get_draw_mode() == BaseButton.DRAW_PRESSED
	Seals.draw(btn,seal_id,center,42 if compact else 50,active,btn.disabled)
