extends Control
## 地名属于到达那一刻。只认脚下位置与实际换景，镜头、任务刷新和菜单不触发。
const Ink := preload("res://ui/ink.gd")
const FADE_IN := 0.34
const HOLD := 1.66
const LIFE := FADE_IN + HOLD + 0.72
const INN := "陶记客栈"
const TOWN := "青溪镇"
const AREAS := {
	INN: Rect2(-2.9,-3.0,5.65,4.85),
	"镇外驿站": Rect2(4.18,-3.0,5.66,4.37),
	"周氏铁匠铺": Rect2(-15.0,3.67,10.44,5.34),
	"许氏医馆": Rect2(1.62,4.18,12.64,4.84)
}
var text := ""
var _current := ""
var _candidate := ""
var _dwell := 0.0
var _age := LIFE
var _scene_id := 0
var _away := 0.0
var _last_place := ""
var _first := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left = -285
	offset_right = 285
	offset_top = 16
	offset_bottom = 141
	hide()


func _town_region(feet: Vector3) -> String:
	var at := Vector2(feet.x,feet.z)
	# 离场线比进场线宽。驿站以伏击触发的位置为界，南街按店门与店主所在的范围。
	if AREAS.has(_current) and AREAS[_current].grow(0.62).has_point(at):
		return _current
	for key: String in AREAS:
		if AREAS[key].has_point(at):
			return key
	return ""


func _arrive(place: String) -> void:
	_current = place
	_candidate = ""
	_dwell = 0.0
	if place.is_empty():
		return
	if place == _last_place and _away < 0.65:
		_away = 0.0
		return
	text = place
	_last_place = place
	_away = 0.0
	_age = 0.0
	modulate.a = 0
	show()
	queue_redraw()


func clear() -> void:
	hide()
	_current = ""
	_candidate = ""
	_last_place = ""
	_age = LIFE
	_dwell = 0.0
	_scene_id = 0


func visit(scene: Node, map: String, delta: float, covered: bool) -> void:
	if not is_instance_valid(scene) or map not in ["qixi_town","qixi_bamboo","posthouse","wudang","luoyang"]:
		if _scene_id:
			clear()
		return
	# 换景时任务状态可能比场景先更新一帧，不能把过场或其他据点当作镇子。
	if map == "qixi_town" and (not "player_body" in scene or not is_instance_valid(scene.player_body)):
		clear()
		return
	if map == "posthouse" and (not "_scene" in scene or not scene._scene is String):
		clear()
		return
	if _scene_id != scene.get_instance_id():
		clear()
		_scene_id = scene.get_instance_id()
		_first = true
	var desired := ""
	match map:
		"qixi_town":
			desired = _town_region(scene.player_body.position)
			if _first and desired.is_empty():
				_arrive(TOWN)
		"qixi_bamboo":
			desired = "雁回渡"
		"posthouse":
			desired = "三汊驿" if scene._scene == "驿馆" else scene._scene
		"wudang":
			desired = preload("res://ui/quest_guide.gd").wudang_place()
		"luoyang":
			desired = "洛阳票号"
	if desired != _last_place:
		_away += delta
	if desired != _current:
		if desired != _candidate:
			_candidate = desired
			_dwell = 0.0
		_dwell += delta
		if (_first and not desired.is_empty()) or map != "qixi_town" or _dwell >= (0.32 if desired.is_empty() else 0.14):
			_arrive(desired)
	else:
		_candidate = ""
		_dwell = 0.0
	_first = false
	if _age >= LIFE:
		return
	if covered:
		hide()
		_age = LIFE
		return
	_age = minf(LIFE, _age + delta)
	var enter := smoothstep(0.0,FADE_IN,_age)
	var leave := smoothstep(FADE_IN+HOLD,LIFE,_age)
	modulate.a = enter * (1.0-leave)
	position.y = roundf(16 + 7*(1.0-enter) - 4*leave)
	if _age >= LIFE:
		hide()


func _draw() -> void:
	# 题字不挡屋檐。墨影只托住笔画，左右各一笔淡金收锋。
	var center := size.x * 0.5
	var font := WuxiaTheme.title_font()
	var face := Color("#fff5d9")
	var gold := Color("#ebc27b")
	var stride := 62.0
	var half := text.length()*stride*0.5
	# 薄阴在亮瓦与灯火上托住笔画，向四周消散，没有矩形底板。
	draw_set_transform(Vector2(center,51),0,Vector2((half+95)/72.0,1))
	for radius: int in range(70,14,-5):
		draw_circle(Vector2.ZERO,radius,Color(0.04,0.028,0.012,0.052))
	draw_set_transform(Vector2.ZERO)
	for i in text.length():
		var at := Vector2(center-half+i*stride,68)
		draw_string_outline(font,at+Vector2.DOWN*2,text[i],HORIZONTAL_ALIGNMENT_CENTER,stride,51,13,Color("#14100970"))
		draw_string_outline(font,at,text[i],HORIZONTAL_ALIGNMENT_CENTER,stride,51,5,Color("#17120de8"))
		draw_string(font,at,text[i],HORIZONTAL_ALIGNMENT_CENTER,stride,51,face)
	for side: int in [-1,1]:
		var p := Vector2(center+side*10,88)
		Ink.rule(self,p+Vector2.DOWN,side*(half+75),Color("#241205cb"))
		Ink.rule(self,p,side*(half+75),gold)
	Ink.diamond(self,Vector2(center,89),6.5,Ink.CINNABAR,gold,1.4)
