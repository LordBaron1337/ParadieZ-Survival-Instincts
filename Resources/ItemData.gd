
extends Resource
class_name ItemResource

@export var item_id: String = ""
@export var name: String = "Item"
@export var description: String = "A generic item."
@export var icon: Texture2D
@export var max_stack: int = 64
@export var weight: float = 1.0
@export var category: String = "Resource"
