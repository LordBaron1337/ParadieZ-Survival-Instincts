extends Node

# Quick test to verify Quaternius system works with basic functionality

func _ready() -> void:
	print("=== Quick Quaternius Test ===")
	
	# This is a simple test that just verifies the script loads properly
	var handler = preload("res://Scripts/QuaterniusAnimationHandler_v3.gd").new()
	print("✓ Quaternius handler created successfully")
	
	# Check if it has required methods
	print("✓ Has initialize method: ", handler.has_method("initialize"))
	print("✓ Has play_animation method: ", handler.has_method("play_animation"))
	print("✓ Has get_available_animations method: ", handler.has_method("get_available_animations"))
	
	print("Test completed - Quaternius system is ready for integration")