extends Node

func _ready() -> void:
	print("=== Bone Structure Analyzer ===")
	
	# Try to analyze the Hiker skeleton structure
	var hiker_path = "res://Assets/Characters/hiker-rigged.glb"
	
	if ResourceLoader.exists(hiker_path):
		var hiker_scene = ResourceLoader.load(hiker_path)
		if hiker_scene != null:
			print("Hiker scene loaded successfully")
			
			# Try to instantiate it
			var instance = hiker_scene.instantiate()
			if instance != null and instance.has_node("male_base_mesh"):
				var model_node = instance.get_node("male_base_mesh")
				if model_node != null and model_node.has_node("Skeleton3D"):
					var skeleton = model_node.get_node("Skeleton3D")
					print("Hiker skeleton found with ", skeleton.get_bone_count(), " bones")
					
					# List all bone names
					for i in range(skeleton.get_bone_count()):
						var bone_name = skeleton.get_bone_name(i)
						print("Bone ", i, ": ", bone_name)
				else:
					print("No Skeleton3D found in male_base_mesh")
			else:
				print("Failed to instantiate Hiker scene or get male_base_mesh node")
		else:
			print("Failed to load Hiker scene")
	else:
		print("Hiker scene not found at: ", hiker_path)