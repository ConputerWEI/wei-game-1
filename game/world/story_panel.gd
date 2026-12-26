extends PanelContainer
## 正文一次显示。表情时序独立，随时可以推进对白。
const FACES := [
	preload("res://world/portraits.png"),
	preload("res://world/blink.png")
]
const INN_FACES := preload("res://world/posthouse_portraits.png")
const INN_NAMES := ["桑禾","礼房先生","端菜的孩子","厨娘","老船工","账房","燕师傅","老镖师","赶车姑娘"]
const ORDER := ["mc_shen", "npc_ajiu", "npc_tao", "npc_chen", "ally_su", "ally_lu", "npc_qin", "npc_xu", "npc_zhou"]
const NAMES := ["沈清尘", "阿九", "陶掌柜", "陈伯", "苏晚晴", "陆铮", "船娘秦婆", "许郎中", "周铁匠"]
const BEATS := {
	"e01_letter_pickup": [1], "e02_inn_delivery": [1], "e02_debt": [0],
	"e02_jest": [0], "e02_warning": [1], "e04_ambush_jade": [1],
	"e05_pole": [0], "e05_lu": [1], "e05_answer": [0],
	"e05_su": [1], "e05_ajiu": [0], "e05_oar": [1]
}
const Ink := preload("res://ui/ink.gd")
const Scroll := preload("res://ui/scroll.gd")
signal advance
const GOLD := Color("#efcd88")
var role := ""
var speaker := Label.new()
var words := Label.new()
var buttons := HBoxContainer.new()
var portrait := Sprite2D.new()
var _notice := Control.new()
var _unfold: Tween
var _beat: Tween
var _left := 0.0
var selection := 0
var deciding := false
var directed := false


func _ready() -> void:
	anchor_left = 0.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -284
	offset_bottom = 0
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var content := Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	_notice.mouse_filter = MOUSE_FILTER_IGNORE
	_notice.anchor_left = 1
	_notice.anchor_right = 1
	_notice.position = Vector2(-446,-657)
	_notice.size = Vector2(315,514)
	_notice.pivot_offset = Vector2(158,252)
	_notice.rotation = 0.048
	_notice.draw.connect(_draw_notice)
	_notice.hide()
	content.add_child(_notice)
	content.add_child(portrait)
	portrait.hframes = 3
	portrait.vframes = 3
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.position = Vector2(268, 74)
	portrait.scale = Vector2.ONE * 1.04
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://world/portrait.gdshader")
	portrait.material = ink
	var serif := WuxiaTheme.title_font()
	speaker.add_theme_font_override("font", serif)
	speaker.add_theme_color_override("font_color", GOLD)
	speaker.add_theme_font_size_override("font_size", 36)
	speaker.add_theme_constant_override("outline_size", 2)
	content.add_child(speaker)
	speaker.position.y = 8
	speaker.mouse_filter = MOUSE_FILTER_IGNORE
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.add_theme_font_override("font",WuxiaTheme.serif_font())
	words.add_theme_color_override("font_color", Color("#fff5dc"))
	words.add_theme_font_size_override("font_size", 33)
	words.add_theme_constant_override("line_spacing", 6)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(words)
	words.anchor_right = 1.0
	words.offset_right = -125.0
	words.offset_top = 86
	words.offset_bottom = 216
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 14)
	content.add_child(buttons)
	buttons.anchor_right = 1.0
	buttons.offset_left = 42
	buttons.offset_right = -82
	buttons.offset_top = 199
	buttons.offset_bottom = 259


