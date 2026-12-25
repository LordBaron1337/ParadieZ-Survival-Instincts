extends Control
## Main menu controller for ParadieZ: Survival Instinct.
## Attach this script to the root Control node in MainMenu.tscn.
## All settings live in the GameSettings autoload so the main menu and
## pause menu share the same values and the same config file.

const GAME_SCENE_PATH: String = "res://main.tscn"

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

var _btn_continue: Button = null
var _current_settings_tab: String = "gameplay"
var _net_address_edit: LineEdit
var _net_port_edit: LineEdit
var _btn_host: Button
var _btn_join: Button
var _btn_steam_host: Button
var _btn_steam_join: Button

# Gameplay controls added at runtime so both menus show the same options.
var _smoothing_check: CheckBox
var _smoothness_slider: HSlider
var _smoothness_value: Label


func _ready() -> void:
	_build_gameplay_extras()
	_connect_menu_buttons()
	_setup_continue_button()
	_connect_character_controls()
	_build_multiplayer_controls()
	_connect_network_signals()
	_connect_settings_controls()
	_setup_character_options()
	_setup_settings_options()
	_build_controls_list()
	_refresh_ui_from_settings()
	_show_screen("main")
	_show_settings_tab("gameplay")
	_update_character_preview()
	_update_setting_labels()
	GameSettings.apply_all()
	_start_menu_audio()


func _start_menu_audio() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_menu_audio")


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


func _build_gameplay_extras() -> void:
	var hint := panel_gameplay.get_node_or_null("GameplayHint")

	_smoothing_check = CheckBox.new()
	_smoothing_check.name = "SmoothingCheck"
	_smoothing_check.text = "Mouse smoothing"
	_smoothing_check.add_theme_color_override("font_color", Color(0.806, 0.749, 0.653, 1))
	panel_gameplay.add_child(_smoothing_check)
	if hint:
		panel_gameplay.move_child(_smoothing_check, hint.get_index())

	var row := HBoxContainer.new()
	row.name = "SmoothnessRow"
	row.add_theme_constant_override("separation", 16)
	panel_gameplay.add_child(row)
	if hint:
		panel_gameplay.move_child(row, hint.get_index())

	var label := Label.new()
	label.text = "Smoothing strength"
	label.custom_minimum_size = Vector2(240, 0)
	label.add_theme_color_override("font_color", Color(0.806, 0.749, 0.653, 1))
	row.add_child(label)

	_smoothness_slider = HSlider.new()
	_smoothness_slider.min_value = 0.0
	_smoothness_slider.max_value = 1.0
	_smoothness_slider.step = 0.01
	_smoothness_slider.custom_minimum_size = Vector2(340, 0)
	_smoothness_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_smoothness_slider)

	_smoothness_value = Label.new()
	_smoothness_value.custom_minimum_size = Vector2(80, 0)
	_smoothness_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_smoothness_value.add_theme_color_override("font_color", Color(0.66, 0.567, 0.702, 1))
	row.add_child(_smoothness_value)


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
	invert_y_check.toggled.connect(_on_invert_y_toggled)
	_smoothing_check.toggled.connect(_on_smoothing_toggled)
	_smoothness_slider.value_changed.connect(_on_smoothness_changed)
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
	for i in GameSettings.SKIN_TONE_LABELS.size():
		skin_tone_option.add_item(GameSettings.SKIN_TONE_LABELS[i], i)


func _setup_settings_options() -> void:
	resolution_option.clear()
	for resolution_size in GameSettings.RESOLUTIONS:
		resolution_option.add_item("%d x %d" % [resolution_size.x, resolution_size.y])
	fps_limit_option.clear()
	for i in GameSettings.FPS_LIMIT_LABELS.size():
		fps_limit_option.add_item(GameSettings.FPS_LIMIT_LABELS[i])
	quality_option.clear()
	for label in GameSettings.QUALITY_LABELS:
		quality_option.add_item(label)
	msaa_option.clear()
	for label in GameSettings.MSAA_LABELS:
		msaa_option.add_item("Disabled" if label == "Off" else "MSAA x%s" % label)
	shadow_option.clear()
	for label in GameSettings.SHADOW_LABELS:
		shadow_option.add_item(label)


