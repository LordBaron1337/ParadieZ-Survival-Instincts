extends Node

var inventory_open: bool = false

var hud: Control
var main_hud: Node
var previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

const INVENTORY_SCENE_PATH: String = "res://Scenes/UI/InventoryUI.tscn"


func _ready() -> void:
	# Remote network proxies have no local inventory UI.
	var owner_player := get_parent()
	if owner_player != null and bool(owner_player.get("is_remote")):
		set_process(false)
		set_process_input(false)
		return

	_find_main_hud()
	_initialize_inventory()
	call_deferred("_find_main_hud")


func _find_main_hud() -> void:
	var main_scene := get_tree().current_scene
	if main_scene == null:
		return

	main_hud = main_scene.get_node_or_null("HUD")


func _initialize_inventory() -> void:
	if is_instance_valid(hud):
		return

	if not ResourceLoader.exists(INVENTORY_SCENE_PATH):
		push_error("InventorySystem: InventoryUI.tscn nicht gefunden!")
		return

	var packed_scene := load(INVENTORY_SCENE_PATH) as PackedScene
	if packed_scene == null:
		push_error("InventorySystem: Inventarszene konnte nicht geladen werden!")
		return

	var main_scene := get_tree().current_scene
	if main_scene == null:
		push_error("InventorySystem: Keine aktive Hauptszene gefunden!")
		return

	var instance := packed_scene.instantiate()
	if not instance is Control:
		push_error("InventorySystem: InventoryUI benötigt einen Control-Root!")
		instance.free()
		return

	hud = instance as Control
	hud.name = "InventoryHUD"
	main_scene.add_child.call_deferred(hud)
	hud.hide()


func _input(event: InputEvent) -> void:
	var owner_player := get_parent()
	if owner_player != null and bool(owner_player.get("is_remote")):
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	if event.keycode == KEY_TAB:
		toggle_inventory()
		get_viewport().set_input_as_handled()
		return

	if event.keycode == KEY_ESCAPE and inventory_open:
		close_inventory()
		get_viewport().set_input_as_handled()


func toggle_inventory() -> void:
	if inventory_open:
		close_inventory()
	else:
		open_inventory()


func open_inventory() -> void:
	if not is_instance_valid(hud):
		push_error("InventorySystem: Inventar-HUD nicht verfügbar!")
		return

	if inventory_open:
		return

	if not is_instance_valid(main_hud):
		_find_main_hud()

	previous_mouse_mode = Input.mouse_mode
	inventory_open = true
	hud.show()

	if hud.has_method("refresh"):
		hud.call("refresh")

	_set_main_hud_visible(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_ui_sound("inventory_open")


func close_inventory() -> void:
	if not inventory_open:
		return

	inventory_open = false

	if is_instance_valid(hud):
		hud.hide()

	_set_main_hud_visible(true)
	Input.mouse_mode = previous_mouse_mode
	_play_ui_sound("inventory_close")


func _play_ui_sound(sfx_name: String) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_sfx", sfx_name, 0.98, 1.02, -6.0)


func _set_main_hud_visible(visible: bool) -> void:
	if is_instance_valid(main_hud) and "visible" in main_hud:
		main_hud.visible = visible
