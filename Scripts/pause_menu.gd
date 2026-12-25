extends CanvasLayer

const MENU_SCENE := "res://Scenes/main_menu.tscn"

const COL_PANEL_BG := Color(0.055, 0.065, 0.055, 0.97)
const COL_PANEL_BORDER := Color(0.35, 0.32, 0.23, 0.95)
const COL_TEXT := Color(0.93, 0.90, 0.80)
const COL_TEXT_MUTED := Color(0.62, 0.64, 0.55)
const COL_ACCENT := Color(0.96, 0.55, 0.20)
const COL_MOSS := Color(0.45, 0.58, 0.38)

# Position of the campfire (screen fraction)
const FIRE_X := 0.60
const FIRE_Y := 0.84

@onready var root: Control = %Root
@onready var margin: MarginContainer = %Margin
@onready var subtitle: Label = %Subtitle
@onready var btn_resume: Button = %BtnResume
@onready var btn_menu: Button = %BtnMenu
@onready var btn_quit: Button = %BtnQuit

var btn_settings: Button
var btn_save: Button
var _status_label: Label
var _settings: Control
var _tabs: TabContainer
var _tween: Tween
var _refreshers: Array[Callable] = []
var _ui_theme: Theme
var _embers: Array[ColorRect] = []
var _additive: CanvasItemMaterial
var _trees: Array[Dictionary] = []
var _wind_time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.visible = false

	_additive = CanvasItemMaterial.new()
	_additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	btn_settings = get_node_or_null("%BtnSettings") as Button
	if btn_settings == null:
		btn_settings = btn_resume.duplicate(
			Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS
		) as Button
		btn_settings.unique_name_in_owner = false
		btn_settings.name = "BtnSettings"
		btn_settings.text = "SETTINGS"

		var holder := btn_resume.get_parent()
		holder.add_child(btn_settings)
		holder.move_child(btn_settings, btn_resume.get_index() + 1)

	btn_save = Button.new()
	btn_save.name = "BtnSave"
	btn_save.text = "SAVE GAME"
	btn_save.theme_type_variation = btn_resume.theme_type_variation
	btn_save.alignment = btn_resume.alignment
	btn_save.size_flags_horizontal = btn_resume.size_flags_horizontal
	var save_holder := btn_resume.get_parent()
	save_holder.add_child(btn_save)
	save_holder.move_child(btn_save, btn_resume.get_index() + 1)
	btn_save.pressed.connect(_on_save_pressed)

	_status_label = Label.new()
	_status_label.name = "SaveStatus"
	_status_label.text = ""
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", COL_MOSS)
	save_holder.add_child(_status_label)
	save_holder.move_child(_status_label, btn_save.get_index() + 1)

	_style_menu()
	_build_backdrop()

	# Menu always on top of the decorative backdrop
	margin.z_index = 10

	btn_resume.pressed.connect(close)
	btn_settings.pressed.connect(_open_settings)
	btn_menu.pressed.connect(_on_menu_pressed)
	btn_quit.pressed.connect(func() -> void:
		GameSettings.save_settings()
		get_tree().quit()
	)

	_clean_scene_overlays.call_deferred()


func _process(delta: float) -> void:
	if not root.visible:
		return

	# Wind: gusts that roll across the forest
	_wind_time += delta
	var gust := 0.65 + 0.35 * sin(_wind_time * 0.35) + 0.20 * sin(_wind_time * 0.9 + 1.3)

	for entry in _trees:
		var tree: Control = entry["node"]
		var phase: float = entry["phase"]
		var amp: float = entry["amp"]
		var speed: float = entry["speed"]

		var wave := sin(_wind_time * speed + phase)
		var flutter := sin(_wind_time * 2.3 + phase * 1.7) * 0.25
		tree.rotation = 0.012 * gust + (wave + flutter) * amp * gust


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _settings and _settings.visible:
			_close_settings()
		elif root.visible:
			close()
		else:
			open()

		get_viewport().set_input_as_handled()


func open() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_sfx", "inventory_open", 0.98, 1.02, -6.0)
	_save_game()
	if _status_label != null:
		_status_label.text = ""

	subtitle.text = "SAFE FOR NOW  •  %s" % str(GameSettings.player_name).to_upper()
	margin.visible = true

	if _settings:
		_settings.hide()

	root.visible = true
	root.modulate.a = 0.0

	_clean_scene_overlays.call_deferred()

	var slide := func(value: int) -> void:
		margin.add_theme_constant_override("margin_left", value)

	if _tween:
		_tween.kill()

	_tween = create_tween().set_parallel(true)
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(root, "modulate:a", 1.0, 0.35)
	_tween.tween_method(slide, 56, 88, 0.35)

	var buttons := _menu_buttons()
	for i in buttons.size():
		var button := buttons[i]
		button.modulate.a = 0.0
		_tween.tween_property(button, "modulate:a", 1.0, 0.25) \
			.set_delay(0.10 * float(i))

	btn_resume.grab_focus()


func close() -> void:
	if _tween:
		_tween.kill()

	if _settings:
		_settings.hide()

	GameSettings.save_settings()
	margin.visible = true
	root.visible = false

	for button in _menu_buttons():
		button.modulate.a = 1.0

	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_sfx", "inventory_close", 0.98, 1.02, -6.0)


func _on_menu_pressed() -> void:
	_save_game()
	GameSettings.save_settings()
	var network := get_node_or_null("/root/NetworkManager")
	if network != null:
		network.call("leave_game")
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_save_pressed() -> void:
	var saved := _save_game()
	if _status_label != null:
		_status_label.text = "Progress saved." if saved else "Nothing to save right now."


