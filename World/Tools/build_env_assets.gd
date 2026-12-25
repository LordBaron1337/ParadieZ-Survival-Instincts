extends SceneTree

## Builds the environment props that the project's FBX / GLB library is missing:
##   Reed_Cluster_A, Reed_Cluster_B   tall wetland reeds
##   Cattail_A                        reeds with brown seed heads
##   Lily_Pad_A, Lily_Pad_B           floating pads for calm swamp pools
##   Boulder_Granite_A/B              large displaced granite boulders
##   Boulder_Mossy_A                  mossy shoreline boulder
##   Cliff_Spire_A/B                  jagged rock spires for mountains and canyon walls
## The scenes are saved to World/Meshes/Env/ and scattered by Proton Scatter
## (World/Scatter/world_scatter.tscn). All props use the existing terrain rock / grass textures.
##
## Run:  godot --headless --path . -s res://World/Tools/build_env_assets.gd

const OUT_DIR := "res://World/Meshes/Env/"
const WorldMaterials := preload("res://World/Scripts/world_materials.gd")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var reed_mat := _reed_material()
	var head_mat := _flat_material(Color(0.27, 0.15, 0.07), 0.95)
	var rock_mat := WorldMaterials.rock()
	var mossy_mat := WorldMaterials._tri("res://World/Textures/Terrain/rock_alb.png", "res://World/Textures/Terrain/rock_nrm.png", Color(0.60, 0.68, 0.48), 0.12, 0.9)
	var lily_mat := _lily_material()

	var ok := 0
	ok += _save("Reed_Cluster_A", _reed_scene(11, 1.55, 0.42, 3, false, reed_mat, head_mat))
	ok += _save("Reed_Cluster_B", _reed_scene(8, 1.25, 0.55, 7, false, reed_mat, head_mat))
	ok += _save("Cattail_A", _reed_scene(10, 1.7, 0.36, 11, true, reed_mat, head_mat))
	ok += _save("Lily_Pad_A", _lily_scene(0.32, 0.0, 0.0, lily_mat))
	ok += _save("Lily_Pad_B", _lily_scene(0.24, 1.7, 0.35, lily_mat))
	ok += _save("Boulder_Granite_A", _boulder_scene(1.0, 0.78, 0.95, 4, rock_mat, 0.0))
	ok += _save("Boulder_Granite_B", _boulder_scene(1.0, 0.62, 1.15, 9, rock_mat, 0.0))
	ok += _save("Boulder_Mossy_A", _boulder_scene(1.0, 0.72, 1.0, 14, mossy_mat, 0.25))
	ok += _save("Cliff_Spire_A", _spire_scene(2.1, 6.2, 0.85, 3, rock_mat))
	ok += _save("Cliff_Spire_B", _spire_scene(1.6, 4.6, 0.72, 8, rock_mat))
	print("env assets saved: ", ok, "/10")
	quit(0 if ok == 10 else 1)


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------

