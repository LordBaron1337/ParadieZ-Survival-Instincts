extends SceneTree

## Imports the offline world data (World/Data/*) into Terrain3D and saves:
##   World/TerrainData/terrain3d_*.res   terrain regions (height, control, colour, foliage instances)
##   World/Terrain/world_assets.tres     texture + foliage mesh assets
##   World/Terrain/world_material.tres   terrain material settings
##
## Run from the project folder after World/Tools/generate_world.py:
##   godot --path . -s res://World/Tools/build_world.gd

const DATA_DIR := "res://World/Data/"
const TERRAIN_DIR := "res://World/TerrainData"
const TEX_DIR := "res://World/Textures/Terrain/"
const ASSETS_PATH := "res://World/Terrain/world_assets.tres"
const MATERIAL_PATH := "res://World/Terrain/world_material.tres"
const MESH_DIR := "res://World/Meshes"
const WORLD_SIZE := 10240
const HALF := 5120
const REGION_SIZE := 256
# Vegetation is placed by Proton Scatter (World/Scatter/world_scatter.tscn). Set this to true to
# bake the old Terrain3D instancer foliage from World/Data/instances_*.bin into the regions again.
const BAKE_TERRAIN_FOLIAGE := false


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_DIR + "world.json"))
	if meta.is_empty():
		push_error("world.json missing - run World/Tools/generate_world.py first")
		quit(1)
		return

	var terrain := Terrain3D.new()
	root.add_child(terrain)
	await process_frame
	await process_frame
	terrain.region_size = REGION_SIZE
	terrain.mesh_size = 64
	terrain.mesh_lods = 6
	terrain.free_editor_textures = false
	terrain.name = "WorldTerrain"

	# ---- assets
	var assets := Terrain3DAssets.new()
	for td in meta["textures"]:
		var ta := Terrain3DTextureAsset.new()
		ta.name = String(td["name"])
		var alb: Texture2D = load(TEX_DIR + String(td["albedo"]))
		var nrm: Texture2D = load(TEX_DIR + String(td["normal"]))
		ta.albedo_texture = alb
		ta.normal_texture = nrm
		ta.uv_scale = float(td["uv"])
		assets.set_texture_asset(int(td["id"]), ta)
		if alb == null or nrm == null:
			push_error("texture files missing for " + String(td["name"]))
	print("texture assets: ", assets.get_texture_count(), " albedo rid ok=", assets.get_albedo_array_rid().is_valid())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESH_DIR))
	for md in meta["meshes"]:
		var ma := Terrain3DMeshAsset.new()
		ma.name = String(md["name"])
		# The FBX meshes are Z-up and 1/100 scale with the transform on the MeshInstance3D node;
		# Terrain3D uses the raw mesh of the scene, so bake the node transform into a new scene.
		var scene_path := _bake_foliage(String(md["name"]), String(md["file"]))
		ma.scene_file = load(scene_path)
		ma.last_lod = 0
		ma.lod0_range = float(md["range"])
		ma.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_ON if bool(md["shadow"]) else RenderingServer.SHADOW_CASTING_SETTING_OFF
		ma.height_offset = float(md["offset"])
		assets.set_mesh_asset(int(md["id"]), ma)
		if ma.scene_file == null:
			push_error("mesh scene missing: " + String(md["file"]))
	print("mesh assets: ", assets.get_mesh_count(), " first lod_count=", assets.get_mesh_asset(0).get_lod_count(), " first mesh=", assets.get_mesh_asset(0).get_mesh(0))
	terrain.assets = assets

	# ---- material
	var mat := Terrain3DMaterial.new()
	terrain.material = mat
	await process_frame
	for pair in [["blend_sharpness", 0.62], ["flat_terrain_normals", false], ["region_blend", 0.25], ["ground_level", 0.0]]:
		mat.set_shader_param(StringName(pair[0]), pair[1])
	terrain.material = mat
	await process_frame

	# ---- maps
	var hbytes := FileAccess.get_file_as_bytes(DATA_DIR + "height.f32")
	var cbytes := FileAccess.get_file_as_bytes(DATA_DIR + "control.bin")
	var colbytes := FileAccess.get_file_as_bytes(DATA_DIR + "color.bin")
	if hbytes.size() != WORLD_SIZE * WORLD_SIZE * 4 or cbytes.size() != WORLD_SIZE * WORLD_SIZE * 4 or colbytes.size() != WORLD_SIZE * WORLD_SIZE * 4:
		push_error("map files missing or wrong size")
		quit(1)
		return
	var himg := Image.create_from_data(WORLD_SIZE, WORLD_SIZE, false, Image.FORMAT_RF, hbytes)
	var cimg := Image.create_from_data(WORLD_SIZE, WORLD_SIZE, false, Image.FORMAT_RF, cbytes)
	var colimg := Image.create_from_data(WORLD_SIZE, WORLD_SIZE, false, Image.FORMAT_RGBA8, colbytes)
	terrain.data.import_images([himg, cimg, colimg], Vector3(-HALF, 0, -HALF), 0.0, 1.0)
	print("imported: regions=", terrain.data.get_region_count(), " height range=", terrain.data.get_height_range(), " t=", Time.get_ticks_msec() - t0, "ms")

	# ---- foliage instances
	var heights := hbytes.to_float32_array()
	var total := 0
	for entry in (meta["counts"] if BAKE_TERRAIN_FOLIAGE else []):
		var id := int(entry["id"])
		var ib := FileAccess.get_file_as_bytes(DATA_DIR + "instances_%d.bin" % id)
		var f := ib.to_float32_array()
		var n := f.size() / 12
		var xforms: Array[Transform3D] = []
		xforms.resize(n)
		for i in n:
			var o := i * 12
			# rows of the 3x3 matrix are stored row-major; Basis takes the three columns
			var b := Basis(Vector3(f[o], f[o + 3], f[o + 6]), Vector3(f[o + 1], f[o + 4], f[o + 7]), Vector3(f[o + 2], f[o + 5], f[o + 8]))
			var x := f[o + 9]
			var z := f[o + 11]
			var ix := clampi(roundi(x + HALF), 0, WORLD_SIZE - 1)
			var iz := clampi(roundi(z + HALF), 0, WORLD_SIZE - 1)
			var y: float = heights[iz * WORLD_SIZE + ix] + f[o + 10]
			xforms[i] = Transform3D(b, Vector3(x, y, z))
		terrain.instancer.add_transforms(id, xforms, PackedColorArray(), false)
		total += n
	terrain.instancer.update_mmis(-1, Vector2i(2147483647, 2147483647), true)
	print("instances added: ", total, " t=", Time.get_ticks_msec() - t0, "ms")

	# ---- save
	var abs_dir := ProjectSettings.globalize_path(TERRAIN_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ASSETS_PATH.get_base_dir()))
	var d := DirAccess.open(TERRAIN_DIR)
	if d != null:
		for fn in d.get_files():
			if fn.ends_with(".res") or fn.ends_with(".uid"):
				d.remove(fn)
	terrain.data.save_directory(abs_dir)
	var err := ResourceSaver.save(assets, ASSETS_PATH)
	if err != OK:
		push_error("could not save assets: %d" % err)
	err = ResourceSaver.save(mat, MATERIAL_PATH)
	if err != OK:
		push_error("could not save material: %d" % err)
	var files := DirAccess.get_files_at(TERRAIN_DIR)
	print("saved ", files.size(), " region files to ", TERRAIN_DIR, " in ", Time.get_ticks_msec() - t0, "ms")
	# sanity checks
	print("check h(0,0,0)=", terrain.data.get_height(Vector3.ZERO), " control base at (0,0,0)=", terrain.data.get_control_base_id(Vector3.ZERO), " overlay=", terrain.data.get_control_overlay_id(Vector3.ZERO))
	quit(0)


func _bake_foliage(asset_name: String, fbx_path: String) -> String:
	var out_path := MESH_DIR + "/" + asset_name + ".scn"
	var packed: PackedScene = load(fbx_path)
	var src: Node = packed.instantiate()
	var src_mi: MeshInstance3D = null
	for c in src.get_children():
		if c is MeshInstance3D:
			src_mi = c
			break
	if src_mi == null:
		push_error("no MeshInstance3D in " + fbx_path)
		src.free()
		return out_path
	var xf := src_mi.transform
	var out_mesh := ArrayMesh.new()
	for s in src_mi.mesh.get_surface_count():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(src_mi.mesh, s, xf)
		st.commit(out_mesh)
		out_mesh.surface_set_material(s, src_mi.get_active_material(s))
	src.free()
	var mi := MeshInstance3D.new()
	mi.name = asset_name
	mi.mesh = out_mesh
	var ps := PackedScene.new()
	var err := ps.pack(mi)
	if err == OK:
		err = ResourceSaver.save(ps, out_path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("could not save baked foliage %s: %d" % [out_path, err])
	mi.free()
	return out_path
