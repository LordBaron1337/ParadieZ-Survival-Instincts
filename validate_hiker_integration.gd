# Simple validation script to check Hiker model integration
extends Node

func _ready():
	print("Validating Hiker character integration...")
	
	# Check if we can load the player scene
	var player_scene = preload("res://demo/components/Player.tscn")
	if player_scene:
		print("Player scene loaded successfully")
	else:
		print("Failed to load player scene")
	
	# Try to instantiate the scene
	var player_instance = player_scene.instantiate()
	if player_instance:
		print("Player scene instantiated successfully")
		add_child(player_instance)
	else:
		print("Failed to instantiate player scene")
