extends SceneTree

# Bakes all Quaternius Universal Animation Library clips (res://Godot/*.res) onto
# the hiker skeleton and saves them as res://Entities/Player/Animations/PlayerAnimationLibrary.res.
#
# Run from the project folder:
#   godot --path . -s res://Scripts/tools/bake_player_animations.gd
#
# Run it again whenever a clip in res://Godot or the bone map in
# Scripts/QuaterniusAnimationHandler_final.gd changes.

const Retarget = preload("res://Scripts/QuaterniusAnimationHandler_final.gd")
const OUT_PATH := "res://Entities/Player/Animations/PlayerAnimationLibrary.res"


func _init() -> void:
	var player_scene: PackedScene = load("res://Entities/Player/player.tscn")
	var player := player_scene.instantiate()
	root.add_child(player)
	await process_frame

	var skeleton: Skeleton3D = player.get_node("hiker_rigged/Armature/Skeleton3D")
	var lib: AnimationLibrary = Retarget.build_library(skeleton, "Armature/Skeleton3D")

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_PATH.get_base_dir()))
	var err := ResourceSaver.save(lib, OUT_PATH, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("Could not save %s (error %d)" % [OUT_PATH, err])
		quit(1)
		return

	# Every clip must have a track for all hiker bones (plus the hips position track).
	var bones := skeleton.get_bone_count()
	for clip_name in lib.get_animation_list():
		var anim: Animation = lib.get_animation(clip_name)
		if anim.get_track_count() != bones + 1:
			push_error("%s has %d tracks, expected %d" % [clip_name, anim.get_track_count(), bones + 1])
	print("Baked %d clips to %s" % [lib.get_animation_list().size(), OUT_PATH])
	quit(0)
