extends Control

const ITEM_SLOT_SCENE_PATH: String = "res://Scenes/UI/ItemSlot.tscn"
const ItemSlotScript := preload("res://Scripts/ItemSlot.gd")
const EquipmentSlotScript := preload("res://Scripts/EquipmentSlot.gd")

## Equipment panel slots. Each key is an InventoryManager.equip_slot value.
## "left_hand" is the secondary weapon slot, mounted on the left hand by SurvivalEquipSystem.
const EQUIPMENT_SLOTS: Array[Dictionary] = [
	{"key": "head", "label": "Helmet"},
	{"key": "torso", "label": "Chest Armor"},
	{"key": "shoulders", "label": "Shoulder Armor"},
	{"key": "hands", "label": "Gloves"},
	{"key": "legs", "label": "Pants"},
	{"key": "feet", "label": "Boots"},
	{"key": "back", "label": "Backpack"},
	{"key": "right_hand", "label": "Primary Weapon"},
	{"key": "left_hand", "label": "Secondary Weapon"},
	{"key": "forearms", "label": "Forearm Guards"},
	{"key": "leg_armor", "label": "Leg Armor"},
	{"key": "knees", "label": "Knee Pads"},
	{"key": "waist", "label": "Belt"},
	{"key": "sheath", "label": "Knife Sheath"},
	{"key": "pouch", "label": "Tool Pouch"},
	{"key": "bottle", "label": "Water Bottle"},
	{"key": "bedroll", "label": "Bedroll"},
]

const SLOT_SIZE_NORMAL: float = 56.0
const SLOT_SIZE_MEDIUM: float = 52.0
const SLOT_SIZE_COMPACT: float = 40.0
const GRID_GAP: float = 4.0
const MIN_GRID_COLUMNS: int = 4
const MAX_GRID_COLUMNS: int = 12

const ACCENT := Color(0.33, 0.80, 0.74, 1)
const BRASS_FILL := Color(0.89, 0.65, 0.35, 1)
const AMBER_FILL := Color(0.95, 0.62, 0.30, 1)
const CORAL_FILL := Color(0.92, 0.42, 0.38, 1)
const MUTED := Color(0.58, 0.65, 0.67, 1)

const CATEGORY_ALL := "All categories"
const CATEGORY_OPTIONS: Array[String] = [
	"All categories", "Resource", "Tool", "Weapon", "Clothing", "Gear", "Equipment", "Armor", "Material"
]
const SORT_MODES: Array[String] = ["name_az", "name_za", "weight", "category", "stack"]
const SORT_LABELS: Array[String] = ["Name A–Z", "Name Z–A", "Heaviest", "Category", "Stack size"]

var inventory_manager: Node = null
var slots: Array = []
var selected_slot_index: int = -1

var _fill_style: StyleBoxFlat = null
var _open_tween: Tween = null
var _search_text: String = ""
var _category_filter: String = CATEGORY_ALL
var _current_slot_side: float = SLOT_SIZE_NORMAL
var equipment_slots: Dictionary = {}
var selected_equipment_slot: String = ""
var _feedback_token: int = 0

