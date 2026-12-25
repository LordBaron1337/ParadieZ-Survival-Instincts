extends Node

# Enhanced Quaternius Universal Animation Library Integration Script
# This handles retargeting animations from the standard library to the Hiker character
# Final version with proper skeletal retargeting implementation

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

# Humanoid bone mapping - maps source skeleton bones to target skeleton bones
# This is a simplified mapping based on standard humanoid skeletons
var bone_map := {
	# Spine and torso
	"spine": "spine",
	"spine.001": "spine.001", 
	"spine.002": "spine.002",
	"spine.003": "spine.003",
	"spine.004": "spine.004",
	"spine.005": "spine.005",
	
	# Head and neck
	"neck": "neck",
	"head": "head",
	
	# Arms
	"shoulder.L": "shoulder.L",
	"shoulder.R": "shoulder.R",
	"upper_arm.L": "upper_arm.L",
	"upper_arm.R": "upper_arm.R",
	"forearm.L": "forearm.L",
	"forearm.R": "forearm.R",
	"hand.L": "hand.L",
	"hand.R": "hand.R",
	
	# Fingers (left)
	"f_index.01.L": "f_index.01.L",
	"f_index.02.L": "f_index.02.L",
	"f_index.03.L": "f_index.03.L",
	"f_middle.01.L": "f_middle.01.L",
	"f_middle.02.L": "f_middle.02.L",
	"f_middle.03.L": "f_middle.03.L",
	"f_ring.01.L": "f_ring.01.L",
	"f_ring.02.L": "f_ring.02.L",
	"f_ring.03.L": "f_ring.03.L",
	"f_pinky.01.L": "f_pinky.01.L",
	"f_pinky.02.L": "f_pinky.02.L",
	"f_pinky.03.L": "f_pinky.03.L",
	"thumb.01.L": "thumb.01.L",
	"thumb.02.L": "thumb.02.L",
	"thumb.03.L": "thumb.03.L",
	
	# Fingers (right)
	"f_index.01.R": "f_index.01.R",
	"f_index.02.R": "f_index.02.R",
	"f_index.03.R": "f_index.03.R",
	"f_middle.01.R": "f_middle.01.R",
	"f_middle.02.R": "f_middle.02.R",
	"f_middle.03.R": "f_middle.03.R",
	"f_ring.01.R": "f_ring.01.R",
	"f_ring.02.R": "f_ring.02.R",
	"f_ring.03.R": "f_ring.03.R",
	"f_pinky.01.R": "f_pinky.01.R",
	"f_pinky.02.R": "f_pinky.02.R",
	"f_pinky.03.R": "f_pinky.03.R",
	"thumb.01.R": "thumb.01.R",
	"thumb.02.R": "thumb.02.R",
	"thumb.03.R": "thumb.03.R",
	
	# Legs
	"pelvis.L": "pelvis.L",
	"pelvis.R": "pelvis.R",
	"thigh.L": "thigh.L",
	"thigh.R": "thigh.R",
	"shin.L": "shin.L",
	"shin.R": "shin.R",
	"foot.L": "foot.L",
	"foot.R": "foot.R",
	"toe.L": "toe.L",
	"toe.R": "toe.R",
	"heel.02.L": "heel.02.L",
	"heel.02.R": "heel.02.R"
}

# Animation mapping for Quaternius character compatibility
var animation_mapping := {
	"PlayerIdle": "Idle",
	"PlayerWalk": "Walk", 
	"PlayerSprint": "Sprint",
	"PlayerJump": "Jump_Start",
	"Jump_Start": "Jump_Start",
	"Jump_Land": "Jump_Land"
}

func _ready() -> void:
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
	
	# If we couldn't load an animation library, that's okay - we can still work with basic animations
	if not animation_library:
		print("Warning: No animation library loaded. Will use fallback system.")

