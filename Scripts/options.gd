extends Control
## Options overlay. Opened on top of the main menu or the pause menu.
## It frees itself when you press Back (or Esc).
## Node names this script looks for (anywhere under this node):
##   MusicSlider, MusicMute, SfxSlider, SfxMute, ResetButton, BackButton

signal closed

@export var reset_text := "Reset Progress"
@export var reset_confirm_text := "Tap again to confirm"
@export var reset_done_text := "Progress reset!"

@onready var music_slider: HSlider = _find("MusicSlider")
@onready var music_mute: BaseButton = _find("MusicMute")
@onready var sfx_slider: HSlider = _find("SfxSlider")
@onready var sfx_mute: BaseButton = _find("SfxMute")
@onready var reset_button: Button = _find("ResetButton")
@onready var back_button: Button = _find("BackButton")

var _reset_armed := false
var _reset_token := 0


func _find(node_name: String) -> Node:
	var n := find_child(node_name, true, false)
	if n == null:
		push_error("Options: node '%s' not found (names are case-sensitive)." % node_name)
	return n


func _ready() -> void:
	music_slider.value = SaveData.music_volume
	sfx_slider.value = SaveData.sfx_volume
	music_mute.set_pressed_no_signal(SaveData.music_muted)
	sfx_mute.set_pressed_no_signal(SaveData.sfx_muted)
	reset_button.text = reset_text

	music_slider.value_changed.connect(func(v: float): SaveData.set_music_volume(v))
	sfx_slider.value_changed.connect(func(v: float): SaveData.set_sfx_volume(v))
	music_mute.toggled.connect(func(on: bool): SaveData.set_music_muted(on))
	sfx_mute.toggled.connect(func(on: bool): SaveData.set_sfx_muted(on))
	# Play a sample sound when you let go of the SFX slider.
	sfx_slider.drag_ended.connect(func(_changed: bool): AudioManager.play_sfx(&"place"))

	reset_button.pressed.connect(_on_reset)
	back_button.pressed.connect(_on_back)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()


func _exit_tree() -> void:
	SaveData.save()


func _on_reset() -> void:
	_reset_token += 1
	if not _reset_armed:
		_reset_armed = true
		reset_button.text = reset_confirm_text
		var token := _reset_token
		await get_tree().create_timer(3.0).timeout
		if token == _reset_token:
			_reset_armed = false
			reset_button.text = reset_text
	else:
		_reset_armed = false
		SaveData.reset_progress()
		reset_button.text = reset_done_text


func _on_back() -> void:
	closed.emit()
	queue_free()
