extends Control
## Main menu controller for ParadieZ: Survival Instinct.
## Attach this script to the root Control node in MainMenu.tscn.

const GAME_SCENE_PATH: String = "res://main.tscn"
const SETTINGS_FILE: String = "user://paradiez_settings.cfg"

@onready var main_screen: Control = %MainScreen
@onready var play_screen: Control = %PlayScreen
@onready var settings_screen: Control = %SettingsScreen
@onready var screen_fade: ColorRect = %ScreenFade

@onready var btn_play: Button = %BtnPlay
@onready var btn_settings: Button = %BtnSettings
@onready var btn_quit: Button = %BtnQuit
@onready var btn_play_back: Button = %BtnPlayBack
@onready var btn_create: Button = %BtnCreate
@onready var btn_settings_back: Button = %BtnSettingsBack

@onready var player_name_edit: LineEdit = %PlayerNameEdit
@onready var skin_tone_option: OptionButton = %SkinToneOption
@onready var body_color_picker: ColorPickerButton = %BodyColorPicker
@onready var accent_color_picker: ColorPickerButton = %AccentColorPicker
@onready var visor_color_picker: ColorPickerButton = %VisorColorPicker
@onready var play_status: Label = %PlayStatus
@onready var preview_name: Label = %PreviewName
@onready var preview_head: ColorRect = %PreviewHead
@onready var preview_visor: ColorRect = %PreviewVisor
@onready var preview_body: ColorRect = %PreviewBody
@onready var preview_pack: ColorRect = %PreviewPack
@onready var preview_left_arm: ColorRect = %PreviewLeftArm
@onready var preview_right_arm: ColorRect = %PreviewRightArm
@onready var preview_left_leg: ColorRect = %PreviewLeftLeg
@onready var preview_right_leg: ColorRect = %PreviewRightLeg
@onready var preview_left_foot: ColorRect = %PreviewLeftFoot
@onready var preview_right_foot: ColorRect = %PreviewRightFoot

@onready var tab_gameplay: Button = %TabGameplay
@onready var tab_video: Button = %TabVideo
@onready var tab_audio: Button = %TabAudio
@onready var tab_controls: Button = %TabControls
@onready var panel_gameplay: Control = %PanelGameplay
@onready var panel_video: Control = %PanelVideo
@onready var panel_audio: Control = %PanelAudio
@onready var panel_controls: Control = %PanelControls

@onready var sensitivity_slider: HSlider = %SensitivitySlider
@onready var sensitivity_value: Label = %SensitivityValue
@onready var invert_y_check: CheckBox = %InvertYCheck
@onready var fullscreen_check: CheckBox = %FullscreenCheck
@onready var borderless_check: CheckBox = %BorderlessCheck
@onready var vsync_check: CheckBox = %VsyncCheck
@onready var resolution_option: OptionButton = %ResolutionOption
@onready var fps_limit_option: OptionButton = %FpsLimitOption
@onready var quality_option: OptionButton = %QualityOption
@onready var msaa_option: OptionButton = %MsaaOption
@onready var fxaa_check: CheckBox = %FxaaCheck
@onready var ssao_check: CheckBox = %SsaoCheck
@onready var shadow_option: OptionButton = %ShadowOption
@onready var render_scale_slider: HSlider = %RenderScaleSlider
@onready var render_scale_value: Label = %RenderScaleValue

@onready var master_slider: HSlider = %MasterSlider
@onready var master_value: Label = %MasterValue
@onready var music_slider: HSlider = %MusicSlider
@onready var music_value: Label = %MusicValue
@onready var sfx_slider: HSlider = %SfxSlider
@onready var sfx_value: Label = %SfxValue
@onready var ambient_slider: HSlider = %AmbientSlider
@onready var ambient_value: Label = %AmbientValue
@onready var controls_list: VBoxContainer = %ControlsList
@onready var settings_status: Label = %SettingsStatus
@onready var btn_reset: Button = %BtnReset
@onready var btn_apply: Button = %BtnApply
@onready var btn_save: Button = %BtnSave

