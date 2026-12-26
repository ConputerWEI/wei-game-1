extends Control
## 木台只在换位、选轻功或换拨时重画。光标、人物与钟槌由上一层独立演出。
const Battle := preload("res://systems/wudang_battle.gd")
const Paint := preload("res://world/wudang_paint.gd")
const Mooring := preload("res://world/mooring.gd")
const Wind := preload("res://world/flight_ink.gd")
const SIZE := Vector2(116,68)
const START := Vector2(90,318)
const GREEN := Color("#98f7e4")
var choices: Dictionary
var enemy: Vector2i
var aiming := false


static func point(cell: Vector2i) -> Vector2:
	return START + (Vector2(cell)+Vector2(0.5,0.80))*SIZE


static func tile(pos: Vector2) -> Vector2i:
	return Vector2i(((pos-START)/SIZE).floor())


static func box(cell: Vector2i) -> Rect2:
	return Rect2(START+Vector2(cell)*SIZE,SIZE).grow(-2)


func layout(cells: Dictionary, foe: Vector2i, airborne: bool) -> void:
	choices = cells
	enemy = foe
	aiming = airborne
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(Paint.NIGHT,Rect2(0,0,1920,1080),false)
	var area := Rect2(START,Vector2(Battle.BOARD.size)*SIZE)
	draw_rect(area,Color("#100f1a38"))
	draw_rect(area.grow(3),Color("#e7bd7b82"),false,2)
	var lines := PackedVector2Array()
	for x in range(1,Battle.BOARD.size.x):
		var p := START+Vector2(x*SIZE.x,0)
		lines.append(p)
		lines.append(p+Vector2(0,area.size.y))
	for y in range(1,Battle.BOARD.size.y):
		var p := START+Vector2(0,y*SIZE.y)
		lines.append(p)
		lines.append(p+Vector2(area.size.x,0))
	draw_multiline(lines,Color("#f4d89d43"),1.35)
	var bounds := PackedVector2Array()
	for cell: Vector2i in choices:
		var r := box(cell)
		draw_rect(r,Color("#2bafa443") if aiming else Color("#528da33c"))
		if aiming:
			draw_circle(r.get_center(),3.2,Color("#b8ffeaad"))
		for d: Vector2i in Battle.AHEAD:
			if choices.has(cell+d):
				continue
			var pos := r.get_center()+Vector2(d)*SIZE*0.5
			var tangent := Vector2(-d.y,d.x)*SIZE*0.5
			bounds.append(pos+tangent)
			bounds.append(pos-tangent)
	if not bounds.is_empty():
		draw_multiline(bounds,GREEN if aiming else Color("#9cc8d598"),2.3)
	for x in range(enemy.x,Battle.BOARD.end.x):
		var r := box(Vector2i(x,enemy.y))
		draw_rect(r,Color("#b232227a"))
		if x > enemy.x and x < Battle.GOAL_X:
			var mid := r.get_center()
			draw_polyline(PackedVector2Array([mid+Vector2(-10,-10),mid+Vector2(8,0),mid+Vector2(-10,10)]),Paint.RED,3,true)
	for post: Vector2i in Battle.POSTS:
		Mooring.post(self,point(post),post.x > 7 or (post.x == 6 and post.y == 5))


static func trace(c: Control, a: Vector2, b: Vector2, t: float) -> void:
	for i in range(1,16):
		var k := i/16.0
		var strength := 0.33+0.64*pow(sin(PI*(k-t*1.45)),4)
		var at := a.lerp(b,k)-Vector2(0,sin(PI*k)*64)
		c.draw_circle(at,3.5,Color("#162923a6"))
		c.draw_circle(at,2.3,Color(GREEN,strength))
	var end := b-Vector2(0,17)
	c.draw_set_transform(end,0,Vector2(1,0.44))
	c.draw_circle(Vector2.ZERO,39,Color("#85fcdf54"))
	c.draw_arc(Vector2.ZERO,41,0,TAU,32,GREEN,4,true)
	c.draw_set_transform(Vector2.ZERO)
