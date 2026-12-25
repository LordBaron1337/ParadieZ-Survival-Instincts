extends SceneTree

func _initialize():
    print("\n===== INVENTORY RUNTIME TEST =====")

    var path = "res://Scenes/UI/InventoryUI.tscn"
    var packed = load(path)

    if packed == null or not packed is PackedScene:
        printerr("FAIL: PackedScene konnte nicht geladen werden.")
        quit(1)
        return

    print("PASS: PackedScene geladen.")

    var instance = packed.instantiate()

    if instance == null:
        printerr("FAIL: Instanziierung fehlgeschlagen.")
        quit(1)
        return

    print("PASS: Szene instanziiert.")

    if not instance is Control:
        printerr("FAIL: Root ist kein Control.")
        instance.free()
        quit(1)
        return

    print("PASS: Root ist Control.")

    var required = [
        "Background",
        "MainContainer",
        "HeaderPanel",
        "MainContent",
        "LeftPanel",
        "PreviewContainer",
        "PreviewSubViewport",
        "InventoryPanel",
        "InventoryGrid",
        "RightPanel",
        "CraftingScroll",
        "FooterPanel"
    ]

    var failed = false

    for node_name in required:
        var node = instance.find_child(node_name, true, false)
        if node == null:
            printerr("FAIL: " + node_name + " nicht gefunden.")
            failed = true
        else:
            print("PASS: " + node_name + " gefunden.")

    var grid = instance.find_child("InventoryGrid", true, false)

    if grid != null:
        if grid is GridContainer:
            print("PASS: InventoryGrid ist GridContainer.")
            print("Grid columns: ", grid.columns)
            print("Vorhandene Grid-Kinder: ", grid.get_child_count())

            if grid.columns != 8:
                printerr("FAIL: Grid hat nicht 8 Spalten.")
                failed = true
        else:
            printerr("FAIL: InventoryGrid ist kein GridContainer.")
            failed = true

    instance.free()

    if failed:
        printerr("===== TEST FAILED =====")
        quit(1)
    else:
        print("===== STRUCTURAL TEST PASSED =====")
        quit(0)
