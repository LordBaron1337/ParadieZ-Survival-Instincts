extends SceneTree

## Builds the Proton Scatter world scene (World/Scatter/world_scatter.tscn) from the layer
## manifest that World/Tools/generate_world.py writes into World/Data/world.json ("scatter").
##
## One ProtonScatter node is created per layer (trees, bushes, ferns, flowers, grass, rocks,
## cliffs, deadwood, reeds, shoreline, ...). Each node has:
##   - one BoxShape covering the 10240 m world (bounds + editor gizmo)
##   - a modifier stack with World/Scatter/mask_scatter_modifier.gd, which samples the layer's
##     biome probability mask (World/Data/scatter_masks/<layer>.png) and places every transform
##     on the terrain heightmap with the layer's scale, lean and normal-alignment rules
##   - one ProtonScatterItem per mesh asset (baked FBX scene, generated env prop or project GLB)
##     with its proportion, shadow flag, visibility range and optional material override.
## Rendering uses chunked multimeshes (ProtonScatter render_mode 0). Placement is deterministic
## through the per-node global seed.
##
## Run after build_env_assets.gd:  godot --headless --path . -s res://World/Tools/build_scatter.gd

const META_PATH := "res://World/Data/world.json"
const OUT_PATH := "res://World/Scatter/world_scatter.tscn"
const SCATTER_SCRIPT := "res://addons/proton_scatter/src/scatter.gd"
const STACK_SCRIPT := "res://addons/proton_scatter/src/stack/modifier_stack.gd"
const SHAPE_SCRIPT := "res://addons/proton_scatter/src/scatter_shape.gd"
const BOX_SCRIPT := "res://addons/proton_scatter/src/shapes/box_shape.gd"
const ITEM_SCRIPT := "res://addons/proton_scatter/src/scatter_item.gd"
const MASK_MOD_SCRIPT := "res://World/Scatter/mask_scatter_modifier.gd"
const WORLD_MATERIALS := "res://World/Scripts/world_materials.gd"

const WORLD_SIZE := 10240.0
const HALF := 5120.0
# layers that benefit from generated mesh LODs (large solid meshes)
const LOD_LAYERS := ["trees_deciduous", "trees_conifer", "trees_twisted", "trees_dead", "bushes", "boulders", "cliffs", "deadwood", "shore_rocks"]
# layers whose small props do not need dynamic shadows
const NO_SHADOW_LAYERS := ["bushes", "ferns", "plants", "clover", "wildflowers", "petals", "mushrooms", "pebbles", "grass", "trail_stones", "reeds", "lilies"]
# measured visibility-range trims for the densest layers
const RANGE_SCALE := {"grass": 0.72, "plants": 0.82, "pebbles": 0.78, "petals": 0.75, "mushrooms": 0.85, "ferns": 0.85, "clover": 0.8, "wildflowers": 0.85, "bushes": 0.9}
const CHUNK_OVERRIDE := {"grass": 512.0, "plants": 256.0, "pebbles": 256.0, "petals": 192.0, "wildflowers": 256.0, "bushes": 256.0, "boulders": 512.0, "cliffs": 512.0}


