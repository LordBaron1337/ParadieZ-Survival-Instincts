extends Control

# -------------------------------------------------------------------
# PARADIEZ: SURVIVAL INSTINCT - Main Menu
# Cinematic menu with dedicated Play (character creation) and Settings screens.
# -------------------------------------------------------------------

const GAME_SCENE := "res://main.tscn"

# --- Screen references (assigned in _ready from scene tree) ---
@onready var background_root: Control = %BackgroundRoot
@onready var bg_fx_a: ColorRect = %BgFXA
@onready var bg_fx_b: ColorRect = %BgFXB
@onready var fog_layer: ColorRect = %FogLayer
@onready var vignette: ColorRect = %Vignette
@onready var particles_back: CPUParticles2D = %ParticlesBack
@onready var particles_front: CPUParticles2D = %ParticlesFront
@onready var screen_fade: ColorRect = %ScreenFade

@onready var main_screen: Control = %MainScreen
@onready var play_screen: Control = %PlayScreen
@onready var settings_screen: Control = %SettingsScreen

# Main nav
@onready var btn_play: Button = %BtnPlay
@onready var btn_settings: Button = %BtnSettings
@onready var btn_quit: Button = %BtnQuit
@onready var version_label: Label = %VersionLabel

# Play / character creation
@onready var btn_create: Button = %BtnCreate
@onready var btn_play_back: Button = %BtnPlayBack
@onready var player_name_edit: LineEdit = %PlayerNameEdit
@onready var body_color_picker: ColorPickerButton = %BodyColorPicker
@onready var accent_color_picker: ColorPickerButton = %AccentColorPicker
@onready var visor_color_picker: ColorPickerButton = %VisorColorPicker
@onready var skin_tone_option: OptionButton = %SkinToneOption
@onready var play_status: Label = %PlayStatus

# Preview
@onready var preview_name: Label = %PreviewName
@onready var preview_body: ColorRect = %PreviewBody
@onready var preview_head: ColorRect = %PreviewHead
@onready var preview_visor: ColorRect = %PreviewVisor
@onready var preview_pack: ColorRect = %PreviewPack
@onready var preview_left_arm: ColorRect = %PreviewLeftArm
@onready var preview_right_arm: ColorRect = %PreviewRightArm
@onready var preview_left_leg: ColorRect = %PreviewLeftLeg
@onready var preview_right_leg: ColorRect = %PreviewRightLeg
@onready var preview_left_foot: ColorRect = %PreviewLeftFoot
@onready var preview_right_foot: ColorRect = %PreviewRightFoot

# Settings
@onready var settings_tab_gameplay: Button = %TabGameplay
@onready var settings_tab_video: Button = %TabVideo
@onready var settings_tab_audio: Button = %TabAudio
@onready var settings_tab_controls: Button = %TabControls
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

@onready var btn_apply: Button = %BtnApply
@onready var btn_save: Button = %BtnSave
@onready var btn_reset: Button = %BtnReset
@onready var btn_settings_back: Button = %BtnSettingsBack
@onready var settings_status: Label = %SettingsStatus

# Controls panel (display only / rebind-lite)
@onready var controls_list: VBoxContainer = %ControlsList

var _current_screen: String = "main"
var _transitioning: bool = false
var _bg_time: float = 0.0
var _parallax_origin: Vector2 = Vector2.ZERO

const ACCENT := Color(0.651, 0.365, 0.227, 1.0) # rust #A65D3A
const TEXT_PRIMARY := Color(0.761, 0.722, 0.639, 1.0) # bone #C2B8A3
const TEXT_MUTED := Color(0.541, 0.604, 0.557, 1.0) # #8A9A8E

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_parallax_origin = background_root.position
	_setup_particles()
	_setup_options()
	_load_from_settings()
	_wire_signals()
	_refresh_preview()
	_show_screen("main", true)
	_play_intro()
	version_label.text = "Prototype build  ·  Godot 4.8"


