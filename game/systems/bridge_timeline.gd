extends RefCounted
## 多留半寸。只读调用方给出的章末记录和 bridge35 的台词表。时间单位为秒。
const DURATION := 22.0
const HAND_START := 8.0
const HAND_END := 20.0
const PAPER_AT := 0.40
const PEN_AT := HAND_START + 4.0

# 对白与动作分开计时。问题说完后，近景里仍留两秒给老人比出半寸。
const LINE_ENDS := [3.5, 7.5, 11.5, 14.5, 18.0]
const SHOT_STARTS := [0.0, 3.5, HAND_START, HAND_START + 4.0, HAND_START + 8.0, HAND_END, DURATION]
const SHOTS := ["catch", "return_paper", "spread", "trace", "turn", "leave"]


static func _sequence(chapter: Dictionary, wudang: Dictionary, lines: Dictionary) -> Array:
	if not chapter.get("finished") is bool or not chapter["finished"] or wudang.get("stage") != "end":
		return []
	var result: Variant = wudang.get("result")
	var verdict: Variant = wudang.get("verdict")
	var route: Variant = chapter.get("route")
	if result not in ["held", "chased"] or verdict not in ["publish", "conceal"]:
		return []
	if route not in ["rescue", "ledger"] or chapter.get("identity") not in ["hidden", "guarantor"]:
		return []
	# 开场前先检查本次会说的五句，缺失其他分支不会阻断这一场。
	var keys := [result, verdict, "pattern", "extra", route]
	for key: String in keys:
		var pair: Variant = lines.get(key)
		if not pair is Array or pair.size() != 2:
			return []
		for part: Variant in pair:
			if not part is String or part.strip_edges().is_empty():
				return []
	return keys


# 只在连续播放时传上一帧时间。暂停、跳转定位或未传上一帧时不会补播声音。
static func _cues(previous: float, now: float) -> Array:
	var events := []
	if previous >= 0.0 and previous < now:
		if previous < PAPER_AT and now >= PAPER_AT:
			events.append("paper_rail")
		if previous < PEN_AT and now >= PEN_AT:
			events.append("brush_trace")
	return events


static func sample(seconds: float, chapter: Dictionary, wudang: Dictionary, lines: Dictionary,
		skip: bool = false, previous_seconds: float = -1.0) -> Dictionary:
	var t := clampf(seconds, 0.0, DURATION) if is_finite(seconds) else DURATION
	var frame := {
		"return_to_map": true, "shot": "map", "progress": 0.0, "motion": "",
		"hand_visible": false, "hand_time": clampf(t - HAND_START, 0.0, HAND_END - HAND_START),
		"identity": "", "gesture": "", "line_key": "", "speaker": "", "text": "", "cues": []
	}
	if skip or t >= DURATION:
		return frame
	var keys := _sequence(chapter, wudang, lines)
	if keys.is_empty():
		return frame

	var index := 0
	while t >= SHOT_STARTS[index + 1]:
		index += 1
	var identity: String = chapter["identity"]
	var motions := [
		"pin_sheet" if keys[0] == "held" else "chase_sheet",
		"show_crease" if keys[1] == "publish" else "shield_lamp",
		"wood_tag" if identity == "hidden" else "lift_corner",
		"trace_fingers", "support_wrist", "walk_together"
	]
	frame["return_to_map"] = false
	frame["shot"] = SHOTS[index]
	frame["progress"] = inverse_lerp(SHOT_STARTS[index], SHOT_STARTS[index + 1], t)
	frame["motion"] = motions[index]
	frame["identity"] = identity
	frame["hand_visible"] = t >= HAND_START and t < HAND_END
	frame["cues"] = _cues(previous_seconds, t)
	# 清尘问起父亲时的起手。翻纸前收住，让老人双手接过他的手腕。
	if t >= LINE_ENDS[3] and t < SHOT_STARTS[4]:
		frame["gesture"] = "cup_bowl" if keys[4] == "rescue" else "touch_rubbing"
	for i: int in range(LINE_ENDS.size()):
		if t < LINE_ENDS[i]:
			var key: String = keys[i]
			frame["line_key"] = key
			frame["speaker"] = lines[key][0]
			frame["text"] = lines[key][1]
			break
	return frame
