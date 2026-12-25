extends Node

const CONFIG_PATH := "user://settings.cfg"

# Gameplay
var mouse_sensitivity: float = 0.003
var invert_y: bool = false
var mouse_smoothing_enabled: bool = false
var mouse_smoothness: float = 0.5

# Video
var fullscreen: bool = false
var borderless: bool = false
var vsync: bool = true
var resolution_index: int = 1
var fps_limit_index: int = 0
var render_scale: float = 1.0
var overall_quality: int = 2
var msaa_index: int = 1
var fxaa_enabled: bool = false
var ssao_enabled: bool = true
var shadow_quality: int = 2

# Audio
var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 0.8
var ambient_volume: float = 0.8

# Player customization
var player_name: String = "Survivor"
var body_color: Color = Color(0.2, 0.36, 0.52, 1.0)
var accent_color: Color = Color(0.18, 0.2, 0.24, 1.0)
var visor_color: Color = Color(0.08, 0.1, 0.14, 1.0)
var skin_tone_index: int = 1

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]

const FPS_LIMITS: Array[int] = [0, 30, 60, 120, 144]
const FPS_LIMIT_LABELS: Array[String] = ["Unlimited", "30", "60", "120", "144"]
const QUALITY_LABELS: Array[String] = ["Low", "Medium", "High", "Ultra"]
const SHADOW_LABELS: Array[String] = ["Low", "Medium", "High"]
const MSAA_LABELS: Array[String] = ["Off", "2x", "4x", "8x"]
const MSAA_VALUES: Array[int] = [
	Viewport.MSAA_DISABLED,
	Viewport.MSAA_2X,
	Viewport.MSAA_4X,
	Viewport.MSAA_8X,
]
const SKIN_TONES: Array[Color] = [
	Color(0.94, 0.82, 0.72, 1.0),
	Color(0.86, 0.72, 0.62, 1.0),
	Color(0.72, 0.58, 0.46, 1.0),
	Color(0.56, 0.42, 0.32, 1.0),
	Color(0.38, 0.28, 0.22, 1.0),
]
const SKIN_TONE_LABELS: Array[String] = ["Pale", "Light", "Medium", "Tan", "Deep"]

const SETTING_KEYS: Array[String] = [
	"mouse_sensitivity", "invert_y", "mouse_smoothing_enabled", "mouse_smoothness",
	"fullscreen", "borderless", "vsync", "resolution_index", "fps_limit_index",
	"render_scale", "overall_quality", "msaa_index", "fxaa_enabled", "ssao_enabled", "shadow_quality",
	"master_volume", "music_volume", "sfx_volume", "ambient_volume",
]

const CONTROLS: Array = [
	["Move", "W / A / S / D"],
	["Look", "Mouse"],
	["Jump", "Space"],
	["Sprint", "Shift"],
	["Crouch", "Ctrl"],
	["Interact", "E"],
	["Inventory", "Tab"],
	["Pause", "Esc"],
]


func _ready() -> void:
	load_settings()
	apply_all()
	get_tree().scene_changed.connect(_apply_environment)


func reset_to_defaults() -> void:
	var defaults: Node = get_script().new()
	for key in SETTING_KEYS:
		set(key, defaults.get(key))
	defaults.free()


func _to_color(value: Variant, fallback: Color) -> Color:
	if value is Color:
		return value
	return fallback


func get_skin_color() -> Color:
	return SKIN_TONES[clampi(skin_tone_index, 0, SKIN_TONES.size() - 1)]


func get_resolution_label(index: int) -> String:
	var idx := clampi(index, 0, RESOLUTIONS.size() - 1)
	var res := RESOLUTIONS[idx]
	return "%d x %d" % [res.x, res.y]