# 纸上不另做任务提示，玩家可以先看见自己的名字和时辰。
func _draw_notice() -> void:
	var c := _notice
	var r := Rect2(Vector2.ZERO,c.size)
	var copy := DataLoader.get_dialogue("e01_notice",GameState.get_dialogue_vars())
	for i: int in [18,10,5]:
		c.draw_rect(r.grow(i),Color("#150e0a21"))
	var source := Rect2(Scroll.PAPER.get_size()*Vector2(0.39,0.16),Scroll.PAPER.get_size()*Vector2(0.26,0.66))
	c.draw_texture_rect_region(Scroll.PAPER,r,source)
	c.draw_rect(r.grow(-15),Color("#39322db8"),false,3)
	c.draw_rect(r.grow(-21),Color("#473320ad"),false,1)
	for y: float in [166.0,349.0]:
		c.draw_line(Vector2(1,y),Vector2(314,y),Color("#7854304a"),3)
		c.draw_line(Vector2(1,y+2),Vector2(314,y+2),Color("#fffbedc7"),2)
	Ink.write(c,Vector2(33,84),copy.speaker_name,41,Scroll.INK,249)
	c.draw_line(Vector2(58,108),Vector2(258,108),Color("#523e2b96"),2)
	for i in 4:
		var column: String = copy.lines[i]
		var x: float = [201,201,126,52][i]
		var start: float = [160,277,170,192][i]
		var step: float = [39,66,52,51][i]
		for j in column.length():
			Ink.write(c,Vector2(x,start+step*j),column[j],59 if i == 1 else 39,Scroll.INK,64)
	# 末横中间留出一道断笔。
	c.draw_rect(Rect2(241,401,7,10),Color("#f4e3c2"))
	for i in 23:
		var dot := Vector2(30+absf(sin(i*4.56))*70,458+cos(i*7.0)*22)
		c.draw_circle(dot,0.8+absf(cos(i*2.3))*2.5,Color("#37292289"))