var _config := ConfigFile.new()
var _btn_continue: Button = null
var _invert_y: bool = false
var _current_settings_tab: String = "gameplay"
var _settings_data: Dictionary = {}

const SKIN_TONES: Array[Color] = [
	Color(0.96, 0.76, 0.61),
	Color(0.78, 0.53, 0.37),
	Color(0.48, 0.30, 0.22),
	Color(0.25, 0.17, 0.14)
]
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(3840, 2160)
]
const FPS_LIMITS: Array[int] = [30, 60, 90, 120, 144, 165, 240, 360, 0]
const MSAA_VALUES: Array[int] = [0, 2, 4, 8]
const SHADOW_LABELS: Array[String] = ["Low", "Medium", "High", "Ultra"]

func _ready() -> void:
	_connect_menu_buttons()
	_setup_continue_button()
	_connect_character_controls()
	_connect_settings_controls()
	_setup_character_options()
	_setup_settings_options()
	_build_controls_list()
	_load_settings()
	_show_screen("main")
	_show_settings_tab("gameplay")
	_update_character_preview()
	_update_setting_labels()
	_apply_audio_settings()
	_apply_video_settings()

func _connect_menu_buttons() -> void:
	btn_play.pressed.connect(_on_play_pressed)
	btn_settings.pressed.connect(_on_settings_pressed)
	btn_quit.pressed.connect(_on_quit_pressed)
	btn_play_back.pressed.connect(_on_back_to_main_pressed)
	btn_create.pressed.connect(_on_enter_zone_pressed)
	btn_settings_back.pressed.connect(_on_back_to_main_pressed)

func _setup_continue_button() -> void:
	if _btn_continue != null:
		return
	_btn_continue = Button.new()
	_btn_continue.name = "BtnContinue"
	_btn_continue.text = "Continue"
	_btn_continue.theme_type_variation = btn_play.theme_type_variation
	_btn_continue.alignment = btn_play.alignment
	_btn_continue.size_flags_horizontal = btn_play.size_flags_horizontal
	_btn_continue.visible = SaveManager.has_save()

	var holder := btn_play.get_parent()
	holder.add_child(_btn_continue)
	holder.move_child(_btn_continue, btn_play.get_index() + 1)
	_btn_continue.pressed.connect(_on_continue_pressed)


func _connect_character_controls() -> void:
	player_name_edit.text_changed.connect(_on_character_changed)
	skin_tone_option.item_selected.connect(_on_skin_tone_selected)
	body_color_picker.color_changed.connect(_on_character_color_changed)
	accent_color_picker.color_changed.connect(_on_character_color_changed)
	visor_color_picker.color_changed.connect(_on_character_color_changed)

func _connect_settings_controls() -> void:
	tab_gameplay.pressed.connect(func(): _show_settings_tab("gameplay"))
	tab_video.pressed.connect(func(): _show_settings_tab("video"))
	tab_audio.pressed.connect(func(): _show_settings_tab("audio"))
	tab_controls.pressed.connect(func(): _show_settings_tab("controls"))

	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	invert_y_check.toggled.connect(func(value: bool): _invert_y = value; _mark_settings_changed())
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	borderless_check.toggled.connect(_on_borderless_toggled)
	vsync_check.toggled.connect(_on_vsync_toggled)
	resolution_option.item_selected.connect(_on_resolution_selected)
	fps_limit_option.item_selected.connect(_on_fps_limit_selected)
	quality_option.item_selected.connect(_on_quality_selected)
	msaa_option.item_selected.connect(_on_msaa_selected)
	fxaa_check.toggled.connect(_on_fxaa_toggled)
	ssao_check.toggled.connect(_on_ssao_toggled)
	shadow_option.item_selected.connect(_on_shadow_selected)
	render_scale_slider.value_changed.connect(_on_render_scale_changed)

	master_slider.value_changed.connect(_on_master_volume_changed)
	music_slider.value_changed.connect(_on_music_volume_changed)
	sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	ambient_slider.value_changed.connect(_on_ambient_volume_changed)

	btn_reset.pressed.connect(_on_reset_pressed)
	btn_apply.pressed.connect(_on_apply_pressed)
	btn_save.pressed.connect(_on_save_pressed)

