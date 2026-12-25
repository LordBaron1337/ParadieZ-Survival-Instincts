@tool
extends Node3D

const WaterBuilder := preload("res://World/Scripts/water_builder.gd")
const LandmarkBuilder := preload("res://World/Scripts/landmark_builder.gd")
const CaveBuilder := preload("res://World/Scripts/cave_builder.gd")
const BorderBuilder := preload("res://World/Scripts/border_builder.gd")

## World root: builds water, landmarks and caves from the generated data in res://World/Data.
## The terrain itself is a Terrain3D node inside main.tscn that loads res://World/TerrainData.

const META_PATH := "res://World/Data/world.json"
const HEIGHT_PATH := "res://World/Data/height.f32"


func _ready() -> void:
	# In the editor, build once so water/landmarks show in the 3D preview.
	if Engine.is_editor_hint() and has_node("Water"):
		return
	if not FileAccess.file_exists(META_PATH):
		push_warning("World data missing: " + META_PATH)
		return
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	if not (meta is Dictionary) or (meta as Dictionary).is_empty():
		push_warning("World data could not be read: " + META_PATH)
		return
	var m: Dictionary = meta
	var heights := PackedFloat32Array()
	if FileAccess.file_exists(HEIGHT_PATH):
		heights = FileAccess.get_file_as_bytes(HEIGHT_PATH).to_float32_array()
	var world_size := int(m.get("world_size", 3072))
	var half := float(m.get("half", 1536))
	for p in m.get("pois", []):
		p["y"] = _height_at(heights, world_size, half, float(p["x"]), float(p["z"]))

	WaterBuilder.build(self, m)
	LandmarkBuilder.build(self, m)
	CaveBuilder.build(self, m)
	BorderBuilder.build(self, m)
	# Vegetation and environmental scatter is the WorldScatter child (Proton Scatter).
	_apply_atmosphere()


## Adds aerial haze, light volumetric fog and a gentle contrast grade to the Sky3D environment.
## The time of day, sun, moon and sky stay fully controlled by Sky3D.
func _apply_atmosphere() -> void:
	var world_env := get_parent().get_node_or_null("Sky3D") as WorldEnvironment
	if world_env == null or world_env.environment == null:
		return
	var env: Environment = world_env.environment
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.58, 0.66, 0.74)
	env.fog_light_energy = 0.75
	env.fog_density = 0.00042
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.10
	env.fog_sun_scatter = 0.22
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0032
	env.volumetric_fog_albedo = Color(0.82, 0.87, 0.92)
	env.volumetric_fog_length = 180.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_ambient_inject = 0.4
	env.adjustment_enabled = true
	env.adjustment_brightness = 0.98
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.03


static func _height_at(heights: PackedFloat32Array, world_size: int, half: float, x: float, z: float) -> float:
	if heights.is_empty():
		return 0.0
	var ix := clampi(roundi(x + half), 0, world_size - 1)
	var iz := clampi(roundi(z + half), 0, world_size - 1)
	return heights[iz * world_size + ix]