func _save_game() -> bool:
	var manager := get_node_or_null("/root/SaveManager")
	if manager == null:
		return false
	return bool(manager.call("save_game"))


# =============================================================
# MENU
# =============================================================

func _style_menu() -> void:
	_ui_theme = _build_theme()
	root.theme = _ui_theme

	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", COL_ACCENT)
	subtitle.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	subtitle.add_theme_constant_override("shadow_offset_y", 2)

	var title := get_node_or_null("%Title") as Label
	if title == null:
		title = root.find_child("Title", true, false) as Label

	if title:
		title.text = "SURVIVAL"
		title.add_theme_font_size_override("font_size", 48)
		title.add_theme_color_override("font_color", Color(0.96, 0.92, 0.76))
		title.add_theme_color_override("font_outline_color", Color(0.03, 0.035, 0.025, 0.95))
		title.add_theme_constant_override("outline_size", 7)
		title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		title.add_theme_constant_override("shadow_offset_x", 3)
		title.add_theme_constant_override("shadow_offset_y", 4)

	btn_resume.text = "RESUME"
	btn_settings.text = "SETTINGS"
	btn_menu.text = "MAIN MENU"
	btn_quit.text = "QUIT GAME"
	btn_resume.add_theme_font_size_override("font_size", 20)

	# Primary button gets a warm highlight
	btn_resume.add_theme_stylebox_override(
		"normal",
		_make_btn_box(
			Color(0.20, 0.12, 0.06, 0.90),
			Color(0.80, 0.45, 0.18, 0.95),
			Color(0, 0, 0, 0.5), 8.0
		)
	)

	var holder := btn_resume.get_parent()
	if holder is VBoxContainer:
		(holder as VBoxContainer).add_theme_constant_override("separation", 12)

	for button in _menu_buttons():
		button.custom_minimum_size = Vector2(290, 54)
		_wire_button_fx(button)


func _menu_buttons() -> Array[Button]:
	var buttons: Array[Button] = [
		btn_resume,
		btn_save,
		btn_settings,
		btn_menu,
		btn_quit
	]
	buttons.sort_custom(
		func(a: Node, b: Node) -> bool:
			return a.get_index() < b.get_index()
	)
	return buttons


func _wire_button_fx(button: Button) -> void:
	var idle_color: Color = COL_ACCENT if button == btn_resume else COL_MOSS

	# Small accent bar on the left edge of every button
	var bar := ColorRect.new()
	bar.name = "AccentBar"
	bar.color = idle_color
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(bar)
	bar.anchor_left = 0.0
	bar.anchor_right = 0.0
	bar.anchor_top = 0.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 0.0
	bar.offset_right = 4.0
	bar.offset_top = 9.0
	bar.offset_bottom = -9.0

	var hover := func(on: bool) -> void:
		var tween := create_tween().set_parallel(true)
		tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(bar, "offset_right", 10.0 if on else 4.0, 0.14)
		tween.tween_property(bar, "color", COL_ACCENT if on else idle_color, 0.14)
		tween.tween_property(
			button, "modulate",
			Color(1.12, 1.08, 0.94, 1.0) if on else Color.WHITE,
			0.14
		)

	button.mouse_entered.connect(hover.bind(true))
	button.mouse_exited.connect(hover.bind(false))
	button.focus_entered.connect(hover.bind(true))
	button.focus_exited.connect(hover.bind(false))


# Hides leftover lines and neutralizes dark panels from the scene
# that would otherwise cover the backdrop.
func _clean_scene_overlays() -> void:
	var backdrop := root.get_node_or_null("Backdrop")

	for node in root.find_children("*", "CanvasItem", true, false):
		if backdrop and (node == backdrop or backdrop.is_ancestor_of(node)):
			continue
		if node is Label or node is BaseButton:
			continue

		var holds_menu: bool = node.is_ancestor_of(btn_resume) or node.is_ancestor_of(subtitle)
		var s := Vector2.ZERO
		if node is Control:
			s = node.size

		var lname := String(node.name).to_lower()
		var named_like_line: bool = lname.contains("line") \
			or lname.contains("separator") \
			or lname.contains("divider")
		var thin_line_shape: bool = (s.x < 8.0 and s.y > 50.0) or (s.y < 8.0 and s.x > 50.0)

		if not holds_menu and (
			node is VSeparator or node is HSeparator or node is Line2D
			or named_like_line or thin_line_shape
		):
			node.hide()
			continue

		var is_big: bool = s.x > 200.0 and s.y > 200.0

		if node is ColorRect and is_big:
			(node as ColorRect).color = Color(0, 0, 0, 0)
		elif node is PanelContainer or node is Panel:
			node.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		elif node is TextureRect and is_big and not holds_menu:
			node.hide()


# =============================================================
# BACKDROP
# =============================================================

