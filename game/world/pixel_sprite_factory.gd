class_name PixelSpriteFactory
extends RefCounted

## 程序化像素美术工厂（MVP 占位阶段使用，Nearest 过滤保证 HD-2D 锐利像素感）。

static var _cache: Dictionary = {}


static func get_character_texture(role: String) -> ImageTexture:
	var key: String = "char_" + role
	if _cache.has(key):
		return _cache[key] as ImageTexture

	var palette: Dictionary = _role_palette(role)
	var robe: Color = palette["robe"]
	var accent: Color = palette["accent"]
	var hair: Color = palette["hair"]
	var hat_color: Color = palette["hat"]
	var has_hat: bool = bool(palette["has_hat"])
	var weapon_color: Color = palette["weapon"]
	var skin: Color = Color(0.95, 0.82, 0.69, 1.0)
	var outline: Color = Color(0.10, 0.08, 0.07, 1.0)
	var boots: Color = Color(0.22, 0.16, 0.12, 1.0)

	var img: Image = Image.create(20, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# 头部轮廓与发髻/斗笠
	if has_hat:
		for x: int in range(3, 17):
			img.set_pixel(x, 6, hat_color)
			img.set_pixel(x, 7, hat_color.darkened(0.12))
		for x: int in range(6, 14):
			img.set_pixel(x, 5, hat_color.lightened(0.08))
		for x: int in range(8, 12):
			img.set_pixel(x, 4, hat_color.lightened(0.14))
	else:
		_fill_rect(img, 7, 3, 6, 3, hair)
		_fill_rect(img, 8, 2, 4, 2, accent) # 发带/发簪

	# 脸部
	_fill_rect(img, 6, 6, 8, 6, skin)
	_fill_rect(img, 6, 6, 8, 2, hair)
	img.set_pixel(8, 9, outline)
	img.set_pixel(11, 9, outline)

	# 躯干长衫
	_fill_rect(img, 5, 12, 10, 10, robe)
	_fill_rect(img, 6, 12, 8, 2, robe.lightened(0.12))
	# 交领与腰带
	for i: int in range(4):
		img.set_pixel(7 + i, 12 + i, accent)
		img.set_pixel(12 - i, 12 + i, accent)
	_fill_rect(img, 5, 17, 10, 2, accent)
	# 下摆
	_fill_rect(img, 4, 21, 12, 3, robe.darkened(0.10))

	# 手袖
	_fill_rect(img, 3, 13, 2, 6, robe.darkened(0.05))
	_fill_rect(img, 15, 13, 2, 6, robe.darkened(0.05))
	img.set_pixel(3, 19, skin)
	img.set_pixel(16, 19, skin)

	# 武器/道具点缀
	if weapon_color.a > 0.01:
		for y: int in range(6, 21):
			img.set_pixel(17, y, weapon_color)
		img.set_pixel(18, 17, accent)

	# 靴子
	_fill_rect(img, 6, 24, 3, 3, boots)
	_fill_rect(img, 11, 24, 3, 3, boots)

	# 1px 深墨描边
	var bordered: Image = _apply_outline(img, outline)
	var tex: ImageTexture = ImageTexture.create_from_image(bordered)
	_cache[key] = tex
	return tex


static func get_ground_texture(kind: String) -> ImageTexture:
	var key: String = "ground_" + kind
	if _cache.has(key):
		return _cache[key] as ImageTexture

	var img: Image = Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = kind.hash()

	match kind:
		"cobble":
			img.fill(Color(0.50, 0.48, 0.44, 1.0))
			for y: int in range(0, 32, 8):
				for x: int in range(0, 32):
					img.set_pixel(x, y, Color(0.32, 0.30, 0.27, 1.0))
			for row: int in range(4):
				var offset: int = 8 if row % 2 == 1 else 0
				for y: int in range(row * 8 + 1, row * 8 + 8):
					var seam_x: int = (offset + 16) % 32
					img.set_pixel(offset % 32, y, Color(0.32, 0.30, 0.27, 1.0))
					img.set_pixel(seam_x, y, Color(0.32, 0.30, 0.27, 1.0))
			for i: int in range(60):
				var px: int = rng.randi_range(0, 31)
				var py: int = rng.randi_range(0, 31)
				img.set_pixel(px, py, Color(0.56, 0.54, 0.49, 1.0))
		"grass":
			img.fill(Color(0.24, 0.37, 0.21, 1.0))
			for i: int in range(140):
				var px: int = rng.randi_range(0, 31)
				var py: int = rng.randi_range(0, 31)
				var c: Color = Color(0.29, 0.45, 0.25, 1.0) if i % 2 == 0 else Color(0.19, 0.31, 0.17, 1.0)
				img.set_pixel(px, py, c)
		"water":
			img.fill(Color(0.20, 0.41, 0.49, 1.0))
			for y: int in range(4, 32, 8):
				for x: int in range(32):
					if (x + y) % 9 < 5:
						img.set_pixel(x, y, Color(0.34, 0.57, 0.65, 1.0))
		"bridge":
			img.fill(Color(0.45, 0.31, 0.19, 1.0))
			for y: int in range(0, 32, 6):
				for x: int in range(32):
					img.set_pixel(x, y, Color(0.28, 0.18, 0.10, 1.0))
			for i: int in range(50):
				img.set_pixel(rng.randi_range(0, 31), rng.randi_range(0, 31), Color(0.53, 0.37, 0.23, 1.0))
		_:
			img.fill(Color(0.42, 0.36, 0.27, 1.0))

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_prop_texture(kind: String) -> ImageTexture:
	var key: String = "prop_" + kind
	if _cache.has(key):
		return _cache[key] as ImageTexture

	var img: Image = Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match kind:
		"half_jade":
			for y in range(4,20):
				for x in range(4,13):
					var r := Vector2(x-12,y-12).length()
					if r >= 3 and r < 8.2:
						img.set_pixel(x,y,Color("#395543") if r > 7.2 or r < 3.6 else Color("#81bd9f"))
			_fill_rect(img,6,8,2,4,Color("#efffcf"))
			_fill_rect(img,11,17,1,6,Color("#bf3823"))
		"bowl_inverted":
			for y in range(9,18):
				var x: int = [8,7,7,5,4,4,3,3,2][y-9]
				_fill_rect(img,x,y,24-2*x,1,Color("#3b3033"))
				if y != 9:
					_fill_rect(img,x+1,y,22-2*x,1,Color("#b9bbc0"))
					_fill_rect(img,x+2,y,18-2*x,1,Color("#fff2d6"))
			_fill_rect(img,7,11,10,1,Color("#8b93a1"))
			_fill_rect(img,4,16,16,1,Color("#435b83"))
			_fill_rect(img,2,18,20,1,Color("#332326"))
		"bowl_broken":
			_fill_rect(img, 4, 15, 6, 4, Color(0.92, 0.91, 0.86, 1.0))
			_fill_rect(img, 12, 16, 5, 3, Color(0.85, 0.84, 0.78, 1.0))
			_fill_rect(img, 9, 13, 3, 2, Color(0.94, 0.93, 0.88, 1.0))
		"bowl_chipped":
			_fill_rect(img, 5, 12, 14, 6, Color(0.93, 0.92, 0.87, 1.0))
			_fill_rect(img, 6, 11, 12, 2, Color(0.25, 0.42, 0.58, 1.0))
			_fill_rect(img, 16, 11, 3, 3, Color(0, 0, 0, 0)) # 缺口
		"rubbing":
			_fill_rect(img, 5, 5, 14, 15, Color(0.90, 0.84, 0.68, 1.0))
			_fill_rect(img, 7, 8, 10, 2, Color(0.18, 0.16, 0.14, 1.0))
			_fill_rect(img, 8, 12, 7, 6, Color(0.68, 0.20, 0.16, 1.0))
		"umbrella_scales":
			_fill_rect(img, 5, 14, 14, 5, Color(0.38, 0.32, 0.24, 1.0))
			_fill_rect(img, 8, 13, 3, 2, Color(0.08, 0.12, 0.14, 1.0))
			_fill_rect(img, 13, 15, 3, 2, Color(0.10, 0.15, 0.17, 1.0))
		"herb_basket":
			var basket_tex: ImageTexture = ImageTexture.create_from_image(_apply_outline(_build_herb_basket(), Color("#1e1612")))
			_cache[key] = basket_tex
			return basket_tex
		_:
			_fill_rect(img, 8, 8, 8, 8, Color(0.82, 0.66, 0.32, 1.0))

	var tex: ImageTexture = ImageTexture.create_from_image(_apply_outline(img, Color(0.12, 0.10, 0.08, 1.0)))
	_cache[key] = tex
	return tex


static func _build_herb_basket() -> Image:
	# 40x36 精细像素药篓：弯竹提手、斜编竹筐、深浅药草与右沿褪色红布条。
	var out: Image = Image.create(40, 36, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var bamboo := [Color("#543b24"), Color("#7c5833"), Color("#ad824c"), Color("#d2b073")]
	var wicker := [Color("#4a301e"), Color("#734a2d"), Color("#9e6b40"), Color("#c7965d")]
	var herb := [Color("#204029"), Color("#335d34"), Color("#56813e"), Color("#88a656")]
	var cloth := [Color("#7a211e"), Color("#a8342b"), Color("#cc5342")]

	# 1) 后排竹提手（两侧弧起，顶部留暗竹节）
	for i: int in range(37):
		var t: float = float(i) / 36.0
		var hx: int = roundi(lerpf(7.0, 31.0, t))
		var arch: float = sin(t * PI)
		var hy: int = roundi(16.0 - arch * 12.5)
		var is_joint: bool = i in [9, 18, 27]
		out.set_pixel(hx, hy, bamboo[0] if is_joint else bamboo[2])
		out.set_pixel(hx, hy + 1, bamboo[0] if is_joint else bamboo[1])
		if arch > 0.35:
			out.set_pixel(hx, hy - 1, bamboo[3] if not is_joint and t > 0.2 and t < 0.72 else bamboo[1])

	# 2) 筐内药草与花蕾（分层压暗，避免荧光绿）
	var tufts: Array[Vector3i] = [
		Vector3i(10, 14, 0), Vector3i(14, 12, 1), Vector3i(19, 10, 2),
		Vector3i(24, 12, 1), Vector3i(28, 14, 0), Vector3i(16, 15, 2), Vector3i(22, 15, 0)
	]
	for tvec: Vector3i in tufts:
		var cx: int = tvec.x
		var cy: int = tvec.y
		var kind: int = tvec.z
		_fill_rect(out, cx - 1, cy + 1, 2, maxi(2, 18 - cy), herb[0])
		_fill_rect(out, cx - 2, cy, 4, 3, herb[1])
		out.set_pixel(cx - 1, cy - 1, herb[2])
		out.set_pixel(cx, cy - 1, herb[3] if kind != 0 else herb[2])
		out.set_pixel(cx + 2, cy + 1, herb[0])
		if kind == 2:
			out.set_pixel(cx, cy - 2, Color("#dfd99a"))
			out.set_pixel(cx + 1, cy - 1, Color("#b9bf77"))
	_fill_rect(out, 7, 17, 25, 2, herb[0])

	# 3) 竹编筐体（左亮右暗 + 底部接触压暗）
	for y: int in range(18, 33):
		var v: float = float(y - 18) / 14.0
		var inset: int = 5 + roundi(v * 3.5)
		var right_edge: int = 34 - inset
		for x: int in range(inset, right_edge):
			var u: float = float(x - inset) / maxf(1.0, float(right_edge - inset - 1))
			var weave: int = (x + (y >> 1) * 2) % 4
			var tone: int = 2 if weave in [1, 2] else 1
			if y % 3 == 0:
				tone -= 1
			if u < 0.22:
				tone += 1
			elif u > 0.78 or v > 0.78:
				tone -= 1
			if y >= 31:
				tone = 0
			out.set_pixel(x, y, wicker[clampi(tone, 0, 3)])

	# 4) 筐口双股收边与腰部加强竹箍
	_fill_rect(out, 4, 17, 31, 1, wicker[3])
	_fill_rect(out, 4, 18, 31, 1, wicker[1])
	_fill_rect(out, 5, 19, 29, 1, wicker[0])
	_fill_rect(out, 6, 25, 27, 1, bamboo[2])
	_fill_rect(out, 6, 26, 27, 1, bamboo[0])

	# 5) 底部自带压暗接边（配合 3D 接触影）
	_fill_rect(out, 9, 32, 21, 1, Color("#241913"))

	# 6) 右沿系着的褪色红布条（垂尾两段微飘）
	_fill_rect(out, 27, 16, 4, 3, cloth[1])
	out.set_pixel(28, 16, cloth[2])
	_fill_rect(out, 29, 19, 3, 4, cloth[1])
	out.set_pixel(30, 19, cloth[2])
	_fill_rect(out, 31, 22, 3, 4, cloth[0])
	out.set_pixel(32, 22, cloth[1])
	out.set_pixel(33, 25, cloth[1])
	out.set_pixel(34, 26, cloth[0])
	return out


static func _role_palette(role: String) -> Dictionary:
	match role:
		"mc_shen":
			return {"robe": Color(0.18, 0.44, 0.56), "accent": Color(0.90, 0.78, 0.48), "hair": Color(0.12, 0.10, 0.09), "hat": Color.BLACK, "has_hat": false, "weapon": Color(0.82, 0.86, 0.90)}
		"ally_su":
			return {"robe": Color(0.84, 0.88, 0.82), "accent": Color(0.26, 0.58, 0.44), "hair": Color(0.14, 0.11, 0.10), "hat": Color.BLACK, "has_hat": false, "weapon": Color(0, 0, 0, 0)}
		"ally_lu":
			return {"robe": Color(0.56, 0.24, 0.18), "accent": Color(0.20, 0.16, 0.13), "hair": Color(0.14, 0.10, 0.08), "hat": Color.BLACK, "has_hat": false, "weapon": Color(0.75, 0.75, 0.78)}
		"npc_chen":
			return {"robe": Color(0.45, 0.42, 0.37), "accent": Color(0.28, 0.24, 0.20), "hair": Color(0.76, 0.76, 0.74), "hat": Color.BLACK, "has_hat": false, "weapon": Color(0, 0, 0, 0)}
		"npc_ajiu":
			return {"robe": Color(0.32, 0.30, 0.28), "accent": Color(0.72, 0.24, 0.20), "hair": Color(0.16, 0.12, 0.10), "hat": Color(0.48, 0.38, 0.24), "has_hat": true, "weapon": Color(0, 0, 0, 0)}
		"npc_tao":
			return {"robe": Color(0.52, 0.38, 0.22), "accent": Color(0.84, 0.68, 0.34), "hair": Color(0.16, 0.12, 0.10), "hat": Color.BLACK, "has_hat": false, "weapon": Color(0, 0, 0, 0)}
		"npc_zhou":
			return {"robe": Color(0.28, 0.22, 0.19), "accent": Color(0.68, 0.36, 0.18), "hair": Color(0.12, 0.10, 0.09), "hat": Color.BLACK, "has_hat": false, "weapon": Color(0.55, 0.56, 0.60)}
		"npc_xu":
			return {"robe": Color(0.29, 0.46, 0.36), "accent": Color(0.86, 0.80, 0.60), "hair": Color(0.64, 0.64, 0.62), "hat": Color.BLACK, "has_hat": false, "weapon": Color(0, 0, 0, 0)}
		"npc_qin":
			return {"robe": Color(0.26, 0.34, 0.46), "accent": Color(0.76, 0.58, 0.34), "hair": Color(0.58, 0.56, 0.54), "hat": Color(0.60, 0.48, 0.28), "has_hat": true, "weapon": Color(0.48, 0.34, 0.20)}
		"clue_umbrella":
			return {"robe": Color(0.16, 0.17, 0.20), "accent": Color(0.42, 0.46, 0.52), "hair": Color(0.10, 0.10, 0.12), "hat": Color(0.18, 0.20, 0.24), "has_hat": true, "weapon": Color(0.25, 0.28, 0.32)}
		"enemy_bearer":
			return {"robe": Color(0.20, 0.14, 0.26), "accent": Color(0.82, 0.26, 0.22), "hair": Color(0.10, 0.08, 0.10), "hat": Color(0.26, 0.16, 0.22), "has_hat": true, "weapon": Color(0.84, 0.72, 0.36)}
		"enemy_hook":
			return {"robe": Color(0.26, 0.18, 0.18), "accent": Color(0.62, 0.24, 0.22), "hair": Color(0.12, 0.10, 0.09), "hat": Color.BLACK, "has_hat": false, "weapon": Color(0.74, 0.78, 0.80)}
		"enemy_crossbow":
			return {"robe": Color(0.22, 0.22, 0.18), "accent": Color(0.76, 0.44, 0.18), "hair": Color(0.12, 0.10, 0.09), "hat": Color(0.30, 0.28, 0.22), "has_hat": true, "weapon": Color(0.54, 0.38, 0.22)}
		_:
			return {"robe": Color(0.40, 0.40, 0.40), "accent": Color(0.75, 0.75, 0.75), "hair": Color(0.15, 0.12, 0.10), "hat": Color.BLACK, "has_hat": false, "weapon": Color(0, 0, 0, 0)}


static func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, c: Color) -> void:
	for y: int in range(y0, mini(img.get_height(), y0 + h)):
		for x: int in range(x0, mini(img.get_width(), x0 + w)):
			img.set_pixel(x, y, c)


static func _apply_outline(src: Image, outline: Color) -> Image:
	var out: Image = src.duplicate() as Image
	var w: int = src.get_width()
	var h: int = src.get_height()
	for y: int in range(h):
		for x: int in range(w):
			if src.get_pixel(x, y).a > 0.01:
				continue
			var hit: bool = false
			for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + dir.x
				var ny: int = y + dir.y
				if nx >= 0 and nx < w and ny >= 0 and ny < h:
					if src.get_pixel(nx, ny).a > 0.01:
						hit = true
						break
			if hit:
				out.set_pixel(x, y, outline)
	return out
