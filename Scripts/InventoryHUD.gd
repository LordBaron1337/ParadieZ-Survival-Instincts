extends Control

func _ready() -> void:
	# Apply theme to the entire inventory UI
	# Note: Theme loading is disabled due to resource issues
	# theme = preload("res://Themes/InventoryTheme.tres")
	
	_on_inventory_toggled()

func _update_slot(slot_index: int) -> void:
	var inventory_grid = get_node_or_null("MainContainer/MainContent/InventoryPanel/InventoryGrid")
	if inventory_grid == null:
		push_warning("InventoryHUD: InventoryGrid nicht gefunden!")
		return
		
	var slot = inventory_grid.get_node_or_null("ItemSlot_" + str(slot_index))
	var inventory_manager = get_node_or_null("InventoryManager")

	if slot == null or inventory_manager == null:
		push_warning("InventoryHUD: Slot oder InventoryManager nicht gefunden: " + str(slot_index))
		return

	if slot_index < 0 or slot_index >= inventory_manager.inventory_slots.size():
		push_warning("InventoryHUD: Ungültiger Slot-Index: " + str(slot_index))
		return

	var inventory_slot = inventory_manager.inventory_slots[slot_index]

	if inventory_slot["item"] != null:
		slot.set_icon(inventory_slot["item"].icon)
		slot.set_quantity(inventory_slot["quantity"])
	else:
		slot.set_icon(null)
		slot.set_quantity(0)

func _on_item_added(item_data, quantity) -> void:
	var inventory_manager = get_node_or_null("InventoryManager")
	if inventory_manager == null:
		return

	for slot in inventory_manager.inventory_slots:
		if slot["item"] == item_data:
			_update_slot(slot["slot_index"])

func _on_item_removed(item_data, quantity) -> void:
	var inventory_manager = get_node_or_null("InventoryManager")
	if inventory_manager == null:
		return

	for slot in inventory_manager.inventory_slots:
		if slot["item"] == item_data:
			_update_slot(slot["slot_index"])

func _on_weight_updated() -> void:
	var inventory_manager = get_node_or_null("InventoryManager")
	var weight_label = get_node_or_null("MainContainer/HeaderPanel/WeightLabel")

	if inventory_manager == null or weight_label == null:
		return

	weight_label.text = "Weight: " + str(inventory_manager.total_weight) + " kg"

func _on_slot_changed(slot_index: int) -> void:
	_update_slot(slot_index)

func _craft_recipe(recipe_name: String) -> void:
	var crafting_system = get_node_or_null("CraftingSystem")
	var inventory_manager = get_node_or_null("InventoryManager")
	
	if crafting_system == null or inventory_manager == null:
		return
	
	# Check if player can craft this recipe
	var can_craft_result = crafting_system.can_craft(recipe_name, inventory_manager.inventory_items)
	
	if can_craft_result == true:
		# Craft the item
		crafting_system.craft(recipe_name)
		
		# Update UI to reflect changes
		for i in range(40):
			_update_slot(i)
	else:
		# Show error or notification about missing ingredients
		push_warning("Cannot craft " + recipe_name + ": " + str(can_craft_result))

func _on_inventory_toggled() -> void:
	var inventory_manager = get_node_or_null("InventoryManager")

	if inventory_manager == null:
		return

	for i in range(40):
		_update_slot(i)
	
	# Update crafting panel
	_update_crafting_panel()

func _update_crafting_panel() -> void:
	var crafting_system = get_node_or_null("CraftingSystem")
	var crafting_panel_content = get_node_or_null("MainContainer/MainContent/RightPanel/CraftingScroll/CraftingPanelContent")
	
	if crafting_system == null or crafting_panel_content == null:
		return
	
	# Clear existing recipes
	for child in crafting_panel_content.get_children():
		child.queue_free()
	
	# Add recipe buttons for each available recipe
	for recipe_name in crafting_system.recipes.keys():
		var recipe = crafting_system.recipes[recipe_name]
		
		var recipe_button = Button.new()
		recipe_button.text = recipe.name
		recipe_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		
		# Connect button to craft function
		recipe_button.pressed.connect(func(): _craft_recipe(recipe_name))
		
		crafting_panel_content.add_child(recipe_button)
