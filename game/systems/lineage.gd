extends RefCounted
## 师门与秘籍由剧情事实推导。不要求重复领取物品，退战和预览都不写练功进度。
const Arts := preload("res://systems/plain_arts.gd")
const CHAPTER := "skill_jinyan"
const REPORT := "skill_quanzhen_jian"
const WUDANG := "skill_taiji_quan"
const SHAOLIN := "skill_luohan"
const SCHOOLS := {WUDANG:"武当",SHAOLIN:"少林"}
const BOOKS := {"skill_shenmen":["武当","剑谱"],"skill_zhenwu":["武当","心诀"],
	"skill_dali":["少林","掌谱"],"skill_yiduwei":["少林","身法谱"]}
static var _lines := {}


static func fresh() -> Dictionary:
	return {"learned":[],"schools":[],"wins":{}}


static func source(state: Dictionary, id: String) -> String:
	var schools: Array = state.lineage.schools
	match id:
		REPORT:
			return "翻阅全真剑谱" if state.quest_stage == "reported" else ""
		CHAPTER:
			return "翻阅驿簿夹页" if state.chapter.get("finished",false) else ""
		WUDANG:
			return "拜师 · 顾守拙" if state.wudang.get("stage")=="end" else ""
		SHAOLIN:
			return "拜师 · 少林来使" if state.record_book.get("sect",{}).get("wins",0)>0 else ""
	if BOOKS.has(id) and BOOKS[id][0] in schools:
		return "研读 · "+str(BOOKS[id][1])
	return ""


static func learn(state: Dictionary, id: String) -> String:
	var journal: Dictionary = state.lineage
	if id in journal.learned or source(state,id).is_empty():
		return ""
	if _lines.is_empty():
		_lines = JSON.parse_string(FileAccess.get_file_as_string("res://generated/data/lineage.json"))
	for group: String in ["outer","inner","light"]:
		for row in Arts.catalog(group,state):
			if row.id != id or not _lines.has(row.name):
				continue
			if SCHOOLS.has(id):
				journal.schools.append(SCHOOLS[id])
			journal.learned.append(id)
			return _lines[row.name]
	return ""


static func train(journal: Dictionary, equipped: Array) -> void:
	for id: String in equipped:
		journal.wins[id] = mini(3,int(journal.wins.get(id,0))+1)


static func valid(state: Dictionary) -> bool:
	var journal: Variant = state.get("lineage")
	if not journal is Dictionary or journal.size()!=3 or not journal.get("schools") is Array or not journal.get("learned") is Array or not journal.get("wins") is Dictionary:
		return false
	var copy := state.duplicate()
	copy.lineage = fresh()
	for id: Variant in journal.learned:
		if not id is String or id in copy.lineage.learned or source(copy,id)=="":
			return false
		copy.lineage.learned.append(id)
		if SCHOOLS.has(id):
			copy.lineage.schools.append(SCHOOLS[id])
	if copy.lineage.schools != journal.schools:
		return false
	var total := 0
	for row: Dictionary in state.record_book.values():
		total += int(row.wins)
	var legal := {}
	for group: String in ["outer","inner","light"]:
		for row in Arts.catalog(group,state):
			if row.known:
				legal[row.id] = true
	var count := 0
	for id: Variant in journal.wins:
		var n: Variant = journal.wins[id]
		if not legal.has(id) or typeof(n) not in [TYPE_INT,TYPE_FLOAT] or n!=int(n) or n<1 or n>mini(3,total):
			return false
		count += int(n)
	return count <= 4*total
