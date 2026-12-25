extends RefCounted

## 原创 48×64 像素角色 Sprite 与叙事道具生成器（T1-14b · 第三轮精修）。
## 告别方块人正视镜头：
## - 沈清尘（3/4 背影朝向客栈窗台）：高马尾、青蓝飘带、束腰短衫、斜挎旧信囊、伸手递讣帖；
## - 端面伙计（向左 3/4 侧身行进）：端着带精致像素热气的面碗；
## - 伞贩（宽檐斗笠侧身坐修墨青小伞）；
## - 陶掌柜（立于敞窗内堂，笑容亲和，绝不遮挡窗台白碗/缺口碗/湿拓印）。

const CHAR_W: int = 48
const CHAR_H: int = 64
const PIXEL_SIZE: float = 1.0 / 32.0
const INK: Color = Color(0.08, 0.09, 0.12, 1.0)
const SKIN_LIGHT: Color = Color(0.95, 0.80, 0.67, 1.0)
const SKIN_SHADE: Color = Color(0.76, 0.59, 0.47, 1.0)
const HAIR_DARK: Color = Color(0.12, 0.11, 0.15, 1.0)


static func create_actor_node(role_id: String, tex: Texture2D, shadow_mat: Material) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Actor_" + role_id
	var sp: Sprite3D = Sprite3D.new()
	sp.name = "Sprite"
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = true
	sp.pixel_size = PIXEL_SIZE
	sp.position = Vector3(0.0, float(CHAR_H) * PIXEL_SIZE * 0.5, 0.0)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(sp)

	var shadow: MeshInstance3D = MeshInstance3D.new()
	var sq: QuadMesh = QuadMesh.new()
	sq.size = Vector2(0.95, 0.56)
	shadow.mesh = sq
	shadow.material_override = shadow_mat
	shadow.rotation_degrees.x = -90.0
	shadow.position = Vector3(0.0, 0.02, 0.0)
	root.add_child(shadow)
	return root


static func build_character_textures() -> Dictionary:
	return {
		"mc_shen_idle": _gen_shen_back("idle"),
		"mc_shen_walk_a": _gen_shen_back("walk_a"),
		"mc_shen_walk_b": _gen_shen_back("walk_b"),
		"mc_shen_deliver": _gen_shen_back("deliver"),
		"npc_tao_laugh": _gen_tao("laugh"),
		"npc_tao_flip": _gen_tao("flip"),
		"npc_tao_tidy": _gen_tao("tidy"),
		"npc_waiter_a": _gen_waiter_side("walk_a"),
		"npc_waiter_b": _gen_waiter_side("walk_b"),
		"clue_umbrella_mend": _gen_umbrella_peddler("mend"),
		"clue_umbrella_turn": _gen_umbrella_peddler("turn"),
		"npc_chen": _gen_side_actor("npc_chen"),
		"npc_ajiu_a": _gen_side_actor("npc_ajiu_a"),
		"ally_su": _gen_side_actor("ally_su"),
		"ally_lu_spear": _gen_side_actor("ally_lu_spear"),
		"npc_child_idle": _gen_child("idle"),
		"npc_child_dodge": _gen_child("dodge")
	}


