extends Node

func _ready():
	print("=== Analyzing Hiker Skeleton and Animation Library ===")
	
	# First, let's analyze the skeleton structure
	var player_scene = preload("res://Entities/Player/player.tscn")
	if player_scene:
		var player_instance = player_scene.instantiate()
		if player_instance:
			print("Player scene instantiated successfully")
			
			# Try to find the skeleton in different possible locations
			var skeleton_paths = [
				"male_base_mesh/Armature/Skeleton3D",
				"male_base_mesh/Skeleton3D",
				"male_base_mesh/AnimationPlayer/Skeleton3D"
			]
			
			var skeleton = null
			for path in skeleton_paths:
				skeleton = player_instance.get_node_or_null(path)
				if skeleton:
					print("Found skeleton at: ", path)
					break
			
			if skeleton:
				print("Skeleton found with ", skeleton.get_bone_count(), " bones")
				
				# Print all bone names and hierarchy
				for i in range(skeleton.get_bone_count()):
					var bone_name = skeleton.get_bone_name(i)
					var parent_index = skeleton.get_bone_parent(i)
					var parent_name = ""
					if parent_index != -1:
						parent_name = skeleton.get_bone_name(parent_index)
					else:
						parent_name = "ROOT"
					
					print("Bone ", i, ": ", bone_name, " (parent: ", parent_name, ")")
				
				# Create a mapping of bone names to indices
				var bone_mapping = {}
				for i in range(skeleton.get_bone_count()):
					var bone_name = skeleton.get_bone_name(i)
					bone_mapping[bone_name] = i
				
				print("\nBone mapping created:")
				for key in bone_mapping.keys():
					print("  ", key, " -> index ", bone_mapping[key])
			else:
				print("No skeleton found at any expected path")
			
			player_instance.queue_free()
		else:
			print("Failed to instantiate player scene")
	else:
		print("Failed to load player scene")
	
	# Now analyze the animation library
	print("\n=== Analyzing Animation Library ===")
	var anim_lib_path = "res://Godot/AnimationLibrary_Godot_Standard.glb"
	if ResourceLoader.exists(anim_lib_path):
		var anim_lib = ResourceLoader.load(anim_lib_path)
		if anim_lib:
			print("Animation library loaded successfully")
			print("Library type: ", anim_lib.get_class())
			
			# Try to determine what kind of resource this is
			if anim_lib is AnimationLibrary:
				print("This is an AnimationLibrary")
				var data = anim_lib.get("data")
				if data:
					print("Available animations in library:")
					for key in data.keys():
						print("  - ", key)
						
						# Try to examine one animation
						var anim_resource = data.get(key)
						if anim_resource:
							print("    Animation type: ", anim_resource.get_class())
							print("    Animation length: ", anim_resource.length)
							print("    Number of tracks: ", anim_resource.track_get_count())
							
							for i in range(min(3, anim_resource.track_get_count())):  # Show first 3 tracks
								var track_path = anim_resource.track_get_path(i)
								var track_type = anim_resource.track_get_type(i)
								print("      Track ", i, ": path=", track_path, ", type=", track_type)
				else:
					print("No data found in animation library")
			elif anim_lib is Animation:
				print("This is a single Animation resource")
				print("Animation length: ", anim_lib.length)
				print("Number of tracks: ", anim_lib.track_get_count())
			else:
				print("Unknown resource type - it's a ", anim_lib.get_class())
		else:
			print("Failed to load animation library")
	else:
		print("Animation library not found at: ", anim_lib_path)