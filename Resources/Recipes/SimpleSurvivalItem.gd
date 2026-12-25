extends RecipeResource

recipe_id = "simple_survival_item"
display_name = "Simple Survival Item"
description = "Create a basic survival item using available resources"
result_item = preload("res://Resources/Items/SimpleSurvivalItem.gd")
result_quantity = 1
ingredients = {
    "res://Resources/Items/WoodStick.gd": 1,
    "res://Resources/Items/Stone.gd": 1,
    "res://Resources/Items/Leather.gd": 1
}
crafting_category = "survival"
crafting_time = 7