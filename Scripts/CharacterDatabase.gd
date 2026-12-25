extends Resource

# Character Database for managing all available Quaternius characters
# This resource will be used to store metadata about each character model

@export var characters: Array[CharacterInfo] = []

func get_character_by_id(character_id: String) -> CharacterInfo:
	for character in characters:
		if character.id == character_id:
			return character
	return null

func get_characters_by_gender(gender: String) -> Array[CharacterInfo]:
	var result: Array[CharacterInfo] = []
	for character in characters:
		if character.gender == gender:
			result.append(character)
	return result

func get_all_male_characters() -> Array[CharacterInfo]:
	return get_characters_by_gender("male")

func get_all_female_characters() -> Array[CharacterInfo]:
	return get_characters_by_gender("female")

func add_character(character_info: CharacterInfo) -> void:
	characters.append(character_info)

# Character information structure
class CharacterInfo extends Resource:
	@export var id: String = ""
	@export var name: String = ""
	@export var gender: String = "male"  # "male" or "female"
	@export var model_path: String = ""
	@export var description: String = ""
	@export var is_available: bool = true
	@export var has_customization_options: Dictionary = {}
	@export var animation_compatibility: Array[String] = []
	@export var base_character: bool = false  # True if this is a base character model