func _process(delta: float) -> void:
	_bg_time += delta
	# Slow cinematic drift on the background layers.
	var drift_x := sin(_bg_time * 0.035) * 10.0
	var drift_y := cos(_bg_time * 0.025) * 6.0
	background_root.position = _parallax_origin + Vector2(drift_x, drift_y)

	# Subtle fog pulse
	if fog_layer:
		fog_layer.modulate.a = 0.22 + sin(_bg_time * 0.18) * 0.03

	# Gentle shimmer on FX layers
	if bg_fx_a:
		bg_fx_a.modulate.a = 0.55 + sin(_bg_time * 0.12) * 0.04
	if bg_fx_b:
		bg_fx_b.modulate.a = 0.35 + cos(_bg_time * 0.09 + 0.5) * 0.04


func _setup_particles() -> void:
	_configure_dust_particles(particles_back, 28, 18.0, 42.0, Color(0.75, 0.72, 0.64, 0.18), 0.6)
	_configure_dust_particles(particles_front, 16, 10.0, 26.0, Color(0.82, 0.76, 0.66, 0.12), 0.9)


func _configure_dust_particles(p: CPUParticles2D, amount: int, min_spd: float, max_spd: float, col: Color, scale_max: float) -> void:
	if p == null:
		return
	p.emitting = true
	p.amount = amount
	p.lifetime = 14.0
	p.preprocess = 8.0
	p.explosiveness = 0.0
	p.randomness = 0.4
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(960, 600)
	p.direction = Vector2(1.0, -0.15)
	p.spread = 18.0
	p.gravity = Vector2(0, -2)
	p.initial_velocity_min = min_spd
	p.initial_velocity_max = max_spd
	p.scale_amount_min = 0.3
	p.scale_amount_max = scale_max
	p.color = col


func _setup_options() -> void:
	# Resolutions
	resolution_option.clear()
	for i in range(GameSettings.RESOLUTIONS.size()):
		resolution_option.add_item(GameSettings.get_resolution_label(i), i)

	# FPS
	fps_limit_option.clear()
	for i in range(GameSettings.FPS_LIMIT_LABELS.size()):
		fps_limit_option.add_item(GameSettings.FPS_LIMIT_LABELS[i], i)

	# Quality
	quality_option.clear()
	for i in range(GameSettings.QUALITY_LABELS.size()):
		quality_option.add_item(GameSettings.QUALITY_LABELS[i], i)

	# MSAA
	msaa_option.clear()
	for i in range(GameSettings.MSAA_LABELS.size()):
		msaa_option.add_item(GameSettings.MSAA_LABELS[i], i)

	# Shadow quality
	shadow_option.clear()
	for i in range(GameSettings.SHADOW_LABELS.size()):
		shadow_option.add_item(GameSettings.SHADOW_LABELS[i], i)

	# Skin tones
	skin_tone_option.clear()
	for i in range(GameSettings.SKIN_TONE_LABELS.size()):
		skin_tone_option.add_item(GameSettings.SKIN_TONE_LABELS[i], i)

	_populate_controls_list()


func _populate_controls_list() -> void:
	for c in controls_list.get_children():
		c.queue_free()

	var actions := [
		["Move forward", "W"],
		["Move back", "S"],
		["Move left", "A"],
		["Move right", "D"],
		["Sprint", "Shift"],
		["Jump", "Space"],
		["Pause / release cursor", "Esc"],
	]
	for a in actions:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lbl := Label.new()
		lbl.text = a[0]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_color_override("font_color", TEXT_MUTED)
		var key := Label.new()
		key.text = a[1]
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key.custom_minimum_size = Vector2(120, 0)
		key.add_theme_color_override("font_color", TEXT_PRIMARY)
		row.add_child(lbl)
		row.add_child(key)
		controls_list.add_child(row)

	var note := Label.new()
	note.text = "Full key rebinding is not configured in this project yet."
	note.add_theme_color_override("font_color", Color(0.65, 0.52, 0.42, 1.0))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 13)
	controls_list.add_child(note)