func _save(asset_name: String, root: Node3D) -> int:
	root.name = asset_name
	_own(root, root)
	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err == OK:
		err = ResourceSaver.save(ps, OUT_DIR + asset_name + ".scn", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("could not save %s: %d" % [asset_name, err])
	else:
		print("  saved ", asset_name)
	root.free()
	return 1 if err == OK else 0


func _own(node: Node, root: Node) -> void:
	for c in node.get_children():
		c.owner = root
		_own(c, root)


func _reed_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var alb: Texture2D = load("res://World/Textures/Terrain/grass_alb.png")
	if alb != null:
		m.albedo_texture = alb
	m.albedo_color = Color(0.72, 0.80, 0.46)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.86
	m.backlight_enabled = true
	m.backlight = Color(0.25, 0.30, 0.12)
	return m


func _flat_material(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m


func _lily_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var alb: Texture2D = load("res://World/Textures/Terrain/forest_alb.png")
	if alb != null:
		m.albedo_texture = alb
	m.albedo_color = Color(0.34, 0.50, 0.22)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.55
	return m


func _add_mesh(root: Node3D, mi_name: String, mesh: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = mi_name
	mi.mesh = mesh
	mi.material_override = mat
	root.add_child(mi)


# ---------------------------------------------------------------------------
# reeds / cattails
# ---------------------------------------------------------------------------

func _reed_scene(blade_count: int, height: float, radius: float, seed_v: int, cattails: bool, reed_mat: Material, head_mat: Material) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 5
	for b in blade_count:
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf()) * radius
		var base := Vector3(cos(ang) * rad, -0.05, sin(ang) * rad)
		var h := height * rng.randf_range(0.65, 1.1)
		var w0 := rng.randf_range(0.028, 0.05)
		var lean_dir := Vector3(cos(ang + rng.randf_range(-0.6, 0.6)), 0.0, sin(ang + rng.randf_range(-0.6, 0.6)))
		var lean := rng.randf_range(0.10, 0.34)
		var face := Vector3(-lean_dir.z, 0.0, lean_dir.x)
		var prev_l := Vector3.ZERO
		var prev_r := Vector3.ZERO
		for s in segs + 1:
			var t := float(s) / segs
			var center := base + Vector3(0.0, h * t, 0.0) + lean_dir * (lean * h * t * t)
			var w := w0 * (1.0 - t * 0.92)
			var l := center - face * w
			var r := center + face * w
			var col := Color(0.55 + 0.35 * t, 0.62 + 0.30 * t, 0.42 + 0.25 * t)
			if s > 0:
				_tri(st, prev_l, Vector2(0.0, float(s - 1) / segs), prev_r, Vector2(0.3, float(s - 1) / segs), r, Vector2(0.3, t), col)
				_tri(st, prev_l, Vector2(0.0, float(s - 1) / segs), r, Vector2(0.3, t), l, Vector2(0.0, t), col)
			prev_l = l
			prev_r = r
	st.generate_normals()
	_add_mesh(root, "Blades", st.commit(), reed_mat)

	if cattails:
		var hst := SurfaceTool.new()
		hst.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 4:
			var ang := TAU * float(k) / 4.0 + rng.randf_range(-0.4, 0.4)
			var base := Vector3(cos(ang) * radius * 0.35, -0.05, sin(ang) * radius * 0.35)
			var h := height * rng.randf_range(0.95, 1.15)
			var top := base + Vector3(cos(ang) * 0.06, h, sin(ang) * 0.06)
			_stalk(hst, base, top, 0.012)
			# seed head: slightly thicker capsule near the top
			var head_bottom := base.lerp(top, 0.84)
			var head_top := base.lerp(top, 0.97)
			_stalk(hst, head_bottom, head_top, 0.032)
		hst.generate_normals()
		_add_mesh(root, "SeedHeads", hst.commit(), head_mat)
	return root


func _stalk(st: SurfaceTool, a: Vector3, b: Vector3, radius: float) -> void:
	var sides := 6
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.RIGHT)
	if side.length_squared() < 0.01:
		side = dir.cross(Vector3.FORWARD)
	side = side.normalized()
	var fwd := dir.cross(side).normalized()
	for i in sides:
		var a0 := TAU * float(i) / sides
		var a1 := TAU * float(i + 1) / sides
		var n0 := side * cos(a0) + fwd * sin(a0)
		var n1 := side * cos(a1) + fwd * sin(a1)
		var ring0_a := a + n0 * radius
		var ring1_a := a + n1 * radius
		var ring0_b := b + n0 * radius * 0.85
		var ring1_b := b + n1 * radius * 0.85
		st.set_normal(n0)
		st.add_vertex(ring0_a)
		st.set_normal(n1)
		st.add_vertex(ring1_a)
		st.set_normal(n1)
		st.add_vertex(ring1_b)
		st.set_normal(n0)
		st.add_vertex(ring0_a)
		st.set_normal(n1)
		st.add_vertex(ring1_b)
		st.set_normal(n0)
		st.add_vertex(ring0_b)
		# top cap
		st.set_normal(dir)
		st.add_vertex(b + n0 * radius * 0.85)
		st.add_vertex(b + n1 * radius * 0.85)
		st.add_vertex(b + dir * radius * 0.5)


func _tri(st: SurfaceTool, a: Vector3, ua: Vector2, b: Vector3, ub: Vector2, c: Vector3, uc: Vector2, col: Color) -> void:
	st.set_color(col)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_uv(uc)
	st.add_vertex(c)


# ---------------------------------------------------------------------------
# lily pads
# ---------------------------------------------------------------------------

func _lily_scene(radius: float, notch: float, hue: float, mat: Material) -> Node3D:
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 3
	var segs := 18
	var notch_span := 0.42
	var grid: Array = []
	for r in rings + 1:
		var t := float(r) / rings
		var row: Array = []
		for s in segs + 1:
			var u := float(s) / segs
			var a := notch * 0.0 + notch_span * 0.5 + u * (TAU - notch_span)
			var wob := 1.0 + 0.06 * sin(a * 5.0 + hue * 3.0) + 0.04 * sin(a * 9.0)
			var rr := radius * t * wob
			row.append(Vector3(cos(a) * rr, 0.015 * sin(t * PI) + 0.01, sin(a) * rr))
		grid.append(row)
	for r in rings:
		for s in segs:
			var p00: Vector3 = grid[r][s]
			var p01: Vector3 = grid[r][s + 1]
			var p10: Vector3 = grid[r + 1][s]
			var p11: Vector3 = grid[r + 1][s + 1]
			var c0 := Color(0.78, 0.95, 0.62).lerp(Color(0.95, 1.0, 0.75), float(r) / rings)
			st.set_color(c0)
			st.set_uv(Vector2(float(s) / segs, float(r) / rings))
			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)
	st.generate_normals()
	_add_mesh(root, "Pad", st.commit(), mat)
	return root