@onready var scrim: ColorRect = $Scrim
@onready var console: PanelContainer = $ConsoleCenter/Console
@onready var content_tabs: TabContainer = $ConsoleCenter/Console/MainContainer/ContentTabs
@onready var inventory_grid: GridContainer = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/InventoryVBox/GridScroll/InventoryGrid
@onready var grid_scroll: ScrollContainer = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/InventoryVBox/GridScroll
@onready var weight_label: Label = $ConsoleCenter/Console/MainContainer/HeaderPanel/WeightColumn/WeightLabel
@onready var load_value_label: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/InventoryVBox/LoadPanel/LoadVBox/LoadRow/LoadValueLabel
@onready var load_meter: ProgressBar = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/InventoryVBox/LoadPanel/LoadVBox/LoadMeter
@onready var slot_count_label: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/InventoryVBox/GridHeader/SlotCountLabel
@onready var search_box: LineEdit = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/InventoryVBox/Toolbar/SearchBox
@onready var category_filter: OptionButton = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/InventoryVBox/Toolbar/FilterRow/CategoryFilter
@onready var sort_button: OptionButton = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/InventoryPanel/InventoryVBox/Toolbar/FilterRow/SortButton
@onready var details_eyebrow: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/DetailsEyebrow
@onready var item_category: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/CategoryChip/ItemCategory
@onready var item_title: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/ItemTitle
@onready var item_rarity: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/ItemRarity
@onready var details_label: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/ItemDetails
@onready var item_weight: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/StatsBox/WeightRow/ItemWeight
@onready var item_stack: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/StatsBox/StackRow/ItemStack
@onready var item_count: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/StatsBox/InPackRow/ItemCount
@onready var item_durability: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/StatsBox/DurabilityRow/ItemDurability
@onready var item_traits: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/ItemTraits
@onready var drop_button: Button = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/ActionRow/DropButton
@onready var equip_button: Button = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/ActionRow/EquipButton
@onready var equipped_title: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/EquippedHeader/EquippedTitle
@onready var equipped_count_label: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/EquippedHeader/EquippedCount
@onready var equipped_list: VBoxContainer = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/DetailsPanel/DetailsVBox/EquippedScroll/EquippedList
@onready var equipment_list: VBoxContainer = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/EquipmentPanel/EquipmentVBox/EquipmentScroll/EquipmentList
@onready var equipment_count_label: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/EquipmentPanel/EquipmentVBox/EquipmentHeader/EquipmentCount
@onready var equipment_feedback: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/EquipmentPanel/EquipmentVBox/EquipmentFeedback
@onready var preview_status_label: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/PreviewPanel/PreviewFrame/PreviewBottomBar/PreviewStatus
@onready var preview_caption_label: Label = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/PreviewPanel/PreviewFrame/PreviewTop/PreviewCaption
@onready var crafting_panel: Control = $ConsoleCenter/Console/MainContainer/ContentTabs/Crafting/CraftingPanelContent
@onready var character_preview: Node3D = $ConsoleCenter/Console/MainContainer/ContentTabs/Backpack/PreviewPanel/PreviewFrame/PreviewContainer/PreviewSubViewport/PreviewStage


func _ready() -> void:
	_fill_style = StyleBoxFlat.new()
	_fill_style.corner_radius_top_left = 2
	_fill_style.corner_radius_top_right = 2
	_fill_style.corner_radius_bottom_right = 2
	_fill_style.corner_radius_bottom_left = 2
	_fill_style.bg_color = ACCENT
	load_meter.add_theme_stylebox_override("fill", _fill_style)
	console.pivot_offset_ratio = Vector2(0.5, 0.5)
	_setup_toolbar()
	_build_equipment_slots()
	_fit_console()

	if not drop_button.pressed.is_connected(_on_drop_button_pressed):
		drop_button.pressed.connect(_on_drop_button_pressed)
	if equip_button != null and not equip_button.pressed.is_connected(_on_equip_button_pressed):
		equip_button.pressed.connect(_on_equip_button_pressed)

	_find_inventory_manager()
	_create_slots()
	_connect_manager()
	refresh()
	call_deferred("_deferred_init")


func _deferred_init() -> void:
	_find_inventory_manager()
	_connect_manager()
	refresh()
	_update_grid_columns()


func _setup_toolbar() -> void:
	if content_tabs != null:
		if content_tabs.get_tab_count() > 0:
			content_tabs.set_tab_title(0, "BACKPACK")
		if content_tabs.get_tab_count() > 1:
			content_tabs.set_tab_title(1, "CRAFTING")

	if category_filter != null:
		category_filter.clear()
		for option in CATEGORY_OPTIONS:
			category_filter.add_item(option)
		category_filter.select(0)
		category_filter.tooltip_text = "Filter items by category"
		if not category_filter.item_selected.is_connected(_on_category_selected):
			category_filter.item_selected.connect(_on_category_selected)

	if sort_button != null:
		sort_button.clear()
		for label in SORT_LABELS:
			sort_button.add_item(label)
		sort_button.select(0)
		sort_button.tooltip_text = "Rearrange the backpack"
		if not sort_button.item_selected.is_connected(_on_sort_selected):
			sort_button.item_selected.connect(_on_sort_selected)

	if search_box != null:
		search_box.placeholder_text = "Search items…"
		search_box.clear_button_enabled = true
		if not search_box.text_changed.is_connected(_on_search_changed):
			search_box.text_changed.connect(_on_search_changed)


func _connect_manager() -> void:
	if inventory_manager == null:
		return
	for signal_name in ["inventory_changed", "inventory_updated", "equipment_changed"]:
		if inventory_manager.has_signal(signal_name):
			if not inventory_manager.is_connected(signal_name, refresh):
				inventory_manager.connect(signal_name, refresh)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit_console()
		_update_grid_columns.call_deferred()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		_set_preview_active(visible)
		if visible:
			play_open_animation()
			_update_grid_columns.call_deferred()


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
	var w := clampf(size.x - 56.0, 760.0, 1380.0)
	var h := clampf(size.y - 56.0, 460.0, 800.0)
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
	_sync_slots()