func _wire_signals() -> void:
	btn_play.pressed.connect(_on_play_pressed)
	btn_settings.pressed.connect(_on_settings_pressed)
	btn_quit.pressed.connect(_on_quit_pressed)

	btn_create.pressed.connect(_on_create_pressed)
	btn_play_back.pressed.connect(func() -> void: _show_screen("main"))

	btn_apply.pressed.connect(_on_apply_pressed)
	btn_save.pressed.connect(_on_save_pressed)
	btn_reset.pressed.connect(_on_reset_pressed)
	btn_settings_back.pressed.connect(func() -> void: _show_screen("main"))

	settings_tab_gameplay.pressed.connect(func() -> void: _switch_settings_tab("gameplay"))
	settings_tab_video.pressed.connect(func() -> void: _switch_settings_tab("video"))
	settings_tab_audio.pressed.connect(func() -> void: _switch_settings_tab("audio"))
	settings_tab_controls.pressed.connect(func() -> void: _switch_settings_tab("controls"))

	# live labels
	sensitivity_slider.value_changed.connect(func(v: float) -> void: sensitivity_value.text = "%.3f" % v)
	master_slider.value_changed.connect(func(v: float) -> void: master_value.text = "%d%%" % int(v * 100.0))
	music_slider.value_changed.connect(func(v: float) -> void: music_value.text = "%d%%" % int(v * 100.0))
	sfx_slider.value_changed.connect(func(v: float) -> void: sfx_value.text = "%d%%" % int(v * 100.0))
	ambient_slider.value_changed.connect(func(v: float) -> void: ambient_value.text = "%d%%" % int(v * 100.0))
	render_scale_slider.value_changed.connect(func(v: float) -> void: render_scale_value.text = "%d%%" % int(v * 100.0))

	# Preview updates
	player_name_edit.text_changed.connect(func(_t: String) -> void: _refresh_preview())
	body_color_picker.color_changed.connect(func(_c: Color) -> void: _refresh_preview())
	accent_color_picker.color_changed.connect(func(_c: Color) -> void: _refresh_preview())
	visor_color_picker.color_changed.connect(func(_c: Color) -> void: _refresh_preview())
	skin_tone_option.item_selected.connect(func(_i: int) -> void: _refresh_preview())

	# Quality preset applies bundle
	quality_option.item_selected.connect(_on_quality_preset_selected)

	# Window mode mutual exclusion hints
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	borderless_check.toggled.connect(_on_borderless_toggled)

	# Hover sounds would go here if audio assets existed; we keep visual feedback only.


func _load_from_settings() -> void:
	player_name_edit.text = GameSettings.player_name
	sensitivity_slider.value = GameSettings.mouse_sensitivity
	sensitivity_value.text = "%.3f" % GameSettings.mouse_sensitivity
	invert_y_check.button_pressed = GameSettings.invert_y

	fullscreen_check.button_pressed = GameSettings.fullscreen
	borderless_check.button_pressed = GameSettings.borderless
	vsync_check.button_pressed = GameSettings.vsync
	resolution_option.select(clampi(GameSettings.resolution_index, 0, GameSettings.RESOLUTIONS.size() - 1))
	fps_limit_option.select(clampi(GameSettings.fps_limit_index, 0, GameSettings.FPS_LIMITS.size() - 1))
	quality_option.select(clampi(GameSettings.overall_quality, 0, GameSettings.QUALITY_LABELS.size() - 1))
	msaa_option.select(clampi(GameSettings.msaa_index, 0, GameSettings.MSAA_LABELS.size() - 1))
	fxaa_check.button_pressed = GameSettings.fxaa_enabled
	ssao_check.button_pressed = GameSettings.ssao_enabled
	shadow_option.select(clampi(GameSettings.shadow_quality, 0, GameSettings.SHADOW_LABELS.size() - 1))
	render_scale_slider.value = GameSettings.render_scale
	render_scale_value.text = "%d%%" % int(GameSettings.render_scale * 100.0)

	master_slider.value = GameSettings.master_volume
	music_slider.value = GameSettings.music_volume
	sfx_slider.value = GameSettings.sfx_volume
	ambient_slider.value = GameSettings.ambient_volume
	master_value.text = "%d%%" % int(GameSettings.master_volume * 100.0)
	music_value.text = "%d%%" % int(GameSettings.music_volume * 100.0)
	sfx_value.text = "%d%%" % int(GameSettings.sfx_volume * 100.0)
	ambient_value.text = "%d%%" % int(GameSettings.ambient_volume * 100.0)

	body_color_picker.color = GameSettings.body_color
	accent_color_picker.color = GameSettings.accent_color
	visor_color_picker.color = GameSettings.visor_color
	skin_tone_option.select(clampi(GameSettings.skin_tone_index, 0, GameSettings.SKIN_TONES.size() - 1))


