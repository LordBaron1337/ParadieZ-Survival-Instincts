extends SceneTree

func _initialize():
    call_deferred("inspect")

func inspect():
    var scene = load("res://Entities/Player/player.tscn")
    if scene == null:
        print("FEHLER: Player-Szene konnte nicht geladen werden.")
        quit()
        return

    var player = scene.instantiate()

    # Automatische Scripts während der Diagnose deaktivieren.
    player.set_script(null)

    var inventory = player.get_node_or_null("InventorySystem")
    if inventory:
        inventory.set_script(null)

    root.add_child(player)

    print("\n========== PLAYER ALIGNMENT ==========")

    for path in [
        "CollisionShape3D",
        "CameraPivot",
        "CameraPivot/SpringArm3D",
        "CameraPivot/SpringArm3D/Camera3D",
        "male_base_mesh",
        "male_base_mesh/Armature",
        "male_base_mesh/Armature/Skeleton3D"
    ]:
        var node = player.get_node_or_null(path)
        if node:
            print("\nNODE: ", path)
            print("Position: ", node.position)
            print("Rotation: ", node.rotation)
            print("Scale: ", node.scale)
            print("Global Position: ", node.global_position)

            if node is CollisionShape3D and node.shape is CapsuleShape3D:
                print("Capsule Radius: ", node.shape.radius)
                print("Capsule Height: ", node.shape.height)

            if node is SpringArm3D:
                print("Spring Length: ", node.spring_length)

    print("\n========== ANIMATION PLAYER ==========")

    for node in player.find_children("*", "AnimationPlayer", true, false):
        print("Path: ", player.get_path_to(node))
        print("Animations: ", node.get_animation_list())

    print("\n========== INSPECTION COMPLETE ==========")
    player.free()
    quit()