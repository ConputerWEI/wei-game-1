extends SceneTree
const Arts := preload("res://systems/plain_arts.gd")
const START := ["skill_boyu","skill_koumen","skill_tingchaojue","skill_caoshangfei"]
const SWORD := ["skill_banxiangzhong","skill_guifan","skill_tingchaojue","skill_zheyan"]
const SPEAR := ["skill_hengjianglan","skill_xudengzhen","skill_quanzhen","skill_zheyan"]


class Traveller:
	extends Node
	var learned_skills: Array[String] = ["skill_boyu","skill_koumen","skill_tingchaojue"]
	var quest_stage := "start"
	var chapter: Dictionary = {}
	var luoyang: Dictionary = {}
	var equipment := {"weapon":"","accessory":""}
	var loadout: Array[String] = []
	var record_book: Dictionary = {}
	var lineage := {"learned":[],"wins":{},"schools":[]}
	var quchi := 0

	func combat_bonuses() -> Dictionary:
		return {"hp":12,"move":2,"posture":quchi+4}

	func meridian_bonuses() -> Dictionary:
		return {"move":1,"heal":0,"posture":quchi}


var checks := 0
var failures := 0
var builds := 0


func _initialize() -> void:
	var gs := Traveller.new()
	_progress(gs)
	_channels(gs)
	_lineage(gs)
	var state := Arts.snapshot(gs)
	_links(state)
	_all_builds(state)
	gs.free()
	if failures == 0:
		print("PLAIN_ARTS_PASS checks=",checks," builds=",builds)
	else:
		printerr("PLAIN_ARTS_FAIL failures=",failures)
	quit(0 if failures == 0 else 1)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 10:
			printerr("PLAIN_ARTS_FAIL ",label)


func _progress(gs: Traveller) -> void:
	var state := Arts.snapshot(gs)
	_check(Arts.valid([],{}) and Arts.valid(START,state),"auto and starting loadout")
	_check(Arts.migrated(state,START.slice(0,2)) == START,"early migration")
	for old: Array in [[],[START[0]],[START[0],null],[START[0],START[0]],[START[0],START[2]],
			[START[0],"skill_guifan"],[START[0],"unknown"],START]:
		_check(Arts.migrated(state,old).is_empty(),"invalid or unlearned legacy slots")
	_check(Arts.record_names().size() == 6,"record list")
	for slots: Array in [[1],["skill_boyu"],[null,START[1],START[2],START[3]],
			["unknown",START[1],START[2],START[3]],[START[0],START[0],START[2],START[3]],
			[START[0],START[1],START[3],START[2]],[START[0],"skill_yiyangzhi",START[2],START[3]],
			[START[0],START[1],"skill_quanzhen",START[3]],SWORD,SPEAR]:
		_check(not Arts.valid(slots,state),"reject invalid, duplicate or locked")
	var kit := Arts.build(gs)
	_check(kit.loadout == START and gs.loadout.is_empty(),"default does not write")
	_check(kit.hp == 132 and kit.steps == 4,"gear and meridians, no legacy movement")
	_check(kit.arts[0].power == 29 and kit.arts[1].power == 35 and kit.arts[0].heal == 1,"initial")
	gs.learned_skills.append("skill_guifan")
	_check(Arts.build(gs).arts[1].name == "武当绵掌","inn")
	gs.quest_stage = "reported"
	gs.learned_skills.append_array(["skill_hengjianglan","skill_xudengzhen","skill_zhiyan"])
	_check(Arts.build(gs).light == "纸燕翻墙","paper swallow")
	var legacy := ["skill_guifan","skill_boyu"]
	var migrated := Arts.migrated(Arts.snapshot(gs),legacy)
	_check(migrated == ["skill_guifan","skill_boyu",START[2],"skill_zhiyan"],"old order plus passives")
	_check(legacy == ["skill_guifan","skill_boyu"] and gs.loadout.is_empty(),"no mutation")
	gs.chapter = {"finished":true}
	gs.learned_skills.append("skill_zheyan")
	kit = Arts.build(gs)
	_check(kit.arts[0].name == "一阳指" and kit.light == "梯云纵","chapter")
	gs.learned_skills.append("skill_banxiangzhong")
	_check(Arts.build(gs).arts[1].name == "太极剑法","tower")
	_check(Arts.migrated(Arts.snapshot(gs),legacy) == ["skill_guifan","skill_boyu",START[2],"skill_zheyan"],
		"new light art with old attack order")
	gs.equipment.weapon = "item_huilan"
	var manual := ["skill_yiyangzhi","skill_banxiangzhong","skill_yijin","skill_zheyan"]
	for wins: Variant in [0,-1,0.5,1.5,"1",null]:
		gs.record_book.sect = {"wins":wins,"losses":2}
		_check(not Arts.valid(manual,Arts.snapshot(gs)),"no award without a real win")
	gs.record_book.sect = {"wins":1.0,"losses":2.0}
	_check(Arts.valid(manual,Arts.snapshot(gs)),"JSON record")
	gs.loadout.assign(manual)
	gs.luoyang.stage = "testimony"
	var finale := ["skill_yiyangzhi","skill_xianglong","skill_tingchaojue","skill_lingbo"]
	_check(not Arts.valid(finale,Arts.snapshot(gs)),"early bank")
	gs.luoyang.stage = "end"
	_check(Arts.build(gs).loadout == manual and gs.loadout == manual,"manual preserved")
	gs.loadout.clear()
	_check(Arts.build(gs).loadout == finale and gs.loadout.is_empty(),"late auto")
	_check(Arts.valid(finale,Arts.snapshot(gs)),"late unlocks")