## Match the grid widgets to InventoryManager.inventory_slots (set by the backpack).
func _sync_slots() -> void:
	if inventory_grid == null:
		push_error("InventoryHUD: InventoryGrid nicht gefunden!")
		return

	var target := 0
	if inventory_manager != null and "inventory_slots" in inventory_manager:
		target = inventory_manager.inventory_slots.size()
	if target <= 0:
		return

	if slots.size() != target:
		var packed_slot := load(ITEM_SLOT_SCENE_PATH) as PackedScene
		if packed_slot == null:
			push_error("InventoryHUD: ItemSlot.tscn konnte nicht geladen werden!")
			return

		while slots.size() < target:
			var index := slots.size()
			var slot := packed_slot.instantiate() as Panel
			if slot == null:
				break
			slot.name = "ItemSlot_" + str(index)
			slot.set("slot_index", index)
			inventory_grid.add_child(slot)
			if slot.has_signal("item_selected"):
				slot.connect("item_selected", _on_slot_selected)
			if slot.has_signal("item_dropped"):
				slot.connect("item_dropped", _on_slot_dropped)
			if slot.has_signal("item_move_requested"):
				slot.connect("item_move_requested", _on_slot_move_requested)
			if slot.has_signal("equipment_unequip_requested"):
				slot.connect("equipment_unequip_requested", _on_equipment_unequip_to_inventory)
			slots.append(slot)

		while slots.size() > target:
			var extra: Panel = slots.pop_back()
			if is_instance_valid(extra):
				inventory_grid.remove_child(extra)
				extra.queue_free()

		_layout_slots(target)


## Shrink the slot boxes for the larger backpack grids so the grid stays in the panel.
func _layout_slots(count: int) -> void:
	var side := SLOT_SIZE_NORMAL
	if count > 48:
		side = SLOT_SIZE_COMPACT
	elif count > 40:
		side = SLOT_SIZE_MEDIUM
	_current_slot_side = side
	for slot in slots:
		if is_instance_valid(slot):
			(slot as Panel).custom_minimum_size = Vector2(side, side)
	_update_grid_columns.call_deferred()


## Fit as many slot columns as the panel width allows.
func _update_grid_columns() -> void:
	if inventory_grid == null or grid_scroll == null:
		return
	var side := _current_slot_side
	var available := grid_scroll.size.x
	if available <= side:
		available = 420.0
	var columns := int(floor((available + GRID_GAP) / (side + GRID_GAP)))
	columns = clampi(columns, MIN_GRID_COLUMNS, MAX_GRID_COLUMNS)
	if inventory_grid.columns != columns:
		inventory_grid.columns = columns


func refresh() -> void:
	if inventory_manager == null:
		_find_inventory_manager()

	_sync_slots()
	_update_slots()
	_update_weight()
	_update_equipment_panel()
	_update_details()

	if is_instance_valid(crafting_panel):
		if crafting_panel.has_method("update_recipe_list"):
			crafting_panel.call("update_recipe_list")
		if crafting_panel.has_method("update_recipe_details"):
			crafting_panel.call("update_recipe_details")

	_update_grid_columns.call_deferred()

	if is_instance_valid(character_preview) and character_preview.has_method("sync_from_player"):
		character_preview.call("sync_from_player", true)


func _is_filter_active() -> bool:
	return not _search_text.strip_edges().is_empty() or _category_filter != CATEGORY_ALL


func _matches_filter(item: ItemResource) -> bool:
	if item == null:
		return false
	if _category_filter != CATEGORY_ALL and item.category != _category_filter:
		return false
	var query := _search_text.strip_edges().to_lower()
	if query.is_empty():
		return true
	return (
		item.name.to_lower().contains(query)
		or item.category.to_lower().contains(query)
		or item.description.to_lower().contains(query)
	)