## 沈清尘：3/4 背影朝向右上方客栈窗台（高马尾 + 青蓝飘带 + 束腰 + 斜挎旧信囊 + 递讣帖）
static func _gen_shen_back(pose: String) -> ImageTexture:
	var img: Image = Image.create(CHAR_W, CHAR_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bob: int = -1 if pose == "walk_a" else 0
	var leg_l: int = 2 if pose == "walk_a" else (-1 if pose == "walk_b" else 0)
	var indigo: Color = Color(0.20, 0.34, 0.52)
	var indigo_hi: Color = Color(0.32, 0.49, 0.68)
	var indigo_sh: Color = Color(0.12, 0.22, 0.35)
	var leather: Color = Color(0.56, 0.37, 0.20)
	var leather_hi: Color = Color(0.74, 0.52, 0.28)
	var ribbon: Color = Color(0.28, 0.62, 0.84)

	# 1. 双腿与靴子
	_rect(img, 20 + leg_l, 45 + bob, 23 + leg_l, 55, Color(0.18, 0.20, 0.25))
	_rect(img, 26 - leg_l, 45 + bob, 29 - leg_l, 55, Color(0.14, 0.16, 0.21))
	_rect(img, 19 + leg_l, 55, 24 + leg_l, 58, Color(0.15, 0.11, 0.09))
	_rect(img, 26 - leg_l, 55, 31 - leg_l, 58, Color(0.13, 0.09, 0.08))

	# 2. 束腰短衫与下摆（微喇剪影，不再是直筒方块）
	_rect(img, 17, 40 + bob, 31, 47 + bob, indigo)
	_rect(img, 16, 44 + bob, 32, 48 + bob, indigo_sh)
	_rect(img, 19, 25 + bob, 30, 36 + bob, indigo)
	_rect(img, 19, 25 + bob, 22, 35 + bob, indigo_hi)
	_rect(img, 27, 25 + bob, 30, 36 + bob, indigo_sh)
	# 素白窄领边
	_rect(img, 21, 24 + bob, 28, 25 + bob, Color(0.86, 0.86, 0.84))
	# 束腰深带
	_rect(img, 19, 36 + bob, 30, 39 + bob, Color(0.12, 0.14, 0.18))
	_rect(img, 22, 36 + bob, 26, 38 + bob, Color(0.32, 0.44, 0.56))

	# 3. 斜挎棕皮旧信囊（斜带过肩 + 鼓囊贴于后腰左侧）
	_line(img, 28, 25 + bob, 18, 39 + bob, Color(0.40, 0.26, 0.15))
	_line(img, 29, 25 + bob, 19, 39 + bob, Color(0.52, 0.34, 0.19))
	_rect(img, 14, 34 + bob, 22, 44 + bob, leather)
	_rect(img, 14, 34 + bob, 22, 37 + bob, leather_hi)
	_rect(img, 17, 38 + bob, 19, 40 + bob, Color(0.86, 0.72, 0.36)) # 铜扣

	# 4. 手臂与右手递出的红封讣帖
	_rect(img, 15, 27 + bob, 18, 36 + bob, indigo_sh)
	if pose == "deliver":
		_line(img, 30, 27 + bob, 36, 26 + bob, indigo_hi)
		_line(img, 30, 28 + bob, 36, 27 + bob, indigo_hi)
		_line(img, 30, 29 + bob, 36, 28 + bob, indigo)
		_rect(img, 36, 26 + bob, 38, 28 + bob, SKIN_LIGHT)
		# 白信封 + 朱红封泥
		_rect(img, 38, 24 + bob, 44, 29 + bob, Color(0.95, 0.94, 0.90))
		_rect(img, 40, 26 + bob, 42, 27 + bob, Color(0.76, 0.20, 0.16))
	else:
		_rect(img, 30, 27 + bob, 33, 36 + bob, indigo)
		_rect(img, 31, 36 + bob, 33, 38 + bob, SKIN_LIGHT)

	# 5. 侧后脑勺（仅右脸颊露微肤色）+ 高马尾 + 随风向左飘扬的青蓝长飘带
	_rect(img, 20, 12 + bob, 29, 23 + bob, HAIR_DARK)
	_rect(img, 27, 15 + bob, 30, 22 + bob, SKIN_LIGHT)
	# 高马尾发髻
	_rect(img, 18, 7 + bob, 24, 13 + bob, HAIR_DARK)
	_rect(img, 15, 9 + bob, 19, 17 + bob, HAIR_DARK)
	_rect(img, 20, 9 + bob, 23, 12 + bob, Color(0.28, 0.30, 0.38)) # 发色高光
	# 青蓝飘带（向左轻飘）
	_line(img, 18, 12 + bob, 10, 18 + bob, ribbon)
	_line(img, 18, 13 + bob, 9, 20 + bob, ribbon.darkened(0.18))
	_line(img, 10, 18 + bob, 6, 24 + bob, ribbon)
	_line(img, 9, 20 + bob, 5, 26 + bob, ribbon.darkened(0.22))

	_apply_outline(img)
	return ImageTexture.create_from_image(img)


## 陶掌柜（立于敞窗内堂，半身清楚露出）
static func _gen_tao(pose: String) -> ImageTexture:
	var img: Image = Image.create(CHAR_W, CHAR_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var robe: Color = Color(0.42, 0.28, 0.18)
	var apron: Color = Color(0.76, 0.32, 0.20)
	_rect(img, 15, 25, 33, 52, robe)
	_rect(img, 18, 30, 30, 52, apron)
	_line(img, 20, 24, 24, 30, Color(0.90, 0.86, 0.76))
	_line(img, 28, 24, 24, 30, Color(0.90, 0.86, 0.76))
	_rect(img, 12, 27, 16, 38, robe)
	_rect(img, 32, 27, 36, 38, robe.darkened(0.15))
	if pose == "flip":
		_rect(img, 35, 31, 41, 35, Color(0.96, 0.95, 0.92))
	# 圆润笑脸与发髻
	_rect(img, 18, 11, 30, 24, SKIN_LIGHT)
	_rect(img, 26, 12, 30, 23, SKIN_SHADE)
	_rect(img, 17, 9, 31, 14, HAIR_DARK)
	_rect(img, 21, 5, 27, 9, HAIR_DARK)
	# 弯眉笑眼与短须
	_rect(img, 20, 17, 22, 17, INK)
	_rect(img, 26, 17, 28, 17, INK)
	_rect(img, 21, 20, 27, 21, Color(0.24, 0.16, 0.12))
	_apply_outline(img)
	return ImageTexture.create_from_image(img)


## 端面伙计：向左 3/4 侧身迈步，捧热气面碗
static func _gen_waiter_side(pose: String) -> ImageTexture:
	var img: Image = Image.create(CHAR_W, CHAR_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bob: int = -1 if pose == "walk_a" else 0
	var stride: int = 4 if pose == "walk_a" else -3
	var tunic: Color = Color(0.62, 0.50, 0.36)
	var tunic_sh: Color = Color(0.44, 0.34, 0.24)
	# 迈步双腿
	_rect(img, 21 - stride, 44 + bob, 24 - stride, 55, Color(0.32, 0.28, 0.24))
	_rect(img, 25 + stride, 44 + bob, 28 + stride, 55, Color(0.24, 0.20, 0.17))
	_rect(img, 19 - stride, 55, 24 - stride, 58, Color(0.14, 0.11, 0.09))
	_rect(img, 24 + stride, 55, 29 + stride, 58, Color(0.14, 0.11, 0.09))
	# 侧身短衫与围带
	_rect(img, 19, 25 + bob, 30, 44 + bob, tunic)
	_rect(img, 26, 26 + bob, 30, 44 + bob, tunic_sh)
	_rect(img, 19, 36 + bob, 30, 39 + bob, Color(0.28, 0.20, 0.14))
	# 前伸双臂托碗
	_rect(img, 11, 29 + bob, 21, 33 + bob, tunic)
	_rect(img, 8, 30 + bob, 11, 32 + bob, SKIN_LIGHT)
	# 托盘与热面碗
	_rect(img, 5, 29 + bob, 16, 31 + bob, Color(0.42, 0.28, 0.16))
	_rect(img, 7, 25 + bob, 14, 29 + bob, Color(0.96, 0.95, 0.91))
	_rect(img, 8, 25 + bob, 13, 26 + bob, Color(0.86, 0.72, 0.40))
	# 朝左 3/4 侧脸 + 红绳圆髻
	_rect(img, 18, 13 + bob, 28, 24 + bob, SKIN_LIGHT)
	_rect(img, 22, 11 + bob, 31, 20 + bob, HAIR_DARK)
	_rect(img, 27, 10 + bob, 33, 16 + bob, HAIR_DARK)
	_rect(img, 26, 11 + bob, 27, 14 + bob, Color(0.76, 0.22, 0.18)) # 红发绳
	img.set_pixel(20, 18 + bob, INK)
	img.set_pixel(21, 18 + bob, INK)
	_apply_outline(img)
	return ImageTexture.create_from_image(img)


## 伞贩：宽檐斗笠侧坐修伞（Shot-01），转身收伞露木钱匣（Shot-01b）
static func _gen_umbrella_peddler(pose: String) -> ImageTexture:
	var img: Image = Image.create(CHAR_W, CHAR_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var coat: Color = Color(0.28, 0.30, 0.32)
	var coat_sh: Color = Color(0.18, 0.20, 0.22)
	if pose == "mend":
		# 屈膝坐姿低矮剪影
		_rect(img, 18, 42, 31, 51, Color(0.18, 0.20, 0.24))
		_rect(img, 22, 50, 29, 55, Color(0.14, 0.11, 0.09))
		_rect(img, 16, 28, 30, 44, coat)
		_rect(img, 24, 29, 30, 44, coat_sh)
		_rect(img, 27, 34, 34, 38, SKIN_LIGHT) # 伸手补伞骨
		_rect(img, 18, 19, 28, 28, SKIN_SHADE)
		# 白须
		_rect(img, 25, 25, 29, 31, Color(0.76, 0.77, 0.78))
		# 宽檐斗笠（压低）
		_rect(img, 8, 17, 36, 20, Color(0.46, 0.36, 0.22))
		_rect(img, 13, 13, 31, 17, Color(0.56, 0.45, 0.28))
		_rect(img, 18, 11, 26, 13, Color(0.64, 0.52, 0.34))
	else:
		# 起身收伞带钱匣离去
		_rect(img, 19, 44, 23, 55, Color(0.16, 0.18, 0.22))
		_rect(img, 26, 44, 30, 55, Color(0.12, 0.14, 0.18))
		_rect(img, 17, 25, 31, 44, coat)
		_rect(img, 32, 22, 39, 48, Color(0.10, 0.22, 0.26)) # 折伞
		_rect(img, 10, 32, 17, 39, Color(0.42, 0.25, 0.14)) # 木钱匣
		_rect(img, 18, 14, 29, 24, SKIN_SHADE)
		_rect(img, 9, 12, 37, 15, Color(0.46, 0.36, 0.22))
		_rect(img, 14, 9, 32, 12, Color(0.56, 0.45, 0.28))
		_rect(img, 19, 7, 27, 9, Color(0.64, 0.52, 0.34))
	_apply_outline(img)
	return ImageTexture.create_from_image(img)


## 陈伯、阿九、苏晚晴、陆铮（精细剪影与 3/4 站姿）
static func _gen_side_actor(key: String) -> ImageTexture:
	var img: Image = Image.create(CHAR_W, CHAR_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var robe: Color = Color(0.32, 0.35, 0.40)
	var robe_hi: Color = Color(0.46, 0.49, 0.55)
	var trim: Color = Color(0.84, 0.84, 0.80)
	match key:
		"ally_su":
			robe = Color(0.84, 0.88, 0.89); robe_hi = Color(0.96, 0.98, 0.99); trim = Color(0.28, 0.60, 0.50)
		"ally_lu_spear":
			robe = Color(0.49, 0.27, 0.18); robe_hi = Color(0.66, 0.38, 0.25); trim = Color(0.78, 0.20, 0.16)
		"npc_ajiu_a":
			robe = Color(0.36, 0.41, 0.34); robe_hi = Color(0.49, 0.54, 0.45); trim = Color(0.88, 0.84, 0.76)

	# 陆铮背负七道豁口长枪与红缨
	if key == "ally_lu_spear":
		_line(img, 36, 4, 11, 56, Color(0.38, 0.27, 0.18))
		_line(img, 37, 4, 12, 56, Color(0.58, 0.42, 0.26))
		_rect(img, 34, 2, 38, 8, Color(0.82, 0.86, 0.90))
		_rect(img, 31, 7, 35, 14, Color(0.84, 0.18, 0.16))
	elif key == "ally_su":
		# 青绿药囊
		_rect(img, 28, 32, 35, 41, Color(0.22, 0.54, 0.44))
		_rect(img, 29, 33, 33, 36, Color(0.38, 0.72, 0.60))

	_rect(img, 19, 44, 23, 55, Color(0.18, 0.20, 0.24))
	_rect(img, 25, 44, 29, 55, Color(0.14, 0.16, 0.20))
	_rect(img, 18, 55, 23, 58, Color(0.13, 0.10, 0.08))
	_rect(img, 25, 55, 30, 58, Color(0.12, 0.09, 0.07))
	_rect(img, 17, 25, 31, 44, robe)
	_rect(img, 18, 25, 22, 42, robe_hi)
	_line(img, 20, 24, 24, 30, trim)
	_line(img, 28, 24, 24, 30, trim)
	_rect(img, 17, 36, 31, 39, Color(0.15, 0.13, 0.12))
	if key == "ally_su":
		_rect(img, 15, 41, 33, 55, robe)
		_rect(img, 16, 41, 21, 54, robe_hi)
		_rect(img, 15, 53, 33, 55, trim)

	if key == "npc_chen":
		# 陈伯横袖 sweep 动作
		_rect(img, 6, 26, 17, 34, robe_hi)
		_rect(img, 31, 27, 36, 37, robe)
	elif key == "npc_ajiu_a":
		_rect(img, 13, 28, 17, 37, trim)
		_line(img, 31, 30, 42, 35, Color(0.68, 0.50, 0.28)) # 筷子
	else:
		_rect(img, 14, 27, 17, 37, robe_hi)
		_rect(img, 31, 27, 34, 37, robe)

	_rect(img, 19, 12, 29, 23, SKIN_LIGHT)
	_rect(img, 26, 13, 29, 23, SKIN_SHADE)
	if key == "npc_chen":
		var silver: Color = Color(0.76, 0.78, 0.80)
		_rect(img, 18, 9, 30, 14, silver)
		_rect(img, 22, 6, 27, 9, silver)
		_rect(img, 22, 22, 26, 27, silver)
	elif key == "ally_su":
		_rect(img, 17, 10, 31, 16, HAIR_DARK)
		_rect(img, 16, 15, 19, 29, HAIR_DARK)
		_rect(img, 29, 15, 32, 29, HAIR_DARK)
		_rect(img, 20, 6, 28, 10, HAIR_DARK)
		_line(img, 16, 8, 32, 8, Color(0.46, 0.82, 0.70)) # 玉簪
	else:
		_rect(img, 18, 10, 30, 14, HAIR_DARK)
		_rect(img, 21, 6, 27, 10, HAIR_DARK)
		if key == "ally_lu_spear":
			_rect(img, 19, 9, 29, 10, Color(0.80, 0.20, 0.16))
		elif key == "npc_ajiu_a":
			_rect(img, 18, 12, 30, 15, Color(0.90, 0.87, 0.80))
			_rect(img, 21, 13, 23, 14, Color(0.68, 0.20, 0.16))
	_rect(img, 21, 18, 21, 19, INK)
	_rect(img, 27, 18, 27, 19, INK)
	_apply_outline(img)
	return ImageTexture.create_from_image(img)


static func _gen_child(pose: String) -> ImageTexture:
	var img: Image = Image.create(CHAR_W, CHAR_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var lift: int = 4 if pose == "dodge" else 0
	var jacket: Color = Color(0.66, 0.36, 0.24)
	_rect(img, 19, 46, 23, 56 - lift, Color(0.24, 0.26, 0.32))
	_rect(img, 25, 46, 29, 56, Color(0.20, 0.22, 0.28))
	_rect(img, 18, 33, 30, 47, jacket)
	_rect(img, 19, 34, 22, 46, jacket.lightened(0.14))
	_rect(img, 15, 34, 18, 43, jacket)
	_rect(img, 30, 34, 33, 43, jacket.darkened(0.14))
	_rect(img, 19, 21, 29, 32, SKIN_LIGHT)
	_rect(img, 18, 19, 30, 23, HAIR_DARK)
	_rect(img, 21, 16, 27, 19, HAIR_DARK)
	img.set_pixel(22, 26, INK)
	img.set_pixel(26, 26, INK)
	_apply_outline(img)
	return ImageTexture.create_from_image(img)


static func _apply_outline(img: Image) -> void:
	var copy: Image = img.duplicate() as Image
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y: int in range(h):
		for x: int in range(w):
			if copy.get_pixel(x, y).a > 0.1:
				continue
			for off: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + off.x
				var ny: int = y + off.y
				if nx >= 0 and nx < w and ny >= 0 and ny < h and copy.get_pixel(nx, ny).a > 0.1:
					img.set_pixel(x, y, INK)
					break


static func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
	for y: int in range(maxi(0, y0), mini(img.get_height(), y1 + 1)):
		for x: int in range(maxi(0, x0), mini(img.get_width(), x1 + 1)):
			img.set_pixel(x, y, col)


static func _line(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
	var steps: int = maxi(absi(x1 - x0), absi(y1 - y0))
	if steps == 0:
		if x0 >= 0 and x0 < img.get_width() and y0 >= 0 and y0 < img.get_height():
			img.set_pixel(x0, y0, col)
		return
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var px: int = int(round(lerpf(float(x0), float(x1), t)))
		var py: int = int(round(lerpf(float(y0), float(y1), t)))
		if px >= 0 and px < img.get_width() and py >= 0 and py < img.get_height():
			img.set_pixel(px, py, col)


## 叙事道具：完整白碗（正/倒扣）、碎瓷片、缺口白碗+筷子、湿拓印+镇纸、细腻半透明热气片。
static func build_narrative_props(sill_pos: Vector3, steam_mat: Material) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "NarrativeProps"

	var porcelain_mat: StandardMaterial3D = StandardMaterial3D.new()
	porcelain_mat.albedo_color = Color(0.92, 0.92, 0.90)
	porcelain_mat.roughness = 0.24

	var chopstick_mat: StandardMaterial3D = StandardMaterial3D.new()
	chopstick_mat.albedo_color = Color(0.56, 0.38, 0.20)
	chopstick_mat.roughness = 0.58

	# 1. 完整白碗（放窗台右侧，绝不被陶掌柜遮挡）
	var bowl_whole: Node3D = Node3D.new()
	bowl_whole.position = sill_pos + Vector3(0.52, 0.14, 0.08)
	var bc: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.26
	cm.bottom_radius = 0.14
	cm.height = 0.26
	cm.radial_segments = 16
	bc.mesh = cm
	bc.material_override = porcelain_mat
	bowl_whole.add_child(bc)
	root.add_child(bowl_whole)

	# 2. 碎瓷片（窗台与下方石阶散落）
	var shards: Node3D = Node3D.new()
	shards.position = sill_pos + Vector3(0.45, 0.02, 0.12)
	for so: Array in [
		[Vector3(-0.32, 0.02, 0.08), 0.24, 12.0],
		[Vector3(0.06, 0.02, 0.14), 0.20, -28.0],
		[Vector3(0.32, 0.02, -0.02), 0.22, 44.0],
		[Vector3(-0.52, -1.33, 1.05), 0.26, 18.0],
		[Vector3(-0.08, -1.33, 1.24), 0.22, -34.0],
		[Vector3(0.34, -1.33, 0.96), 0.24, 62.0]
	]:
		var sh: MeshInstance3D = MeshInstance3D.new()
		var sb: BoxMesh = BoxMesh.new()
		sb.size = Vector3(float(so[1]), 0.03, float(so[1]) * 0.72)
		sh.mesh = sb
		sh.material_override = porcelain_mat
		sh.position = so[0]
		sh.rotation_degrees = Vector3(6.0, float(so[2]), 12.0)
		shards.add_child(sh)
	root.add_child(shards)

	# 3. 缺口白碗 + 筷子（仅 Shot-03 守渡回镇可见）
	var bowl_chipped: Node3D = Node3D.new()
	bowl_chipped.position = sill_pos + Vector3(0.50, 0.16, 0.10)
	var c_img: Image = Image.create(48, 36, false, Image.FORMAT_RGBA8)
	c_img.fill(Color(0, 0, 0, 0))
	for y: int in range(36):
		for x: int in range(48):
			var dx: float = (float(x) - 24.0) / 18.0
			var dy: float = (float(y) - 18.0) / 13.0
			if dy >= -0.55 and dy <= 0.88 and absf(dx) <= 0.95 - maxf(0.0, dy) * 0.42:
				if x >= 29 and x <= 39 and y >= 9 and y <= 18:
					continue
				var shade: Color = Color(0.96, 0.96, 0.93) if x < 26 else Color(0.78, 0.81, 0.84)
				if y <= 12:
					shade = Color(0.68, 0.76, 0.84)
				c_img.set_pixel(x, y, shade)
	_apply_outline(c_img)
	var chip_sp: Sprite3D = Sprite3D.new()
	chip_sp.texture = ImageTexture.create_from_image(c_img)
	chip_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	chip_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	chip_sp.pixel_size = 0.017
	chip_sp.position = Vector3(0.0, 0.15, 0.0)
	bowl_chipped.add_child(chip_sp)
	for ky: float in [0.0, 0.06]:
		var stick: MeshInstance3D = MeshInstance3D.new()
		var stm: BoxMesh = BoxMesh.new()
		stm.size = Vector3(0.72, 0.036, 0.036)
		stick.mesh = stm
		stick.material_override = chopstick_mat
		stick.position = Vector3(0.02, 0.36, ky)
		stick.rotation_degrees.y = -12.0 + ky * 120.0
		bowl_chipped.add_child(stick)
	root.add_child(bowl_chipped)

	# 4. 湿拓印 + 深色石镇纸（仅 Shot-04 截账回镇可见，微斜展示墨印朱章）
	var rubbing: Node3D = Node3D.new()
	rubbing.position = sill_pos + Vector3(0.45, 0.14, 0.12)
	rubbing.rotation_degrees.x = 22.0
	var r_img: Image = Image.create(64, 48, false, Image.FORMAT_RGBA8)
	r_img.fill(Color(0.86, 0.82, 0.72, 1.0))
	for y: int in range(48):
		for x: int in range(64):
			if x < 2 or x >= 62 or y < 2 or y >= 46:
				r_img.set_pixel(x, y, Color(0.52, 0.48, 0.42, 1.0))
			elif x >= 8 and x <= 55 and y >= 7 and y <= 40:
				if (x + y) % 12 == 0 or (x > 16 and x < 34 and y > 14 and y < 32):
					r_img.set_pixel(x, y, Color(0.16, 0.19, 0.22, 1.0))
			if Vector2(float(x) - 44.0, float(y) - 26.0).length() < 8.5:
				r_img.set_pixel(x, y, Color(0.70, 0.18, 0.14, 1.0))
	var r_mat: StandardMaterial3D = StandardMaterial3D.new()
	r_mat.albedo_texture = ImageTexture.create_from_image(r_img)
	r_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	r_mat.roughness = 0.26
	var r_sheet: MeshInstance3D = MeshInstance3D.new()
	var r_box: BoxMesh = BoxMesh.new()
	r_box.size = Vector3(0.96, 0.026, 0.66)
	r_sheet.mesh = r_box
	r_sheet.material_override = r_mat
	rubbing.add_child(r_sheet)
	var w_mat: StandardMaterial3D = StandardMaterial3D.new()
	w_mat.albedo_color = Color(0.14, 0.15, 0.18)
	w_mat.roughness = 0.35
	var weight: MeshInstance3D = MeshInstance3D.new()
	var w_box: BoxMesh = BoxMesh.new()
	w_box.size = Vector3(0.60, 0.11, 0.15)
	weight.mesh = w_box
	weight.material_override = w_mat
	weight.position = Vector3(-0.08, 0.07, 0.16)
	rubbing.add_child(weight)
	root.add_child(rubbing)

	# 5. 精致半透明像素热气片（替代球体）
	var steam_nodes: Array[MeshInstance3D] = []
	for _i: int in range(2):
		var st_m: MeshInstance3D = MeshInstance3D.new()
		var sm: QuadMesh = QuadMesh.new()
		sm.size = Vector2(0.42, 0.56)
		st_m.mesh = sm
		st_m.material_override = steam_mat
		root.add_child(st_m)
		steam_nodes.append(st_m)

	return {
		"root": root,
		"bowl_whole": bowl_whole,
		"shards": shards,
		"bowl_chipped": bowl_chipped,
		"rubbing": rubbing,
		"steam": steam_nodes
	}
