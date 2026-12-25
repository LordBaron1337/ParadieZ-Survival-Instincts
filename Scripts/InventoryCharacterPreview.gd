extends Node3D
## Dedicated 3D character inspection stage for the inventory screen.
##
## Renders a mirror of the actual player character (the same rigged hiker model,
## customization overrides and attached gear) through the preview's own Camera3D
## inside its own SubViewport. No item icons or flat icon planes are displayed here.
## Equipment changes are picked up live from InventoryManager and from the live player.

const PLAYER_MODEL_PATH: String = "res://Assets/Characters/hiker-rigged.glb"
const PLAYER_PBR_MATERIAL: String = "res://Assets/Characters/PBR/hiker_pbr.tres"
const POLL_INTERVAL: float = 0.15
const EXCLUDED_PLAYER_CHILDREN: Array[String] = [
	"CollisionShape3D", "CameraPivot", "PlayerStats", "InventorySystem", "hiker_rigged"
]
const EQUIPMENT_CATEGORIES: Array[String] = [
	"Tool", "Weapon", "Equipment", "Armor", "Gear", "Clothing"
]

const PLINTH_COLOR := Color(0.12, 0.085, 0.16, 1)
const BRASS_COLOR := Color(0.82, 0.65, 0.42, 1)
const CORAL := Color(1.0, 0.369, 0.478, 1)
const WOOD := Color(0.44, 0.28, 0.18, 1)
const STONE := Color(0.48, 0.47, 0.5, 1)
const METAL := Color(0.62, 0.64, 0.68, 1)
const EMBER := Color(1.0, 0.48, 0.2, 1)

var _rig: Node3D
var _character: Node3D
var _gear_root: Node3D
var _skeleton: Skeleton3D
var _armature_transform: Transform3D = Transform3D.IDENTITY
var _camera: Camera3D
var _manager: Node = null
var _live_player: Node3D = null
var _character_manager: Node = null

var _signature: String = ""
var _elapsed: float = 0.0
var _poll_timer: float = 0.0
var _gear_tween: Tween = null


func _ready() -> void:
	var viewport := get_viewport() as SubViewport
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	_build_environment()
	_build_lights()
	_build_plinth()

	_camera = get_parent().get_node_or_null("PreviewCamera") as Camera3D
	if _camera != null:
		_camera.current = true
		_camera.position = Vector3(0.95, 1.15, 2.45)
		_camera.look_at(Vector3(0.0, 0.9, 0.0), Vector3.UP)
		_camera.fov = 42.0
		_camera.near = 0.1
		_camera.far = 50.0

	_rig = Node3D.new()
	_rig.name = "CharacterTurntable"
	add_child(_rig)

	_load_character()
	call_deferred("_bind_signals")


func _process(delta: float) -> void:
	_elapsed += delta
	if is_instance_valid(_rig):
		# Slow, restrained inspection turn so the silhouette stays readable.
		_rig.rotation.y = sin(_elapsed * 0.42) * deg_to_rad(17.0)

	_poll_timer += delta
	if _poll_timer >= POLL_INTERVAL:
		_poll_timer = 0.0
		sync_from_player()


## Public entry point for equipment-change hooks and deferred initialization.
func sync_from_player(force: bool = false) -> void:
	if not is_instance_valid(_rig) or not is_instance_valid(_character):
		return

	_live_player = _find_live_player()
	_manager = _find_inventory_manager()
	_character_manager = get_tree().root.find_child("CharacterManager", true, false)

	var next_signature := _compute_signature()
	if not force and next_signature == _signature:
		return

	var changed_gear := next_signature != _signature
	_signature = next_signature

	_mirror_customization()
	_mirror_attached_equipment()
	_rebuild_gear_props()

	if changed_gear and is_instance_valid(_gear_root):
		if _gear_tween != null and _gear_tween.is_running():
			_gear_tween.kill()
		_gear_tween = create_tween()
		_gear_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_gear_tween.tween_property(_gear_root, "scale", Vector3(0.9, 0.9, 0.9), 0.0)
		_gear_tween.tween_property(_gear_root, "scale", Vector3.ONE, 0.18)