func _build_controls_list() -> void:
	for child in controls_list.get_children():
		child.queue_free()
	for binding in GameSettings.CONTROLS:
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
	_sync_character_ui()
	_show_screen("play")
	player_name_edit.grab_focus()


func _on_settings_pressed() -> void:
	_refresh_ui_from_settings()
	_update_setting_labels()
	_show_screen("settings")


func _on_quit_pressed() -> void:
	GameSettings.save_settings()
	get_tree().quit()


func _on_back_to_main_pressed() -> void:
	if settings_screen.visible:
		_save_settings()
		GameSettings.apply_all()
	_show_screen("main")


func _on_enter_zone_pressed() -> void:
	if not _commit_character():
		return
	SaveManager.delete_save()
	NetworkManager.leave_game()
	_transition_to_game()


## Validate the form and store the character data for the next scene.
func _commit_character() -> bool:
	var survivor_name := player_name_edit.text.strip_edges()
	if survivor_name.is_empty():
		play_status.text = "Please enter a survivor name."
		player_name_edit.grab_focus()
		return false
	if not ResourceLoader.exists(GAME_SCENE_PATH):
		play_status.text = "Game scene not found: " + GAME_SCENE_PATH
		push_error("Main menu: game scene does not exist: " + GAME_SCENE_PATH)
		return false

	# Keep character creation data available to the next scene.
	var character_data := {
		"name": survivor_name,
		"skin_tone": skin_tone_option.selected,
		"body_color": body_color_picker.color,
		"gear_color": accent_color_picker.color,
		"visor_color": visor_color_picker.color
	}
	get_tree().set_meta("paradiez_character", character_data)
	GameSettings.player_name = survivor_name
	GameSettings.skin_tone_index = skin_tone_option.selected
	GameSettings.body_color = body_color_picker.color
	GameSettings.accent_color = accent_color_picker.color
	GameSettings.visor_color = visor_color_picker.color
	SaveManager.pending_load = false
	_save_settings()
	return true


# =============================================================
# MULTIPLAYER (LAN / online co-op)
# =============================================================

func _build_multiplayer_controls() -> void:
	var form := btn_create.get_parent().get_parent() as VBoxContainer
	if form == null:
		return

	var row := HBoxContainer.new()
	row.name = "MultiplayerRow"
	row.add_theme_constant_override("separation", 12)
	form.add_child(row)

	var spacer := form.get_node_or_null("Spacer")
	if spacer != null:
		form.move_child(row, spacer.get_index())

	var addr_label := Label.new()
	addr_label.text = "Host address"
	addr_label.custom_minimum_size = Vector2(160, 0)
	addr_label.add_theme_color_override("font_color", Color(0.726, 0.651, 0.772, 1))
	row.add_child(addr_label)

	_net_address_edit = LineEdit.new()
	_net_address_edit.name = "HostAddressEdit"
	_net_address_edit.text = "127.0.0.1"
	_net_address_edit.placeholder_text = "127.0.0.1"
	_net_address_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_net_address_edit)

	var port_label := Label.new()
	port_label.text = "Port"
	port_label.add_theme_color_override("font_color", Color(0.726, 0.651, 0.772, 1))
	row.add_child(port_label)

	_net_port_edit = LineEdit.new()
	_net_port_edit.name = "PortEdit"
	_net_port_edit.text = str(NetworkManager.DEFAULT_PORT)
	_net_port_edit.custom_minimum_size = Vector2(90, 0)
	_net_port_edit.max_length = 5
	row.add_child(_net_port_edit)

	var actions := btn_create.get_parent()
	_btn_host = Button.new()
	_btn_host.name = "BtnHost"
	_btn_host.custom_minimum_size = Vector2(120, 42)
	_btn_host.text = "Host Game"
	actions.add_child(_btn_host)
	_btn_host.pressed.connect(_on_host_pressed)

	_btn_join = Button.new()
	_btn_join.name = "BtnJoin"
	_btn_join.custom_minimum_size = Vector2(120, 42)
	_btn_join.text = "Join Game"
	actions.add_child(_btn_join)
	_btn_join.pressed.connect(_on_join_pressed)

	# Steam transport row (uses SteamMultiplayerPeer + Steam lobbies).
	var steam_row := HBoxContainer.new()
	steam_row.name = "SteamRow"
	steam_row.add_theme_constant_override("separation", 12)
	form.add_child(steam_row)
	if spacer != null:
		form.move_child(steam_row, spacer.get_index())

	_btn_steam_host = Button.new()
	_btn_steam_host.name = "BtnSteamHost"
	_btn_steam_host.custom_minimum_size = Vector2(170, 42)
	_btn_steam_host.text = "Host on Steam"
	_btn_steam_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	steam_row.add_child(_btn_steam_host)
	_btn_steam_host.pressed.connect(_on_steam_host_pressed)

	_btn_steam_join = Button.new()
	_btn_steam_join.name = "BtnSteamJoin"
	_btn_steam_join.custom_minimum_size = Vector2(170, 42)
	_btn_steam_join.text = "Join Steam Lobby"
	_btn_steam_join.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	steam_row.add_child(_btn_steam_join)
	_btn_steam_join.pressed.connect(_on_steam_join_pressed)