func _build_backdrop() -> void:
	if root.has_node("Backdrop"):
		return

	var backdrop := Control.new()
	backdrop.name = "Backdrop"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(backdrop)

	# Backdrop is drawn first; child order decides drawing order.
	root.move_child(backdrop, 0)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# --- Night sky (vertical gradient) ---
	var sky := TextureRect.new()
	sky.name = "NightSky"
	sky.texture = _make_sky_texture()
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(sky)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_add_stars(backdrop, 70)

	# --- Moon with animated light ---
	var moon_pos := Vector2(0.78, 0.19)
	var halo_outer := _add_circle(backdrop, "MoonHalo2", Color(0.60, 0.70, 0.75, 0.07), moon_pos, 300.0)
	var halo_inner := _add_circle(backdrop, "MoonHalo", Color(0.70, 0.78, 0.72, 0.13), moon_pos, 170.0)
	_add_moon_light(backdrop, moon_pos, 640.0)
	_add_moon(backdrop, moon_pos, 70.0)

	for halo in [halo_outer, halo_inner]:
		var t := randf_range(3.0, 4.5)
		var pulse := create_tween().set_loops()
		pulse.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pulse.tween_property(halo, "modulate:a", 0.60, t)
		pulse.tween_property(halo, "modulate:a", 1.0, t)

	# Dark clouds drifting past the moon
	_add_cloud(backdrop, "Cloud1", 0.12, 0.15, 75.0)
	_add_cloud(backdrop, "Cloud2", 0.22, 0.10, 110.0)

	# --- Forest layers (far -> near) ---
	_add_forest_layer(backdrop, "FarForest", 0.52, 0.20, Color(0.09, 0.18, 0.20, 1.0), 1)
	_add_forest_layer(backdrop, "MidForest", 0.64, 0.26, Color(0.05, 0.12, 0.12, 1.0), 2)
	_add_forest_layer(backdrop, "NearForest", 0.76, 0.34, Color(0.025, 0.060, 0.060, 1.0), 3)

	# --- Ground ---
	var ground := ColorRect.new()
	ground.name = "Ground"
	ground.color = Color(0.040, 0.050, 0.040, 1.0)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(ground)
	ground.anchor_left = 0.0
	ground.anchor_right = 1.0
	ground.anchor_top = 0.77
	ground.anchor_bottom = 1.0
	ground.offset_left = 0
	ground.offset_right = 0
	ground.offset_top = 0
	ground.offset_bottom = 0

	# --- Campfire ---
	_build_campfire(backdrop, FIRE_X, FIRE_Y)

	# --- Fire light (additive) ---
	var big_glow := _add_glow(
		backdrop, "FireGlowBig",
		Color(1.0, 0.42, 0.08, 0.42),
		Color(0.75, 0.22, 0.04, 0.16),
		Color(0.2, 0.05, 0.01, 0.0),
		Rect2(0.28, 0.40, 0.64, 0.80)
	)
	var small_glow := _add_glow(
		backdrop, "FireGlowCore",
		Color(1.0, 0.70, 0.28, 0.55),
		Color(1.0, 0.45, 0.10, 0.18),
		Color(0.5, 0.15, 0.02, 0.0),
		Rect2(0.50, 0.66, 0.20, 0.36)
	)

	for glow in [big_glow, small_glow]:
		var flicker := create_tween().set_loops()
		flicker.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		flicker.tween_property(glow, "modulate:a", 0.70, randf_range(0.25, 0.4))
		flicker.tween_property(glow, "modulate:a", 1.0, randf_range(0.35, 0.5))
		flicker.tween_property(glow, "modulate:a", 0.84, randf_range(0.2, 0.3))
		flicker.tween_property(glow, "modulate:a", 1.0, randf_range(0.4, 0.55))

	# --- Mist ---
	_add_mist(backdrop, "MistLow", Color(0.60, 0.70, 0.66, 0.11), 0.62, 0.92, 1.0)
	_add_mist(backdrop, "MistMid", Color(0.50, 0.62, 0.60, 0.075), 0.46, 0.74, 1.25)

	# --- Embers ---
	_create_embers(backdrop, 34)

	# --- Shade behind the menu so the buttons stay readable ---
	var shade := TextureRect.new()
	shade.name = "MenuShade"
	shade.texture = _make_menu_shade_texture()
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(shade)
	shade.anchor_left = 0.0
	shade.anchor_right = 0.55
	shade.anchor_top = 0.0
	shade.anchor_bottom = 1.0
	shade.offset_left = 0
	shade.offset_right = 0
	shade.offset_top = 0
	shade.offset_bottom = 0

	# --- Soft vignette ---
	var vignette := TextureRect.new()
	vignette.name = "Vignette"
	vignette.texture = _make_radial_texture(
		Color(0, 0, 0, 0.0),
		Color(0, 0, 0, 0.10),
		Color(0, 0, 0, 0.62)
	)
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Make sure the real menu elements sit above the backdrop.
	for button in _menu_buttons():
		if button.get_parent() == root:
			root.move_child(button, root.get_child_count() - 1)


func _add_glow(
	parent: Control,
	node_name: String,
	center: Color,
	middle: Color,
	edge: Color,
	rect: Rect2
) -> TextureRect:
	var glow := TextureRect.new()
	glow.name = node_name
	glow.texture = _make_radial_texture(center, middle, edge)
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.material = _additive
	parent.add_child(glow)
	glow.anchor_left = rect.position.x
	glow.anchor_top = rect.position.y
	glow.anchor_right = rect.position.x + rect.size.x
	glow.anchor_bottom = rect.position.y + rect.size.y
	glow.offset_left = 0
	glow.offset_top = 0
	glow.offset_right = 0
	glow.offset_bottom = 0
	return glow


