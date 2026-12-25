@tool
extends "res://addons/proton_scatter/src/modifiers/base_modifier.gd"

## Proton Scatter modifier: scatter from a terrain density mask.
##
## Reads a 1-byte-per-metre probability mask (World/Data/scatter_masks/<name>.png, written by
## World/Tools/generate_world.py) and the world heightmap (World/Data/height.f32). Each accepted
## sample is placed on the terrain surface, aligned to the terrain normal, and gets a random yaw,
## scale and small lean. The result is deterministic: the Proton Scatter global seed drives the RNG.
##
## The modifier creates its own transforms (no Create modifier needed). Add it as the first
## modifier in the stack of a ProtonScatter node that has one BoxShape covering the world.

@export_file("*.png") var mask_path := ""
@export var count := 1000
@export var scale_min := 0.8
@export var scale_max := 1.3
## Height offset in metres, applied below the surface for roots and rocks (multiplied by the scale).
@export var offset := 0.0
## 0 = stand straight up, 1 = fully align the up axis with the terrain normal.
@export_range(0.0, 1.0) var align_normal := 0.0
## Random lean in radians.
@export var tilt := 0.04
## When > -9000 the instances are placed at this fixed height (floating plants on still water).
@export var fixed_y := -9999.0
@export var world_size := 3072
@export var half_extent := 1536.0

static var _heights := PackedFloat32Array()
static var _heights_ready := false
static var _mutex := Mutex.new()


func _init() -> void:
	display_name = "Scatter From Terrain Mask"
	category = "Create"
	warning_ignore_no_shape = true
	warning_ignore_no_transforms = true
	can_override_seed = true
	can_restrict_height = false
	global_reference_frame_available = true
	local_reference_frame_available = false
	individual_instances_reference_frame_available = false
	use_global_space_by_default()


func _process_transforms(transforms, _domain, _seed: int) -> void:
	if mask_path.is_empty() or count <= 0:
		return
	var mask: PackedByteArray = _load_mask(mask_path)
	if mask.size() != world_size * world_size:
		push_warning("MaskScatter: mask size mismatch for " + mask_path)
		return
	var heights: PackedFloat32Array = _get_heights()
	var ws := world_size
	var half := half_extent
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_seed) + int(hash(mask_path)) % 1000003
	var want := count
	var made := 0
	var tries := 0
	# sparse masks (trail stones, shoreline, lilies) need many candidate pixels per accepted sample
	var max_tries := want * 2000 + 8000
	var use_fixed := fixed_y > -9000.0
	while made < want and tries < max_tries:
		tries += 1
		if interrupt_update:
			break
		var ix := rng.randi_range(0, ws - 1)
		var iz := rng.randi_range(0, ws - 1)
		if rng.randi_range(0, 255) >= mask[iz * ws + ix]:
			continue
		var x := float(ix) - half + rng.randf_range(-0.5, 0.5)
		var z := float(iz) - half + rng.randf_range(-0.5, 0.5)
		var s := rng.randf_range(scale_min, scale_max)
		var y := fixed_y
		if not use_fixed:
			y = _height_at(heights, ws, half, x, z) + offset * s
		# terrain normal from the height grid
		var hx: float = heights[iz * ws + mini(ix + 1, ws - 1)] - heights[iz * ws + maxi(ix - 1, 0)]
		var hz: float = heights[mini(iz + 1, ws - 1) * ws + ix] - heights[maxi(iz - 1, 0) * ws + ix]
		var n := Vector3(-hx * 0.5, 1.0, -hz * 0.5).normalized()
		var up := Vector3.UP.lerp(n, align_normal).normalized()
		var basis := Basis()
		var axis := Vector3.UP.cross(up)
		if axis.length_squared() > 1e-8:
			basis = Basis(axis.normalized(), Vector3.UP.angle_to(up))
		basis = basis * Basis(Vector3.UP, rng.randf() * TAU)
		if tilt > 0.0:
			var lean_axis := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))
			if lean_axis.length_squared() > 1e-8:
				basis = basis * Basis(lean_axis.normalized(), rng.randfn(0.0, tilt))
		basis = basis.scaled(Vector3.ONE * s)
		transforms.list.push_back(Transform3D(basis, Vector3(x, y, z)))
		made += 1


static func _load_mask(path: String) -> PackedByteArray:
	var abs_path := ProjectSettings.globalize_path(path)
	var img := Image.new()
	if img.load(abs_path) != OK:
		push_warning("MaskScatter: cannot load " + path)
		return PackedByteArray()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_L8)
	return img.get_data()


static func _get_heights() -> PackedFloat32Array:
	_mutex.lock()
	if not _heights_ready:
		var bytes := FileAccess.get_file_as_bytes("res://World/Data/height.f32")
		_heights = bytes.to_float32_array()
		_heights_ready = true
	var h := _heights
	_mutex.unlock()
	return h


static func _height_at(heights: PackedFloat32Array, ws: int, half: float, x: float, z: float) -> float:
	var fx := x + half
	var fz := z + half
	var ix := clampi(int(floor(fx)), 0, ws - 2)
	var iz := clampi(int(floor(fz)), 0, ws - 2)
	var tx := clampf(fx - float(ix), 0.0, 1.0)
	var tz := clampf(fz - float(iz), 0.0, 1.0)
	var i := iz * ws + ix
	var h00 := heights[i]
	var h10 := heights[i + 1]
	var h01 := heights[i + ws]
	var h11 := heights[i + ws + 1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)
