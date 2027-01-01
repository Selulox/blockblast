extends Control
## Splash: blocks drift up, the logo drops in with a squash, a burst of blocks,
## then a diagonal block wipe into the main menu. Tap to skip.

@export_file("*.tscn") var next_scene := "res://Scenes/main_menu.tscn"
## Your block pictures. Plain colored squares are used if this is empty.
@export var block_textures: Array[Texture2D] = []
@export var wipe_color := Color("181813")
@export var hold_time := 1.0

const SCREEN := Vector2(720, 1280)
const CELL := 80.0
const FALLBACK: Array[Color] = [Color("fbfbfb"), Color("181813"), Color("f9fb3f")]

@onready var logo: TextureRect = $Logo

var _fx: Control
var _leaving := false


func _ready() -> void:
	ResourceLoader.load_threaded_request(next_scene)  # load the menu meanwhile

	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx)
	move_child(_fx, logo.get_index())  # behind the logo

	for i in 14:
		_float_block(i)
	_drop_logo()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		_leave()


func _block(side: float) -> Control:
	var block: Control
	if block_textures.is_empty():
		var rect := ColorRect.new()
		rect.color = FALLBACK.pick_random()
		block = rect
	else:
		var picture := TextureRect.new()
		picture.texture = block_textures.pick_random()
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		block = picture
	block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.size = Vector2(side, side)
	block.pivot_offset = block.size / 2.0
	_fx.add_child(block)
	return block


func _float_block(i: int) -> void:
	var block := _block(randf_range(28.0, 64.0))
	block.position = Vector2(randf_range(0.0, SCREEN.x - 64.0), SCREEN.y + 40.0)
	block.modulate.a = 0.35
	var time := randf_range(2.6, 4.2)
	var t := create_tween().set_parallel()
	t.tween_property(block, "position:y", randf_range(-100.0, 500.0), time) \
			.set_delay(i * 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(block, "rotation", randf_range(-2.0, 2.0), time).set_delay(i * 0.07)


func _drop_logo() -> void:
	logo.pivot_offset = logo.size / 2.0
	var home := logo.position
	logo.position.y = home.y - 500.0
	logo.modulate.a = 0.0

	var t := create_tween()
	t.tween_property(logo, "position", home, 0.55) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(logo, "modulate:a", 1.0, 0.3)
	t.tween_property(logo, "scale", Vector2(1.18, 0.82), 0.08)
	t.tween_callback(_burst)
	t.tween_property(logo, "scale", Vector2.ONE, 0.6) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# A gentle "breathe" while it waits.
	t.tween_property(logo, "scale", Vector2.ONE * 1.04, hold_time / 2.0) \
			.set_trans(Tween.TRANS_SINE)
	t.tween_property(logo, "scale", Vector2.ONE, hold_time / 2.0) \
			.set_trans(Tween.TRANS_SINE)
	t.tween_callback(_leave)


func _burst() -> void:
	var center := logo.position + logo.size / 2.0
	for i in 24:
		var block := _block(randf_range(16.0, 34.0))
		block.position = center - block.size / 2.0
		var direction := Vector2.from_angle(TAU * i / 24.0 + randf_range(-0.15, 0.15))
		var t := create_tween().set_parallel()
		t.tween_property(block, "position", block.position + direction * randf_range(260.0, 430.0), 0.8) \
				.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		t.tween_property(block, "rotation", randf_range(-4.0, 4.0), 0.8)
		t.tween_property(block, "modulate:a", 0.0, 0.5).set_delay(0.3)


func _leave() -> void:
	if _leaving:
		return
	_leaving = true

	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var cells: Array[ColorRect] = []
	var delays: Array[float] = []
	for row in int(SCREEN.y / CELL):
		for col in int(SCREEN.x / CELL):
			var cell := ColorRect.new()
			cell.color = wipe_color
			cell.position = Vector2(col, row) * CELL
			cell.size = Vector2.ONE * (CELL + 1.0)
			cell.pivot_offset = cell.size / 2.0
			cell.scale = Vector2.ZERO
			layer.add_child(cell)
			cells.append(cell)
			delays.append((col + row) * 0.02)

	await _wipe(cells, delays, Vector2.ONE)

	# The screen is covered: put the menu in place and hide the splash.
	var menu: Node = (ResourceLoader.load_threaded_get(next_scene) as PackedScene).instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	hide()
	await get_tree().process_frame

	await _wipe(cells, delays, Vector2.ZERO)
	queue_free()


func _wipe(cells: Array[ColorRect], delays: Array[float], target: Vector2) -> void:
	var t := create_tween().set_parallel()
	for i in cells.size():
		t.tween_property(cells[i], "scale", target, 0.25) \
				.set_delay(delays[i]).set_trans(Tween.TRANS_SINE)
	await t.finished
