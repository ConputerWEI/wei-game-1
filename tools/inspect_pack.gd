extends SceneTree
## Run by pack_windows.py from an empty directory so files cannot come from the source tree.

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 3 or not ProjectSettings.load_resource_pack(args[0]):
		quit(1)
		return
	for scene: String in ["main", "dock_encounter", "qixi_town", "world_map_mini", "qixi_bamboo", "posthouse", "wudang", "luoyang"]:
		if not FileAccess.file_exists("res://world/" + scene + ".tscn.remap"):
			printerr("Missing packed scene: " + scene)
			quit(1)
			return
	for asset: String in ["world/travellers.png", "world/arena_cart.png", "world/arena_ferry.png",
			"audio/plain/spear.wav","audio/plain/needle.wav","audio/plain/sword.wav","audio/plain/palm.wav","audio/plain/finger.wav", "world/sang_he.png", "world/portraits.png", "world/posthouse_portraits.png", "world/reactions.png",
			"world/blink.png", "world/shops.png", "world/garden.png", "world/stone.png",
			"world/night_ferry.png", "world/riverlands.png", "world/river_props.png", "world/road_scenes.png",
			"world/prologue/beacons.png", "world/prologue/obituary.png", "world/prologue/rescue.png",
			"world/prologue/road.png", "world/prologue/roster.png", "audio/open39/crack.wav",
			"audio/open39/river.ogg", "audio/open39/snap.wav", "audio/open39/step.wav",
			"audio/duel43/spear.wav", "audio/duel43/needle.wav",
			"audio/team/brush_trace.wav", "audio/team/join.wav", "audio/team/paper_rail.wav",
			"audio/team/salute.wav", "audio/team/sweep.wav", "audio/team/ward.wav",
			"world/luoyang_bank.png", "world/luoyang_vault.png", "audio/luoyang/ember.wav", "audio/luoyang/stamp.wav", "audio/luoyang/water.wav",
			"world/wudang_gate.png", "world/wudang_tower.png",
			"audio/flight33/lift.wav", "audio/flight33/land.wav", "audio/flight33/staff_whoosh.wav", "audio/flight33/tower_air.wav",
			"audio/wudang32/wick.wav", "audio/wudang32/sleeve.wav", "audio/wudang32/pole.wav",
			"audio/wudang32/judge.wav", "audio/wudang32/wings.wav",
			"audio/prologue/river_splash.wav", "audio/prologue/night_rain.wav", "audio/prologue/bell.wav",
			"audio/prologue/catch.wav", "audio/prologue/copper_tap.wav", "audio/prologue/oar_stroke.wav", "audio/prologue/sheathe.wav",
			"world/bank.png", "world/inn_cast.png", "world/inn_rooms.png", "world/inn_street_props.png", "ui/landscape.png", "audio/qingxi.ogg", "audio/break.wav", "audio/hit.wav",
			"audio/swing.wav", "audio/block.wav", "audio/heal.wav"]:
		if not FileAccess.file_exists("res://" + asset + ".import"):
			printerr("Missing demo asset: " + asset)
			quit(1)
			return
	for cue: String in [
			"blade_draw_a", "blade_draw_b", "blade_hit_a", "blade_hit_b", "bolt_aim", "bolt_hit",
			"bolt_loose", "bolt_wood", "canvas", "follow_blade", "guard", "guard_break",
			"heal", "hook_cast", "hook_hit", "needle_cast", "needle_hit", "palm_cast",
			"palm_hit", "rope_cut", "rope_hit", "thrust", "thrust_hit_a", "thrust_hit_b",
			"ui_auto", "ui_manual", "ui_mode", "wheel_pin"]:
		if not FileAccess.file_exists("res://audio/combat/"+cue+".wav.import"):
			printerr("Missing combat sample: "+cue)
			quit(1)
			return
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://generated/data/index.json"))
	if typeof(index) != TYPE_DICTIONARY or index.get("schema_version") != 1:
		quit(1)
		return
	for table: String in ["items", "martial_arts", "meridians", "npcs", "maps", "dialogues", "quests", "progression", "first_chapter", "wudang", "luoyang", "arts", "battles", "lineage"]:
		var source: String = args[1].path_join(table + ".json")
		var packed: String = index.get("tables", {}).get(table, "")
		if not FileAccess.file_exists(packed) or not FileAccess.file_exists(source) or FileAccess.get_file_as_bytes(source) != FileAccess.get_file_as_bytes(packed):
			printerr("Missing or outdated table: " + table)
			quit(1)
			return
	var notices: FileAccess = FileAccess.open(args[2], FileAccess.WRITE)
	if notices == null:
		quit(1)
		return
	notices.store_line(Engine.get_license_text())
	notices.store_line("\nThird-party notices\n")
	for component: Dictionary in Engine.get_copyright_info():
		notices.store_line(str(component.name))
		for part: Dictionary in component.parts:
			for line: String in part.copyright:
				notices.store_line(line)
			notices.store_line(str(part.license))
		notices.store_line("")
	var licenses: Dictionary = Engine.get_license_info()
	for title: String in licenses:
		notices.store_line(title + "\n" + str(licenses[title]) + "\n")
	notices.close()
	print("PACK_CHECK_PASS")
	quit(0)