func _update_slots() -> void:
	if inventory_manager == null or not "inventory_slots" in inventory_manager:
		return

	var data_slots: Array = inventory_manager.inventory_slots
	var used := 0
	var filter_active := _is_filter_active()

	for i in range(slots.size()):
		var slot: Panel = slots[i]
		if slot == null or not is_instance_valid(slot):
			continue

		if i >= data_slots.size():
			slot.clear()
			slot.visible = false
			continue

		var entry: Dictionary = data_slots[i]
		var item = entry.get("item", null)
		var quantity: int = int(entry.get("quantity", 0))
		var has_item := item != null and item is ItemResource
		if has_item:
			used += 1

		var show_slot := true
		if filter_active:
			show_slot = has_item and _matches_filter(item)

		slot.visible = show_slot
		if not show_slot:
			slot.clear()
			slot.set_selected(false)
			continue

		if has_item:
			slot.set_item(item, quantity)
		else:
			slot.clear()

		slot.set_selected(i == selected_slot_index)

	slot_count_label.text = "%d / %d used" % [used, data_slots.size()]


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

	if not selected_equipment_slot.is_empty():
		_update_equipment_details()
		return
	if details_eyebrow != null:
		details_eyebrow.text = "ITEM DETAILS"
	if equipped_title != null:
		equipped_title.text = "EQUIPPED"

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
		if item_rarity != null:
			item_rarity.text = "—"
			item_rarity.add_theme_color_override("font_color", MUTED)
		details_label.text = "Select a slot to inspect an item."
		item_weight.text = "—"
		item_stack.text = "—"
		item_count.text = "—"
		if item_durability != null:
			item_durability.text = "—"
		if item_traits != null:
			item_traits.text = "Equip or carry gear to see its survival traits."
		drop_button.disabled = true
		_update_equip_button(null)
		_update_equipped_list()
		return

	item_title.text = item.name
	item_category.text = item.category
	details_label.text = item.description
	item_weight.text = "%.1f kg" % item.weight
	item_stack.text = "x%d" % item.max_stack
	item_count.text = "x%d" % int(inventory_manager.get_item_quantity(item))

	var tier: int = ItemSlotScript.rarity_for(item)
	if item_rarity != null:
		item_rarity.text = ItemSlotScript.rarity_name(tier).to_upper()
		item_rarity.add_theme_color_override("font_color", ItemSlotScript.rarity_color(tier))

	if item is SurvivalItemResource:
		var survival_item := item as SurvivalItemResource
		if item_durability != null:
			item_durability.text = str(survival_item.durability) if survival_item.durability > 0 else "—"
		var traits: Array[String] = []
		if survival_item.warmth > 0.0:
			traits.append("Warmth +%d" % int(round(survival_item.warmth)))
		if survival_item.protection > 0.0:
			traits.append("Protection +%d" % int(round(survival_item.protection)))
		if survival_item.storage_space > 0:
			traits.append("Storage +%d slots" % survival_item.storage_space)
		if not survival_item.equip_slot.is_empty():
			traits.append("Equip slot: " + survival_item.equip_slot.capitalize())
		if item_traits != null:
			item_traits.text = (
				"  ·  ".join(PackedStringArray(traits))
				if not traits.is_empty()
				else "No special traits."
			)
	else:
		if item_durability != null:
			item_durability.text = "—"
		if item_traits != null:
			item_traits.text = "Crafting material."

	drop_button.disabled = false
	_update_equip_button(item)
	_update_equipped_list()


func _update_equip_button(item) -> void:
	if equip_button == null:
		return
	equip_button.disabled = true
	equip_button.text = "Equip"
	if item == null or not (item is SurvivalItemResource) or inventory_manager == null:
		return
	var slot := String(item.get("equip_slot"))
	if slot.is_empty():
		return
	equip_button.disabled = false
	equip_button.text = "Unequip" if not _equipped_slot_of(item).is_empty() else "Equip"


func _equipped_row_style(rarity: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.095, 0.11, 0.88)
	style.border_width_left = 2
	style.border_color = Color(rarity.r, rarity.g, rarity.b, 0.70)
	style.content_margin_left = 8.0
	style.content_margin_top = 4.0
	style.content_margin_right = 8.0
	style.content_margin_bottom = 4.0
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_right = 3
	style.corner_radius_bottom_left = 3
	return style


