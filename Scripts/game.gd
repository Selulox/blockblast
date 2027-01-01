extends Node2D

const GRID := 8
const PALETTE: Array[Color] = [
	Color("e94f4f"), Color("f0953a"), Color("f2d13d"), Color("5ac45a"),
	Color("3fa7e0"), Color("7a5ce0"), Color("d95cc4"),
]

# '#' = filled cell
const SHAPES: Array = [
	["#"],
	["##"], ["#", "#"],
	["###"], ["#", "#", "#"],
	["####"], ["#", "#", "#", "#"],
	["#####"], ["#", "#", "#", "#", "#"],
	["##", "##"],
	["###", "###", "###"],
	["###", "###"], ["##", "##", "##"],
	["#.", "##"], [".#", "##"], ["##", "#."], ["##", ".#"],
	["#..", "#..", "###"], ["..#", "..#", "###"],
	["###", "#..", "#.."], ["###", "..#", "..#"],
	["###", ".#."], [".#.", "###"], ["#.", "##", "#."], [".#", "##", ".#"],
	["##.", ".##"], [".##", "##."], [".#", "##", "#."], ["#.", "##", ".#"],
]

@export_group("Art (drag textures here)")
@export var empty_cell_texture: Texture2D
@export var block_textures: Array[Texture2D]
@export var ghost_texture: Texture2D
@export var trim_transparent_margins := true

@export_group("Effects Art (drag textures here)")
@export var particle_texture: Texture2D
@export var line_flash_texture: Texture2D
@export var highlight_texture: Texture2D

@export_group("Scenes and folders")
@export_file("*.tscn") var main_menu_scene := "res://Scenes/main_menu.tscn"
@export var options_scene: PackedScene
@export_dir var cosmetics_folder := "res://Cosmetics/"

@export_group("Layout")
@export var cell_size := 64.0
@export var empty_cell_gap := 4.0
@export var block_gap := 0.0
@export var board_frame_padding := 16.0
@export var tray_piece_scale := 0.55
@export var tray_hit_size := Vector2(170, 220)
@export var drag_offset_y := -140.0
@export var ghost_alpha := 0.5

@export_group("Effects Tuning")
@export var place_pop_scale := 1.2
@export var clear_duration := 0.25
@export var clear_ripple_delay := 0.025
@export var particles_per_cell := 5
@export var particle_size := 18.0
@export var particle_speed_min := 120.0
@export var particle_speed_max := 380.0
@export var particle_gravity := 700.0
@export var particle_lifetime := 0.6
@export var line_flash_alpha := 0.7
@export var highlight_alpha := 0.35
@export var shake_strength_per_line := 6.0
@export var shake_max := 30.0
@export var shake_duration := 0.3
@export var popup_duration := 0.9
@export var combo_pitch_step := 0.06
@export var praise_texts: Array[String] = ["", "", "Great!", "Amazing!", "Incredible!", "Unbelievable!"]

@export_group("Text")
@export var score_prefix := ""
@export var best_prefix := "Best: "
@export var coins_prefix := "Coins: "
@export var result_score_prefix := "Score: "
@export var coins_earned_format := "+%d coins"
@export var face_time := 1.5

#Scene nodes
var _missing: Array[String] = []

