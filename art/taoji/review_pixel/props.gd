extends RefCounted
## 陶记客栈街 · 轻量原生像素道具工厂（T1-14d，24x18，8 色 + 透明底）。
## 仅用 Godot Image 生成并缓存复用；显示节点请设置 TEXTURE_FILTER_NEAREST。

const W: int = 24
const H: int = 18

const PALETTE: Dictionary = {
	"k": Color(0.10, 0.10, 0.12, 1.0), # 墨线 / 黑色拓纹
	"w": Color(0.95, 0.95, 0.92, 1.0), # 白瓷亮面
	"g": Color(0.74, 0.78, 0.82, 1.0), # 白瓷冷灰暗面
	"b": Color(0.18, 0.34, 0.64, 1.0), # 青花钴蓝
	"t": Color(0.76, 0.56, 0.34, 1.0), # 竹筷 / 露胎 / 纸边潮痕
	"p": Color(0.88, 0.83, 0.70, 1.0), # 宣纸底色
	"s": Color(0.24, 0.27, 0.31, 1.0), # 砚石 / 深潮影
	"r": Color(0.76, 0.16, 0.14, 1.0), # 朱砂半掌印
}

const PATTERNS: Dictionary = {
	"chipped": [
		"........................",
		".k......................",
		"..ktk...................",
		"...ktkk.................",
		"..kkkkttkk......kkkk....",
		".kbbbbbbtbk....kbbbbk...",
		".kwwwwwwwtbk..kwwwwwgk..",
		".kbbbbwwwwtt.ktbwwwbgk..",
		".kwwwwwwwwwtttwwwwgggk..",
		"..kwwbwwwwwwwwwwwwggk...",
		"..kwwwwwbwwbwwwwwgggk...",
		"...kggggwwwwwwwggggk....",
		"....kggbbbbbbbbgggk.....",
		".....kgggggggggggk......",
		"......kkkkkkkkkkk.......",
		".......ktttttggk........",
		".......kkkkkkkkk........",
		"........................",
	],
	"shards": [
		"........................",
		"........................",
		"..kkkkkk................",
		".kbbbbbbkk....kkkkkk....",
		".kwwwwwwbtk..kbbbbbbk...",
		".kbbbbwggtk..kwwwbwwgk..",
		"..kttwwggk...ktwwwgggk..",
		"...kkkkkk.....kttggggk..",
		"...............kkkkkk...",
		"........................",
		"...kkkkk......kkkkk.....",
		"..kwwwwwk....kwwwwwkk...",
		"..kwbwwgt...kwwbwwwwgk..",
		"..kggggtk...kggwwwwgt...",
		"...kkkkk.....kgggggtk...",
		"..............kkkkkk....",
		"........................",
		"........................",
	],
	"rubbing": [
		"........................",
		".ssssssssskkkkkkkkkkkkk.",
		".sksssssssppppppppppppk.",
		".skssssssskppkppkpppppk.",
		".skssssssskppkppkppkppk.",
		".stkkkkkkpkppkppkppkppk.",
		".stpppppppkppkppkprpppk.",
		".stkppkpppkppkpprpprprk.",
		".stkppkpppkpprpprpprprk.",
		".stkppkpppkpprpprpprptk.",
		".stkppkpppkpprrrrrrrptk.",
		".stkppkpppkppkrrrrrrptk.",
		".stkppkpppkppkrrrrrrptk.",
		".stkkkkkppkppkrrrrrrstk.",
		".stttppkppkppkpprrrpstk.",
		".stttttttttttttsssstssk.",
		".kkkkkkkkkkkkkkkkkkkkkk.",
		"........................",
	],
}

static var _cache: Dictionary = {}


static func make(kind: String) -> ImageTexture:
	if _cache.has(kind):
		return _cache[kind] as ImageTexture
	var img: Image = Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var rows: Array = PATTERNS.get(kind, []) as Array
	var max_y: int = mini(H, rows.size())
	for y: int in range(max_y):
		var line: String = str(rows[y])
		var max_x: int = mini(W, line.length())
		for x: int in range(max_x):
			var ch: String = line.substr(x, 1)
			if PALETTE.has(ch):
				img.set_pixel(x, y, PALETTE[ch] as Color)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_cache[kind] = tex
	return tex
