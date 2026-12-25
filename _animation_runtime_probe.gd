extends SceneTree

func _initialize() -> void:
    call_deferred("_run_probe")

func _run_probe() -> void:
    print("\n========== HIKER PLAYER SCENE ==========")

    var player_scene = load("res://Entities/Player/player.tscn")

    if not player_scene is PackedScene:
        print("ERROR: Player scene could not be loaded.")
        quit(1)
        return

    var player = player_scene.instantiate()
    root.add_child(player)

    await process_frame

    var target_skeleton = player.get_node_or_null("male_base_mesh/Armature/Skeleton3D")
    var target_anim_player = player.get_node_or_null("male_base_mesh/AnimationPlayer")

    if target_skeleton != null:
        print("Hiker skeleton: FOUND")
        print("Hiker bone count: ", target_skeleton.get_bone_count())
        for i in range(target_skeleton.get_bone_count()):
            print("Hiker bone ", i, ": ", target_skeleton.get_bone_name(i))
    else:
        print("ERROR: Hiker skeleton NOT FOUND")

    if target_anim_player != null:
        print("\nHiker AnimationPlayer: FOUND")
        print("Hiker animations: ", target_anim_player.get_animation_list())
    else:
        print("ERROR: Hiker AnimationPlayer NOT FOUND")

    print("\n========== QUATERNIUS SOURCE ==========")

    var source_resource = load("res://Godot/AnimationLibrary_Godot_Standard.glb")

    if source_resource is PackedScene:
        print("Quaternius resource type: PackedScene")

        var source_root = source_resource.instantiate()
        root.add_child(source_root)

        await process_frame

        var source_skeleton = source_root.get_node_or_null("Rig/Skeleton3D")
        var source_anim_player = source_root.get_node_or_null("AnimationPlayer")

        if source_skeleton != null:
            print("Quaternius skeleton: FOUND")
            print("Quaternius bone count: ", source_skeleton.get_bone_count())
            for i in range(source_skeleton.get_bone_count()):
                print("Source bone ", i, ": ", source_skeleton.get_bone_name(i))
        else:
            print("ERROR: Quaternius skeleton NOT FOUND")

        if source_anim_player != null:
            print("\nQuaternius AnimationPlayer: FOUND")
            var names = source_anim_player.get_animation_list()
            print("Quaternius animation count: ", names.size())
            print("Quaternius animation names: ", names)

            for animation_name in names:
                var animation = source_anim_player.get_animation(animation_name)
                print("Animation: ", animation_name,
                    " | Length: ", animation.length,
                    " | Tracks: ", animation.get_track_count())
        else:
            print("ERROR: Quaternius AnimationPlayer NOT FOUND")

    else:
        print("ERROR: Quaternius resource is not a PackedScene: ", source_resource)

    print("\n========== HANDLER STATUS ==========")

    var handler = player.get_node_or_null("QuaterniusAnimationHandler")

    if handler != null:
        print("Handler: FOUND")
        if handler.has_method("get_is_initialized"):
            print("Initialized: ", handler.get_is_initialized())
        if handler.has_method("get_available_animations"):
            print("Available animations: ", handler.get_available_animations())
    else:
        print("ERROR: Handler NOT FOUND")

    print("\n========== PROBE FINISHED ==========")

    quit(0)