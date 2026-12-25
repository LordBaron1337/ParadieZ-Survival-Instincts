extends SceneTree

func _initialize():
    print("\n========== QUATERNIUS RETARGET DIAGNOSTIC ==========")

    var source = load("res://Godot/AnimationLibrary_Godot_Standard.glb")
    if source == null:
        print("ERROR: Quaternius GLB could not be loaded.")
        quit()
        return

    var source_instance = source.instantiate()
    root.add_child(source_instance)

    var source_skeleton = source_instance.get_node_or_null("Rig/Skeleton3D")
    var source_player = source_instance.get_node_or_null("AnimationPlayer")

    print("SOURCE SKELETON: ", source_skeleton)
    print("SOURCE ANIMATION PLAYER: ", source_player)

    if source_skeleton != null:
        print("SOURCE BONES: ", source_skeleton.get_bone_count())
    if source_player != null:
        print("SOURCE ANIMATIONS: ", source_player.get_animation_list().size())
        for animation_name in source_player.get_animation_list():
            var animation = source_player.get_animation(animation_name)
            print("SOURCE CLIP: ", animation_name, " | tracks: ", animation.get_track_count())

    var player_scene = load("res://Entities/Player/player.tscn")
    if player_scene == null:
        print("ERROR: Player scene could not be loaded.")
        quit()
        return

    var player_instance = player_scene.instantiate()
    root.add_child(player_instance)

    var target_skeleton = player_instance.get_node_or_null("male_base_mesh/Armature/Skeleton3D")
    var target_player = player_instance.get_node_or_null("male_base_mesh/AnimationPlayer")

    print("\nTARGET SKELETON: ", target_skeleton)
    print("TARGET ANIMATION PLAYER: ", target_player)

    if target_skeleton != null:
        print("TARGET BONES: ", target_skeleton.get_bone_count())
        for i in range(target_skeleton.get_bone_count()):
            print("TARGET BONE: ", i, " | ", target_skeleton.get_bone_name(i))

    if target_player != null:
        print("\nEXISTING TARGET ANIMATIONS:")
        for animation_name in target_player.get_animation_list():
            print("TARGET CLIP: ", animation_name)

    print("\n========== DIAGNOSTIC COMPLETE ==========")
    quit()