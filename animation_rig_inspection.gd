extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    print("\n========== HIKER PLAYER SCENE ==========")
    var player_scene = load("res://Entities/Player/player.tscn")
    if player_scene == null:
        print("ERROR: Player scene could not load")
        quit()
        return

    var player = player_scene.instantiate()
    root.add_child(player)
    await process_frame
    inspect_tree(player)

    print("\n========== QUATERNIUS SOURCE GLB ==========")
    var source_scene = load("res://Godot/AnimationLibrary_Godot_Standard.glb")
    if source_scene == null:
        print("ERROR: Quaternius GLB could not load")
        quit()
        return

    print("Resource class: ", source_scene.get_class())

    if source_scene is PackedScene:
        var source = source_scene.instantiate()
        root.add_child(source)
        await process_frame
        inspect_tree(source)

    print("\n========== INSPECTION COMPLETE ==========")
    quit()

func inspect_tree(node: Node) -> void:
    if node is Skeleton3D:
        print("\nSKELETON: ", node.get_path())
        print("BONE COUNT: ", node.get_bone_count())
        for i in range(node.get_bone_count()):
            print("BONE ", i, ": ", node.get_bone_name(i))

    if node is AnimationPlayer:
        print("\nANIMATION PLAYER: ", node.get_path())
        var names = node.get_animation_list()
        print("ANIMATION COUNT: ", names.size())

        for animation_name in names:
            var animation = node.get_animation(animation_name)
            print("\nANIMATION: ", animation_name)
            print("DURATION: ", animation.length)
            print("TRACK COUNT: ", animation.get_track_count())

            for i in range(mini(animation.get_track_count(), 8)):
                print("TRACK ", i, ": ", animation.track_get_path(i))

    for child in node.get_children():
        inspect_tree(child)