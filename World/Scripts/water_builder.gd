extends RefCounted

## Builds all water surfaces of the world from World/Data/world.json:
## the south-east sea, the lakes, the swamp pools, the river ribbons and waterfall curtains + spray.

const WorldMaterials := preload("res://World/Scripts/world_materials.gd")
const WATER_SHADER := "res://World/Shaders/water.gdshader"
const FALL_SHADER := "res://World/Shaders/waterfall.gdshader"
const NOISE_TEX := "res://World/Textures/water_noise.png"
const PUFF_TEX := "res://World/Textures/soft_puff.png"
const HEIGHT_PATH := "res://World/Data/height.f32"
const WORLD_SIZE := 4096
const HALF_EXTENT := 2048.0

static var _heights := PackedFloat32Array()
static var _heights_ready := false
static var _world_size := WORLD_SIZE
static var _half_extent := HALF_EXTENT

static func _set_world(meta: Dictionary) -> void:
	_world_size = int(meta.get("world_size", WORLD_SIZE))
	_half_extent = float(meta.get("half", HALF_EXTENT))

static func _load_heights() -> void:
	if _heights_ready:
		return
	if not FileAccess.file_exists(HEIGHT_PATH):
		_heights_ready = true
		return
	_heights = FileAccess.get_file_as_bytes(HEIGHT_PATH).to_float32_array()
	_heights_ready = true

static func _terrain_height(x: float, z: float) -> float:
	_load_heights()
	if _heights.is_empty():
		return 0.0
	var ix := clampi(roundi(x + _half_extent), 0, _world_size - 1)
	var iz := clampi(roundi(z + _half_extent), 0, _world_size - 1)
	return _heights[iz * _world_size + ix]


