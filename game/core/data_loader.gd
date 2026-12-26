extends Node

## 十一张表整批加载。缺表或损坏时回退到内置序章，未加载的章节不可进入。

const GENERATED_INDEX_PATH: String = "res://generated/data/index.json"
const WUDANG_LINES := [
	"rescue", "ledger", "hidden", "guarantor", "quiet", "rung", "unknown",
	"accuse", "gu", "empty", "rope", "oil", "sleeve", "lights", "reveal",
	"raid", "held", "chased", "dilemma", "publish", "conceal", "seal",
	"teach", "hook", "stay", "leave", "noodle", "scholar", "truth", "copy",
	"cost", "escort_west", "escort_east", "oath", "public_reward", "secret_reward", "gu_return", "monk_offer", "monk_return"
]
const ASSEMBLY_LINES := ["publish", "conceal", "rule", "win", "loss", "send"]
const BRIDGE_LINES := ["held", "chased", "publish", "conceal", "pattern", "extra", "rescue", "ledger"]
const PRACTICE_STATS := ["host_hp", "host_damage", "host_break", "monk_hp", "student_hp", "monk_damage", "student_damage", "guard", "rounds"]
const WUDANG_STATS := ["waves", "hp", "posture", "limit", "power", "hero_hp", "hero_posture"]

var data_source: String = "fallback_embedded"
var martial_arts: Dictionary = {}
var meridians: Array[Dictionary] = []
var npcs: Dictionary = {}
var dialogues: Dictionary = {}
var quests: Dictionary = {}
var maps: Dictionary = {}
var items: Dictionary = {}
var progression: Dictionary = {}
var first_chapter: Dictionary = {}
var luoyang: Dictionary = {}
var wudang: Dictionary = {"lines": {}, "battle": {}}


func _ready() -> void:
	_load_or_fallback()


func _load_or_fallback() -> void:
	if FileAccess.file_exists(GENERATED_INDEX_PATH):
		var loaded: bool = _try_load_generated(GENERATED_INDEX_PATH)
		if loaded:
			data_source = "generated_json"
			return
	data_source = "fallback_embedded"
	_init_fallback_data()


func _try_load_generated(index_path: String) -> bool:
	var index: Variant = _load_json_file(index_path)
	if typeof(index) != TYPE_DICTIONARY or index.get("schema_version") != 1:
		return false
	var tables: Variant = index.get("tables")
	if typeof(tables) != TYPE_DICTIONARY:
		return false
	# 一次性替换，避免混用旧数据和本次导表结果。
	var batch: Dictionary = {}
	for key: String in ["martial_arts", "npcs", "dialogues", "quests", "maps", "items", "meridians", "progression", "first_chapter", "wudang", "luoyang"]:
		if not tables.has(key):
			return false
		var raw: Variant = _load_json_file(_normalize_table_path(str(tables[key])))
		if key == "meridians":
			batch[key] = _coerce_dict_array(raw)
		elif key == "luoyang":
			if not raw is Dictionary or not _pairs(raw.get("lines"), ["rescue", "ledger", "ask", "board", "hesitate", "name", "answer", "who", "father", "open", "print", "wood", "doubt", "stranger", "rip", "fire", "shoulder", "help", "choose", "keep", "release", "after", "teacher", "letter", "admit", "where", "hand", "which", "right", "close"]):
				return false
			batch[key] = raw.lines
		elif key == "wudang":
			batch[key] = _coerce_wudang(raw)
		else:
			batch[key] = _coerce_id_dict(raw)
		if batch[key].is_empty():
			return false
	martial_arts = batch.martial_arts
	npcs = batch.npcs
	dialogues = batch.dialogues
	quests = batch.quests
	maps = batch.maps
	items = batch.items
	progression = batch.progression
	first_chapter = batch.first_chapter
	luoyang = batch.luoyang
	wudang = batch.wudang
	meridians = batch.meridians
	return true