func _add_stars(parent: Control, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7

	for i in count:
		var star := ColorRect.new()
		star.name = "Star%d" % i
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.color = Color(0.92, 0.95, 1.0, rng.randf_range(0.35, 0.95))
		parent.add_child(star)

		var s := rng.randf_range(1.5, 3.0)
		var x := rng.randf_range(0.01, 0.99)
		var y := rng.randf_range(0.02, 0.45)
		star.anchor_left = x
		star.anchor_right = x
		star.anchor_top = y
		star.anchor_bottom = y
		star.offset_left = 0
		star.offset_top = 0
		star.offset_right = s
		star.offset_bottom = s

		if i % 3 == 0:
			var t := rng.randf_range(1.2, 3.0)
			var twinkle := create_tween().set_loops()
			twinkle.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			twinkle.tween_property(star, "modulate:a", 0.25, t)
			twinkle.tween_property(star, "modulate:a", 1.0, t)


func _add_circle(
	parent: Control,
	node_name: String,
	color: Color,
	position: Vector2,
	size: float
) -> Control:
	var circle := ColorRect.new()
	circle.name = node_name
	circle.color = color
	circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(circle)

	circle.anchor_left = position.x
	circle.anchor_right = position.x
	circle.anchor_top = position.y
	circle.anchor_bottom = position.y
	circle.offset_left = -size * 0.5
	circle.offset_right = size * 0.5
	circle.offset_top = -size * 0.5
	circle.offset_bottom = size * 0.5

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float distance_from_center = length(p);
    float alpha = 1.0 - smoothstep(0.90, 1.0, distance_from_center);
    COLOR = vec4(COLOR.rgb, COLOR.a * alpha);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	circle.material = material

	return circle


func _add_moon(parent: Control, position: Vector2, size: float) -> void:
	var moon := ColorRect.new()
	moon.name = "Moon"
	moon.color = Color(0.96, 0.94, 0.80, 0.97)
	moon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(moon)

	moon.anchor_left = position.x
	moon.anchor_right = position.x
	moon.anchor_top = position.y
	moon.anchor_bottom = position.y
	moon.offset_left = -size * 0.5
	moon.offset_right = size * 0.5
	moon.offset_top = -size * 0.5
	moon.offset_bottom = size * 0.5

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float alpha = 1.0 - smoothstep(0.94, 1.0, d);

	// soft darker patches (lunar maria)
	float m = 0.0;
	m += smoothstep(0.35, 0.0, length(p - vec2(-0.25, -0.20))) * 0.18;
	m += smoothstep(0.28, 0.0, length(p - vec2(0.30, 0.15))) * 0.14;
	m += smoothstep(0.20, 0.0, length(p - vec2(-0.10, 0.45))) * 0.12;
	float shade = 1.0 - smoothstep(0.2, 1.0, d) * 0.15;

	COLOR = vec4(COLOR.rgb * (shade - m), COLOR.a * alpha);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	moon.material = material


func _add_moon_light(parent: Control, position: Vector2, size: float) -> void:
	var light := ColorRect.new()
	light.name = "MoonLight"
	light.color = Color(1, 1, 1, 1)
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(light)

	light.anchor_left = position.x
	light.anchor_right = position.x
	light.anchor_top = position.y
	light.anchor_bottom = position.y
	light.offset_left = -size * 0.5
	light.offset_right = size * 0.5
	light.offset_top = -size * 0.5
	light.offset_bottom = size * 0.5

	# Slowly rotating, pulsing light rays around the moon
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode blend_add;

uniform vec4 ray_color : source_color = vec4(0.72, 0.84, 0.92, 0.55);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = atan(p.y, p.x);

	float rays = 0.5 + 0.5 * sin(a * 9.0 + TIME * 0.16);
	rays *= 0.5 + 0.5 * sin(a * 5.0 - TIME * 0.11 + 1.7);
	rays *= 0.6 + 0.4 * sin(a * 14.0 + TIME * 0.27);
	rays = pow(rays, 1.8);

	float falloff = smoothstep(1.0, 0.08, d);
	float core = smoothstep(0.30, 0.0, d);
	float pulse = 0.82 + 0.18 * sin(TIME * 0.8) * sin(TIME * 0.37 + 1.0);

	float alpha = (rays * falloff * 0.50 + core * 0.45) * pulse;
	COLOR = vec4(ray_color.rgb, ray_color.a * alpha);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	light.material = material


func _add_cloud(
	parent: Control,
	cloud_name: String,
	top: float,
	height: float,
	duration: float
) -> void:
	var cloud := TextureRect.new()
	cloud.name = cloud_name
	cloud.texture = _make_radial_texture(
		Color(0.04, 0.07, 0.11, 0.50),
		Color(0.05, 0.08, 0.12, 0.20),
		Color(0.05, 0.08, 0.12, 0.0)
	)
	cloud.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cloud.stretch_mode = TextureRect.STRETCH_SCALE
	cloud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cloud)

	cloud.anchor_left = -0.35
	cloud.anchor_right = -0.05
	cloud.anchor_top = top
	cloud.anchor_bottom = top + height
	cloud.offset_left = 0
	cloud.offset_right = 0
	cloud.offset_top = 0
	cloud.offset_bottom = 0

	var tween := create_tween().set_loops()
	tween.set_parallel(true)
	tween.tween_property(cloud, "anchor_left", 1.05, duration).from(-0.35)
	tween.tween_property(cloud, "anchor_right", 1.35, duration).from(-0.05)