func _channels(gs: Traveller) -> void:
	gs.loadout.assign(SWORD)
	var before := Arts.build(gs)
	gs.quchi = 5
	var with_channel := Arts.build(gs)
	_check(Arts.snapshot(gs).power_bonus == 5,"channel only, no legacy gear")
	for i in 2:
		_check(with_channel.arts[i].power == before.arts[i].power+5,"both slots gain power")
		_check("曲池 +5" in with_channel.arts[i].note and before.arts[i].heal == with_channel.arts[i].heal,
			"channel note and unchanged healing")
	_check(with_channel == Arts.resolve(Arts.snapshot(gs),SWORD),"preview matches battle")
	gs.equipment.accessory = "item_token"
	var charm := Arts.build(gs)
	for i in 2:
		_check(charm.arts[i].power == before.arts[i].power+7 and "印花铜筹 +2" in charm.arts[i].note,
			"token and channel stack for both slots")
	gs.equipment.accessory = "item_saddle"
	_check(Arts.build(gs) == with_channel,"another accessory removes the bonus")
	gs.equipment.accessory = ""
	gs.quchi = 0
	_check(before == Arts.build(gs),"respec removes channel")
	gs.loadout.clear()


func _links(state: Dictionary) -> void:
	for slots: Array in [SWORD,SPEAR]:
		var sword: bool = slots == SWORD
		var kit := Arts.resolve(state,slots)
		var first: Dictionary = kit.arts[0]
		var reverse := [slots[1],slots[0],slots[2],slots[3]]
		var swapped := Arts.resolve(state,reverse)
		_check(first == swapped.arts[1] and kit.arts[1] == swapped.arts[0],"pair both orders")
		_check(kit.pair_note != "" and kit.pair_note == swapped.pair_note,"same hint")
		_check(first.heal == (4 if sword else 3),"directed healing bonus")
		_check(kit.arts[1].heal == (4 if sword else 8),"partner unchanged")
		_check(first.power == (39 if sword else 37),"same school and weapon vs long arm")
		_check(kit.hp == (132 if sword else 148) and kit.steps == 5,"passives")
		_check(("回澜剑" in first.note) == sword,"sword only")
		var unpaired := Arts.resolve(state,[slots[0],START[0],slots[2],slots[3]])
		_check(unpaired.arts[0].heal == 0 and unpaired.pair_note.is_empty(),"remove bonus")
		var extra := Arts.resolve(state,[slots[0],slots[1],"skill_yijin","skill_caoshangfei"])
		_check(extra.arts[0].heal == first.heal+5,"stack on a single hit")
	_check(Arts.resolve(state,SWORD).arts[1].power == 37,"palm + same school + light")
	var bare := state.duplicate(true)
	bare.equipment.weapon = ""
	bare.heal_bonus = 2
	_check(Arts.resolve(bare,SWORD).arts[0].power == 35,"remove sword")
	_check(Arts.resolve(bare,SPEAR).arts[0].heal == 5,"channel bonus counted once")
	bare.equipment.weapon = "item_wax_spear"
	var spear := Arts.resolve(bare,SPEAR)
	_check(spear.arts[0].power == 40 and spear.arts[1].power == 25
		and "白蜡枪 +3" in spear.arts[0].note, "spear boosts only the matching long arm")
	bare.equipment.weapon = "item_needle_set"
	var needles := Arts.resolve(bare,SPEAR)
	_check(needles.arts[0].power == 37 and needles.arts[1].power == 28
		and "银针匣 +3" in needles.arts[1].note, "needle set boosts only the matching needle")