func _connect_network_signals() -> void:
	if not NetworkManager.connected_to_server.is_connected(_on_network_connected):
		NetworkManager.connected_to_server.connect(_on_network_connected)
	if not NetworkManager.connection_failed.is_connected(_on_network_failed):
		NetworkManager.connection_failed.connect(_on_network_failed)
	if not SteamManager.steam_host_ready.is_connected(_on_steam_host_ready):
		SteamManager.steam_host_ready.connect(_on_steam_host_ready)
	if not SteamManager.steam_join_ready.is_connected(_on_steam_join_ready):
		SteamManager.steam_join_ready.connect(_on_steam_join_ready)
	if not SteamManager.steam_error.is_connected(_on_steam_error):
		SteamManager.steam_error.connect(_on_steam_error)


func _on_host_pressed() -> void:
	play_status.text = ""
	if not _commit_character():
		return
	var port := _parse_network_port()
	if port <= 0:
		return
	var err := NetworkManager.host(port)
	if err != OK:
		play_status.text = "Could not host on port %d (error %d)." % [port, err]
		return
	SaveManager.delete_save()
	_transition_to_game()


func _on_join_pressed() -> void:
	play_status.text = ""
	if not _commit_character():
		return
	var port := _parse_network_port()
	if port <= 0:
		return
	var address := _net_address_edit.text.strip_edges()
	if address.is_empty():
		address = "127.0.0.1"
	SaveManager.delete_save()
	_set_network_buttons_enabled(false)
	play_status.text = "Connecting to %s:%d..." % [address, port]
	var err := NetworkManager.join(address, port)
	if err != OK:
		_set_network_buttons_enabled(true)
		play_status.text = "Could not start the connection (error %d)." % err


func _parse_network_port() -> int:
	var text := _net_port_edit.text.strip_edges()
	var port := int(text) if text.is_valid_int() else 0
	if port < 1 or port > 65535:
		play_status.text = "Enter a port between 1 and 65535."
		return 0
	return port


func _set_network_buttons_enabled(enabled: bool) -> void:
	if _btn_host != null:
		_btn_host.disabled = not enabled
	if _btn_join != null:
		_btn_join.disabled = not enabled
	if _btn_steam_host != null:
		_btn_steam_host.disabled = not enabled
	if _btn_steam_join != null:
		_btn_steam_join.disabled = not enabled


func _on_steam_host_pressed() -> void:
	play_status.text = ""
	if not _commit_character():
		return
	if not SteamManager.available:
		play_status.text = "Steam is not available in this build."
		return
	_set_network_buttons_enabled(false)
	play_status.text = "Creating Steam lobby..."
	if not SteamManager.host_lobby():
		_set_network_buttons_enabled(true)