func _add_forest_layer(
	parent: Control,
	layer_name: String,
	top_position: float,
	tree_height: float,
	color: Color,
	layer_index: int
) -> void:
	var forest := Control.new()
	forest.name = layer_name
	forest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(forest)
	forest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var tree_positions := [0.02, 0.10, 0.20, 0.31, 0.42, 0.56, 0.67, 0.79, 0.90, 0.99]
	var shift := float(layer_index - 2) * 0.035

	for i in tree_positions.size():
		var tree := Control.new()
		tree.name = "Tree%d" % i
		tree.mouse_filter = Control.MOUSE_FILTER_IGNORE
		forest.add_child(tree)

		var x := clampf(float(tree_positions[i]) + shift, 0.0, 1.0)
		var height := 360.0 * tree_height * (0.72 + float((i * 7 + layer_index) % 5) * 0.10)
		var width := 90.0 + float((i * 13) % 4) * 24.0

		tree.anchor_left = x
		tree.anchor_right = x
		tree.anchor_top = top_position
		tree.anchor_bottom = top_position
		tree.offset_left = -width * 0.5
		tree.offset_right = width * 0.5
		tree.offset_top = -height
		tree.offset_bottom = 90.0

		# Wind sway: the tree rotates around its base
		tree.pivot_offset = Vector2(width * 0.5, height + 90.0)
		_trees.append({
			"node": tree,
			"phase": x * 6.0 + float(i) * 0.7,
			"amp": 0.025 + 0.012 * float(layer_index),
			"speed": 1.0 + 0.15 * float(layer_index)
		})

		var trunk := ColorRect.new()
		trunk.color = color.darkened(0.35)
		trunk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tree.add_child(trunk)
		trunk.anchor_left = 0.42
		trunk.anchor_right = 0.58
		trunk.anchor_top = 0.25
		trunk.anchor_bottom = 1.0
		trunk.offset_left = 0
		trunk.offset_right = 0
		trunk.offset_top = 0
		trunk.offset_bottom = 0

		for crown_index in 3:
			var crown := Polygon2D.new()
			crown.color = color.lightened(0.04 * float(crown_index))

			var crown_width := width * (1.0 - float(crown_index) * 0.20)
			var crown_height := height * 0.42
			var crown_y := height * (0.07 + float(crown_index) * 0.20)

			crown.polygon = PackedVector2Array([
				Vector2(width * 0.5, crown_y),
				Vector2(width * 0.5 - crown_width * 0.5, crown_y + crown_height),
				Vector2(width * 0.5 + crown_width * 0.5, crown_y + crown_height)
			])
			tree.add_child(crown)


# ---------- Campfire ----------

func _build_campfire(parent: Control, x: float, y: float) -> void:
	var fire := Control.new()
	fire.name = "Campfire"
	fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fire)
	fire.anchor_left = x
	fire.anchor_right = x
	fire.anchor_top = y
	fire.anchor_bottom = y
	fire.offset_left = 0
	fire.offset_right = 0
	fire.offset_top = 0
	fire.offset_bottom = 0

	# Ring of stones
	for i in 10:
		var angle := TAU * float(i) / 10.0
		var stone := ColorRect.new()
		stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stone.color = Color(0.24, 0.24, 0.23).lightened(0.05 * float(i % 3))
		stone.size = Vector2(20, 12)
		stone.position = Vector2(cos(angle) * 72.0 - 10.0, sin(angle) * 16.0 + 4.0)
		fire.add_child(stone)

	# Two crossed logs
	var log_data := [
		[-17.0, Color(0.30, 0.17, 0.08)],
		[17.0, Color(0.22, 0.12, 0.06)]
	]
	for data in log_data:
		var wood := ColorRect.new()
		wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wood.color = data[1]
		wood.size = Vector2(130, 16)
		wood.position = Vector2(-65, -6)
		wood.pivot_offset = wood.size * 0.5
		wood.rotation_degrees = data[0]
		fire.add_child(wood)

		var glow_edge := ColorRect.new()
		glow_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow_edge.color = Color(1.0, 0.45, 0.10, 0.55)
		glow_edge.size = Vector2(130, 3)
		wood.add_child(glow_edge)

	# Flames (outer -> inner)
	_add_flame(fire, 82.0, 140.0, Color(0.90, 0.25, 0.04, 0.95))
	_add_flame(fire, 58.0, 108.0, Color(1.00, 0.52, 0.08, 0.98))
	_add_flame(fire, 34.0, 72.0, Color(1.00, 0.86, 0.38, 1.0))

	# Front stones sit in front of the flames
	for i in 4:
		var stone := ColorRect.new()
		stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stone.color = Color(0.27, 0.27, 0.25)
		stone.size = Vector2(22, 13)
		stone.position = Vector2(-36.0 + float(i) * 24.0, 16.0 + float(i % 2) * 3.0)
		fire.add_child(stone)


func _add_flame(parent: Control, w: float, h: float, color: Color) -> void:
	var flame := Polygon2D.new()
	flame.color = color
	flame.position = Vector2(0, -2)
	flame.polygon = PackedVector2Array([
		Vector2(-w * 0.50, 0.0),
		Vector2(-w * 0.55, -h * 0.30),
		Vector2(-w * 0.30, -h * 0.60),
		Vector2(-w * 0.10, -h * 0.78),
		Vector2(0.0, -h),
		Vector2(w * 0.15, -h * 0.72),
		Vector2(w * 0.35, -h * 0.50),
		Vector2(w * 0.55, -h * 0.28),
		Vector2(w * 0.50, 0.0),
		Vector2(0.0, h * 0.08)
	])
	parent.add_child(flame)

	var t := randf_range(0.18, 0.30)
	var tween := create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(flame, "scale", Vector2(0.88, 1.14), t)
	tween.parallel().tween_property(flame, "rotation", 0.07, t)
	tween.tween_property(flame, "scale", Vector2(1.08, 0.86), t * 1.2)
	tween.parallel().tween_property(flame, "rotation", -0.06, t * 1.2)
	tween.tween_property(flame, "scale", Vector2(0.96, 1.06), t)
	tween.parallel().tween_property(flame, "rotation", 0.02, t)


