extends SceneTree

const FOLIAGE_SHADER := "res://World/Shaders/foliage.gdshader"
const MESH_DIRS := ["res://World/Meshes", "res://World/Meshes/Env"]

func _init() -> void:
	var shader: Shader = load(FOLIAGE_SHADER)
	var total := 0
	for base_dir in MESH_DIRS:
		var dir := DirAccess.open(base_dir)
		if dir == null:
			continue
		dir.list_dir_begin()
		var fn := dir.get_next()
		while fn != "":
			if not dir.current_is_dir() and fn.ends_with(".scn"):
				var path: String = base_dir + "/" + fn
				if _polish_scene(path, shader):
					total += 1
			fn = dir.get_next()
		dir.list_dir_end()
	print("polished mesh scenes: ", total)
	quit(0)

func _polish_scene(path: String, shader: Shader) -> bool:
	var ps: PackedScene = load(path)
	if ps == null:
		return false
	var root := ps.instantiate()
	var changed := false
	var mesh_instances: Array = []
	if root is MeshInstance3D:
		mesh_instances.append(root)
	for c in root.find_children("*", "MeshInstance3D", true, false):
		mesh_instances.append(c)
	for mi in mesh_instances:
		# material_override (used by env props)
		if mi.material_override != null:
			var mo: Material = mi.material_override
			var new_mo: Material = _polish_material(mo, shader)
			if new_mo != mo or mo is StandardMaterial3D:
				mi.material_override = new_mo
				changed = true
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var mat: Material = mi.get_surface_override_material(i)
			if mat == null:
				mat = mesh.surface_get_material(i)
			if mat == null:
				continue
			var new_mat: Material = _polish_material(mat, shader)
			if new_mat != mat or mat is StandardMaterial3D:
				if new_mat != mat:
					mi.set_surface_override_material(i, new_mat)
				changed = true
	if not changed:
		root.free()
		return false
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	root.free()
	if err != OK:
		push_error("could not save " + path + ": " + str(err))
		return false
	print("  polished ", path)
	return true

func _polish_material(mat: Material, shader: Shader) -> Material:
	if mat is StandardMaterial3D:
		var sm: StandardMaterial3D = mat
		var mat_name := String(sm.resource_name)
		var tex_name := ""
		if sm.albedo_texture != null:
			tex_name = String(sm.albedo_texture.resource_path)
		var leafy := _is_leafy(mat_name, tex_name)
		if leafy:
			var fm := ShaderMaterial.new()
			fm.shader = shader
			fm.set_shader_parameter("albedo_tex", sm.albedo_texture)
			fm.set_shader_parameter("normal_tex", sm.normal_texture)
			fm.set_shader_parameter("use_normal", sm.normal_texture != null)
			fm.set_shader_parameter("albedo_tint", sm.albedo_color)
			fm.set_shader_parameter("roughness", clampf(sm.roughness, 0.35, 0.75))
			fm.set_shader_parameter("backlight_strength", 0.42)
			fm.set_shader_parameter("wind_strength", 0.04)
			fm.set_shader_parameter("wind_speed", 1.25)
			fm.set_shader_parameter("alpha_scissor", 0.35 if sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.45)
			fm.render_priority = sm.render_priority
			fm.resource_name = mat_name + "_foliage"
			return fm
		# solid materials: improve roughness/normal/backlight
		if sm.roughness > 0.95:
			sm.roughness = 0.86
		if sm.normal_texture != null and sm.normal_scale < 0.8:
			sm.normal_scale = 1.0
		if mat_name.to_lower().contains("leaf") == false and mat_name.to_lower().contains("grass") == false:
			sm.backlight_enabled = false
		sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return sm
	return mat

func _is_leafy(mat_name: String, tex_name: String) -> bool:
	var n := (mat_name + " " + tex_name).to_lower()
	for key in ["leaf", "leaves", "grass", "fern", "plant", "clover", "flower", "petal", "reed", "lily", "bush", "frond"]:
		if n.find(key) >= 0:
			return true
	# env reed materials are StandardMaterial3D with grass texture; detect by texture name
	if n.find("grass_alb") >= 0 or n.find("forest_alb") >= 0:
		return true
	return false