func _setup_character_options() -> void:
	skin_tone_option.clear()
	var names: Array[String] = ["Light", "Tan", "Brown", "Dark"]
	for i in names.size():
		skin_tone_option.add_item(names[i], i)
	skin_tone_option.select(0)

func _setup_settings_options() -> void:
	resolution_option.clear()
	for resolution_size in RESOLUTIONS:
		resolution_option.add_item("%d x %d" % [resolution_size.x, resolution_size.y])
	fps_limit_option.clear()
	for limit in FPS_LIMITS:
		fps_limit_option.add_item("Unlimited" if limit == 0 else "%d FPS" % limit)
	quality_option.clear()
	for label in ["Low", "Medium", "High", "Ultra"]:
		quality_option.add_item(label)
	msaa_option.clear()
	for value in MSAA_VALUES:
		msaa_option.add_item("Disabled" if value == 0 else "MSAA x%d" % value)
	shadow_option.clear()
	for label in SHADOW_LABELS:
		shadow_option.add_item(label)

func _build_controls_list() -> void:
	for child in controls_list.get_children():
		child.queue_free()
	var bindings: Array[Array] = [
		["Move", "W / A / S / D"],
		["Look", "Mouse"],
		["Jump", "Space"],
		["Sprint", "Shift"],
		["Crouch", "Ctrl"],
		["Interact", "E"],
		["Inventory", "Tab"],
		["Pause", "Esc"]
	]
	for binding in bindings:
		var row := HBoxContainer.new()
		var action_label := Label.new()
		action_label.text = str(binding[0])
		action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key_label := Label.new()
		key_label.text = str(binding[1])
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key_label.add_theme_color_override("font_color", Color(0.806, 0.749, 0.653, 1))
		row.add_child(action_label)
		row.add_child(key_label)
		controls_list.add_child(row)

func _show_screen(screen_name: String) -> void:
	main_screen.visible = screen_name == "main"
	play_screen.visible = screen_name == "play"
	settings_screen.visible = screen_name == "settings"
	play_status.text = ""
	if _btn_continue != null:
		_btn_continue.visible = SaveManager.has_save()


func _on_continue_pressed() -> void:
	if not ResourceLoader.exists(GAME_SCENE_PATH):
		play_status.text = "Game scene not found: " + GAME_SCENE_PATH
		return
	if not SaveManager.has_save():
		_btn_continue.visible = false
		return
	SaveManager.pending_load = true
	_save_settings()
	_transition_to_game()

func _on_play_pressed() -> void:
	_show_screen("play")
	player_name_edit.grab_focus()

func _on_settings_pressed() -> void:
	_show_screen("settings")

func _on_quit_pressed() -> void:
	get_tree().quit()

func _on_back_to_main_pressed() -> void:
	_show_screen("main")

func _on_enter_zone_pressed() -> void:
	var survivor_name := player_name_edit.text.strip_edges()
	if survivor_name.is_empty():
		play_status.text = "Please enter a survivor name."
		player_name_edit.grab_focus()
		return
	if not ResourceLoader.exists(GAME_SCENE_PATH):
		play_status.text = "Game scene not found: " + GAME_SCENE_PATH
		push_error("Main menu: game scene does not exist: " + GAME_SCENE_PATH)
		return

	# Keep character creation data available to the next scene.
	var character_data := {
		"name": survivor_name,
		"skin_tone": skin_tone_option.selected,
		"body_color": body_color_picker.color,
		"gear_color": accent_color_picker.color,
		"visor_color": visor_color_picker.color
	}
	get_tree().set_meta("paradiez_character", character_data)
	SaveManager.pending_load = false
	SaveManager.delete_save()
	_save_settings()
	_transition_to_game()

