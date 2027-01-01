extends Control

@export_file("*.tscn") var game_scene := "res://Scenes/game.tscn"
@export_dir var cosmetics_folder := "res://Cosmetics"
@export var options_scene: PackedScene
@export var shop_scene: PackedScene
@export var high_score_prefix := "Best: "
@export var coins_prefix := "Coins: "

@onready var play_button: TextureButton = _find("PlayButton")
@onready var options_button: TextureButton = _find("OptionsButton")
@onready var quit_button: BaseButton = _find("QuitButton")
@onready var high_score_label: Label = _find("HighScoreLabel")
@onready var coins_label: Label = _find("CoinsLabel")
@onready var shop_button: TextureButton = find_child("ShopButton", true, false) as TextureButton
@onready var background: TextureRect = find_child("Background", true, false) as TextureRect
var _panel: Node = null
var _panel_scene: PackedScene = null
var _default_background: Texture2D

func _find(node_name: String) -> Node:
	var n := find_child(node_name, true, false)
	if n == null:
		push_error("MainMenu: node '%s' not found (names are case-sensitive)." % node_name)
	return n

func _ready() -> void:
	AudioManager.play_menu_music()
	play_button.pressed.connect(_on_play)
	options_button.pressed.connect(_on_options)
	quit_button.pressed.connect(func(): get_tree().quit())
	quit_button.visible = not (OS.has_feature("web") or OS.has_feature("mobile"))

	if shop_button:
		shop_button.pressed.connect(_on_shop)
	else:
		push_warning("MainMenu: no node named 'ShopButton' - the shop can't be opened from here.")

	SaveData.high_score_changed.connect(func(_v: int): _refresh())
	SaveData.coins_changed.connect(func(_v: int): _refresh())
	_refresh()
	
	if background:
		_default_background = background.texture
		SaveData.items_changed.connect(_apply_background)
		_apply_background()

func _refresh() -> void:
	high_score_label.text = high_score_prefix + str(SaveData.high_score)
	coins_label.text = coins_prefix + str(SaveData.coins)

func _on_play() -> void:
	get_tree().change_scene_to_file(game_scene)

func _on_options() -> void:
	if options_scene == null:
		push_error("MainMenu: drag options.tscn into 'Options Scene' in the Inspector.")
		return
	_open_panel(options_scene)

func _on_shop() -> void:
	if shop_scene == null:
		push_error("MainMenu: drag shop_panel.tscn into 'Shop Scene' in the Inspector.")
		return
	_open_panel(shop_scene)
	
func _open_panel(scene: PackedScene) -> void:
	if is_instance_valid(_panel):
		if _panel_scene == scene:
			return  # this one is already open
		_panel.queue_free()
	_panel = scene.instantiate()
	_panel_scene = scene
	add_child(_panel)
	
func _apply_background() -> void:
	var item := ShopCatalog.load_folder(cosmetics_folder).equipped_item("background")
	if item and item.background_texture:
		background.texture = item.background_texture
	else:
		background.texture = _default_background

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(_panel):
			_panel.queue_free()
		else:
			get_tree().quit()
