extends Node

@export var recipe_registry: Dictionary

func _ready():
    recipe_registry = load_recipes()

func load_recipes():
    var registry = Dictionary()
    var recipe_dir = "res://Resources/Recipes/"
    var files = DirAccess.files(recipe_dir)
    
    for file in files:
        var path = recipe_dir + file
        var recipe = load(path)
        if recipe is RecipeResource:
            registry[recipe.recipe_id] = recipe
    return registry

func can_craft(recipe):
    var required = recipe.ingredients
    var available = Dictionary()
    
    for item_id, quantity in required:
        var item = get_node_or_null("../../InventoryUI/Inventory/InventoryManager")
        if not item:
            continue
        
        var slot = item.get_item_slot(item_id)
        if not slot:
            return false
        
        available[item_id] = slot.quantity
    
    return available >= required

func craft(recipe):
    var item = get_node_or_null("../../InventoryUI/Inventory/InventoryManager")
    if not item:
        return false
    
    var required = recipe.ingredients
    var result = recipe.result_item
    
    if not can_craft(recipe):
        return false
    
    for item_id, quantity in required:
        var slot = item.get_item_slot(item_id)
        if slot:
            slot.remove_quantity(quantity)
    
    item.add_item(result, recipe.result_quantity)
    return true

func _on_craft_button_pressed(recipe):
    if craft(recipe):
        print("Crafting successful!")
    else:
        print("Crafting failed!")