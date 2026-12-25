extends SceneTree

func _initialize():
    print("PRUEFSKRIPT GESTARTET")
    call_deferred("inspect")

func inspect():
    print("LADE HIKER MODELL")

    var packed = load("res://Assets/Characters/hiker-rigged.glb") as PackedScene

    if packed == null:
        print("FEHLER: Modell konnte nicht geladen werden.")
        quit()
        return

    var model = packed.instantiate()
    root.add_child(model)

    print("\n========== HIKER-MATERIALANALYSE ==========")

    for node in model.find_children("*", "MeshInstance3D", true, false):
        var mesh_instance = node as MeshInstance3D

        print("\nMesh: ", mesh_instance.get_path())

        if mesh_instance.mesh == null:
            print("Kein Mesh vorhanden.")
            continue

        print("Oberflächen: ", mesh_instance.mesh.get_surface_count())

        for i in range(mesh_instance.mesh.get_surface_count()):
            var material = mesh_instance.get_surface_override_material(i)

            if material == null:
                material = mesh_instance.mesh.surface_get_material(i)

            if material == null:
                print("Surface ", i, ": KEIN MATERIAL")
            else:
                print("Surface ", i)
                print("Materialtyp: ", material.get_class())
                print("Materialname: ", material.resource_name)

                if material is StandardMaterial3D:
                    print("Albedo: ", material.albedo_color)
                    print("Albedo-Textur: ", material.albedo_texture)

    print("\n========== ANALYSE ABGESCHLOSSEN ==========")
    quit()