func _bind_signals() -> void:
	_manager = _find_inventory_manager()
	if _manager != null:
		for sig in ["inventory_changed", "equipment_changed"]:
			if _manager.has_signal(sig) and not _manager.is_connected(sig, _on_equipment_changed):
				_manager.connect(sig, _on_equipment_changed)

	var cm := get_tree().root.find_child("CharacterManager", true, false)
	if cm != null and cm.has_signal("character_changed"):
		if not cm.is_connected("character_changed", _on_equipment_changed):
			cm.connect("character_changed", _on_equipment_changed)

	sync_from_player(true)


func _on_equipment_changed(_arg = null) -> void:
	sync_from_player(true)


func _load_character() -> void:
	var packed := load(PLAYER_MODEL_PATH) as PackedScene
	if packed == null:
		push_warning("InventoryCharacterPreview: could not load player model.")
		return

	_character = packed.instantiate() as Node3D
	if _character == null:
		return

	# Same facing and upgraded PBR material as player.tscn's hiker_rigged instance.
	_character.transform.basis = Basis().rotated(Vector3.UP, PI)
	var pbr := load(PLAYER_PBR_MATERIAL) as Material
	if pbr != null:
		for mi in _character.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = pbr
	_rig.add_child(_character)

	_gear_root = Node3D.new()
	_gear_root.name = "EquipmentProps"
	_character.add_child(_gear_root)

	var armature := _character.get_node_or_null("Armature") as Node3D
	if armature != null:
		_armature_transform = armature.transform
	_skeleton = _character.find_child("Skeleton3D", true, false) as Skeleton3D

	var anim_player := _character.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player != null:
		anim_player.stop()


func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.028, 0.065, 1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.44, 0.6, 1)
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.2
	env.glow_hdr_threshold = 1.0
	world_env.environment = env
	add_child(world_env)


func _build_lights() -> void:
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -28, 0)
	key.light_color = Color(1.0, 0.92, 0.8, 1)
	key.light_energy = 2.6
	key.shadow_enabled = true
	add_child(key)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-1.5, 1.5, -1.1)
	rim.light_color = CORAL
	rim.light_energy = 2.6
	rim.omni_range = 6.0
	add_child(rim)

	var fill := OmniLight3D.new()
	fill.position = Vector3(1.6, 0.9, 1.8)
	fill.light_color = BRASS_COLOR
	fill.light_energy = 1.35
	fill.omni_range = 6.0
	add_child(fill)


func _build_plinth() -> void:
	var plinth_mat := _material(PLINTH_COLOR, 0.4, 0.45)
	var brass_mat := _material(BRASS_COLOR, 0.85, 0.3)

	var plinth := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.68
	disc.bottom_radius = 0.76
	disc.height = 0.12
	disc.radial_segments = 48
	plinth.mesh = disc
	plinth.material_override = plinth_mat
	plinth.position = Vector3(0.0, -0.06, 0.0)
	add_child(plinth)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.6
	torus.outer_radius = 0.64
	torus.rings = 8
	torus.ring_segments = 48
	ring.mesh = torus
	ring.material_override = brass_mat
	ring.position = Vector3(0.0, 0.005, 0.0)
	ring.rotation_degrees = Vector3(90, 0, 0)
	add_child(ring)


func _find_live_player() -> Node3D:
	var scene := get_tree().current_scene
	if scene != null:
		var candidate := scene.find_child("Player", true, false) as Node3D
		if candidate != null and candidate.get_node_or_null("hiker_rigged") != null:
			return candidate

	for body in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		var node := body as Node3D
		if node != null and node.get_node_or_null("hiker_rigged") != null:
			return node
	return null


func _find_inventory_manager() -> Node:
	var scene := get_tree().current_scene
	if scene != null:
		var found := scene.find_child("InventoryManager", true, false)
		if found != null:
			return found
	return get_tree().root.find_child("InventoryManager", true, false)


