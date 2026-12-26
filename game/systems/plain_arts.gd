extends RefCounted
## 战前配招。空数组表示随行程推荐，手选或迁移旧档时记录四个招式 ID。
const SOURCE := "res://generated/data/arts.json"
const SLOTS := ["outer","outer","inner","light"]
const LINEAGE_IDS := ["skill_taiji_quan","skill_shenmen","skill_luohan","skill_dali",
	"skill_quanzhen_jian","skill_zhenwu","skill_yiduwei","skill_jinyan"]
static var _table: Dictionary = {}
static var _index: Dictionary = {}


static func _read() -> void:
	if not _table.is_empty():
		return
	_table = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	for key: String in ["outer","inner","light"]:
		for entry: Dictionary in _table[key]:
			var row := entry.duplicate()
			row.group = key
			_index[row.id] = row


# 快捷配招保留配表顺序，即使一组尚未习得，另一组的按键也不变。
static func pair_slots(state: Dictionary) -> Array[Dictionary]:
	_read()
	var options: Array[Dictionary] = []
	for pair: Dictionary in _table.pairs:
		var ready := _known(_index[pair.action],state) and _known(_index[pair.partner],state)
		options.append(pair.duplicate() if ready else {})
	return options


static func carried_weapons(inventory: Array) -> Array[String]:
	_read()
	var carried: Array[String] = []
	for id: String in _table.weapons:
		if id in inventory:
			carried.append(id)
	return carried


static func record_names() -> Dictionary:
	_read()
	return _table.records.duplicate()


static func _known(row: Dictionary, state: Dictionary) -> bool:
	match row.unlock:
		"start":
			return true
		"learned":
			if row.id in LINEAGE_IDS:
				var lineage: Variant = state.get("lineage")
				return lineage is Dictionary and lineage.get("learned") is Array and lineage.learned.has(row.id)
			return state.get("learned_skills") is Array and row.id in state.learned_skills
		"chapter":
			return state.get("chapter") is Dictionary and state.chapter.get("finished") == true
		"reported":
			return state.get("quest_stage") == "reported"
		"luoyang":
			return state.get("luoyang") is Dictionary and state.luoyang.get("stage") == "end"
		"sect":
			var book: Variant = state.get("record_book")
			if not book is Dictionary or not book.get("sect") is Dictionary:
				return false
			var wins: Variant = book.sect.get("wins")
			return typeof(wins) in [TYPE_INT,TYPE_FLOAT] and wins >= 1 and wins == floorf(wins)
	return false


static func valid(slots: Array, snapshot: Dictionary) -> bool:
	if slots.is_empty():
		return true
	if slots.size() != SLOTS.size():
		return false
	_read()
	for i in slots.size():
		if not slots[i] is String or not _index.has(slots[i]):
			return false
		var row: Dictionary = _index[slots[i]]
		if row.group != SLOTS[i] or not _known(row,snapshot):
			return false
	return slots[0] != slots[1]


## 旧档的两个主动位保留原有顺序。只推荐缺少的内功与轻功，不替玩家换招。
static func migrated(state: Dictionary, old: Array) -> Array[String]:
	if old.size() != 2 or not old[0] is String or not old[1] is String:
		return []
	_read()
	var slots := _recommended(state)
	slots[0] = old[0]
	slots[1] = old[1]
	if not valid(slots,state):
		return []
	return slots


static func snapshot(gs: Node) -> Dictionary:
	var state := {}
	for key: String in ["learned_skills","quest_stage","chapter","equipment","loadout","record_book","luoyang","lineage"]:
		if key in gs:
			state[key] = gs.get(key)
	# 旧的总移动已算过“习得任一轻功”，这里仅保留经脉的步数，改由出战身法提供其余格数。
	var bonus: Dictionary = gs.combat_bonuses() if gs.has_method("combat_bonuses") else {}
	var channels: Dictionary = gs.meridian_bonuses() if gs.has_method("meridian_bonuses") else {}
	state.hp_bonus = int(bonus.get("hp",0))
	state.move_bonus = int(channels.get("move",0))
	state.heal_bonus = int(channels.get("heal",0))
	# 只读曲池原有的经脉字段。旧装备的削架已另行换算，不可重复计入。
	state.power_bonus = int(channels.get("posture",0))
	return state


static func rank(id: String, state: Dictionary) -> int:
	var lineage: Variant = state.get("lineage")
	if not lineage is Dictionary or not lineage.get("wins") is Dictionary:
		return 1
	var n: Variant = lineage.wins.get(id,0)
	if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n != floorf(n):
		return 1
	return 3 if n >= 3 else (2 if n >= 1 else 1)


