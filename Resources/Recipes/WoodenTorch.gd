extends RecipeResource

recipe_id = "wooden_torch"
display_name = "Wooden Torch"
description = "Create a wooden torch using dry wood and flint"
result_item = preload("res://Resources/Items/WoodenTorch.gd")
result_quantity = 1
ingredients = {
    "res://Resources/Items/DryWood.gd": 2,
    "res://Resources/Items/Flint.gd": 1
}
crafting_category = "survival"
crafting_time = 5