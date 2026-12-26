extends RefCounted
## 奖励以已完成的剧情事实为准。经验和上限由此推导，不把面板加成写回基础值。

static func milestones(flags: Dictionary, chapter: Dictionary) -> Array[String]:
	var reached: Array[String] = ["start"]
	for key: String in ["bamboo_unlocked", "q_herb_done", "q_spear_done", "turn_in_claimed"]:
		if flags.get(key, false):
			reached.append({"bamboo_unlocked":"e04_ambush_jade", "q_herb_done":"q_herb_turnin",
				"q_spear_done":"q_spear_turnin", "turn_in_claimed":"e09_town_report"}[key])
	for key: String in ["s01", "s02", "s03"]:
		if not str(chapter.get(key, "")).is_empty():
			reached.append(chapter[key])
	if chapter.get("finished", false):
		reached.append("chapter")
	return reached


static func growth(rules: Dictionary, flags: Dictionary, chapter: Dictionary) -> Dictionary:
	var xp := 0
	var level := 1
	var next := 0
	for event: String in milestones(flags, chapter):
		xp += int(rules.get("rewards", {}).get(event, {}).get("xp", 0))
	var thresholds: Array = rules.get("growth", {}).get("thresholds", [0])
	for i in thresholds.size():
		if xp < int(thresholds[i]):
			next = int(thresholds[i])
			break
		level = i+1
	return {"level":level, "xp":xp, "next_xp":next}


static func allowed(equipment: Dictionary, items: Array, rules: Dictionary) -> bool:
	if equipment.size() != 3:
		return false
	for slot: String in ["weapon","armor","accessory"]:
		if not equipment.get(slot) is String:
			return false
		var id: String = equipment[slot]
		if not id.is_empty() and (id not in items or rules.get("gear",{}).get(id,{}).get("slot") != slot):
			return false
	return true


static func bonuses(gs: Node, rules: Dictionary) -> Dictionary:
	var total: Dictionary = gs.meridian_bonuses()
	var level: int = growth(rules, gs.flags, gs.chapter).level
	total.hp += (level-1)*int(rules.get("growth",{}).get("hp_per_level",0))
	if "item_recipe" in gs.inventory:
		total.hp += 5
	if "skill_zhiyan" in gs.learned_skills or "skill_zheyan" in gs.learned_skills:
		total.move += 1
	for id: String in gs.equipment.values():
		var changes: Dictionary = rules.get("gear",{}).get(id,{}).get("bonus",{})
		for stat: String in changes:
			# 兵器威力由 PlainArts 按招式类型匹配，不加到人物所有招式。
			if stat != "power":
				total[stat] += int(changes[stat])
	return total


static func sheet(gs: Node, db: Node) -> Dictionary:
	var rules: Dictionary = db.progression
	var result := growth(rules, gs.flags, gs.chapter)
	var plus := bonuses(gs, rules)
	result.merge({"name":gs.player_name,"hp":120+plus.hp,"move":3+plus.move,
		"posture":plus.posture,"heal":plus.heal,"equipment":gs.equipment.duplicate(),
		"gear":[],"bag":[],"companions":[],"quests":[]})
	for row: Dictionary in rules.get("gear",{}).values():
		var info := row.duplicate()
		info.owned = row.id in gs.inventory
		result.gear.append(info)
	for id: String in gs.inventory:
		if id not in rules.get("gear",{}):
			result.bag.append(db.items.get(id,{}).get("name",id))
	for id: String in ["ally_lu","ally_su"]:
		var lu := id == "ally_lu"
		var skill := "skill_hengjianglan" if lu else "skill_xudengzhen"
		var tip := "还枪、好感四十，向陆铮请教杨家枪法" if lu else "交差、好感六十，向苏晚晴请教金针渡穴"
		if skill in gs.learned_skills:
			tip = "已传授" + str(db.martial_arts[skill].name)
		result.companions.append({"id":id,"name":"陆铮" if lu else "苏晚晴",
			"affection":gs.affection[id],"joined":id in gs.party,"active":id == gs.deployed_ally(),"tip":tip})
	if not gs.chapter.is_empty():
		for key: String in ["s01","s02","s03"]:
			var detail: String = {"s01":"礼房 · 查礼簿","s02":"纸扎铺 · 送判官","s03":"车马棚 · 辨双马"}[key]
			result.quests.append(detail + ("　已结" if not gs.chapter[key].is_empty() else "　未结"))
	else:
		result.quests.append("还一杆枪　" + ("已结" if gs.flags.q_spear_done else "拿枪找陆铮" if gs.flags.q_spear_collected else "找周铁匠"))
		result.quests.append("缺一味药　" + ("已结" if gs.flags.q_herb_done else "交给许郎中" if gs.flags.q_herb_collected else "到渡口拾药"))
		result.quests.append("空伞摊　" + ("查过秤盘" if gs.flags.umbrella_clue else "交信后留意街对面"))
	return result
