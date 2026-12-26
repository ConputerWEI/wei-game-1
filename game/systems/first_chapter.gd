extends RefCounted
## 三汊驿。选项通常以目标页命名，分支、证词和一次性报酬在这里结算。

const CLUES := ["tables", "child", "kitchen"]
const FISH_TABLES := ["goose", "cormorant"]
const METHODS := ["pole", "umbrella", "wall"]
const TACTICS := ["rope", "whistle"]
const IDENTITIES := ["hidden", "guarantor"]
const REWARDS := {"s01": ["recipe", "token"], "s02": ["swallow", "paper"], "s03": ["saddle", "pass"]}
const SIDE_PAGES := {
	"s01": ["s01", "compare", "chase"],
	"s02": ["s02", "pole", "umbrella", "wall", "wet", "debt"],
	"s03": ["s03", "hoof", "lure", "cart_one", "cart_two", "cart_three", "horses"]
}


static func initial(route: String) -> Dictionary:
	if route not in ["rescue", "ledger"]:
		return {}
	return {
		"stage": "door", "route": route, "tactic": "", "identity": "", "finished": false,
		"clues": [], "moves": [], "s01": "", "s02": "", "s03": ""
	}


static func valid(state: Dictionary, route: String) -> bool:
	if route not in ["rescue", "ledger"] or state.get("route") != route:
		return false
	for key: String in ["stage", "tactic", "identity", "s01", "s02", "s03"]:
		if not state.get(key) is String:
			return false
	if not state.get("clues") is Array or not state.get("moves") is Array or not state.get("finished") is bool:
		return false
	var clues: Array = state.clues
	var stage: String = state.stage
	for clue: Variant in clues:
		if clue not in CLUES or clues.count(clue) != 1:
			return false
	# 旧档没有验过的席位和回作坊标记。现场的鱼骨与证词分别保存，不能把猜错算作调查。
	var inspected: Variant = state.get("ruled_out",[])
	var ready := clues.size() >= 2
	if not inspected is Array or not state.get("prepared",false) is bool:
		return false
	if not ready and (not inspected.is_empty() or state.get("prepared",false)):
		return false
	for table: Variant in inspected:
		if table not in FISH_TABLES or inspected.count(table) != 1:
			return false
	var moves: Array = state.moves
	if not moves.is_empty():
		if moves.size() != 1 or moves[0] not in METHODS or stage not in ["s02", "wet", moves[0]]:
			return false
	if stage in METHODS and not moves.has(stage):
		return false

	var side := stage == "sides"
	for key: String in REWARDS:
		if state[key] != "" and state[key] not in REWARDS[key]:
			return false
		if stage in SIDE_PAGES[key]:
			if state[key] != "":
				return false
			side = true
		if stage in REWARDS[key]:
			if state[key] != stage:
				return false
			side = true

	# 结案后折返做支线，章末阅历和两枚印记仍须保留。
	if state.finished:
		return (side or stage in ["end", "registry"]) and state.identity in IDENTITIES and state.tactic in TACTICS and ready
	if stage in ["door", "welcome", "seat"]:
		return clues.is_empty() and state.tactic == "" and state.identity == "" and _side_count(state) == 0
	if stage in ["battle", "sign"]:
		return ready and state.tactic in TACTICS and state.identity == ""
	if state.identity != "":
		if state.identity not in IDENTITIES or state.tactic not in TACTICS or not ready:
			return false
		return stage in [state.identity, "board", "trace"]
	if state.tactic != "":
		return false
	if side or stage == "hall":
		return true
	if stage in CLUES:
		return clues.has(stage)
	if stage == "shavings":
		return "child" in clues and "kitchen" in clues
	return ready and stage in ["review", "guess", "wrong", "egret", "follow", "coffin", "plan"]


static func _side_count(state: Dictionary) -> int:
	var count := 0
	for key: String in REWARDS:
		if state[key] != "":
			count += 1
	return count