func _transition_to_game() -> void:
	screen_fade.visible = true
	screen_fade.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(screen_fade, "modulate:a", 1.0, 0.35)
	tween.tween_callback(func() -> void:
		var error := get_tree().change_scene_to_file(GAME_SCENE_PATH)
		if error != OK:
			push_error("Could not load game scene. Error code: %s" % error)
			screen_fade.visible = false
			play_status.text = "Could not load the game scene."
	)

func _on_character_changed(_new_text: String) -> void:
	_update_character_preview()

func _on_skin_tone_selected(index: int) -> void:
	if index >= 0 and index < SKIN_TONES.size():
		preview_head.color = SKIN_TONES[index]

func _on_character_color_changed(_color: Color) -> void:
	_update_character_preview()

func _update_character_preview() -> void:
	var display_name := player_name_edit.text.strip_edges()
	preview_name.text = display_name if not display_name.is_empty() else "Survivor"
	if skin_tone_option.selected >= 0 and skin_tone_option.selected < SKIN_TONES.size():
		preview_head.color = SKIN_TONES[skin_tone_option.selected]
	preview_body.color = body_color_picker.color
	preview_left_arm.color = body_color_picker.color
	preview_right_arm.color = body_color_picker.color
	preview_left_leg.color = body_color_picker.color.darkened(0.10)
	preview_right_leg.color = body_color_picker.color.darkened(0.10)
	preview_pack.color = accent_color_picker.color
	preview_left_foot.color = accent_color_picker.color.darkened(0.25)
	preview_right_foot.color = accent_color_picker.color.darkened(0.25)
	preview_visor.color = visor_color_picker.color

func _show_settings_tab(tab_name: String) -> void:
	_current_settings_tab = tab_name
	panel_gameplay.visible = tab_name == "gameplay"
	panel_video.visible = tab_name == "video"
	panel_audio.visible = tab_name == "audio"
	panel_controls.visible = tab_name == "controls"
	var active_color := Color(0.922, 0.874, 0.796, 1)
	var inactive_color := Color(0.66, 0.567, 0.702, 1)
	tab_gameplay.add_theme_color_override("font_color", active_color if tab_name == "gameplay" else inactive_color)
	tab_video.add_theme_color_override("font_color", active_color if tab_name == "video" else inactive_color)
	tab_audio.add_theme_color_override("font_color", active_color if tab_name == "audio" else inactive_color)
	tab_controls.add_theme_color_override("font_color", active_color if tab_name == "controls" else inactive_color)

func _load_settings() -> void:
	var err := _config.load(SETTINGS_FILE)
	if err != OK:
		_set_default_settings()
		return
	sensitivity_slider.set_value_no_signal(float(_config.get_value("gameplay", "sensitivity", 0.003)))
	_invert_y = bool(_config.get_value("gameplay", "invert_y", false))
	invert_y_check.set_pressed_no_signal(_invert_y)

	fullscreen_check.set_pressed_no_signal(bool(_config.get_value("video", "fullscreen", false)))
	borderless_check.set_pressed_no_signal(bool(_config.get_value("video", "borderless", false)))
	vsync_check.set_pressed_no_signal(bool(_config.get_value("video", "vsync", true)))
	_select_option_by_value(resolution_option, RESOLUTIONS, _config.get_value("video", "resolution", Vector2i(1920, 1080)))
	_select_option_by_value(fps_limit_option, FPS_LIMITS, int(_config.get_value("video", "fps_limit", 144)))
	quality_option.select(clampi(int(_config.get_value("video", "quality", 2)), 0, 3))
	_select_option_by_value(msaa_option, MSAA_VALUES, int(_config.get_value("video", "msaa", 4)))
	fxaa_check.set_pressed_no_signal(bool(_config.get_value("video", "fxaa", true)))
	ssao_check.set_pressed_no_signal(bool(_config.get_value("video", "ssao", true)))
	shadow_option.select(clampi(int(_config.get_value("video", "shadow", 2)), 0, 3))
	render_scale_slider.set_value_no_signal(float(_config.get_value("video", "render_scale", 1.0)))

	master_slider.set_value_no_signal(float(_config.get_value("audio", "master", 1.0)))
	music_slider.set_value_no_signal(float(_config.get_value("audio", "music", 0.8)))
	sfx_slider.set_value_no_signal(float(_config.get_value("audio", "sfx", 0.8)))
	ambient_slider.set_value_no_signal(float(_config.get_value("audio", "ambient", 0.8)))

