extends RefCounted

const WorldMaterials := preload("res://World/Scripts/world_materials.gd")

## Builds the hand-placed points of interest (camps, huts, ruins, tower, shrine, stone circle, wreck)
## from the list in World/Data/world.json. All positions are local to the landmark node; y = 0 is
## the terrain pad height (the pad is flattened by generate_world.py inside p["r"]).

static func build(parent: Node3D, meta: Dictionary) -> void:
	var pois: Array = meta.get("pois", [])
	for i in pois.size():
		var p: Dictionary = pois[i]
		var node := Node3D.new()
		node.name = "POI_%02d_%s" % [i, String(p["name"]).replace("'", "").replace(" ", "")]
		node.position = Vector3(float(p["x"]), float(p["y"]), float(p["z"]))
		node.rotation.y = deg_to_rad(float(p["yaw"]))
		parent.add_child(node)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7919 + i * 131
		match String(p["kind"]):
			"camp": _camp(node, rng, float(p["r"]))
			"hut": _hut(node, rng, float(p["r"]), i == 9 or i == 8)
			"ruin": _ruin(node, rng)
			"tower": _tower(node, rng)
			"shrine": _shrine(node, rng)
			"circle": _circle(node, rng)
			"wreck": _wreck(node, rng)
			_: _camp(node, rng, float(p["r"]))


# ---------------------------------------------------------------------------
# primitives
# ---------------------------------------------------------------------------

