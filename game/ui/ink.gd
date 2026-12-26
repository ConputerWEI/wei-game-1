extends RefCounted
## 行笔、描金和题字共用的静态绘制。控件尺寸、交互状态变化时才重画。
const BLACK := Color("#181813")
const GOLD := Color("#f4ce84")
const SILK := Color("#fff2d2")
const CINNABAR := Color("#96311d")

# 两种收笔各建一份单位网格。尺寸和墨色由画布传入，不为每个按钮重新裁三角形。
static var _strokes: Dictionary = {}


static func wash(c: Control, r: Rect2, color: Color, fade := false) -> void:
	if not _strokes.has(fade):
		_strokes[fade] = _brush(fade)
	var transform := Transform2D(Vector2(r.size.x,0),Vector2(0,r.size.y),r.position)
	c.draw_mesh(_strokes[fade],null,transform,color)


static func _add_stroke(arrays: Array, points: PackedVector2Array, colors: PackedColorArray) -> void:
	var triangles := Geometry2D.triangulate_polygon(points)
	if triangles.is_empty():
		return
	var first: int = arrays[Mesh.ARRAY_VERTEX].size()
	arrays[Mesh.ARRAY_VERTEX].append_array(points)
	arrays[Mesh.ARRAY_COLOR].append_array(colors)
	for index in triangles:
		arrays[Mesh.ARRAY_INDEX].append(first+index)


static func _brush(fade: bool) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array()
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray()
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array()
	var a := Vector2.ZERO
	var s := Vector2.ONE
	var color := Color.WHITE
	var tail := Color(color, 0.0 if fade else color.a*0.76)
	var points := PackedVector2Array([
		a+Vector2(0,s.y*0.14),a+s*Vector2(0.14,0.04),a+s*Vector2(0.74,0.02),
		a+s*Vector2(1.0,0.13),a+s*Vector2(0.96,0.50),a+s*Vector2(1,0.91),
		a+s*Vector2(0.74,0.94),a+s*Vector2(0.16,0.99),a+s*Vector2(0.015,0.91)])
	_add_stroke(arrays,points,PackedColorArray([color,color,color,tail,tail,tail,color,color,color]))
	for i in range(30):
		var t := (i+0.5)/30.0
		var x := 0.018*sin(i*45.1)+0.015
		var right := 0.91+0.09*cos(i*34.6)
		var p := a+s*Vector2(x,t)
		var q := a+s*Vector2(right,t-0.032+0.026*cos(i*21.1))
		var m := a+s*Vector2(0.68,t-0.012)
		var d := Vector2(0,s.y*(0.019+0.022*sin(i*11.2)))
		var pigment := Color(color,color.a*0.61)
		if d.y > 0.001:
			_add_stroke(arrays,PackedVector2Array([p,p+d,m+d,q,m]),PackedColorArray([pigment,pigment,pigment,Color(color,0),pigment]))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh


static func write(c: Control, at: Vector2, words: String, pt: int, tint := SILK, width := -1.0, regular := false, edge := 0) -> void:
	var font := WuxiaTheme.create_cjk_font() if regular else WuxiaTheme.title_font()
	var align := HORIZONTAL_ALIGNMENT_LEFT if width < 0 else HORIZONTAL_ALIGNMENT_CENTER
	if edge > 0:
		c.draw_string_outline(font,at,words,align,width,pt,edge,Color("#150e09df"))
	c.draw_string(font,at,words,align,width,pt,tint)

static func diamond(c: Control, at: Vector2, radius: float, fill: Color, border: Color, weight := 1.5) -> void:
	var path := PackedVector2Array()
	for v: Vector2 in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		path.append(at+v*radius)
	c.draw_colored_polygon(path,fill)
	path.append(path[0])
	c.draw_polyline(path,border,weight,true)

static func rule(c: Control, p: Vector2, length: float, color: Color = GOLD) -> void:
	c.draw_polygon(PackedVector2Array([p,p+Vector2(length,0),p+Vector2(0,2)]),PackedColorArray([color,Color(color,0.0),color]))

static func bare(b: Button) -> void:
	for k: String in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		b.add_theme_stylebox_override(k,StyleBoxEmpty.new())
		b.add_theme_color_override("font_color" if k == "normal" else "font_"+k+"_color",Color.TRANSPARENT)
	b.add_theme_font_size_override("font_size",1)
	b.add_theme_constant_override("outline_size",0)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE

static func action(b: Button, width: float, height := 60.0, pt := 28) -> void:
	bare(b)
	b.custom_minimum_size = Vector2(width,height)
	b.draw.connect(_draw_action.bind(b,pt))

static func _draw_action(b: Button, pt: int) -> void:
	var on := (b.is_hovered() or b.is_pressed()) and not b.disabled or b.has_focus()
	var y := b.size.y*0.5
	var tone := CINNABAR if on else Color("#2a281ff7")
	wash(b,Rect2(Vector2.ZERO,b.size),tone)
	var line := GOLD if on else Color("#bc9458")
	if b.disabled:
		line = Color("#7f7768")
	rule(b,Vector2(16,3),b.size.x-18,line)
	rule(b,Vector2(b.size.x-16,b.size.y-4),18-b.size.x,line)
	diamond(b,Vector2(20,y),6.5,line if on else BLACK,line)
	diamond(b,Vector2(b.size.x-20,y),6.5,line if on else BLACK,line)
	write(b,Vector2(0,y+pt*0.34),b.text,pt,SILK if on else (line if b.disabled else GOLD),b.size.x)