# ---------- Mist / embers / textures ----------

func _add_mist(
	parent: Control,
	mist_name: String,
	color: Color,
	top: float,
	bottom: float,
	width_scale: float
) -> void:
	var mist := TextureRect.new()
	mist.name = mist_name
	mist.texture = _make_mist_texture(color)
	mist.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mist.stretch_mode = TextureRect.STRETCH_SCALE
	mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(mist)

	mist.anchor_left = 0.0
	mist.anchor_right = width_scale
	mist.anchor_top = top
	mist.anchor_bottom = bottom
	mist.offset_left = 0
	mist.offset_right = 0
	mist.offset_top = 0
	mist.offset_bottom = 0

	var tween := create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(mist, "anchor_left", 0.04, 8.0)
	tween.parallel().tween_property(mist, "modulate:a", 0.65, 8.0)
	tween.tween_property(mist, "anchor_left", 0.0, 8.0)
	tween.parallel().tween_property(mist, "modulate:a", 1.0, 8.0)


func _make_sky_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 0.75, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.015, 0.030, 0.070, 1.0),
		Color(0.045, 0.095, 0.140, 1.0),
		Color(0.150, 0.140, 0.150, 1.0),
		Color(0.090, 0.070, 0.060, 1.0)
	])

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 1.0)
	texture.width = 8
	texture.height = 512
	return texture


func _make_menu_shade_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.01, 0.015, 0.02, 0.80),
		Color(0.0, 0.0, 0.0, 0.30),
		Color(0.0, 0.0, 0.0, 0.0)
	])

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 512
	texture.height = 8
	return texture


