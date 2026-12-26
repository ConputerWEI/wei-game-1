extends Control
## 与战场共用命中公式。木人每次出招都从原位起步，不创建战斗或写入角色状态。
signal return_to_book
signal leave

const Scroll := preload("res://ui/scroll.gd")
const Seals := preload("res://ui/art_seals.gd")
const Hit := preload("res://combat/combat_math.gd")
const IDS := ["skill_boyu", "skill_koumen", "skill_guifan"]
const CAPTION := ["移位", "破架", "收腕"]
const CALL := [
	preload("res://audio/combat/blade_draw_a.wav"),
	preload("res://audio/combat/palm_cast.wav"),
	preload("res://audio/combat/thrust.wav")]
const LAND := [
	preload("res://audio/combat/blade_hit_a.wav"),
	preload("res://audio/combat/palm_hit.wav"),
	preload("res://audio/combat/thrust_hit_b.wav")]
const COACH := [
	"桑禾　「先看他背后。空着一格，拨雨才推得动。」",
	"桑禾　「掌心一震，死榫就松了。硬架子也怕叩门。」",
	"沈清尘　「陈伯叫我往回带……劲儿这么重，木人倒没退。」"]
const NOTES := [
	"先看对手身后。空出一格，才推得动。",
	"看木人腰间的榫。架势一散，就站不住了。",
	"剑尖触木便收腕，劲透进去，木人却留在原地。"]
const PROMPTS := [
	"「替我松一松木人的榫，别把它打跑了。」",
	"「轮子要过，能给我腾出一格来么？」",
	"「再用回剑。劲儿要重，可别把人推远。」",
	"「够了。上阵只带两式，留哪一手，你自己拿主意。」"]
var _stage := preload("res://world/lesson_stage.gd").new()
var _attacks: Array[Button] = []
var _headline := Label.new()
var _effect := Label.new()
var _quote := Label.new()
var _tips := Label.new()
var _result := Label.new()
var _flying := Label.new()
var _caption := Label.new()
var _status := Label.new()
var _study := Label.new()
var _shown := -1
var _remaining := 0.0
var _goal := 0
var _lesson := false
var _elapsed := 1.0
var _index := 0
var _outcome := {}
var _voices: Array[int] = []


func _ready() -> void:
	custom_minimum_size = Vector2(1510,850)
	hide()
	set_process(false)
	_text(Label.new(),Rect2(55,27,345,60),"木人试招",39,Scroll.SEAL)
	_text(_headline,Rect2(304,32,856,56),"",26,Scroll.INK)
	_button(Rect2(1137,32,173,54),"换招入谱",return_to_book.emit)
	_button(Rect2(1320,32,140,54),"收手 Esc",leave.emit)
	_stage.position = Vector2(52,114)
	add_child(_stage)
	_text(_flying,Rect2(358,146,366,50),"",32,Scroll.CREAM)
	_flying.add_theme_constant_override("outline_size",8)
	_flying.add_theme_color_override("font_outline_color",Color("#271b18"))
	_flying.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(_effect,Rect2(55,482,941,48),"",25,Scroll.SEAL)
	for i: int in 3:
		var b := _button(Rect2(52+i*320,545,302,82),"",_try.bind(i))
		b.add_theme_font_size_override("font_size",26)
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.get_theme_stylebox(state).content_margin_left = 68
		b.draw.connect(_paint_seal.bind(b, i))
		_attacks.append(b)
	_text(_quote,Rect2(54,644,951,60),"",26,Scroll.INK)
	_text(_tips,Rect2(54,698,946,54),"",23,Scroll.PINE)
	_text(_result,Rect2(54,756,948,51),"",22,Scroll.UMBER)
	_text(_caption,Rect2(1068,169,377,64),"",37,Scroll.SEAL)
	_text(_status,Rect2(1068,251,389,171),"",26,Scroll.INK)
	_text(_study,Rect2(1068,614,390,123),"",23,Scroll.PINE)


func _paint_seal(button: Button, index: int) -> void:
	Seals.draw(button, IDS[index], Vector2(49, button.size.y * 0.5), 54, button.has_focus(), button.disabled)


