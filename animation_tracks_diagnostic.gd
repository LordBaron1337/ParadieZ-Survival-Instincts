extends SceneTree

func _initialize():
    print("\n========== EINZELNE QUATERNIUS-ANIMATIONEN ==========")

    var dir := DirAccess.open("res://Godot")

    if dir == null:
        print("FEHLER: res://Godot nicht gefunden.")
    else:
        var files := dir.get_files()
        files.sort()

        for file in files:
            if not file.to_lower().ends_with(".res"):
                continue

            var resource = load("res://Godot/" + file)

            if resource is Animation:
                var anim: Animation = resource
                print("\nANIMATION: ", file)
                print("Dauer: ", anim.length)
                print("Track-Anzahl: ", anim.get_track_count())

                var limit := mini(anim.get_track_count(), 6)

                for i in range(limit):
                    print("  Track ", i, " | Typ: ", anim.track_get_type(i), " | Pfad: ", anim.track_get_path(i))
            else:
                print("\nNICHT ALS ANIMATION GELADEN: ", file)

    print("\n========== QUATERNIUS-GLB ANIMATIONEN ==========")

    var packed = load("res://Godot/AnimationLibrary_Godot_Standard.glb")

    if packed is PackedScene:
        var source_root = packed.instantiate()
        root.add_child(source_root)

        for anim_player in source_root.find_children("*", "AnimationPlayer", true, false):
            print("\nANIMATION PLAYER: ", anim_player.name)

            for anim_name in anim_player.get_animation_list():
                var anim: Animation = anim_player.get_animation(anim_name)
                print("  ", anim_name, " | Dauer: ", anim.length, " | Tracks: ", anim.get_track_count())

                var limit := mini(anim.get_track_count(), 4)

                for i in range(limit):
                    print("    Track ", i, " | Typ: ", anim.track_get_type(i), " | Pfad: ", anim.track_get_path(i))

        source_root.queue_free()
    else:
        print("GLB konnte nicht geladen werden.")

    print("\n========== DIAGNOSE BEENDET ==========")
    quit()