func _make_mist_texture(color: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	gradient.colors = PackedColorArray([
		Color(color.r, color.g, color.b, 0.0),
		Color(color.r, color.g, color.b, color.a),
		Color(color.r, color.g, color.b, color.a * 0.65),
		Color(color.r, color.g, color.b, 0.0)
	])

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.0, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 512
	texture.height = 128
	return texture


func _make_radial_texture(center: Color, middle: Color, edge: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	gradient.colors = PackedColorArray([center, middle, edge])

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 512
	texture.height = 512
	return texture


func _create_embers(parent: Control, count: int) -> void:
	for i in count:
		var ember := ColorRect.new()
		ember.name = "Ember%d" % i
		ember.color = Color(1.0, 0.50 + randf() * 0.30, 0.10, 1.0)
		ember.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ember.material = _additive
		parent.add_child(ember)

		var size := randf_range(2.0, 4.5)
		ember.size = Vector2(size, size)
		_embers.append(ember)
		_animate_ember(ember)


func _animate_ember(ember: ColorRect) -> void:
	var rise_time := randf_range(2.6, 5.5)
	var viewport_size := get_viewport().get_visible_rect().size
	var start_x := randf_range(viewport_size.x * (FIRE_X - 0.04), viewport_size.x * (FIRE_X + 0.04))
	var start_y := randf_range(viewport_size.y * (FIRE_Y - 0.10), viewport_size.y * (FIRE_Y - 0.02))
	var end_x := clampf(
		start_x + randf_range(-viewport_size.x * 0.12, viewport_size.x * 0.12),
		0.0,
		viewport_size.x
	)
	var end_y := randf_range(viewport_size.y * 0.25, viewport_size.y * 0.58)

	ember.position = Vector2(start_x, start_y)
	ember.modulate.a = 0.0

	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(ember, "position", Vector2(end_x, end_y), rise_time)
	tween.tween_property(
		ember,
		"modulate:a",
		randf_range(0.6, 1.0),
		rise_time * 0.2
	)
	tween.chain().tween_property(ember, "modulate:a", 0.0, rise_time * 0.55)
	tween.finished.connect(func() -> void:
		if is_instance_valid(ember):
			_animate_ember(ember)
	)


# =============================================================
# THEME
# =============================================================

func _make_box(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _make_btn_box(
	bg: Color,
	border: Color,
	shadow: Color,
	shadow_size: float,
	border_width: int = 1
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(5)
	style.anti_aliasing = true
	style.shadow_color = shadow
	style.shadow_size = int(shadow_size)
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 24
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _build_theme() -> Theme:
	var theme := Theme.new()

	var btn_normal := _make_btn_box(
		Color(0.06, 0.075, 0.07, 0.82),
		Color(0.40, 0.38, 0.28, 0.75),
		Color(0, 0, 0, 0.45), 6.0
	)
	var btn_hover := _make_btn_box(
		Color(0.22, 0.14, 0.07, 0.94),
		COL_ACCENT,
		Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.32), 14.0
	)
	var btn_pressed := _make_btn_box(
		Color(0.10, 0.06, 0.03, 0.96),
		COL_ACCENT.darkened(0.35),
		Color(0, 0, 0, 0.3), 3.0
	)
	var btn_focus := _make_btn_box(
		Color(0, 0, 0, 0),
		COL_ACCENT,
		Color(0, 0, 0, 0), 0.0,
		2
	)
	btn_focus.draw_center = false

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("focus", "Button", btn_focus)

	theme.set_color("font_color", "Button", COL_TEXT)
	theme.set_color("font_hover_color", "Button", Color(1.0, 0.93, 0.74))
	theme.set_color("font_pressed_color", "Button", COL_ACCENT)
	theme.set_color("font_focus_color", "Button", Color.WHITE)
	theme.set_font_size("font_size", "Button", 17)

	theme.set_color("font_color", "CheckBox", COL_TEXT)
	theme.set_color("font_hover_color", "CheckBox", Color.WHITE)
	theme.set_color("font_color", "OptionButton", COL_TEXT)
	theme.set_color("font_hover_color", "OptionButton", Color.WHITE)
	theme.set_color("font_color", "Label", COL_TEXT)

	var panel := _make_box(COL_PANEL_BG, COL_PANEL_BORDER, 8)
	panel.set_border_width_all(2)
	panel.shadow_color = Color(0, 0, 0, 0.65)
	panel.shadow_size = 18
	panel.content_margin_left = 6
	panel.content_margin_right = 6
	panel.content_margin_top = 6
	panel.content_margin_bottom = 6
	theme.set_stylebox("panel", "PanelContainer", panel)

	var tab_selected := _make_box(Color(0.15, 0.17, 0.12), COL_ACCENT, 4)
	tab_selected.set_border_width_all(0)
	tab_selected.border_width_bottom = 2

	var tab_unselected := _make_box(
		Color(0.075, 0.09, 0.07),
		Color(0, 0, 0, 0),
		4
	)
	tab_unselected.set_border_width_all(0)

	var tab_panel := _make_box(
		Color(0.045, 0.055, 0.047, 0.96),
		Color(0.30, 0.31, 0.23, 0.5),
		5
	)

	theme.set_stylebox("tab_selected", "TabBar", tab_selected)
	theme.set_stylebox("tab_unselected", "TabBar", tab_unselected)
	theme.set_stylebox("panel", "TabContainer", tab_panel)
	theme.set_color("font_selected_color", "TabBar", COL_ACCENT)
	theme.set_color("font_unselected_color", "TabBar", COL_TEXT_MUTED)

	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(0.01, 0.02, 0.015, 0.85)
	groove.set_corner_radius_all(3)
	groove.content_margin_top = 4
	groove.content_margin_bottom = 4

	var fill := StyleBoxFlat.new()
	fill.bg_color = COL_MOSS
	fill.set_corner_radius_all(3)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4

	theme.set_stylebox("slider", "HSlider", groove)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill)

	return theme


# =============================================================
# SETTINGS
# =============================================================

func _open_settings() -> void:
	if _settings == null:
		_build_settings()

	_refresh_all()
	margin.visible = false
	_settings.show()
	_tabs.current_tab = 0
	_tabs.get_tab_bar().grab_focus()


func _close_settings() -> void:
	GameSettings.save_settings()
	_settings.hide()
	margin.visible = true
	btn_settings.grab_focus()


func _refresh_all() -> void:
	for refresher in _refreshers:
		refresher.call()


func _on_reset_pressed() -> void:
	GameSettings.reset_to_defaults()
	GameSettings.apply_all()
	_refresh_all()


func _build_settings() -> void:
	_settings = Control.new()
	_settings.name = "SettingsPanel"
	_settings.process_mode = Node.PROCESS_MODE_ALWAYS
	_settings.theme = _ui_theme
	add_child(_settings)
	_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.64)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_settings.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 520)
	center.add_child(panel)

	var pad := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(pad)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	pad.add_child(box)

	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", COL_ACCENT)
	box.add_child(title)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_tabs)

	_build_gameplay_tab(_make_tab("Gameplay"))
	_build_video_tab(_make_tab("Video"))
	_build_audio_tab(_make_tab("Audio"))
	_build_player_tab(_make_tab("Player"))
	_build_controls_tab(_make_tab("Controls"))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)

	var btn_reset := Button.new()
	btn_reset.text = "RESET TO DEFAULTS"
	btn_reset.pressed.connect(_on_reset_pressed)
	buttons.add_child(btn_reset)

	var btn_back := Button.new()
	btn_back.name = "BtnBack"
	btn_back.text = "BACK"
	btn_back.custom_minimum_size.x = 120
	btn_back.pressed.connect(_close_settings)
	buttons.add_child(btn_back)


func _build_gameplay_tab(tab: VBoxContainer) -> void:
	_add_slider(tab, "Mouse Sensitivity", "mouse_sensitivity", 0.0005, 0.01, 0.0001, false)
	_add_check(tab, "Mouse Smoothing", "mouse_smoothing_enabled")
	_add_slider(tab, "Smoothing Strength", "mouse_smoothness", 0.0, 1.0, 0.01, true)
	_add_check(tab, "Invert Y Axis", "invert_y")