static func build(parent: Node3D, meta: Dictionary) -> Node3D:
	_set_world(meta)
	var root := Node3D.new()
	root.name = "Water"
	parent.add_child(root)
	var noise: Texture2D = load(NOISE_TEX)

	# ---- sea (south-east ocean, level 0)
	var sea := _plane(Vector2(3000, 3000), Vector3(1600.0, float(meta["sea_level"]), 1560.0), _mat(noise, {
		"shallow_color": Color(0.10, 0.30, 0.30),
		"deep_color": Color(0.008, 0.035, 0.075),
		"depth_fade": 2.6,
		"foam_distance": 1.1,
		"foam_strength": 0.85,
		"wave_strength": 0.55,
		"wave_scale": 0.022,
		"wave_speed": 0.24,
		"wave_foam": 0.3,
		"roughness": 0.045,
		"sky_tint": Color(0.60, 0.72, 0.88),
	}))
	sea.name = "Sea"
	root.add_child(sea)

	# ---- lakes: grids fitted to each lake basin (World/Data/lake_mask.png), never a square plane
	var lake_mat_params := {
		"shallow_color": Color(0.14, 0.36, 0.35),
		"deep_color": Color(0.015, 0.075, 0.10),
		"depth_fade": 2.0,
		"foam_distance": 0.7,
		"foam_strength": 0.55,
		"wave_strength": 0.22,
		"wave_scale": 0.045,
		"wave_speed": 0.16,
		"wave_foam": 0.12,
		"roughness": 0.035,
		"sky_tint": Color(0.62, 0.74, 0.90),
	}
	var lmask := _load_lake_mask()
	var lake_idx := 0
	for lk in meta["lakes"]:
		lake_idx += 1
		var lake: MeshInstance3D
		if not lmask.is_empty():
			lake = _lake_mesh(lk, lake_idx, lmask, _mat(noise, lake_mat_params))
		else:
			var r := float(lk["r"])
			lake = _plane(Vector2(r * 2.9, r * 2.9), Vector3(float(lk["x"]), float(lk["level"]), float(lk["z"])), _mat(noise, lake_mat_params))
		lake.name = "Lake_" + String(lk["name"]).replace(" ", "")
		root.add_child(lake)

	# ---- ponds: small natural rock basins found by World/Tools/generate_world.py
	var pond_i := 0
	for pd in meta.get("ponds", []):
		var pr := float(pd["r"]) + 2.0
		var pond := _plane(Vector2(pr * 2.0, pr * 2.0), Vector3(float(pd["x"]), float(pd["level"]), float(pd["z"])), _mat(noise, {
			"shallow_color": Color(0.16, 0.27, 0.19),
			"deep_color": Color(0.025, 0.055, 0.05),
			"depth_fade": 1.1,
			"foam_distance": 0.35,
			"foam_strength": 0.25,
			"wave_strength": 0.08,
			"wave_scale": 0.07,
			"wave_speed": 0.08,
			"wave_foam": 0.04,
			"roughness": 0.04,
			"sky_tint": Color(0.56, 0.69, 0.84),
			"opacity": 0.95,
		}))
		pond.name = "Pond_%02d" % pond_i
		root.add_child(pond)
		pond_i += 1

	# ---- swamp pools
	var rect: Variant = meta.get("swamp_rect")
	if rect is Array and (rect as Array).size() == 4:
		var x0 := float(rect[0])
		var z0 := float(rect[1])
		var x1 := float(rect[2])
		var z1 := float(rect[3])
		var swamp := _plane(Vector2(x1 - x0 + 8.0, z1 - z0 + 8.0), Vector3((x0 + x1) * 0.5, 0.96, (z0 + z1) * 0.5), _mat(noise, {
			"shallow_color": Color(0.10, 0.13, 0.07),
			"deep_color": Color(0.03, 0.045, 0.025),
			"depth_fade": 0.45,
			"foam_distance": 0.15,
			"foam_strength": 0.12,
			"wave_strength": 0.06,
			"wave_scale": 0.09,
			"wave_speed": 0.05,
			"wave_foam": 0.0,
			"roughness": 0.09,
			"sky_tint": Color(0.42, 0.48, 0.44),
			"opacity": 0.93,
		}))
		swamp.name = "SwampPools"
		root.add_child(swamp)

	# ---- river ribbons
	for rv in meta["rivers"]:
		var ribbon := _river_ribbon(rv, noise)
		ribbon.name = "River_" + String(rv["name"]).replace(" ", "")
		root.add_child(ribbon)

	# ---- waterfalls: one curtain + spray per river at its largest drop
	var best := {}
	for f in meta["falls"]:
		var rname := String(f["river"])
		var drop := float(f["top"]) - float(f["bottom"])
		if not best.has(rname) or drop > float(best[rname]["top"]) - float(best[rname]["bottom"]):
			best[rname] = f
	for rname in best:
		var f: Dictionary = best[rname]
		var fall := _fall(f)
		fall.name = "Fall_" + rname.replace(" ", "")
		root.add_child(fall)
	return root


static func _mat(noise: Texture2D, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(WATER_SHADER)
	m.render_priority = 1
	m.set_shader_parameter("noise_tex", noise)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


static func _load_lake_mask() -> PackedByteArray:
	var abs_path := ProjectSettings.globalize_path("res://World/Data/lake_mask.png")
	if not FileAccess.file_exists(abs_path):
		return PackedByteArray()
	var img := Image.new()
	if img.load(abs_path) != OK:
		return PackedByteArray()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_L8)
	return img.get_data()


## Water surface for one lake: a 2 m grid of quads over every cell of the lake basin mask
## (lake index 1..N written by generate_world.py). Terrain higher than the lake level covers the
## grid edges, so the shoreline follows the terrain contour and the water never floats over land.
static func _lake_mesh(lk: Dictionary, lake_id: int, mask: PackedByteArray, mat: Material) -> MeshInstance3D:
	var WS := _world_size
	var HALF := _half_extent
	var r := float(lk["r"])
	var level := float(lk["level"])
	var cx := float(lk["x"])
	var cz := float(lk["z"])
	var step := 2
	var x0 := clampi(int(floor(cx - r * 1.35 + HALF)), 0, WS - 1)
	var x1 := clampi(int(ceil(cx + r * 1.35 + HALF)), 0, WS - 1)
	var z0 := clampi(int(floor(cz - r * 1.35 + HALF)), 0, WS - 1)
	var z1 := clampi(int(ceil(cz + r * 1.35 + HALF)), 0, WS - 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(z0, z1, step):
		var iz2 := mini(iz + step, WS - 1)
		for ix in range(x0, x1, step):
			var ix2 := mini(ix + step, WS - 1)
			if mask[iz * WS + ix] != lake_id and mask[iz * WS + ix2] != lake_id and mask[iz2 * WS + ix] != lake_id and mask[iz2 * WS + ix2] != lake_id:
				continue
			var ax := float(ix) - HALF
			var az := float(iz) - HALF
			var bx := float(ix2) - HALF
			var bz := float(iz2) - HALF
			var p00 := Vector3(ax, level, az)
			var p10 := Vector3(bx, level, az)
			var p11 := Vector3(bx, level, bz)
			var p01 := Vector3(ax, level, bz)
			for v in [p00, p10, p11, p00, p11, p01]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v.x, v.z) * 0.05)
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	return mi


