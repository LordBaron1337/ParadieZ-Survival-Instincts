extends SceneTree

func _initialize():
    call_deferred("inspect")

func inspect():
    var scene = load("res://Assets/Characters/hiker-rigged.glb")
    if scene == null:
        print("FEHLER: Hiker-Modell konnte nicht geladen werden.")
        quit()
        return

    var model = scene.instantiate()
    root.add_child(model)

    print("\n========== HIKER MODEL BOUNDS ==========")

    for node in model.find_children("*", "MeshInstance3D", true, false):
        print("\nMESH: ", node.get_path())
        print("Local Position: ", node.position)
        print("Local Rotation: ", node.rotation)
        print("Local Scale: ", node.scale)
        print("Local AABB: ", node.get_aabb())
        print("Global AABB: ", node.global_transform * node.get_aabb())

    print("\n========== SKELETON ==========")

    var skeleton = model.get_node_or_null("Armature/Skeleton3D")
    if skeleton:
        print("Bone Count: ", skeleton.get_bone_count())
        for i in range(skeleton.get_bone_count()):
            print("Bone ", i, ": ", skeleton.get_bone_name(i))
            print("Rest: ", skeleton.get_bone_rest(i))

    print("\n========== MODEL ROOT ==========")
    print("Position: ", model.position)
    print("Rotation: ", model.rotation)
    print("Scale: ", model.scale)

    print("\n========== COMPLETE ==========")
    model.free()
    quit()