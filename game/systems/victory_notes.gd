extends RefCounted
## 每次开战创建一册临时笔记。只有胜利推进剧情时才把本次出招封入存档。

const Arts := preload("res://systems/martial_loadout.gd")
const FERRY := "ferry"
const WORKSHOP := "workshop"
const PER_ART := 2

var _uses: Dictionary = {}


## 只收战场实际结算的主角一击。吊索虽在敌方阵营，却不是可研习的对手。
func record(actor_id: String, target_id: String, skill_id: String, result: Dictionary) -> void:
	if actor_id != "mc_shen" or not target_id.begins_with("enemy_") or Arts.MODES.get(skill_id) != "slot":
		return
	if result.damage > 0 or result.posture_loss > 0:
		_uses[skill_id] = mini(PER_ART, int(_uses.get(skill_id, 0)) + 1)


## 守渡和截账共用第一场，断索和夺哨共用第二场。无有效招式也封账。
func settle(book: Dictionary, fight: String, slots: Array, learned: Array, arts: Dictionary) -> Dictionary:
	if fight != (FERRY if book.is_empty() else WORKSHOP) or book.has(fight):
		return book
	var updated := book.duplicate(true)
	var hits := {}
	if Arts.is_valid(slots, learned, arts):
		for id: String in slots:
			if _uses.has(id):
				hits[id] = _uses[id]
	updated[fight] = hits
	return updated


## 旧档和章节选读能证明过关，不能证明曾经出过哪一招。
static func history(quest: String, chapter: Dictionary) -> Dictionary:
	var book := {}
	if quest in ["battle_won", "reported"]:
		book[FERRY] = {}
	if quest == "reported" and chapter.get("tactic", "") in ["rope", "whistle"] and chapter.get("stage") != "battle":
		book[WORKSHOP] = {}
	return book


## 每战最多用过两种装配招。过关后可换招，不能拿当前两格校验过去的出招。
static func valid(book: Dictionary, quest: String, chapter: Dictionary, learned: Array) -> bool:
	var expected := history(quest, chapter)
	if book.size() != expected.size():
		return false
	for fight: String in expected:
		var hits: Variant = book.get(fight)
		if not hits is Dictionary or hits.size() > Arts.SLOT_COUNT:
			return false
		for id: Variant in hits:
			if not id is String or Arts.MODES.get(id) != "slot" or id not in learned:
				return false
			var n: Variant = hits[id]
			if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or n < 1 or n > PER_ART or n != floorf(n):
				return false
	return true


static func count(book: Dictionary, skill_id: String) -> int:
	var total := 0
	for hits: Dictionary in book.values():
		total += int(hits.get(skill_id, 0))
	return total