@onready var board: Node2D = _find("Board")
@onready var empty_cells: Node2D = _find("EmptyCells")
@onready var block_cells: Node2D = _find("BlockCells")
@onready var previews: Node2D = _find("Previews")
@onready var tray_slots: Node2D = _find("TraySlots")
@onready var pieces: Node2D = _find("Pieces")
@onready var effects: Node2D = _find("Effects")
@onready var camera: Camera2D = _find_camera()
@onready var popup_template: Label = _find("PopupTemplate")
@onready var ui_layer: Node = _find("UI")
@onready var score_label: Label = _find("ScoreLabel")
@onready var best_label: Label = _find("HighScoreLabel")
@onready var coins_label: Label = _find("CoinsLabel")
@onready var pause_button: BaseButton = _find("PauseButton")
@onready var pause_screen: Control = _find("PauseScreen")
@onready var resume_button: BaseButton = _find("ResumeButton")
@onready var pause_restart_button: BaseButton = _find("PauseRestartButton")
@onready var pause_options_button: BaseButton = _find("PauseOptionsButton")
@onready var pause_quit_button: BaseButton = _find("PauseQuitButton")
@onready var game_over_screen: Control = _find("GameOverScreen")
@onready var game_over_panel: Control = _find("GameOverPanel")
@onready var final_score_label: Label = _find("FinalScoreLabel")
@onready var new_best_label: Label = _find("NewBestLabel")
@onready var coins_earned_label: Label = _find("CoinsEarnedLabel")
@onready var game_over_restart_button: BaseButton = _find("GameOverRestartButton")
@onready var game_over_menu_button: BaseButton = _find("GameOverMenuButton")
@onready var background: Sprite2D = find_child("Background", true, false) as Sprite2D
@onready var board_frame: Sprite2D = find_child("BoardFrame", true, false) as Sprite2D
@onready var face: AnimatedSprite2D = find_child("Face", true, false) as AnimatedSprite2D

var _face_tween: Tween
var grid: Array = [] # grid[y][x] = color index or -1
var cell_sprites: Array = []  # cell_sprites[y][x] = Sprite2D 
var ghosts: Array[Sprite2D] = []
var highlights: Array[Sprite2D] = []
var tray: Array = [null, null, null]
var dragging := -1
var score := 0
var combo := 0
var game_over := false
var is_paused := false

var _result_submitted := false
var _white: Texture2D
var _trim_cache := {}
var _shake_time := 0.0
var _shake_strength := 0.0

func _find(node_name: String) -> Node:
	var n := find_child(node_name, true, false)
	if n == null:
		_missing.append(node_name)
	return n

func _find_camera() -> Camera2D:
	var n := find_child("Camera", true, false)
	if n == null:
		var cams := find_children("*", "Camera2D", true, false)
		if not cams.is_empty():
			n = cams[0]
	if n == null:
		_missing.append("Camera (a Camera2D)")
	return n as Camera2D

func _ready() -> void:
	if not _missing.is_empty() or tray_slots.get_child_count() < 3:
		var msg := "Block Blast: scene setup problem. "
		if not _missing.is_empty():
			msg += "Nodes not found under '%s': %s. " % [name, ", ".join(_missing)]
		else:
			msg += "TraySlots needs 3 child nodes (Marker2D). "
		msg += "Names are case-sensitive and must match exactly."
		push_error(msg)
		print(msg)
		set_process(false)
		set_process_unhandled_input(false)
		return

	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(img)

	score_label.pivot_offset = score_label.size / 2.0
	popup_template.visible = false
	pause_screen.visible = false
	game_over_screen.visible = false
	game_over_panel.resized.connect(
		func(): game_over_panel.pivot_offset = game_over_panel.size / 2.0)

	# Buttons
	pause_button.pressed.connect(func(): _set_paused(true))
	resume_button.pressed.connect(func(): _set_paused(false))
	pause_restart_button.pressed.connect(_on_pause_restart)
	pause_options_button.pressed.connect(_open_options)
	pause_quit_button.pressed.connect(_go_to_menu)
	game_over_restart_button.pressed.connect(_restart)
	game_over_menu_button.pressed.connect(_go_to_menu)

	SaveData.coins_changed.connect(func(_v: int): _refresh_hud())
	SaveData.high_score_changed.connect(func(_v: int): _refresh_hud())

	AudioManager.play_game_music()
	_apply_equipped_cosmetics()
	_build_board()
	_restart()