static func _plane(size: Vector2, pos: Vector3, mat: Material) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	return mi


static func _river_ribbon(rv: Dictionary, noise: Texture2D) -> MeshInstance3D:
	var pts: Array = rv["points"]
	var mat := _mat(noise, {
		"shallow_color": Color(0.20, 0.38, 0.36),
		"deep_color": Color(0.035, 0.11, 0.13),
		"depth_fade": 0.9,
		"foam_distance": 0.6,
		"foam_strength": 0.9,
		"wave_strength": 0.30,
		"wave_scale": 0.10,
		"wave_speed": 0.35,
		"wave_foam": 0.55,
		"roughness": 0.04,
		"sky_tint": Color(0.62, 0.74, 0.90),
		"flow": Vector2(0.0, 1.0),
		"flow_speed": 0.35,
		"opacity": 0.96,
		"cascade_foam": 1.0,
	})
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	var arc := 0.0
	var prev := Vector3(float(pts[0][0]), float(pts[0][2]), float(pts[0][1]))
	var rows: Array = []
	for i in n:
		var p := Vector3(float(pts[i][0]), float(pts[i][2]), float(pts[i][1]))
		var a := Vector3(float(pts[max(i - 1, 0)][0]), 0, float(pts[max(i - 1, 0)][1]))
		var b := Vector3(float(pts[min(i + 1, n - 1)][0]), 0, float(pts[min(i + 1, n - 1)][1]))
		var tan := (b - a)
		tan.y = 0.0
		tan = tan.normalized()
		var side := Vector3(-tan.z, 0.0, tan.x)
		# faster flow in steep sections: ribbon is a bit wider there so the fall looks fuller
		var slope := absf(p.y - prev.y) / maxf(Vector2(p.x - prev.x, p.z - prev.z).length(), 0.01)
		var hw := float(pts[i][3]) * 1.12 + 0.35 + minf(slope, 1.5) * 0.9
		arc += Vector2(p.x - prev.x, p.z - prev.z).length()
		prev = p
		var steep := clampf((slope - 0.18) / 0.55, 0.0, 1.0)
		rows.append([p + side * hw + Vector3(0, 0.04, 0), p - side * hw + Vector3(0, 0.04, 0), arc / 7.0, steep])
	for i in n - 1:
		var l0: Vector3 = rows[i][0]
		var r0: Vector3 = rows[i][1]
		var l1: Vector3 = rows[i + 1][0]
		var r1: Vector3 = rows[i + 1][1]
		var v0: float = rows[i][2]
		var v1: float = rows[i + 1][2]
		var s0: float = rows[i][3]
		var s1: float = rows[i + 1][3]
		_quad(st, l0, r0, l1, r1, v0, v1, s0, s1)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 6.0
	return mi


