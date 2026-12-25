extends Node

# Centralized character management system for the future character creation system

signal character_selected(character_info)
signal character_changed(character_info)

var current_character: CharacterDatabase = null
var available_characters: Dictionary = {}
var character_database: CharacterDatabase = null

func _ready():
	# Initialize the character database
	load_character_database()

func load_character_database() -> void:
	# Load or create the character database
	var db_path = "res://Resources/CharacterDatabase.tres"
	
	if ResourceLoader.exists(db_path):
		character_database = ResourceLoader.load(db_path) as CharacterDatabase
	else:
		character_database = CharacterDatabase.new()
		ResourceSaver.save(character_database, db_path)
	
	# Populate available characters from the Quaternius folder
	populate_available_characters()

func populate_available_characters() -> void:
	available_characters.clear()
	
	# Load male characters
	var male_folder = "res://Assets/Characters/Quaternius/Male/"
	if DirAccess.dir_exists_absolute(male_folder):
		var dir = DirAccess.open(male_folder)
		dir.list_dir_begin()
		
		var file_name = dir.get_next()
		while file_name != "":
			if file_name.ends_with(".glb") or file_name.ends_with(".gltf"):
				var full_path = male_folder + file_name
				var character_info = create_character_info(full_path, "male")
				if character_info != null:
					available_characters[character_info.id] = character_info
			file_name = dir.get_next()
	
	# Load female characters
	var female_folder = "res://Assets/Characters/Quaternius/Female/"
	if DirAccess.dir_exists_absolute(female_folder):
		var dir = DirAccess.open(female_folder)
		dir.list_dir_begin()
		
		var file_name = dir.get_next()
		while file_name != "":
			if file_name.ends_with(".glb") or file_name.ends_with(".gltf"):
				var full_path = female_folder + file_name
				var character_info = create_character_info(full_path, "female")
				if character_info != null:
					available_characters[character_info.id] = character_info
			file_name = dir.get_next()

func create_character_info(model_path: String, gender: String) -> CharacterDatabase.CharacterInfo:
	var info = CharacterDatabase.CharacterInfo.new()
	info.id = model_path.get_file().trim_suffix(".glb").trim_suffix(".gltf")
	info.name = info.id.replace("_", " ").to_title_case()
	info.gender = gender
	info.model_path = model_path
	info.description = "Base character model for " + info.name
	
	# Set base character flag for the main character
	if info.id == "male_base_mesh":
		info.base_character = true
	
	# Add to database
	character_database.add_character(info)
	
	return info

func get_available_characters() -> Dictionary:
	return available_characters

func get_character_by_id(character_id: String) -> CharacterDatabase.CharacterInfo:
	return available_characters.get(character_id, null)

func select_character(character_id: String) -> bool:
	var character = available_characters.get(character_id)
	if character != null:
		emit_signal("character_selected", character)
		return true
	return false

func get_all_characters_by_gender(gender: String) -> Array[CharacterDatabase.CharacterInfo]:
	var result: Array[CharacterDatabase.CharacterInfo] = []
	for char in available_characters.values():
		if char.gender == gender:
			result.append(char)
	return result

func get_all_male_characters() -> Array[CharacterDatabase.CharacterInfo]:
	return get_all_characters_by_gender("male")

func get_all_female_characters() -> Array[CharacterDatabase.CharacterInfo]:
	return get_all_characters_by_gender("female")

func get_character_preview_scene(character_info: CharacterDatabase.CharacterInfo) -> PackedScene:
	# This would return a scene that can be used for previewing the character
	# For now, we'll just return the model itself
	var model_scene = preload(character_info.model_path) as PackedScene
	return model_scene

func get_character_skeleton_path(character_info: CharacterDatabase.CharacterInfo) -> String:
	# Return the path to the skeleton node in the character model
	# This is a simplified version - in practice, this would be more complex
	return "male_base_mesh/Skeleton3D"  # Default for now