extends PanelContainer
## 一幅横卷上的四个入口。标题、人物和题跋分别锚定到同一张 16:9 画心。
signal chosen(index: int)
const Scroll := preload("res://ui/scroll.gd")
const Ink := preload("res://ui/ink.gd")
const TITLES := ["踏入青溪镇","读取存档","守渡 · 持碗入席","截账 · 持印入厨"]
const CAST := preload("res://world/portraits.png")
var _stage := Control.new()
var _selected := 0
var _buttons: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var layer := Node2D.new()
	add_child(layer)
	layer.add_child(_stage)
	_stage.size = Vector2(1920,1080)
	_stage.draw.connect(_paper)
	resized.connect(_layout)
	var face := Sprite2D.new()
	_stage.add_child(face)
	face.hframes = 3
	face.vframes = 3
	face.frame = 0
	face.flip_h = true
	face.texture = CAST
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	face.position = Vector2(1495,636)
	face.scale = Vector2.ONE*3024.0/CAST.get_width()
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://world/portrait.gdshader")
	face.material = ink
	for i in TITLES.size():
		var b := Button.new()
		Ink.bare(b)
		b.text = TITLES[i]
		b.size = Vector2(446,82)
		b.position = Vector2(523,406+i*93+(62 if i > 1 else 0))
		b.draw.connect(_action.bind(b,i))
		b.pressed.connect(chosen.emit.bind(i))
		b.mouse_entered.connect(_focus.bind(i))
		_stage.add_child(b)
		_buttons.append(b)
	_layout.call_deferred()


func _layout() -> void:
	_stage.scale = Vector2.ONE * minf(size.x/1920,size.y/1080)
	_stage.pivot_offset = Vector2.ZERO
	_stage.position = (size - Vector2(1920,1080)*_stage.scale)*0.5


func _draw() -> void:
	draw_texture_rect(Scroll.PAPER,Rect2(Vector2.ZERO,size),false)


func _paper() -> void:
	var c := _stage
	c.draw_texture_rect(Scroll.PAPER,Rect2(0,0,1920,1080),false)
	var sun := Vector2(1430,474)
	c.draw_circle(sun,344,Color("#b0442038"),true,-1,true)
	c.draw_arc(sun,360,1.8,5.1,160,Color("#a65e3096"),3,true)
	c.draw_arc(sun,368,2.3,4.8,160,Color("#a65e3055"),1.5,true)
	# 题名逐字落位，字脚略错开。
	for i in 4:
		var p := Vector2(413+i*148, [276,304,264,292][i])
		Ink.write(c,p,"江湖问道"[i],[176,158,167,174][i],Scroll.INK)
	var seal := Rect2(1040,146,54,134)
	c.draw_rect(seal,Scroll.SEAL)
	c.draw_rect(seal.grow(-4),Scroll.CREAM,false,2)
	for i in 3:
		Ink.write(c,Vector2(1040,186+40*i),"群侠纪"[i],34,Scroll.CREAM,54)
	Ink.write(c,Vector2(510,361),"一 纸 讣 帖    一 舟 两 岸",28,Scroll.UMBER,480)
	for x in [511,820]:
		c.draw_line(Vector2(x,631),Vector2(x+163,631),Scroll.RULE,2)
	Ink.write(c,Vector2(664,641),"直入第一章",26,Scroll.SEAL,164)
	Ink.write(c,Vector2(466,893),"直入时已还枪送药，留有一点修为",23,Scroll.UMBER,560)
	Ink.rule(c,Vector2(470,962),556,Scroll.UMBER)
	Ink.write(c,Vector2(463,1011),"WASD 行走     E 交谈     J 纪事     M 配乐     F11 全屏",22,Scroll.UMBER,580,true)


func _action(b: Button, i: int) -> void:
	var on := i == _selected
	if on:
		Ink.wash(b,Rect2(0,0,446,82),Scroll.SEAL)
		Ink.diamond(b,Vector2(39,41),8,Scroll.CREAM,Ink.GOLD)
		Ink.diamond(b,Vector2(406,41),8,Scroll.CREAM,Ink.GOLD)
	else:
		Ink.rule(b,Vector2(82,78),285,Scroll.RULE)
	Ink.write(b,Vector2(0,54),TITLES[i],40 if i < 2 else 33,Scroll.CREAM if on else Scroll.INK,446)


func _focus(i: int) -> void:
	_selected = i
	for b in _buttons:
		b.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:
		_focus(posmod(_selected+(-1 if event.keycode in [KEY_UP,KEY_W] else 1),4))
	elif event.keycode in [KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
		chosen.emit(_selected)
	else:
		return
	get_viewport().set_input_as_handled()
