
extends Resource
class_name RecipeResource

@export var recipe_id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""

@export var result_item: ItemResource
@export var result_quantity: int = 1

# Dictionary:
# Item resource path or ItemResource : required quantity
@export var ingredients: Dictionary = {}

@export var crafting_category: String = "General"
@export var crafting_time: int = 0
