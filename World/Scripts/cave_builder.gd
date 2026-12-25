extends RefCounted

const WorldMaterials := preload("res://World/Scripts/world_materials.gd")

## Builds walkable cave tunnels at the spots chosen by generate_world.py (steep slopes in the
## mountains, canyon and elder forest). Each cave is an inward-facing displaced tube mesh with
## collision, a rock mouth dressing, a chamber with glowing crystals and a few lantern lights.

static func build(parent: Node3D, meta: Dictionary) -> void:
	var caves: Array = meta.get("caves", [])
	for i in caves.size():
		var c: Dictionary = caves[i]
		var node := Node3D.new()
		node.name = "Cave_%02d_%s" % [i, String(c["name"]).replace("'", "").replace(" ", "")]
		var dir := Vector3(float(c["dir_x"]), 0.0, float(c["dir_z"])).normalized()
		# Push the mouth out of the slope so the cave reads as a shelter, not a cut in terrain.
		node.position = Vector3(float(c["x"]), float(c["y"]) + 1.1, float(c["z"])) - dir * 5.5
		node.rotation.y = atan2(dir.x, dir.z)
		parent.add_child(node)
		_build_cave(node, c, 4242 + i * 97)


static func _build_cave(node: Node3D, c: Dictionary, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var length := float(c["length"])
	var mouth_w := float(c["width"])
	var rock := WorldMaterials.cave_rock().duplicate() as StandardMaterial3D
	rock.cull_mode = BaseMaterial3D.CULL_DISABLED
	var outer_rock := WorldMaterials.rock()

	# ---- tunnel profile helpers
	var radius_base := mouth_w * 0.62          # ~2.6 .. 3.4 m at the mouth

	# ---- entrance marker light (helps the mouth read as a hollow)
	var entrance_light := OmniLight3D.new()
	entrance_light.light_color = Color(1.0, 0.78, 0.55)
	entrance_light.light_energy = 1.6
	entrance_light.omni_range = 14.0
	entrance_light.omni_attenuation = 1.5
	entrance_light.position = Vector3(0, radius_base * 0.6, 1.5)
	node.add_child(entrance_light)
	var bend_freq := 0.052 + rng.randf() * 0.01
	var bend_amp := 2.6 + rng.randf() * 1.6
	var bend_phase := rng.randf() * TAU
	var chamber_len := 13.0

	# ---- tube mesh (inward facing)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg_around := 14
	var step := 2.0
	var rings: Array = []
	var s := -3.0
	while s <= length + 0.01:
		var rad := radius_base + 1.5 * _ss(0.0, 26.0, s)
		# chamber at the end
		var chamber := _ss(length - chamber_len, length - chamber_len * 0.45, s)
		rad = lerpf(rad, 6.6, chamber)
		var lateral := sin(s * bend_freq + bend_phase) * bend_amp * _ss(2.0, 18.0, s)
		var center := Vector3(lateral, rad * 0.70 - 0.085 * s, s)
		var ring: Array = []
		for j in seg_around:
			var a := TAU * float(j) / seg_around
			var wob := 1.0 + 0.20 * sin(a * 3.0 + s * 0.21 + bend_phase) + 0.13 * sin(a * 5.0 - s * 0.37) + 0.06 * sin(a * 8.0 + s * 0.71)
			# flatten the floor a bit so the cave is easier to walk in
			var floor_flat := 1.0 - 0.28 * _ss(0.35, 0.95, -sin(a))
			var dir := Vector3(cos(a) * 1.08, sin(a) * floor_flat, 0.0)
			var v := center + dir * rad * wob
			ring.append(v)
		rings.append(ring)
		s += step
	var n_rings := rings.size()
	for r in n_rings - 1:
		for j in seg_around:
			var j2 := (j + 1) % seg_around
			var p00: Vector3 = rings[r][j]
			var p01: Vector3 = rings[r][j2]
			var p10: Vector3 = rings[r + 1][j]
			var p11: Vector3 = rings[r + 1][j2]
			var uv00 := Vector2(float(j) / seg_around * 4.0, float(r) * step / 5.0)
			var uv01 := Vector2(float(j + 1) / seg_around * 4.0, float(r) * step / 5.0)
			var uv10 := Vector2(float(j) / seg_around * 4.0, float(r + 1) * step / 5.0)
			var uv11 := Vector2(float(j + 1) / seg_around * 4.0, float(r + 1) * step / 5.0)
			# inward facing winding
			_tri(st, p00, uv00, p10, uv10, p11, uv11)
			_tri(st, p00, uv00, p11, uv11, p01, uv01)
	# end cap (fan facing back toward the entrance)
	var last: Array = rings[n_rings - 1]
	var center_last := Vector3(0, 0, 0)
	for v in last:
		center_last += v
	center_last /= float(seg_around)
	for j in seg_around:
		var j2 := (j + 1) % seg_around
		_tri(st, center_last, Vector2(0.5, float(n_rings) * step / 5.0), last[j], Vector2(float(j) / seg_around * 4.0, float(n_rings) * step / 5.0), last[j2], Vector2(float(j + 1) / seg_around * 4.0, float(n_rings) * step / 5.0))
	st.generate_normals()
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Tunnel"
	mi.mesh = mesh
	mi.material_override = rock
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	mi.create_trimesh_collision()

	# ---- walkable floor (a rough strip that smooths the tube bottom)
	var floor_st := SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in n_rings - 1:
		var s0 := -3.0 + float(r) * step
		var s1 := s0 + step
		var c0 := _tunnel_center(s0, radius_base, bend_amp, bend_freq, bend_phase, length, chamber_len)
		var c1 := _tunnel_center(s1, radius_base, bend_amp, bend_freq, bend_phase, length, chamber_len)
		var w0 := _tunnel_floor_half_width(s0, radius_base, length, chamber_len)
		var w1 := _tunnel_floor_half_width(s1, radius_base, length, chamber_len)
		var y0 := _tunnel_floor_y(s0, radius_base, length, chamber_len)
		var y1 := _tunnel_floor_y(s1, radius_base, length, chamber_len)
		var p00 := Vector3(c0.x - w0, y0, c0.z)
		var p01 := Vector3(c0.x + w0, y0, c0.z)
		var p10 := Vector3(c1.x - w1, y1, c1.z)
		var p11 := Vector3(c1.x + w1, y1, c1.z)
		_tri_up(floor_st, p00, p10, p11)
		_tri_up(floor_st, p00, p11, p01)
	floor_st.generate_normals()
	floor_st.generate_tangents()
	var floor_mesh: ArrayMesh = floor_st.commit()
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "Floor"
	floor_mi.mesh = floor_mesh
	floor_mi.material_override = WorldMaterials.cave_rock()
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(floor_mi)
	floor_mi.create_trimesh_collision()

	# ---- rock mouth dressing (boulders around the entrance so the tube looks like a natural arch)
	for k in 9:
		var a := PI * (0.04 + 0.92 * float(k) / 8.0)
		var rr := radius_base * (1.25 + rng.randf() * 0.25)
		var pos := Vector3(cos(a) * rr * 1.15, sin(a) * rr * 1.0 + radius_base * 0.62, -1.2 + rng.randf() * 1.8)
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 12
		sm.rings = 6
		var b := MeshInstance3D.new()
		b.mesh = sm
		b.material_override = outer_rock
		b.position = pos
		b.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
		b.scale = Vector3(rng.randf_range(1.6, 2.8), rng.randf_range(1.2, 2.0), rng.randf_range(1.6, 2.8))
		node.add_child(b)
	# roof cap to make the entrance read as a cave, not a canyon
	var roof := SphereMesh.new()
	roof.radius = 1.0
	roof.height = 2.0
	roof.radial_segments = 12
	roof.rings = 6
	var roof_mi := MeshInstance3D.new()
	roof_mi.mesh = roof
	roof_mi.material_override = outer_rock
	roof_mi.position = Vector3(0.0, radius_base * 1.7, 1.2)
	roof_mi.scale = Vector3(radius_base * 1.8, radius_base * 0.9, radius_base * 1.8)
	node.add_child(roof_mi)
	for k in 6:
		var side := -1.0 if k % 2 == 0 else 1.0
		var sm2 := SphereMesh.new()
		sm2.radius = 1.0
		sm2.height = 2.0
		var b2 := MeshInstance3D.new()
		b2.mesh = sm2
		b2.material_override = outer_rock
		b2.position = Vector3(side * radius_base * rng.randf_range(1.3, 1.9), rng.randf_range(0.1, 0.7), rng.randf_range(-1.2, 2.0))
		b2.scale = Vector3(rng.randf_range(1.0, 1.8), rng.randf_range(0.7, 1.2), rng.randf_range(1.0, 1.9))
		b2.rotation = Vector3(0, rng.randf() * TAU, 0)
		node.add_child(b2)

	# ---- entrance rubble pile (small rocks on the floor near mouth)
	for k in 8:
		var stone := BoxMesh.new()
		stone.size = Vector3(rng.randf_range(0.35, 0.9), rng.randf_range(0.2, 0.55), rng.randf_range(0.35, 0.95))
		var si := MeshInstance3D.new()
		si.mesh = stone
		si.material_override = outer_rock
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		si.position = Vector3(side * rng.randf_range(0.2, radius_base * 0.9), rng.randf_range(-0.05, 0.18), rng.randf_range(-2.0, 4.5))
		si.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))
		node.add_child(si)

	# ---- side alcove (small pocket off the tunnel)
	var alcove_s := length * rng.randf_range(0.38, 0.58)
	var alcove_side := -1.0 if rng.randf() < 0.5 else 1.0
	var alcove_center := _tunnel_center(alcove_s, radius_base, bend_amp, bend_freq, bend_phase, length, chamber_len)
	var alcove := Node3D.new()
	alcove.name = "Alcove"
	alcove.position = alcove_center + Vector3(alcove_side * (radius_base * 0.9), -0.2, 0.0)
	node.add_child(alcove)
	var alc_st := SurfaceTool.new()
	alc_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var alc_rings := 5
	var alc_seg := 10
	var alc_len := 5.5
	var alc_prev: Array = []
	for r_idx in alc_rings:
		var t := float(r_idx) / float(alc_rings - 1)
		var arad := lerpf(radius_base * 0.9, 2.4, _ss(0.0, 0.45, t)) * lerpf(1.0, 0.55, _ss(0.65, 1.0, t))
		var ac := Vector3(alcove_side * t * 2.2, lerpf(0.0, 0.7, t), t * alc_len)
		var aring: Array = []
		for j in alc_seg:
			var a := TAU * float(j) / alc_seg
			var wob := 1.0 + 0.16 * sin(a * 3.0 + t * 9.0) + 0.1 * sin(a * 5.0 - t * 7.0)
			var dir := Vector3(cos(a) * 0.95, sin(a) * (0.75 if sin(a) < 0.0 else 1.0), 0.0)
			aring.append(ac + dir * arad * wob)
		alc_prev.append(aring)
	for r_idx in alc_rings - 1:
		for j in alc_seg:
			var j2 := (j + 1) % alc_seg
			var p00: Vector3 = alc_prev[r_idx][j]
			var p01: Vector3 = alc_prev[r_idx][j2]
			var p10: Vector3 = alc_prev[r_idx + 1][j]
			var p11: Vector3 = alc_prev[r_idx + 1][j2]
			var uv00 := Vector2(float(j) / alc_seg * 2.0, float(r_idx) / alc_rings * 2.0)
			var uv01 := Vector2(float(j + 1) / alc_seg * 2.0, float(r_idx) / alc_rings * 2.0)
			var uv10 := Vector2(float(j) / alc_seg * 2.0, float(r_idx + 1) / alc_rings * 2.0)
			var uv11 := Vector2(float(j + 1) / alc_seg * 2.0, float(r_idx + 1) / alc_rings * 2.0)
			_tri(alc_st, p00, uv00, p10, uv10, p11, uv11)
			_tri(alc_st, p00, uv00, p11, uv11, p01, uv01)
	alc_st.generate_normals()
	alc_st.generate_tangents()
	var alc_mesh: ArrayMesh = alc_st.commit()
	var alc_mi := MeshInstance3D.new()
	alc_mi.name = "AlcoveMesh"
	alc_mi.mesh = alc_mesh
	alc_mi.material_override = rock
	alc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	alcove.add_child(alc_mi)
	alc_mi.create_trimesh_collision()

	# ---- hanging rocks / stalactites
	for k in 10:
		var ss := rng.randf_range(6.0, maxf(7.0, length - 6.0))
		var cc := _tunnel_center(ss, radius_base, bend_amp, bend_freq, bend_phase, length, chamber_len)
		var rad := _tunnel_radius(ss, radius_base, length, chamber_len)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = rng.randf_range(0.18, 0.45)
		cone.height = rng.randf_range(0.7, 1.8)
		cone.radial_segments = 6
		var spike := MeshInstance3D.new()
		spike.mesh = cone
		spike.material_override = outer_rock
		spike.position = Vector3(cc.x + rng.randf_range(-1.2, 1.2), cc.y + rad * 0.78 - cone.height * 0.45, cc.z + rng.randf_range(-0.8, 0.8))
		spike.rotation = Vector3(PI + rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))
		node.add_child(spike)

	# ---- crystal chamber + lights
	var lantern := func(pos: Vector3, col: Color, en: float, rng_m: float) -> void:
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = en
		l.omni_range = rng_m
		l.omni_attenuation = 1.6
		l.position = pos
		node.add_child(l)
	var crystal := WorldMaterials.crystal()
	var last_center: Vector3 = rings[n_rings - 3][0]
	for k in 11:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(1.5, 5.0)
		var h := rng.randf_range(0.5, 1.8)
		var cm := PrismMesh.new()
		cm.size = Vector3(h * 0.35, h, h * 0.35)
		var ci := MeshInstance3D.new()
		ci.mesh = cm
		ci.material_override = crystal
		ci.position = Vector3(last_center.x + cos(a) * rr, last_center.y - 5.6 + h * 0.3 + rng.randf_range(0.0, 0.3), last_center.z + sin(a) * rr * 1.1)
		ci.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		node.add_child(ci)
	lantern.call(Vector3(last_center.x, last_center.y - 1.0, last_center.z), Color(0.35, 0.8, 1.0), 2.2, 15.0)

	# ---- small puddle in chamber
	var puddle := CylinderMesh.new()
	puddle.top_radius = 2.1
	puddle.bottom_radius = 2.3
	puddle.height = 0.08
	puddle.radial_segments = 16
	var puddle_mi := MeshInstance3D.new()
	puddle_mi.name = "Puddle"
	puddle_mi.mesh = puddle
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.10, 0.18, 0.24, 0.82)
	puddle_mat.roughness = 0.08
	puddle_mat.metallic = 0.1
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mi.material_override = puddle_mat
	puddle_mi.position = Vector3(last_center.x + 0.6, last_center.y - 5.35, last_center.z - 0.8)
	node.add_child(puddle_mi)

	# lantern along the tunnel
	var s_mid := length * 0.42
	var y_mid := radius_base * 0.70 - 0.085 * s_mid + 2.0
	var x_mid := sin(s_mid * bend_freq + bend_phase) * bend_amp * _ss(2.0, 18.0, s_mid)
	lantern.call(Vector3(x_mid, y_mid, s_mid), Color(1.0, 0.62, 0.32), 1.2, 10.0)
	# a hanging lantern model at the mid point
	var lm := CylinderMesh.new()
	lm.top_radius = 0.12
	lm.bottom_radius = 0.18
	lm.height = 0.36
	lm.radial_segments = 8
	var li := MeshInstance3D.new()
	li.mesh = lm
	li.material_override = WorldMaterials.ember()
	li.position = Vector3(x_mid, y_mid + 0.1, s_mid)
	node.add_child(li)


