extends SceneTree

const Chapter := preload("res://systems/first_chapter.gd")
const EVIDENCE := "tables hall child hall kitchen hall"
const CASE := "guess egret follow coffin plan"
var content: Dictionary
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _go(from: Dictionary, path: String, reward: String = "") -> Dictionary:
	var state := from
	var actions := path.split(" ")
	for i in actions.size():
		var before := state.duplicate(true)
		var result := Chapter.step(state, actions[i], content)
		check(state == before, "step mutated input at " + actions[i])
		check(result.ok, "%s failed at %s" % [path, actions[i]])
		if not result.ok:
			return state
		check(result.reward == (reward if i == actions.size() - 1 else ""), "reward for " + actions[i])
		state = JSON.parse_string(JSON.stringify(result.state))
		check(Chapter.valid(state, from.route), "roundtrip " + actions[i])
	return state


func _reject(state: Dictionary, action: String) -> void:
	var result := Chapter.step(state, action, content)
	check(not result.ok and result.state == state and result.reward == "", "reject " + action)


func _main_route(route: String, tactic: String, identity: String) -> Dictionary:
	var state := _go(Chapter.initial(route), "enter sit")
	var speaker := "老船工" if route == "rescue" else "账房"
	check(Chapter.view(state, content).speaker == speaker, "origin " + route)
	state = _go(state, "hall")
	_reject(state, "guess")
	_reject(state, "won")
	state = _go(state, EVIDENCE)
	_reject(state, "tables")
	state = _go(state, "guess goose review guess cormorant guess egret follow coffin")
	var notes := Chapter.journal(state,content)
	check(notes.size() == 3 and notes.has(content.child.record), "three collected clues")
	var answer: String = Chapter.view(state, content).body
	check("{answer}" not in answer and answer.length() <= 90, "complete response")
	check(("少摆一桌" in answer) == (route == "rescue") and ("过了岭" in answer) == (route == "ledger"), "Ajiu " + route)
	state = _go(state, "plan")
	check(state.clues.size() == 3, "wrong bird keeps testimony")
	_reject(state, "hidden")
	state = _go(state, "hall guess egret follow coffin plan")
	state = _go(state, tactic)
	check(state.stage == "battle" and state.tactic == tactic, "battle " + tactic)
	check(Chapter.view(state, content).actions.is_empty(), "no skip button")
	_reject(state, tactic)
	state = _go(state, "won " + identity)
	_reject(state, "won")
	check(state.identity == identity, "signed " + identity)
	check(Chapter.journal(state,content)[-1] == content[identity].record,"journal follows signature")
	state = _go(state, "board trace finish", "chapter")
	check(state.finished, "chapter reward persists")
	check(Chapter.journal(state,content)[0] == content["end_"+route].record, "open mystery follows route")
	_reject(state, "finish")
	var page := Chapter.view(state, content)
	check(content[identity].echo in page.body and "{echo}" not in page.body and page.body.length() <= 90, "signature returns on " + route)
	check(state.stage == "end" and ("武当" in page.goal) == (route == "rescue"), "Wudang")
	check(("洛阳" in page.goal) == (route == "ledger"), "Luoyang")
	return state


func _sides(hub: Dictionary, split: bool) -> void:
	var a := "token" if split else "recipe"
	var b := "paper" if split else "swallow"
	var c := "pass" if split else "saddle"
	var state := _go(hub, "sides s01 compare chase " + a, a)
	check(state.finished == hub.finished, "postscript does not change chapter XP")
	state = _go(state, "sides")
	_reject(state, "s01")
	_reject(state, "recipe")
	if hub.finished:
		state = _go(state, "back")
		check(state.stage == "end" and state.finished, "return after one errand")
		_reject(state, "finish")
		state = _go(state, "sides")
	state = _go(state, "s02 pole s02 wet s02")
	_reject(state, "pole")
	state = _go(state, ("wall " if split else "umbrella ") + b, b)
	state = _go(state, "sides")
	_reject(state, "s02")
	state = _go(state, "s03 hoof")
	state = _go(state, "cart_one cart_two cart_three horses" if split else "lure horses")
	state = _go(state, c, c)
	state = _go(state, "sides")
	_reject(state, "s03")
	check("家书" in Chapter.view(state, content).title, "all errands unlock letter")
	state = _go(state, "back")
	check(state.s01 == a and state.s02 == b and state.s03 == c, "exclusive rewards")
	check(state.stage == hub.stage and state.identity == hub.identity, "return from errands")
	check(state.clues == hub.clues and state.tactic == hub.tactic, "no main quest reset")
	if hub.stage == "hall":
		state = _go(state, "child hall kitchen hall " + CASE + " rope won hidden board trace finish", "chapter")
		check(state.stage == "end" and state.s03 == c, "errands before battle")
	var revisit := _go(state, "sides")
	_reject(revisit, "s01")
	_reject(revisit, "finish")
	check(_go(revisit, "back") == state and state.finished, "letter returns to the same completed save")
	_reject(state, "finish")
	_reject(state, "won")
	_reject(state, "hall")


func _init() -> void:
	content = JSON.parse_string(FileAccess.get_file_as_string("res://generated/data/first_chapter.json"))
	var baseline := content.duplicate(true)
	for page: Dictionary in content.values():
		check(page.body.length() <= 90 and page.actions.size() <= 4, page.title)
		for action: Dictionary in page.actions:
			check(action.label.length() <= 16, action.id)
	check(Chapter.initial("unknown").is_empty() and not Chapter.valid({}, "rescue"), "invalid entry")
	for route: String in ["rescue", "ledger"]:
		for tactic: String in ["rope", "whistle"]:
			for identity: String in ["hidden", "guarantor"]:
				var end := _main_route(route, tactic, identity)
				_sides(end, identity == "hidden")
	var hall := _go(Chapter.initial("rescue"), "enter sit hall tables hall")
	for split: bool in [false, true]:
		_sides(hall, split)
	for first: String in Chapter.METHODS:
		for second: String in Chapter.METHODS:
			if first != second:
				var pair := _go(hall, "sides s02 %s s02 %s" % [first, second])
				check(pair.stage == "debt", "two methods")
	check(not Chapter.valid(hall, "ledger"), "cannot change origin")
	for patch: Dictionary in [{"clues": ["child", "child"]}, {"clues": ["fake"]}, {"stage": "battle"}, {"finished": true},
			{"stage": "end"}, {"s01": "pass"}, {"s02": 2}, {"identity": "hidden"}, {"moves": ["wall"]}]:
		var invalid := hall.merged(patch, true)
		check(not Chapter.valid(invalid, "rescue"), "invalid state " + str(patch))
		_reject(invalid, "kitchen")
	check(content == baseline, "content remains immutable")
	if not failures:
		print("FIRST_CHAPTER_PASS checks=", checks)
	quit(1 if failures else 0)