func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(CONFIG_PATH)
	if err != OK:
		var mode := DisplayServer.window_get_mode()
		fullscreen = mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		borderless = mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		return

	mouse_sensitivity = float(cfg.get_value("gameplay", "mouse_sensitivity", mouse_sensitivity))
	invert_y = bool(cfg.get_value("gameplay", "invert_y", invert_y))
	mouse_smoothing_enabled = bool(cfg.get_value("gameplay", "mouse_smoothing_enabled", mouse_smoothing_enabled))
	mouse_smoothness = float(cfg.get_value("gameplay", "mouse_smoothness", mouse_smoothness))

	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	borderless = bool(cfg.get_value("video", "borderless", borderless))
	vsync = bool(cfg.get_value("video", "vsync", vsync))
	resolution_index = int(cfg.get_value("video", "resolution_index", resolution_index))
	fps_limit_index = int(cfg.get_value("video", "fps_limit_index", fps_limit_index))
	render_scale = float(cfg.get_value("video", "render_scale", render_scale))
	overall_quality = int(cfg.get_value("video", "overall_quality", overall_quality))
	msaa_index = int(cfg.get_value("video", "msaa_index", msaa_index))
	fxaa_enabled = bool(cfg.get_value("video", "fxaa_enabled", fxaa_enabled))
	ssao_enabled = bool(cfg.get_value("video", "ssao_enabled", ssao_enabled))
	shadow_quality = int(cfg.get_value("video", "shadow_quality", shadow_quality))

	master_volume = float(cfg.get_value("audio", "master_volume", master_volume))
	music_volume = float(cfg.get_value("audio", "music_volume", music_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", sfx_volume))
	ambient_volume = float(cfg.get_value("audio", "ambient_volume", ambient_volume))

	player_name = str(cfg.get_value("player", "player_name", player_name))
	body_color = _to_color(cfg.get_value("player", "body_color", body_color), body_color)
	accent_color = _to_color(cfg.get_value("player", "accent_color", accent_color), accent_color)
	visor_color = _to_color(cfg.get_value("player", "visor_color", visor_color), visor_color)
	skin_tone_index = int(cfg.get_value("player", "skin_tone_index", skin_tone_index))

	resolution_index = clampi(resolution_index, 0, RESOLUTIONS.size() - 1)
	fps_limit_index = clampi(fps_limit_index, 0, FPS_LIMITS.size() - 1)
	overall_quality = clampi(overall_quality, 0, QUALITY_LABELS.size() - 1)
	msaa_index = clampi(msaa_index, 0, MSAA_VALUES.size() - 1)
	shadow_quality = clampi(shadow_quality, 0, SHADOW_LABELS.size() - 1)
	skin_tone_index = clampi(skin_tone_index, 0, SKIN_TONES.size() - 1)
	render_scale = clampf(render_scale, 0.5, 1.0)
	mouse_sensitivity = clampf(mouse_sensitivity, 0.0001, 0.05)
	mouse_smoothness = clampf(mouse_smoothness, 0.0, 1.0)
	master_volume = clampf(master_volume, 0.0, 1.0)
	music_volume = clampf(music_volume, 0.0, 1.0)
	sfx_volume = clampf(sfx_volume, 0.0, 1.0)
	ambient_volume = clampf(ambient_volume, 0.0, 1.0)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("gameplay", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("gameplay", "invert_y", invert_y)
	cfg.set_value("gameplay", "mouse_smoothing_enabled", mouse_smoothing_enabled)
	cfg.set_value("gameplay", "mouse_smoothness", mouse_smoothness)

	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "borderless", borderless)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "resolution_index", resolution_index)
	cfg.set_value("video", "fps_limit_index", fps_limit_index)
	cfg.set_value("video", "render_scale", render_scale)
	cfg.set_value("video", "overall_quality", overall_quality)
	cfg.set_value("video", "msaa_index", msaa_index)
	cfg.set_value("video", "fxaa_enabled", fxaa_enabled)
	cfg.set_value("video", "ssao_enabled", ssao_enabled)
	cfg.set_value("video", "shadow_quality", shadow_quality)

	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "ambient_volume", ambient_volume)

	cfg.set_value("player", "player_name", player_name)
	cfg.set_value("player", "body_color", body_color)
	cfg.set_value("player", "accent_color", accent_color)
	cfg.set_value("player", "visor_color", visor_color)
	cfg.set_value("player", "skin_tone_index", skin_tone_index)
	cfg.save(CONFIG_PATH)


func apply_all() -> void:
	apply_video()
	apply_audio()


func apply_video() -> void:
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	elif borderless:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	var idx: int = clampi(resolution_index, 0, RESOLUTIONS.size() - 1)
	var screen := DisplayServer.window_get_current_screen()
	var screen_size := DisplayServer.screen_get_size(screen)
	var target_res := Vector2i(
		mini(RESOLUTIONS[idx].x, screen_size.x),
		mini(RESOLUTIONS[idx].y, screen_size.y)
	)
	DisplayServer.window_set_size(target_res)
	var centered_pos := DisplayServer.screen_get_position(screen) + Vector2i(
		int((screen_size.x - target_res.x) / 2.0),
		int((screen_size.y - target_res.y) / 2.0)
	)
	DisplayServer.window_set_position(centered_pos)

	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

	var fps_idx: int = clampi(fps_limit_index, 0, FPS_LIMITS.size() - 1)
	Engine.max_fps = FPS_LIMITS[fps_idx]

	_apply_viewport_quality()


func _apply_viewport_quality() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	viewport.scaling_3d_scale = clampf(render_scale, 0.5, 1.0)

	var msaa: int = MSAA_VALUES[clampi(msaa_index, 0, MSAA_VALUES.size() - 1)]
	viewport.msaa_3d = msaa as Viewport.MSAA

	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if fxaa_enabled else Viewport.SCREEN_SPACE_AA_DISABLED

	_apply_environment()

	match shadow_quality:
		0:
			viewport.positional_shadow_atlas_size = 1024
		1:
			viewport.positional_shadow_atlas_size = 2048
		2:
			viewport.positional_shadow_atlas_size = 4096
		_:
			viewport.positional_shadow_atlas_size = 2048


func _apply_environment() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var world := viewport.find_world_3d()
	if world and world.environment:
		world.environment.ssao_enabled = ssao_enabled


func apply_quality_preset(preset: int) -> void:
	overall_quality = clampi(preset, 0, QUALITY_LABELS.size() - 1)
	match overall_quality:
		0:
			render_scale = 0.75
			msaa_index = 0
			fxaa_enabled = true
			ssao_enabled = false
			shadow_quality = 0
		1:
			render_scale = 0.9
			msaa_index = 1
			fxaa_enabled = true
			ssao_enabled = true
			shadow_quality = 1
		2:
			render_scale = 1.0
			msaa_index = 1
			fxaa_enabled = false
			ssao_enabled = true
			shadow_quality = 2
		3:
			render_scale = 1.0
			msaa_index = 2
			fxaa_enabled = false
			ssao_enabled = true
			shadow_quality = 2
	_apply_viewport_quality()


func apply_quality() -> void:
	_apply_viewport_quality()


func apply_audio() -> void:
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("Music", music_volume)
	_set_bus_volume("SFX", sfx_volume)
	_set_bus_volume("Ambient", ambient_volume)


func _set_bus_volume(bus_name: String, linear: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		return
	AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(linear, 0.0, 1.0)))
	AudioServer.set_bus_mute(bus, linear <= 0.001)
