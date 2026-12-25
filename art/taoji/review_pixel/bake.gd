extends "res://review/review.gd"

# 只在建筑、灯光或机位改动时重烘。运行时只加载底图和动态层。
func _ready() -> void:
	super._ready()
	_playing = false
	apply_timeline(5.0)
	for node: Node3D in _actors.values():
		node.visible = false
	_stall_data.root.visible = false
	_props.root.visible = false
	_env.adjustment_saturation = 0.87
	_env.adjustment_brightness = 1.02
	_cam_attr.dof_blur_amount = 0.025
	await _wait_frames(5)
	var path := ProjectSettings.globalize_path("res://review_pixel/street.png")
	get_tree().quit(0 if _save_viewport(path) else 1)