func _process(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time -= delta
		var k := clampf(_shake_time / shake_duration, 0.0, 1.0)
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake_strength * k
	elif camera.offset != Vector2.ZERO:
		camera.offset = Vector2.ZERO


#cosmetics 
func _apply_equipped_cosmetics() -> void:
	var catalog := ShopCatalog.load_folder(cosmetics_folder)
	for category in ["block_skin", "background", "board"]:
		var item := catalog.equipped_item(category)
		if item:
			_apply_item(item)

func _apply_item(item: CosmeticItem) -> void:
	if not item.block_textures.is_empty():
		block_textures = item.block_textures
	if item.empty_cell_texture:
		empty_cell_texture = item.empty_cell_texture

	if item.background_texture:
		if background:
			var vp := get_viewport_rect().size
			var ts := item.background_texture.get_size()
			background.texture = item.background_texture
			background.scale = Vector2.ONE * maxf(vp.x / ts.x, vp.y / ts.y)   # cover the screen
			background.position = vp / 2.0
		else:
			push_warning("Background cosmetic: the game scene has no node named 'Background' (Sprite2D).")

	if item.board_frame_texture:
		if board_frame:
			var size := Vector2.ONE * (_board_w() + board_frame_padding * 2.0)
			board_frame.texture = item.board_frame_texture
			board_frame.scale = size / item.board_frame_texture.get_size()
			board_frame.position = board.global_position + Vector2.ONE * _board_w() / 2.0
		else:
			push_warning("Board cosmetic: the game scene has no node named 'BoardFrame' (Sprite2D).")

#setup
func _board_w() -> float:
	return cell_size * GRID

func _cell_local(x: int, y: int) -> Vector2:
	return Vector2(x + 0.5, y + 0.5) * cell_size

func _cell_center(x: int, y: int) -> Vector2:
	return board.global_position + _cell_local(x, y)

func _slot_pos(i: int) -> Vector2:
	return (tray_slots.get_child(i) as Node2D).global_position

func _block_size() -> Vector2:
	return Vector2.ONE * (cell_size - block_gap)

func _build_board() -> void:
	var empty_tex: Texture2D = empty_cell_texture if empty_cell_texture else _white
	var empty_tint := Color.WHITE if empty_cell_texture else Color(0.925, 0.925, 0.925, 1.0)

	for y in GRID:
		var row: Array = []
		var sprite_row: Array = []
		for x in GRID:
			row.append(-1)
			var e := Sprite2D.new()
			_style(e, empty_tex, Vector2.ONE * (cell_size - empty_cell_gap), empty_tint)
			e.position = _cell_local(x, y)
			empty_cells.add_child(e)

			var b := Sprite2D.new()
			b.position = _cell_local(x, y)
			b.visible = false
			block_cells.add_child(b)
			sprite_row.append(b)
		grid.append(row)
		cell_sprites.append(sprite_row)

	for i in 25:
		var g := Sprite2D.new()
		g.visible = false
		previews.add_child(g)
		ghosts.append(g)

	for i in GRID * GRID:
		var h := Sprite2D.new()
		h.visible = false
		previews.add_child(h)
		highlights.append(h)

func _restart() -> void:
	AudioManager.stop_game_over()
	_show_face(&"default")
	game_over = false
	is_paused = false
	_result_submitted = false
	game_over_screen.visible = false
	pause_screen.visible = false
	score = 0
	combo = 0
	dragging = -1
	for y in GRID:
		for x in GRID:
			grid[y][x] = -1
			_refresh_cell(x, y)
	for i in 3:
		if tray[i]:
			tray[i].queue_free()
			tray[i] = null
	_hide_previews()
	_spawn_tray()
	_update_ui()

# helpers
func _style(s: Sprite2D, tex: Texture2D, size: Vector2, tint := Color.WHITE) -> void:
	tex = _trimmed(tex)
	s.texture = tex
	s.scale = size / tex.get_size()
	s.modulate = tint

func _trimmed(tex: Texture2D) -> Texture2D:
	if not trim_transparent_margins or tex == null:
		return tex
	if _trim_cache.has(tex):
		return _trim_cache[tex]
	var result: Texture2D = tex
	var img := tex.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		var used := img.get_used_rect()
		if used.size.x > 0 and used.size.y > 0 \
				and used != Rect2i(Vector2i.ZERO, img.get_size()):
			var cropped := AtlasTexture.new()
			cropped.atlas = tex
			cropped.region = Rect2(used)
			cropped.filter_clip = true
			result = cropped
	_trim_cache[tex] = result
	return result

func _has_art(c: int) -> bool:
	return c < block_textures.size() and block_textures[c] != null

func _block_tex(c: int) -> Texture2D:
	return block_textures[c] if _has_art(c) else _white

func _block_tint(c: int) -> Color:
	return Color.WHITE if _has_art(c) else PALETTE[c % PALETTE.size()]

func _refresh_cell(x: int, y: int) -> void:
	var s: Sprite2D = cell_sprites[y][x]
	var c: int = grid[y][x]
	if c == -1:
		s.visible = false
		return
	_style(s, _block_tex(c), _block_size(), _block_tint(c))
	s.visible = true

func _new_piece_tween(p: Node2D) -> Tween:
	if p.has_meta("tween"):
		var old: Tween = p.get_meta("tween")
		if old and old.is_valid():
			old.kill()
	var t := p.create_tween()
	p.set_meta("tween", t)
	return t

#pieces
func _spawn_tray() -> void:
	var color_count := block_textures.size() if block_textures.size() > 0 else PALETTE.size()
	for i in 3:
		var shape: Array = SHAPES.pick_random()
		var p := _make_piece(shape, randi() % color_count)
		var target := _slot_pos(i)
		p.position = target + Vector2(0, 80)
		p.scale = Vector2.ZERO
		var t := _new_piece_tween(p)
		t.set_parallel()
		t.tween_property(p, "scale", Vector2.ONE * tray_piece_scale, 0.3) \
			.set_delay(i * 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(p, "position", target, 0.3) \
			.set_delay(i * 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tray[i] = p

func _make_piece(shape: Array, color: int) -> Node2D:
	var cells: Array = []
	for y in shape.size():
		var line: String = shape[y]
		for x in line.length():
			if line[x] == "#":
				cells.append(Vector2i(x, y))
	var w: int = (shape[0] as String).length()
	var h: int = shape.size()

	var p := Node2D.new()
	p.set_meta("cells", cells)
	p.set_meta("color", color)
	p.set_meta("size", Vector2i(w, h))
	for c in cells:
		var s := Sprite2D.new()
		_style(s, _block_tex(color), _block_size(), _block_tint(color))
		s.position = (Vector2(c) + Vector2(0.5, 0.5) - Vector2(w, h) / 2.0) * cell_size
		p.add_child(s)
	pieces.add_child(p)
	return p

func _return_to_tray(i: int) -> void:
	var p: Node2D = tray[i]
	p.z_index = 0
	var t := _new_piece_tween(p)
	t.set_parallel()
	t.tween_property(p, "position", _slot_pos(i), 0.15)
	t.tween_property(p, "scale", Vector2.ONE * tray_piece_scale, 0.15)

func _cancel_drag() -> void:
	if dragging == -1:
		return
	var i := dragging
	dragging = -1
	_hide_previews()
	_return_to_tray(i)

#input
func _unhandled_input(event: InputEvent) -> void:
	# Esc (ui_cancel) toggles pause.
	if event.is_action_pressed("ui_cancel") and not game_over:
		_set_paused(not is_paused)
		return
	if game_over or is_paused:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_try_pick(get_global_mouse_position())
		elif dragging != -1:
			_drop()
	elif event is InputEventMouseMotion and dragging != -1:
		_update_drag(get_global_mouse_position())

func _try_pick(m: Vector2) -> void:
	for i in 3:
		if tray[i] == null:
			continue
		var rect := Rect2(_slot_pos(i) - tray_hit_size / 2.0, tray_hit_size)
		if rect.has_point(m):
			dragging = i
			var p: Node2D = tray[i]
			p.z_index = 10
			var t := _new_piece_tween(p)
			t.tween_property(p, "scale", Vector2.ONE, 0.1)
			AudioManager.play_sfx(&"pickup")
			_update_drag(m)
			return

func _update_drag(m: Vector2) -> void:
	var p: Node2D = tray[dragging]
	p.position = m + Vector2(0, drag_offset_y)
	_show_previews(p, _anchor_cell(p))

func _anchor_cell(p: Node2D) -> Vector2i:
	var size: Vector2i = p.get_meta("size")
	var top_left := p.position - Vector2(size) * cell_size / 2.0
	return Vector2i(((top_left - board.global_position) / cell_size).round())

func _drop() -> void:
	var i := dragging
	dragging = -1
	_hide_previews()
	var p: Node2D = tray[i]
	var cells: Array = p.get_meta("cells")
	var anchor := _anchor_cell(p)
	if _can_place(cells, anchor):
		_place(i, anchor)
	else:
		AudioManager.play_sfx(&"invalid")
		_return_to_tray(i)

#pause & menus
func _set_paused(on: bool) -> void:
	if game_over:
		return
	is_paused = on
	if on:
		_cancel_drag()
	pause_screen.visible = on
	if on:
		pause_screen.modulate.a = 0.0
		pause_screen.create_tween().tween_property(pause_screen, "modulate:a", 1.0, 0.15)

func _on_pause_restart() -> void:
	_finish_game()
	_restart()

func _open_options() -> void:
	if options_scene == null:
		push_error("Game: drag options.tscn into 'Options Scene' in the Inspector.")
		return
	ui_layer.add_child(options_scene.instantiate())

func _go_to_menu() -> void:
	_finish_game()
	get_tree().change_scene_to_file(main_menu_scene)

func _finish_game() -> Dictionary:
	if _result_submitted:
		return {"earned": 0, "new_high": false}
	_result_submitted = true
	return SaveData.finish_game(score)

#gameplay
func _can_place(cells: Array, anchor: Vector2i) -> bool:
	for c in cells:
		var g: Vector2i = anchor + c
		if g.x < 0 or g.y < 0 or g.x >= GRID or g.y >= GRID:
			return false
		if grid[g.y][g.x] != -1:
			return false
	return true

func _place(i: int, anchor: Vector2i) -> void:
	var p: Node2D = tray[i]
	var cells: Array = p.get_meta("cells")
	var color: int = p.get_meta("color")
	for c in cells:
		var g: Vector2i = anchor + c
		grid[g.y][g.x] = color
		_refresh_cell(g.x, g.y)
		_pop_cell(g.x, g.y)
	score += cells.size()
	p.queue_free()
	tray[i] = null
	AudioManager.play_sfx(&"place")

	_clear_lines(anchor)

	if tray.all(func(t): return t == null):
		_spawn_tray()
	_update_ui()
	if not _any_move_left():
		_end_game()

func _clear_lines(anchor: Vector2i) -> void:
	var rows: Array[int] = []
	var cols: Array[int] = []
	var to_clear := {}
	for y in GRID:
		if grid[y].all(func(v): return v != -1):
			rows.append(y)
			for x in GRID:
				to_clear[Vector2i(x, y)] = true
	for x in GRID:
		var full := true
		for y in GRID:
			if grid[y][x] == -1:
				full = false
				break
		if full:
			cols.append(x)
			for y in GRID:
				to_clear[Vector2i(x, y)] = true

	var lines := rows.size() + cols.size()
	if lines == 0:
		combo = 0
		return

	combo += 1
	var gained := lines * lines * 10 + combo * 10
	score += gained
	# The clear sound gets higher with every combo step (max 8 steps).
	_show_face(&"combo" if lines >= 3 else &"smug")
	AudioManager.play_sfx(&"clear", 1.0 + minf(float(combo - 1), 8.0) * combo_pitch_step)

	var center := Vector2.ZERO
	for key in to_clear.keys():
		var c: Vector2i = key
		var color: int = grid[c.y][c.x]
		var delay := Vector2(c - anchor).length() * clear_ripple_delay
		_spawn_clear_fx(c, color, delay)
		grid[c.y][c.x] = -1
		_refresh_cell(c.x, c.y)
		center += _cell_center(c.x, c.y)
	center /= float(to_clear.size())

	for y in rows:
		_flash_line(true, y)
	for x in cols:
		_flash_line(false, x)

	_popup_text("+%d" % gained, center + Vector2(0, 40), 1.0, Color.WHITE)
	var praise_i := mini(lines, praise_texts.size() - 1)
	if praise_i >= 0 and praise_texts[praise_i] != "":
		_popup_text(praise_texts[praise_i], center - Vector2(0, 50), 1.5, Color("ffd84a"))
	if combo >= 2:
		_popup_text("Combo x%d" % combo, center + Vector2(0, 120), 1.0, Color("ff9a3c"))

	_shake(minf(shake_strength_per_line * lines + combo * 2.0, shake_max))

func _any_move_left() -> bool:
	for p in tray:
		if p == null:
			continue
		var cells: Array = p.get_meta("cells")
		for y in GRID:
			for x in GRID:
				if _can_place(cells, Vector2i(x, y)):
					return true
	return false

func _end_game() -> void:
	game_over = true
	var result := _finish_game()
	var earned: int = result["earned"]
	var new_high: bool = result["new_high"]

	final_score_label.text = result_score_prefix + str(score)
	new_best_label.visible = new_high
	coins_earned_label.text = coins_earned_format % earned

	game_over_screen.visible = true
	game_over_screen.modulate.a = 0.0
	game_over_panel.scale = Vector2.ONE * 0.6
	var t := create_tween().set_parallel()
	t.tween_property(game_over_screen, "modulate:a", 1.0, 0.4)
	t.tween_property(game_over_panel, "scale", Vector2.ONE, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shake(shake_max * 0.5)
	AudioManager.play_game_over()
	_refresh_hud()

func _refresh_hud() -> void:
	best_label.text = best_prefix + str(maxi(score, SaveData.high_score))
	coins_label.text = coins_prefix + str(SaveData.coins)

func _update_ui() -> void:
	score_label.text = score_prefix + str(score)
	score_label.scale = Vector2.ONE * 1.25
	score_label.create_tween().tween_property(score_label, "scale", Vector2.ONE, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh_hud()

#effects
func _shake(strength: float) -> void:
	_shake_strength = maxf(strength, _shake_strength * (_shake_time / shake_duration))
	_shake_time = shake_duration

func _pop_cell(x: int, y: int) -> void:
	var s: Sprite2D = cell_sprites[y][x]
	var base := s.scale
	s.scale = base * place_pop_scale
	s.create_tween().tween_property(s, "scale", base, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _spawn_clear_fx(c: Vector2i, color: int, delay: float) -> void:
	var s := Sprite2D.new()
	_style(s, _block_tex(color), _block_size(), _block_tint(color))
	s.position = _cell_center(c.x, c.y)
	effects.add_child(s)

	var t := s.create_tween()
	t.tween_interval(delay)
	t.tween_callback(_burst.bind(s.position, color))
	t.tween_property(s, "scale", Vector2.ZERO, clear_duration) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(s, "modulate:a", 0.0, clear_duration)
	t.tween_callback(s.queue_free)

func _burst(pos: Vector2, color: int) -> void:
	if particles_per_cell <= 0:
		return
	var tex: Texture2D = particle_texture if particle_texture else _white
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = particles_per_cell
	p.lifetime = particle_lifetime
	p.direction = Vector2.UP
	p.spread = 180.0
	p.gravity = Vector2(0, particle_gravity)
	p.initial_velocity_min = particle_speed_min
	p.initial_velocity_max = particle_speed_max
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.texture = tex
	var px := particle_size / tex.get_size().x
	p.scale_amount_min = px * 0.6
	p.scale_amount_max = px * 1.2
	p.color = _block_tint(color)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	effects.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

func _flash_line(is_row: bool, idx: int) -> void:
	var s := Sprite2D.new()
	var tex: Texture2D = line_flash_texture if line_flash_texture else _white
	var size := Vector2(_board_w(), cell_size) if is_row else Vector2(cell_size, _board_w())
	_style(s, tex, size, Color(1, 1, 1, line_flash_alpha))
	var mid := _board_w() / 2.0
	var along := (idx + 0.5) * cell_size
	s.position = board.global_position + (Vector2(mid, along) if is_row else Vector2(along, mid))
	effects.add_child(s)
	var t := s.create_tween()
	t.tween_property(s, "modulate:a", 0.0, clear_duration * 1.5)
	t.tween_callback(s.queue_free)

func _popup_text(text: String, pos: Vector2, size_mult: float, color: Color) -> void:
	var l: Label = popup_template.duplicate()
	l.visible = true
	l.text = text
	l.size = Vector2(500, 120)
	l.position = pos - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	var base_size := popup_template.get_theme_font_size("font_size")
	l.add_theme_font_size_override("font_size", int(base_size * size_mult))
	l.add_theme_color_override("font_color", color)
	l.scale = Vector2.ONE * 0.5
	effects.add_child(l)

	var t := l.create_tween()
	t.set_parallel()
	t.tween_property(l, "scale", Vector2.ONE, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "position:y", l.position.y - 90.0, popup_duration)
	t.tween_property(l, "modulate:a", 0.0, popup_duration * 0.4).set_delay(popup_duration * 0.6)
	t.chain().tween_callback(l.queue_free)

#previews
func _hide_previews() -> void:
	for g in ghosts:
		g.visible = false
	for h in highlights:
		h.visible = false

func _show_previews(p: Node2D, anchor: Vector2i) -> void:
	_hide_previews()
	var cells: Array = p.get_meta("cells")
	if not _can_place(cells, anchor):
		return
	var color: int = p.get_meta("color")

	# Ghost of the piece
	var tex: Texture2D = ghost_texture if ghost_texture else _block_tex(color)
	var tint: Color = Color.WHITE if ghost_texture else _block_tint(color)
	tint.a = ghost_alpha
	var placed := {}
	var i := 0
	for c in cells:
		var g: Vector2i = anchor + c
		placed[g] = true
		var s := ghosts[i]
		i += 1
		_style(s, tex, _block_size(), tint)
		s.position = _cell_local(g.x, g.y)
		s.visible = true

	# Highlight rows/cols that would clear
	var hl := {}
	for y in GRID:
		var full := true
		for x in GRID:
			if grid[y][x] == -1 and not placed.has(Vector2i(x, y)):
				full = false
				break
		if full:
			for x in GRID:
				hl[Vector2i(x, y)] = true
	for x in GRID:
		var full := true
		for y in GRID:
			if grid[y][x] == -1 and not placed.has(Vector2i(x, y)):
				full = false
				break
		if full:
			for y in GRID:
				hl[Vector2i(x, y)] = true

	var htex: Texture2D = highlight_texture if highlight_texture else _white
	var j := 0
	for key in hl.keys():
		var c: Vector2i = key
		var h := highlights[j]
		j += 1
		_style(h, htex, _block_size(), Color(1, 1, 1, highlight_alpha))
		h.position = _cell_local(c.x, c.y)
		h.visible = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		var options := ui_layer.get_node_or_null("Options")
		if options:
			options.queue_free()
		elif game_over:
			_go_to_menu()
		else:
			_set_paused(not is_paused)
	elif what == NOTIFICATION_APPLICATION_PAUSED and not game_over:
		_set_paused(true)

func _show_face(anim: StringName) -> void:
	if face == null:
		return
	if _face_tween:
		_face_tween.kill()
	face.play(anim)
	if anim != &"default":
		_face_tween = create_tween()
		_face_tween.tween_interval(face_time)
		_face_tween.tween_callback(face.play.bind(&"default"))

func _exit_tree() -> void:
	AudioManager.stop_game_over()
