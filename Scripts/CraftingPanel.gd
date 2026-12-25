
extends Control

@export var recipe_list: VBoxContainer
@export var recipe_name: Label
@export var recipe_description: Label
@export var ingredient_list: VBoxContainer
@export var craft_button: Button

var inventory_manager: Node = null
var selected_recipe: RecipeResource = null


func _ready() -> void:
	_find_ui_nodes()
	_find_inventory_manager()

	if craft_button != null:
		if not craft_button.pressed.is_connected(_on_craft_button_pressed):
			craft_button.pressed.connect(_on_craft_button_pressed)

	if inventory_manager == null:
		push_warning("CraftingPanel: InventoryManager not found.")
		return

	if inventory_manager.has_signal("inventory_changed"):
		if not inventory_manager.inventory_changed.is_connected(update_recipe_details):
			inventory_manager.inventory_changed.connect(update_recipe_details)

	update_recipe_list()


func _find_ui_nodes() -> void:
	if recipe_list == null:
		recipe_list = find_child("RecipeList", true, false) as VBoxContainer

	if recipe_name == null:
		recipe_name = find_child("RecipeName", true, false) as Label

	if recipe_description == null:
		recipe_description = find_child("RecipeDescription", true, false) as Label

	if ingredient_list == null:
		ingredient_list = find_child("IngredientList", true, false) as VBoxContainer

	if craft_button == null:
		craft_button = find_child("CraftButton", true, false) as Button


func _find_inventory_manager() -> void:
	var scene := get_tree().current_scene

	if scene == null:
		return

	inventory_manager = scene.find_child(
		"InventoryManager",
		true,
		false
	)


func update_recipe_list() -> void:
	if recipe_list == null:
		push_warning("CraftingPanel: RecipeList is missing.")
		return

	for child in recipe_list.get_children():
		recipe_list.remove_child(child)
		child.queue_free()

	if inventory_manager == null:
		_find_inventory_manager()

	if inventory_manager == null:
		return

	if not "recipe_registry" in inventory_manager:
		push_warning("CraftingPanel: Recipe registry is missing.")
		return

	for recipe in inventory_manager.recipe_registry.values():
		if recipe is RecipeResource:
			_add_recipe_item(recipe)


func _add_recipe_item(recipe: RecipeResource) -> void:
	var recipe_button := Button.new()
	recipe_button.text = recipe.display_name
	recipe_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	recipe_button.pressed.connect(
		_on_recipe_selected.bind(recipe)
	)

	recipe_list.add_child(recipe_button)


func _on_recipe_selected(recipe: RecipeResource) -> void:
	selected_recipe = recipe
	update_recipe_details()


func update_recipe_details() -> void:
	if selected_recipe == null:
		return

	if recipe_name != null:
		recipe_name.text = selected_recipe.display_name

	if recipe_description != null:
		recipe_description.text = selected_recipe.description

	if ingredient_list != null:
		for child in ingredient_list.get_children():
			ingredient_list.remove_child(child)
			child.queue_free()

		for item_reference in selected_recipe.ingredients:
			var ingredient: ItemResource = _resolve_item(item_reference)
			var required: int = int(
				selected_recipe.ingredients[item_reference]
			)

			if ingredient == null:
				continue

			var row := HBoxContainer.new()

			if ingredient.icon != null:
				var icon := TextureRect.new()
				icon.texture = ingredient.icon
				icon.custom_minimum_size = Vector2(32, 32)
				icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				row.add_child(icon)

			var available: int = 0

			if inventory_manager != null:
				available = inventory_manager.get_item_quantity(ingredient)

			var quantity_label := Label.new()
			quantity_label.text = (
				ingredient.name
				+ "  "
				+ str(available)
				+ " / "
				+ str(required)
			)

			if available < required:
				quantity_label.modulate = Color(1.0, 0.35, 0.3)
			else:
				quantity_label.modulate = Color(0.75, 0.9, 0.7)

			row.add_child(quantity_label)
			ingredient_list.add_child(row)

	if craft_button != null:
		craft_button.disabled = not _has_required_ingredients()


func _has_required_ingredients() -> bool:
	if selected_recipe == null or inventory_manager == null:
		return false

	for item_reference in selected_recipe.ingredients:
		var ingredient: ItemResource = _resolve_item(item_reference)

		if ingredient == null:
			return false

		var required: int = int(
			selected_recipe.ingredients[item_reference]
		)

		if inventory_manager.get_item_quantity(ingredient) < required:
			return false

	return true


func _resolve_item(item_reference) -> ItemResource:
	if item_reference is ItemResource:
		return item_reference

	if item_reference is String:
		if ResourceLoader.exists(item_reference):
			return load(item_reference) as ItemResource

	return null


func _on_craft_button_pressed() -> void:
	if selected_recipe == null or inventory_manager == null:
		return

	if inventory_manager.craft(selected_recipe):
		print("Crafting successful!")
		update_recipe_details()
	else:
		print("Crafting failed!")
		update_recipe_details()