func _set_default_settings() -> void:
	sensitivity_slider.set_value_no_signal(0.003)
	_invert_y = false
	invert_y_check.set_pressed_no_signal(false)
	fullscreen_check.set_pressed_no_signal(false)
	borderless_check.set_pressed_no_signal(false)
	vsync_check.set_pressed_no_signal(true)
	_select_option_by_value(resolution_option, RESOLUTIONS, Vector2i(1920, 1080))
	_select_option_by_value(fps_limit_option, FPS_LIMITS, 144)
	quality_option.select(2)
	_select_option_by_value(msaa_option, MSAA_VALUES, 4)
	fxaa_check.set_pressed_no_signal(true)
	ssao_check.set_pressed_no_signal(true)
	shadow_option.select(2)
	render_scale_slider.set_value_no_signal(1.0)
	master_slider.set_value_no_signal(1.0)
	music_slider.set_value_no_signal(0.8)
	sfx_slider.set_value_no_signal(0.8)
	ambient_slider.set_value_no_signal(0.8)

func _select_option_by_value(option: OptionButton, values: Array, target: Variant) -> void:
	for i in values.size():
		if values[i] == target:
			option.select(i)
			return
	option.select(0)

func _save_settings() -> void:
	_config.set_value("gameplay", "sensitivity", sensitivity_slider.value)
	_config.set_value("gameplay", "invert_y", _invert_y)
	_config.set_value("video", "fullscreen", fullscreen_check.button_pressed)
	_config.set_value("video", "borderless", borderless_check.button_pressed)
	_config.set_value("video", "vsync", vsync_check.button_pressed)
	_config.set_value("video", "resolution", RESOLUTIONS[resolution_option.selected])
	_config.set_value("video", "fps_limit", FPS_LIMITS[fps_limit_option.selected])
	_config.set_value("video", "quality", quality_option.selected)
	_config.set_value("video", "msaa", MSAA_VALUES[msaa_option.selected])
	_config.set_value("video", "fxaa", fxaa_check.button_pressed)
	_config.set_value("video", "ssao", ssao_check.button_pressed)
	_config.set_value("video", "shadow", shadow_option.selected)
	_config.set_value("video", "render_scale", render_scale_slider.value)
	_config.set_value("audio", "master", master_slider.value)
	_config.set_value("audio", "music", music_slider.value)
	_config.set_value("audio", "sfx", sfx_slider.value)
	_config.set_value("audio", "ambient", ambient_slider.value)
	var err := _config.save(SETTINGS_FILE)
	if err != OK:
		push_error("Could not save settings. Error code: %s" % err)

func _on_save_pressed() -> void:
	_apply_video_settings()
	_apply_audio_settings()
	_save_settings()
	settings_status.text = "Settings saved."

func _on_apply_pressed() -> void:
	_apply_video_settings()
	_apply_audio_settings()
	settings_status.text = "Settings applied. Save to keep them."

func _on_reset_pressed() -> void:
	_set_default_settings()
	_update_setting_labels()
	_apply_video_settings()
	_apply_audio_settings()
	settings_status.text = "Defaults restored. Press Save to keep them."

func _mark_settings_changed() -> void:
	settings_status.text = "Unsaved changes"

func _update_setting_labels() -> void:
	sensitivity_value.text = "%.4f" % sensitivity_slider.value
	render_scale_value.text = "%d%%" % roundi(render_scale_slider.value * 100.0)
	master_value.text = "%d%%" % roundi(master_slider.value * 100.0)
	music_value.text = "%d%%" % roundi(music_slider.value * 100.0)
	sfx_value.text = "%d%%" % roundi(sfx_slider.value * 100.0)
	ambient_value.text = "%d%%" % roundi(ambient_slider.value * 100.0)