func _show_notice(showing: bool) -> void:
	if showing == _notice.visible:
		return
	if _unfold:
		_unfold.kill()
	_notice.visible = showing
	if showing:
		_notice.position.x = size.x-446
		_notice.position.y = -625
		_notice.modulate.a = 0
		_unfold = create_tween().set_parallel()
		_unfold.tween_property(_notice,"position:y",-657,0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_unfold.tween_property(_notice,"modulate:a",1.0,0.17)


func _draw() -> void:
	if not is_node_ready():
		return
	var w := size.x
	var h := size.y
	var base := Color("#171816f8")
	draw_polygon(PackedVector2Array([Vector2(0,-104),Vector2(w,-104),Vector2(w,60),Vector2(0,60)]),
			PackedColorArray([Color(base,0),Color(base,0),base,base]))
	draw_rect(Rect2(0,60,w,h-60),base)
	# 画心右侧留一道浅山，衔接场景。边线在半途收笔。
	draw_set_transform(Vector2(w,0),0,Vector2(-1,1))
	draw_texture_rect(Scroll.PAPER,Rect2(0,60,w,h-60),false,Color("#e5bc8038"))
	draw_set_transform(Vector2.ZERO)
	draw_polygon(PackedVector2Array([Vector2(0,60),Vector2(w,60),Vector2(w,h),Vector2(0,h)]),
			PackedColorArray([base,Color("#24201986"),Color("#160f0a4b"),Color("#0f1414fc")]))
	Ink.rule(self,Vector2(24,61),w-48,Color("#e5c287ad"))
	Ink.rule(self,Vector2(w-35,h-11),74-w,Color("#c3995786"))
	if directed:
		var label := "C  暂停自动" if GameState.auto_read else "C  自动播放"
		Ink.write(self,Vector2(w-753,h-46),label+"       F  略过此段",22,GOLD,395,true)
	var length := maxf(160, speaker.text.length()*37.0+74)
	Ink.wash(self,Rect2(_left-39,0,length+26,70),Color("#843328fe"))
	Ink.rule(self,Vector2(_left-25,4),length,GOLD)
	Ink.rule(self,Vector2(_left+length-28,65),-length,GOLD)
	var p := Vector2(_left+length+12,47)
	Ink.diamond(self,p,7,GOLD,GOLD)
	Ink.rule(self,p+Vector2(12,0),minf(w-p.x-60,458),GOLD)
	if portrait.visible:
		draw_circle(Vector2(244,66),191,Color("#cf995f27"))
		draw_arc(Vector2(244,66),199,-PI,0.3,96,Color("#e8c58a91"),2,true)
		draw_arc(Vector2(244,66),205,-2.78,-0.25,96,Color("#e8c58a55"),1.2,true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not deciding:
			advance.emit()


func prepare(choices: bool) -> void:
	deciding = choices
	selection = 0
	mouse_default_cursor_shape = CURSOR_ARROW if deciding else CURSOR_POINTING_HAND
	buttons.mouse_filter = MOUSE_FILTER_IGNORE


func add_option(b: Button) -> void:
	Ink.bare(b)
	var i := buttons.get_child_count()
	if deciding:
		b.custom_minimum_size = Vector2(maxf(193,104+28*b.text.length()),61)
		b.mouse_entered.connect(select.bind(i))
		b.draw.connect(_choice.bind(b,i))
	else:
		b.custom_minimum_size = Vector2(258,58)
		b.draw.connect(_next.bind(b))
	buttons.add_child(b)


func select(i: int) -> void:
	selection = posmod(i,buttons.get_child_count())
	for b in buttons.get_children():
		b.queue_redraw()


func _choice(b: Button, i: int) -> void:
	var on := selection == i
	var shade := Ink.CINNABAR if on else Color("#20241efa")
	Ink.wash(b,Rect2(Vector2.ZERO,b.size),shade)
	var line := Ink.GOLD if on else Color("#b4955e")
	Ink.rule(b,Vector2(8,3),b.size.x-17,line)
	Ink.rule(b,Vector2(b.size.x-8,58),17-b.size.x,line)
	Ink.diamond(b,Vector2(35,30),21,Ink.BLACK,line)
	Ink.write(b,Vector2(18,38),str(i+1),21,Ink.SILK,34,true)
	Ink.write(b,Vector2(48,39),b.text,27,Ink.SILK if on else line,b.size.x-65)


func _next(b: Button) -> void:
	var active := Ink.SILK if b.is_hovered() else GOLD
	Ink.write(b,Vector2(13,37),"下一句" if directed and b.text == "继续" else ("收起" if directed else b.text),28,active,104)
	Ink.write(b,Vector2(115,36),"E / 空格",20,Ink.SILK,92,true)
	var p := Vector2(231,29)
	Ink.diamond(b,p,14,Scroll.SEAL,active)
	Ink.diamond(b,p,5,active,active)


func present(who: String, display: String, line: String, key: String, index: int) -> void:
	stop()
	_show_notice(DataLoader.dialogues.has("e01_notice") and ((key == "e01_letter_pickup" and index == 1) or key in ["e01_observe","e01_ask_paper","e02_inn_delivery","e05_paper"]))
	var slot := ORDER.find(who)
	if slot < 0 and who.is_empty():
		slot = NAMES.find(display)
	role = ORDER[slot] if slot >= 0 else ""
	portrait.visible = slot >= 0
	_left = 514 if portrait.visible else 146
	speaker.position.x = _left
	speaker.text = display
	words.offset_left = _left
	words.text = line
	words.add_theme_font_size_override("font_size", 28 if line.length() >= 75 or line.count("\n") > 1 else 33)
	queue_redraw()
	if slot < 0:
		return
	portrait.texture = FACES[0]
	portrait.frame = slot
	var sober := role == "npc_tao" and key != "e09_already_claimed"
	(portrait.material as ShaderMaterial).set_shader_parameter("reserve",1.0 if sober else 0.0)
	# 重话时只略微垂首、合眼。脸部轮廓与口型始终用静态立绘。
	var pause: bool = index in BEATS.get(key, [])
	_beat = create_tween()
	_beat.tween_interval(0.44 if pause else 1.64 + 0.11 * (slot % 4))
	if pause:
		_beat.tween_property(portrait,"position:y",77.0,0.20).set_trans(Tween.TRANS_SINE)
	_beat.tween_callback(_pose.bind(1))
	_beat.tween_interval(0.14 if pause else 0.09)
	_beat.tween_callback(_pose.bind(0))
	if pause:
		_beat.tween_property(portrait,"position:y",74.0,0.35).set_trans(Tween.TRANS_SINE)


func present_posthouse(display: String, line: String) -> void:
	present("", display, line, "", 0)
	var slot := INN_NAMES.find(display)
	if slot >= 0:
		portrait.texture = INN_FACES
		portrait.frame = slot
		portrait.visible = true
		_left = 514
		speaker.position.x = _left
		words.offset_left = _left
		(portrait.material as ShaderMaterial).set_shader_parameter("reserve",0.0)
		portrait.position.y = 82
		_beat = create_tween()
		_beat.tween_property(portrait, "position:y", 74.0, 0.24).set_trans(Tween.TRANS_SINE)
	# 长对白最多三行，给下方并排的行动选项留出间距。
	words.add_theme_font_size_override("font_size", 29 if line.length() > 68 else 32)
	words.add_theme_constant_override("line_spacing", 4)
	words.offset_right = -78
	words.offset_bottom = 233
	queue_redraw()


func _pose(which: int) -> void:
	portrait.texture = FACES[which]


func stop() -> void:
	portrait.position.y = 74
	if _beat != null:
		_beat.kill()
		_beat = null