# JSON 数字读回为浮点。先排除残表和非法值，避免对白或战斗在进行中才出错。
func _coerce_wudang(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.get("lines") is Dictionary or not raw.get("battle") is Dictionary:
		return {}
	var lines: Dictionary = raw.lines
	var battle: Dictionary = raw.battle
	if not raw.get("calls") is Dictionary or raw.calls.size() != 4:
		return {}
	for tag: String in ["first","second","last","chase"]:
		var callout: Variant = raw.calls.get(tag)
		if not callout is String or callout.strip_edges().is_empty() or callout.length() > 12:
			return {}
	if not raw.get("tactics") is Array or raw.tactics.size() != 6:
		return {}
	for tip: Variant in raw.tactics:
		if not tip is String or tip.strip_edges().is_empty() or tip.length() > 34:
			return {}
	if raw.size() != 7 or battle.size() != WUDANG_STATS.size():
		return {}
	if not _pairs(lines,WUDANG_LINES) or not _pairs(raw.get("assembly"),ASSEMBLY_LINES) or not _pairs(raw.get("bridge"),BRIDGE_LINES):
		return {}
	if not raw.get("practice") is Dictionary or raw.practice.size() != PRACTICE_STATS.size():
		return {}
	for key: String in PRACTICE_STATS:
		var stat: Variant = raw.practice.get(key)
		if typeof(stat) not in [TYPE_INT,TYPE_FLOAT] or stat < 1 or stat > 200 or stat != floorf(stat):
			return {}
		raw.practice[key] = int(stat)
	for key: String in WUDANG_STATS:
		var n: Variant = battle.get(key)
		if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or n < 1 or n > 9999 or n != floorf(n):
			return {}
		battle[key] = int(n)
	# 后两拨各少一手，第一拨至少得有两手。
	if battle.waves != 3 or battle.limit < 2 or battle.limit > 99:
		return {}
	return raw


func _pairs(lines: Variant, required: Array) -> bool:
	if not lines is Dictionary or lines.size() != required.size():
		return false
	for id: String in required:
		var pair: Variant = lines.get(id)
		if not pair is Array or pair.size() != 2:
			return false
		for word: Variant in pair:
			if not word is String or word.strip_edges().is_empty():
				return false
		if pair[0].length() > 12 or pair[1].length() > 38:
			return false
	return true


func get_ferry_route(choice: String) -> Dictionary:
	return quests.get("q_ferry", {}).get("routes", {}).get(choice, {})


func _normalize_table_path(raw_path: String) -> String:
	if raw_path.begins_with("res://"):
		return raw_path
	return "res://generated/data/" + raw_path.trim_prefix("./").trim_prefix("/")


func _coerce_id_dict(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) == TYPE_DICTIONARY:
		return raw as Dictionary
	if typeof(raw) == TYPE_ARRAY:
		for entry: Variant in (raw as Array):
			if typeof(entry) == TYPE_DICTIONARY:
				var d: Dictionary = entry as Dictionary
				var item_id: String = str(d.get("id", ""))
				if not item_id.is_empty():
					out[item_id] = d
	return out


func _coerce_dict_array(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(raw) == TYPE_ARRAY:
		for entry: Variant in (raw as Array):
			if typeof(entry) == TYPE_DICTIONARY:
				out.append(entry as Dictionary)
	elif typeof(raw) == TYPE_DICTIONARY:
		for key: Variant in (raw as Dictionary).keys():
			var val: Variant = (raw as Dictionary)[key]
			if typeof(val) == TYPE_DICTIONARY:
				out.append(val as Dictionary)
	return out


func _load_json_file(res_path: String) -> Variant:
	if not FileAccess.file_exists(res_path):
		return null
	var file: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if file == null:
		return null
	return JSON.parse_string(file.get_as_text())


func format_text(raw: String, vars: Dictionary) -> String:
	var out: String = raw
	for key: Variant in vars.keys():
		var token: String = "{" + str(key) + "}"
		out = out.replace(token, str(vars[key]))
	return out


func get_dialogue(dialogue_id: String, vars: Dictionary = {}) -> Dictionary:
	if not dialogues.has(dialogue_id):
		return {
			"speaker_id": "",
			"speaker_name": "旁白",
			"lines": [format_text("（未找到对白条目：{id}）", {"id": dialogue_id})]
		}
	var src: Dictionary = dialogues[dialogue_id]
	var lines: Array[String] = []
	for line: Variant in src.get("lines", []):
		lines.append(format_text(str(line), vars))
	return {
		"speaker_id": str(src.get("speaker_id", "")),
		"speaker_name": format_text(str(src.get("speaker_name", "旁白")), vars),
		"lines": lines
	}


func get_npc_name(npc_id: String, player_name: String = "沈清尘") -> String:
	if npc_id == "mc_shen":
		return player_name
	if npcs.has(npc_id):
		return str(npcs[npc_id].get("name", npc_id))
	return npc_id


func _init_fallback_data() -> void:
	luoyang = {}
	wudang = {"lines": {}, "battle": {}}
	progression = {}
	first_chapter = {}
	quests = {}
	maps = {}
	items = {}
	martial_arts = {
		"assist_yinzhen": {"id": "assist_yinzhen", "name": "银针破隙", "category": "奇门", "posture": 10, "damage": 10, "range": 3, "push": 0, "desc": "守渡时，主角击中敌人，苏晚晴可在三格内追针一次。"},
		"assist_guojiang": {"id": "assist_guojiang", "name": "过江刀", "category": "刀法", "posture": 10, "damage": 12, "range": 2, "push": 0, "desc": "截账时，主角击中敌人，陆铮可在两格内追刀一次，过河后多一格。"},
		"skill_boyu": {"id": "skill_boyu", "name": "基础剑法", "category": "剑法", "posture": 15, "damage": 22, "range": 1, "push": 1, "desc": "起手剑式，两格内可出手。"},
		"skill_fenxi": {"id": "skill_fenxi", "name": "分溪", "category": "剑法", "posture": 20, "damage": 28, "range": 2, "push": 0, "desc": "直刺穿流，兼顾破防与直线压制。"},
		"skill_guifan": {"id": "skill_guifan", "name": "武当绵掌", "category": "剑法", "posture": 24, "damage": 34, "range": 1, "push": 0, "desc": "贴身运掌，击中时给自己回血。"},
		"skill_jieliu": {"id": "skill_jieliu", "name": "截流", "category": "刀法", "posture": 22, "damage": 28, "range": 1, "push": 0, "desc": "陆铮常用刀式，斩断敌方前冲势头。"},
		"skill_yanluo": {"id": "skill_yanluo", "name": "雁落", "category": "刀法", "posture": 26, "damage": 36, "range": 1, "push": 0, "desc": "凌空劈落，对破防目标有重击加成。"},
		"skill_koumen": {"id": "skill_koumen", "name": "基础长拳", "category": "拳掌", "posture": 30, "damage": 18, "range": 1, "push": 0, "desc": "贴身出拳，配武当九阳功时劲力更足。"},
		"skill_baoshi": {"id": "skill_baoshi", "name": "抱石", "category": "拳掌", "posture": 18, "damage": 20, "range": 1, "push": 0, "desc": "稳扎稳打，施展后自身小幅减伤。"},
		"skill_hengjianglan": {"id": "skill_hengjianglan", "name": "杨家枪法", "category": "枪法", "posture": 28, "damage": 30, "range": 2, "push": 1, "desc": "长枪直进，三格之内都能出手。"},
		"skill_xudengzhen": {"id": "skill_xudengzhen", "name": "金针渡穴", "category": "奇门", "posture": 0, "damage": 0, "heal": 25, "range": 3, "push": 0, "desc": "隔空施针，命中后自身回复气血。"},
		"skill_tingchaojue": {"id": "skill_tingchaojue", "name": "武当九阳功", "category": "内功", "posture": 0, "damage": 0, "range": 0, "push": 0, "desc": "拳掌威力提高，同门武功另有加成。"},
		"skill_shuzhuogong": {"id": "skill_shuzhuogong", "name": "守拙功", "category": "内功", "posture": 0, "damage": 0, "range": 0, "push": 0, "desc": "厚重守势内功，提升气血与抗震。"},
		"skill_lueshuibu": {"id": "skill_lueshuibu", "name": "掠水步", "category": "轻功", "posture": 0, "damage": 0, "range": 0, "push": 0, "desc": "渡水轻身步法，增强跨格机动。"}
	}

	meridians = [
		{"id": "mer_atk_1", "branch": "攻", "tier": 1, "name": "曲池 · 破锋", "cost": 1, "requires": "", "effect": "两招威力 +5", "bonus": {"posture": 5}},
		{"id": "mer_atk_2", "branch": "攻", "tier": 2, "name": "合谷 · 锐意", "cost": 1, "requires": "mer_atk_1", "effect": "攻击 +4"},
		{"id": "mer_atk_3", "branch": "攻", "tier": 3, "name": "肩髃 · 贯虹", "cost": 1, "requires": "mer_atk_2", "effect": "背击倍率 +10%"},
		{"id": "mer_def_1", "branch": "防", "tier": 1, "name": "足三里 · 固元", "cost": 1, "requires": "", "effect": "气血上限 +10", "bonus": {"hp": 10}},
		{"id": "mer_def_2", "branch": "防", "tier": 2, "name": "血海 · 沉岳", "cost": 1, "requires": "mer_def_1", "effect": "防御 +4"},
		{"id": "mer_def_3", "branch": "防", "tier": 3, "name": "气海 · 回澜", "cost": 1, "requires": "mer_def_2", "effect": "气血上限 +15"},
		{"id": "mer_agi_1", "branch": "灵", "tier": 1, "name": "涌泉 · 轻澜", "cost": 1, "requires": "", "effect": "移动 +1 格", "bonus": {"move": 1}},
		{"id": "mer_agi_2", "branch": "灵", "tier": 2, "name": "阳陵泉 · 逐风", "cost": 1, "requires": "mer_agi_1", "effect": "闪避 +5%"},
		{"id": "mer_agi_3", "branch": "灵", "tier": 3, "name": "承山 · 掠影", "cost": 1, "requires": "mer_agi_2", "effect": "初始集气 +100"},
		{"id": "mer_odd_1", "branch": "奇", "tier": 1, "name": "内关 · 济脉", "cost": 1, "requires": "", "effect": "治疗量 +5", "bonus": {"heal": 5}},
		{"id": "mer_odd_2", "branch": "奇", "tier": 2, "name": "神门 · 定心", "cost": 1, "requires": "mer_odd_1", "effect": "真气上限 +15"},
		{"id": "mer_odd_3", "branch": "奇", "tier": 3, "name": "百会 · 通明", "cost": 1, "requires": "mer_odd_2", "effect": "技能冷却 -1 步"}
	]

	npcs = {
		"ally_su": {"id": "ally_su", "name": "苏晚晴", "role": "companion", "title": "百草谷弟子"},
		"ally_lu": {"id": "ally_lu", "name": "陆铮", "role": "companion", "title": "落魄游侠"},
		"npc_chen": {"id": "npc_chen", "name": "陈伯", "role": "resident", "title": "隐世老仆"},
		"npc_ajiu": {"id": "npc_ajiu", "name": "阿九", "role": "resident", "title": "负伤信使"},
		"npc_tao": {"id": "npc_tao", "name": "陶掌柜", "role": "resident", "title": "陶记客栈掌柜"},
		"npc_zhou": {"id": "npc_zhou", "name": "周铁匠", "role": "resident", "title": "镇东铁匠"},
		"npc_xu": {"id": "npc_xu", "name": "许郎中", "role": "resident", "title": "许氏医馆大夫"},
		"npc_qin": {"id": "npc_qin", "name": "船娘秦婆", "role": "resident", "title": "雁回渡船家"},
		"clue_umbrella": {"id": "clue_umbrella", "name": "伞贩", "role": "clue", "title": "早街怪客"},
		"enemy_bearer": {"id": "enemy_bearer", "name": "押匣人", "role": "enemy", "title": "墨麟楼管事"},
		"enemy_hook": {"id": "enemy_hook", "name": "钩手", "role": "enemy", "title": "墨麟楼暗探"},
		"enemy_crossbow": {"id": "enemy_crossbow", "name": "弩手", "role": "enemy", "title": "墨麟楼伏兵"}
	}

	dialogues = {
		"e01_letter_pickup": {
			"speaker_id": "npc_ajiu",
			"speaker_name": "阿九",
			"lines": [
				"……咳，这位小兄弟，请把这封封好的讣帖，亲手送到镇上陶记客栈。",
				"千万别拆，也别回头看。有人盯着这条街。"
			]
		},
		"e02_inn_delivery": {
			"speaker_id": "npc_tao",
			"speaker_name": "陶掌柜",
			"lines": [
				"陶掌柜把讣帖读了两遍，抬头看了一眼送信的人。",
				"“青溪{player_name}，昨夜三更，溺于雁回渡。{player_name}，这上头写的是你呀。”",
				"“嗯。劳您先把脚钱结了。” —— “人都死了，还要脚钱？” —— “怕您烧给我。”",
				"陶掌柜笑意一敛，顺手把一只白碗倒扣在窗台上。对街的伞贩立刻收了摊！",
				"陈伯冲进客栈，一把扫碎白碗：“这封信，是送给窗外那个人看的！”"
			]
		},
		"e03_umbrella_clue": {
			"speaker_id": "",
			"speaker_name": "调查",
			"lines": [
				"早街对面的伞摊已经空了，地上只剩一圈干土和几片墨色鱼鳞。",
				"有人把这里发生的每一步都记了下来。待会到渡口时，或许能认出伪装成商贩的押匣人。"
			]
		},
		"e04_ambush_jade": {
			"speaker_id": "npc_chen",
			"speaker_name": "陈伯",
			"lines": [
				"陈伯靠在翻倒的驿站桌案旁，袖口染血，颤手把半枚温润的玉珏塞进{player_name}掌心。",
				"“拿去……快追上那只带血木匣！这半枚玉珏缺口，能认出旧渡印……去雁回渡找船娘秦婆！”",
				"陆铮拎刀跃入院中：“墨麟楼的人刚往东边竹林去了！阿九我已托人先送去渡边止血，我们跟上！”"
			]
		},
		"e04_chen_awake_note": {
			"speaker_id": "npc_chen",
			"speaker_name": "陈伯",
			"lines": [
				"喝过止血草药汤后，陈伯勉强睁眼，低声补了一句：",
				"“{player_name}……记住，真遇上渡印，先看看印背。”"
			]
		},
		"q_herb_early": {
			"speaker_id": "npc_xu",
			"speaker_name": "许郎中",
			"lines": ["到竹林去的话，替我寻寻溪边的药篓。那儿系了块红布。"]
		},
		"q_herb_ask": {
			"speaker_id": "npc_xu",
			"speaker_name": "许郎中",
			"lines": [
				"“陈伯伤势不轻，我这药屉里偏偏缺一味新鲜止血草。”",
				"“若去竹林，顺着溪边红布条找找我遗落的药篓，带回来或许能让他醒一会儿。”"
			]
		},
		"q_herb_collect": {
			"speaker_id": "",
			"speaker_name": "发现药篓",
			"lines": [
				"溪边竹枝上拴着一条褪色的红布条，草丛里果然藏着一只竹编药篓，里面盛满带露止血草。"
			]
		},
		"q_herb_turnin": {
			"speaker_id": "npc_xu",
			"speaker_name": "许郎中",
			"lines": [
				"“正是这味草药！快，我这就煎药让陈伯喝下。”",
				"陈伯幽幽醒转，低声叮嘱：“看看印背。”（苏晚晴得知消息后好感 +40，初见时显示）"
			]
		},
		"q_spear_collect": {
			"speaker_id": "npc_zhou",
			"speaker_name": "周铁匠",
			"lines": [
				"“这杆旧枪的枪尖我刚淬好火，{player_name}若看见那个使短刀的陆游侠，顺道替我捎过去吧。”"
			]
		},
		"q_spear_turnin": {
			"speaker_id": "ally_lu",
			"speaker_name": "陆铮",
			"lines": [
				"陆铮接过长枪，眉眼一亮：“老周手艺一点没退！谢了{player_name}，这枪正趁手。”",
				"“有空咱们过两招，我把这式‘杨家枪法’教给你！”（陆铮好感 +40）"
			]
		},
		"e05_ferry_intro": {
			"speaker_id": "npc_qin",
			"speaker_name": "船娘秦婆",
			"lines": [
				"苏晚晴按着阿九的伤口：“再让他走三里山路，我这针就白缝了。”",
				"陆铮指着下游：“你爹的名字也在那本账上。过了芦花荡，十条船也找不着他。”",
				"秦婆把桨往{player_name}怀里一送：“我听你的。船头朝哪边？”"
			]
		},
		"e09_report_rescue": {
			"speaker_id": "npc_ajiu",
			"speaker_name": "阿九",
			"lines": [
				"陶记客栈里，阿九小心捧出一只缺了口子的白碗，放到窗台上。",
				"“多谢{player_name}与苏姑娘在渡口相救。这是旧渡的信物。”",
				"“你若往北查下去，到了武当山门，报出这句接头暗号，自会有人替你作保。”"
			]
		},
		"e09_report_ledger": {
			"speaker_id": "npc_tao",
			"speaker_name": "陶掌柜",
			"lines": [
				"客栈窗台空荡荡的，窗下却多了一张湿漉漉的拓印。",
				"上面赫然是洛阳票号的暗章，旁边压着半个熟悉的手印——正是{player_name}父亲的手印！",
				"陆铮压低声音：“人没留住，但账拿到了。去洛阳票号旧库，这条线断不了。”"
			]
		},
		"e09_already_claimed": {
			"speaker_id": "npc_tao",
			"speaker_name": "陶掌柜",
			"lines": [
				"“该交割的都交割妥当啦，{player_name}想好动身，就去东头出镇口看看远行路标吧。”"
			]
		}
	}
