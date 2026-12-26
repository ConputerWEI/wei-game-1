extends RefCounted
## 只读既有任务状态。追踪的是一桩事，目标随地点与交付阶段重算。
static func entries() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var stage: String = GameState.quest_stage
	var flags: Dictionary = GameState.flags
	if GameState.current_map == "luoyang":
		rows.append(_bank_entry())
		return rows
	if GameState.current_map == "wudang":
		return _wudang_entries(GameState.wudang)
	if GameState.current_map == "posthouse":
		var view: Dictionary = GameState.chapter_view()
		var c: Dictionary = GameState.chapter
		var done := int(c.get("s01","") != "") + int(c.get("s02","") != "") + int(c.get("s03","") != "")
		var report := "已记 %d 条见闻     支线 %d / 3" % [c.get("clues",[]).size(),done]
		if c.get("stage") == "end" and c.get("finished"):
			rows.append(_onward())
		elif c.get("stage") in ["plan","battle"] or (c.get("stage") == "hall" and c.get("prepared")):
			var goal := "回作坊找桑禾" if c.stage == "hall" else "与同伴击退拦车的追兵"
			rows.append(_row("main","活人的丧席",goal,"","桑禾带车突围。无论从哪扇门走，击退三名追兵就能过关。",report))
		else:
			rows.append(_row("main","活人的丧席",view.get("goal","查访驿馆"),"",report))
		return rows
	if GameState.current_map == "qixi_bamboo":
		if GameState.chapter.get("finished",false):
			rows.append(_onward())
		elif stage == "ambush_done":
			rows.append(_row("main","渡口一诺","找船娘秦婆问渡","", "选好船后，与同伴击退三名拦路人。按 K 可先配好武功。"))
		elif stage == "ferry_chosen":
			rows.append(_row("main","渡口一诺","击退渡口的敌人","","钩手、押匣人和弩手挡住了去路。选好武功，点红格出招。"))
		else:
			rows.append(_row("main","归去来","回青溪镇找陶掌柜" if stage == "battle_won" else "回镇，转道三汊驿","", "从舆图回到青溪镇。"))
		if not flags.q_herb_collected:
			rows.append(_row("herb","溪边药篓","拾起红布条旁的药篓","", "带回镇南，交给许郎中。"))
		return rows
	match stage:
		"start":
			rows.append(_row("main","有人喊你","听听阿九要说什么","npc_ajiu","阿九在镇口拦住你，像是见了鬼。"))
		"letter_received":
			rows.append(_row("main","死过一回的人","问陶掌柜，谁来报过丧","npc_tao","昨夜有人顶着你的名字溺水。去陶记问问，阿九之前还有谁来过。"))
		"inn_delivered":
			if not GameState.has_inn_lead():
				rows.append(_row("main","谁在等这声响","追到东边驿站，护住渡账","npc_chen","陈伯往东边的驿站去了。脚下有深浅不一的印子，碎碗底下露出半只鸟。"))
			else:
				var evidence := "裹红巾的伞贩抱着金锁匣去了驿站。" if flags.umbrella_clue else "陶掌柜已托人通知船户。"
				rows.append(_row("main","驿站惊变","到东边驿站找陈伯","npc_chen",evidence+"渡账里记着谁，谁就有危险。"))
		"ambush_done":
			rows.append(_row("main","渡口一诺","从东口出镇，去雁回渡","town_exit_east","渡口有人拦路。出发前可看看陆铮，按 K 配好武功。"))
		"battle_won":
			rows.append(_row("main","归去来","回陶记，给掌柜报信","npc_tao","将渡口发生的事告诉陶掌柜。"))
		"reported":
			var complete: bool = GameState.chapter.get("finished",false)
			var lead := "阿九听见落水人嘱咐，少摆一桌。去三汊驿查这场丧席。" if GameState.ferry_choice == "rescue" else "沈泊川的手印押在席钱下。去三汊驿查请客的人。"
			rows.append(_onward() if complete else _row("main","活人的丧席","打开舆图，前往三汊驿","",lead))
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


static func _onward() -> Dictionary:
	var stage: String = GameState.wudang.get("stage","")
	if stage == "end":
		var reward := _verdict_note(GameState.wudang)
		if GameState.luoyang.get("stage") != "end":
			var goal := "按 G，乘船东去洛阳" if GameState.luoyang.is_empty() else "按 G，回洛阳票号"
			return _row("main","死人领钱",goal,"","雁回渡东边有船。也可在舆图上直接点选洛阳。","第三章  ·  洛阳")
		if not GameState.road_memories.has("bell"):
			return _row("main","半声钟","按 G，沿西北山道上听钟岭","",reward,"洛阳案已结")
		return _row("main","故地重游","按 G，重访故地了却余事","",reward,"第三章已完")
	var note := "过三汊驿的石桥，向西北上山。"
	if not GameState.road_memories.has("bell"):
		note += "沿途也可先去听钟岭。"
	return _row("main","不许鸣的钟","按 G，点选武当山" if stage.is_empty() else "按 G，回武当山续查","",note,"第二章  ·  武当山")


