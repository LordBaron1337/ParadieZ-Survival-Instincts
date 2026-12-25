extends Node

func _ready():
	# Test to analyze the Hiker skeleton structure
	print("=== Hiker Skeleton Analysis ===")
	
	# Load the player scene and check its structure
	var player_scene = preload("res://Entities/Player/player.tscn")
	if player_scene:
		print("Player scene loaded successfully")
		
		# Instantiate the scene to examine it
		var player_instance = player_scene.instantiate()
		if player_instance:
			print("Player instance created")
			
			# Try to get the skeleton node
			var skeleton = player_instance.get_node_or_null("male_base_mesh/Armature/Skeleton3D")
			if skeleton:
				print("Found main skeleton with ", skeleton.get_bone_count(), " bones")
				
				for i in range(skeleton.get_bone_count()):
					var bone_name = skeleton.get_bone_name(i)
					print("Bone ", i, ": ", bone_name)
					
					# Get bone parent
					var parent_index = skeleton.get_bone_parent(i)
					if parent_index != -1:
						var parent_name = skeleton.get_bone_name(parent_index)
						print("  Parent: ", parent_name)
					else:
						print("  Parent: None (root)")
						
			else:
				# Try alternative paths
				print("Trying alternative skeleton paths...")
				var alt_skeleton = player_instance.get_node_or_null("male_base_mesh/Skeleton3D")
				if alt_skeleton:
					print("Found alternative skeleton with ", alt_skeleton.get_bone_count(), " bones")
					
					for i in range(alt_skeleton.get_bone_count()):
						var bone_name = alt_skeleton.get_bone_name(i)
						print("Bone ", i, ": ", bone_name)
				else:
					print("No skeleton found at either path")
			
			# Check the animation library
			var anim_lib_path = "res://Godot/AnimationLibrary_Godot_Standard.glb"
			if ResourceLoader.exists(anim_lib_path):
				print("Animation library exists at: ", anim_lib_path)
				var anim_lib = ResourceLoader.load(anim_lib_path)
				if anim_lib:
					print("Animation library loaded successfully")
					print("Library type: ", anim_lib.get_class())
					
					# If it's an AnimationLibrary, check its contents
					if anim_lib is AnimationLibrary:
						var data = anim_lib.get("data")
						if data:
							print("Available animations in library:")
							for key in data.keys():
								print("  - ", key)
						else:
							print("No data found in animation library")
					else:
						print("Not an AnimationLibrary type")
				else:
					print("Failed to load animation library")
			else:
				print("Animation library not found at: ", anim_lib_path)
			
			player_instance.queue_free()
		else:
			print("Failed to instantiate player scene")
	else:
		print("Failed to load player scene")

# Test function to check the actual bone structure
func analyze_bone_structure():
	print("\n=== Bone Structure Analysis ===")
	
	var player_scene = preload("res://Entities/Player/player.tscn")
	if player_scene:
		var player_instance = player_scene.instantiate()
		if player_instance:
			var skeleton = player_instance.get_node_or_null("male_base_mesh/Skeleton3D")
			if skeleton:
				print("Hiker Skeleton Bone Structure:")
				print("Total bones: ", skeleton.get_bone_count())
				
				for i in range(skeleton.get_bone_count()):
					var bone_name = skeleton.get_bone_name(i)
					var parent_index = skeleton.get_bone_parent(i)
					var parent_name = "None"
					if parent_index != -1:
						parent_name = skeleton.get_bone_name(parent_index)
					
					print("  ", i, ": ", bone_name, " (parent: ", parent_name, ")")
			
			player_instance.queue_free()