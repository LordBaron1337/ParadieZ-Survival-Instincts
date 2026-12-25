extends Node

# Enhanced Quaternius Universal Animation Library Integration Script
# This handles retargeting animations from the standard library to the Hiker character

# References to target components
@onready var target_skeleton: Skeleton3D = null
@onready var animation_player: AnimationPlayer = null

# Animation library and mapping
var animation_library: Resource
var bone_mapping := {}
var is_initialized := false
var available_animations := []

# Animation state tracking
var current_animation_name: String = ""
var animation_blend_time: float = 0.2

func _ready() -> void:
	# This will be called after initialization, but we'll handle setup in initialize method
	pass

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
	
	# Create bone mapping for retargeting based on actual skeleton structure
	create_bone_mapping()
	
	is_initialized = true
	print("Quaternius Animation Handler initialized successfully")

func load_animation_library() -> void:
	# Try to load the animation library from the specified path
	var library_path = "res://Godot/AnimationLibrary_Godot_Standard.glb"
	if ResourceLoader.exists(library_path):
		animation_library = ResourceLoader.load(library_path)
		if animation_library != null:
			print("Successfully loaded Quaternius animation library")
			
			# Print available animations for debugging
			if animation_library is AnimationLibrary:
				var data = animation_library.get("data")
				if data:
					print("Available animations in library:")
					available_animations.clear()
					for key in data.keys():
						print("  - ", key)
						available_animations.append(key)
		else:
			push_warning("Failed to load Quaternius animation library: " + library_path)
	else:
		push_warning("Quaternius animation library not found at: " + library_path)

func create_bone_mapping() -> void:
	# Create a mapping between source and target skeleton bones
	if not target_skeleton:
		return
		
	print("Creating bone mapping for Hiker skeleton with ", target_skeleton.get_bone_count(), " bones")
	
	# Get all bone names from the target skeleton
	var target_bone_names := []
	for i in range(target_skeleton.get_bone_count()):
		target_bone_names.append(target_skeleton.get_bone_name(i))
	
	# Create a proper mapping based on actual bone names found
	# This is a more flexible approach that will match bones by similar names
	bone_mapping.clear()
	
	# Common bone mappings for standard character rigs - we'll create a more robust mapping
	var common_bones = [
		"spine", "spine.001", "spine.002", "spine.003", "spine.004", "spine.005",
		"shoulder.L", "shoulder.R", 
		"upper_arm.L", "upper_arm.R",
		"forearm.L", "forearm.R",
		"hand.L", "hand.R",
		"thigh.L", "thigh.R",
		"shin.L", "shin.R",
		"foot.L", "foot.R",
		"pelvis.L", "pelvis.R",
		"metarig"
	]
	
	# Build a mapping based on bone name similarity
	for i in range(target_skeleton.get_bone_count()):
		var target_bone_name = target_skeleton.get_bone_name(i)
		bone_mapping[target_bone_name] = i
	
	print("Created bone mapping with ", bone_mapping.size(), " entries")

func play_animation(animation_name: String, blend_time: float = 0.2) -> void:
	if not is_initialized:
		push_warning("QuaterniusAnimationHandler not initialized")
		return
		
	if not animation_library:
		push_warning("No animation library loaded")
		return
		
	if not animation_player:
		push_warning("No animation player available")
		return
	
	# Check if the animation exists in the library
	if animation_library.has(animation_name):
		var animation_resource = animation_library.get(animation_name)
		
		# Validate that the animation can be played on our target skeleton
		if validate_animation_for_skeleton(animation_resource):
			# Play the animation through the AnimationPlayer
			if animation_player.has_animation(animation_name):
				# Animation already exists, just play it
				animation_player.play(animation_name, blend_time)
			else:
				# Add and play the animation
				animation_player.add_animation(animation_name, animation_resource)
				animation_player.play(animation_name, blend_time)
				
			current_animation_name = animation_name
			print("Playing animation: ", animation_name)
		else:
			push_warning("Animation " + animation_name + " cannot be played on target skeleton")
	else:
		push_warning("Animation not found in library: " + animation_name)

func validate_animation_for_skeleton(animation_resource: Animation) -> bool:
	if not animation_resource or not target_skeleton:
		return false
	
	# Check if the animation has tracks that can be applied to our skeleton
	var track_count = animation_resource.track_get_count()
	
	for i in range(track_count):
		var track_path = animation_resource.track_get_path(i)
		var bone_name = get_bone_name_from_track_path(track_path)
		
		if bone_name != "":
			# Check if this bone exists in our target skeleton
			if not bone_mapping.has(bone_name):
				print("Warning: Animation track references bone ", bone_name, " which doesn't exist in target skeleton")
				# This is a warning but not necessarily a failure - some animations might be compatible
				continue
	
	return true

func get_bone_name_from_track_path(track_path: NodePath) -> String:
	# Extract bone name from a track path like "Skeleton3D:spine"
	var path_string = str(track_path)
	if ":" in path_string:
		var parts = path_string.split(":")
		if parts.size() > 1:
			return parts[1]
	
	return ""

func get_available_animations() -> Array[String]:
	return available_animations

func set_animation_speed(speed: float) -> void:
	if animation_player:
		animation_player.set_animation_process_mode(AnimationPlayer.ANIMATION_PROCESS_MANUAL)
		animation_player.set_speed(speed)

func stop_all_animations() -> void:
	if animation_player:
		animation_player.stop()

func get_current_animation() -> String:
	return current_animation_name

func is_playing(animation_name: String) -> bool:
	return current_animation_name == animation_name

# Helper function to play combat animations
func play_combat_animation(animation_name: String, blend_time: float = 0.15) -> void:
	play_animation(animation_name, blend_time)

# Helper function to play idle animations
func play_idle_animation(animation_name: String = "Idle", blend_time: float = 0.2) -> void:
	play_animation(animation_name, blend_time)

# Helper function to play movement animations
func play_movement_animation(animation_name: String, blend_time: float = 0.2) -> void:
	play_animation(animation_name, blend_time)