func _update_equipped_list() -> void:
	if equipped_list == null:
		return

	for child in equipped_list.get_children():
		equipped_list.remove_child(child)
		child.queue_free()

	var equipped: Dictionary = {}
	if inventory_manager != null and "equipped_items" in inventory_manager:
		equipped = inventory_manager.get("equipped_items")

	var keys: Array = equipped.keys()
	keys.sort()
	var equipped_count := 0

	for key in keys:
		var item = equipped[key]
		if not (item is ItemResource):
			continue
		equipped_count += 1

		var rarity := ItemSlotScript.rarity_color(ItemSlotScript.rarity_for(item))
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _equipped_row_style(rarity))
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 7)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(hbox)

		if item.icon != null:
			var icon := TextureRect.new()
			icon.texture = item.icon
			icon.custom_minimum_size = Vector2(20, 20)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hbox.add_child(icon)

		var slot_label := Label.new()
		slot_label.text = _slot_display_name(String(key)).to_upper()
		slot_label.custom_minimum_size = Vector2(50, 0)
		slot_label.add_theme_font_size_override("font_size", 10)
		slot_label.add_theme_color_override("font_color", MUTED)
		slot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(slot_label)

		var name_label := Label.new()
		name_label.text = item.name
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.clip_text = true
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.add_theme_color_override("font_color", Color(0.90, 0.92, 0.90, 1))
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(name_label)

		var weight_label_small := Label.new()
		weight_label_small.text = "%.1f kg" % item.weight
		weight_label_small.add_theme_font_size_override("font_size", 11)
		weight_label_small.add_theme_color_override("font_color", MUTED)
		weight_label_small.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(weight_label_small)

		equipped_list.add_child(row)

	if equipped_count == 0:
		var empty_label := Label.new()
		empty_label.text = "Nothing equipped."
		empty_label.add_theme_font_size_override("font_size", 12)
		empty_label.add_theme_color_override("font_color", MUTED)
		equipped_list.add_child(empty_label)

	if equipped_count_label != null:
		equipped_count_label.text = "%d equipped" % equipped_count

	if preview_status_label != null:
		if equipped_count == 0:
			preview_status_label.text = "No gear equipped  ·  Preview updates live"
		else:
			preview_status_label.text = "%d equipped  ·  Preview updates live" % equipped_count


## --------------------------------------------------------------------------
## Equipment panel
## --------------------------------------------------------------------------

func _build_equipment_slots() -> void:
	if equipment_list == null:
		return
	for child in equipment_list.get_children():
		equipment_list.remove_child(child)
		child.queue_free()
	equipment_slots.clear()

	for def in EQUIPMENT_SLOTS:
		var key := String(def["key"])
		var widget = EquipmentSlotScript.new()
		widget.name = "EquipSlot_" + key
		widget.setup(key, String(def["label"]))
		widget.slot_selected.connect(_on_equipment_slot_selected)
		widget.equip_drop_requested.connect(_on_equipment_drop)
		equipment_list.add_child(widget)
		equipment_slots[key] = widget


func _equipped() -> Dictionary:
	if inventory_manager != null and "equipped_items" in inventory_manager:
		var value = inventory_manager.get("equipped_items")
		if value is Dictionary:
			return value
	return {}


func _equipped_slot_of(item) -> String:
	if item == null:
		return ""
	var equipped := _equipped()
	for key in equipped.keys():
		if equipped[key] == item:
			return String(key)
	return ""


func _slot_display_name(slot_key: String) -> String:
	for def in EQUIPMENT_SLOTS:
		if String(def["key"]) == slot_key:
			return String(def["label"])
	return slot_key.replace("_", " ").capitalize()


func _is_equipment_slot_key(slot_key: String) -> bool:
	for def in EQUIPMENT_SLOTS:
		if String(def["key"]) == slot_key:
			return true
	return false


## True when the item can go into the given equipment slot.
## The secondary weapon slot (left_hand) accepts right-hand weapons and tools.
func _is_compatible(item, slot_key: String, ignore_slot: String = "") -> bool:
	if not (item is SurvivalItemResource) or not _is_equipment_slot_key(slot_key):
		return false
	var item_slot := String(item.get("equip_slot"))
	if item_slot.is_empty():
		return false
	if slot_key == "left_hand":
		if item_slot != "right_hand":
			return false
	elif item_slot != slot_key:
		return false
	var equipped := _equipped()
	# One item cannot fill both hands. A drag from the other hand (ignore_slot) is a swap.
	if slot_key == "right_hand" and ignore_slot != "left_hand" and equipped.get("left_hand", null) == item:
		return false
	if slot_key == "left_hand" and ignore_slot != "right_hand" and equipped.get("right_hand", null) == item:
		return false
	return true


func _update_equipment_selection() -> void:
	for key in equipment_slots.keys():
		var widget = equipment_slots[key]
		if is_instance_valid(widget):
			widget.set_selected(String(key) == selected_equipment_slot)


