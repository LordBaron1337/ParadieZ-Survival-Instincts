extends RefCounted

## Materials for the hand-built landmarks and caves. They reuse the terrain texture sets and the
## project's bark textures so that structures match the ground around them.

static var _cache: Dictionary = {}


static func _cached(key: String, builder: Callable) -> Material:
	if not _cache.has(key):
		_cache[key] = builder.call()
	return _cache[key]


static func _tri(albedo_path: String, normal_path: String, color: Color, scale: float, roughness: float, normal_scale: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	var alb: Texture2D = load(albedo_path)
	if alb != null:
		m.albedo_texture = alb
	var nrm: Texture2D = load(normal_path)
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = normal_scale
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(scale, scale, scale)
	m.roughness = roughness
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


static func rock() -> StandardMaterial3D:
	return _cached("rock", func(): return _tri("res://World/Textures/Terrain/rock_alb.png", "res://World/Textures/Terrain/rock_nrm.png", Color(0.86, 0.84, 0.80), 0.12, 0.88))


static func cave_rock() -> StandardMaterial3D:
	return _cached("cave_rock", func(): return _tri("res://World/Textures/Terrain/rock_alb.png", "res://World/Textures/Terrain/rock_nrm.png", Color(0.30, 0.32, 0.36), 0.22, 0.92))


static func ruin_stone() -> StandardMaterial3D:
	return _cached("ruin_stone", func(): return _tri("res://World/Textures/Terrain/gravel_alb.png", "res://World/Textures/Terrain/gravel_nrm.png", Color(0.80, 0.78, 0.72), 0.20, 0.90, 1.4))


static func ruin_stone_mossy() -> StandardMaterial3D:
	return _cached("ruin_stone_mossy", func(): return _tri("res://World/Textures/Terrain/gravel_alb.png", "res://World/Textures/Terrain/gravel_nrm.png", Color(0.52, 0.62, 0.44), 0.20, 0.95, 1.4))


static func wood() -> StandardMaterial3D:
	return _cached("wood", func(): return _tri("res://Textures/Bark_NormalTree.png", "res://Textures/Bark_NormalTree_Normal.png", Color(0.72, 0.60, 0.46), 0.55, 0.85))


static func wood_old() -> StandardMaterial3D:
	return _cached("wood_old", func(): return _tri("res://Textures/Bark_DeadTree.png", "res://Textures/Bark_DeadTree_Normal.png", Color(0.50, 0.46, 0.40), 0.5, 0.9))


static func canvas(tint: Color) -> StandardMaterial3D:
	var key := "canvas_%s" % tint.to_html()
	return _cached(key, func():
		var m := StandardMaterial3D.new()
		m.albedo_color = tint
		m.roughness = 0.96
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


static func ember() -> StandardMaterial3D:
	return _cached("ember", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.15, 0.05, 0.02)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.42, 0.10)
		m.emission_energy_multiplier = 3.2
		m.roughness = 0.8
		return m)


static func crystal() -> StandardMaterial3D:
	return _cached("crystal", func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.25, 0.65, 0.80)
		m.emission_enabled = true
		m.emission = Color(0.25, 0.80, 1.0)
		m.emission_energy_multiplier = 2.4
		m.roughness = 0.15
		m.metallic = 0.2
		return m)
