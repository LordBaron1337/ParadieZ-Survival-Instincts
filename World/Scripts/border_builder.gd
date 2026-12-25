extends RefCounted

const WorldMaterials := preload("res://World/Scripts/world_materials.gd")

## Builds a visible world border so the player cannot walk off the map.
## It uses large rocks and cliff slabs, plus a hidden collision wall behind them.

static func build(parent: Node3D, meta: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "WorldBorder"
	parent.add_child(root)

	var half := float(meta.get("half", 1536.0))
	var margin := 42.0
	var limit := half - margin
	var rng := RandomNumberGenerator.new()
	rng.seed = 91021

	var rock_mat: Material = WorldMaterials.rock()
	var dark_rock: StandardMaterial3D = rock_mat.duplicate() as StandardMaterial3D
	dark_rock.albedo_color = dark_rock.albedo_color * Color(0.82, 0.84, 0.88, 1.0)

	# Four edges. Each edge gets visual rocks and one collision wall.
	_add_edge(root, rng, Vector3(-limit, 0.0, -limit), Vector3(limit, 0.0, -limit), Vector3(0, 0, 1), dark_rock)
	_add_edge(root, rng, Vector3(-limit, 0.0, limit), Vector3(limit, 0.0, limit), Vector3(0, 0, -1), dark_rock)
	_add_edge(root, rng, Vector3(-limit, 0.0, -limit), Vector3(-limit, 0.0, limit), Vector3(1, 0, 0), dark_rock)
	_add_edge(root, rng, Vector3(limit, 0.0, -limit), Vector3(limit, 0.0, limit), Vector3(-1, 0, 0), dark_rock)


static func _add_edge(root: Node3D, rng: RandomNumberGenerator, a: Vector3, b: Vector3, inward: Vector3, mat: Material) -> void:
	var heights := _load_heights()
	var length := a.distance_to(b)
	var dir := (b - a).normalized()
	var steps := int(length / 18.0)
	for i in steps + 1:
		var t := float(i) / float(maxi(steps, 1))
		var pos := a.lerp(b, t)
		# jitter along edge and a bit inward/outward to avoid a perfect line
		pos += dir * rng.randf_range(-5.0, 5.0)
		pos += inward * rng.randf_range(-2.0, 3.0)
		pos.y = _ground_y(pos.x, pos.z, heights)

		var cluster := Node3D.new()
		cluster.name = "BorderRocks_%d" % i
		cluster.position = pos
		root.add_child(cluster)

		# main cliff/rock pile
		var pieces := rng.randi_range(2, 4)
		for p in pieces:
			var rock := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = 10
			sm.rings = 6
			rock.mesh = sm
			rock.material_override = mat
			var sx := rng.randf_range(4.0, 8.5)
			var sy := rng.randf_range(3.5, 8.0)
			var sz := rng.randf_range(4.0, 8.5)
			rock.scale = Vector3(sx, sy, sz)
			rock.position = Vector3(rng.randf_range(-3.5, 3.5), sy * 0.35 - rng.randf_range(0.0, 1.5), rng.randf_range(-3.5, 3.5))
			rock.rotation = Vector3(rng.randf_range(-0.35, 0.35), rng.randf() * TAU, rng.randf_range(-0.35, 0.35))
			rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			cluster.add_child(rock)

		# some edges get a tall cliff slab for stronger silhouette
		if rng.randf() < 0.35:
			var slab := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.0, 1.0, 1.0)
			slab.mesh = bm
			slab.material_override = mat
			slab.scale = Vector3(rng.randf_range(4.0, 9.0), rng.randf_range(6.0, 14.0), rng.randf_range(2.5, 5.0))
			slab.position = Vector3(rng.randf_range(-2.0, 2.0), slab.scale.y * 0.35, rng.randf_range(-2.0, 2.0))
			slab.rotation = Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15))
			cluster.add_child(slab)

	# hidden collision wall behind the visuals
	var wall := StaticBody3D.new()
	wall.name = "BorderWall"
	root.add_child(wall)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var mid := (a + b) * 0.5
	var wall_pos := mid - inward * 6.0
	wall_pos.y = _ground_y(mid.x, mid.z, heights) + 20.0
	if absf(dir.x) > 0.5:
		shape.size = Vector3(length + 40.0, 80.0, 8.0)
	else:
		shape.size = Vector3(8.0, 80.0, length + 40.0)
	col.shape = shape
	wall.position = wall_pos
	wall.add_child(col)


static func _load_heights() -> PackedFloat32Array:
	const HEIGHT_PATH := "res://World/Data/height.f32"
	if not FileAccess.file_exists(HEIGHT_PATH):
		return PackedFloat32Array()
	return FileAccess.get_file_as_bytes(HEIGHT_PATH).to_float32_array()


static func _ground_y(x: float, z: float, heights: PackedFloat32Array) -> float:
	const WS := 3072
	const HALF := 1536.0
	if heights.is_empty():
		return 0.0
	var ix := clampi(roundi(x + HALF), 0, WS - 1)
	var iz := clampi(roundi(z + HALF), 0, WS - 1)
	var idx := iz * WS + ix
	if idx < 0 or idx >= heights.size():
		return 0.0
	return heights[idx]
