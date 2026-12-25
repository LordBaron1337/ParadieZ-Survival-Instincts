extends RefCounted

## Builds all water surfaces of the world from World/Data/world.json:
## the south-east sea, the lakes, the swamp pools, the river ribbons and waterfall curtains + spray.

const WATER_SHADER := "res://World/Shaders/water.gdshader"
const FALL_SHADER := "res://World/Shaders/waterfall.gdshader"
const NOISE_TEX := "res://World/Textures/water_noise.png"
const PUFF_TEX := "res://World/Textures/soft_puff.png"


static func build(parent: Node3D, meta: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Water"
	parent.add_child(root)
	var noise: Texture2D = load(NOISE_TEX)

	# ---- sea (south-east ocean, level 0)
	var sea := _plane(Vector2(3600, 3600), Vector3(0, float(meta["sea_level"]), 0), _mat(noise, {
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

	# ---- lakes
	for lk in meta["lakes"]:
		var r := float(lk["r"])
		var lake := _plane(Vector2(r * 2.9, r * 2.9), Vector3(float(lk["x"]), float(lk["level"]), float(lk["z"])), _mat(noise, {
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
		}))
		lake.name = "Lake_" + String(lk["name"]).replace(" ", "")
		root.add_child(lake)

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
	# the streams drop down a steep rocky chute, so the curtain leans downstream with the slope
	var out_total := drop * 0.42 + 0.6

	# curtain mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 7
	var cols := 4
	var grid: Array = []
	for r in rows + 1:
		var t := float(r) / rows
		var y := lerpf(top + 0.15, bottom - 0.25, t)
		var out := out_total * pow(t, 1.25)
		var row: Array = []
		for c in cols + 1:
			var u := float(c) / cols
			var lat := (u - 0.5) * w * (1.0 + 0.22 * t)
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
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pmat.billboard_keep_scale = true
	pmat.vertex_color_use_as_albedo = true
	pmat.albedo_color = Color(0.92, 0.96, 1.0, 0.55)
	if puff != null:
		pmat.albedo_texture = puff
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.material = pmat
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = w * 0.32
	pm.direction = Vector3.UP
	pm.spread = 50.0
	pm.initial_velocity_min = 2.0 + drop * 0.08
	pm.initial_velocity_max = 4.0 + drop * 0.15
	pm.gravity = Vector3(0, -2.5, 0)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_min = 1.2 + drop * 0.04
	pm.scale_max = 2.6 + drop * 0.08
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.color = Color(1, 1, 1, 0.55)
	var spray := GPUParticles3D.new()
	spray.amount = 26
	spray.lifetime = 1.6
	spray.preprocess = 0.8
	spray.explosiveness = 0.15
	spray.process_material = pm
	spray.draw_pass_1 = quad
	spray.position = base + dir * out_total + Vector3(0, bottom + 0.3, 0)
	spray.visibility_aabb = AABB(Vector3(-w, -2, -w), Vector3(w * 2.0, drop * 0.6 + 6.0, w * 2.0))
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(spray)
	return node