# ---------------------------------------------------------------------------
# boulders / cliffs
# ---------------------------------------------------------------------------

func _hash3(x: float, y: float, z: float, seed_v: int) -> float:
	var v := sin(x * 127.1 + y * 311.7 + z * 74.7 + float(seed_v) * 17.13) * 43758.5453
	return v - floor(v)


func _vnoise(x: float, y: float, z: float, seed_v: int) -> float:
	var ix: float = floorf(x)
	var iy: float = floorf(y)
	var iz: float = floorf(z)
	var fx: float = x - ix
	var fy: float = y - iy
	var fz: float = z - iz
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uy: float = fy * fy * (3.0 - 2.0 * fy)
	var uz: float = fz * fz * (3.0 - 2.0 * fz)
	var c000: float = _hash3(ix, iy, iz, seed_v)
	var c100: float = _hash3(ix + 1.0, iy, iz, seed_v)
	var c010: float = _hash3(ix, iy + 1.0, iz, seed_v)
	var c110: float = _hash3(ix + 1.0, iy + 1.0, iz, seed_v)
	var c001: float = _hash3(ix, iy, iz + 1.0, seed_v)
	var c101: float = _hash3(ix + 1.0, iy, iz + 1.0, seed_v)
	var c011: float = _hash3(ix, iy + 1.0, iz + 1.0, seed_v)
	var c111: float = _hash3(ix + 1.0, iy + 1.0, iz + 1.0, seed_v)
	var x00: float = lerpf(c000, c100, ux)
	var x10: float = lerpf(c010, c110, ux)
	var x01: float = lerpf(c001, c101, ux)
	var x11: float = lerpf(c011, c111, ux)
	return lerpf(lerpf(x00, x10, uy), lerpf(x01, x11, uy), uz)


func _fbm3(p: Vector3, seed_v: int) -> float:
	return _vnoise(p.x, p.y, p.z, seed_v) * 0.6 + _vnoise(p.x * 2.1, p.y * 2.1, p.z * 2.1, seed_v + 3) * 0.28 + _vnoise(p.x * 4.3, p.y * 4.3, p.z * 4.3, seed_v + 7) * 0.12


