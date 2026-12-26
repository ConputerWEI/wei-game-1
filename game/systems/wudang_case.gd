extends RefCounted
## 武当山案卷只保存玩家已做的事。瞬时动画、敌我棋盘和预判不进存档。
const CLUES := ["sleeve","oil","rope"]
const CROSSWIND := ["2","5"]
const HOMES := ["east","west"]
const STAGES := ["entry","court","lights","ready","choice","move","sword","ending","end"]
const ART := "skill_banxiangzhong"


static func fresh() -> Dictionary:
	return {"stage":"entry","clues":[],"out":[],"houses":[],"result":"","verdict":"","noodle":""}


static func _subset(list: Variant, domain: Array) -> bool:
	if not list is Array:
		return false
	for key: Variant in list:
		if key not in domain or list.count(key) != 1:
			return false
	return true


static func valid(s: Dictionary) -> bool:
	if not s.has_all(fresh().keys()) or s.size() != fresh().size() or s.stage not in STAGES:
		return false
	if not _subset(s.clues,CLUES) or not _subset(s.out,CROSSWIND) or not _subset(s.houses,HOMES):
		return false
	if s.noodle not in ["","trace","truth","copy"]:
		return false
	var p := STAGES.find(s.stage)
	if p == 0 and (s.noodle != "" or not s.clues.is_empty()):
		return false
	if (s.clues.size() == 3) != (p >= 2) or (s.out.size() == 2) != (p >= 3):
		return false
	if (p < 2 and not s.out.is_empty()) or (s.result not in ["held","chased"] if p >= 4 else s.result != ""):
		return false
	if p < 5:
		return s.verdict == "" and s.houses.is_empty()
	if s.verdict == "publish":
		return (s.stage == "move" and s.houses.size() < 2) or (p >= 7 and s.houses.size() == 2)
	return s.verdict == "conceal" and s.houses.is_empty() and (s.stage == "sword" or p >= 7)


static func step(state: Dictionary, action: String) -> Dictionary:
	if not valid(state):
		return {}
	var s := state.duplicate(true)
	if s.stage in ["court","ready","end"] and action == "noodle" and s.noodle == "":
		s.noodle = "trace"
	elif s.stage in ["court","ready","end"] and action in ["truth","copy"] and s.noodle == "trace":
		s.noodle = action
	elif s.stage == "entry" and action == "arrive":
		s.stage = "court"
	elif s.stage == "court" and action in CLUES and action not in s.clues:
		s.clues.append(action)
		if s.clues.size() == 3:
			s.stage = "lights"
	elif s.stage == "lights" and action in ["1","2","3","4","5"] and action not in s.out:
		if action not in CROSSWIND:
			s.out.clear()
		else:
			s.out.append(action)
			if s.out.size() == 2:
				s.stage = "ready"
	elif s.stage == "ready" and action in ["held","chased"]:
		s.result = action
		s.stage = "choice"
	elif s.stage == "choice" and action in ["publish","conceal"]:
		s.verdict = action
		s.stage = "move" if action == "publish" else "sword"
	elif s.stage == "move" and action in HOMES and action not in s.houses:
		s.houses.append(action)
		if s.houses.size() == 2:
			s.stage = "ending"
	elif s.stage == "sword" and action == "return_sword":
		s.stage = "ending"
	elif s.stage == "ending" and action == "close":
		s.stage = "end"
	else:
		return {}
	return s if valid(s) else {}


static func goal(s: Dictionary) -> String:
	match s.get("stage",""):
		"court": return "询问顾守拙、查油账与暗绳  %d / 3" % s.clues.size()
		"lights": return "挑出两盏逆风灯  %d / 2" % s.out.size()
		"ready": return "往东上钟楼，阻止鸣钟"
		"choice": return "替顾守拙和山下人做个决定"
		"move": return "分头通知两户人家搬走  %d / 2" % s.houses.size()
		"sword": return "去西侧解剑亭，归还佩剑"
		"ending": return "听顾守拙传授半响钟"
		"end": return "回访顾守拙，或上钟楼试招"
	return "到解剑亭听审"
