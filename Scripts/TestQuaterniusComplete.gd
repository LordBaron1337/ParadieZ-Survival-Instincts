extends Node

# Complete test for Quaternius retargeting system

func _ready() -> void:
	print("=== COMPREHENSIVE QUATERNIUS RETARGETING TEST ===")
	
	# Test 1: Basic functionality test
	test_basic_functionality()
	
	# Test 2: Bone mapping test
	test_bone_mapping()
	
	# Test 3: Animation playback test
	test_animation_playback()

func test_basic_functionality() -> void:
	print("\n--- Test 1: Basic Functionality ---")
	
	var handler = QuaterniusAnimationHandler_v3.new()
	if handler != null:
		print("✓ QuaterniusAnimationHandler_v3 created successfully")
	else:
		print("✗ Failed to create QuaterniusAnimationHandler_v3")
		return
	
	print("✓ Basic functionality test completed")

func test_bone_mapping() -> void:
	print("\n--- Test 2: Bone Mapping ---")
	
	# Load the Hiker character
	var hiker_scene = preload("res://Assets/Characters/hiker-rigged.glb")
	if hiker_scene == null:
		print("✗ Failed to load Hiker scene")
		return
	
	# Create a test instance of the Hiker
	var hiker_instance = hiker_scene.instantiate()
	if hiker_instance == null:
		print("✗ Failed to instantiate Hiker")
		return
	
	# Get the skeleton
	var skeleton = hiker_instance.get_node("Skeleton3D")
	if skeleton == null:
		print("✗ Failed to find Skeleton3D in Hiker")
		return
	
	print("✓ Hiker skeleton found with ", skeleton.get_bone_count(), " bones")
	
	# Test that we can create a handler and initialize it
	var handler = QuaterniusAnimationHandler_v3.new()
	if handler != null:
		print("✓ Handler created successfully")
		
		# Initialize with our test skeleton
		var anim_player = AnimationPlayer.new()
		handler.initialize(skeleton, anim_player)
		
		if handler.is_initialized:
			print("✓ Handler initialized successfully")
			print("✓ Bone mapping created with ", handler.bone_mapping.size(), " entries")
		else:
			print("✗ Handler failed to initialize")
	else:
		print("✗ Failed to create handler for bone mapping test")
	
	print("✓ Bone mapping test completed")

func test_animation_playback() -> void:
	print("\n--- Test 3: Animation Playback ---")
	
	# Load the Hiker character
	var hiker_scene = preload("res://Assets/Characters/hiker-rigged.glb")
	if hiker_scene == null:
		print("✗ Failed to load Hiker scene")
		return
	
	# Create a test instance of the Hiker
	var hiker_instance = hiker_scene.instantiate()
	if hiker_instance == null:
		print("✗ Failed to instantiate Hiker")
		return
	
	# Get the skeleton
	var skeleton = hiker_instance.get_node("Skeleton3D")
	if skeleton == null:
		print("✗ Failed to find Skeleton3D in Hiker")
		return
	
	# Test that we can load and play animations from the library
	var handler = QuaterniusAnimationHandler_v3.new()
	if handler != null:
		print("✓ Handler created for animation playback test")
		
		# Initialize with our test skeleton
		var anim_player = AnimationPlayer.new()
		handler.initialize(skeleton, anim_player)
		
		if handler.is_initialized:
			print("✓ Handler initialized for animation playback")
			
			# Get available animations
			var animations = handler.get_available_animations()
			print("✓ Available animations: ", animations.size())
			
			for i in range(min(5, animations.size())):  # Test first 5 animations
				var anim_name = animations[i]
				print("  Testing animation: ", anim_name)
				
				# Try to play the animation (this will show if retargeting works)
				handler.play_animation(anim_name, 0.1)
				print("    ✓ Animation ", anim_name, " processed")
			
			print("✓ Animation playback test completed")
		else:
			print("✗ Handler failed to initialize for animation playback")
	else:
		print("✗ Failed to create handler for animation playback test")

func _process(delta: float) -> void:
	# This is just a placeholder to keep the test running
	pass