extends Control
## 底栏只在当前行动人或生命变化时重绘，血量和架势与行动单位一致。
const PORTRAITS := preload("res://world/portraits.png")
const GOLD := Color("#e9c77f")
var _font := WuxiaTheme.create_cjk_font()
var _actor: Dictionary = {}


func _init() -> void:
	custom_minimum_size = Vector2(438, 128)
	mouse_filter = MOUSE_FILTER_IGNORE


func show_unit(unit: Dictionary) -> void:
	_actor = unit.duplicate()
	queue_redraw()


func _draw() -> void:
	if _actor.is_empty():
		return
	var idx: int = {"ally_lu":5,"ally_su":4}.get(_actor.sprite_role,0)
	var cell := PORTRAITS.get_size()/3.0
	var crop := Rect2(Vector2(idx%3, floori(idx/3.0))*cell + cell*Vector2(0.19,0.015),cell*0.62)
	draw_circle(Vector2(67,66),64,Color("#6e4931"))
	draw_arc(Vector2(67,66),63,-2.8,2.8,40,GOLD,2.0,true)
	draw_texture_rect_region(PORTRAITS, Rect2(4,3,127,124),crop)
	draw_string(_font, Vector2(151,35),_actor.name,HORIZONTAL_ALIGNMENT_LEFT,245,28,GOLD)
	_meter(71,"气血",_actor.hp,_actor.max_hp,Color("#dc674a"))
	_meter(110,"架势",_actor.posture,_actor.max_posture,Color("#d7a84f"))
	draw_line(Vector2(430,8),Vector2(430,121),Color("#b7985766"),1.0)


func _meter(y: float, title: String, current: int, limit: int, color: Color) -> void:
	draw_string(_font,Vector2(151,y),title,HORIZONTAL_ALIGNMENT_LEFT,56,19,Color("#e7d7b7"))
	draw_rect(Rect2(205,y-14,120,9),Color("#584332"))
	draw_rect(Rect2(205,y-14,120*clampf(float(current)/maxi(1,limit),0,1),9),color)
	draw_string(_font,Vector2(328,y),"%d / %d" % [current,limit],HORIZONTAL_ALIGNMENT_RIGHT,90,18,Color("#fbeccf"))
