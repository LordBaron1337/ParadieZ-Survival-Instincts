extends Node

# System for managing character customization options

enum CustomizationType {
	FACE,
	HAIR_STYLE,
	HAIR_COLOR,
	SKIN_TONE,
	BODY_TYPE,
	CLOTHING,
	SHOES,
	ARMOR,
	ACCESSORIES,
	EQUIPMENT
}

# Dictionary to store available customization options for each character
var customization_options: Dictionary = {}

func _ready():
	# Initialize with default customization options
	initialize_customization_options()

func initialize_customization_options() -> void:
	# Define what customization options are available for different character types
	customization_options = {
		"male_base_mesh": {
			"face": ["standard", "angular", "round"],
			"hair": ["short", "medium", "long", "bald"],
			"hair_color": ["black", "brown", "blonde", "red", "gray"],
			"skin_tone": ["light", "medium", "dark"],
			"body_type": ["standard", "athletic", "slim"],
			"clothing": ["basic_outfit", "survival_gear", "work_clothes"],
			"shoes": ["boots", "sneakers", "sandals"],
			"armor": ["light", "medium", "heavy"],
			"accessories": ["hat", "glasses", "necklace"],
			"equipment": ["weapon_1", "tool_1", "bag"]
		},
		"Superhero_Male_FullBody": {
			"face": ["heroic", "serious", "smiling"],
			"hair": ["spiky", "styled", "flowing"],
			"hair_color": ["black", "blonde", "red", "blue", "green"],
			"skin_tone": ["fair", "medium", "dark"],
			"body_type": ["muscular", "athletic", "standard"],
			"clothing": ["superhero_outfit", "costume", "armor"],
			"shoes": ["boots", "sneakers", "special"],
			"armor": ["full", "partial", "light"],
			"accessories": ["cape", "mask", "gloves"],
			"equipment": ["weapon_1", "power_device", "utility_belt"]
		},
		"Superhero_Female_FullBody": {
			"face": ["heroic", "serious", "smiling"],
			"hair": ["spiky", "styled", "flowing", "braided"],
			"hair_color": ["black", "blonde", "red", "blue", "green", "purple"],
			"skin_tone": ["fair", "medium", "dark"],
			"body_type": ["muscular", "athletic", "standard"],
			"clothing": ["superhero_outfit", "costume", "armor"],
			"shoes": ["boots", "sneakers", "special"],
			"armor": ["full", "partial", "light"],
			"accessories": ["cape", "mask", "gloves", "jewelry"],
			"equipment": ["weapon_1", "power_device", "utility_belt"]
		}
	}

func get_available_customizations(character_id: String) -> Dictionary:
	return customization_options.get(character_id, {})

func get_customization_options(character_id: String, category: CustomizationType) -> Array[String]:
	var char_options = customization_options.get(character_id, {})
	if char_options.has(category):
		return char_options[category]
	
	# Return default options if specific category not found
	match category:
		CustomizationType.FACE:
			return ["standard", "angular", "round"]
		CustomizationType.HAIR_STYLE:
			return ["short", "medium", "long", "bald"]
		CustomizationType.HAIR_COLOR:
			return ["black", "brown", "blonde", "red", "gray"]
		CustomizationType.SKIN_TONE:
			return ["light", "medium", "dark"]
		CustomizationType.BODY_TYPE:
			return ["standard", "athletic", "slim"]
		CustomizationType.CLOTHING:
			return ["basic_outfit", "survival_gear", "work_clothes"]
		CustomizationType.SHOES:
			return ["boots", "sneakers", "sandals"]
		CustomizationType.ARMOR:
			return ["light", "medium", "heavy"]
		CustomizationType.ACCESSORIES:
			return ["hat", "glasses", "necklace"]
		CustomizationType.EQUIPMENT:
			return ["weapon_1", "tool_1", "bag"]
	
	return []

func apply_customization(character_node: Node3D, character_id: String, customization_type: CustomizationType, option: String) -> bool:
	# This would implement the actual customization logic
	# For now, just return true to indicate success
	print("Applying customization ", option, " for ", character_id)
	return true

func reset_character_to_base(character_node: Node3D, character_id: String) -> void:
	# Reset character to base state
	print("Resetting character ", character_id, " to base state")