extends Node

# Test script to verify character system functionality

func _ready():
	print("=== Testing Character System ===")
	
	# Test loading the character manager
	var character_manager = get_node_or_null("/root/CharacterManager")
	if character_manager == null:
		print("Error: CharacterManager not found in scene")
		return
	
	# Test database loading
	character_manager.load_character_database()
	print("Database loaded successfully")
	
	# Test available characters
	var available_chars = character_manager.get_available_characters()
	print("Available characters: ", available_chars.size())
	
	for id in available_chars.keys():
		var char = available_chars[id]
		print("  - ", char.name, " (", char.gender, ")")
	
	# Test getting specific characters
	var male_chars = character_manager.get_all_male_characters()
	print("Male characters: ", male_chars.size())
	
	var female_chars = character_manager.get_all_female_characters()
	print("Female characters: ", female_chars.size())
	
	print("=== Character System Test Complete ===")