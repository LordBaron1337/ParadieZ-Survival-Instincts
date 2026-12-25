extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _print_transform(label: String, node: Node) -> void:
    print("\n--- ", label, " ---")

    if node == null:
        print("NOT FOUND")
        return

    if node is Node3D:
        var n := node as Node3D

        print("Path: ", n.get_path())
        print("Local Position: ", n.position)
        print("Local Rotation: ", n.rotation)
        print("Local Scale: ", n.scale)
        print("Global Position: ", n.global_position)
        print("Global Rotation: ", n.global_rotation)
        print("Global Scale: ", n.global_transform.basis.get_scale())
        print("Basis Determinant: ", n.global_transform.basis.determinant())
    else:
        print("Node is not Node3D: ", node.get_class())

func _run() -> void:
    print("\n========== MODEL TRANSFORM ANALYSIS ==========")

    var player_scene = load("res://Entities/Player/player.tscn")
    var source_scene = load("res://Godot/AnimationLibrary_Godot_Standard.glb")

    if player_scene == null or source_scene == null:
        print("ERROR: Required scene missing")
        quit(1)
        return

    var player = player_scene.instantiate()

    # InventorySystem für diesen isolierten Test entfernen.
    var inventory = player.get_node_or_null("InventorySystem")
    if inventory != null:
        player.remove_child(inventory)
        inventory.free()

    root.add_child(player)
    await process_frame

    print("\n========== HIKER MODEL ==========")

    _print_transform("Player", player)
    _print_transform("male_base_mesh", player.get_node_or_null("male_base_mesh"))
    _print_transform("Hiker Armature", player.get_node_or_null("male_base_mesh/Armature"))
    _print_transform("Hiker Skeleton", player.get_node_or_null("male_base_mesh/Armature/Skeleton3D"))

    print("\n========== QUATERNIUS MODEL ==========")

    var source_root = source_scene.instantiate()
    root.add_child(source_root)
    await process_frame

    _print_transform("Quaternius Root", source_root)
    _print_transform("Quaternius Rig", source_root.get_node_or_null("Rig"))
    _print_transform("Quaternius Skeleton", source_root.get_node_or_null("Rig/Skeleton3D"))

    print("\n========== ANALYSIS FINISHED ==========")
    quit(0)