func _init() -> void:
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	if not (meta is Dictionary) or (meta as Dictionary).is_empty():
		push_error("world.json missing - run World/Tools/generate_world.py first")
		quit(1)
		return
	var layers: Array = (meta as Dictionary).get("scatter", [])
	if layers.is_empty():
		push_error("world.json has no scatter layers - run World/Tools/generate_world.py first")
		quit(1)
		return

	var ScatterScript: Script = load(SCATTER_SCRIPT)
	var StackScript: Script = load(STACK_SCRIPT)
	var ShapeScript: Script = load(SHAPE_SCRIPT)
	var BoxScript: Script = load(BOX_SCRIPT)
	var ItemScript: Script = load(ITEM_SCRIPT)
	var ModScript: Script = load(MASK_MOD_SCRIPT)
	var WMaterials: Script = load(WORLD_MATERIALS)
	var bark_mat: Material = WMaterials.wood_old()

	var root := Node3D.new()
	root.name = "WorldScatter"
	root.set_meta("generated_by", "World/Tools/build_scatter.gd")

	var total := 0
	for ld in layers:
		var d: Dictionary = ld
		var ps: Node3D = ScatterScript.new()
		ps.name = String(d["name"])
		ps.set("global_seed", int(d.get("seed", 1)))
		ps.set("use_chunks", true)
		var chunk_size := float(d.get("chunk", 384.0))
		var _layer_name := String(d["name"])
		if CHUNK_OVERRIDE.has(_layer_name):
			chunk_size = float(CHUNK_OVERRIDE[_layer_name])
		ps.set("chunk_dimensions", Vector3(chunk_size, 4000.0, chunk_size))
		ps.set("render_mode", 0)
		ps.set("force_rebuild_on_load", true)
		ps.set("enable_updates_in_game", false)
		ps.set("keep_static_colliders", false)
		ps.set("dbg_disable_thread", false)
		root.add_child(ps)

		# world area shape
		var shape_node: Node3D = ShapeScript.new()
		shape_node.name = "Area"
		var box: Resource = BoxScript.new()
		box.set("size", Vector3(WORLD_SIZE, 2400.0, WORLD_SIZE))
		shape_node.set("shape", box)
		shape_node.position = Vector3(0.0, 600.0, 0.0)
		ps.add_child(shape_node)

		# modifier stack
		var stack: Resource = StackScript.new()
		var mod: Resource = ModScript.new()
		mod.set("mask_path", String(d["mask"]))
		mod.set("count", int(d["count"]))
		mod.set("scale_min", float(d["scale_min"]))
		mod.set("scale_max", float(d["scale_max"]))
		mod.set("offset", float(d.get("offset", 0.0)))
		mod.set("align_normal", float(d.get("align", 0.0)))
		mod.set("tilt", float(d.get("tilt", 0.04)))
		mod.set("world_size", int(WORLD_SIZE))
		mod.set("half_extent", HALF)
		if d.has("fixed_y"):
			mod.set("fixed_y", float(d["fixed_y"]))
		(stack as Object).call("add", mod)
		ps.set("modifier_stack", stack)

		# items
		var layer_name := String(d["name"])
		var use_lod: bool = layer_name in LOD_LAYERS
		var no_shadows: bool = layer_name in NO_SHADOW_LAYERS
		var range_scale: float = float(RANGE_SCALE.get(layer_name, 1.0))
		var idx := 0
		for itd in d["items"]:
			var idict: Dictionary = itd
			var item: Node3D = ItemScript.new()
			var base := String(idict["path"]).get_file().get_basename()
			idx += 1
			item.name = "%02d_%s" % [idx, base]
			item.set("proportion", int(round(float(idict.get("proportion", 1.0)) * 100.0)))
			item.set("source", 1)
			item.set("path", String(idict["path"]))
			item.set("source_scale_multiplier", 1.0)
			var wants_shadow := bool(idict.get("shadow", false)) and not no_shadows
			item.set("override_cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_ON if wants_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			var rng_m := float(idict.get("range", 120.0)) * range_scale
			item.set("visibility_range_end", rng_m)
			item.set("visibility_range_end_margin", rng_m * 0.08)
			item.set("visibility_range_fade_mode", GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF)
			item.set("lod_generate", use_lod)
			var mname := String(idict.get("material", ""))
			if mname == "bark":
				item.set("override_material", bark_mat)
			if not ResourceLoader.exists(String(idict["path"])):
				push_error("scatter item missing: " + String(idict["path"]))
			ps.add_child(item)
			total += 1
		print("  scatter node %-18s seed=%d count=%d items=%d chunk=%.0fm" % [String(d["name"]), int(d.get("seed", 1)), int(d["count"]), int(d["items"].size()), float(d.get("chunk", 384.0))])

	_set_owner(root, root)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_PATH.get_base_dir()))
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, OUT_PATH)
	if err != OK:
		push_error("could not save scatter scene: %d" % err)
		quit(1)
		return
	print("saved ", OUT_PATH, ": ", layers.size(), " scatter nodes, ", total, " items")
	root.free()
	quit(0)


func _set_owner(node: Node, owner: Node) -> void:
	for c in node.get_children():
		c.owner = owner
		_set_owner(c, owner)
