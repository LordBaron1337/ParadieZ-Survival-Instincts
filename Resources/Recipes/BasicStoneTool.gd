extends RecipeResource

recipe_id = "basic_stone_tool"
display_name = "Basic Stone Tool"
description = "Craft a basic stone tool using raw stone and wood"
result_item = preload("res://Resources/Items/StoneAxe.gd")
result_quantity = 1
ingredients = {
    "res://Resources/Items/Stone.gd": 3,
    "res://Resources/Items/WoodStick.gd": 2
}
crafting_category = "toolmaking"
crafting_time = 10