func _on_steam_join_pressed() -> void:
	play_status.text = ""
	if not _commit_character():
		return
	if not SteamManager.available:
		play_status.text = "Steam is not available in this build."
		return
	_set_network_buttons_enabled(false)
	play_status.text = "Looking for a Steam lobby..."
	if not SteamManager.join_first_lobby():
		_set_network_buttons_enabled(true)


func _on_steam_host_ready(_lobby_id: int) -> void:
	_set_network_buttons_enabled(true)
	play_status.text = "Steam lobby ready."
	_transition_to_game()


func _on_steam_join_ready(_host_steam_id: int) -> void:
	play_status.text = "Connecting to Steam host..."


func _on_steam_error(reason: String) -> void:
	_set_network_buttons_enabled(true)
	play_status.text = reason


func _on_network_connected() -> void:
	_set_network_buttons_enabled(true)
	play_status.text = "Connected."
	_transition_to_game()



func _on_network_failed() -> void:
	_set_network_buttons_enabled(true)
	play_status.text = "Could not connect to the host."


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
	GameSettings.skin_tone_index = clampi(index, 0, GameSettings.SKIN_TONES.size() - 1)
	_update_character_preview()


func _on_character_color_changed(_color: Color) -> void:
	GameSettings.body_color = body_color_picker.color
	GameSettings.accent_color = accent_color_picker.color
	GameSettings.visor_color = visor_color_picker.color
	_update_character_preview()


func _update_character_preview() -> void:
	var display_name := player_name_edit.text.strip_edges()
	preview_name.text = display_name if not display_name.is_empty() else "Survivor"
	var skin_index := clampi(skin_tone_option.selected, 0, GameSettings.SKIN_TONES.size() - 1)
	preview_head.color = GameSettings.SKIN_TONES[skin_index]
	preview_body.color = body_color_picker.color
	preview_left_arm.color = body_color_picker.color
	preview_right_arm.color = body_color_picker.color
	preview_left_leg.color = body_color_picker.color.darkened(0.10)
	preview_right_leg.color = body_color_picker.color.darkened(0.10)
	preview_pack.color = accent_color_picker.color
	preview_left_foot.color = accent_color_picker.color.darkened(0.25)
	preview_right_foot.color = accent_color_picker.color.darkened(0.25)
	preview_visor.color = visor_color_picker.color


func _sync_character_ui() -> void:
	player_name_edit.text = GameSettings.player_name
	skin_tone_option.select(clampi(GameSettings.skin_tone_index, 0, GameSettings.SKIN_TONE_LABELS.size() - 1))
	body_color_picker.color = GameSettings.body_color
	accent_color_picker.color = GameSettings.accent_color
	visor_color_picker.color = GameSettings.visor_color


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


func _refresh_ui_from_settings() -> void:
	sensitivity_slider.set_value_no_signal(clampf(GameSettings.mouse_sensitivity, sensitivity_slider.min_value, sensitivity_slider.max_value))
	invert_y_check.set_pressed_no_signal(GameSettings.invert_y)
	_smoothing_check.set_pressed_no_signal(GameSettings.mouse_smoothing_enabled)
	_smoothness_slider.set_value_no_signal(GameSettings.mouse_smoothness)

	fullscreen_check.set_pressed_no_signal(GameSettings.fullscreen)
	borderless_check.set_pressed_no_signal(GameSettings.borderless)
	vsync_check.set_pressed_no_signal(GameSettings.vsync)
	resolution_option.select(clampi(GameSettings.resolution_index, 0, GameSettings.RESOLUTIONS.size() - 1))
	fps_limit_option.select(clampi(GameSettings.fps_limit_index, 0, GameSettings.FPS_LIMITS.size() - 1))
	quality_option.select(clampi(GameSettings.overall_quality, 0, GameSettings.QUALITY_LABELS.size() - 1))
	msaa_option.select(clampi(GameSettings.msaa_index, 0, GameSettings.MSAA_LABELS.size() - 1))
	fxaa_check.set_pressed_no_signal(GameSettings.fxaa_enabled)
	ssao_check.set_pressed_no_signal(GameSettings.ssao_enabled)
	shadow_option.select(clampi(GameSettings.shadow_quality, 0, GameSettings.SHADOW_LABELS.size() - 1))
	render_scale_slider.set_value_no_signal(GameSettings.render_scale)

	master_slider.set_value_no_signal(GameSettings.master_volume)
	music_slider.set_value_no_signal(GameSettings.music_volume)
	sfx_slider.set_value_no_signal(GameSettings.sfx_volume)
	ambient_slider.set_value_no_signal(GameSettings.ambient_volume)

	_sync_character_ui()


