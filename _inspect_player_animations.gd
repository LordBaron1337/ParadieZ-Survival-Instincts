extends SceneTree

func _initialize():
    call_deferred("inspect")

func inspect():
    print("\n========== HIKER GLB ANIMATIONS ==========")
    var glb = load("res://Assets/Characters/hiker-rigged.glb") as PackedScene
    if glb:
        var model = glb.instantiate()
        var glb_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
        if glb_player:
            print("GLB AnimationPlayer: ", glb_player.get_path())
            for anim_name in glb_player.get_animation_list():
                var anim = glb_player.get_animation(anim_name)
                print("\nAnimation: ", anim_name)
                print("Length: ", anim.length)
                print("Tracks: ", anim.get_track_count())
                print("Loop mode: ", anim.loop_mode)
                for i in range(anim.get_track_count()):
                    print("  Track ", i, ": ", anim.track_get_path(i),
                        " | Keys: ", anim.track_get_key_count(i))
        else:
            print("FEHLER: Kein GLB AnimationPlayer gefunden.")
        model.free()

    print("\n========== PLAYER SCENE ==========")
    var packed = load("res://Entities/Player/player.tscn") as PackedScene
    if packed:
        var player = packed.instantiate()
        print("Player scene instantiated.")
        for node in player.find_children("*", "AnimationPlayer", true, false):
            var ap = node as AnimationPlayer
            print("\nAnimationPlayer: ", ap.get_path())
            print("Animations: ", ap.get_animation_list())
        var skeleton = player.find_child("Skeleton3D", true, false) as Skeleton3D
        if skeleton:
            print("\nSkeleton path: ", player.get_path_to(skeleton))
            print("Bone count: ", skeleton.get_bone_count())
        else:
            print("FEHLER: Kein Skeleton3D in Player-Szene gefunden.")
        player.free()
    else:
        print("FEHLER: Player-Szene konnte nicht geladen.")

    quit()
