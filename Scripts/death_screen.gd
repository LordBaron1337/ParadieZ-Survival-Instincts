extends CanvasLayer
## Full-screen death overlay with respawn and main-menu actions.

const MENU_SCENE := "res://Scenes/main_menu.tscn"

const COL_PANEL_BG := Color(0.055, 0.065, 0.055, 0.97)
const COL_PANEL_BORDER := Color(0.35, 0.32, 0.23, 0.95)
const COL_TEXT := Color(0.93, 0.90, 0.80)
const COL_ACCENT := Color(0.96, 0.55, 0.20)
const COL_MUTED := Color(0.62, 0.64, 0.55)

var _root: Control
var _cause_label: Label
var _day_label: Label
var _btn_respawn: Button
var _btn_menu: Button
var _player: Node3D = null
var _stats: Node = null
var _start_position: Vector3 = Vector3.ZERO
var _start_yaw: float = 0.0
var _death_handled: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_bind_player()
	_bind_player_deferred.call_deferred()


func _bind_player_deferred() -> void:
	if _player == null:
		_bind_player()


func _bind_player() -> void:
	if _player != null and is_instance_valid(_player):
		return

	var scene := get_tree().current_scene
	if scene == null:
		scene = get_parent()
	if scene == null:
		return

	_player = scene.get_node_or_null("Player") as Node3D
	if _player == null:
		return

	_stats = _player.get_node_or_null("PlayerStats")
	if _stats != null and _stats.has_signal("player_died"):
		if not _stats.is_connected("player_died", _on_player_died):
			_stats.connect("player_died", _on_player_died)

	_start_position = _player.global_position
	_start_yaw = _player.rotation.y


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "DeathOverlay"
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.02, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	center.add_child(panel)

	var style := StyleBoxFlat.new()
	style.bg_color = COL_PANEL_BG
	style.border_color = COL_PANEL_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 28
	style.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", style)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)

	var title := Label.new()
	title.text = "YOU DID NOT SURVIVE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", COL_ACCENT)
	box.add_child(title)

	_cause_label = Label.new()
	_cause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cause_label.add_theme_font_size_override("font_size", 18)
	_cause_label.add_theme_color_override("font_color", COL_TEXT)
	box.add_child(_cause_label)

	_day_label = Label.new()
	_day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_day_label.add_theme_font_size_override("font_size", 14)
	_day_label.add_theme_color_override("font_color", COL_MUTED)
	box.add_child(_day_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	box.add_child(spacer)

	_btn_respawn = _make_button("RESPAWN")
	_btn_respawn.pressed.connect(_on_respawn_pressed)
	box.add_child(_btn_respawn)

	_btn_menu = _make_button("MAIN MENU")
	_btn_menu.pressed.connect(_on_menu_pressed)
	box.add_child(_btn_menu)

	_root.visible = false


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 50)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.theme_type_variation = &"NavButton"
	return button


func _input(event: InputEvent) -> void:
	if _root == null or not _root.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_TAB:
			get_viewport().set_input_as_handled()


func _on_player_died() -> void:
	if _death_handled:
		return
	_death_handled = true

	_close_inventory()
	_close_pause_menu()

	var cause := ""
	if _stats != null and _stats.has_method("get_death_cause"):
		cause = str(_stats.call("get_death_cause"))
	_cause_label.text = _cause_text(cause)
	_day_label.text = "You reached %s." % _day_text()

	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.visible = true
	_btn_respawn.grab_focus()


func _cause_text(cause: String) -> String:
	match cause:
		"starvation":
			return "Your hunger ran out."
		"dehydration":
			return "Your thirst ran out."
		_:
			return "Your health ran out."


func _day_text() -> String:
	var scene := get_tree().current_scene
	if scene != null:
		var time_node := scene.find_child("TimeOfDay", true, false)
		if time_node != null:
			return "day %d" % int(time_node.get("day"))
	return "an unknown day"


func _close_inventory() -> void:
	if _player == null:
		return
	var inventory_system := _player.get_node_or_null("InventorySystem")
	if inventory_system == null:
		return
	if inventory_system.get("inventory_open") == true and inventory_system.has_method("close_inventory"):
		inventory_system.call("close_inventory")


func _close_pause_menu() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var pause_menu := scene.get_node_or_null("PauseMenu")
	if pause_menu == null:
		return
	var menu_root = pause_menu.get("root")
	if menu_root is Control and (menu_root as Control).visible and pause_menu.has_method("close"):
		pause_menu.call("close")


func _on_respawn_pressed() -> void:
	_root.visible = false

	if _player != null and is_instance_valid(_player):
		_player.global_position = _start_position
		_player.rotation.y = _start_yaw
		_player.set("velocity", Vector3.ZERO)

	if _stats != null and is_instance_valid(_stats) and _stats.has_method("respawn"):
		_stats.call("respawn")

	_death_handled = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_menu_pressed() -> void:
	_death_handled = false
	get_tree().paused = false

	var settings := get_node_or_null("/root/GameSettings")
	if settings != null and settings.has_method("save_settings"):
		settings.call("save_settings")

	var network := get_node_or_null("/root/NetworkManager")
	if network != null:
		network.call("leave_game")

	get_tree().change_scene_to_file(MENU_SCENE)
