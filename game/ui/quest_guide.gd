extends RefCounted
## 只读既有任务状态。追踪的是一桩事，目标随地点与交付阶段重算。
static func entries() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var stage: String = GameState.quest_stage
	var flags: Dictionary = GameState.flags
	if GameState.current_map == "wudang":
		return _wudang_entries(GameState.wudang)
	if GameState.current_map == "posthouse":
		var view: Dictionary = GameState.chapter_view()
		var c: Dictionary = GameState.chapter
		var done := int(c.get("s01","") != "") + int(c.get("s02","") != "") + int(c.get("s03","") != "")
		var report := "已记 %d 条见闻     支线 %d / 3" % [c.get("clues",[]).size(),done]
		if c.get("stage") == "end" and c.get("finished"):
			rows.append(_onward())
		else:
			rows.append(_row("main","活人的丧席",view.get("goal","查访驿馆"),"",report))
		return rows
	if GameState.current_map == "qixi_bamboo":
		if GameState.chapter.get("finished",false):
			rows.append(_onward())
		elif stage == "ambush_done":
			rows.append(_row("main","渡口一诺","找船娘秦婆问渡","", "一条船，两岸的人都在等。"))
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
			rows.append(_row("main","渡口一诺","从东口出镇，去雁回渡","town_exit_east","也可在舆图上选青溪竹林。出发前可以去看看陆铮。"))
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
		if not GameState.road_memories.has("bell"):
			return _row("main","半声钟","按 G，沿西北山道上听钟岭","",reward,"武当案已结")
		return _row("main","故地重游","按 G，重访故地了却余事","",reward,"第二章已完")
	var note := "过三汊驿的石桥，向西北上山。"
	if not GameState.road_memories.has("bell"):
		note += "沿途也可先去听钟岭。"
	return _row("main","不许鸣的钟","按 G，点选武当山" if stage.is_empty() else "按 G，回武当山续查","",note,"第二章  ·  武当山")


static func wudang_place() -> String:
	return "武当钟楼" if GameState.wudang.get("stage") == "lights" else "武当山门"


static func _verdict_note(state: Dictionary) -> String:
	if state.get("verdict") == "publish":
		return "两户舍下家业，山道封闭。山门弟子护送，钟楼再战时架势上限 +12。"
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
			note = "前两拨正面叩门破守，架势剩 8 点以内才缴杆。末拨须破架或击倒。"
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
		notes.append("守渡救人　上钟楼时，气血上限多 16 点。" if GameState.ferry_choice == "rescue" else "截账夺印　持杆人和放鸽人起手架势都少 7 点。")
		notes.append("驿簿藏名　守钟和截信时，每手可多走一格。" if GameState.chapter.get("identity") == "hidden" else "驿簿具保　上钟楼时，架势上限多 15 点。")
		var limit: int = DataLoader.wudang.battle.limit
		match GameState.road_memories.get("bell",""):
			"quiet": notes.append("听钟岭托槌　守钟每拨多一手。首拨 %d 手，后两拨各 %d 手。" % [limit+1,limit])
			"rung": notes.append("听钟岭鸣钟　截信时限多一手，至多 %d 手。仍须在放鸽人到笼前拦住他。" % (limit+1))
			_: notes.append("守钟　首拨 %d 手，后两拨各 %d 手。钟若响了，还能截信。" % [limit,limit-1])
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
	if state.get("stage") in ["ending","end"]:
		notes.append("青鸬双印　再战按 4 贴身使半响钟，前两拨震退持杆人，末拨反震削架。")
	return notes


static func _row(id: String, title: String, goal: String, target: String, note: String, progress: String = "") -> Dictionary:
	return {"id":id,"title":title,"goal":goal,"target":target,"note":note,"progress":progress}
