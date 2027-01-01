extends Node

const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const AUDIO_EXTENSIONS := ["wav", "ogg", "mp3"]
const VARIED_SOUNDS := ["place", "clear"]

@export_dir var sfx_folder := "res://Sound/"
@export var pitch_variation := 0.06
@export var volume_variation_db := 1.5
@export var voices := 8
@export var menu_music: AudioStream
@export var game_music: AudioStream
## Seconds the two tracks overlap when switching.
@export var music_fade := 1.5

var _music: AudioStreamPlayer
var _variants := {}
var _last_index := {}
var _pool: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _jingle: AudioStreamPlayer

var _music_spare: AudioStreamPlayer
var _music_volume := 1.0
var _fade: Tween

func _ready() -> void:
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)

	_music = find_child("Music", true, false) as AudioStreamPlayer
	if _music:
		_music_volume = _music.volume_linear
		_music_spare = AudioStreamPlayer.new()
		_music_spare.bus = MUSIC_BUS
		_music_spare.finished.connect(_music_spare.play)
		add_child(_music_spare)

	var sfx_root := find_child("Sfx", true, false)
	if sfx_root:
		for n in sfx_root.get_children():
			var node := n as AudioStreamPlayer
			if node and node.stream:
				_add_variant(_normalize(String(node.name)), node.stream)
	_collect_from_folder(sfx_folder)

	for i in maxi(voices, 1):
		var voice := AudioStreamPlayer.new()
		voice.bus = SFX_BUS
		add_child(voice)
		_pool.append(voice)

	_apply_settings()
	SaveData.settings_changed.connect(_apply_settings)
	if OS.is_debug_build():
		_print_summary()

	_jingle = AudioStreamPlayer.new()
	_jingle.bus = SFX_BUS
	_jingle.finished.connect(stop_game_over)
	add_child(_jingle)

func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)

func play_music() -> void:
	if _music and _music.stream and not _music.playing:
		_music.play()

func stop_music() -> void:
	if _music:
		_music.stop()

func play_sfx(sfx_name: StringName, pitch := 1.0, volume_db := 0.0) -> void:
	var key := _normalize(String(sfx_name))
	var list: Array = _variants.get(key, [])
	if list.is_empty():
		return
	var vary := VARIED_SOUNDS.has(key)
	var idx := 0
	if vary:
		idx = randi() % list.size()
		if list.size() > 1 and idx == int(_last_index.get(key, -1)):
			idx = (idx + 1 + randi() % (list.size() - 1)) % list.size()
		_last_index[key] = idx

	var voice := _free_voice()
	voice.stream = list[idx]
	voice.pitch_scale = pitch
	voice.volume_db = volume_db
	if vary:
		voice.pitch_scale = maxf(pitch * (1.0 + randf_range(-pitch_variation, pitch_variation)), 0.05)
		voice.volume_db += randf_range(-volume_variation_db, volume_variation_db)
	voice.play()

# internals
func _free_voice() -> AudioStreamPlayer:
	for v in _pool:
		if not v.playing:
			return v
	var stolen := _pool[_next_voice] 
	_next_voice = (_next_voice + 1) % _pool.size()
	return stolen

func _add_variant(key: String, stream: AudioStream) -> void:
	if key == "":
		return
	if not _variants.has(key):
		_variants[key] = []
	(_variants[key] as Array).append(stream)

func _collect_from_folder(path: String) -> void:
	if path == "" or not DirAccess.dir_exists_absolute(path):
		return
	var seen := {}
	for file in DirAccess.get_files_at(path):
		var clean := file.trim_suffix(".remap").trim_suffix(".import")
		if seen.has(clean):
			continue
		seen[clean] = true
		if not AUDIO_EXTENSIONS.has(clean.get_extension().to_lower()):
			continue
		var stream := load(path.path_join(clean)) as AudioStream
		if stream == null:
			continue
		var key := _key_from_file(clean.get_basename())
		if key == "":
			key = _normalize(path.get_file())
		_add_variant(key, stream)
	for sub in DirAccess.get_directories_at(path):
		_collect_from_folder(path.path_join(sub))

func _key_from_file(base: String) -> String:
	var s := base.to_lower()
	while s.length() > 0 and s[s.length() - 1].is_valid_int():
		s = s.substr(0, s.length() - 1)
	return _normalize(s)

func _normalize(s: String) -> String:
	return s.to_lower().replace("_", "").replace("-", "").replace(" ", "")

func _print_summary() -> void:
	if _variants.is_empty():
		print("AudioManager: no sound effects found (folder: %s)." % sfx_folder)
		return
	var parts: Array[String] = []
	for key in _variants:
		parts.append("%s x%d" % [key, (_variants[key] as Array).size()])
	print("AudioManager sounds: ", ", ".join(parts))

func _on_node_added(n: Node) -> void:
	var b := n as BaseButton
	if b and not b.pressed.is_connected(_on_button_pressed):
		b.pressed.connect(_on_button_pressed)

func _on_button_pressed() -> void:
	play_sfx(&"button")

func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, "Master")

func _apply_settings() -> void:
	_set_bus(MUSIC_BUS, SaveData.music_volume, SaveData.music_muted)
	_set_bus(SFX_BUS, SaveData.sfx_volume, SaveData.sfx_muted)

func _set_bus(bus_name: String, volume: float, muted: bool) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i == -1:
		return
	AudioServer.set_bus_mute(i, muted or volume <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(volume, 0.0001)))
	
func play_game_over() -> void:
	var list: Array = _variants.get("gameover", [])
	if list.is_empty():
		return
	_music.stream_paused = true
	_jingle.stream = list.pick_random()
	_jingle.play()

func play_menu_music() -> void:
	_crossfade(menu_music)

func play_game_music() -> void:
	_crossfade(game_music)

func _crossfade(track: AudioStream) -> void:
	if _music == null or track == null:
		return
	if _music.stream == track and _music.playing:
		return
	if _fade:
		_fade.kill()
	var old := _music
	_music = _music_spare
	_music_spare = old
	_music.stream = track
	_music.stream_paused = false
	_music.volume_linear = 0.0
	_music.play()
	_fade = create_tween().set_parallel()
	_fade.tween_property(_music, "volume_linear", _music_volume, music_fade)
	_fade.tween_property(old, "volume_linear", 0.0, music_fade)
	_fade.chain().tween_callback(old.stop)

func stop_game_over() -> void:
	_jingle.stop()
	_music.stream_paused = false
