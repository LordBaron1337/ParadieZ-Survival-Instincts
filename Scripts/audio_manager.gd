extends Node
## Global audio manager: music, ambience, pooled sound effects and UI sounds.
## Sounds are routed through the Music / SFX / Ambient buses from the audio settings.

const SFX_DIR: String = "res://Audio/SFX/"
const MUSIC_DIR: String = "res://Audio/Music/"
const AMBIENT_DIR: String = "res://Audio/Ambient/"

# Base names that expand to numbered variants: footstep -> footstep_1..4.
const SFX_VARIANTS: Dictionary = {
	"footstep": 4,
	"chop_wood": 3,
	"hit_rock": 3,
	"rustle_bush": 2,
}

const SFX_POOL_SIZE: int = 12
const SFX_3D_POOL_SIZE: int = 10

var _sfx_cache: Dictionary = {}
var _music_players: Array[AudioStreamPlayer] = []
var _music_active_index: int = -1
var _music_track: String = ""
var _music_tween: Tween
var _ambient_player: AudioStreamPlayer
var _ambient_tween: Tween
var _ambient_track: String = ""
var _pool: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_cursor: int = 0
var _pool_3d_cursor: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	for i in 2:
		var player := AudioStreamPlayer.new()
		player.name = "MusicPlayer%d" % i
		player.bus = &"Music"
		player.volume_db = -80.0
		add_child(player)
		_music_players.append(player)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientPlayer"
	_ambient_player.bus = &"Ambient"
	_ambient_player.volume_db = -80.0
	add_child(_ambient_player)

	for i in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer%d" % i
		player.bus = &"SFX"
		add_child(player)
		_pool.append(player)

	for i in SFX_3D_POOL_SIZE:
		var player := AudioStreamPlayer3D.new()
		player.name = "Sfx3DPlayer%d" % i
		player.bus = &"SFX"
		player.max_distance = 32.0
		player.unit_size = 6.0
		player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(player)
		_pool_3d.append(player)

	# Every button gets a click and hover sound automatically.
	get_tree().node_added.connect(_on_node_added)


# =============================================================
# PUBLIC API
# =============================================================

func play_game_audio() -> void:
	play_music("game_theme")
	play_ambience("forest_ambience")


func play_menu_audio() -> void:
	play_music("menu_theme")
	play_ambience("forest_ambience")


func play_music(track_name: String, fade: float = 1.5) -> void:
	if track_name == _music_track:
		return

	var stream := _load_music_stream(MUSIC_DIR + track_name + ".ogg")
	if stream == null:
		return

	var previous := _music_active_index
	_music_active_index = (_music_active_index + 1) % _music_players.size()
	_music_track = track_name

	var player := _music_players[_music_active_index]
	player.stream = stream
	player.volume_db = -40.0
	player.play()

	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_property(player, "volume_db", 0.0, fade)
	if previous >= 0 and previous != _music_active_index:
		var old_player := _music_players[previous]
		var old_tween := create_tween()
		old_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		old_tween.tween_property(old_player, "volume_db", -50.0, fade)
		old_tween.tween_callback(old_player.stop)


func play_ambience(track_name: String, fade: float = 2.0) -> void:
	if track_name == _ambient_track:
		return

	var stream := _load_music_stream(AMBIENT_DIR + track_name + ".ogg")
	if stream == null:
		return

	_ambient_track = track_name
	_ambient_player.stream = stream
	_ambient_player.volume_db = -40.0
	_ambient_player.play()

	if _ambient_tween != null and _ambient_tween.is_valid():
		_ambient_tween.kill()
	_ambient_tween = create_tween()
	_ambient_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_ambient_tween.tween_property(_ambient_player, "volume_db", -6.0, fade)


func stop_ambience(fade: float = 1.5) -> void:
	if _ambient_player == null or not _ambient_player.playing:
		return
	_ambient_track = ""
	if _ambient_tween != null and _ambient_tween.is_valid():
		_ambient_tween.kill()
	_ambient_tween = create_tween()
	_ambient_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_ambient_tween.tween_property(_ambient_player, "volume_db", -50.0, fade)
	_ambient_tween.tween_callback(_ambient_player.stop)


func play_sfx(sfx_name: String, pitch_min: float = 1.0, pitch_max: float = 1.0, volume_db: float = 0.0) -> void:
	var stream := _pick_stream(sfx_name)
	if stream == null:
		return

	var player := _next_pool_player(_pool, _pool_cursor)
	_pool_cursor = (_pool_cursor + 1) % _pool.size()
	player.stream = stream
	player.pitch_scale = randf_range(pitch_min, pitch_max) if pitch_max > pitch_min else pitch_min
	player.volume_db = volume_db
	player.play()


func play_sfx_at(sfx_name: String, world_position: Vector3, pitch_min: float = 0.95, pitch_max: float = 1.05, volume_db: float = 0.0) -> void:
	var stream := _pick_stream(sfx_name)
	if stream == null:
		return

	var player := _next_pool_player(_pool_3d, _pool_3d_cursor)
	_pool_3d_cursor = (_pool_3d_cursor + 1) % _pool_3d.size()
	player.stream = stream
	player.global_position = world_position
	player.pitch_scale = randf_range(pitch_min, pitch_max) if pitch_max > pitch_min else pitch_min
	player.volume_db = volume_db
	player.play()


# =============================================================
# INTERNAL
# =============================================================

func _load_music_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	return stream


func _pick_stream(sfx_name: String) -> AudioStream:
	if _sfx_cache.has(sfx_name):
		var cached: Array = _sfx_cache[sfx_name]
		if cached.is_empty():
			return null
		return cached[randi() % cached.size()]

	var streams: Array = []
	if SFX_VARIANTS.has(sfx_name):
		for i in int(SFX_VARIANTS[sfx_name]):
			var path := "%s%s_%d.ogg" % [SFX_DIR, sfx_name, i + 1]
			if ResourceLoader.exists(path):
				streams.append(load(path))
	else:
		var path := "%s%s.ogg" % [SFX_DIR, sfx_name]
		if ResourceLoader.exists(path):
			streams.append(load(path))

	_sfx_cache[sfx_name] = streams
	if streams.is_empty():
		return null
	return streams[randi() % streams.size()]


func _next_pool_player(pool: Array, fallback_cursor: int) -> Node:
	for i in pool.size():
		var player = pool[(fallback_cursor + i) % pool.size()]
		if not player.playing:
			return player
	return pool[fallback_cursor % pool.size()]


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button := node as BaseButton
		if not button.pressed.is_connected(_on_button_pressed):
			button.pressed.connect(_on_button_pressed)
		if not button.mouse_entered.is_connected(_on_button_hover):
			button.mouse_entered.connect(_on_button_hover)


func _on_button_pressed() -> void:
	play_sfx("ui_click", 0.96, 1.04, -4.0)


func _on_button_hover() -> void:
	play_sfx("ui_hover", 0.96, 1.06, -14.0)
