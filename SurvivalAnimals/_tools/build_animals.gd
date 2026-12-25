extends SceneTree
## Builds the SurvivalAnimals set (test batch + spec driven animals).
## Run:  godot --headless --path . -s res://SurvivalAnimals/_tools/build_animals.gd
## Writes only inside res://SurvivalAnimals/.

const OUT := "res://SurvivalAnimals"
const KIT := "res://SurvivalAnimals/_tools/animal_kit.gd"
const BASE_SCRIPT := "res://SurvivalAnimals/Core/animal_base.gd"
const SPEC_DIR := "res://SurvivalAnimals/_tools/specs"
const DEFS := {
	"deer": "res://SurvivalAnimals/_tools/deer_def.gd",
	"boar": "res://SurvivalAnimals/_tools/boar_def.gd",
	"hawk": "res://SurvivalAnimals/_tools/hawk_def.gd",
}
const BUILDERS := {
	"quad": "res://SurvivalAnimals/_tools/quad_def.gd",
	"bird": "res://SurvivalAnimals/_tools/bird_def.gd",
	"fish": "res://SurvivalAnimals/_tools/fish_def.gd",
	"snake": "res://SurvivalAnimals/_tools/snake_def.gd",
	"frog": "res://SurvivalAnimals/_tools/frog_def.gd",
	"turtle": "res://SurvivalAnimals/_tools/turtle_def.gd",
	"crab": "res://SurvivalAnimals/_tools/crab_def.gd",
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


func _init() -> void:
	for kind in DEFS:
		_build_legacy(kind)
	for path in _spec_files():
		_build_spec_file(path)
	quit()


func _spec_files() -> Array:
	var out: Array = []
	var d := DirAccess.open(SPEC_DIR)
	if d == null:
		push_error("spec dir missing: " + SPEC_DIR)
		return out
	for f in d.get_files():
		if f.ends_with(".json"):
			out.append("%s/%s" % [SPEC_DIR, f])
	out.sort()
	return out


func _ensure_dirs(biome: String) -> void:
	for sub in ["Models", "Textures", "Animations", "Prefabs", "Icons", "Data"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("%s/%s/%s" % [OUT, biome, sub]))


func _save(res: Resource, path: String) -> void:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("save failed: %s (%d)" % [path, err])
	res.take_over_path(path)


func _cells_dict(cells: Array) -> Dictionary:
	var d := {}
	for i in cells.size():
		d[String(cells[i][0])] = i
	return d


func _mesh_aabb(b) -> AABB:
	var mn := Vector3(INF, INF, INF)
	var mx := Vector3(-INF, -INF, -INF)
	for v in b.V:
		mn = mn.min(v)
		mx = mx.max(v)
	if mn.x == INF:
		return AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
	return AABB(mn, mx - mn)


## Shared writer: mesh, material, skin, animation library, prefab and data JSON.
func _write(kind: String, biome: String, def, data: Dictionary, body: AABB) -> void:
	_ensure_dirs(biome)
	var base := "%s/%s" % [OUT, biome]
	var sk: Skeleton3D = def.make_skeleton()
	def.D = 1.0
	var b0 = load(KIT).Buf.new()
	def.geometry(b0)
	var mesh0: ArrayMesh = def.finish_mesh(b0)
	def.D = 0.55
	var b1 = load(KIT).Buf.new()
	def.geometry(b1)
	var mesh1: ArrayMesh = def.finish_mesh(b1)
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
	var skin: Skin = def.make_skin(sk)
	var lib := AnimationLibrary.new()
	var anims: Dictionary = def.animations()
	for an in anims:
		lib.add_animation(an, anims[an])
	_save(lib, "%s/Animations/%s_anims.res" % [base, kind])
	# prefab
	var root := CharacterBody3D.new()
	root.name = kind.capitalize()
	root.set_script(load(BASE_SCRIPT))
	root.set_meta("animal_id", kind)
	root.set_meta("biome", biome)
	root.set_meta("data_path", "%s/Data/%s.json" % [base, kind])
	var rig := Node3D.new()
	rig.name = "Rig"
	root.add_child(rig)
	rig.owner = root
	rig.add_child(sk)
	sk.owner = root
	var aabb := body.grow(0.4)
	var mi0 := MeshInstance3D.new()
	mi0.name = "Body"
	mi0.mesh = mesh0
	mi0.skin = skin
	mi0.skeleton = NodePath("..")
	mi0.visibility_range_end = 26.0
	mi0.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mi0.custom_aabb = aabb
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
	mi1.custom_aabb = aabb
	sk.add_child(mi1)
	mi1.owner = root
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	ap.owner = root
	ap.add_animation_library("", lib)
	ap.autoplay = "idle"
	# capsule collision fitted to the mesh
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	var hx: float = maxf(body.size.x, body.size.z) * 0.5
	var hy: float = maxf(body.size.y, 0.15)
	cap.radius = clampf(hx * 0.7, 0.06, 1.2)
	cap.height = maxf(hy, cap.radius * 2.0)
	cs.shape = cap
	cs.position = Vector3(0, body.position.y + hy * 0.5, body.position.z + body.size.z * 0.0)
	root.add_child(cs)
	cs.owner = root
	var packed := PackedScene.new()
	var perr := packed.pack(root)
	if perr != OK:
		push_error("pack failed for " + kind)
	_save(packed, "%s/Prefabs/%s.tscn" % [base, kind])
	print("built %-16s tris=%5d lod1=%5d bones=%2d anims=%d aabb=%s" % [
		kind, b0.IDX.size() / 3, b1.IDX.size() / 3, sk.get_bone_count(), lib.get_animation_list().size(), str(aabb)])
	root.free()
	data["id"] = kind
	data["biome"] = biome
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


func _build_legacy(kind: String) -> void:
	var def: RefCounted = (load(DEFS[kind]) as GDScript).new()
	def.define()
	# measure the mesh through the kit buffer
	def.D = 1.0
	var probe = load(KIT).Buf.new()
	def.geometry(probe)
	var body := _mesh_aabb(probe)
	_write(kind, def.BIOME, def, STATS[kind].duplicate(true), body)


func _build_spec_file(path: String) -> void:
	var txt := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("bad spec json: " + path)
		return
	var biome: String = String(parsed.get("biome", "Forest"))
	for a in parsed.get("animals", []):
		_build_spec(a, biome)


func _build_spec(a: Dictionary, biome: String) -> void:
	var kind := String(a.get("id", "animal"))
	var builder := String(a.get("builder", "quad"))
	if not BUILDERS.has(builder):
		push_error("unknown builder '%s' for %s" % [builder, kind])
		return
	var def: RefCounted = (load(BUILDERS[builder]) as GDScript).new()
	var sp: Dictionary = (a.get("shape", {}) as Dictionary).duplicate(true)
	sp["cells"] = _cells_dict(a.get("cells", []))
	def.sp = sp
	def.define()
	def.D = 1.0
	var probe = load(KIT).Buf.new()
	def.geometry(probe)
	var body := _mesh_aabb(probe)
	var data := {}
	for key in ["name", "behavior", "health", "damage", "walk_speed", "run_speed", "detect_range",
			"activity", "group_size", "spawn_rate_per_min", "flying", "swimming", "hover_height"]:
		if a.has(key):
			data[key] = a[key]
	var drops: Array = []
	for d in a.get("drops", []):
		drops.append({"item": String(d[0]), "min": int(d[1]), "max": int(d[2]), "chance": float(d[3])})
	data["drops"] = drops
	if String(data.get("behavior", "passive")) == "passive":
		data["flee_at_health"] = 0.5
	elif String(data.get("behavior", "passive")) == "neutral":
		data["retaliate"] = true
	if bool(a.get("swimming", false)):
		data["swim_height"] = -0.35
	_write(kind, biome, def, data, body)