func _collect_to_settings() -> void:
	GameSettings.player_name = player_name_edit.text.strip_edges()
	if GameSettings.player_name.is_empty():
		GameSettings.player_name = "Survivor"
	GameSettings.mouse_sensitivity = float(sensitivity_slider.value)
	GameSettings.invert_y = invert_y_check.button_pressed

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
	GameSettings.render_scale = float(render_scale_slider.value)

	GameSettings.master_volume = float(master_slider.value)
	GameSettings.music_volume = float(music_slider.value)
	GameSettings.sfx_volume = float(sfx_slider.value)
	GameSettings.ambient_volume = float(ambient_slider.value)

	GameSettings.body_color = body_color_picker.color
	GameSettings.accent_color = accent_color_picker.color
	GameSettings.visor_color = visor_color_picker.color
	GameSettings.skin_tone_index = skin_tone_option.selected


func _refresh_preview() -> void:
	var body: Color = body_color_picker.color
	var accent: Color = accent_color_picker.color
	var visor: Color = visor_color_picker.color
	var skin_idx: int = clampi(skin_tone_option.selected, 0, GameSettings.SKIN_TONES.size() - 1)
	var skin: Color = GameSettings.SKIN_TONES[skin_idx]
	var shoe := Color(0.12, 0.12, 0.13, 1.0)

	preview_body.color = body
	preview_head.color = skin
	preview_visor.color = visor
	preview_pack.color = accent
	preview_left_arm.color = body
	preview_right_arm.color = body
	preview_left_leg.color = body.darkened(0.12)
	preview_right_leg.color = body.darkened(0.12)
	preview_left_foot.color = shoe
	preview_right_foot.color = shoe

	var name_text := player_name_edit.text.strip_edges()
	preview_name.text = name_text if not name_text.is_empty() else "Survivor"


# --- Screen management ---

