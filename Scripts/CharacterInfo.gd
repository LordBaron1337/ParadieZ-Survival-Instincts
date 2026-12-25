extends Resource
class_name CharacterInfo

# Character information structure

@export var id: String = ""
@export var name: String = ""
@export var gender: String = "male"  # "male" or "female"
@export var model_path: String = ""
@export var description: String = ""
@export var is_available: bool = true
@export var has_customization_options: Dictionary = {}
@export var animation_compatibility: Array[String] = []
@export var base_character: bool = false  # True if this is a base character model
