extends PanelContainer
## 一幅横卷上的两级入口。标题、人物和题跋分别锚定到同一张 16:9 画心。
signal chosen(index: int)
const Scroll := preload("res://ui/scroll.gd")
const Ink := preload("res://ui/ink.gd")
const TITLES := ["踏入青溪镇","读取存档","守渡 · 持碗入席","截账 · 持印入厨","章节选读","返回",
	"救人 · 后山入门","截账 · 上山查灯"]
const START := [0,1,4]
const CHAPTERS := [2,3,6,7,5]
const CHAPTER_Y := [372,451,584,663,765]
var _chapters := false
const CAST := preload("res://world/travellers.png")
const GARDEN := preload("res://world/garden.png")
const CENTER := Vector2(420,420)
const ORIGIN := Vector2(1050,108)
const SPEED := 252.0
var _stage := Control.new()
var _selected := 0
var _buttons: Array[Button] = []
var _walkers: Array[String] = []
var _active: Array[String] = []
var _bridge := Node2D.new()
var _journey := Node2D.new()
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var layer := Node2D.new()
	add_child(layer)
	layer.add_child(_stage)
	_stage.size = Vector2(1920,1080)
	_stage.draw.connect(_paper)
	resized.connect(_layout)
	_setup_journey()
	for i in TITLES.size():
		var b := Button.new()
		Ink.bare(b)
		b.text = TITLES[i]
		b.size = Vector2(446,82)
		b.position = Vector2(523,461)
		b.draw.connect(_action.bind(b,i))
		b.pressed.connect(_enter.bind(i))
		b.mouse_entered.connect(_focus.bind(i))
		_stage.add_child(b)
		_buttons.append(b)
	_menu(false)
	_layout.call_deferred()


func _enter(i: int) -> void:
	if i in [4,5]:
		_menu(i == 4)
	elif i == _selected or _buttons[i].visible:
		chosen.emit(i)


func _menu(chapters: bool) -> void:
	_chapters = chapters
	var ids := CHAPTERS if chapters else START
	for i in _buttons.size():
		_buttons[i].visible = i in ids
		if i in ids:
			_buttons[i].position.y = CHAPTER_Y[ids.find(i)] if chapters else 443+ids.find(i)*104
			_buttons[i].size.y = 72 if chapters else 82
	_focus(ids[0])
	_stage.queue_redraw()


func _layout() -> void:
	_stage.scale = Vector2.ONE * minf(size.x/1920,size.y/1080)
	_stage.pivot_offset = Vector2.ZERO
	_stage.position = (size - Vector2(1920,1080)*_stage.scale)*0.5


func _draw() -> void:
	draw_texture_rect(Scroll.PAPER,Rect2(Vector2.ZERO,size),false)


func _paper() -> void:
	var c := _stage
	c.draw_texture_rect(Scroll.PAPER,Rect2(0,0,1920,1080),false)
	c.draw_arc(ORIGIN+CENTER,429,0,TAU,180,Color("#9c6833b5"),3,true)
	c.draw_arc(ORIGIN+CENTER,437,1.8,5.1,128,Color("#ab6c3c95"),1.5,true)
	c.draw_arc(ORIGIN+CENTER,438,-1.0,1.1,96,Scroll.RULE,2,true)
	# 题名逐字落位，字脚略错开。
	for i in 4:
		var p := Vector2(413+i*148, [276,304,264,292][i])
		Ink.write(c,p,"江湖问道"[i],[176,158,167,174][i],Scroll.INK)
	var seal := Rect2(1040,146,54,134)
	c.draw_rect(seal,Scroll.SEAL)
	c.draw_rect(seal.grow(-4),Scroll.CREAM,false,2)
	for i in 3:
		Ink.write(c,Vector2(1040,186+40*i),"群侠纪"[i],34,Scroll.CREAM,54)
	if _chapters:
		Ink.write(c,Vector2(523,355),"第 一 章    ·    活 人 的 丧 席",27,Scroll.SEAL,446)
		Ink.write(c,Vector2(523,566),"第 二 章    ·    不 许 鸣 的 钟",27,Scroll.SEAL,446)
		Ink.write(c,Vector2(448,905),"选读从预设经历开始。要接着上回走，请读取存档。",22,Scroll.UMBER,594,true)
	else:
		Ink.write(c,Vector2(510,361),"一 纸 讣 帖    一 舟 两 岸",28,Scroll.UMBER,480)
	Ink.rule(c,Vector2(470,962),556,Scroll.UMBER)
	Ink.write(c,Vector2(463,1011),"WASD 行走     E 交谈     J 纪事     M 配乐     F11 全屏",22,Scroll.UMBER,580,true)