static func wudang_place() -> String:
	return "武当钟楼" if GameState.wudang.get("stage") == "lights" else "武当山门"


static func _bank_entry() -> Dictionary:
	var state := GameState.luoyang
	var note := "初七，票号门前排起长队。矮窗边的老婆婆拦住了我。"
	match state.get("stage"):
		"print":
			note = "喊了一声沈泊川，三个人齐声答应。去账台看看历年的领条。"
		"alarm":
			note = "领条上的印是木模按出来的。后库起火，方才应声的三个人还在里面！"
		"won":
			note = "人和总账都已救出，阮小秤在柜前等我。"
		"testimony","end":
			note = "带走总账，票号停兑。阮小秤在门口摆起了摊。" if state.get("ledger") == "keep" else "总账留在柜上，三家各执一联存根，襄阳的粮船照走。"
	return _row("main","死人领钱",GameState.get_quest_objective(),"",note,"第三章  ·  洛阳票号")


static func _verdict_note(state: Dictionary) -> String:
	if state.get("verdict") == "publish":
		return "顾守拙洗清了嫌疑，山下两户人家已搬离。后山封路，去听钟岭须绕官道。"
	return "顾守拙交剑离山。循一高一低两盏灯，武当与听钟岭之间有条近路。"


static func _wudang_entries(state: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var stage: String = state.get("stage","entry")
	var progress := ""
	var note := "阿九教过我，叩碗一重一轻。" if GameState.ferry_choice == "rescue" else "青溪带来的拓印上，留着洛阳票号的暗章。"
	match stage:
		"court":
			note = "顾守拙被指私吞十二年灯油钱。可沿山门查证，听听他怎么说。"
		"lights":
			note = "比一比灯焰偏向，熄掉逆风的两盏。"
		"ready":
			note = "4 回合内取胜，钟就不会响。再晚些取胜，追上信鸽也能过关。"
		"choice":
			note = "亮账能还顾守拙清白，却得迁户封山。守口能留住夜路，他就得交剑下山。"
		"move":
			note = "先送两户人家离开，才能当众摊开油账。山道从此要封了。"
		"sword":
			note = "守住账上的名字，替顾守拙还剑。往后赶夜路的人还能从后山过。"
		"ending","end":
			progress = "山门护送" if state.get("verdict") == "publish" else "留灯暗号"
			note = _verdict_note(state)
	var place := wudang_place()
	if stage == "end" and GameState.luoyang.get("stage") != "end":
		rows.append(_onward())
	else:
		rows.append(_row("main","不许鸣的钟",GameState.get_quest_objective(),"",note,
			place if progress.is_empty() else place + "   ·   " + progress))
	if stage in ["court","ready","end"]:
		match state.get("noodle",""):
			"":
				rows.append(_row("noodle","第七碗素面","查看灶边留书" if "west" in state.houses else "找掌勺师兄打听","","山门旁的灶台上，搁着一只空碗。",place))
			"trace":
				rows.append(_row("noodle","第七碗素面","顺着空碗找吃面的人","","七碗素面，少的偏是没搁葱的那碗。",place))
	return rows


static func wudang_notes() -> PackedStringArray:
	var state: Dictionary = GameState.wudang
	var notes := PackedStringArray()
	var keys: Array = state.get("clues",[]).duplicate()
	if state.get("stage") == "ready":
		keys.clear()
		notes.append("点青格走位，选好武功后点对手出招。轻功已算入步数。")
		notes.append("假香客的长杆能打两格，放鸽人的袖镖能打四格。击退两人即可。")
	elif state.get("stage") in ["move","sword","ending","end"]:
		keys.clear()
		if state.get("verdict") == "publish":
			if not state.get("houses",[]).is_empty():
				keys.append("escort_" + str(state.houses[0]))
			else:
				keys.append("cost")
		else:
			keys.append("oath")
		if state.stage in ["ending","end"]:
			keys.append("public_reward" if state.verdict == "publish" else "secret_reward")
	if state.get("noodle") in ["truth","copy"]:
		keys.append(state.noodle)
	for key: String in keys:
		var line: Array = DataLoader.wudang.lines.get(key,[])
		if line.size() == 2:
			notes.append("%s　%s" % [line[0],line[1]])
	if state.get("stage") == "end":
		notes.append("太极剑法　按 K 配入外功，命中时也能伤及对手身旁的敌人。")
	return notes


static func _row(id: String, title: String, goal: String, target: String, note: String, progress: String = "") -> Dictionary:
	return {"id":id,"title":title,"goal":goal,"target":target,"note":note,"progress":progress}
