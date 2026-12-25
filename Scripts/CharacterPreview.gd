extends Node3D

# Character preview system for displaying characters in 3D

@export var character_manager: CharacterManager = null
@export var animation_player: AnimationPlayer = null

var current_character_scene: Node3D = null
var character_model: PackedScene = null
var skeleton_node: Skeleton3D = null

func _ready():
	if character_manager == null:
		character_manager = get_node_or_null("/root/CharacterManager")
	
	# Initialize with default character if available
	if character_manager != null:
		var db = character_manager.character_database
		if db != null and db.characters.size() > 0:
			var first_character = db.characters[0]
			load_character_preview(first_character)

func load_character_preview(character_info) -> void:
	# Remove existing character scene if any
	if current_character_scene != null:
		current_character_scene.queue_free()
	
	# Load the new character model
	character_model = load(character_info.model_path) as PackedScene
	if character_model == null:
		print("Error: Could not load character model from ", character_info.model_path)
		return
	
	# Instantiate the character
	current_character_scene = character_model.instantiate()
	if current_character_scene == null:
		print("Error: Could not instantiate character scene")
		return
	
	# Add to scene
	add_child(current_character_scene)
	
	# Find skeleton node for animation control
	skeleton_node = find_skeleton(current_character_scene)
	
	# Set up animation player if available
	if animation_player != null and skeleton_node != null:
		animation_player.set_root_node(animation_player.get_path_to(skeleton_node))
	
	print("Character preview loaded: ", character_info.name)

func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found = find_skeleton(child)
		if found != null:
			return found
	return null

func set_character_animation(animation_name: String) -> void:
	if animation_player != null:
		if animation_player.has_animation(animation_name):
			animation_player.play(animation_name)
		else:
			print("Animation not found: ", animation_name)

func play_idle_animation() -> void:
	set_character_animation("Idle")

func play_walk_animation() -> void:
	set_character_animation("Walk")

func play_sprint_animation() -> void:
	set_character_animation("Sprint")