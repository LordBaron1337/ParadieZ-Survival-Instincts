extends SceneTree

func _initialize():
    call_deferred("inspect")

func inspect():
    var scene = load("res://Assets/Characters/hiker-rigged.glb")
    var model = scene.instantiate()
    root.add_child(model)

    print("\n========== FULL TRANSFORM CHAIN ==========")

    for path in [
        "Armature",
        "Armature/Skeleton3D",
        "Armature/Skeleton3D/char1"
    ]:
        var node = model.get_node_or_null(path)
        if node:
            print("\nNODE: ", path)
            print("Local Transform: ", node.transform)
            print("Global Transform: ", node.global_transform)
            print("Global Scale: ", node.global_transform.basis.get_scale())

    var skeleton = model.get_node("Armature/Skeleton3D")

    print("\n========== SKELETON GLOBAL BONE POSITIONS ==========")

    for bone_name in ["Hips", "LeftFoot", "RightFoot", "Head"]:
        var index = skeleton.find_bone(bone_name)
        if index >= 0:
            print(bone_name, ": ", skeleton.global_transform * skeleton.get_bone_global_pose(index).origin)

    print("\n========== COMPLETE ==========")
    model.free()
    quit()