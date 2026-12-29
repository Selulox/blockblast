extends Node
## Autoload: gives every button (Button or TextureButton) a squish and bounce.

const PRESS_SCALE := 0.90
const HOVER_SCALE := 1.05
const PRESS_TINT := Color(0.82, 0.82, 0.82)
const PRESS_TIME := 0.06
const RELEASE_TIME := 0.28


func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	var button := node as BaseButton
	if button == null:
		return
	button.button_down.connect(_press.bind(button))
	button.button_up.connect(_release.bind(button))
	button.mouse_entered.connect(_hover.bind(button, true))
	button.mouse_exited.connect(_hover.bind(button, false))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _press(button: BaseButton) -> void:
	_animate(button, PRESS_SCALE, PRESS_TINT, PRESS_TIME, Tween.TRANS_QUAD)


func _release(button: BaseButton) -> void:
	_animate(button, 1.0, Color.WHITE, RELEASE_TIME, Tween.TRANS_BACK)


func _hover(button: BaseButton, inside: bool) -> void:
	# Phones have no real hover, and it would leave buttons stuck enlarged.
	if DisplayServer.is_touchscreen_available() or button.disabled or button.button_pressed:
		return
	_animate(button, HOVER_SCALE if inside else 1.0, Color.WHITE, 0.12, Tween.TRANS_QUAD)


func _animate(button: BaseButton, amount: float, tint: Color, time: float,
		trans: Tween.TransitionType) -> void:
	if not button.is_inside_tree():
		return
	if not button.has_meta("juice_scale"):
		_remember(button)
	var base_scale: Vector2 = button.get_meta("juice_scale")
	var base_tint: Color = button.get_meta("juice_tint")
	if button.has_meta("juice_tween"):
		var old: Tween = button.get_meta("juice_tween")
		if old:
			old.kill()
	var tween := button.create_tween().set_parallel()
	tween.tween_property(button, "scale", base_scale * amount, time) \
			.set_trans(trans).set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "self_modulate", base_tint * tint, time)
	button.set_meta("juice_tween", tween)


## Stores the look you gave the button, and moves its pivot to the middle
## without shifting it on screen.
func _remember(button: BaseButton) -> void:
	button.set_meta("juice_scale", button.scale)
	button.set_meta("juice_tint", button.self_modulate)
	var center := button.size / 2.0
	button.position += (button.pivot_offset - center) * (Vector2.ONE - button.scale)
	button.pivot_offset = center
