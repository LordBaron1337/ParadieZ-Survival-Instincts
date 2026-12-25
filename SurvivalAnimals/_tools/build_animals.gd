extends SceneTree
## Builds the SurvivalAnimals test batch: Deer, Wild Boar, Hawk.
## Run:  godot --headless --path . -s res://SurvivalAnimals/_tools/build_animals.gd
## Writes only inside res://SurvivalAnimals/.

const OUT := "res://SurvivalAnimals"
const DEFS := {
	"deer": "res://SurvivalAnimals/_tools/deer_def.gd",
	"boar": "res://SurvivalAnimals/_tools/boar_def.gd",
	"hawk": "res://SurvivalAnimals/_tools/hawk_def.gd",
}
const STATS := {
	"deer": {
		"name": "Deer", "biome": "Forest", "behavior": "passive", "health": 50, "damage": 8,
		"walk_speed": 2.2, "run_speed": 8.0, "detect_range": 22.0, "activity": "day", "group_size": [1, 4],
		"spawn_rate_per_min": 0.4, "flee_at_health": 0.5,
		"drops": [
			{"item": "raw_meat", "min": 2, "max": 4, "chance": 1.0},
			{"item": "hide", "min": 1, "max": 1, "chance": 1.0},
			{"item": "bone", "min": 1, "max": 2, "chance": 0.7},
			{"item": "antler", "min": 1, "max": 1, "chance": 0.4},
			{"item": "fat", "min": 1, "max": 1, "chance": 0.25},
		],
	},
	"boar": {
		"name": "Wild Boar", "biome": "Forest", "behavior": "neutral", "health": 90, "damage": 18,
		"walk_speed": 1.8, "run_speed": 7.0, "detect_range": 15.0, "activity": "day_night", "group_size": [1, 3],
		"spawn_rate_per_min": 0.3, "retaliate": true,
		"drops": [
			{"item": "raw_meat", "min": 3, "max": 5, "chance": 1.0},
			{"item": "thick_hide", "min": 1, "max": 1, "chance": 0.85},
			{"item": "bone", "min": 1, "max": 2, "chance": 0.8},
			{"item": "tusk", "min": 1, "max": 2, "chance": 0.5},
			{"item": "fat", "min": 1, "max": 2, "chance": 0.4},
		],
	},
	"hawk": {
		"name": "Hawk", "biome": "Meadow", "behavior": "neutral", "health": 30, "damage": 10,
		"walk_speed": 1.2, "run_speed": 9.0, "dive_speed": 16.0, "detect_range": 35.0, "activity": "day",
		"group_size": [1, 2], "spawn_rate_per_min": 0.3, "flying": true, "hover_height": 4.0,
		"drops": [
			{"item": "poultry_meat", "min": 1, "max": 2, "chance": 1.0},
			{"item": "feathers", "min": 2, "max": 4, "chance": 1.0},
			{"item": "bone", "min": 1, "max": 1, "chance": 0.8},
			{"item": "talon", "min": 1, "max": 2, "chance": 0.45},
			{"item": "beak", "min": 1, "max": 1, "chance": 0.3},
		],
	},
}
const BODY_SHAPE := {
	"deer": [0.42, 1.7, 0.6],
	"boar": [0.50, 1.15, 0.45],
	"hawk": [0.22, 0.55, 0.0],
}


func _init() -> void:
	for kind in DEFS:
		_build(kind)
	quit()


func _ensure_dirs(biome: String) -> void:
	for sub in ["Models", "Textures", "Animations", "Prefabs", "Icons", "Data"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("%s/%s/%s" % [OUT, biome, sub]))


func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("save failed: %s (%d)" % [path, err])
	res.take_over_path(path)


