extends Node

func _ready() -> void:
	print("=== Test Animation System ===")
	
	# This is a test script to verify the animation system works
	var test_path = "res://Godot/AnimationLibrary_Godot_Standard.glb"
	
	if ResourceLoader.exists(test_path):
		var library = ResourceLoader.load(test_path)
		if library != null:
			print("Successfully loaded animation library")
			
			if library is AnimationLibrary:
				var data = library.get("data")
				if data:
					print("Library contains", data.size(), "animations")
					for key in data.keys():
						print("  - ", key)
			else:
				print("Resource is not an AnimationLibrary")
		else:
			print("Failed to load library")
	else:
		print("Animation library not found at:", test_path)