func _draw() -> void:
	Scroll.frame(self,Rect2(Vector2.ZERO,size),false)
	draw_rect(Rect2(25,97,1460,723),Color("#fbf0d8a6"))
	draw_rect(Rect2(_stage.position,_stage.size).grow(4),Scroll.WOOD)
	for y: int in [99,820]:
		draw_line(Vector2(36,y),Vector2(1473,y),Scroll.RULE,2)
	draw_line(Vector2(1023,111),Vector2(1023,802),Scroll.RULE,2)
	draw_line(Vector2(1068,237),Vector2(1440,237),Scroll.RULE,2)
	# 落点图停留到下一击，木人复位后仍能对照。
	var p := Vector2(1250,513)
	if _shown < 0:
		for x: int in [-1,0,1]:
			draw_circle(p+Vector2(x*88,0),8,Scroll.SEAL if x == 0 else Scroll.RULE)
		return
	# 右栏只在命中后盖印，与下方待出招的键盘焦点分开。
	Seals.draw(self, IDS[_shown], Vector2(1405, 199), 58, true)
	if _shown == 0:
		for x: int in [-1,0,1]:
			var c := p+Vector2(x*110,0)
			draw_rect(Rect2(c-Vector2(49,49),Vector2(98,98)),Scroll.RULE,false,2)
			draw_circle(c,26,Scroll.INK if x < 0 else Scroll.SEAL,x != 0,2 if x == 0 else -1,true)
		draw_line(p+Vector2(30,0),p+Vector2(75,0),Scroll.SEAL,4)
		draw_polyline(PackedVector2Array([p+Vector2(62,-11),p+Vector2(75,0),p+Vector2(62,11)]),Scroll.SEAL,4,true)
	else:
		var stat := "架势" if _shown == 1 else "耐久"
		for y: int in [-23,23]:
			var label := stat + ("原值" if y < 0 else "余量")
			draw_string(WuxiaTheme.serif_font(),Vector2(1068,p.y+y+8),label,HORIZONTAL_ALIGNMENT_LEFT,113,22,Scroll.INK)
			var bar := Rect2(1185,p.y+y-9,240,18)
			draw_rect(bar.grow(4),Scroll.RULE,false,2)
			if y > 0:
				bar.size.x *= _remaining
			draw_rect(bar,Scroll.UMBER if y < 0 else Scroll.SEAL)


func _text(label: Label,r: Rect2,line: String,points: int,tint: Color) -> void:
	add_child(label)
	label.position = r.position
	label.size = r.size
	label.text = line
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",WuxiaTheme.title_font() if points >= 30 else WuxiaTheme.serif_font())
	label.add_theme_color_override("font_color",tint)
	label.add_theme_font_size_override("font_size",points)
	label.add_theme_constant_override("line_spacing",9)


func _button(r: Rect2,caption: String,action: Callable) -> Button:
	var b := Button.new()
	add_child(b)
	b.position = r.position
	b.size = r.size
	Scroll.mark(b)
	b.add_theme_font_size_override("font_size",23)
	b.pressed.connect(action)
	b.text = caption
	return b


func begin(workshop: bool) -> void:
	_lesson = workshop
	_goal = 0
	_elapsed = 1.0
	_outcome.clear()
	_shown = -1
	queue_redraw()
	_index = 0
	_flying.hide()
	_effect.text = "滑槽木人　　耐久 48　　架势 30　　身后空一格"
	_quote.text = "桑禾　「车还得装一阵。搭把手，替我试试这副架子？」" if workshop else "陈伯说，先看对手怎么站，再想自己怎么出手。"
	_tips.text = "先试一掌，把木人的架势打到零。" if workshop else "点招式直接试手，或用方向键选择、回车出招。"
	_result.text = "每招试完木人复位。这里只看正面招力，不计装备、经脉和援手。"
	for i: int in 3:
		var id: String = IDS[i]
		var art: Dictionary = DataLoader.martial_arts[id]
		var missing := id not in GameState.learned_skills
		_attacks[i].disabled = missing
		_attacks[i].text = "%s  ·  %s" % [art.name, "未习得" if missing else CAPTION[i]]
	_caption.text = "三 式 招 意"
	_status.text = "拨雨　借势推开一步\n叩门　震散对手架势\n归帆　" + ("收腕发重劲" if not _attacks[2].disabled else "尚待陈伯指点")
	_study.text = "试招不记功。随身两式\n上阵后按 2、3 出手。"
	_prompt()
	show()
	_attacks[1 if workshop else 0].grab_focus()