static func _quad(st: SurfaceTool, l0: Vector3, r0: Vector3, l1: Vector3, r1: Vector3, v0: float, v1: float, s0: float, s1: float) -> void:
	# two triangles, UV.x across the river (0 = left bank, 1 = right bank), UV.y along the flow,
	# UV2.x = how steep (cascade) the section is, used by the water shader for white water
	st.set_normal(Vector3.UP)
	st.set_uv2(Vector2(s0, 0.0))
	st.set_uv(Vector2(0.0, v0))
	st.add_vertex(l0)
	st.set_uv(Vector2(1.0, v0))
	st.add_vertex(r0)
	st.set_uv2(Vector2(s1, 0.0))
	st.set_uv(Vector2(1.0, v1))
	st.add_vertex(r1)
	st.set_uv2(Vector2(s0, 0.0))
	st.set_uv(Vector2(0.0, v0))
	st.add_vertex(l0)
	st.set_uv(Vector2(1.0, v1))
	st.add_vertex(r1)
	st.set_uv2(Vector2(s1, 0.0))
	st.set_uv(Vector2(0.0, v1))
	st.add_vertex(l1)


static func _fall(f: Dictionary) -> Node3D:
	var node := Node3D.new()
	var noise: Texture2D = load(NOISE_TEX)
	var top := float(f["top"])
	var bottom := float(f["bottom"])
	var drop := maxf(top - bottom, 0.5)
	var w := float(f["width"]) * 1.2
	var dir := Vector3(float(f["dir_x"]), 0.0, float(f["dir_z"])).normalized()
	var across := Vector3(-dir.z, 0.0, dir.x)
	var base := Vector3(float(f["x"]), 0.0, float(f["z"]))
	# horizontal run between the top and bottom river samples is about 12 m
	var out_total := 12.0

	# curtain mesh: top edge follows terrain where the banks are higher than the water,
	# bottom edge follows the terrain so the water meets the rock instead of clipping through it
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 10
	var cols := 8
	var grid: Array = []
	for r in rows + 1:
		var t := float(r) / rows
		var out := out_total * pow(t, 1.15)
		var row: Array = []
		for c in cols + 1:
			var u := float(c) / cols
			var lat := (u - 0.5) * w * (1.0 + 0.16 * t)
			var px := base.x + across.x * lat + dir.x * out
			var pz := base.z + across.z * lat + dir.z * out
			var terrain_y := _terrain_height(px, pz)
			var top_y := maxf(top + 0.1, terrain_y + 0.08)
			var bottom_y := maxf(bottom, terrain_y + 0.05)
			var y := lerpf(top_y, bottom_y, t)
			y = maxf(y, terrain_y + 0.05)
			row.append(base + across * lat + dir * out + Vector3(0, y, 0))
		grid.append(row)
	for r in rows:
		for c in cols:
			var p00: Vector3 = grid[r][c]
			var p01: Vector3 = grid[r][c + 1]
			var p10: Vector3 = grid[r + 1][c]
			var p11: Vector3 = grid[r + 1][c + 1]
			var u0 := float(c) / cols
			var u1 := float(c + 1) / cols
			var v0 := float(r) / rows
			var v1 := float(r + 1) / rows
			for tri in [[p00, Vector2(u0, v0), p10, Vector2(u0, v1), p11, Vector2(u1, v1)], [p00, Vector2(u0, v0), p11, Vector2(u1, v1), p01, Vector2(u1, v0)]]:
				for k in 3:
					st.set_uv(tri[k * 2 + 1])
					st.add_vertex(tri[k * 2])
	st.generate_normals()
	var mat := ShaderMaterial.new()
	mat.shader = load(FALL_SHADER)
	mat.set_shader_parameter("noise_tex", noise)
	mat.render_priority = 2
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 4.0
	node.add_child(mi)

	# spray at the base
	var puff: Texture2D = load(PUFF_TEX) if ResourceLoader.exists(PUFF_TEX) else null
	var impact := base + dir * out_total + Vector3(0, _terrain_height(base.x + dir.x * out_total, base.z + dir.z * out_total) + 0.2, 0)

	# fast spray particles
	var spray_mat := StandardMaterial3D.new()
	spray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spray_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spray_mat.billboard_keep_scale = true
	spray_mat.vertex_color_use_as_albedo = true
	spray_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.75)
	if puff != null:
		spray_mat.albedo_texture = puff
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = spray_mat
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = w * 0.28
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 38.0
	pm.initial_velocity_min = 3.0 + drop * 0.12
	pm.initial_velocity_max = 5.5 + drop * 0.2
	pm.gravity = Vector3(0, -4.5, 0)
	pm.damping_min = 1.2
	pm.damping_max = 2.4
	pm.scale_min = 0.5 + drop * 0.03
	pm.scale_max = 1.1 + drop * 0.06
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.color = Color(1, 1, 1, 0.7)
	var spray := GPUParticles3D.new()
	spray.amount = 40
	spray.lifetime = 1.1
	spray.preprocess = 0.6
	spray.explosiveness = 0.25
	spray.process_material = pm
	spray.draw_pass_1 = quad
	spray.position = impact
	spray.visibility_aabb = AABB(Vector3(-w, -2, -w), Vector3(w * 2.0, drop * 0.7 + 8.0, w * 2.0))
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(spray)

	# soft volumetric mist
	var mist_mat := StandardMaterial3D.new()
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mist_mat.billboard_keep_scale = true
	mist_mat.vertex_color_use_as_albedo = true
	mist_mat.albedo_color = Color(0.88, 0.93, 0.98, 0.22)
	if puff != null:
		mist_mat.albedo_texture = puff
	var mist_quad := QuadMesh.new()
	mist_quad.size = Vector2(1.0, 1.0)
	mist_quad.material = mist_mat
	var mpm := ParticleProcessMaterial.new()
	mpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mpm.emission_box_extents = Vector3(w * 0.45, 0.4, w * 0.45)
	mpm.direction = Vector3(0, 1, 0)
	mpm.spread = 25.0
	mpm.initial_velocity_min = 0.4
	mpm.initial_velocity_max = 1.1
	mpm.gravity = Vector3(0, 0.35, 0)
	mpm.damping_min = 0.4
	mpm.damping_max = 0.8
	mpm.scale_min = 2.0 + drop * 0.08
	mpm.scale_max = 4.2 + drop * 0.12
	mpm.angle_min = -180.0
	mpm.angle_max = 180.0
	mpm.color = Color(1, 1, 1, 0.22)
	var mist := GPUParticles3D.new()
	mist.amount = 24
	mist.lifetime = 2.6
	mist.preprocess = 1.2
	mist.explosiveness = 0.0
	mist.process_material = mpm
	mist.draw_pass_1 = mist_quad
	mist.position = impact + Vector3(0, 0.6, 0)
	mist.visibility_aabb = AABB(Vector3(-w * 1.5, -1, -w * 1.5), Vector3(w * 3.0, drop * 0.8 + 10.0, w * 3.0))
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mist)

	# subtle foam patch at the base
	var foam_mat := StandardMaterial3D.new()
	foam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.28)
	foam_mat.render_priority = 3
	if puff != null:
		foam_mat.albedo_texture = puff
	var foam_mesh := CylinderMesh.new()
	foam_mesh.top_radius = w * 0.75
	foam_mesh.bottom_radius = w * 0.75
	foam_mesh.height = 0.06
	foam_mesh.radial_segments = 24
	var foam := MeshInstance3D.new()
	foam.mesh = foam_mesh
	foam.material_override = foam_mat
	foam.position = impact
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(foam)

	# wet rocks at the base
	var rock_mat := WorldMaterials.rock() if ResourceLoader.exists("res://World/Scripts/world_materials.gd") else null
	if rock_mat != null:
		var rock_mat2 := rock_mat.duplicate()
		if rock_mat2 is StandardMaterial3D:
			(rock_mat2 as StandardMaterial3D).albedo_color = (rock_mat2 as StandardMaterial3D).albedo_color * Color(0.72, 0.76, 0.82, 1.0)
		for i in 5:
			var ang := TAU * float(i) / 5.0
			var rr := w * (0.35 + 0.25 * float(i % 2))
			var sm := SphereMesh.new()
			sm.radius = 0.9 + float(i) * 0.15
			sm.height = sm.radius * 1.5
			sm.radial_segments = 12
			sm.rings = 6
			var rm := MeshInstance3D.new()
			rm.mesh = sm
			rm.material_override = rock_mat2
			rm.position = impact + Vector3(cos(ang) * rr, -0.35, sin(ang) * rr)
			rm.scale = Vector3(1.0, 0.75, 1.0)
			rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(rm)
	return node
