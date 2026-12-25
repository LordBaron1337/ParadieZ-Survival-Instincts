
extends Node

@export var item_database: Resource
@export var crafting_system: Node

var selected_item: String = ""
var inventory_open: bool = false

var hud: Control
var main_hud: Node
var previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

const INVENTORY_SCENE_PATH: String = "res://Scenes/UI/InventoryUI.tscn"
const ITEM_SLOT_SCRIPT_PATH: String = "res://Scripts/ItemSlot.gd"
const CRAFTING_PANEL_SCRIPT_PATH: String = "res://Scripts/CraftingPanel.gd"

const INVENTORY_SLOT_COUNT: int = 40


func _ready() -> void:
	_find_main_hud()
	_initialize_inventory()


# --------------------------------------------------
# INVENTAR ERSTELLEN
# --------------------------------------------------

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

	var instance = packed_scene.instantiate()

	if not instance is Control:
		push_error("InventorySystem: InventoryUI benötigt einen Control-Root!")
		if instance is Node:
			instance.free()
		return

	hud = instance as Control

	var main_scene := get_tree().current_scene

	if main_scene == null:
		push_error("InventorySystem: Keine aktive Hauptszene gefunden!")
		hud.free()
		hud = null
		return

	hud.name = "InventoryHUD"
	main_scene.add_child.call_deferred(hud)
	hud.hide()

	var inventory_grid: Node = null

	if hud.name == "InventoryGrid":
		inventory_grid = hud
	else:
		inventory_grid = hud.find_child("InventoryGrid", true, false)

	if inventory_grid == null:
		push_error("InventorySystem: InventoryGrid nicht gefunden!")
		_cleanup_hud()
		return

	if not _create_inventory_slots(inventory_grid):
		_cleanup_hud()
		return

	# Connect crafting system to HUD
	var crafting_system = get_node_or_null("CraftingSystem")
	if crafting_system != null:
		hud.set("CraftingSystem", crafting_system)

	var crafting_scroll := hud.find_child(
		"CraftingScroll",
		true,
		false
	) as ScrollContainer

	if crafting_scroll == null:
		print("InventorySystem: CraftingScroll nicht gefunden, aber Fortsetzung ohne Crafting.")
		# Continue without crafting panel instead of cleaning up entire HUD
		print("InventorySystem: Inventar erfolgreich initialisiert (ohne Crafting).")
		return

	if not _integrate_crafting_panel(crafting_scroll):
		_cleanup_hud()
		return

	print("InventorySystem: Inventar erfolgreich initialisiert.")


func _cleanup_hud() -> void:
	if is_instance_valid(hud):
		hud.queue_free()

	hud = null


# --------------------------------------------------
# 40 INVENTAR-SLOTS ERSTELLEN
# --------------------------------------------------

func _create_inventory_slots(inventory_grid: Node) -> bool:
	if not ResourceLoader.exists(ITEM_SLOT_SCRIPT_PATH):
		push_error("InventorySystem: ItemSlot.gd nicht gefunden!")
		return false

	var item_slot_script := load(ITEM_SLOT_SCRIPT_PATH) as Script

	if item_slot_script == null:
		push_error("InventorySystem: ItemSlot.gd konnte nicht geladen werden!")
		return false

	for i in range(INVENTORY_SLOT_COUNT):
		var slot_name := "ItemSlot_" + str(i)
		var slot := inventory_grid.get_node_or_null(slot_name)

		if slot == null:
			var slot_instance = item_slot_script.new()

			if not slot_instance is Control:
				push_error("InventorySystem: ItemSlot muss von Control erben!")

				if slot_instance is Node:
					slot_instance.free()

				return false

			slot = slot_instance as Control
			slot.name = slot_name
			inventory_grid.add_child(slot)

		# Item-Auswahlsignal verbinden.
		if slot.has_signal("item_selected"):
			var callback := Callable(self, "_on_item_selected")

			if not slot.is_connected("item_selected", callback):
				slot.connect("item_selected", callback)
		else:
			push_error(
				"InventorySystem: Slot besitzt kein item_selected-Signal: "
				+ slot_name
			)
			return false

	var actual_count := 0

	for i in range(INVENTORY_SLOT_COUNT):
		if inventory_grid.get_node_or_null("ItemSlot_" + str(i)) != null:
			actual_count += 1

	if actual_count != INVENTORY_SLOT_COUNT:
		push_error(
			"InventorySystem: Erwartet 40 Slots, gefunden: "
			+ str(actual_count)
		)
		return false

	print("InventorySystem: 40 Slots erfolgreich erstellt und verbunden.")
	return true


