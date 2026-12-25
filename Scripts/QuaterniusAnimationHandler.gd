extends Node

# Quaternius Universal Animation Library Integration Script
# This handles retargeting animations from the standard library to the Hiker character

@export var target_skeleton: Skeleton3D
@export var animation_player: AnimationPlayer
@export var animation_library_path: String = "res://Godot/AnimationLibrary_Godot_Standard.glb"

# Animation mapping between source and target skeletons
var bone_mapping := {}
var animation_library: Resource

func initialize(skeleton: Skeleton3D, anim_player: AnimationPlayer) -> void:
	target_skeleton = skeleton
	animation_player = anim_player
	
	if not target_skeleton:
		push_warning("No target skeleton assigned to QuaterniusAnimationHandler")
		return
		
	if not animation_player:
		push_warning("No animation player assigned to QuaterniusAnimationHandler")
		return
	
	# Load the animation library
	load_animation_library()
	
	# Create bone mapping for retargeting
	create_bone_mapping()

func _ready() -> void:
	# This is now handled by initialize method
	pass

func load_animation_library() -> void:
	# Try to load the animation library from the specified path
	if ResourceLoader.exists(animation_library_path):
		animation_library = ResourceLoader.load(animation_library_path)
		if animation_library != null:
			print("Successfully loaded Quaternius animation library")
		else:
			push_warning("Failed to load Quaternius animation library: " + animation_library_path)
	else:
		push_warning("Quaternius animation library not found at: " + animation_library_path)

func create_bone_mapping() -> void:
	# Create a mapping between source and target skeleton bones
	# This is a simplified version - in practice, you'd need to match bone names
	if not target_skeleton:
		return
		
	var target_bone_names := []
	for i in range(target_skeleton.get_bone_count()):
		target_bone_names.append(target_skeleton.get_bone_name(i))
	
	# Common bone mappings for standard character rigs
	bone_mapping = {
		"spine": "spine",
		"spine.001": "spine.001", 
		"spine.002": "spine.002",
		"spine.003": "spine.003",
		"spine.004": "spine.004",
		"spine.005": "spine.005",
		"shoulder.L": "shoulder.L",
		"shoulder.R": "shoulder.R",
		"upper_arm.L": "upper_arm.L",
		"upper_arm.R": "upper_arm.R",
		"forearm.L": "forearm.L",
		"forearm.R": "forearm.R",
		"hand.L": "hand.L",
		"hand.R": "hand.R",
		"thigh.L": "thigh.L",
		"thigh.R": "thigh.R",
		"shin.L": "shin.L",
		"shin.R": "shin.R",
		"foot.L": "foot.L",
		"foot.R": "foot.R",
		"pelvis.L": "pelvis.L",
		"pelvis.R": "pelvis.R",
		"metarig": "metarig"
	}
	
	print("Created bone mapping for skeleton with ", target_skeleton.get_bone_count(), " bones")

func play_animation(animation_name: String, blend_time: float = 0.2) -> void:
	if not animation_library:
		push_warning("No animation library loaded")
		return
		
	if not animation_player:
		push_warning("No animation player available")
		return
	
	# Check if the animation exists in the library
	if animation_library.has(animation_name):
		var animation_resource = animation_library.get(animation_name)
		
		# For now, we'll just play it directly - in a full implementation,
		# you would need to retarget the animation from source to target skeleton
		if animation_player.has_animation(animation_name):
			animation_player.play(animation_name, blend_time)
		else:
			# If animation doesn't exist in player, add it
			animation_player.add_animation(animation_name, animation_resource)
			animation_player.play(animation_name, blend_time)
			
		print("Playing animation: ", animation_name)
	else:
		push_warning("Animation not found in library: " + animation_name)

func retarget_animation(source_animation: Animation, target_skeleton: Skeleton3D) -> Animation:
	# This is a placeholder for the actual retargeting logic
	# In a full implementation, this would map bones from source to target skeleton
	
	var retargeted_animation = source_animation.duplicate()
	
	# For now, just return the original animation
	return retargeted_animation

func get_available_animations() -> Array[String]:
	if not animation_library:
		return []
		
	var animations := []
	for key in animation_library.get("data").keys():
		animations.append(key)
		
	return animations

func set_animation_speed(speed: float) -> void:
	if animation_player:
		animation_player.set_animation_process_mode(AnimationPlayer.ANIMATION_PROCESS_MANUAL)
		animation_player.set_speed(speed)

func stop_all_animations() -> void:
	if animation_player:
		animation_player.stop()

func get_current_animation() -> String:
	if animation_player and animation_player.current_animation != "":
		return animation_player.current_animation
	return ""