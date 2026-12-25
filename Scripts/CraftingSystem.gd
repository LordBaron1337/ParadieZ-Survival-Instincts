extends Node

class_name CraftingSystem

@export var inventory_system: InventorySystem

@export var recipes = {
	"wooden_axe": {
		"name": "Wooden Axe",
		"ingredients": {
			"wood": 2,
			"stone": 1
		},
		"result": "wooden_axe"
	},
	"stone_pickaxe": {
		"name": "Stone Pickaxe",
		"ingredients": {
			"stone": 3,
			"metal": 2
		},
		"result": "stone_pickaxe"
	}
}

func can_craft(recipe_name: String, inventory) -> bool | Dictionary:
	if not recipes.has(recipe_name):
		return false
	
	var recipe = recipes[recipe_name]
	if not recipe or not recipe.has("ingredients") or not recipe.has("result"):
		return false
	
	var missing = []
	var insufficient = []
	
	for ingredient, amount in recipe["ingredients"].items():
		if inventory.has(ingredient):
			if inventory[ingredient] < amount:
				insufficient.append(ingredient)
		else:
			missing.append(ingredient)
	
	if missing.size() > 0 or insufficient.size() > 0:
		return ["Missing": missing, "Insufficient": insufficient]
	
	return true

func craft(recipe_name: String) -> bool:
	var recipe = recipes[recipe_name]
	if not recipe:
		return false
	
	var required = recipe.ingredients
	for item, count in required.items():
		if inventory_system.get_item_count(item) < count:
			return false
	
	for item, count in required.items():
		inventory_system.remove_item(item, count)
	
	inventory_system.add_item(recipe.result, 1)
	return true