func _setup_journey() -> void:
	# 存档只在开场读一次。若尚未读档，不能让默认的单人 party 覆盖存档队伍。
	_active.assign(GameState.party)
	_walkers.assign(GameState.title_party())
	var window := Node2D.new()
	window.position = ORIGIN
	window.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	window.draw.connect(func() -> void: window.draw_circle(CENTER,420,Color.WHITE,true,-1,true))
	_stage.add_child(window)
	var bank := Node2D.new()
	window.add_child(bank)
	bank.draw.connect(_landscape.bind(bank))
	window.add_child(_bridge)
	_bridge.draw.connect(_planks)
	window.add_child(_journey)
	_journey.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_journey.draw.connect(_crossing)
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())


func _process(delta: float) -> void:
	if GameState.party != _active:
		_active.assign(GameState.party)
		_walkers.assign(_active)
		_journey.queue_redraw()
	var previous := int(_time*30)
	_time += delta
	_bridge.position.x = -fmod(_time*SPEED,280.0)
	if previous != int(_time*30):
		_journey.queue_redraw()


func _gradient(c: Node2D, y: float, end: float, upper: Color, lower: Color) -> void:
	c.draw_polygon(PackedVector2Array([Vector2(0,y),Vector2(840,y),Vector2(840,end),Vector2(0,end)]),
			PackedColorArray([upper,upper,lower,lower]))


func _landscape(c: Node2D) -> void:
	# 纸上暮色。只绘制一次，山脊、江水的细纹用固定种子，避免重绘闪烁。
	var rng := RandomNumberGenerator.new()
	rng.seed = 1127
	c.draw_texture_rect_region(Scroll.PAPER,Rect2(0,0,840,840),Rect2(621,20,840,840))
	_gradient(c,0,380,Color("#aba6a25c"),Color("#f9ae6e6f"))
	for i: int in range(5):
		c.draw_circle(Vector2(355,213),108+i*14,Color("#ffbb4f20"),true,-1,true)
	c.draw_circle(Vector2(355,213),103,Color("#dd6840"),true,-1,true)
	_gradient(c,176,330,Color("#ffdd9c00"),Color("#ffe8bdcf"))
	for i: int in range(16):
		var p := Vector2(rng.randf_range(5,670),rng.randf_range(117,312))
		c.draw_line(p,p+Vector2(rng.randf_range(60,240),-3),Color("#fff3ce6a"),rng.randf_range(1,6),true)
	# 雾里三重山。山脚积墨由淡到浓，峰线逐层错开。
	for layer: int in range(3):
		var ridge := PackedVector2Array()
		for i: int in range(121):
			var x := i*7.0
			var y := 270.0+52*layer+48*sin(x*0.013+layer*3.5)+21*sin(x*0.029+layer*2.7)
			y += 7*cos(x*0.076)+rng.randf_range(-7,7)-absf(x-374)*0.18
			ridge.append(Vector2(x,minf(y,400)))
		ridge.append(Vector2(840,413))
		ridge.append(Vector2(0,413))
		c.draw_colored_polygon(ridge,[Color("#ad8d72"), Color("#727875"), Color("#3e5a55")][layer])
		# 从同张纸卷的山壁取皴纹，贴进不同轮廓，保留水墨颗粒。
		var uv := PackedVector2Array()
		for p: Vector2 in ridge:
			var u := (840-p.x) if layer == 1 else p.x
			uv.append(Vector2(5+u*0.31,6+p.y*0.67)/Scroll.PAPER.get_size())
		c.draw_polygon(ridge,PackedColorArray([Color(1,1,1,0.24)]),uv,Scroll.PAPER)
		_gradient(c,188+layer*56,414,Color("#fff3da00"),Color("#ffe6bdde"))
	_gradient(c,410,840,Color("#adb59f"),Color("#26424a"))
	for i: int in range(168):
		var x := rng.randf_range(0,830)
		var y := rng.randf_range(410,840)
		var tint := Color("#fff2bc75") if absf(x-350) < rng.randf_range(22,147) else Color("#ffe7bd35")
		c.draw_line(Vector2(x,y),Vector2(x+rng.randf_range(13,108),y),tint,rng.randf_range(1,4))
	for i: int in range(11):
		var h := rng.randf_range(55,154)
		c.draw_texture_rect_region(GARDEN,Rect2(i*24-48,432-h,h,h),
				Rect2(424,6,397,400),Color("#53543edb"))
	c.draw_texture_rect_region(GARDEN,Rect2(-205,151,420,420),Rect2(0,7,421,398),Color("#b09a79df"))
	c.draw_texture_rect_region(GARDEN,Rect2(512,-23,522,484),Rect2(822,7,432,399),Color("#b99b84"))
	c.draw_texture_rect_region(GARDEN,Rect2(644,337,294,216),Rect2(419,888,413,279),Color("#b4997d"))
	c.draw_texture_rect_region(GARDEN,Rect2(-53,427,248,154),Rect2(419,888,413,279),Color("#bea684"))