func _save_settings() -> void:
	GameSettings.mouse_sensitivity = sensitivity_slider.value
	GameSettings.invert_y = invert_y_check.button_pressed
	GameSettings.mouse_smoothing_enabled = _smoothing_check.button_pressed
	GameSettings.mouse_smoothness = _smoothness_slider.value

	GameSettings.fullscreen = fullscreen_check.button_pressed
	GameSettings.borderless = borderless_check.button_pressed
	GameSettings.vsync = vsync_check.button_pressed
	GameSettings.resolution_index = resolution_option.selected
	GameSettings.fps_limit_index = fps_limit_option.selected
	GameSettings.overall_quality = quality_option.selected
	GameSettings.msaa_index = msaa_option.selected
	GameSettings.fxaa_enabled = fxaa_check.button_pressed
	GameSettings.ssao_enabled = ssao_check.button_pressed
	GameSettings.shadow_quality = shadow_option.selected
	GameSettings.render_scale = render_scale_slider.value

	GameSettings.master_volume = master_slider.value
	GameSettings.music_volume = music_slider.value
	GameSettings.sfx_volume = sfx_slider.value
	GameSettings.ambient_volume = ambient_slider.value

	var survivor_name := player_name_edit.text.strip_edges()
	GameSettings.player_name = survivor_name if not survivor_name.is_empty() else "Survivor"
	GameSettings.skin_tone_index = skin_tone_option.selected
	GameSettings.body_color = body_color_picker.color
	GameSettings.accent_color = accent_color_picker.color
	GameSettings.visor_color = visor_color_picker.color
	GameSettings.save_settings()


func _on_save_pressed() -> void:
	_save_settings()
	GameSettings.apply_all()
	_update_setting_labels()
	_update_character_preview()
	settings_status.text = "Settings saved."


func _on_apply_pressed() -> void:
	_save_settings()
	GameSettings.apply_all()
	_update_setting_labels()
	settings_status.text = "Settings applied and saved."


func _on_reset_pressed() -> void:
	GameSettings.reset_to_defaults()
	GameSettings.apply_all()
	_refresh_ui_from_settings()
	_update_setting_labels()
	settings_status.text = "Defaults restored."


func _mark_settings_changed() -> void:
	settings_status.text = "Unsaved changes"


func _update_setting_labels() -> void:
	sensitivity_value.text = "%.4f" % sensitivity_slider.value
	_smoothness_value.text = "%d%%" % roundi(_smoothness_slider.value * 100.0)
	render_scale_value.text = "%d%%" % roundi(render_scale_slider.value * 100.0)
	master_value.text = "%d%%" % roundi(master_slider.value * 100.0)
	music_value.text = "%d%%" % roundi(music_slider.value * 100.0)
	sfx_value.text = "%d%%" % roundi(sfx_slider.value * 100.0)
	ambient_value.text = "%d%%" % roundi(ambient_slider.value * 100.0)


func _on_sensitivity_changed(value: float) -> void:
	GameSettings.mouse_sensitivity = value
	sensitivity_value.text = "%.4f" % value
	_mark_settings_changed()


func _on_invert_y_toggled(value: bool) -> void:
	GameSettings.invert_y = value
	_mark_settings_changed()


