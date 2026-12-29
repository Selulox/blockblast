extends Node

signal high_score_changed(value: int)
signal coins_changed(value: int)
signal items_changed
signal settings_changed

const SAVE_PATH := "user://save.json"

const COINS_BASE := 1
const SCORE_PER_COIN := 25

var high_score := 0
var coins := 0
var games_played := 0

var owned_items: Array[String] = []
var equipped := {}

var music_volume := 0.8
var sfx_volume := 1.0
var music_muted := false
var sfx_muted := false

func _ready() -> void:
	load_data()

func coins_for_score(score: int) -> int:
	if score <= 0:
		return 0
	return COINS_BASE + floori(float(score) / SCORE_PER_COIN)

func finish_game(score: int) -> Dictionary:
	var earned := coins_for_score(score)
	var new_high := score > high_score
	if new_high:
		high_score = score
		high_score_changed.emit(high_score)
	if earned > 0:
		coins += earned
		coins_changed.emit(coins)
	if score > 0:
		games_played += 1
	save()
	return {"earned": earned, "new_high": new_high}

func add_coins(amount: int) -> void:
	coins += amount
	coins_changed.emit(coins)
	save()

func spend_coins(amount: int) -> bool:
	if amount < 0 or amount > coins:
		return false
	coins -= amount
	coins_changed.emit(coins)
	save()
	return true

#shop
func owns(item_id: String) -> bool:
	return owned_items.has(item_id)

func unlock_item(item_id: String, price: int) -> bool:
	if owns(item_id) or price < 0 or price > coins:
		return false
	coins -= price
	owned_items.append(item_id)
	coins_changed.emit(coins)
	items_changed.emit()
	save()
	return true

func equip_item(category: String, item_id: String) -> void:
	equipped[category] = item_id
	items_changed.emit()
	save()

func reset_progress() -> void:
	high_score = 0
	coins = 0
	games_played = 0
	owned_items.clear()
	equipped.clear()
	high_score_changed.emit(high_score)
	coins_changed.emit(coins)
	items_changed.emit()
	save()

#settings
func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	settings_changed.emit()

func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	settings_changed.emit()

func set_music_muted(on: bool) -> void:
	music_muted = on
	settings_changed.emit()

func set_sfx_muted(on: bool) -> void:
	sfx_muted = on
	settings_changed.emit()

# saving/loading
func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("SaveData: could not write %s" % SAVE_PATH)
		return
	f.store_string(JSON.stringify({
		"high_score": high_score,
		"coins": coins,
		"games_played": games_played,
		"owned_items": owned_items,
		"equipped": equipped,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"music_muted": music_muted,
		"sfx_muted": sfx_muted,
	}))

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	high_score = int(data.get("high_score", 0))
	coins = int(data.get("coins", 0))
	games_played = int(data.get("games_played", 0))
	music_volume = float(data.get("music_volume", music_volume))
	sfx_volume = float(data.get("sfx_volume", sfx_volume))
	music_muted = bool(data.get("music_muted", false))
	sfx_muted = bool(data.get("sfx_muted", false))

	owned_items.clear()
	for v in data.get("owned_items", []):
		owned_items.append(str(v))
	equipped.clear()
	var saved_equipped = data.get("equipped", {})
	if typeof(saved_equipped) == TYPE_DICTIONARY:
		for k in saved_equipped:
			equipped[str(k)] = str(saved_equipped[k])

	high_score_changed.emit(high_score)
	coins_changed.emit(coins)
	items_changed.emit()
	settings_changed.emit()