func _planks() -> void:
	# 镜头跟随行人。以四块木板为一节，重复截面只平移，不每帧重建。
	var c := _bridge
	c.draw_rect(Rect2(0,554,1120,121),Color("#36221b"))
	for n: int in range(4):
		var x := n*280.0
		for i: int in range(4):
			var p := x+i*70
			c.draw_rect(Rect2(p,556,68,84),[Color("#d7995d"),Color("#ca874d"),Color("#c98345"),Color("#db9c63")][i])
			c.draw_rect(Rect2(p,557,68,4),Color("#ffe9a5"))
			c.draw_rect(Rect2(p,634,68,4),Color("#fac985"))
			c.draw_rect(Rect2(p,640,67,14),Color("#7a4226"))
			for j: int in range(4):
				var pos := Vector2(p+9+j*15,565+7*sin(j+i))
				c.draw_line(pos,pos+Vector2(3,41+19*cos(j-i)),Color("#743b234f"),2)
				c.draw_rect(Rect2(p+7+j*16,623,4,3),Color("#482b20"))
		for z: int in [13,216]:
			c.draw_rect(Rect2(x+z,673,36,164),Color("#472c21"))
			c.draw_rect(Rect2(x+z+3,675,6,160),Color("#825038"))
		c.draw_line(Vector2(x+21,671),Vector2(x+215,795),Color("#583222"),20)
		c.draw_line(Vector2(x+61,798),Vector2(x+222,671),Color("#38261f"),22)
		c.draw_rect(Rect2(x,658,280,7),Color("#975434"))
		c.draw_rect(Rect2(x,665,280,3),Color("#cc8754"))