func _lineage(gs: Traveller) -> void:
	var original := Arts.build(gs)
	var chosen := ["skill_taiji_quan","skill_quanzhen_jian","skill_zhenwu","skill_jinyan"]
	var state := Arts.snapshot(gs).duplicate(true)
	state.erase("lineage")
	_check(not Arts.valid(chosen,state) and Arts.rank(START[0],state) == 1,"legacy absent lineage")
	state.learned_skills.append_array(Arts.LINEAGE_IDS)
	_check(not Arts.valid(chosen,state),"lineage cannot be forged in legacy skills")
	gs.lineage.learned.assign(Arts.LINEAGE_IDS)
	_check(Arts.valid(chosen,Arts.snapshot(gs)) and Arts.build(gs) == original,"learning is not equipping")
	gs.loadout.assign(chosen)
	var fresh := Arts.build(gs)
	_check(fresh.arts[0].grade == "绝学" and fresh.arts[1].grade == "上乘","quality")
	for n: int in [0,1,2,3,4,15]:
		for id: String in chosen:
			gs.lineage.wins[id] = float(n)
		var tier := 3 if n>=3 else (2 if n>=1 else 1)
		var kit := Arts.build(gs)
		_check(kit.hp == fresh.hp+4*(tier-1) and kit.steps == fresh.steps,"inner rank")
		for i in 2:
			_check(kit.arts[i].rank == tier and kit.arts[i].power == fresh.arts[i].power+2*(tier-1),"outer rank")
			_check(kit.arts[i].heal == fresh.arts[i].heal+tier-1,"light rank")
		_check(Arts.catalog("inner",Arts.snapshot(gs))[3].hp == 12+4*(tier-1)
			and Arts.catalog("light",Arts.snapshot(gs))[5].heal == tier-1,"catalog and battle agree")
	gs.lineage.wins = {"skill_taiji_quan":3,"skill_quanzhen_jian":1}
	var separate := Arts.build(gs)
	_check(separate.arts[0].rank == 3 and separate.arts[1].rank == 2 and separate.hp == fresh.hp,"independent ranks")
	gs.lineage.wins.clear()
	_check(Arts.build(gs) == fresh,"training cannot alter base table")
	gs.loadout.clear()


func _all_builds(state: Dictionary) -> void:
	var saved := state.duplicate(true)
	var outer := Arts.catalog("outer",state)
	var inner := Arts.catalog("inner",state)
	var light := Arts.catalog("light",state)
	var seen := {}
	for row: Dictionary in outer+inner+light:
		_check(row.known and row.grade in ["入门","上乘","绝学"] and not seen.has(row.id),"fully unlocked unique id")
		seen[row.id] = true
	for a in outer:
		for b in outer:
			if a.id == b.id:
				continue
			for mind in inner:
				for step in light:
					var slots := [a.id,b.id,mind.id,step.id]
					_check(Arts.valid(slots,state),"valid combination")
					var kit := Arts.resolve(state,slots)
					_check(kit.arts.size() == 2 and kit.loadout == slots,"exact slots")
					for art: Dictionary in kit.arts:
						_check(art.kind in ["palm","sword","finger"] and art.power in range(25,48)
							and art.reach in range(1,6) and art.area in [0,1] and art.heal >= 0,"battle fields")
					builds += 1
	_check(builds == 3744 and state == saved,"all builds, no write through")
