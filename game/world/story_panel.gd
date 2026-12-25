extends PanelContainer
## 正文一次显示。表情时序独立，随时可以推进对白。
const FACES := [
	preload("res://world/portraits.png"),
	preload("res://world/blink.png"),
	preload("res://world/reactions.png")
]
const ORDER := ["mc_shen", "npc_ajiu", "npc_tao", "npc_chen", "ally_su", "ally_lu", "npc_qin", "npc_xu", "npc_zhou"]
const NAMES := ["沈清尘", "阿九", "陶掌柜", "陈伯", "苏晚晴", "陆铮", "船娘秦婆", "许郎中", "周铁匠"]
const BEATS := {
	"e01_letter_pickup": [1], "e02_inn_delivery": [1], "e02_debt": [0],
	"e02_jest": [0], "e02_warning": [1], "e04_ambush_jade": [1],
	"e05_pole": [0], "e05_lu": [1], "e05_answer": [0],
	"e05_su": [1], "e05_ajiu": [0], "e05_oar": [1]
}
const GOLD := Color("#efcd88")
var role := ""
var speaker := Label.new()
var words := Label.new()
var buttons := HBoxContainer.new()
var portrait := Sprite2D.new()
var _beat: Tween
var _left := 0.0


func _ready() -> void:
	anchor_left = 0.02
	anchor_right = 0.98
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -258
	offset_bottom = -18
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var content := Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(content)
	content.add_child(portrait)
	portrait.hframes = 3
	portrait.vframes = 3
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.position = Vector2(223, 62)
	portrait.scale = Vector2.ONE * 0.92
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://world/portrait.gdshader")
	portrait.material = ink
	var serif := WuxiaTheme.serif_font()
	speaker.add_theme_font_override("font", serif)
	speaker.add_theme_color_override("font_color", GOLD)
	speaker.add_theme_font_size_override("font_size", 36)
	speaker.add_theme_constant_override("outline_size", 2)
	content.add_child(speaker)
	speaker.position.y = 21
	words.add_theme_color_override("font_color", Color("#fff5dc"))
	words.add_theme_font_size_override("font_size", 28)
	words.add_theme_constant_override("line_spacing", 7)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(words)
	words.anchor_right = 1.0
	words.offset_right = -60.0
	words.offset_top = 82
	words.offset_bottom = 176
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 14)
	content.add_child(buttons)
	buttons.anchor_right = 1.0
	buttons.offset_left = 42
	buttons.offset_right = -41
	buttons.offset_top = 169
	buttons.offset_bottom = 220


func _draw() -> void:
	if not is_node_ready():
		return
	var w := size.x
	var h := size.y
	# 烟墨底、薄金边。远山由静态折线组成，换说话人时才重画。
	draw_rect(Rect2(0, 0, w, h), Color("#241913f3"))
	var wash := Color("#5739238c")
	draw_polygon(PackedVector2Array([Vector2(0,0), Vector2(w,0), Vector2(w,h), Vector2(0,h)]),
			PackedColorArray([wash, Color("#48322051"), Color("#1d1611b8"), Color("#140e0aaa")]))
	for j in 3:
		var ridge := PackedVector2Array()
		for i in 88:
			var x := w * i / 87.0
			var y := h - (0.08 + pow(x/w, 5)) * (72 - j*15 + 22*sin(i*0.74+j*2.6) + 9*cos(1.73*i+j))
			ridge.append(Vector2(x, y))
		ridge.append(Vector2(w,h))
		ridge.append(Vector2(0,h))
		draw_colored_polygon(ridge, [Color("#916f4739"),Color("#936f4736"),Color("#180e09ae")][j])
	draw_rect(Rect2(0, 0, w, h), Color("#b99654b0"), false, 2)
	draw_line(Vector2(12,7),Vector2(w-12,7),Color("#ddb26d66"))
	draw_line(Vector2(12,h-7),Vector2(w-12,h-7),Color("#ddb26d66"))
	for at: Vector2 in [Vector2(13,13),Vector2(w-13,13),Vector2(13,h-13),Vector2(w-13,h-13)]:
		var xdir := 1 if at.x < w*0.5 else -1
		var ydir := 1 if at.y < h*0.5 else -1
		draw_polyline(PackedVector2Array([at+Vector2(0,24*ydir), at, at+Vector2(42*xdir,0)]), GOLD, 2)
		draw_rect(Rect2(at + Vector2(6*xdir,6*ydir)-Vector2(3,3),Vector2(6,6)),GOLD)
	if portrait.visible:
		draw_circle(Vector2(210,75), 157, Color("#dfb36732"))
		draw_arc(Vector2(210,75),161,-PI,0.2,80, Color("#e9bf72ac"),2,true)
	var start := _left + speaker.get_combined_minimum_size().x + 28
	var p := Vector2(start, 48)
	draw_colored_polygon(PackedVector2Array([p+Vector2.LEFT*7,p+Vector2.UP*6,p+Vector2.RIGHT*7,p+Vector2.DOWN*6]),GOLD)
	draw_line(p+Vector2.RIGHT*9,p+Vector2.RIGHT*214,Color("#d5ad636f"))


func present(who: String, display: String, line: String, key: String, index: int) -> void:
	stop()
	var slot := ORDER.find(who)
	if slot < 0 and who.is_empty():
		slot = NAMES.find(display)
	role = ORDER[slot] if slot >= 0 else ""
	portrait.visible = slot >= 0
	_left = 440 if portrait.visible else 78
	speaker.position.x = _left
	speaker.text = display
	words.offset_left = _left
	words.text = line
	queue_redraw()
	if slot < 0:
		return
	portrait.texture = FACES[0]
	portrait.frame = slot
	_beat = create_tween()
	if index in BEATS.get(key, []):
		_beat.tween_interval(0.31)
		_beat.tween_callback(_pose.bind(1))
		_beat.tween_interval(0.085)
		_beat.tween_callback(_pose.bind(2))
		_beat.tween_interval(1.65)
		_beat.tween_callback(_pose.bind(0))
	else:
		_beat.tween_interval(1.24)
		_beat.tween_callback(_pose.bind(1))
		_beat.tween_interval(0.10)
		_beat.tween_callback(_pose.bind(0))


func _pose(which: int) -> void:
	portrait.texture = FACES[which]


func stop() -> void:
	if _beat != null:
		_beat.kill()
		_beat = null
