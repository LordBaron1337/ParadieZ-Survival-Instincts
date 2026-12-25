extends Control

const PARCHMENT := Color(0.90, 0.92, 0.90, 1)
const ASH := Color(0.52, 0.58, 0.60, 1)
const CORAL := Color(0.33, 0.80, 0.74, 1)
const MOSS := Color(0.50, 0.82, 0.60, 1)

@export var recipe_list: VBoxContainer
@export var recipe_name: Label
@export var recipe_description: Label
@export var ingredient_list: VBoxContainer
@export var craft_button: Button

var inventory_manager: Node = null
var selected_recipe: RecipeResource = null
var _recipe_buttons: Dictionary = {}
var _built_recipe_ids: String = ""


func _ready() -> void:
	_find_ui_nodes()
	_find_inventory_manager()

	if craft_button != null:
		if not craft_button.pressed.is_connected(_on_craft_button_pressed):
			craft_button.pressed.connect(_on_craft_button_pressed)

	if inventory_manager == null:
		return

	if inventory_manager.has_signal("inventory_changed"):
		if not inventory_manager.inventory_changed.is_connected(_on_inventory_changed):
			inventory_manager.inventory_changed.connect(_on_inventory_changed)

	update_recipe_list()
	call_deferred("_deferred_init")


func _deferred_init() -> void:
	if inventory_manager == null:
		_find_inventory_manager()
		if inventory_manager != null:
			if inventory_manager.has_signal("inventory_changed"):
				if not inventory_manager.inventory_changed.is_connected(_on_inventory_changed):
					inventory_manager.inventory_changed.connect(_on_inventory_changed)
			update_recipe_list()
			update_recipe_details()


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
	if scene != null:
		inventory_manager = scene.find_child("InventoryManager", true, false)
		if inventory_manager != null:
			return
	inventory_manager = get_tree().root.find_child("InventoryManager", true, false)


func _on_inventory_changed() -> void:
	_refresh_recipe_buttons()
	update_recipe_details()


func update_recipe_list() -> void:
	if recipe_list == null:
		push_warning("CraftingPanel: RecipeList is missing.")
		return

	for child in recipe_list.get_children():
		recipe_list.remove_child(child)
		child.queue_free()
	_recipe_buttons.clear()

	if inventory_manager == null:
		_find_inventory_manager()

	if inventory_manager == null:
		return

	if not "recipe_registry" in inventory_manager:
		push_warning("CraftingPanel: Recipe registry is missing.")
		return

	var registry: Dictionary = inventory_manager.recipe_registry
	var ids: Array = registry.keys()
	ids.sort()
	var signature: String = str(ids)
	if signature == _built_recipe_ids and not _recipe_buttons.is_empty():
		_refresh_recipe_buttons()
		update_recipe_details()
		return

	_built_recipe_ids = signature
	for recipe in registry.values():
		if recipe is RecipeResource:
			_add_recipe_item(recipe)

	if selected_recipe == null and not _recipe_buttons.is_empty():
		selected_recipe = _recipe_buttons.keys()[0] as RecipeResource

	_refresh_recipe_buttons()
	update_recipe_details()


func _add_recipe_item(recipe: RecipeResource) -> void:
	var recipe_button := Button.new()
	recipe_button.text = "  " + recipe.display_name
	recipe_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	recipe_button.custom_minimum_size = Vector2(0, 36)
	recipe_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipe_button.pressed.connect(_on_recipe_selected.bind(recipe))
	recipe_list.add_child(recipe_button)
	_recipe_buttons[recipe] = recipe_button


func _refresh_recipe_buttons() -> void:
	for recipe in _recipe_buttons.keys():
		var button: Button = _recipe_buttons[recipe]
		if not is_instance_valid(button):
			continue
		var craftable := _can_craft(recipe)
		var is_current: bool = selected_recipe == recipe
		button.add_theme_color_override("font_color", CORAL if is_current else (PARCHMENT if craftable else ASH))
		button.add_theme_color_override("font_hover_color", PARCHMENT)
		if is_current:
			var active := StyleBoxFlat.new()
			active.bg_color = Color(0.10, 0.16, 0.17, 1)
			active.border_width_left = 2
			active.border_color = CORAL
			active.content_margin_left = 12.0
			active.content_margin_top = 7.0
			active.content_margin_right = 10.0
			active.content_margin_bottom = 7.0
			active.corner_radius_top_left = 4
			active.corner_radius_top_right = 4
			active.corner_radius_bottom_right = 4
			active.corner_radius_bottom_left = 4
			button.add_theme_stylebox_override("normal", active)
		else:
			button.remove_theme_stylebox_override("normal")


func _on_recipe_selected(recipe: RecipeResource) -> void:
	selected_recipe = recipe
	_refresh_recipe_buttons()
	update_recipe_details()


func update_recipe_details() -> void:
	_refresh_recipe_buttons()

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
			var required: int = int(selected_recipe.ingredients[item_reference])

			if ingredient == null:
				continue
			_add_ingredient_row(ingredient, required)

	if craft_button != null:
		craft_button.disabled = not _has_required_ingredients()


func _add_ingredient_row(ingredient: ItemResource, required: int) -> void:
	var row := PanelContainer.new()
	var row_style := StyleBoxFlat.new()
	row_style.bg_color = Color(0.07, 0.085, 0.10, 0.92)
	row_style.border_width_left = 2
	row_style.border_color = Color(0.33, 0.80, 0.74, 0.45)
	row_style.content_margin_left = 8.0
	row_style.content_margin_top = 5.0
	row_style.content_margin_right = 10.0
	row_style.content_margin_bottom = 5.0
	row_style.corner_radius_top_left = 4
	row_style.corner_radius_top_right = 4
	row_style.corner_radius_bottom_right = 4
	row_style.corner_radius_bottom_left = 4
	row.add_theme_stylebox_override("panel", row_style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	row.add_child(hbox)

	if ingredient.icon != null:
		var icon := TextureRect.new()
		icon.texture = ingredient.icon
		icon.custom_minimum_size = Vector2(34, 34)
		icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hbox.add_child(icon)

	var name_label := Label.new()
	name_label.text = ingredient.name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_color_override("font_color", PARCHMENT)
	name_label.add_theme_font_size_override("font_size", 14)
	hbox.add_child(name_label)

	var available: int = 0
	if inventory_manager != null:
		available = inventory_manager.get_item_quantity(ingredient)

	var count_label := Label.new()
	count_label.text = "%d / %d" % [available, required]
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.add_theme_color_override("font_color", MOSS if available >= required else CORAL)
	count_label.add_theme_font_size_override("font_size", 14)
	hbox.add_child(count_label)

	ingredient_list.add_child(row)


func _has_required_ingredients() -> bool:
	return selected_recipe != null and _can_craft(selected_recipe)


func _can_craft(recipe: RecipeResource) -> bool:
	if recipe == null or inventory_manager == null:
		return false

	for item_reference in recipe.ingredients:
		var ingredient: ItemResource = _resolve_item(item_reference)
		if ingredient == null:
			return false

		var required: int = int(recipe.ingredients[item_reference])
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
		_play_craft_sound("craft")
		update_recipe_details()
	else:
		_play_craft_sound("deny")
		update_recipe_details()


func _play_craft_sound(sfx_name: String) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_sfx", sfx_name, 0.98, 1.02, -3.0)
