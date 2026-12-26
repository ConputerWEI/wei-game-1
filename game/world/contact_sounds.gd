extends RefCounted
## 每个阶段只发一条采样。第二列为相对增益 dB，音高沿用录制值。
const BANK := {
	"blade_draw_a": [preload("res://audio/combat/blade_draw_a.wav"), -8.5],
	"blade_draw_b": [preload("res://audio/combat/blade_draw_b.wav"), -8.5],
	"thrust": [preload("res://audio/combat/thrust.wav"), -8.5],
	"bolt_loose": [preload("res://audio/combat/bolt_loose.wav"), -7.0],
	"needle_cast": [preload("res://audio/combat/needle_cast.wav"), -7.0],
	"hook_cast": [preload("res://audio/combat/hook_cast.wav"), -10.5],
	"palm_cast": [preload("res://audio/combat/palm_cast.wav"), -8.5],
	"palm_hit": [preload("res://audio/combat/palm_hit.wav"), -6.0],
	"bolt_aim": [preload("res://audio/combat/bolt_aim.wav"), -7.0],
	"blade_hit_a": [preload("res://audio/combat/blade_hit_a.wav"), -7.0],
	"blade_hit_b": [preload("res://audio/combat/blade_hit_b.wav"), -7.0],
	"thrust_hit_a": [preload("res://audio/combat/thrust_hit_a.wav"), -5.5],
	"thrust_hit_b": [preload("res://audio/combat/thrust_hit_b.wav"), -5.5],
	"hook_hit": [preload("res://audio/combat/hook_hit.wav"), -5.0],
	"bolt_hit": [preload("res://audio/combat/bolt_hit.wav"), -5.5],
	"bolt_wood": [preload("res://audio/combat/bolt_wood.wav"), -5.5],
	"needle_hit": [preload("res://audio/combat/needle_hit.wav"), -5.5],
	"follow_blade": [preload("res://audio/combat/follow_blade.wav"), -6.5],
	"guard_break": [preload("res://audio/combat/guard_break.wav"), -5.5],
	"canvas": [preload("res://audio/combat/canvas.wav"), -5.5],
	"guard": [preload("res://audio/combat/guard.wav"), -7.5],
	"rope_hit": [preload("res://audio/combat/rope_hit.wav"), -5.5],
	"rope_cut": [preload("res://audio/combat/rope_cut.wav"), -8.0],
	"wheel_pin": [preload("res://audio/combat/wheel_pin.wav"), -5.5],
	"heal": [preload("res://audio/combat/heal.wav"), -11.0],
	"ui_auto": [preload("res://audio/combat/ui_auto.wav"), -11.0],
	"ui_manual": [preload("res://audio/combat/ui_manual.wav"), -11.0],
	"ui_mode": [preload("res://audio/combat/ui_mode.wav"), -11.5]
}

# 三对录音各自交替。只在实际发声时取下一条，跳过起手不影响下一次挥剑。
var _alternate: Dictionary[String, bool] = {}


func reset() -> void:
	_alternate.clear()


func _take(key: String) -> String:
	var reverse: bool = _alternate.get(key, false)
	_alternate[key] = not reverse
	return key + ("_b" if reverse else "_a")


func windup(style: String, kind: String, sound: String) -> String:
	if style == "pin" or kind == "heal":
		return ""
	if sound.begins_with("palm"):
		return "palm_cast"
	match style:
		"shot": return "bolt_loose"
		"needle": return "needle_cast"
		"hook": return "hook_cast"
		"thrust": return "thrust"
	return _take("blade_draw")


func impact(style: String, kind: String, sound: String) -> String:
	if style == "pin":
		return "wheel_pin"
	if kind == "heal":
		return "heal"
	# 吊索同时破防和断裂时只响断索，追刀打破架势时只响破防。
	var surface := sound.trim_prefix("palm_")
	if surface in ["rope_cut", "rope_hit"]:
		return surface
	if kind == "break":
		return "guard_break"
	if sound in ["guard", "canvas", "bolt_wood"]:
		return sound
	if sound == "palm":
		return "palm_hit"
	match style:
		"shot": return "guard" if kind == "block" else "bolt_hit"
		"needle": return "needle_hit"
		"hook": return "hook_hit"
		"thrust": return _take("thrust_hit")
	return "follow_blade" if kind == "assist" else _take("blade_hit")
