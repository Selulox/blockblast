extends PanelContainer

signal action_pressed(item: CosmeticItem)

@export var buy_format := "Buy %d"
@export var equip_text := "Equip"
@export var equipped_text := "Equipped"

@onready var icon_rect: TextureRect = _find("Icon")
@onready var name_label: Label = _find("NameLabel")
@onready var desc_label: Label = _find("DescLabel")
@onready var action_button: Button = _find("ActionButton")

var item: CosmeticItem

func _find(node_name: String) -> Node:
	var n := find_child(node_name, true, false)
	if n == null:
		push_error("ShopItem: node '%s' not found (names are case-sensitive)." % node_name)
	return n

func _ready() -> void:
	action_button.pressed.connect(func(): action_pressed.emit(item))

func setup(it: CosmeticItem, owned: bool, equipped: bool, can_afford: bool) -> void:
	item = it
	name_label.text = it.display_name
	desc_label.text = it.description
	desc_label.visible = it.description != ""
	icon_rect.texture = it.icon

	if equipped:
		action_button.text = equipped_text
		action_button.disabled = true
	elif owned:
		action_button.text = equip_text
		action_button.disabled = false
	else:
		action_button.text = buy_format % it.price
		action_button.disabled = false
	# Dim the price button when you can't afford it yet.
	action_button.modulate = Color(1, 1, 1, 1) if (owned or can_afford) else Color(1, 1, 1, 0.55)