static func _tunnel_radius(s: float, radius_base: float, length: float, chamber_len: float) -> float:
	var rad := radius_base + 1.5 * _ss(0.0, 26.0, s)
	var chamber := _ss(length - chamber_len, length - chamber_len * 0.45, s)
	return lerpf(rad, 6.6, chamber)


static func _tunnel_center(s: float, radius_base: float, bend_amp: float, bend_freq: float, bend_phase: float, length: float, chamber_len: float) -> Vector3:
	var rad := _tunnel_radius(s, radius_base, length, chamber_len)
	var lateral := sin(s * bend_freq + bend_phase) * bend_amp * _ss(2.0, 18.0, s)
	return Vector3(lateral, rad * 0.70 - 0.085 * s, s)


static func _tunnel_floor_y(s: float, radius_base: float, length: float, chamber_len: float) -> float:
	var rad := _tunnel_radius(s, radius_base, length, chamber_len)
	return rad * 0.70 - 0.085 * s - rad * 0.78 + 0.12


static func _tunnel_floor_half_width(s: float, radius_base: float, length: float, chamber_len: float) -> float:
	var rad := _tunnel_radius(s, radius_base, length, chamber_len)
	return clampf(rad * 0.72, 1.2, 3.8)


static func _ss(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _tri(st: SurfaceTool, a: Vector3, ua: Vector2, b: Vector3, ub: Vector2, c: Vector3, uc: Vector2) -> void:
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_uv(uc)
	st.add_vertex(c)


static func _tri_up(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < 0.0:
		n = -n
		var tmp := b
		b = c
		c = tmp
	st.set_normal(n)
	st.set_uv(Vector2(a.x, a.z) * 0.2)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_uv(Vector2(b.x, b.z) * 0.2)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_uv(Vector2(c.x, c.z) * 0.2)
	st.add_vertex(c)