func _compute_signature() -> String:
	var parts: Array = []

	if _live_player != null:
		parts.append("player:" + str(_live_player.get_path()))
		var model := _live_player.get_node_or_null("hiker_rigged")
		if model != null:
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				var mesh_instance := mi as MeshInstance3D
				var mat := mesh_instance.material_override as StandardMaterial3D
				parts.append(
					"mat:" + str(model.get_path_to(mesh_instance))
					+ "=" + (mat.resource_name if mat != null else "none")
					+ ":" + (str(mat.albedo_color) if mat != null else "")
				)
		for child in _live_player.get_children():
			if not (child is Node3D):
				continue
			if child.name in EXCLUDED_PLAYER_CHILDREN:
				continue
			var node3d := child as Node3D
			parts.append("attach:" + str(node3d.name) + ":" + str(node3d.transform))

	var gs := get_node_or_null("/root/GameSettings")
	if gs != null:
		parts.append("colors:" + str(gs.get("body_color")) + str(gs.get("accent_color")) + str(gs.get("visor_color")))
		if gs.has_method("get_skin_color"):
			parts.append("skin:" + str(gs.call("get_skin_color")))

	if _character_manager != null and "current_character" in _character_manager:
		var current = _character_manager.get("current_character")
		if current != null and "id" in current:
			parts.append("char:" + str(current.get("id")))

	if _manager != null:
		if "equipped_items" in _manager:
			var equipped: Dictionary = _manager.get("equipped_items")
			var keys: Array = equipped.keys()
			keys.sort()
			for key in keys:
				var item = equipped[key]
				parts.append("eq:" + str(key) + "=" + (str(item.item_id) if item is ItemResource else "none"))
		if "inventory_slots" in _manager:
			for item in get_equipment_in_inventory():
				parts.append("gear:" + item.item_id + ":" + item.name)

	return "|".join(PackedStringArray(parts))


func _mirror_customization() -> void:
	if _live_player == null or _character == null:
		return

	var live_model := _live_player.get_node_or_null("hiker_rigged")
	if live_model == null:
		return

	var overrides: Dictionary = {}
	for mi in live_model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mi as MeshInstance3D
		if mesh_instance.material_override != null:
			overrides[str(live_model.get_path_to(mesh_instance))] = mesh_instance.material_override

	if overrides.is_empty():
		return

	for mi in _character.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mi as MeshInstance3D
		var rel := str(_character.get_path_to(mesh_instance))
		if overrides.has(rel):
			mesh_instance.material_override = (overrides[rel] as Material).duplicate()


func _mirror_attached_equipment() -> void:
	if _rig == null:
		return

	for child in _rig.get_children():
		if child.get_meta("mirrored_attachment", false):
			child.queue_free()

	if _live_player == null:
		return

	for child in _live_player.get_children():
		if not (child is Node3D):
			continue
		if child.name in EXCLUDED_PLAYER_CHILDREN:
			continue
		var node3d := child as Node3D
		if node3d.find_children("*", "MeshInstance3D", true, false).is_empty():
			continue
		var copy := node3d.duplicate(true) as Node3D
		if copy == null:
			continue
		copy.set_meta("mirrored_attachment", true)
		copy.transform = node3d.transform
		_rig.add_child(copy)


func get_equipment_in_inventory() -> Array[ItemResource]:
	var result: Array[ItemResource] = []
	if _manager == null or not "inventory_slots" in _manager:
		return result

	var seen: Dictionary = {}
	for slot in _manager.inventory_slots:
		var item = slot.get("item", null)
		if not (item is ItemResource) or int(slot.get("quantity", 0)) <= 0:
			continue
		if seen.has(item):
			continue
		if _is_equipment(item):
			seen[item] = true
			result.append(item)
	return result


func _is_equipment(item: ItemResource) -> bool:
	if item.category in EQUIPMENT_CATEGORIES:
		return true
	var label := item.name.to_lower()
	for token in ["pickaxe", "axe", "torch", "bag", "pack", "weapon", "knife", "sword"]:
		if label.contains(token):
			return true
	return false