func _crossing() -> void:
	var c := _journey
	# 远帆与燕群缓移，近处落叶逆向掠过桥面。
	var boat := Vector2(859-fmod(615+_time*14,990),468+3*sin(2*_time))
	var ink := Color("#4d4840")
	# 渔舟在岸边淡入雾中，不让船帆从柳枝和山石上方穿过。
	var fade := smoothstep(131,218,boat.x)*(1.0-smoothstep(611,693,boat.x))
	c.draw_set_transform(boat)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-55,-5),Vector2(56,-5),Vector2(36,5),Vector2(-38,5)]),Color(ink,fade))
	c.draw_line(Vector2.ZERO,Vector2(0,-87),Color(ink,fade),3)
	c.draw_colored_polygon(PackedVector2Array([Vector2(3,-82),Vector2(33,-27),Vector2(32,-16),Vector2(3,-12)]),Color(Color("#fff0be"),fade))
	c.draw_line(Vector2(-48,9),Vector2(70,9),Color(Color("#ffe7b8"),fade*0.74),3)
	c.draw_set_transform(Vector2.ZERO)
	for i: int in range(5):
		var at := Vector2(fmod(_time*25+195+i*31,1060)-110,170+absf(i-2)*14+9*sin(i+_time))
		var wing := 3+6*sin(_time*6+i)
		c.draw_polyline(PackedVector2Array([at+Vector2(-10,-wing),at,at+Vector2(10,-wing-3)]),ink,3,true)
	var count := mini(3,_walkers.size())
	for i: int in range(count-1,-1,-1):
		var x := 423+((count-1)*0.5-i)*205+sin(_time*1.35-i)*13
		_walker(c,_walkers[i],Vector2(x,611-i*7),i)
	for i: int in range(17):
		var t := fmod(i*0.381+_time*0.245,1.0)
		var at := Vector2(863-t*700+sin(i*5+t*12)*85,65+t*622+52*cos(i*3+t*8))
		c.draw_set_transform(at,t*12+i)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-8,0),Vector2(1,-4),Vector2(8,1),Vector2(-1,4)]),
				Color("#a53f22") if i%2 else Color("#f0953d"))
	c.draw_set_transform(Vector2.ZERO)


func _walker(c: Node2D, id: String, at: Vector2, index: int) -> void:
	var step := (int(_time*10)+index*2)%6
	var frame := Hd2dActor.RUN_SIDE + step
	var unit := 3.75 if index == 0 else 3.31
	c.draw_set_transform(at,0,Vector2(1.0,0.13))
	c.draw_circle(Vector2.ZERO,unit*22,Color("#311b1b8c"))
	c.draw_set_transform(at.round(),0,Vector2.ONE*unit)
	var run := Vector2(frame%8*128,floori(frame/8.0)*80)
	if id == "mc_shen":
		c.draw_texture_rect_region(CAST,Rect2(-64,-76,128,80),Rect2(run,Vector2(128,80)))
	else:
		# 同行者沿用各自的衣冠、披风和兵器。脚步取自同图集的六帧侧跑。
		var n: int = Hd2dActor.FRAMES[id]
		var body := Vector2(n%8*128,floori(n/8.0)*80)
		var lift := 2 if step%3 == 2 else step%3
		c.draw_texture_rect_region(CAST,Rect2(-64,-13,128,17),Rect2(run+Vector2(0,63),Vector2(128,17)),Color("#dac7a9"))
		c.draw_texture_rect_region(CAST,Rect2(-64,-78-lift,128,69),Rect2(body,Vector2(128,69)))
	c.draw_set_transform(Vector2.ZERO)


func _action(b: Button, i: int) -> void:
	var on := i == _selected
	var y := b.size.y * 0.5
	if on:
		Ink.wash(b,Rect2(Vector2.ZERO,b.size),Scroll.SEAL)
		Ink.diamond(b,Vector2(39,y),8,Scroll.CREAM,Ink.GOLD)
		Ink.diamond(b,Vector2(406,y),8,Scroll.CREAM,Ink.GOLD)
	else:
		Ink.rule(b,Vector2(82,b.size.y-4),285,Scroll.RULE)
	Ink.write(b,Vector2(0,y+13),TITLES[i],34 if _chapters else 40,Scroll.CREAM if on else Scroll.INK,446)


func _focus(i: int) -> void:
	_selected = i
	for b in _buttons:
		b.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode in [KEY_UP,KEY_DOWN,KEY_W,KEY_S]:
		var ids := CHAPTERS if _chapters else START
		_focus(ids[posmod(ids.find(_selected)+(-1 if event.keycode in [KEY_UP,KEY_W] else 1),ids.size())])
	elif _chapters and event.keycode == KEY_ESCAPE:
		_menu(false)
	elif event.keycode in [KEY_E,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
		_enter(_selected)
	else:
		return
	get_viewport().set_input_as_handled()