static func _mi(node: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	node.add_child(mi)
	return mi


static func _box(node: Node3D, size: Vector3, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mi(node, m, mat, pos, rot_deg * PI / 180.0)


static func _cyl(node: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, sides: int = 12) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = sides
	m.rings = 2
	return _mi(node, m, mat, pos, rot_deg * PI / 180.0)


static func _sphere(node: Node3D, r: float, mat: Material, pos: Vector3, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 14
	m.rings = 8
	return _mi(node, m, mat, pos, Vector3.ZERO, scl)


static func _prism(node: Node3D, w: float, h: float, d: float, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = Vector3(w, h, d)
	m.left_to_right = 0.5
	return _mi(node, m, mat, pos, rot_deg * PI / 180.0)


static func _torus(node: Node3D, inner: float, outer: float, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 24
	m.ring_segments = 10
	return _mi(node, m, mat, pos, rot_deg * PI / 180.0)


static func _light(node: Node3D, pos: Vector3, color: Color, energy: float, range_m: float, flicker: bool = true) -> OmniLight3D:
	var l := OmniLight3D.new()
	if flicker:
		l.set_script(load("res://World/Scripts/fire_light.gd"))
		l.set("base_energy", energy)
	l.light_color = color
	l.light_energy = energy
	l.omni_range = range_m
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.position = pos
	node.add_child(l)
	return l


static func _rubble(node: Node3D, rng: RandomNumberGenerator, count: int, radius: float, mat: Material, size_lo: float = 0.25, size_hi: float = 0.8) -> void:
	for i in count:
		var ang := rng.randf() * TAU
		var r := radius * (0.35 + rng.randf() * 0.65)
		var s := rng.randf_range(size_lo, size_hi)
		_box(node, Vector3(s * rng.randf_range(0.7, 1.4), s * rng.randf_range(0.5, 0.9), s * rng.randf_range(0.7, 1.4)), mat,
			Vector3(cos(ang) * r, s * 0.18, sin(ang) * r), Vector3(rng.randf_range(-18, 18), rng.randf_range(0, 360), rng.randf_range(-18, 18)))


# ---------------------------------------------------------------------------
# camp: tents, fire ring, log seats, crates, bed rolls
# ---------------------------------------------------------------------------

static func _camp(node: Node3D, rng: RandomNumberGenerator, r: float) -> void:
	var canvas_a := WorldMaterials.canvas(Color(0.46, 0.40, 0.31))
	var canvas_b := WorldMaterials.canvas(Color(0.36, 0.38, 0.33))
	var wood := WorldMaterials.wood()
	var wood_old := WorldMaterials.wood_old()
	var rock := WorldMaterials.rock()

	# two A-frame tents
	for t in 2:
		var tent := Node3D.new()
		tent.position = Vector3(-2.4 + t * 4.9 + rng.randf_range(-0.4, 0.4), 0.0, 0.6 - t * 1.8)
		tent.rotation.y = deg_to_rad(-22.0 + t * 58.0 + rng.randf_range(-8, 8))
		node.add_child(tent)
		var w := 2.7 if t == 0 else 2.3
		var h := 2.05 if t == 0 else 1.8
		var d := 3.4 if t == 0 else 3.0
		_prism(tent, w, h, d, canvas_a if t == 0 else canvas_b, Vector3(0, h * 0.5, 0))
		# ridge pole and front poles
		_cyl(tent, 0.04, 0.04, d + 0.7, wood_old, Vector3(0, h + 0.02, 0), Vector3(90, 0, 0))
		_cyl(tent, 0.045, 0.045, h + 0.25, wood_old, Vector3(0, (h + 0.25) * 0.5, d * 0.5 + 0.12))
		_prism(tent, w * 0.52, h * 0.55, 0.06, WorldMaterials.canvas(Color(0.22, 0.21, 0.19)), Vector3(0, h * 0.28, d * 0.5 + 0.02), Vector3(0, 0, 0))
		# bed roll sticking out
		_box(tent, Vector3(0.75, 0.12, 1.9), WorldMaterials.canvas(Color(0.44, 0.43, 0.36)), Vector3(w * 0.5 + 0.02, 0.22, -d * 0.1), Vector3(0, 0, 8))

	# campfire
	var fire := Node3D.new()
	fire.position = Vector3(0.3, 0.0, 1.9)
	node.add_child(fire)
	for i in 9:
		var a := TAU * float(i) / 9.0
		var s := 0.24 + rng.randf() * 0.12
		_box(fire, Vector3(s, s * 0.7, s), rock, Vector3(cos(a) * 0.62, s * 0.22, sin(a) * 0.62), Vector3(rng.randf_range(-20, 20), rng.randf_range(0, 360), rng.randf_range(-20, 20)))
	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.3
		_cyl(fire, 0.055, 0.07, 0.85, wood_old, Vector3(sin(a) * 0.1, 0.2, cos(a) * 0.1), Vector3(62, rad_to_deg(a), 0))
	_sphere(fire, 0.17, WorldMaterials.ember(), Vector3(0, 0.05, 0), Vector3(1.3, 0.5, 1.3))
	_sphere(fire, 0.07, WorldMaterials.ember(), Vector3(0.08, 0.16, -0.04), Vector3(1.0, 1.8, 1.0))
	_light(fire, Vector3(0, 0.75, 0), Color(1.0, 0.55, 0.26), 2.6, 11.0)

	# log seats
	_cyl(node, 0.23, 0.23, 1.8, wood, Vector3(-2.1, 0.22, 2.6), Vector3(0, 0, 90))
	_cyl(node, 0.21, 0.21, 1.5, wood, Vector3(1.6, 0.2, 3.4), Vector3(0, 32, 90))
	_cyl(node, 0.26, 0.26, 0.55, wood, Vector3(-1.8, 0.26, -1.3), Vector3(0, 0, 90))

	# crates and barrel
	_box(node, Vector3(0.85, 0.75, 0.85), wood, Vector3(3.3, 0.375, 1.4), Vector3(0, 18, 0))
	_box(node, Vector3(0.65, 0.6, 0.7), wood, Vector3(3.25, 1.05, 1.35), Vector3(0, -12, 4))
	_cyl(node, 0.3, 0.34, 0.85, wood_old, Vector3(-3.6, 0.42, 3.1), Vector3(0, 0, 0), 14)

	# firewood pile
	for i in 5:
		_cyl(node, 0.07, 0.08, 0.8, wood_old, Vector3(2.2 + (i % 3) * 0.16, 0.08 + (i / 3) * 0.15, -2.6), Vector3(0, 70 + i * 6, 90))

	# a bed roll on a ground sheet
	_box(node, Vector3(2.0, 0.03, 1.0), WorldMaterials.canvas(Color(0.27, 0.28, 0.24)), Vector3(-3.6, 0.02, -2.4), Vector3(0, 25, 0))
	_box(node, Vector3(0.7, 0.14, 0.42), WorldMaterials.canvas(Color(0.55, 0.48, 0.36)), Vector3(-3.5, 0.1, -2.5), Vector3(0, 25, 0))


# ---------------------------------------------------------------------------
# hut: small log cabin or swamp stilt hut
# ---------------------------------------------------------------------------

static func _hut(node: Node3D, rng: RandomNumberGenerator, r: float, stilt: bool) -> void:
	var wood := WorldMaterials.wood()
	var wood_old := WorldMaterials.wood_old()
	var roof := WorldMaterials.canvas(Color(0.30, 0.28, 0.25))
	var base_y := 1.35 if stilt else 0.22
	var w := 4.2
	var d := 3.6
	var wall_h := 2.3

	# platform
	_box(node, Vector3(w + 0.3, 0.22, d + 0.3), wood, Vector3(0, base_y, 0))
	if stilt:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_cyl(node, 0.13, 0.16, base_y + 1.4, wood_old, Vector3(sx * (w * 0.5 - 0.2), base_y * 0.5 - 0.7, sz * (d * 0.5 - 0.2)))
		# ladder at the front
		for sx in [-0.3, 0.3]:
			_cyl(node, 0.045, 0.05, base_y + 1.0, wood_old, Vector3(sx, base_y * 0.5 + 0.1, d * 0.5 + 0.28), Vector3(-14, 0, 0))
		for k in 4:
			_cyl(node, 0.035, 0.035, 0.66, wood_old, Vector3(0, 0.3 + k * 0.32, d * 0.5 + 0.42 - k * 0.08), Vector3(0, 0, 90))
	else:
		# stone footing and a porch step
		_box(node, Vector3(w + 0.5, 0.5, d + 0.5), WorldMaterials.rock(), Vector3(0, 0.0, 0))
		_box(node, Vector3(1.4, 0.12, 0.7), wood_old, Vector3(0, 0.28, d * 0.5 + 0.55))

	# walls (log walls: a box core plus horizontal logs on the outside)
	var body_h := wall_h
	var core := _box(node, Vector3(w - 0.25, body_h, d - 0.25), wood_old, Vector3(0, base_y + 0.11 + body_h * 0.5, 0))
	core.visible = true
	for side in 4:
		var count := int(body_h / 0.32)
		for k in count:
			var y := base_y + 0.3 + k * 0.32
			if side < 2:
				var zc := (d * 0.5) * (1.0 if side == 0 else -1.0)
				if side == 0 and absf(y - (base_y + 0.3 + 0.32 * 1.0)) < 0.05:
					continue   # door gap in the front wall
				if side == 0 and absf(y - (base_y + 0.3 + 0.32 * 2.0)) < 0.05:
					continue
				_cyl(node, 0.14, 0.14, w + 0.5, wood, Vector3(0, y, zc), Vector3(0, 0, 90), 10)
			else:
				var xc := (w * 0.5) * (1.0 if side == 2 else -1.0)
				_cyl(node, 0.14, 0.14, d + 0.5, wood, Vector3(xc, y, 0), Vector3(90, 0, 0), 10)
	# door opening frame
	_box(node, Vector3(0.12, 0.95, 0.16), wood_old, Vector3(-0.42, base_y + 0.55, d * 0.5), Vector3(0, 0, 0))
	_box(node, Vector3(0.12, 0.95, 0.16), wood_old, Vector3(0.42, base_y + 0.55, d * 0.5), Vector3(0, 0, 0))
	# window
	_box(node, Vector3(0.7, 0.6, 0.08), WorldMaterials.canvas(Color(0.10, 0.10, 0.12)), Vector3(-w * 0.5 - 0.05, base_y + 1.55, 0.2), Vector3(0, 90, 0))

	# gable roof (two slabs)
	var roof_y := base_y + 0.11 + body_h
	for s in [-1.0, 1.0]:
		_box(node, Vector3(w + 0.9, 0.14, d * 0.62), roof, Vector3(0, roof_y + 0.5, s * d * 0.24), Vector3(s * -33.0, 0, 0))
	_prism(node, w - 0.1, 1.0, d - 0.1, wood_old, Vector3(0, roof_y + 0.45, 0), Vector3(0, 0, 0))
	_box(node, Vector3(0.6, 2.2, 0.6), WorldMaterials.rock(), Vector3(w * 0.25, roof_y + 0.85, -d * 0.12))

	# chimney smoke hint: a warm lantern inside the door
	_light(node, Vector3(0, base_y + 1.5, d * 0.5 + 0.35), Color(1.0, 0.62, 0.30), 1.4, 7.0)


# ---------------------------------------------------------------------------
# ruin: stepped platform, colonnade, altar, fallen blocks
# ---------------------------------------------------------------------------

static func _ruin(node: Node3D, rng: RandomNumberGenerator) -> void:
	var stone := WorldMaterials.ruin_stone()
	var mossy := WorldMaterials.ruin_stone_mossy()
	_box(node, Vector3(8.6, 0.45, 8.6), mossy, Vector3(0, 0.2, 0))
	_box(node, Vector3(6.8, 0.4, 6.8), stone, Vector3(0, 0.62, 0))
	_box(node, Vector3(5.2, 0.35, 5.2), mossy, Vector3(0, 1.0, 0))
	var floor_y := 1.18
	var ring := 8
	for i in ring:
		var a := TAU * float(i) / ring + 0.2
		var px := cos(a) * 2.55
		var pz := sin(a) * 2.55
		var intact := i in [0, 1, 6]
		var h := 4.1 if intact else rng.randf_range(1.3, 3.0)
		var tilt := Vector3(rng.randf_range(-3, 3), rng.randf_range(0, 360), rng.randf_range(-3, 3)) if not intact else Vector3(0, rng.randf_range(0, 360), 0)
		_box(node, Vector3(0.95, 0.22, 0.95), mossy, Vector3(px, floor_y + 0.11, pz))
		_cyl(node, 0.34, 0.38, h, stone, Vector3(px, floor_y + 0.22 + h * 0.5, pz), tilt, 14)
		if intact:
			_box(node, Vector3(1.0, 0.24, 1.0), stone, Vector3(px, floor_y + 0.22 + h + 0.12, pz))
			_cyl(node, 0.24, 0.32, 0.32, mossy, Vector3(px, floor_y + 0.22 + h + 0.40, pz), Vector3.ZERO, 12)
	# lintels over intact pairs
	_box(node, Vector3(1.1, 0.42, 6.2), stone, Vector3(cos(0.2) * 2.55, floor_y + 0.22 + 4.1 + 0.55, sin(0.2) * 2.55 + 2.0), Vector3(0, 0, 0))
	# altar
	_box(node, Vector3(2.0, 0.35, 1.3), mossy, Vector3(0, floor_y + 0.175, 0))
	_box(node, Vector3(1.7, 0.75, 1.05), stone, Vector3(0, floor_y + 0.7, 0))
	_box(node, Vector3(1.9, 0.14, 1.25), mossy, Vector3(0, floor_y + 1.14, 0))
	_box(node, Vector3(0.34, 0.5, 0.34), mossy, Vector3(-0.35, floor_y + 1.42, 0.05), Vector3(0, 14, 0))
	_sphere(node, 0.1, WorldMaterials.crystal(), Vector3(0.3, floor_y + 1.32, -0.05))
	_light(node, Vector3(0.3, floor_y + 1.6, -0.05), Color(0.35, 0.8, 1.0), 1.1, 6.5, false)
	# low side walls
	_box(node, Vector3(0.6, 1.2, 3.4), mossy, Vector3(-2.9, 0.9, 0.3), Vector3(0, 0, 4))
	_box(node, Vector3(2.6, 0.9, 0.6), stone, Vector3(2.8, 0.8, -2.4), Vector3(0, 6, 0))
	# fallen columns
	_cyl(node, 0.32, 0.34, 2.2, stone, Vector3(1.4, 0.55, 3.9), Vector3(90, 24, 0))
	_cyl(node, 0.32, 0.34, 1.3, mossy, Vector3(-3.6, 0.5, 3.4), Vector3(84, -40, 0))
	_rubble(node, rng, 14, 3.6, mossy, 0.2, 0.6)


# ---------------------------------------------------------------------------
# watchtower ruin
# ---------------------------------------------------------------------------

static func _tower(node: Node3D, rng: RandomNumberGenerator) -> void:
	var stone := WorldMaterials.ruin_stone()
	var mossy := WorldMaterials.ruin_stone_mossy()
	var wood := WorldMaterials.wood_old()
	_cyl(node, 2.6, 2.9, 0.8, mossy, Vector3(0, 0.4, 0), Vector3.ZERO, 16)
	# broken ring of wall segments (leaves a doorway gap facing +z)
	var segs := 11
	for i in segs:
		var a := TAU * float(i) / segs
		if i == 2 or i == 3:
			continue
		var h := 5.6 if (i < 7) else rng.randf_range(2.4, 4.2)
		var px := cos(a) * 2.2
		var pz := sin(a) * 2.2
		_box(node, Vector3(1.5, h, 0.62), stone if i % 2 == 0 else mossy, Vector3(px, 0.78 + h * 0.5, pz), Vector3(0, -rad_to_deg(a) + 90.0, 0))
	# upper ring / crenels
	for i in 12:
		var a := TAU * float(i) / 12
		_box(node, Vector3(0.6, 0.65, 0.5), stone, Vector3(cos(a) * 2.25, 6.45, sin(a) * 2.25), Vector3(0, -rad_to_deg(a) + 90.0, 0))
	# wooden platform and roof remnant
	_cyl(node, 2.0, 2.0, 0.16, wood, Vector3(0, 5.75, 0), Vector3.ZERO, 16)
	for sx in [-1.3, 1.3]:
		for sz in [-1.3, 1.3]:
			_cyl(node, 0.09, 0.1, 2.3, wood, Vector3(sx, 6.9, sz))
	for s in [-1.0, 1.0]:
		_box(node, Vector3(3.6, 0.1, 1.9), wood, Vector3(0, 7.85, s * 0.82), Vector3(s * -32.0, 0, 0))
	# doorway posts
	_cyl(node, 0.12, 0.14, 2.3, wood, Vector3(0.75, 1.9, 2.35))
	_cyl(node, 0.12, 0.14, 2.3, wood, Vector3(-0.75, 1.9, 2.35))
	_box(node, Vector3(1.9, 0.16, 0.3), wood, Vector3(0, 3.1, 2.35))
	# rubble and a brazier at the top
	_rubble(node, rng, 18, 4.2, mossy, 0.2, 0.65)
	_sphere(node, 0.22, WorldMaterials.ember(), Vector3(1.0, 6.0, 0.3), Vector3(1.0, 0.6, 1.0))
	_light(node, Vector3(1.0, 6.5, 0.3), Color(1.0, 0.55, 0.25), 2.0, 10.0)


# ---------------------------------------------------------------------------
# hidden shrine: pillars, lintel, glowing monolith, two lantern stones
# ---------------------------------------------------------------------------

static func _shrine(node: Node3D, rng: RandomNumberGenerator) -> void:
	var stone := WorldMaterials.ruin_stone()
	var mossy := WorldMaterials.ruin_stone_mossy()
	_box(node, Vector3(5.2, 0.35, 4.2), mossy, Vector3(0, 0.17, 0))
	_box(node, Vector3(4.2, 0.3, 3.3), stone, Vector3(0, 0.5, 0))
	var fy := 0.65
	for sx in [-1.35, 1.35]:
		_box(node, Vector3(0.8, 0.25, 0.8), mossy, Vector3(sx, fy + 0.12, -0.6))
		_cyl(node, 0.27, 0.31, 3.3, stone, Vector3(sx, fy + 0.25 + 1.65, -0.6), Vector3.ZERO, 12)
		_box(node, Vector3(0.85, 0.25, 0.85), stone, Vector3(sx, fy + 3.6, -0.6))
	_box(node, Vector3(3.9, 0.42, 0.9), mossy, Vector3(0, fy + 3.95, -0.6))
	# monolith with glowing seam
	_box(node, Vector3(1.3, 3.6, 0.55), stone, Vector3(0, fy + 1.8, 0.55))
	_box(node, Vector3(0.10, 2.2, 0.06), WorldMaterials.crystal(), Vector3(0.0, fy + 2.0, 0.84))
	_box(node, Vector3(1.5, 0.35, 0.8), mossy, Vector3(0, fy + 3.65, 0.55))
	_light(node, Vector3(0, fy + 2.0, 1.3), Color(0.4, 0.85, 1.0), 1.3, 8.0, false)
	# lantern stones
	for sx in [-2.3, 2.3]:
		_cyl(node, 0.2, 0.26, 0.9, mossy, Vector3(sx, 0.45, 1.5), Vector3.ZERO, 10)
		_box(node, Vector3(0.4, 0.32, 0.4), stone, Vector3(sx, 1.05, 1.5))
		_sphere(node, 0.11, WorldMaterials.ember(), Vector3(sx, 1.24, 1.5))
		_light(node, Vector3(sx, 1.4, 1.5), Color(1.0, 0.6, 0.3), 1.2, 6.0)
	_rubble(node, rng, 10, 3.4, mossy, 0.18, 0.5)


# ---------------------------------------------------------------------------
# standing stone circle
# ---------------------------------------------------------------------------

static func _circle(node: Node3D, rng: RandomNumberGenerator) -> void:
	var stone := WorldMaterials.ruin_stone()
	var mossy := WorldMaterials.ruin_stone_mossy()
	var n := 9
	for i in n:
		var a := TAU * float(i) / n + rng.randf_range(-0.08, 0.08)
		var r := 4.3 + rng.randf_range(-0.25, 0.25)
		var h := rng.randf_range(2.2, 3.6)
		var w := rng.randf_range(0.75, 1.15)
		_box(node, Vector3(w, h, 0.55 + rng.randf() * 0.25), stone if i % 3 else mossy, Vector3(cos(a) * r, h * 0.42, sin(a) * r),
			Vector3(rng.randf_range(-6, 6), -rad_to_deg(a) + 90.0 + rng.randf_range(-10, 10), rng.randf_range(-7, 7)))
	# altar slab and a fallen stone
	_box(node, Vector3(2.0, 0.42, 1.2), mossy, Vector3(0, 0.21, 0), Vector3(0, 18, 0))
	_box(node, Vector3(1.05, 2.9, 0.6), stone, Vector3(2.3, 0.42, -3.1), Vector3(88, 42, 0))
	_sphere(node, 0.12, WorldMaterials.crystal(), Vector3(0.1, 0.5, 0.05), Vector3(1.0, 0.7, 1.0))
	_light(node, Vector3(0.1, 1.0, 0.05), Color(0.45, 0.85, 1.0), 0.9, 6.0, false)
	_rubble(node, rng, 12, 5.2, mossy, 0.15, 0.4)


# ---------------------------------------------------------------------------
# shipwreck on the shore
# ---------------------------------------------------------------------------

static func _wreck(node: Node3D, rng: RandomNumberGenerator) -> void:
	var wood := WorldMaterials.wood_old()
	var rock := WorldMaterials.rock()
	var keel_y := 0.55
	# keel and stem
	_box(node, Vector3(0.45, 0.5, 10.0), wood, Vector3(0, keel_y, 0.2), Vector3(-6, 0, 8))
	_box(node, Vector3(0.4, 2.6, 0.5), wood, Vector3(-0.55, keel_y + 1.0, -5.0), Vector3(26, 0, 8))
	# ribs
	for i in 7:
		var z := -4.2 + i * 1.35
		var sz := sin(float(i) / 6.0 * PI) * 0.45 + 0.55
		var tilt := 8.0 + i * 1.2
		for side in [-1.0, 1.0]:
			var h := 4.4 * sz
			_box(node, Vector3(0.22, h, 0.26), wood, Vector3(side * (0.35 + h * 0.23), keel_y + h * 0.42, z), Vector3(rng.randf_range(-3, 3), 0, side * (-tilt - 22.0)))
	# partial planking
	for i in 5:
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := -2.6 + i * 1.3
		_box(node, Vector3(0.08, 0.9, 1.9), wood, Vector3(side * 1.45, keel_y + 1.55, z), Vector3(0, 0, side * -40.0))
	# broken mast and yard
	_cyl(node, 0.16, 0.2, 3.6, wood, Vector3(0.4, 2.6, 0.8), Vector3(22, 10, -28), 10)
	_cyl(node, 0.09, 0.09, 3.0, wood, Vector3(1.35, 3.75, 1.0), Vector3(30, 10, 12), 8)
	# cargo: crates and a barrel
	_box(node, Vector3(0.9, 0.8, 0.9), wood, Vector3(-1.5, 0.42, 3.4), Vector3(0, 24, 10))
	_box(node, Vector3(0.7, 0.65, 0.75), wood, Vector3(-1.9, 0.95, 3.1), Vector3(0, -10, -14))
	_cyl(node, 0.32, 0.36, 0.9, wood, Vector3(1.7, 0.48, 4.0), Vector3(84, 30, 0), 12)
	# seaweed-green rocks around
	for i in 6:
		var a := rng.randf() * TAU
		var r := rng.randf_range(2.0, 5.5)
		var s := rng.randf_range(0.4, 1.1)
		_sphere(node, s * 0.5, rock, Vector3(cos(a) * r, s * 0.15, sin(a) * r + 1.0), Vector3(1.3, 0.7, 1.1))