func _boulder_scene(radius: float, height_ratio: float, squash: float, seed_v: int, mat: Material, moss: float) -> Node3D:
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lat := 12
	var lon := 18
	var pts: Array = []
	for i in lat + 1:
		var row: Array = []
		var theta := PI * float(i) / lat
		for j in lon + 1:
			var phi := TAU * float(j % lon) / lon
			var dir := Vector3(sin(theta) * cos(phi), cos(theta), sin(theta) * sin(phi))
			var n := _fbm3(dir * 1.7 + Vector3(4.0, 1.0, 2.0), seed_v)
			var r := radius * (0.72 + 0.55 * n)
			var p := Vector3(dir.x * r * squash, dir.y * r * height_ratio, dir.z * r * squash)
			if p.y < -radius * 0.3:
				p.y = -radius * 0.3 + (p.y + radius * 0.3) * 0.35
			row.append(p)
		pts.append(row)
	for i in lat:
		for j in lon:
			var p00: Vector3 = pts[i][j]
			var p01: Vector3 = pts[i][j + 1]
			var p10: Vector3 = pts[i + 1][j]
			var p11: Vector3 = pts[i + 1][j + 1]
			_rock_vert(st, p00, seed_v, moss)
			_rock_vert(st, p10, seed_v, moss)
			_rock_vert(st, p11, seed_v, moss)
			_rock_vert(st, p00, seed_v, moss)
			_rock_vert(st, p11, seed_v, moss)
			_rock_vert(st, p01, seed_v, moss)
	st.generate_normals()
	_add_mesh(root, "Rock", st.commit(), mat)
	return root


func _rock_vert(st: SurfaceTool, p: Vector3, seed_v: int, moss: float) -> void:
	st.set_uv(Vector2(p.x * 0.5 + 0.5, p.z * 0.5 + 0.5))
	if moss > 0.0:
		var up := clampf(p.y * 0.9 + 0.15, 0.0, 1.0)
		var col := Color(0.62, 0.62, 0.56).lerp(Color(0.42, 0.58, 0.30), up * moss)
		st.set_color(col)
	else:
		st.set_color(Color(1, 1, 1))
	st.add_vertex(p)


func _spire_scene(base_radius: float, total_height: float, taper: float, seed_v: int, mat: Material) -> Node3D:
	var root := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 11
	var lon := 14
	var pts: Array = []
	for i in rings + 1:
		var t := float(i) / rings
		var y := -1.4 + t * (total_height + 1.4)
		var r := base_radius * lerpf(1.0, taper, pow(t, 0.8)) * (0.72 + 0.4 * _vnoise(t * 3.0, 1.7, 0.3, seed_v))
		if i == rings:
			r *= 0.25
		var ox := sin(t * 2.4 + seed_v) * base_radius * 0.22
		var oz := cos(t * 1.9 + seed_v * 0.7) * base_radius * 0.18
		var row: Array = []
		for j in lon + 1:
			var ang := TAU * float(j % lon) / lon
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var wob := 1.0 + 0.30 * _vnoise(dir.x * 1.6 + t * 2.0, dir.z * 1.6, t * 3.5, seed_v + 5) + 0.14 * sin(ang * 3.0 + t * 5.0)
			var p := Vector3(ox + dir.x * r * wob, y + (0.35 * sin(ang * 2.0 + seed_v) if i < rings else 0.0), oz + dir.z * r * wob)
			row.append(p)
		pts.append(row)
	for i in rings:
		for j in lon:
			var p00: Vector3 = pts[i][j]
			var p01: Vector3 = pts[i][j + 1]
			var p10: Vector3 = pts[i + 1][j]
			var p11: Vector3 = pts[i + 1][j + 1]
			_rock_vert(st, p00, seed_v, 0.0)
			_rock_vert(st, p10, seed_v, 0.0)
			_rock_vert(st, p11, seed_v, 0.0)
			_rock_vert(st, p00, seed_v, 0.0)
			_rock_vert(st, p11, seed_v, 0.0)
			_rock_vert(st, p01, seed_v, 0.0)
	# top cap
	var top: Vector3 = Vector3(0.0, 0.0, 0.0)
	for p in pts[rings]:
		top += p
	top /= float(lon)
	for j in lon:
		_rock_vert(st, pts[rings][j], seed_v, 0.0)
		_rock_vert(st, top, seed_v, 0.0)
		_rock_vert(st, pts[rings][j + 1], seed_v, 0.0)
	st.generate_normals()
	_add_mesh(root, "Spire", st.commit(), mat)
	return root