func _show_screen(screen_name: String, immediate: bool = false) -> void:
	if _transitioning and not immediate:
		return
	_current_screen = screen_name
	var screens := {
		"main": main_screen,
		"play": play_screen,
		"settings": settings_screen,
	}

	if immediate:
		for k in screens.keys():
			var c: Control = screens[k]
			c.visible = (k == screen_name)
			c.modulate.a = 1.0
			c.position.x = 0.0
		# Default settings tab
		if screen_name == "settings":
			_switch_settings_tab("gameplay")
		return

	_transitioning = true
	var out_tween := create_tween()
	out_tween.set_parallel(true)
	for k in screens.keys():
		var c: Control = screens[k]
		if c.visible and k != screen_name:
			out_tween.tween_property(c, "modulate:a", 0.0, 0.18)
	await out_tween.finished

	for k in screens.keys():
		var c: Control = screens[k]
		c.visible = (k == screen_name)
		if k == screen_name:
			c.modulate.a = 0.0
			c.position.x = 18.0

	if screen_name == "settings":
		_switch_settings_tab("gameplay")

	var in_tween := create_tween()
	in_tween.set_parallel(true)
	var target: Control = screens[screen_name]
	in_tween.tween_property(target, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	in_tween.tween_property(target, "position:x", 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await in_tween.finished
	_transitioning = false


func _play_intro() -> void:
	# Fade from black and slide in the main content.
	screen_fade.visible = true
	screen_fade.modulate.a = 1.0
	main_screen.modulate.a = 0.0
	main_screen.position = Vector2(-20, 0)

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(screen_fade, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(main_screen, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.15)
	t.tween_property(main_screen, "position:x", 0.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.15)
	await t.finished
	screen_fade.visible = false


# --- Settings tabs ---

func _switch_settings_tab(tab: String) -> void:
	panel_gameplay.visible = (tab == "gameplay")
	panel_video.visible = (tab == "video")
	panel_audio.visible = (tab == "audio")
	panel_controls.visible = (tab == "controls")

	_set_tab_active(settings_tab_gameplay, tab == "gameplay")
	_set_tab_active(settings_tab_video, tab == "video")
	_set_tab_active(settings_tab_audio, tab == "audio")
	_set_tab_active(settings_tab_controls, tab == "controls")
	settings_status.text = ""


func _set_tab_active(btn: Button, active: bool) -> void:
	if active:
		btn.add_theme_color_override("font_color", ACCENT)
		btn.add_theme_color_override("font_hover_color", ACCENT)
		btn.add_theme_color_override("font_pressed_color", ACCENT)
		btn.add_theme_color_override("font_focus_color", ACCENT)
	else:
		btn.add_theme_color_override("font_color", TEXT_MUTED)
		btn.add_theme_color_override("font_hover_color", TEXT_PRIMARY)
		btn.add_theme_color_override("font_pressed_color", ACCENT)
		btn.add_theme_color_override("font_focus_color", TEXT_PRIMARY)


# --- Actions ---

func _on_play_pressed() -> void:
	_refresh_preview()
	play_status.text = ""
	_show_screen("play")


func _on_settings_pressed() -> void:
	_load_from_settings()
	_show_screen("settings")


func _on_quit_pressed() -> void:
	# Quick fade out then quit.
	_transitioning = true
	screen_fade.visible = true
	screen_fade.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(screen_fade, "modulate:a", 1.0, 0.25)
	await t.finished
	get_tree().quit()


func _on_create_pressed() -> void:
	_collect_to_settings()
	GameSettings.apply_all()
	GameSettings.save_settings()
	# Fade to black and load game.
	_transitioning = true
	screen_fade.visible = true
	screen_fade.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(screen_fade, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await t.finished
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_apply_pressed() -> void:
	_collect_to_settings()
	GameSettings.apply_all()
	_refresh_preview()
	_set_settings_status("Settings applied.")


func _on_save_pressed() -> void:
	_collect_to_settings()
	GameSettings.apply_all()
	GameSettings.save_settings()
	_refresh_preview()
	_set_settings_status("Settings saved.")


func _on_reset_pressed() -> void:
	GameSettings.mouse_sensitivity = 0.003
	GameSettings.invert_y = false
	GameSettings.fullscreen = false
	GameSettings.borderless = false
	GameSettings.vsync = true
	GameSettings.resolution_index = 1
	GameSettings.fps_limit_index = 0
	GameSettings.render_scale = 1.0
	GameSettings.overall_quality = 2
	GameSettings.msaa_index = 1
	GameSettings.fxaa_enabled = false
	GameSettings.ssao_enabled = true
	GameSettings.shadow_quality = 2
	GameSettings.master_volume = 1.0
	GameSettings.music_volume = 0.8
	GameSettings.sfx_volume = 0.8
	GameSettings.ambient_volume = 0.8
	GameSettings.player_name = "Survivor"
	GameSettings.body_color = Color(0.2, 0.36, 0.52, 1.0)
	GameSettings.accent_color = Color(0.18, 0.2, 0.24, 1.0)
	GameSettings.visor_color = Color(0.08, 0.1, 0.14, 1.0)
	GameSettings.skin_tone_index = 1
	_load_from_settings()
	_refresh_preview()
	GameSettings.apply_all()
	_set_settings_status("Defaults restored. Save to keep them.")


func _on_quality_preset_selected(index: int) -> void:
	GameSettings.apply_quality_preset(index)
	# Reflect the preset values in the UI without triggering loops.
	msaa_option.select(clampi(GameSettings.msaa_index, 0, GameSettings.MSAA_LABELS.size() - 1))
	fxaa_check.button_pressed = GameSettings.fxaa_enabled
	ssao_check.button_pressed = GameSettings.ssao_enabled
	shadow_option.select(clampi(GameSettings.shadow_quality, 0, GameSettings.SHADOW_LABELS.size() - 1))
	render_scale_slider.value = GameSettings.render_scale
	render_scale_value.text = "%d%%" % int(GameSettings.render_scale * 100.0)


func _on_fullscreen_toggled(pressed: bool) -> void:
	if pressed:
		borderless_check.button_pressed = false


func _on_borderless_toggled(pressed: bool) -> void:
	if pressed:
		fullscreen_check.button_pressed = false


func _set_settings_status(msg: String) -> void:
	settings_status.text = msg


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _current_screen == "play" or _current_screen == "settings":
			_show_screen("main")
			get_viewport().set_input_as_handled()
