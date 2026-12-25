extends SceneTree

func _initialize():
    call_deferred("inspect")

func inspect():
    var packed = load("res://Assets/Characters/hiker-rigged.glb") as PackedScene
    var model = packed.instantiate()
    root.add_child(model)

    var mesh_instance = model.get_node_or_null("Armature/Skeleton3D/char1")

    print("\n========== MESH DETAILANALYSE ==========")

    if mesh_instance == null:
        print("FEHLER: Mesh nicht gefunden.")
        quit()
        return

    var mesh = mesh_instance.mesh

    print("Mesh-Typ: ", mesh.get_class())
    print("Oberflächen: ", mesh.get_surface_count())
    print("Vertices: ", mesh.get_faces().size())

    print("\n========== OBERFLAECHEN ==========")

    for i in range(mesh.get_surface_count()):
        print("Surface: ", i)
        print("Name: ", mesh.surface_get_name(i))
        print("Primitive: ", mesh.surface_get_primitive_type(i))
        print("Material: ", mesh.surface_get_material(i))

    print("\n========== SKELETT ==========")

    var skeleton = model.get_node("Armature/Skeleton3D")
    print("Knochenanzahl: ", skeleton.get_bone_count())

    for i in range(skeleton.get_bone_count()):
        print(i, ": ", skeleton.get_bone_name(i))

    print("\n========== ENDE ==========")
    quit()