func _update_equipment_panel() -> void:
	if equipment_slots.is_empty():
		return
	var equipped := _equipped()
	var equipped_count := 0
	for def in EQUIPMENT_SLOTS:
		var key := String(def["key"])
		var widget = equipment_slots.get(key, null)
		if widget == null or not is_instance_valid(widget):
			continue
		var item = equipped.get(key, null)
		if not (item is ItemResource):
			item = null
		if item != null:
			equipped_count += 1
		widget.set_item(item)
		widget.set_selected(key == selected_equipment_slot)
	if equipment_count_label != null:
		equipment_count_label.text = "%d / %d" % [equipped_count, EQUIPMENT_SLOTS.size()]
	if preview_status_label != null:
		if equipped_count == 0:
			preview_status_label.text = "No gear equipped  ·  Preview updates live"
		else:
			preview_status_label.text = "%d equipped  ·  Preview updates live" % equipped_count


func _on_equipment_slot_selected(slot_key: String) -> void:
	if selected_equipment_slot == slot_key:
		selected_equipment_slot = ""
	else:
		selected_equipment_slot = slot_key
	selected_slot_index = -1
	for i in range(slots.size()):
		if is_instance_valid(slots[i]):
			slots[i].set_selected(false)
	_update_equipment_selection()
	_update_details()


func _on_equipment_drop(payload: Dictionary, target_key: String) -> void:
	if inventory_manager == null:
		return
	if bool(payload.get("item_slot", false)):
		var index := int(payload.get("source_index", -1))
		if index < 0 or index >= inventory_manager.inventory_slots.size():
			return
		var item = inventory_manager.inventory_slots[index].get("item", null)
		if item == null or not (item is ItemResource):
			return
		_try_equip_item_to_slot(item, target_key)
		return
	if bool(payload.get("equipment_slot", false)):
		var source_key := String(payload.get("slot_key", ""))
		if source_key.is_empty() or source_key == target_key:
			return
		var item = _equipped().get(source_key, null)
		if not (item is ItemResource):
			return
		_try_equip_item_to_slot(item, target_key, source_key)


func _try_equip_item_to_slot(item, target_key: String, source_key: String = "") -> bool:
	if inventory_manager == null or not (item is ItemResource):
		return false
	var target_label := _slot_display_name(target_key)
	var equipped := _equipped()
	if not _is_compatible(item, target_key, source_key):
		var other_key := ""
		if target_key == "left_hand" and equipped.get("right_hand", null) == item:
			other_key = "right_hand"
		elif target_key == "right_hand" and equipped.get("left_hand", null) == item:
			other_key = "left_hand"
		if not other_key.is_empty():
			_show_feedback(
				"%s is already equipped as %s." % [item.name, _slot_display_name(other_key)],
				true
			)
		else:
			_show_feedback(
				"%s cannot be equipped in the %s slot." % [item.name, target_label],
				true
			)
		return false

	if source_key == "" and equipped.get(target_key, null) == item:
		selected_equipment_slot = target_key
		_show_feedback("%s is already equipped in this slot." % item.name, true)
		return false

	selected_equipment_slot = target_key
	selected_slot_index = -1
	if source_key != "":
		var old_target = equipped.get(target_key, null)
		if old_target == item:
			return false
		inventory_manager.set_equipped_item(target_key, item)
		if old_target is ItemResource and old_target != null and _is_compatible(old_target, source_key):
			inventory_manager.set_equipped_item(source_key, old_target)
		else:
			inventory_manager.set_equipped_item(source_key, null)
	else:
		inventory_manager.set_equipped_item(target_key, item)

	for i in range(slots.size()):
		if is_instance_valid(slots[i]):
			slots[i].set_selected(false)
	_show_feedback("Equipped %s in %s." % [item.name, target_label], false)
	refresh()
	return true


func _unequip_equipment_slot(slot_key: String) -> void:
	if inventory_manager == null:
		return
	var item = _equipped().get(slot_key, null)
	if not (item is ItemResource):
		return
	inventory_manager.set_equipped_item(slot_key, null)
	_show_feedback("Unequipped %s." % item.name, false)
	refresh()


func _on_equipment_unequip_to_inventory(slot_key: String, _target_index: int) -> void:
	if inventory_manager == null:
		return
	var item = _equipped().get(slot_key, null)
	if not (item is ItemResource):
		return
	inventory_manager.set_equipped_item(slot_key, null)
	_show_feedback("Unequipped %s." % item.name, false)
	refresh()


func _on_compatible_equip_pressed(item, slot_key: String) -> void:
	_try_equip_item_to_slot(item, slot_key)


