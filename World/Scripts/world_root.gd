extends Node3D

const WaterBuilder := preload("res://World/Scripts/water_builder.gd")
const LandmarkBuilder := preload("res://World/Scripts/landmark_builder.gd")
const CaveBuilder := preload("res://World/Scripts/cave_builder.gd")

## World root: builds water, landmarks and caves from the generated data in res://World/Data.
## The terrain itself is a Terrain3D node inside main.tscn that loads res://World/TerrainData.

const META_PATH := "res://World/Data/world.json"
const HEIGHT_PATH := "res://World/Data/height.f32"


func _ready() -> void:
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

	# Terrain3D builds its foliage MMIs only after the region data is in the tree; wait for it once.
	var terrain := get_parent().get_node_or_null("Terrain3D") as Terrain3D
	if terrain != null:
		for i in 12:
			await get_tree().process_frame
			if terrain.data.get_region_count() > 0:
				break
		if is_instance_valid(terrain) and terrain.instancer != null:
			terrain.instancer.update_mmis(-1, Vector2i(2147483647, 2147483647), true)


static func _height_at(heights: PackedFloat32Array, world_size: int, half: float, x: float, z: float) -> float:
	if heights.is_empty():
		return 0.0
	var ix := clampi(roundi(x + half), 0, world_size - 1)
	var iz := clampi(roundi(z + half), 0, world_size - 1)
	return heights[iz * world_size + ix]