static func _page(state: Dictionary) -> String:
	match state.stage:
		"welcome", "seat", "end":
			return state.stage + "_" + state.route
		"registry":
			return "registry_" + state.identity
		"hall":
			if state.get("prepared",false):
				return "ready"
			if state.clues.size() == CLUES.size():
				return "solved"
			if state.clues.size() == 2:
				for missing: String in CLUES:
					if missing not in state.clues:
						return "pair_"+missing
		"wrong":
			var excluded: Array = state.get("ruled_out",[])
			if not excluded.is_empty() and excluded.back() == "cormorant":
				return "wrong_cormorant"
		"s02":
			if not state.moves.is_empty():
				return "crossing"
		"sides":
			if _side_count(state) == REWARDS.size():
				return "letter"
	return state.stage


static func view(state: Dictionary, content: Dictionary) -> Dictionary:
	if not state.get("route") is String or not valid(state, state.route):
		return {}
	var page: Dictionary = content.get(_page(state), {}).duplicate(true)
	if page.is_empty():
		return {}
	if state.stage == "coffin" and page.has("answers"):
		page.body = page.body.replace("{answer}", page.answers[state.route])
	if state.stage == "end":
		page.body = page.body.replace("{echo}",content[state.identity].echo)
	if state.stage == "review":
		# 只读玩家查过的口供，不会替玩家补上遗漏的一处。
		var parts := PackedStringArray()
		for clue: String in state.clues:
			parts.append(content[clue].record.get_slice("　",1))
		page.body = "".join(parts)
	var choices := []
	for option: Dictionary in page.actions:
		var id: String = option.id
		if id in state.clues or id in state.moves or id in state.get("ruled_out",[]) or (id in REWARDS and state[id] != ""):
			continue
		choices.append(option)
	page.actions = choices
	return page


# 从已归档的证词、落款还原纪事。旧档无需另存一份文本。
static func journal(state: Dictionary, content: Dictionary) -> PackedStringArray:
	var notes := PackedStringArray()
	if state.get("finished",false):
		notes.append(content["end_"+state.route].record)
	for clue: String in state.get("clues",[]):
		notes.append(content[clue].record)
	if state.get("identity","") in IDENTITIES:
		notes.append(content[state.identity].record)
	return notes


static func step(state: Dictionary, action: String, content: Dictionary) -> Dictionary:
	var fail := {"ok": false, "state": state.duplicate(true), "reward": ""}
	var page := view(state, content)
	if page.is_empty():
		return fail
	# 战斗由场景接管。胜利是唯一可由外部传入的事件，没有可点击的跳过按钮。
	var offered: bool = state.stage == "battle" and action == "won"
	for option: Dictionary in page.actions:
		if option.id == action:
			offered = true
			break
	if not offered:
		return fail
	var result := state.duplicate(true)
	var reward := ""
	result.stage = action
	match action:
		"enter":
			result.stage = "welcome"
		"sit":
			result.stage = "seat"
		"goose", "cormorant":
			result.stage = "wrong"
			if not result.has("ruled_out"):
				result.ruled_out = []
			result.ruled_out.append(action)
		"hall":
			if state.stage == "plan":
				result.prepared = true
		"won":
			result.stage = "sign"
		"finish":
			result.stage = "end"
			result.finished = true
			reward = "chapter"
		"back":
			result.stage = "end" if state.finished else "hall"
	if action in CLUES:
		result.clues.append(action)
	elif action in TACTICS:
		result.tactic = action
		result.stage = "battle"
	elif action in IDENTITIES:
		result.identity = action
	elif action in METHODS:
		result.moves.append(action)
		if result.moves.size() == 2:
			result.moves.clear()
			result.stage = "debt"
	for key: String in REWARDS:
		if action in REWARDS[key]:
			if state[key] != "":
				return fail
			result[key] = action
			reward = action
	if not valid(result, state.route) or not content.has(_page(result)):
		return fail
	return {"ok": true, "state": result, "reward": reward}