func _show_feedback(message: String, is_error: bool) -> void:
	if equipment_feedback == null:
		return
	_feedback_token += 1
	var token := _feedback_token
	equipment_feedback.text = message
	equipment_feedback.add_theme_color_override("font_color", CORAL_FILL if is_error else ACCENT)
	await get_tree().create_timer(3.5).timeout
	if not is_instance_valid(self) or not is_instance_valid(equipment_feedback):
		return
	if token == _feedback_token:
		equipment_feedback.text = ""


func _compatible_inventory_items(slot_key: String) -> Array:
	var result: Array = []
	if inventory_manager == null or not "inventory_slots" in inventory_manager:
		return result
	var seen: Dictionary = {}
	for entry in inventory_manager.inventory_slots:
		var item = entry.get("item", null)
		if not (item is ItemResource) or int(entry.get("quantity", 0)) <= 0:
			continue
		if seen.has(item):
			continue
		if _is_compatible(item, slot_key):
			seen[item] = true
			result.append(item)
	result.sort_custom(func(a, b): return a.name.to_lower() < b.name.to_lower())
	return result


func _update_equipment_details() -> void:
	var key := selected_equipment_slot
	var label := _slot_display_name(key)
	var equipped := _equipped()
	var item = equipped.get(key, null)
	if not (item is ItemResource):
		item = null

	if details_eyebrow != null:
		details_eyebrow.text = "EQUIPMENT SLOT"
	if equipped_title != null:
		equipped_title.text = "COMPATIBLE ITEMS"

	if item == null:
		item_title.text = "Empty " + label
		item_category.text = label.to_upper()
		if item_rarity != null:
			item_rarity.text = "—"
			item_rarity.add_theme_color_override("font_color", MUTED)
		details_label.text = "Nothing equipped here. Pick a compatible item from your backpack below."
		item_weight.text = "—"
		item_stack.text = "—"
		item_count.text = "—"
		if item_durability != null:
			item_durability.text = "—"
		if item_traits != null:
			item_traits.text = "Drag a compatible item here or choose one from the list."
		drop_button.disabled = true
		equip_button.disabled = true
		equip_button.text = "Equip"
		_update_compatible_list(key, null)
		return

	if details_eyebrow != null:
		details_eyebrow.text = "EQUIPMENT SLOT  ·  EQUIPPED"
	item_title.text = item.name
	item_category.text = label.to_upper()
	details_label.text = item.description
	item_weight.text = "%.1f kg" % item.weight
	item_stack.text = "x%d" % item.max_stack
	var quantity := 1
	if inventory_manager != null:
		quantity = maxi(int(inventory_manager.get_item_quantity(item)), 1)
	item_count.text = "x%d" % quantity

	var tier: int = ItemSlotScript.rarity_for(item)
	if item_rarity != null:
		item_rarity.text = ItemSlotScript.rarity_name(tier).to_upper()
		item_rarity.add_theme_color_override("font_color", ItemSlotScript.rarity_color(tier))

	if item is SurvivalItemResource:
		var survival_item := item as SurvivalItemResource
		if item_durability != null:
			item_durability.text = (
				"%d / %d" % [survival_item.durability, survival_item.durability]
				if survival_item.durability > 0
				else "—"
			)
		var traits: Array[String] = []
		if survival_item.warmth > 0.0:
			traits.append("Warmth +%d" % int(round(survival_item.warmth)))
		if survival_item.protection > 0.0:
			traits.append("Protection +%d" % int(round(survival_item.protection)))
		if survival_item.storage_space > 0:
			traits.append("Storage +%d slots" % survival_item.storage_space)
		if item_traits != null:
			item_traits.text = (
				"  ·  ".join(PackedStringArray(traits))
				if not traits.is_empty()
				else "No special traits."
			)
	else:
		if item_durability != null:
			item_durability.text = "—"
		if item_traits != null:
			item_traits.text = "No special traits."

	drop_button.disabled = true
	equip_button.disabled = false
	equip_button.text = "Unequip"
	_update_compatible_list(key, item)