func _on_sensitivity_changed(value: float) -> void:
	sensitivity_value.text = "%.4f" % value
	_mark_settings_changed()

func _on_render_scale_changed(value: float) -> void:
	render_scale_value.text = "%d%%" % roundi(value * 100.0)
	_mark_settings_changed()

func _on_master_volume_changed(value: float) -> void:
	master_value.text = "%d%%" % roundi(value * 100.0)
	_apply_bus_volume("Master", value)
	_mark_settings_changed()

func _on_music_volume_changed(value: float) -> void:
	music_value.text = "%d%%" % roundi(value * 100.0)
	_apply_bus_volume("Music", value)
	_mark_settings_changed()

func _on_sfx_volume_changed(value: float) -> void:
	sfx_value.text = "%d%%" % roundi(value * 100.0)
	_apply_bus_volume("SFX", value)
	_mark_settings_changed()

func _on_ambient_volume_changed(value: float) -> void:
	ambient_value.text = "%d%%" % roundi(value * 100.0)
	_apply_bus_volume("Ambient", value)
	_mark_settings_changed()

func _apply_bus_volume(bus_name: String, linear_value: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		return
	AudioServer.set_bus_mute(bus_index, linear_value <= 0.001)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(linear_value, 0.001)))

func _apply_audio_settings() -> void:
	_apply_bus_volume("Master", master_slider.value)
	_apply_bus_volume("Music", music_slider.value)
	_apply_bus_volume("SFX", sfx_slider.value)
	_apply_bus_volume("Ambient", ambient_slider.value)

func _on_fullscreen_toggled(enabled: bool) -> void:
	if enabled:
		borderless_check.set_pressed_no_signal(false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	_mark_settings_changed()

func _on_borderless_toggled(enabled: bool) -> void:
	if enabled:
		fullscreen_check.set_pressed_no_signal(false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	else:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	_mark_settings_changed()

func _on_vsync_toggled(enabled: bool) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED)
	_mark_settings_changed()

func _on_resolution_selected(index: int) -> void:
	if index >= 0 and index < RESOLUTIONS.size():
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_size(RESOLUTIONS[index])
	_mark_settings_changed()

func _on_fps_limit_selected(index: int) -> void:
	if index >= 0 and index < FPS_LIMITS.size():
		Engine.max_fps = FPS_LIMITS[index]
	_mark_settings_changed()

func _on_quality_selected(_index: int) -> void:
	# Project-wide rendering quality is intentionally not forced here.
	# Use this selection as a preset hook when the project's renderer settings are finalized.
	_mark_settings_changed()

func _on_msaa_selected(index: int) -> void:
	var values := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
	get_viewport().msaa_3d = values[clampi(index, 0, values.size() - 1)]
	_mark_settings_changed()

func _on_fxaa_toggled(enabled: bool) -> void:
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if enabled else Viewport.SCREEN_SPACE_AA_DISABLED
	_mark_settings_changed()

func _on_ssao_toggled(enabled: bool) -> void:
	# SSAO is controlled by the active WorldEnvironment; this checkbox is a saved preference hook.
	_settings_data["ssao"] = enabled
	_mark_settings_changed()

func _on_shadow_selected(_index: int) -> void:
	# Shadow quality is a saved preset hook; apply project-specific shadow settings here.
	_mark_settings_changed()

func _apply_video_settings() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_check.button_pressed else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = FPS_LIMITS[clampi(fps_limit_option.selected, 0, FPS_LIMITS.size() - 1)]
	if fullscreen_check.button_pressed:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif borderless_check.button_pressed:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	else:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(RESOLUTIONS[clampi(resolution_option.selected, 0, RESOLUTIONS.size() - 1)])
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][clampi(msaa_option.selected, 0, 3)]
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if fxaa_check.button_pressed else Viewport.SCREEN_SPACE_AA_DISABLED

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if settings_screen.visible or play_screen.visible:
			_show_screen("main")
			get_viewport().set_input_as_handled()

func get_mouse_sensitivity() -> float:
	return sensitivity_slider.value

func is_mouse_y_inverted() -> bool:
	return _invert_y