## 在副本上计算重数加成，翻页、预览与开战都从同一份基础值重算。
static func _trained(id: String, state: Dictionary) -> Dictionary:
	var row: Dictionary = _index[id].duplicate()
	row.rank = rank(id,state)
	var extra := int(row.rank)-1
	match row.group:
		"outer":
			row.power = int(row.power)+2*extra
		"inner":
			row.hp = int(row.hp)+4*extra
		"light":
			row.heal = int(row.heal)+extra
	return row


static func catalog(group: String, state: Dictionary) -> Array[Dictionary]:
	_read()
	var out: Array[Dictionary] = []
	for original: Dictionary in _table[group]:
		var row := _trained(original.id,state)
		row.known = _known(row,state)
		if group == "outer":
			row.pair_hint = ""
			for pair: Dictionary in _table.pairs:
				if row.id in [pair.action,pair.partner]:
					row.pair_hint = _pair_note(pair)
					break
		out.append(row)
	return out


static func _pair_note(pair: Dictionary) -> String:
	return "%s与%s同用，%s命中回血 +%d" % [
		_index[pair.action].name,_index[pair.partner].name,_index[pair.action].name,pair.heal]


static func _recommended(state: Dictionary) -> Array[String]:
	# 通过拜师、读谱新学的招只应在玩家手选后上阵。
	var slots: Array[String] = ["skill_boyu","skill_koumen","skill_tingchaojue","skill_caoshangfei"]
	for row: Dictionary in _table.light:
		if row.id not in LINEAGE_IDS and _known(row,state):
			slots[3] = row.id
	for id: String in ["skill_guifan","skill_banxiangzhong","skill_xianglong"]:
		if _known(_index[id],state):
			slots[1] = id
	for id: String in ["skill_hengjianglan","skill_yiyangzhi"]:
		if _known(_index[id],state):
			slots[0] = id
	return slots


static func _resolve(row: Dictionary, inner: Dictionary, light: Dictionary, weapon: Dictionary, state: Dictionary, pair: Dictionary) -> Dictionary:
	var power := int(row.power)
	var heal := int(row.heal)+int(inner.heal)+int(light.heal)
	var links := PackedStringArray()
	var channel := int(state.get("power_bonus",0))
	if channel > 0:
		power += channel
		links.append("曲池 +%d" % channel)
	if row.school == inner.school:
		power += int(_table.same_school)
		links.append("%s同门 +%d" % [inner.school,_table.same_school])
	if row.type == weapon.get("type"):
		power += int(weapon.power)
		links.append("%s +%d" % [weapon.name,weapon.power])
	var trinket: Dictionary = _table.accessories.get(state.get("equipment",{}).get("accessory",""),{})
	if not trinket.is_empty():
		power += int(trinket.power)
		links.append("%s +%d" % [trinket.name,trinket.power])
	for passive: Dictionary in [inner,light]:
		if passive.boost == row.kind:
			power += int(passive.power)
			links.append("%s +%d" % [passive.name,passive.power])
	if pair.get("action") == row.id:
		heal += int(pair.heal)
		links.append(pair.name)
	if heal > 0:
		heal += int(state.get("heal_bonus",0))
		links.append("回血 %d" % heal)
	return {"id":row.id,"name":row.name,"kind":row.kind,"grade":row.grade,"rank":row.rank,"power":power,"reach":int(row.reach),
		"area":int(row.area),"heal":heal,"note":" · ".join(links)}


## 面板预览与正式开战共用。只读状态，不修改招谱、胜场、装备或存档。
static func resolve(state: Dictionary, preferred: Array) -> Dictionary:
	_read()
	var slots: Array[String] = []
	if not preferred.is_empty() and valid(preferred,state):
		slots.assign(preferred)
	else:
		slots = _recommended(state)
	var inner := _trained(slots[2],state)
	var light := _trained(slots[3],state)
	var equipment: Dictionary = state.get("equipment",{})
	var weapon: Dictionary = _table.weapons.get(equipment.get("weapon",""),{})
	var pair := {}
	var pair_note := ""
	for link: Dictionary in _table.pairs:
		if link.action in [slots[0],slots[1]] and link.partner in [slots[0],slots[1]]:
			pair = link
			pair_note = _pair_note(link)
			break
	var arts: Array[Dictionary] = []
	for i in 2:
		arts.append(_resolve(_trained(slots[i],state),inner,light,weapon,state,pair))
	return {"hp":int(_table.hp)+int(inner.hp)+int(state.get("hp_bonus",0)),
		"steps":int(_table.steps)+int(light.move)+int(state.get("move_bonus",0)),
		"arts":arts,"loadout":slots,"school":inner.school,"weapon":weapon.get("name","未装备"),
		"inner":inner.name,"light":light.name,"pair_note":pair_note,"same_school":int(_table.same_school)}


static func build(gs: Node) -> Dictionary:
	var state := snapshot(gs)
	return resolve(state,state.get("loadout",[]))
