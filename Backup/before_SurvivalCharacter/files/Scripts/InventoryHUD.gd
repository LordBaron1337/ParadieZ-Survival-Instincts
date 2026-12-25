extends Control

const ITEM_SLOT_SCENE_PATH: String = "res://Scenes/UI/ItemSlot.tscn"
const SLOT_COUNT: int = 40

const BRASS_FILL := Color(0.86, 0.71, 0.49, 1)
const AMBER_FILL := Color(0.95, 0.62, 0.35, 1)
const CORAL_FILL := Color(1.0, 0.369, 0.478, 1)

var inventory_manager: Node = null
var slots: Array = []
var selected_slot_index: int = -1

var _fill_style: StyleBoxFlat = null
var _open_tween: Tween = null

@onready var scrim: ColorRect = $Scrim
@onready var console: PanelContainer = $ConsoleCenter/Console
@onready var inventory_grid: GridContainer = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/InventoryGrid
@onready var weight_label: Label = $ConsoleCenter/Console/MainContainer/HeaderPanel/WeightColumn/WeightLabel
@onready var load_value_label: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/LoadPanel/LoadVBox/LoadRow/LoadValueLabel
@onready var load_meter: ProgressBar = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/LoadPanel/LoadVBox/LoadMeter
@onready var slot_count_label: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/GridHeader/SlotCountLabel
@onready var item_category: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/LeftPanel/CategoryChip/ItemCategory
@onready var item_title: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/LeftPanel/ItemTitle
@onready var details_label: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/LeftPanel/ItemDetails
@onready var item_weight: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/LeftPanel/StatsBox/WeightRow/ItemWeight
@onready var item_stack: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/LeftPanel/StatsBox/StackRow/ItemStack
@onready var item_count: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/LeftPanel/StatsBox/InPackRow/ItemCount
@onready var drop_button: Button = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/LeftPanel/DropButton
@onready var crafting_panel: Control = $ConsoleCenter/Console/MainContainer/ContentTabs/Crafting/CraftingPanelContent
@onready var character_preview: Node3D = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/LeftPanel/PreviewPanel/PreviewContainer/PreviewSubViewport/PreviewStage


func _ready() -> void:
	_fill_style = StyleBoxFlat.new()
	_fill_style.corner_radius_top_left = 2
	_fill_style.corner_radius_top_right = 2
	_fill_style.corner_radius_bottom_right = 2
	_fill_style.corner_radius_bottom_left = 2
	_fill_style.bg_color = BRASS_FILL
	load_meter.add_theme_stylebox_override("fill", _fill_style)
	console.pivot_offset_ratio = Vector2(0.5, 0.5)
	_fit_console()

	if not drop_button.pressed.is_connected(_on_drop_button_pressed):
		drop_button.pressed.connect(_on_drop_button_pressed)

	_find_inventory_manager()
	_create_slots()
	_connect_manager()
	refresh()
	call_deferred("_deferred_init")


func _deferred_init() -> void:
	_find_inventory_manager()
	_connect_manager()
	refresh()


func _connect_manager() -> void:
	if inventory_manager != null and inventory_manager.has_signal("inventory_changed"):
		if not inventory_manager.inventory_changed.is_connected(refresh):
			inventory_manager.inventory_changed.connect(refresh)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit_console()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		_set_preview_active(visible)
		if visible:
			play_open_animation()


func _set_preview_active(active: bool) -> void:
	if character_preview == null:
		return
	var viewport := character_preview.get_viewport() as SubViewport
	if viewport != null:
		viewport.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
		)


func _fit_console() -> void:
	if console == null:
		return
	var w := maxf(640.0, minf(1040.0, size.x - 48.0))
	var h := maxf(420.0, minf(620.0, size.y - 48.0))
	console.custom_minimum_size = Vector2(w, h)


func play_open_animation() -> void:
	if console == null or scrim == null:
		return
	if _open_tween != null and _open_tween.is_running():
		_open_tween.kill()

	scrim.modulate.a = 0.0
	console.modulate.a = 0.0
	console.scale = Vector2(0.975, 0.975)

	_open_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(scrim, "modulate:a", 1.0, 0.2)
	_open_tween.tween_property(console, "modulate:a", 1.0, 0.22)
	_open_tween.tween_property(console, "scale", Vector2.ONE, 0.22)


func _find_inventory_manager() -> void:
	var scene := get_tree().current_scene
	if scene != null:
		inventory_manager = scene.find_child("InventoryManager", true, false)
		if inventory_manager != null:
			return
	inventory_manager = get_tree().root.find_child("InventoryManager", true, false)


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

	if is_instance_valid(character_preview) and character_preview.has_method("sync_from_player"):
		character_preview.call("sync_from_player", true)


func _update_slots() -> void:
	if inventory_manager == null or not "inventory_slots" in inventory_manager:
		return

	var data_slots: Array = inventory_manager.inventory_slots
	var used := 0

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
			used += 1
		else:
			slot.clear()

		slot.set_selected(i == selected_slot_index)

	slot_count_label.text = "%d / %d used" % [used, slots.size()]


func _update_weight() -> void:
	if weight_label == null or inventory_manager == null:
		return

	var weight: float = float(inventory_manager.get("total_weight"))
	var capacity: float = float(inventory_manager.get("max_capacity"))
	weight_label.text = "%.1f / %.1f kg" % [weight, capacity]
	load_value_label.text = "%.1f / %.1f kg" % [weight, capacity]
	load_meter.max_value = maxf(capacity, 0.01)
	load_meter.value = weight

	var ratio: float = weight / maxf(capacity, 0.01)
	_fill_style.bg_color = CORAL_FILL if ratio > 0.85 else (AMBER_FILL if ratio > 0.65 else BRASS_FILL)


func _update_details() -> void:
	if details_label == null:
		return

	var entry: Dictionary = {}
	if (
		selected_slot_index >= 0
		and inventory_manager != null
		and selected_slot_index < inventory_manager.inventory_slots.size()
	):
		entry = inventory_manager.inventory_slots[selected_slot_index]

	var item = entry.get("item", null)
	if item == null:
		item_title.text = "Nothing selected"
		item_category.text = "No item selected"
		details_label.text = "Select a slot to inspect an item."
		item_weight.text = "—"
		item_stack.text = "—"
		item_count.text = "—"
		drop_button.disabled = true
		return

	item_title.text = item.name
	item_category.text = item.category
	details_label.text = item.description
	item_weight.text = "%.1f kg" % item.weight
	item_stack.text = "x%d" % item.max_stack
	item_count.text = "x%d" % int(inventory_manager.get_item_quantity(item))
	drop_button.disabled = false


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


func _on_drop_button_pressed() -> void:
	if selected_slot_index < 0 or selected_slot_index >= slots.size():
		return
	_on_slot_dropped(slots[selected_slot_index])
