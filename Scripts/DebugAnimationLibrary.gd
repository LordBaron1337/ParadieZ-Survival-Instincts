extends Node

# Debug script to examine the Quaternius animation library structure

func _ready() -> void:
	print("=== Debugging Quaternius Animation Library ===")
	
	# Load and inspect the animation library
	var library_path = "res://Godot/AnimationLibrary_Godot_Standard.glb"
	
	if ResourceLoader.exists(library_path):
		var animation_library = ResourceLoader.load(library_path)
		if animation_library != null:
			print("Successfully loaded animation library")
			
			# Try to get information about what's in the library
			if animation_library is AnimationLibrary:
				print("Library type: AnimationLibrary")
				
				# Check if we can access the data structure
				var data = animation_library.get("data")
				if data:
					print("Data found in library")
					for key in data.keys():
						print("  Key: ", key)
						var value = data[key]
						print("    Value type: ", typeof(value))
						if typeof(value) == TYPE_OBJECT:
							print("    Object class: ", value.get_class())
				else:
					print("No data found in library")
			else:
				print("Library is not an AnimationLibrary, it's a: ", animation_library.get_class())
		else:
			print("Failed to load animation library")
	else:
		print("Animation library not found at: ", library_path)