func _rebuild_gear_props() -> void:
	if _gear_root == null:
		return

	for child in _gear_root.get_children():
		child.queue_free()

	var gear: Array[ItemResource] = []
	if _manager != null and "equipped_items" in _manager:
		var equipped: Dictionary = _manager.get("equipped_items")
		for item in equipped.values():
			if item is ItemResource:
				gear.append(item)
	for item in get_equipment_in_inventory():
		if not gear.has(item):
			gear.append(item)

	if gear.is_empty():
		return

	# Prefer a held tool, then a carried pack.
	var held: ItemResource = null
	var pack: ItemResource = null
	for item in gear:
		var label := item.name.to_lower()
		if label.contains("bag") or label.contains("pack"):
			if pack == null:
				pack = item
		elif held == null:
			held = item

	if held != null:
		var hand_mount := _bone_mount("RightHand")
		_gear_root.add_child(hand_mount)
		hand_mount.add_child(_build_tool_prop(held))

	if pack != null:
		var back_mount := _bone_mount("Spine")
		_gear_root.add_child(back_mount)
		var pack_mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.32, 0.38, 0.16)
		pack_mesh.mesh = box
		pack_mesh.material_override = _material(Color(0.16, 0.11, 0.2, 1), 0.1, 0.75)
		pack_mesh.position = Vector3(0.0, 0.02, 0.22)
		back_mount.add_child(pack_mesh)


func _bone_mount(bone_name: String) -> Node3D:
	var mount := Node3D.new()
	mount.name = bone_name + "Mount"
	if _skeleton != null:
		var idx := _skeleton.find_bone(bone_name)
		if idx >= 0:
			# Bone poses are in skeleton (cm) space; the Armature transform scales to metres.
			mount.transform = _armature_transform * _skeleton.get_bone_global_pose(idx)
			return mount
	mount.position = Vector3(-0.3, 1.0, 0.1)
	return mount


## Procedural 3D gear meshes (no item icon textures are used in this preview).
func _build_tool_prop(item: ItemResource) -> Node3D:
	var prop := Node3D.new()
	prop.name = "Tool_" + item.item_id
	var label := item.name.to_lower()

	var shaft := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.018
	cylinder.bottom_radius = 0.022
	cylinder.height = 0.56
	shaft.mesh = cylinder
	shaft.material_override = _material(WOOD, 0.05, 0.8)
	shaft.position = Vector3(0, -0.22, 0)
	prop.add_child(shaft)

	if label.contains("torch"):
		var ember := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.055
		sphere.height = 0.1
		ember.mesh = sphere
		var ember_mat := _material(EMBER, 0.0, 0.4)
		ember_mat.emission_enabled = true
		ember_mat.emission = EMBER
		ember_mat.emission_energy_multiplier = 2.2
		ember.material_override = ember_mat
		ember.position = Vector3(0, -0.48, 0)
		prop.add_child(ember)

		var flame := OmniLight3D.new()
		flame.light_color = EMBER
		flame.light_energy = 0.9
		flame.omni_range = 1.4
		flame.position = Vector3(0, -0.5, 0)
		prop.add_child(flame)
	elif label.contains("pickaxe"):
		var head := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(0.3, 0.045, 0.045)
		head.mesh = bar
		head.material_override = _material(STONE, 0.2, 0.7)
		head.position = Vector3(0, -0.47, 0)
		head.rotation_degrees = Vector3(0, 0, 12)
		prop.add_child(head)
	elif label.contains("axe"):
		var blade := MeshInstance3D.new()
		var plate := BoxMesh.new()
		plate.size = Vector3(0.16, 0.14, 0.03)
		blade.mesh = plate
		blade.material_override = _material(METAL, 0.7, 0.35)
		blade.position = Vector3(0.07, -0.45, 0)
		blade.rotation_degrees = Vector3(0, 0, -15)
		prop.add_child(blade)
	else:
		var cap := MeshInstance3D.new()
		var tip := BoxMesh.new()
		tip.size = Vector3(0.08, 0.1, 0.08)
		cap.mesh = tip
		cap.material_override = _material(BRASS_COLOR, 0.75, 0.35)
		cap.position = Vector3(0, -0.47, 0)
		prop.add_child(cap)

	return prop


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	return mat
