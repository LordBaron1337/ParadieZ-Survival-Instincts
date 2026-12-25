extends SceneTree

func _print_class_info(class_name_to_check: String) -> void:
    print("\n========== ", class_name_to_check, " ==========")

    if not ClassDB.class_exists(class_name_to_check):
        print("CLASS NOT FOUND")
        return

    print("Class exists: YES")

    var properties = ClassDB.class_get_property_list(class_name_to_check, true)

    print("\nProperties:")

    for property in properties:
        print(
            property.get("name", "?"),
            " | Type: ",
            property.get("type", "?")
        )

    var methods = ClassDB.class_get_method_list(class_name_to_check, true)

    print("\nRelevant methods:")

    for method in methods:
        var method_name = str(method.get("name", ""))

        if (
            "profile" in method_name.to_lower()
            or "bone" in method_name.to_lower()
            or "skeleton" in method_name.to_lower()
            or "retarget" in method_name.to_lower()
        ):
            print(method_name)

func _run() -> void:
    print("\n========== GODOT RETARGET API ANALYSIS ==========")

    _print_class_info("RetargetModifier3D")
    _print_class_info("BoneMap")
    _print_class_info("SkeletonProfileHumanoid")
    _print_class_info("Skeleton3D")

    print("\n========== HUMANOID PROFILE TEST ==========")

    var profile = SkeletonProfileHumanoid.new()
    var bone_map = BoneMap.new()

    bone_map.profile = profile

    print("Profile assigned: ", bone_map.profile != null)
    print("Profile bone count: ", profile.get_bone_size())

    var mappings = {
        "Hips": "Hips",
        "Spine": "Spine",
        "Chest": "Spine02",
        "UpperChest": "Spine01",
        "Neck": "neck",
        "Head": "Head",
        "LeftShoulder": "LeftShoulder",
        "LeftUpperArm": "LeftArm",
        "LeftLowerArm": "LeftForeArm",
        "LeftHand": "LeftHand",
        "RightShoulder": "RightShoulder",
        "RightUpperArm": "RightArm",
        "RightLowerArm": "RightForeArm",
        "RightHand": "RightHand",
        "LeftUpperLeg": "LeftUpLeg",
        "LeftLowerLeg": "LeftLeg",
        "LeftFoot": "LeftFoot",
        "LeftToes": "LeftToeBase",
        "RightUpperLeg": "RightUpLeg",
        "RightLowerLeg": "RightLeg",
        "RightFoot": "RightFoot",
        "RightToes": "RightToeBase"
    }

    print("\nProposed Hiker mappings:")

    for profile_bone in mappings:
        var skeleton_bone = mappings[profile_bone]

        print(profile_bone, " -> ", skeleton_bone)

        bone_map.set_skeleton_bone_name(
            profile_bone,
            skeleton_bone
        )

    print("\nMappings assigned.")

    for profile_bone in mappings:
        print(
            profile_bone,
            " = ",
            bone_map.get_skeleton_bone_name(profile_bone)
        )

    print("\n========== ANALYSIS FINISHED ==========")
    quit(0)

func _initialize() -> void:
    call_deferred("_run")