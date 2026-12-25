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
		node.position = Vector3(float(c["x"]), float(c["y"]), float(c["z"]))
		node.rotation.y = atan2(float(c["dir_x"]), float(c["dir_z"]))
		parent.add_child(node)
		_build_cave(node, c, 4242 + i * 97)


static func _build_cave(node: Node3D, c: Dictionary, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var length := float(c["length"])
	var mouth_w := float(c["width"])
	var rock := WorldMaterials.cave_rock()
	var outer_rock := WorldMaterials.rock()

	# ---- tunnel profile helpers
	var radius_base := mouth_w * 0.62          # ~2.6 .. 3.4 m at the mouth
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
			var dir := Vector3(cos(a) * 1.08, sin(a), 0.0)          # wider than tall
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

	# ---- rock mouth dressing (boulders around the entrance so the tube looks like a natural arch)
	for k in 7:
		var a := PI * (0.08 + 0.84 * float(k) / 6.0)      # over the top of the opening
		var rr := radius_base * (1.15 + rng.randf() * 0.2)
		var pos := Vector3(cos(a) * rr * 1.12, sin(a) * rr * 0.95 + radius_base * 0.62, -1.2 + rng.randf() * 1.6)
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
		b.scale = Vector3(rng.randf_range(1.3, 2.2), rng.randf_range(1.0, 1.7), rng.randf_range(1.3, 2.2))
		node.add_child(b)
	for k in 4:
		var side := -1.0 if k % 2 == 0 else 1.0
		var sm2 := SphereMesh.new()
		sm2.radius = 1.0
		sm2.height = 2.0
		var b2 := MeshInstance3D.new()
		b2.mesh = sm2
		b2.material_override = outer_rock
		b2.position = Vector3(side * radius_base * rng.randf_range(1.2, 1.6), rng.randf_range(0.1, 0.5), rng.randf_range(-1.0, 1.5))
		b2.scale = Vector3(rng.randf_range(0.8, 1.4), rng.randf_range(0.6, 1.1), rng.randf_range(0.8, 1.5))
		b2.rotation = Vector3(0, rng.randf() * TAU, 0)
		node.add_child(b2)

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
	for k in 9:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(1.5, 5.0)
		var h := rng.randf_range(0.5, 1.6)
		var cm := PrismMesh.new()
		cm.size = Vector3(h * 0.35, h, h * 0.35)
		var ci := MeshInstance3D.new()
		ci.mesh = cm
		ci.material_override = crystal
		ci.position = Vector3(last_center.x + cos(a) * rr, last_center.y - 5.6 + h * 0.3 + rng.randf_range(0.0, 0.3), last_center.z + sin(a) * rr * 1.1)
		ci.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))
		node.add_child(ci)
	lantern.call(Vector3(last_center.x, last_center.y - 1.0, last_center.z), Color(0.35, 0.8, 1.0), 2.2, 15.0)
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
