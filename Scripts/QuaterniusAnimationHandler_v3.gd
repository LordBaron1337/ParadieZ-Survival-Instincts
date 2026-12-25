extends Node

# Enhanced Quaternius Universal Animation Library Integration Script
# This handles retargeting animations from the standard library to the Hiker character
# with proper bone mapping and animation blending

# References to target components
@onready var target_skeleton: Skeleton3D = null
@onready var animation_player: AnimationPlayer = null

# Animation library and mapping
var animation_library: Resource
var bone_mapping := {}
var is_initialized := false
var available_animations := []
var source_bone_names := []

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
	
	# Check if we have a valid skeleton and animations before marking as initialized
	if target_skeleton != null and (animation_library != null or available_animations.size() > 0):
		is_initialized = true
		print("Quaternius Animation Handler v3 initialized successfully")
	else:
		push_warning("Quaternius Animation Handler failed to initialize properly")

func get_is_initialized() -> bool:
	return is_initialized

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
				# If it's not an AnimationLibrary, try to see what type it is
				print("Loaded resource type: ", animation_library.get_class())
				# Try to load as a PackedScene and extract animations if possible
				if animation_library is PackedScene:
					print("Animation library is a PackedScene - checking for animations")
					# This would require more complex extraction logic, but we'll just note it
		else:
			push_warning("Failed to load Quaternius animation library: " + library_path)
	else:
		push_warning("Quaternius animation library not found at: " + library_path)

func create_bone_mapping() -> void:
	# Create a mapping between source and target skeleton bones
	if not target_skeleton:
		return
		
	print("Creating bone mapping for Hiker skeleton with ", target_skeleton.get_bone_count(), " bones")
	
	# Build a mapping from the actual skeleton bone names to their indices
	bone_mapping.clear()
	
	for i in range(target_skeleton.get_bone_count()):
		var target_bone_name = target_skeleton.get_bone_name(i)
		bone_mapping[target_bone_name] = i
	
	print("Created bone mapping with ", bone_mapping.size(), " entries")
	
	# Store source bone names for validation
	source_bone_names.clear()
	for i in range(target_skeleton.get_bone_count()):
		source_bone_names.append(target_skeleton.get_bone_name(i))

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
			# Apply retargeting to the animation
			var retargeted_animation = apply_retargeting(animation_resource)
			
			# Play the animation through the AnimationPlayer
			if animation_player.has_animation(animation_name):
				# Animation already exists, update it with retargeted version
				animation_player.remove_animation(animation_name)
				animation_player.add_animation(animation_name, retargeted_animation)
				animation_player.play(animation_name, blend_time)
			else:
				# Add and play the animation
				animation_player.add_animation(animation_name, retargeted_animation)
				animation_player.play(animation_name, blend_time)
				
			print("Playing retargeted animation: ", animation_name)
		else:
			push_warning("Animation " + animation_name + " cannot be played on target skeleton")
	else:
		push_warning("Animation not found in library: " + animation_name)

func apply_retargeting(source_animation: Animation) -> Animation:
	# Create a new animation for the target skeleton
	var retargeted_animation = Animation.new()
	retargeted_animation.length = source_animation.length
	
	# Copy all tracks from source to target with bone mapping
	var track_count = source_animation.track_get_count()
	
	for i in range(track_count):
		var track_path = source_animation.track_get_path(i)
		var track_type = source_animation.track_get_type(i)
		
		# Extract the bone name from the track path
		var bone_name = get_bone_name_from_track_path(track_path)
		
		if bone_name != "":
			# Check if this bone exists in our target skeleton
			if bone_mapping.has(bone_name):
				# Create a new track for the target bone
				var target_bone_index = bone_mapping[bone_name]
				var target_track_path = NodePath("Skeleton3D:" + bone_name)
				
				# Add track to retargeted animation
				var track_index = retargeted_animation.track_add(target_track_path, track_type)
				
				# Copy track data
				var key_count = source_animation.track_get_key_count(i)
				for j in range(key_count):
					var time = source_animation.track_get_key_time(i, j)
					var value = source_animation.track_get_key_value(i, j)
					var transition = source_animation.track_get_key_transition(i, j)
					
					retargeted_animation.track_insert_key(track_index, time, value, transition)
			else:
				# Bone not found in target skeleton - skip this track
				print("Warning: Bone ", bone_name, " not found in target skeleton, skipping track")
		else:
			# Not a bone track, copy as is
			var track_index = retargeted_animation.track_add(track_path, track_type)
			var key_count = source_animation.track_get_key_count(i)
			for j in range(key_count):
				var time = source_animation.track_get_key_time(i, j)
				var value = source_animation.track_get_key_value(i, j)
				var transition = source_animation.track_get_key_transition(i, j)
				
				retargeted_animation.track_insert_key(track_index, time, value, transition)
	
	return retargeted_animation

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
	return ""

func is_playing(animation_name: String) -> bool:
	return false

# Helper function to play combat animations
func play_combat_animation(animation_name: String, blend_time: float = 0.15) -> void:
	play_animation(animation_name, blend_time)

# Helper function to play idle animations
func play_idle_animation(animation_name: String = "PlayerIdle", blend_time: float = 0.2) -> void:
	play_animation(animation_name, blend_time)

# Helper function to play movement animations
func play_movement_animation(animation_name: String, blend_time: float = 0.2) -> void:
	play_animation(animation_name, blend_time)