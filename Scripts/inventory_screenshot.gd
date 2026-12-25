extends SceneTree

func _initialize() -> void:
    call_deferred("_capture_inventory")


func _capture_inventory() -> void:
    var scene_path := "res://Scenes/UI/InventoryUI.tscn"
    var inventory_scene := load(scene_path) as PackedScene

    if inventory_scene == null:
        push_error("Failed to load InventoryUI.tscn")
        quit(1)
        return

    var inventory_instance := inventory_scene.instantiate()
    root.add_child(inventory_instance)

    var subviewport := inventory_instance.get_node_or_null(
        "PreviewContainer/SubViewportContainer/SubViewport"
    ) as SubViewport

    if subviewport == null:
        push_error("SubViewport not found or has incorrect type")
        quit(1)
        return

    subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

    await process_frame
    await process_frame

    var image := subviewport.get_texture().get_image()

    if image == null or image.is_empty():
        push_error("SubViewport returned an empty image")
        quit(1)
        return

    var save_path := "C:/Users/Admin/AppData/Local/Temp/inventory_preview_verification.png"
    var save_error: Error = image.save_png(save_path)

    if save_error != OK:
        push_error("PNG save failed. Error code: " + str(save_error))
        quit(1)
        return

    print(
        "SUCCESS: Screenshot saved to ",
        save_path,
        ". Dimensions: ",
        image.get_width(),
        "x",
        image.get_height()
    )

    quit(0)
