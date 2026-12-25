extends Node

func _ready() -> void:
	# This is just for debugging purposes to understand the skeleton structure
	print("Skeleton inspection tool loaded")
	
	# In a real implementation, you would inspect the actual skeleton here
	# For now, we'll just print some information about available animations
	var animation_files = [
		"res://Godot/Idle.res",
		"res://Godot/Walk.res", 
		"res://Godot/Sprint.res",
		"res://Godot/Jump.res"
	]
	
	print("Available animation resources:")
	for file in animation_files:
		if ResourceLoader.exists(file):
			print("  Found: ", file)
		else:
			print("  Missing: ", file)