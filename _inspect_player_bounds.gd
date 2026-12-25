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
    var inventory = player.get_node_or_null("InventorySystem")
    if inventory:
        inventory.set_script(null)

    root.add_child(player)
    await process_frame

    print("\n========== MODEL BOUNDS ==========")

    for node in player.find_children("*", "MeshInstance3D", true, false):
        print("\nMesh: ", player.get_path_to(node))
        print("Local Position: ", node.position)
        print("Global Position: ", node.global_position)
        print("Local Scale: ", node.scale)

        if node.mesh:
            print("Local AABB: ", node.get_aabb())
            print("Global AABB: ", node.get_aabb().transformed(node.global_transform))

    print("\n========== CAMERA SETTINGS ==========")

    var camera = player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D")
    if camera:
        print("Camera Position: ", camera.position)
        print("Camera Rotation: ", camera.rotation)
        print("Camera FOV: ", camera.fov)
        print("Camera Near: ", camera.near)
        print("Camera Far: ", camera.far)
        print("Current: ", camera.current)

    var spring = player.get_node_or_null("CameraPivot/SpringArm3D")
    if spring:
        print("Spring Length: ", spring.spring_length)
        print("Collision Mask: ", spring.collision_mask)
        print("Margin: ", spring.margin)

    print("\n========== PLAYER SCRIPT ANIMATION ==========")
    var player_script = FileAccess.open("res://Entities/Player/player.gd", FileAccess.READ)
    if player_script:
        var lines = player_script.get_as_text().split("\n")
        for i in range(lines.size()):
            if i < 45 or (i >= 330 and i <= 375):
                print(str(i + 1) + ": " + lines[i])

    print("\n========== INSPECTION COMPLETE ==========")
    player.queue_free()
    quit()