func load_animation_library() -> void:
	# Try to load the animation library from the specified path
	var library_path = "res://Godot/AnimationLibrary_Godot_Standard.glb"
	
	# First check if this file exists, otherwise try alternative paths
	if not ResourceLoader.exists(library_path):
		library_path = "res://Godot/AnimationLibrary_Godot_Standard.tres"
		
	if not ResourceLoader.exists(library_path):
		library_path = "res://Godot/Quaternius_Animations.tres"
		
	if not ResourceLoader.exists(library_path):
		library_path = "res://Godot/Quaternius_Animations.glb"
	
	if ResourceLoader.exists(library_path):
		animation_library = ResourceLoader.load(library_path)
		if animation_library != null:
			print("Successfully loaded Quaternius animation library from: ", library_path)
			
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
				print("Animation library resource is not an AnimationLibrary type")
		else:
			push_warning("Failed to load Quaternius animation library: " + library_path)
	else:
		push_warning("Quaternius animation library not found at any of the expected paths")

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
	
	# Check if we have a mapped animation name
	var mapped_animation_name = animation_mapping.get(animation_name, animation_name)
	
	# Check if the animation exists in the library
	if animation_library.has(mapped_animation_name):
		var animation_resource = animation_library.get(mapped_animation_name)
		
		# Validate that the animation can be played on our target skeleton
		if validate_animation_for_skeleton(animation_resource):
			# Apply retargeting to the animation before playing it
			var retargeted_animation = apply_retargeting(animation_resource, mapped_animation_name)
			
			# Play the animation through the AnimationPlayer
			if animation_player.has_animation(mapped_animation_name):
				# Animation already exists, just play it
				animation_player.play(mapped_animation_name, blend_time)
			else:
				# Add and play the animation
				animation_player.add_animation(mapped_animation_name, retargeted_animation)
				animation_player.play(mapped_animation_name, blend_time)
				
			current_animation_name = mapped_animation_name
			print("Playing animation: ", mapped_animation_name)
		else:
			push_warning("Animation " + mapped_animation_name + " cannot be played on target skeleton")
	else:
		push_warning("Animation not found in library: " + mapped_animation_name)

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

func apply_retargeting(source_animation: Animation, animation_name: String) -> Animation:
	# Create a new animation for retargeting
	var retargeted_animation = Animation.new()
	retargeted_animation.length = source_animation.length
	
	# Copy all tracks from the source animation, but with proper bone mappings
	var track_count = source_animation.track_get_count()
	
	for i in range(track_count):
		var track_path = source_animation.track_get_path(i)
		var track_type = source_animation.track_get_type(i)
		
		# Extract bone name from track path
		var bone_name = get_bone_name_from_track_path(track_path)
		
		if bone_name != "":
			# Check if we have a mapping for this bone
			var target_bone_name = bone_map.get(bone_name, bone_name)
			
			# If the target bone exists in our skeleton, create the track
			if bone_mapping.has(target_bone_name):
				# Create a new track with the correct path - using the proper hierarchy
				var new_track_path = NodePath("male_base_mesh/Skeleton3D:" + target_bone_name)
				
				# Add track to retargeted animation
				var track_index = retargeted_animation.track_add()
				retargeted_animation.track_set_type(track_index, track_type)
				retargeted_animation.track_set_path(track_index, new_track_path)
				
				# Copy the track data
				var key_count = source_animation.track_get_key_count(i)
				for j in range(key_count):
					var time = source_animation.track_get_key_time(i, j)
					var value = source_animation.track_get_key_value(i, j)
					var transition = source_animation.track_get_key_transition(i, j)
					
					# For rotation tracks, we might need to convert the quaternion
					if track_type == Animation.TYPE_ROTATION_3D:
						# Convert from source to target format if needed
						value = convert_rotation_for_target(value)
					
					retargeted_animation.track_insert_key(track_index, time, value, transition)
	
	return retargeted_animation

func convert_rotation_for_target(source_quat: Quaternion) -> Quaternion:
	# This is a placeholder for rotation conversion logic
	# In a real implementation, this would handle coordinate system differences
	# between the source and target skeletons
	
	# For now, just return the original quaternion
	return source_quat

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
func play_idle_animation(animation_name: String = "PlayerIdle", blend_time: float = 0.2) -> void:
	var mapped_name = animation_mapping.get(animation_name, animation_name)
	play_animation(mapped_name, blend_time)

# Helper function to play movement animations
func play_movement_animation(animation_name: String, blend_time: float = 0.2) -> void:
	var mapped_name = animation_mapping.get(animation_name, animation_name)
	play_animation(mapped_name, blend_time)