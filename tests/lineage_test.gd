extends SceneTree
## 只写测试存档。核验两路旧进度、授业资格、练功与新档滚回。
const Arts := preload("res://systems/plain_arts.gd")
const Lineage := preload("res://systems/lineage.gd")
const SLOTS := ["skill_shenmen","skill_luohan","skill_zhenwu","skill_yiduwei"]
var gs: Node
var failed := false
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		printerr("LINEAGE_FAIL ",msg)
		failed = true


func _run() -> void:
	gs = root.get_node("GameState")
	var old: String = gs._save_dir
	var scratch := "user://school_"+str(Time.get_ticks_usec())
	gs._save_dir = scratch
	_check(DirAccess.make_dir_absolute(scratch)==OK,"scratch")
	for route in ["rescue","ledger"]:
		gs.reset_new_game()
		for id: String in Arts.LINEAGE_IDS:
			_check(gs.study_art(id).is_empty(),"early "+id)
		_check(gs.enter_wudang(route),"preset")
		_check(gs.art_source(Lineage.WUDANG).is_empty(),"Wudang needs verdict")
		_check(gs.study_art(Lineage.REPORT)!="" and gs.study_art(Lineage.CHAPTER)!="","two early books")
		var order := "arrive sleeve oil rope 2 5 "+("held publish west east close" if route=="rescue" else "chased conceal return_sword close")
		for key in order.split(" "):
			if key in ["held","chased"]:
				gs.tower_active = true
			_check(gs.wudang_step(key),key)
		_check(gs.study_art("skill_shenmen")=="","master required")
		_check(gs.study_art(Lineage.WUDANG).begins_with("顾守拙"),"master")
		_check(gs.study_art(Lineage.WUDANG)=="","cannot repeat")
		gs.record_match("sect",false,Arts.build(gs).loadout)
		_check(gs.lineage.wins.is_empty() and gs.study_art(Lineage.SHAOLIN)=="","no loss gain")
		gs.record_match("sect",true,Arts.build(gs).loadout)
		_check(gs.study_art(Lineage.SHAOLIN).begins_with("少林来使"),"Shaolin")
		for id: String in Lineage.BOOKS:
			_check(gs.art_source(id)!="" and gs.study_art(id)!="","read "+id)
		_check(gs.lineage.learned.size()==8 and gs.lineage.schools==["武当","少林"],"all books")
		gs.loadout.assign(SLOTS)
		var before := Arts.build(gs)
		for i in 5:
			gs.record_match("sect",true,SLOTS)
			var after := Arts.build(gs)
			var extra := 1 if i<2 else 2
			_check(after.hp==before.hp+extra*4 and after.steps==before.steps,"inner growth")
			for j in 2:
				_check(after.arts[j].power==before.arts[j].power+extra*2,"external growth")
				_check(after.arts[j].heal==before.arts[j].heal+extra,"light growth")
		_check(gs.save_slot("lineage").ok,"save")
		var journal: Dictionary = gs.lineage.duplicate(true)
		gs.reset_new_game()
		_check(gs.load_slot("lineage").ok and gs.lineage==journal and gs.loadout==SLOTS,"restore")
		var data: Dictionary = gs.serialize_state()
		for action in ["tamper","school","duplicate","no_win","malformed"]:
			var bad := data.duplicate(true)
			match action:
				"tamper": bad.lineage.wins[SLOTS[0]] = 4
				"school": bad.lineage.schools.erase("武当")
				"duplicate": bad.lineage.learned.append(Lineage.SHAOLIN)
				"no_win": bad.record_book.sect.wins = 0
				"malformed": bad.lineage.wins = []
			_check(not gs._valid_snapshot(bad),action)
		data.schema_version = 5
		for skill: String in root.get_node("DataLoader").progression.teaching_gear:
			if skill not in data.learned_skills:
				data.learned_skills.append(skill)
			data.inventory.erase(root.get_node("DataLoader").progression.teaching_gear[skill])
		data.equipped_arts = ["skill_guifan","skill_boyu"]
		for key in ["luoyang","record_book","loadout","lineage"]:
			data.erase(key)
		var f := FileAccess.open(scratch.path_join("old.json"),FileAccess.WRITE)
		f.store_string(JSON.stringify(data))
		f.close()
		_check(gs.load_slot("old").ok and gs.loadout.slice(0,2)==data.equipped_arts,"v5 migration")
		for item: String in root.get_node("DataLoader").progression.teaching_gear.values():
			_check(gs.inventory.count(item)==1 and gs.equip_gear(item),"restore teacher weapon")
			var duplicate: Dictionary = gs.serialize_state()
			duplicate.inventory.append(item)
			_check(not gs._valid_snapshot(duplicate),"duplicate teaching weapon")
		_check(gs.lineage==Lineage.fresh() and gs.record_book.is_empty(),"no fake awards")
		_check(gs.art_source(Lineage.WUDANG)!="" and gs.art_source(Lineage.SHAOLIN)=="","legacy books")
	for file in DirAccess.get_files_at(scratch):
		DirAccess.remove_absolute(scratch.path_join(file))
	DirAccess.remove_absolute(scratch)
	gs._save_dir = old
	if not failed:
		print("LINEAGE_PASS checks=",checks)
	quit(1 if failed else 0)
