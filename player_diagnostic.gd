extends SceneTree

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    print("\n========== PLAYER RUNTIME DIAGNOSTIC ==========")

    var packed = load("res://Entities/Player/player.tscn")
    if packed == null:
        print("FEHLER: Player-Szene konnte nicht geladen werden.")
        quit()
        return

    var player = packed.instantiate()
    root.add_child(player)
    await process_frame

    print("\n--- PLAYER ---")
    print("Position: ", player.global_position)
    print("Scale: ", player.scale)

    var capsule_node = player.get_node_or_null("CollisionShape3D")
    if capsule_node and capsule_node.shape is CapsuleShape3D:
        var capsule = capsule_node.shape as CapsuleShape3D
        print("\n--- CAPSULE ---")
        print("Radius: ", capsule.radius)
        print("Height: ", capsule.height)
        print("Center: ", capsule_node.global_position)
        print("Bottom Y: ", capsule_node.global_position.y - capsule.height / 2.0)
        print("Top Y: ", capsule_node.global_position.y + capsule.height / 2.0)

    var model = player.get_node_or_null("male_base_mesh")
    if model:
        print("\n--- HIKER MODEL ---")
        print("Position: ", model.global_position)
        print("Rotation degrees: ", model.global_rotation_degrees)
        print("Scale: ", model.global_basis.get_scale())

    var skeleton = player.get_node_or_null("male_base_mesh/Armature/Skeleton3D")
    if skeleton:
        print("\n--- SKELETON / FEET ---")
        print("Bone count: ", skeleton.get_bone_count())

        for i in range(skeleton.get_bone_count()):
            var bone_name = skeleton.get_bone_name(i)
            if bone_name.to_lower().contains("foot") or bone_name.to_lower().contains("hips") or bone_name.to_lower().contains("head"):
                var bone_position = skeleton.to_global(skeleton.get_bone_global_pose(i).origin)
                print(bone_name, " global position: ", bone_position)

    print("\n--- MESH BOUNDS IN PLAYER SPACE ---")
    var meshes = player.find_children("*", "MeshInstance3D", true, false)

    for mesh in meshes:
        var aabb = mesh.get_aabb()
        var min_pos = Vector3(1e20, 1e20, 1e20)
        var max_pos = Vector3(-1e20, -1e20, -1e20)

        for x in [aabb.position.x, aabb.end.x]:
            for y in [aabb.position.y, aabb.end.y]:
                for z in [aabb.position.z, aabb.end.z]:
                    var point = player.to_local(mesh.to_global(Vector3(x, y, z)))
                    min_pos = min_pos.min(point)
                    max_pos = max_pos.max(point)

        print(mesh.get_path())
        print("Bounds min: ", min_pos)
        print("Bounds max: ", max_pos)

    var pivot = player.get_node_or_null("CameraPivot")
    var camera = player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D")

    print("\n--- CAMERA ---")
    if pivot:
        print("Pivot global position: ", pivot.global_position)
    if camera:
        print("Camera global position: ", camera.global_position)
        print("Camera global rotation: ", camera.global_rotation_degrees)
        print("Camera forward: ", -camera.global_basis.z)

    var anim = player.get_node_or_null("male_base_mesh/AnimationPlayer")
    print("\n--- HIKER ANIMATIONS ---")
    if anim:
        print("Animation list: ", anim.get_animation_list())
    else:
        print("FEHLER: Hiker AnimationPlayer nicht gefunden.")

    print("\n========== DIAGNOSTIC COMPLETE ==========")
    quit()