func _update_compatible_list(slot_key: String, equipped_item) -> void:
	if equipped_list == null:
		return
	for child in equipped_list.get_children():
		equipped_list.remove_child(child)
		child.queue_free()

	var items := _compatible_inventory_items(slot_key)
	var available := 0
	for item in items:
		if item != equipped_item:
			available += 1
		var rarity := ItemSlotScript.rarity_color(ItemSlotScript.rarity_for(item))
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _equipped_row_style(rarity))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		row.add_child(hbox)

		if item.icon != null:
			var icon := TextureRect.new()
			icon.texture = item.icon
			icon.custom_minimum_size = Vector2(22, 22)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hbox.add_child(icon)

		var name_label := Label.new()
		name_label.text = item.name
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.clip_text = true
		name_label.add_theme_font_size_override("font_size", 11)
		name_label.add_theme_color_override("font_color", Color(0.90, 0.92, 0.90, 1))
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(name_label)

		var equip_one := Button.new()
		equip_one.custom_minimum_size = Vector2(52, 22)
		equip_one.focus_mode = Control.FOCUS_NONE
		equip_one.add_theme_font_size_override("font_size", 10)
		if item == equipped_item:
			equip_one.text = "Worn"
			equip_one.disabled = true
		else:
			equip_one.text = "Equip"
			equip_one.pressed.connect(_on_compatible_equip_pressed.bind(item, slot_key))
		hbox.add_child(equip_one)

		equipped_list.add_child(row)

	if items.is_empty():
		var empty_label := Label.new()
		empty_label.text = "No compatible items in your backpack."
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_label.add_theme_font_size_override("font_size", 11)
		empty_label.add_theme_color_override("font_color", MUTED)
		equipped_list.add_child(empty_label)

	if equipped_count_label != null:
		equipped_count_label.text = "%d available" % available


func _find_equip_system() -> Node:
	var scene := get_tree().current_scene
	if scene != null:
		var player := scene.find_child("Player", true, false)
		if player != null:
			var equip := player.get_node_or_null("SurvivalEquip")
			if equip != null:
				return equip
	return get_tree().root.find_child("SurvivalEquip", true, false)


func _on_equip_button_pressed() -> void:
	if inventory_manager == null:
		return
	if not selected_equipment_slot.is_empty():
		_unequip_equipment_slot(selected_equipment_slot)
		return
	if selected_slot_index < 0:
		return
	if selected_slot_index >= inventory_manager.inventory_slots.size():
		return
	var entry: Dictionary = inventory_manager.inventory_slots[selected_slot_index]
	var item = entry.get("item", null)
	if not (item is SurvivalItemResource):
		return
	var slot := String(item.get("equip_slot"))
	if slot.is_empty():
		return
	var equip_system := _find_equip_system()
	if equip_system == null:
		return
	var equipped_slot := _equipped_slot_of(item)
	if not equipped_slot.is_empty():
		equip_system.call("unequip_slot", equipped_slot)
		_show_feedback("Unequipped %s." % item.name, false)
	else:
		equip_system.call("equip_item", item)
		_show_feedback("Equipped %s in %s." % [item.name, _slot_display_name(slot)], false)
	refresh()


func _on_slot_selected(slot: Panel) -> void:
	var index: int = int(slot.get("slot_index"))
	selected_slot_index = -1 if selected_slot_index == index else index
	selected_equipment_slot = ""

	for i in range(slots.size()):
		if is_instance_valid(slots[i]):
			slots[i].set_selected(i == selected_slot_index)
	_update_equipment_selection()
	_update_details()


func _on_slot_move_requested(from_index: int, to_index: int) -> void:
	if inventory_manager == null or not inventory_manager.has_method("move_item"):
		return
	var moved: bool = inventory_manager.move_item(from_index, to_index)
	if not moved:
		return
	if selected_slot_index == from_index:
		selected_slot_index = to_index
	refresh()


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
	if (
		item is SurvivalItemResource
		and inventory_manager.get_item_quantity(item) <= 0
	):
		var equipped_slot := _equipped_slot_of(item)
		if not equipped_slot.is_empty():
			var equip_system := _find_equip_system()
			if equip_system != null:
				equip_system.call("unequip_slot", equipped_slot)
			elif inventory_manager != null:
				inventory_manager.set_equipped_item(equipped_slot, null)
	refresh()


func _on_drop_button_pressed() -> void:
	if selected_slot_index < 0 or selected_slot_index >= slots.size():
		return
	_on_slot_dropped(slots[selected_slot_index])


func _on_search_changed(new_text: String) -> void:
	_search_text = new_text
	_update_slots()


func _on_category_selected(index: int) -> void:
	if index >= 0 and index < CATEGORY_OPTIONS.size():
		_category_filter = CATEGORY_OPTIONS[index]
	else:
		_category_filter = CATEGORY_ALL
	_update_slots()


func _on_sort_selected(index: int) -> void:
	if index < 0 or index >= SORT_MODES.size():
		return
	if inventory_manager == null or not inventory_manager.has_method("sort_inventory"):
		return
	selected_slot_index = -1
	inventory_manager.call("sort_inventory", SORT_MODES[index])
	refresh()
