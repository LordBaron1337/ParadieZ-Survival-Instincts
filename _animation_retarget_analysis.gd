extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _print_skeleton(label: String, skeleton: Skeleton3D) -> void:
    print("\n========== ", label, " ==========")

    if skeleton == null:
        print("ERROR: Skeleton missing")
        return

    for i in range(skeleton.get_bone_count()):
        var bone_name = skeleton.get_bone_name(i)
        var parent = skeleton.get_bone_parent(i)
        var parent_name = "NONE"

        if parent >= 0:
            parent_name = skeleton.get_bone_name(parent)

        var rest = skeleton.get_bone_rest(i)

        print(
            i,
            " | ", bone_name,
            " | Parent: ", parent_name,
            " | Position: ", rest.origin,
            " | Rotation: ", rest.basis.get_euler()
        )

func _run() -> void:
    print("\n========== RETARGETING ANALYSIS ==========")

    var player_scene = load("res://Entities/Player/player.tscn")
    var source_scene = load("res://Godot/AnimationLibrary_Godot_Standard.glb")

    if player_scene == null or source_scene == null:
        print("ERROR: Required scene could not be loaded.")
        quit(1)
        return

    var player = player_scene.instantiate()
    root.add_child(player)
    await process_frame

    var target_skeleton = player.get_node_or_null(
        "male_base_mesh/Armature/Skeleton3D"
    )

    var target_anim_player = player.get_node_or_null(
        "male_base_mesh/AnimationPlayer"
    )

    var source_root = source_scene.instantiate()
    root.add_child(source_root)
    await process_frame

    var source_skeleton = source_root.get_node_or_null("Rig/Skeleton3D")
    var source_anim_player = source_root.get_node_or_null("AnimationPlayer")

    _print_skeleton("HIKER REST POSES", target_skeleton)
    _print_skeleton("QUATERNIUS REST POSES", source_skeleton)

    print("\n========== ANIMATION TRACK PATHS ==========")

    if source_anim_player != null:
        var animation = source_anim_player.get_animation("Idle")

        if animation != null:
            for i in range(min(animation.get_track_count(), 15)):
                print(
                    "Track ", i,
                    " | Type: ", animation.track_get_type(i),
                    " | Path: ", animation.track_get_path(i)
                )

    print("\n========== HUMANOID PROFILE ==========")

    var profile = SkeletonProfileHumanoid.new()
    print("Profile class: ", profile.get_class())
    print("Profile bone count: ", profile.get_bone_size())

    for i in range(profile.get_bone_size()):
        print("Profile bone: ", profile.get_bone_name(i))

    print("\n========== ANALYSIS FINISHED ==========")
    quit(0)