func _build(kind: String) -> void:
	var def: RefCounted = (load(DEFS[kind]) as GDScript).new()
	def.define()
	var biome: String = def.BIOME
	_ensure_dirs(biome)
	var base := "%s/%s" % [OUT, biome]
	# skeleton
	var sk: Skeleton3D = def.make_skeleton()
	# meshes (LOD0 and LOD1)
	def.D = 1.0
	var b0 = load("res://SurvivalAnimals/_tools/animal_kit.gd").Buf.new()
	def.geometry(b0)
	var mesh0: ArrayMesh = def.finish_mesh(b0)
	def.D = 0.55
	var b1 = load("res://SurvivalAnimals/_tools/animal_kit.gd").Buf.new()
	def.geometry(b1)
	var mesh1: ArrayMesh = def.finish_mesh(b1)
	# material
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("%s/Textures/%s_albedo.png" % [base, kind])
	mat.roughness = 0.9
	mat.metallic_specular = 0.2
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.rim_enabled = true
	mat.rim = 0.25
	mat.rim_tint = 0.6
	_save(mat, "%s/Models/%s_material.tres" % [base, kind])
	mesh0.surface_set_material(0, mat)
	mesh1.surface_set_material(0, mat)
	_save(mesh0, "%s/Models/%s_mesh.res" % [base, kind])
	_save(mesh1, "%s/Models/%s_mesh_lod1.res" % [base, kind])
	# skin
	var skin: Skin = def.make_skin(sk)
	# animations
	var lib := AnimationLibrary.new()
	var anims: Dictionary = def.animations()
	for an in anims:
		lib.add_animation(an, anims[an])
	_save(lib, "%s/Animations/%s_anims.res" % [base, kind])
	# prefab
	var root := CharacterBody3D.new()
	root.name = kind.capitalize()
	root.set_script(load("res://SurvivalAnimals/Core/animal_base.gd"))
	root.set_meta("animal_id", kind)
	root.set_meta("biome", biome)
	root.set_meta("data_path", "%s/Data/%s.json" % [base, kind])
	var rig := Node3D.new()
	rig.name = "Rig"
	root.add_child(rig)
	rig.owner = root
	rig.add_child(sk)
	sk.owner = root
	var mi0 := MeshInstance3D.new()
	mi0.name = "Body"
	mi0.mesh = mesh0
	mi0.skin = skin
	mi0.skeleton = NodePath("..")
	mi0.visibility_range_end = 26.0
	mi0.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi0.custom_aabb = AABB(Vector3(-1.2, -1.0, -1.6), Vector3(2.4, 2.8, 3.2))
	sk.add_child(mi0)
	mi0.owner = root
	var mi1 := MeshInstance3D.new()
	mi1.name = "BodyLOD1"
	mi1.mesh = mesh1
	mi1.skin = skin
	mi1.skeleton = NodePath("..")
	mi1.visibility_range_begin = 26.0
	mi1.visibility_range_end = 70.0
	mi1.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi1.custom_aabb = mi0.custom_aabb
	sk.add_child(mi1)
	mi1.owner = root
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.owner = root
	ap.add_animation_library("", lib)
	ap.autoplay = "idle"
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	var bs: Array = BODY_SHAPE[kind]
	cap.radius = bs[0] / 2.0
	cap.height = bs[1]
	cs.shape = cap
	cs.position = Vector3(0, bs[1] * 0.5 + bs[2], 0)
	root.add_child(cs)
	cs.owner = root
	var packed := PackedScene.new()
	var perr := packed.pack(root)
	if perr != OK:
		push_error("pack failed for " + kind)
	_save(packed, "%s/Prefabs/%s.tscn" % [base, kind])
	print("built %s  lod0_tris=%d lod1_tris=%d bones=%d anims=%d" % [
		kind, b0.IDX.size() / 3, b1.IDX.size() / 3, sk.get_bone_count(), lib.get_animation_list().size()])
	root.free()
	# data json
	var data: Dictionary = STATS[kind].duplicate(true)
	data["id"] = kind
	data["animations"] = lib.get_animation_list()
	data["mesh"] = "%s/Models/%s_mesh.res" % [base, kind]
	data["mesh_lod1"] = "%s/Models/%s_mesh_lod1.res" % [base, kind]
	data["animations_path"] = "%s/Animations/%s_anims.res" % [base, kind]
	data["prefab"] = "%s/Prefabs/%s.tscn" % [base, kind]
	data["icon"] = "%s/Icons/icon_%s.png" % [base, kind]
	data["lod"] = {"lod0_end": 26.0, "lod1_end": 70.0}
	var f := FileAccess.open("%s/Data/%s.json" % [base, kind], FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()
