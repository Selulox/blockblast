class_name ShopCatalog
extends Resource

@export var items: Array[CosmeticItem] = []

func _save_data() -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.root.get_node_or_null("SaveData")

func find(id: String) -> CosmeticItem:
	for it in items:
		if it and it.id == id:
			return it
	return null

func is_owned(item: CosmeticItem) -> bool:
	if item.unlocked_by_default:
		return true
	var sd = _save_data()
	return sd != null and sd.owns(item.id)

func equipped_id(category: String) -> String:
	var sd = _save_data()
	if sd != null:
		var saved: String = sd.equipped.get(category, "")
		var it := find(saved)
		if it and is_owned(it):
			return saved
	for other in items:
		if other and other.category == category and other.unlocked_by_default:
			return other.id
	return ""

func equipped_item(category: String) -> CosmeticItem:
	return find(equipped_id(category))

func buy(item: CosmeticItem) -> bool:
	var sd = _save_data()
	if sd == null or is_owned(item):
		return false
	return sd.unlock_item(item.id, item.price)

func equip(item: CosmeticItem) -> void:
	var sd = _save_data()
	if sd != null and is_owned(item):
		sd.equip_item(item.category, item.id)

static func load_folder(path: String) -> ShopCatalog:
	var cat := ShopCatalog.new()
	var dir := DirAccess.open(path)
	if dir != null:
		for file in dir.get_files():
			var clean := file.trim_suffix(".remap")   
			if not (clean.ends_with(".tres") or clean.ends_with(".res")):
				continue
			var it := load(path.path_join(clean)) as CosmeticItem
			if it == null:
				continue
			if it.id == "":
				it.id = clean.get_basename()           
			cat.items.append(it)
	if cat.items.is_empty():
		push_warning("Shop: no cosmetic files found in '%s' - showing built-in sample items." % path)
		return make_default()
	cat.items.sort_custom(_cheaper_first)
	return cat

static func _cheaper_first(a: CosmeticItem, b: CosmeticItem) -> bool:
	if a.price != b.price:
		return a.price < b.price
	return a.display_name < b.display_name

# e items
static func make_default() -> ShopCatalog:
	var cat := ShopCatalog.new()
	cat.items.append(_sample("classic", "Classic Blocks", "The original look.", 0, true))
	cat.items.append(_sample("candy", "Candy Blocks", "Sweet and shiny.", 150, false))
	cat.items.append(_sample("stone", "Stone Blocks", "Solid and rocky.", 300, false))
	cat.items.append(_sample("gold", "Golden Blocks", "For true champions.", 600, false))
	return cat

static func _sample(id: String, display: String, desc: String, price: int, free: bool) -> CosmeticItem:
	var it := CosmeticItem.new()
	it.id = id
	it.display_name = display
	it.description = desc
	it.price = price
	it.unlocked_by_default = free
	return it