func _prompt() -> void:
	_headline.text = PROMPTS[_goal] if _lesson else "已学招式都能试，不会替换随身两式"


func _try(i: int) -> void:
	if not is_visible_in_tree() or _elapsed < 1.0 or i < 0 or i >= IDS.size() or GameState.in_combat():
		return
	var id: String = IDS[i]
	if id not in GameState.learned_skills:
		return
	_attacks[i].grab_focus()
	var skill: Dictionary = DataLoader.martial_arts[id]
	var dummy := {"cell":Vector2i.RIGHT,"facing":Vector2i.LEFT,"posture":30,"hp":48}
	_outcome = Hit.strike({"cell":Vector2i.ZERO},dummy,skill)
	_outcome.pushed = skill.push > 0 and not _outcome.breaks and _outcome.hp > 0
	_index = i
	_elapsed = 0.0
	_flying.hide()
	_stage.play(id,_outcome.pushed,_outcome.breaks)
	_voices.clear()
	_voices.append(BattleAudio.cue(CALL[i],1,-11))
	set_process(true)


func _process(delta: float) -> void:
	var prev := _elapsed
	_elapsed += delta
	if prev < 0.35 and _elapsed >= 0.35:
		_contact()
	if _elapsed >= 0.35:
		_flying.position.y = 169 - minf(0.7,_elapsed-0.35)*58
		_flying.modulate.a = 1.0-smoothstep(0.78,1.1,_elapsed)
	if _elapsed >= 1.10:
		set_process(false)
		_flying.hide()


func _contact() -> void:
	var hit := _outcome
	_voices.append(BattleAudio.cue(LAND[_index],1,-9))
	if hit.breaks:
		_voices.append(BattleAudio.cue(preload("res://audio/combat/guard_break.wav"),1,-13))
	var action := "破防" if hit.breaks else ("击退一格" if hit.pushed else "重击")
	_flying.text = "%s   −%d" % [action,hit.damage]
	_flying.show()
	_effect.text = "上次落点　%s　　耐久 48 → %d　　架势 30 → %d" % [action,hit.hp,hit.posture]
	_quote.text = COACH[_index] if _lesson else NOTES[_index]
	_tips.text = "随身两式上阵按 2、3，选招后点相邻敌手。"
	_shown = _index
	_caption.text = "%s　·　%s" % [DataLoader.martial_arts[IDS[_index]].name,CAPTION[_index]]
	match _index:
		0:
			_status.text = "让出脚下这一格，\n同伴就有了落脚处。"
			_study.text = "墨为自己，朱为木人。\n身后有墙或旁人就推不动。"
		1:
			_remaining = float(hit.posture) / 30.0
			_status.text = "架势　30 → %d\n耐久还剩 %d，木人已倒。" % [hit.posture,hit.hp]
			_study.text = "架势一空，对手就退场。\n不必耗尽他的气血。"
		2:
			_remaining = float(hit.hp) / 48.0
			_status.text = "耐久　48 → %d\n一剑伤 %d，木人没挪步。" % [hit.hp,hit.damage]
			_study.text = "贴身收剑，下一招仍够得着。\n绕到侧后方，剑劲更重。"
	queue_redraw()
	var word := "随意试手"
	if _lesson and _goal < 3:
		if _index == [1,0,2][_goal]:
			_goal += 1
			_prompt()
			word = "试过三式，可收手" if _goal == 3 else "正合适，再来"
		else:
			word = ["试试叩门松榫","试试拨雨腾路","试试归帆收腕"][_goal]
	_result.text = "%s　·　正面招力，不计装备、经脉和援手。木人自动复位。" % word


func end() -> void:
	set_process(false)
	for voice: int in _voices:
		BattleAudio.stop_cue(voice)
	_voices.clear()
	hide()