# --------------------------------------------------
# CRAFTING PANEL INTEGRIEREN
# --------------------------------------------------

func _integrate_crafting_panel(
	crafting_scroll: ScrollContainer
) -> bool:

	var existing_panel := crafting_scroll.get_node_or_null("CraftingPanel")

	if existing_panel != null:
		print("InventorySystem: CraftingPanel bereits vorhanden.")
		return true

	if not ResourceLoader.exists(CRAFTING_PANEL_SCRIPT_PATH):
		push_error("InventorySystem: CraftingPanel.gd nicht gefunden!")
		return false

	var crafting_script := load(CRAFTING_PANEL_SCRIPT_PATH) as Script

	if crafting_script == null:
		push_error("InventorySystem: CraftingPanel.gd konnte nicht geladen werden!")
		return false

	var panel_instance = crafting_script.new()

	if not panel_instance is Control:
		push_error("InventorySystem: CraftingPanel muss von Control erben!")

		if panel_instance is Node:
			panel_instance.free()

		return false

	var panel := panel_instance as Control
	panel.name = "CraftingPanel"

	crafting_scroll.add_child(panel)

	print("InventorySystem: CraftingPanel erfolgreich integriert.")
	return true


# --------------------------------------------------
# MAIN HUD FINDEN
# --------------------------------------------------

func _find_main_hud() -> void:
	var main_scene := get_tree().current_scene

	if main_scene == null:
		push_error("InventorySystem: Main-Szene wurde nicht gefunden!")
		return

	main_hud = main_scene.get_node_or_null("HUD")

	if main_hud == null:
		push_warning("InventorySystem: Main/HUD wurde nicht gefunden!")
		return

	print("InventorySystem: Main/HUD erfolgreich gefunden!")


# --------------------------------------------------
# MAIN HUD EIN- UND AUSBLENDEN
# --------------------------------------------------

func _set_main_hud_visible(visible: bool) -> void:
	if not is_instance_valid(main_hud):
		return

	if main_hud is CanvasItem:
		main_hud.visible = visible


# --------------------------------------------------
# TASTATUREINGABEN
# --------------------------------------------------

func _input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return

	if not event.pressed or event.echo:
		return

	if event.keycode == KEY_TAB:
		toggle_inventory()
		get_viewport().set_input_as_handled()
		return

	if event.keycode == KEY_ESCAPE and inventory_open:
		close_inventory()
		get_viewport().set_input_as_handled()


# --------------------------------------------------
# INVENTAR UMSCHALTEN
# --------------------------------------------------

func toggle_inventory() -> void:
	if inventory_open:
		close_inventory()
	else:
		open_inventory()


# --------------------------------------------------
# INVENTAR ÖFFNEN
# --------------------------------------------------

func open_inventory() -> void:
	if not is_instance_valid(hud):
		push_error("InventorySystem: Inventar-HUD nicht verfügbar!")
		return

	if inventory_open:
		return

	previous_mouse_mode = Input.mouse_mode

	inventory_open = true
	hud.show()

	_set_main_hud_visible(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --------------------------------------------------
# INVENTAR SCHLIESSEN
# --------------------------------------------------

func close_inventory() -> void:
	if not inventory_open:
		return

	inventory_open = false

	if is_instance_valid(hud):
		hud.hide()

	_set_main_hud_visible(true)
	Input.mouse_mode = previous_mouse_mode


# --------------------------------------------------
# ITEM AUSWÄHLEN
# --------------------------------------------------

func _on_item_selected(item_name: String) -> void:
	selected_item = item_name
	print("Ausgewähltes Item: ", selected_item)


func get_selected_item() -> String:
	return selected_item
