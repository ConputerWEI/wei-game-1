extends RefCounted
const Seals := preload("res://ui/art_seals.gd")
const Cast := preload("res://world/wudang_cast.gd")
const Ink := preload("res://ui/ink.gd")
const HERO := preload("res://world/travellers.png")
const NIGHT := preload("res://world/wudang_tower.png")
const Bell := preload("res://world/bronze_bell.gd")
const DARK := Color("#111820f6")
const GOLD := Ink.GOLD
const SILK := Ink.SILK
const JADE := Color("#95decb")
const RED := Color("#ff9a7a")


static func actor(c: Control, id: String, p: Vector2, t: float, face_left := false, pose := "idle", zoom := 2.35) -> void:
	if id != "hero":
		Cast.draw(c,id,p,zoom,face_left,t,pose)
		return
	var frame := 2
	match pose:
		"fly": frame = 22
		"walk": frame = 20 + int(t*11) % 6
		"attack": frame = 40
		"cut": frame = 41
		"palm": frame = 3
		"climb": frame = 26 + int(t*11) % 6
		"descend": frame = 32 + int(t*11) % 6
		"slash","guard": frame = 42
		"block": frame = 39
		"hurt": frame = 45
	if pose != "fly":
		c.draw_set_transform(p,0,Vector2(1,0.19))
		c.draw_circle(Vector2.ZERO,zoom*21,Color("#0b111a86"))
	c.draw_set_transform(p.round(),0,Vector2(-zoom if face_left else zoom,zoom))
	var breathe := 1.0 + sin(t*3.6) * 0.012 if pose in ["idle","guard"] else 1.0
	c.draw_texture_rect_region(HERO,Rect2(-64,-76*breathe,128,80*breathe),Rect2((frame%8)*128,(frame>>3)*80,128,80))
	c.draw_set_transform(Vector2.ZERO)


static func night(c: Control, gap := 300.0, age := -1.0) -> void:
	c.draw_texture_rect(NIGHT,Rect2(0,0,1920,1080),false)
	c.draw_set_transform(Vector2(828,-47),0,Vector2.ONE*0.56)
	Bell.draw(c,gap,age,age >= 0)
	c.draw_set_transform(Vector2.ZERO)


static func action(c: Control, box: Rect2, label: String, highlight := false, pt := 28, seal := "", dim := false) -> void:
	var focus := not dim and (highlight or box.has_point(c.get_local_mouse_position()))
	c.draw_rect(box,Color("#84382aee") if focus else DARK)
	c.draw_rect(box.grow(-4),GOLD if focus else Color("#756d60" if dim else "#b18b5b"),false,1.6)
	var inset := 0
	if seal != "":
		inset = 65
		Seals.draw(c,seal,Vector2(box.position.x+40,box.get_center().y),54,focus,dim)
	var tint := SILK if focus else (Color("#b9b0a2") if dim else GOLD)
	Ink.write(c,Vector2(box.position.x+inset,box.get_center().y+pt*0.36),label,pt,tint,box.size.x-inset)


static func guide_tab(c: Control, box: Rect2, opened: bool, title: String) -> void:
	var hover := box.has_point(c.get_local_mouse_position())
	Ink.wash(c,box,Ink.CINNABAR if opened or hover else Color("#181b20d6"))
	Ink.write(c,box.position+Vector2(0,38),"F1   "+("收起" if opened else title),24,SILK if hover or opened else GOLD,box.size.x,true)