func _on_smoothing_toggled(value: bool) -> void:
	GameSettings.mouse_smoothing_enabled = value
	_mark_settings_changed()


func _on_smoothness_changed(value: float) -> void:
	GameSettings.mouse_smoothness = value
	_smoothness_value.text = "%d%%" % roundi(value * 100.0)
	_mark_settings_changed()


func _on_render_scale_changed(value: float) -> void:
	GameSettings.render_scale = value
	render_scale_value.text = "%d%%" % roundi(value * 100.0)
	GameSettings.apply_quality()
	_mark_settings_changed()


func _on_master_volume_changed(value: float) -> void:
	GameSettings.master_volume = value
	master_value.text = "%d%%" % roundi(value * 100.0)
	GameSettings.apply_audio()
	_mark_settings_changed()


func _on_music_volume_changed(value: float) -> void:
	GameSettings.music_volume = value
	music_value.text = "%d%%" % roundi(value * 100.0)
	GameSettings.apply_audio()
	_mark_settings_changed()


func _on_sfx_volume_changed(value: float) -> void:
	GameSettings.sfx_volume = value
	sfx_value.text = "%d%%" % roundi(value * 100.0)
	GameSettings.apply_audio()
	_mark_settings_changed()


func _on_ambient_volume_changed(value: float) -> void:
	GameSettings.ambient_volume = value
	ambient_value.text = "%d%%" % roundi(value * 100.0)
	GameSettings.apply_audio()
	_mark_settings_changed()


func _on_fullscreen_toggled(enabled: bool) -> void:
	GameSettings.fullscreen = enabled
	if enabled:
		GameSettings.borderless = false
		borderless_check.set_pressed_no_signal(false)
	GameSettings.apply_video()
	_mark_settings_changed()


func _on_borderless_toggled(enabled: bool) -> void:
	GameSettings.borderless = enabled
	if enabled:
		GameSettings.fullscreen = false
		fullscreen_check.set_pressed_no_signal(false)
	GameSettings.apply_video()
	_mark_settings_changed()


func _on_vsync_toggled(enabled: bool) -> void:
	GameSettings.vsync = enabled
	GameSettings.apply_video()
	_mark_settings_changed()


func _on_resolution_selected(index: int) -> void:
	GameSettings.resolution_index = clampi(index, 0, GameSettings.RESOLUTIONS.size() - 1)
	GameSettings.apply_video()
	_mark_settings_changed()


func _on_fps_limit_selected(index: int) -> void:
	GameSettings.fps_limit_index = clampi(index, 0, GameSettings.FPS_LIMITS.size() - 1)
	GameSettings.apply_video()
	_mark_settings_changed()


func _on_quality_selected(index: int) -> void:
	GameSettings.apply_quality_preset(index)
	_refresh_ui_from_settings()
	_update_setting_labels()
	_mark_settings_changed()


func _on_msaa_selected(index: int) -> void:
	GameSettings.msaa_index = clampi(index, 0, GameSettings.MSAA_LABELS.size() - 1)
	GameSettings.apply_quality()
	_mark_settings_changed()


func _on_fxaa_toggled(enabled: bool) -> void:
	GameSettings.fxaa_enabled = enabled
	GameSettings.apply_quality()
	_mark_settings_changed()


func _on_ssao_toggled(enabled: bool) -> void:
	GameSettings.ssao_enabled = enabled
	GameSettings.apply_quality()
	_mark_settings_changed()


func _on_shadow_selected(index: int) -> void:
	GameSettings.shadow_quality = clampi(index, 0, GameSettings.SHADOW_LABELS.size() - 1)
	GameSettings.apply_quality()
	_mark_settings_changed()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if settings_screen.visible or play_screen.visible:
			if settings_screen.visible:
				_save_settings()
				GameSettings.apply_all()
			_show_screen("main")
			get_viewport().set_input_as_handled()


func get_mouse_sensitivity() -> float:
	return GameSettings.mouse_sensitivity


func is_mouse_y_inverted() -> bool:
	return GameSettings.invert_y
