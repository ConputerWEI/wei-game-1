extends RefCounted
## 只读既有任务状态。追踪的是一桩事，目标随地点与交付阶段重算。
static func entries() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var stage: String = GameState.quest_stage
	var flags: Dictionary = GameState.flags
	if GameState.current_map == "posthouse":
		var view: Dictionary = GameState.chapter_view()
		var c: Dictionary = GameState.chapter
		var done := int(c.get("s01","") != "") + int(c.get("s02","") != "") + int(c.get("s03","") != "")
		var report := "证词 %d / 3     支线 %d / 3" % [c.get("clues",[]).size(),done]
		rows.append(_row("main","活人的丧席",view.get("goal","查访驿馆"),"",report))
		return rows
	if GameState.current_map == "qixi_bamboo":
		if stage == "ambush_done":
			rows.append(_row("main","渡口一诺","找船娘秦婆问渡","", "一条船，两岸的人都在等。"))
		else:
			rows.append(_row("main","归去来","回青溪镇找陶掌柜" if stage == "battle_won" else "回镇，转道三汊驿","", "从舆图回到青溪镇。"))
		if not flags.q_herb_collected:
			rows.append(_row("herb","溪边药篓","拾起红布条旁的药篓","", "带回镇南，交给许郎中。"))
		return rows
	match stage:
		"start":
			rows.append(_row("main","一纸讣帖","上前询问负伤的阿九","npc_ajiu","镇口的牌坊下，有个信使捂着伤口。"))
		"letter_received":
			rows.append(_row("main","一纸讣帖","去陶记客栈找陶掌柜","npc_tao","阿九要你亲手把讣帖交给掌柜。"))
		"inn_delivered":
			rows.append(_row("main","空伞疑云","到东边驿站找陈伯","npc_chen","若想查清刚才的人去了哪里，可先回头看一眼伞摊。"))
		"ambush_done":
			rows.append(_row("main","渡口一诺","从东口出镇，去雁回渡","town_exit_east","也可在舆图上选青溪竹林。出发前可以去看看陆铮。"))
		"battle_won":
			rows.append(_row("main","归去来","回陶记客栈向掌柜复命","npc_tao","将渡口发生的事告诉陶掌柜。"))
		"reported":
			var complete: bool = GameState.chapter.get("finished",false)
			rows.append(_row("main","故地重游" if complete else "活人的丧席","回三汊驿了却余事" if complete else "打开舆图，前往三汊驿","", "启程之前，也可以留在镇上找同伴切磋。"))
		_:
			rows.append(_row("main","雁回渡",GameState.get_quest_objective(),"",""))
	if not flags.q_herb_done:
		if flags.q_herb_collected:
			rows.append(_row("herb","溪边药篓","把药篓交给许郎中","npc_xu","许郎中就在长街南侧。"))
		elif not flags.q_herb_accepted:
			rows.append(_row("herb","溪边药篓","找镇南的许郎中问诊","npc_xu","许郎中正为缺药发愁。"))
		elif flags.bamboo_unlocked:
			rows.append(_row("herb","溪边药篓","去竹林溪边寻找药篓","town_exit_east","沿溪寻找红布条，记得把药送回青溪镇。"))
		else:
			rows.append(_row("herb","溪边药篓","先"+str(rows[0].goal),rows[0].target,"竹林暂时去不了，推进主线后再到溪边找药。"))
	if not flags.q_spear_done:
		if not flags.q_spear_collected:
			rows.append(_row("spear","故人旧枪","向周铁匠打听旧枪","npc_zhou","铁匠在长街西南。"))
		elif stage in ["ambush_done","battle_won","reported"]:
			rows.append(_row("spear","故人旧枪","将旧枪还给陆铮","ally_lu","驿站遇袭之后，陆铮才会出现。"))
		else:
			rows.append(_row("spear","故人旧枪","先"+str(rows[0].goal),rows[0].target,"旧枪已经在身上，等镇上传来消息再寻它的主人。"))
	return rows

static func _row(id: String, title: String, goal: String, target: String, note: String) -> Dictionary:
	return {"id":id,"title":title,"goal":goal,"target":target,"note":note}