func _build_video_tab(tab: VBoxContainer) -> void:
	var window_changed: Callable = GameSettings.apply_video
	var quality_changed: Callable = GameSettings.apply_quality

	var resolutions: Array[String] = []
	for i in GameSettings.RESOLUTIONS.size():
		resolutions.append(GameSettings.get_resolution_label(i))

	var preset_changed := func() -> void:
		GameSettings.apply_quality_preset(GameSettings.overall_quality)
		_refresh_all()

	_add_check(tab, "Fullscreen", "fullscreen", window_changed)
	_add_check(tab, "Borderless", "borderless", window_changed)
	_add_option(tab, "Window Resolution", "resolution_index", resolutions, window_changed)
	_add_check(tab, "VSync", "vsync", window_changed)
	_add_option(tab, "FPS Limit", "fps_limit_index", GameSettings.FPS_LIMIT_LABELS, window_changed)
	_add_option(tab, "Quality Preset", "overall_quality", GameSettings.QUALITY_LABELS, preset_changed)
	_add_slider(tab, "Render Scale", "render_scale", 0.5, 1.0, 0.05, true, quality_changed)
	_add_option(tab, "Anti-Aliasing (MSAA)", "msaa_index", GameSettings.MSAA_LABELS, quality_changed)
	_add_check(tab, "FXAA", "fxaa_enabled", quality_changed)
	_add_check(tab, "SSAO", "ssao_enabled", quality_changed)
	_add_option(tab, "Shadow Quality", "shadow_quality", GameSettings.SHADOW_LABELS, quality_changed)


func _build_audio_tab(tab: VBoxContainer) -> void:
	var audio_changed: Callable = GameSettings.apply_audio
	_add_slider(tab, "Master Volume", "master_volume", 0.0, 1.0, 0.01, true, audio_changed)
	_add_slider(tab, "Music", "music_volume", 0.0, 1.0, 0.01, true, audio_changed)
	_add_slider(tab, "Effects", "sfx_volume", 0.0, 1.0, 0.01, true, audio_changed)
	_add_slider(tab, "Ambience", "ambient_volume", 0.0, 1.0, 0.01, true, audio_changed)


func _build_player_tab(tab: VBoxContainer) -> void:
	var name_row := _row(tab, "Survivor Name")
	var name_edit := LineEdit.new()
	name_edit.custom_minimum_size.x = 220
	name_row.add_child(name_edit)

	var refresh_name := func() -> void:
		name_edit.text = str(GameSettings.player_name)

	name_edit.text_changed.connect(func(value: String) -> void:
		GameSettings.player_name = value
	)
	refresh_name.call()
	_refreshers.append(refresh_name)

	_add_option(tab, "Skin Tone", "skin_tone_index", GameSettings.SKIN_TONE_LABELS)
	_add_color(tab, "Body Color", "body_color")
	_add_color(tab, "Accent Color", "accent_color")
	_add_color(tab, "Visor Color", "visor_color")


func _add_color(parent: Control, text: String, prop: String) -> void:
	var row := _row(parent, text)
	var picker := ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(120, 32)
	picker.edit_alpha = false
	row.add_child(picker)

	var refresh := func() -> void:
		picker.color = Color(GameSettings.get(prop))

	picker.color_changed.connect(func(value: Color) -> void:
		GameSettings.set(prop, value)
	)
	refresh.call()
	_refreshers.append(refresh)


func _build_controls_tab(tab: VBoxContainer) -> void:
	var header := Label.new()
	header.text = "Keyboard and Mouse"
	header.add_theme_color_override("font_color", COL_TEXT_MUTED)
	tab.add_child(header)

	for binding in GameSettings.CONTROLS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		tab.add_child(row)

		var action_label := Label.new()
		action_label.text = str(binding[0])
		action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(action_label)

		var key_label := Label.new()
		key_label.text = str(binding[1])
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key_label.add_theme_color_override("font_color", COL_TEXT_MUTED)
		row.add_child(key_label)


# =============================================================
# UI HELPERS
# =============================================================

func _make_tab(tab_name: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)

	return vbox


func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 200
	row.add_child(label)

	return row


func _add_check(
	parent: Control,
	text: String,
	prop: String,
	after: Callable = Callable()
) -> void:
	var row := _row(parent, text)
	var checkbox := CheckBox.new()
	row.add_child(checkbox)

	var refresh := func() -> void:
		checkbox.set_pressed_no_signal(GameSettings.get(prop))

	var on_toggled := func(value: bool) -> void:
		GameSettings.set(prop, value)
		if after.is_valid():
			after.call()

	checkbox.toggled.connect(on_toggled)
	refresh.call()
	_refreshers.append(refresh)


func _add_slider(
	parent: Control,
	text: String,
	prop: String,
	min_v: float,
	max_v: float,
	step: float,
	percent: bool,
	after: Callable = Callable()
) -> void:
	var row := _row(parent, text)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.custom_minimum_size.x = 220
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var value_label := Label.new()
	value_label.custom_minimum_size.x = 64
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)

	var format_value := func(value: float) -> String:
		if percent:
			return "%d%%" % roundi(value * 100.0)
		return "%.4f" % value

	var refresh := func() -> void:
		var value: float = GameSettings.get(prop)
		slider.set_value_no_signal(value)
		value_label.text = format_value.call(value)

	var on_changed := func(value: float) -> void:
		GameSettings.set(prop, value)
		value_label.text = format_value.call(value)
		if after.is_valid():
			after.call()

	slider.value_changed.connect(on_changed)
	refresh.call()
	_refreshers.append(refresh)


func _add_option(
	parent: Control,
	text: String,
	prop: String,
	items: Array,
	after: Callable = Callable()
) -> void:
	var row := _row(parent, text)
	var option := OptionButton.new()
	option.custom_minimum_size.x = 220

	for item in items:
		option.add_item(str(item))

	row.add_child(option)

	var refresh := func() -> void:
		option.select(int(GameSettings.get(prop)))

	var on_selected := func(index: int) -> void:
		GameSettings.set(prop, index)
		if after.is_valid():
			after.call()

	option.item_selected.connect(on_selected)
	refresh.call()
	_refreshers.append(refresh)
