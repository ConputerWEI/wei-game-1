extends RefCounted
## 只读棋盘，每次只建议一步。走完后根据新站位重新选招，接管时没有遗留指令。
const Grid := preload("res://combat/battle_grid.gd")


static func plan(grid: Grid, units: Array[Dictionary], actor: Dictionary, goal: String,
		budget: int, skills: Array[String], arts: Dictionary, can_heal: bool) -> Dictionary:
	var taken := {}
	var live := {}
	for unit: Dictionary in units:
		if unit.alive:
			taken[unit.cell] = true
			live[unit.id] = unit
	var priorities: Array[String] = []
	match goal:
		"rope":
			priorities = ["rope_0","rope_1"]
			if actor.id == "ally":
				priorities.reverse()
		"whistle","ledger":
			priorities = ["enemy_bearer"]
		"rescue":
			var courier: Dictionary = live.get("npc_ajiu",{})
			if can_heal and not courier.is_empty() and courier.hp < courier.max_hp:
				var needle := _command(grid, taken, actor, courier, budget, "heal", int(arts.skill_xudengzhen.range))
				if not needle.is_empty():
					return needle
			# 先在桥头截住钩手，医者留下看护，避免下一轮远离阿九。
			if actor.sprite_role == "ally_su":
				budget = 0
			priorities = ["enemy_hook","enemy_crossbow","enemy_bearer"]
	for id: String in priorities:
		var target: Dictionary = live.get(id,{})
		if target.is_empty():
			continue
		var best := {}
		var power := -1
		for key: String in skills:
			var art: Dictionary = arts.get("skill_"+key, {})
			var reach := int(art.get("range",1))
			var option := _command(grid,taken,actor,target,budget,key,reach)
			if option.is_empty():
				continue
			# 在本回合能触及目标的招式中优先破防，其次是就近移动。
			var score := int(art.get("posture",20)) + 100 * int(option.close)
			if score > power:
				power = score
				best = option
		if not best.is_empty():
			return best
	return {}


static func _command(grid: Grid, taken: Dictionary, actor: Dictionary, target: Dictionary,
		budget: int, skill: String, reach: int) -> Dictionary:
	if Grid.distance(actor.cell,target.cell) <= reach:
		return {"cell":target.cell,"skill":skill,"close":true}
	if budget <= 0:
		return {}
	var route := grid.path(actor.cell,target.cell,taken,reach)
	if route.is_empty():
		return {}
	return {"cell":route[mini(budget,route.size())-1], "skill":"", "close":route.size() <= budget}
