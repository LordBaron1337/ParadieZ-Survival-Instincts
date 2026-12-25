extends Control

const ITEM_SLOT_SCENE_PATH: String = "res://Scenes/UI/ItemSlot.tscn"
const SLOT_COUNT: int = 40

var inventory_manager: Node = null
var slots: Array = []
var selected_slot_index: int = -1

@onready var inventory_grid: GridContainer = $MainContainer/ContentTabs/Backpack/InventoryPanel/InventoryGrid
@onready var weight_label: Label = $MainContainer/HeaderPanel/WeightLabel
@onready var details_label: Label = $MainContainer/ContentTabs/Backpack/LeftPanel/ItemDetails
@onready var crafting_panel: Control = $MainContainer/ContentTabs/Crafting/CraftingPanelContent


func _ready() -> void:
	_find_inventory_manager()
	_create_slots()

	if inventory_manager != null and inventory_manager.has_signal("inventory_changed"):
		if not inventory_manager.inventory_changed.is_connected(refresh):
			inventory_manager.inventory_changed.connect(refresh)

	refresh()


func _find_inventory_manager() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	inventory_manager = scene.find_child("InventoryManager", true, false)


func _create_slots() -> void:
	if inventory_grid == null:
		push_error("InventoryHUD: InventoryGrid nicht gefunden!")
		return

	var packed_slot := load(ITEM_SLOT_SCENE_PATH) as PackedScene
	if packed_slot == null:
		push_error("InventoryHUD: ItemSlot.tscn konnte nicht geladen werden!")
		return

	for i in range(SLOT_COUNT):
		var slot := packed_slot.instantiate() as Panel
		if slot == null:
			continue

		slot.name = "ItemSlot_" + str(i)
		slot.set("slot_index", i)
		inventory_grid.add_child(slot)

		if slot.has_signal("item_selected"):
			slot.connect("item_selected", _on_slot_selected)
		if slot.has_signal("item_dropped"):
			slot.connect("item_dropped", _on_slot_dropped)

		slots.append(slot)


func refresh() -> void:
	if inventory_manager == null:
		_find_inventory_manager()

	_update_slots()
	_update_weight()
	_update_details()

	if is_instance_valid(crafting_panel):
		if crafting_panel.has_method("update_recipe_list"):
			crafting_panel.call("update_recipe_list")
		if crafting_panel.has_method("update_recipe_details"):
			crafting_panel.call("update_recipe_details")


func _update_slots() -> void:
	if inventory_manager == null or not "inventory_slots" in inventory_manager:
		return

	var data_slots: Array = inventory_manager.inventory_slots

	for i in range(slots.size()):
		var slot: Panel = slots[i]
		if slot == null or not is_instance_valid(slot):
			continue

		if i >= data_slots.size():
			slot.clear()
			continue

		var entry: Dictionary = data_slots[i]
		var item = entry.get("item", null)
		var quantity: int = int(entry.get("quantity", 0))

		if item != null and item is ItemResource:
			slot.set_item(item, quantity)
		else:
			slot.clear()

		slot.set_selected(i == selected_slot_index)


func _update_weight() -> void:
	if weight_label == null or inventory_manager == null:
		return

	var weight: float = float(inventory_manager.get("total_weight"))
	var capacity: float = float(inventory_manager.get("max_capacity"))
	weight_label.text = "Weight: %.1f / %.1f kg" % [weight, capacity]


func _update_details() -> void:
	if details_label == null:
		return

	if (
		selected_slot_index < 0
		or inventory_manager == null
		or selected_slot_index >= inventory_manager.inventory_slots.size()
	):
		details_label.text = "Select an item to inspect it."
		return

	var entry: Dictionary = inventory_manager.inventory_slots[selected_slot_index]
	var item = entry.get("item", null)
	if item == null:
		details_label.text = "Select an item to inspect it."
		return

	details_label.text = "%s  x%d\n%s\nWeight: %.1f kg" % [
		item.name,
		int(entry.get("quantity", 0)),
		item.description,
		item.weight,
	]


func _on_slot_selected(slot: Panel) -> void:
	var index: int = int(slot.get("slot_index"))
	selected_slot_index = -1 if selected_slot_index == index else index

	for i in range(slots.size()):
		if is_instance_valid(slots[i]):
			slots[i].set_selected(i == selected_slot_index)

	_update_details()


func _on_slot_dropped(slot: Panel) -> void:
	if inventory_manager == null or not inventory_manager.has_method("remove_item"):
		return

	var index: int = int(slot.get("slot_index"))
	if index < 0 or index >= inventory_manager.inventory_slots.size():
		return

	var entry: Dictionary = inventory_manager.inventory_slots[index]
	var item = entry.get("item", null)
	if item == null:
		return

	inventory_manager.call("remove_item", item, 1)
	refresh()
