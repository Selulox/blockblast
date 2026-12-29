extends Control

signal closed


@export_dir var cosmetics_folder := "res://cosmetics"
@export var item_scene: PackedScene
@export var fade_time := 0.15
@export var coins_prefix := "Coins: "

@onready var screen: Control = _find("Screen")
@onready var item_list: Control = _find("ItemList")
@onready var coins_label: Label = _find("ShopCoinsLabel")
@onready var close_button: BaseButton = _find("CloseButton")

@onready var tab_buttons := {
	"block_skin": _find("TabBlocks"),
	"background": _find("TabBackgrounds"),
	"board": _find("TabBoards"),
}

var catalog: ShopCatalog
var _rows := {}   # item id -> ShopItem row
var _closing := false


func _find(node_name: String) -> Node:
	var n := find_child(node_name, true, false)
	if n == null:
		push_error("Shop: node '%s' not found (names are case-sensitive)." % node_name)
	return n


func _ready() -> void:
	if item_scene == null:
		push_error("Shop: set 'Item Scene' in the Inspector of the ShopPanel node.")
		return
	catalog = _load_catalog()

	close_button.pressed.connect(close)
	SaveData.coins_changed.connect(func(_v: int): _refresh())
	SaveData.items_changed.connect(_refresh)

	_build_items()
	_refresh()

	var group := ButtonGroup.new()
	for category in tab_buttons:
		var tab: BaseButton = tab_buttons[category]
		tab.toggle_mode = true
		tab.button_group = group
		tab.pressed.connect(_show_category.bind(category))
	tab_buttons["block_skin"].button_pressed = true
	_show_category("block_skin")

	screen.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(screen, "modulate:a", 1.0, fade_time)


func _show_category(category: String) -> void:
	for row in _rows.values():
		row.visible = row.item.category == category


func _load_catalog() -> ShopCatalog:
	return ShopCatalog.load_folder(cosmetics_folder)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif OS.is_debug_build() and event is InputEventKey and event.pressed \
			and not event.echo and event.keycode == KEY_F9:
		SaveData.add_coins(500)


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		close()


func close() -> void:
	if _closing:
		return
	_closing = true
	var t := create_tween().set_parallel()
	t.tween_property(screen, "modulate:a", 0.0, fade_time)
	t.chain().tween_callback(_finish_close)


func _finish_close() -> void:
	closed.emit()
	queue_free()


# ------------------------------------------------------------------ items ----

func _build_items() -> void:
	for it in catalog.items:
		if it == null:
			continue
		if _rows.has(it.id):
			push_warning("Shop: two items share the id '%s'." % it.id)
			continue
		var row := item_scene.instantiate()
		item_list.add_child(row)
		row.action_pressed.connect(_on_item_action)
		_rows[it.id] = row


func _refresh() -> void:
	coins_label.text = coins_prefix + str(SaveData.coins)
	for it in catalog.items:
		if it == null or not _rows.has(it.id):
			continue
		_rows[it.id].setup(
			it,
			catalog.is_owned(it),
			catalog.equipped_id(it.category) == it.id,
			SaveData.coins >= it.price)


func _on_item_action(item: CosmeticItem) -> void:
	if catalog.is_owned(item):
		catalog.equip(item)
		AudioManager.play_sfx(&"place")
	elif catalog.buy(item):
		catalog.equip(item)            # equip right after buying
		AudioManager.play_sfx(&"clear")
	else:
		AudioManager.play_sfx(&"invalid")
		_flash_coins()


## Not enough coins: the coin counter blinks red.
func _flash_coins() -> void:
	coins_label.modulate = Color(1, 0.35, 0.35)
	create_tween().tween_property(coins_label, "modulate", Color.WHITE, 0.5)
