extends Node

# Script to analyze character skeleton structures for compatibility

func analyze_skeleton_structure(model_path: String) -> Dictionary:
	var result: Dictionary = {
		"bone_count": 0,
		"bone_names": [],
		"skeleton_path": "",
		"has_skeleton": false,
		"compatible_with": [],
		"model_type": "unknown"
	}
	
	# Load the model
	var model_scene = preload(model_path) as PackedScene
	if model_scene == null:
		print("Error: Could not load model from ", model_path)
		return result
	
	# Instantiate the scene
	var instance = model_scene.instantiate()
	if instance == null:
		print("Error: Could not instantiate model from ", model_path)
		return result
	
	# Try to find skeleton
	var skeleton_node = instance.get_node_or_null("Skeleton3D")
	if skeleton_node == null:
		# Try other common paths
		skeleton_node = instance.get_node_or_null("Armature/Skeleton3D")
		if skeleton_node == null:
			print("Warning: No skeleton found in model ", model_path)
			return result
	
	result["has_skeleton"] = true
	result["skeleton_path"] = "Skeleton3D"  # Simplified for now
	
	# Get bone information if available
	if skeleton_node is Skeleton3D:
		result["bone_count"] = skeleton_node.get_bone_count()
		var bone_names: Array[String] = []
		for i in range(skeleton_node.get_bone_count()):
			bone_names.append(skeleton_node.get_bone_name(i))
		result["bone_names"] = bone_names
	
	# Clean up
	instance.queue_free()
	
	return result

func check_compatibility(model1_path: String, model2_path: String) -> bool:
	var skeleton1 = analyze_skeleton_structure(model1_path)
	var skeleton2 = analyze_skeleton_structure(model2_path)
	
	# Basic compatibility check - same number of bones and similar structure
	if skeleton1["bone_count"] == skeleton2["bone_count"] and skeleton1["bone_count"] > 0:
		return true
	
	return false

func get_character_info(model_path: String) -> Dictionary:
	var info: Dictionary = {
		"path": model_path,
		"model_name": model_path.get_file().trim_suffix(".glb").trim_suffix(".gltf"),
		"file_size": 0,
		"skeleton_info": analyze_skeleton_structure(model_path),
		"has_animation_player": false
	}
	
	# Try to check if it has AnimationPlayer
	var model_scene = preload(model_path) as PackedScene
	if model_scene != null:
		var instance = model_scene.instantiate()
		if instance != null:
			var anim_player = instance.get_node_or_null("AnimationPlayer")
			info["has_animation_player"] = anim_player != null
			instance.queue_free()
	
	return info