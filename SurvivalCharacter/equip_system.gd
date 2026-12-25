extends Node3D
class_name SurvivalEquipSystem
## Equip system for SurvivalCharacter items.
##
## Reads InventoryManager.equipped_items and shows the matching item scene on the
## skeleton. Every mesh part is attached to the bone named in its metadata
## (metadata/attach_bone) or to the item root metadata (metadata/attach_bones).
## Mounts follow the bone rotation, so armor stays on the limb in every animation.
## Offsets are in character space: +X = character left, +Y = up, +Z = front.
##
## The inventory preview uses the same class with manage_slot_count = false.
## Also sets the inventory slot count from the equipped backpack.

## Slots without a backpack.
@export var base_slot_count: int = 20
## Set to false when the node is a mirror (inventory preview) and must not resize the inventory.
@export var manage_slot_count: bool = true

var _manager: Node = null
var _skeleton: Skeleton3D = null
var _mounts: Array = []  # [{ "node": Node3D, "bone": int, "offset": Vector3, "rot": Basis }]
var _connected_manager: Node = null


func _ready() -> void:
	_manager = get_tree().root.find_child("InventoryManager", true, false)
	_resolve_skeleton()
	_connect_manager()
	call_deferred("refresh")


## Use this node as a mirror in another scene (for example the inventory preview).
func setup(skeleton: Skeleton3D, manager: Node) -> void:
	_skeleton = skeleton
	_manager = manager
	_connect_manager()
	refresh()


func _resolve_skeleton() -> void:
	var player := get_parent()
	if player == null:
		return
	var model := player.get_node_or_null("hiker_rigged")
	if model != null:
		_skeleton = model.get_node_or_null("Armature/Skeleton3D") as Skeleton3D


func _connect_manager() -> void:
	if _manager == null or _manager == _connected_manager:
		return
	if _manager.has_signal("equipment_changed"):
		if not _manager.is_connected("equipment_changed", _on_equipment_changed):
			_manager.connect("equipment_changed", _on_equipment_changed)
	_connected_manager = _manager


func _on_equipment_changed() -> void:
	refresh()


## Equip an item by its equip_slot. Returns false if the item cannot be equipped.
func equip_item(item: ItemResource) -> bool:
	if item == null or _manager == null:
		return false
	if not ("equip_slot" in item) or String(item.get("equip_slot")).is_empty():
		return false
	_manager.call("set_equipped_item", String(item.get("equip_slot")), item)
	return true


func unequip_slot(slot: String) -> void:
	if _manager != null:
		_manager.call("set_equipped_item", slot, null)


## Rebuild all mounts from InventoryManager.equipped_items.
func refresh() -> void:
	# Detach first so the new mounts can reuse the part names in the same frame.
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_mounts.clear()

	if _manager == null:
		_manager = get_tree().root.find_child("InventoryManager", true, false)
	if _connected_manager != _manager:
		_connect_manager()
	if _skeleton == null or not is_instance_valid(_skeleton):
		_resolve_skeleton()

	if _manager != null:
		var equipped: Dictionary = _manager.get("equipped_items")
		for slot in equipped.keys():
			var item = equipped[slot]
			if item is ItemResource:
				_add_item_mounts(item, String(slot))
		if manage_slot_count:
			_update_slot_count(equipped)
	_update_mount_transforms()


func _add_item_mounts(item: ItemResource, slot_key: String = "") -> void:
	if _skeleton == null:
		return
	var scene_path := ""
	if "model_scene" in item:
		scene_path = String(item.get("model_scene"))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		return
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return
	var proto := packed.instantiate() as Node3D
	if proto == null:
		return

	# Part based items: every MeshInstance3D child carries metadata/attach_bone.
	var mesh_parts := proto.find_children("*", "MeshInstance3D", true, false)
	var part_based := false
	for part in mesh_parts:
		if part.has_meta("attach_bone"):
			part_based = true
			break

	if part_based:
		for part in mesh_parts:
			var mesh_node := part as MeshInstance3D
			if not mesh_node.has_meta("attach_bone"):
				continue
			var bone_idx := _skeleton.find_bone(String(mesh_node.get_meta("attach_bone")))
			if bone_idx < 0:
				continue
			mesh_node.get_parent().remove_child(mesh_node)
			mesh_node.owner = null
			mesh_node.transform = Transform3D.IDENTITY
			add_child(mesh_node)
			_mounts.append({
				"node": mesh_node,
				"bone": bone_idx,
				"offset": mesh_node.get_meta("attach_offset", Vector3.ZERO) as Vector3,
				"rot": Basis.from_euler((mesh_node.get_meta("attach_rotation_deg", Vector3.ZERO) as Vector3) * (PI / 180.0)),
			})
		proto.queue_free()
		return

	# Whole scene on one or more bones (root metadata).
	var bones := String(proto.get_meta("attach_bones", "Spine")).split(",")
	var offset: Vector3 = proto.get_meta("attach_offset", Vector3.ZERO)
	var rot_deg: Vector3 = proto.get_meta("attach_rotation_deg", Vector3.ZERO)
	var rot := Basis.from_euler(rot_deg * (PI / 180.0))

	var first := true
	for bone_name in bones:
		var mount_bone := bone_name.strip_edges()
		# Secondary weapon slot: mirror a right-hand mount onto the left hand.
		if slot_key == "left_hand" and mount_bone == "RightHand":
			mount_bone = "LeftHand"
		var idx := _skeleton.find_bone(mount_bone)
		if idx < 0:
			continue
		var node: Node3D = proto
		if not first:
			node = proto.duplicate() as Node3D
		first = false
		add_child(node)
		_mounts.append({"node": node, "bone": idx, "offset": offset, "rot": rot})
	if first:
		# No bone matched: nothing was mounted.
		proto.queue_free()


func _process(_delta: float) -> void:
	if _mounts.is_empty():
		return
	_update_mount_transforms()


func _update_mount_transforms() -> void:
	if _skeleton == null or not is_instance_valid(_skeleton):
		return
	var skel_xf := _skeleton.global_transform
	# Body orientation only: item offsets stay predictable in character space.
	var body_basis := skel_xf.basis.orthonormalized()
	var rest_cache := {}
	var delta_cache := {}
	for m in _mounts:
		var node: Node3D = m["node"]
		if not is_instance_valid(node):
			continue
		var idx := int(m["bone"])
		if not delta_cache.has(idx):
			# Rotation the bone made since its rest pose: the mount follows it.
			var rest_world := skel_xf * _skeleton.get_bone_global_rest(idx)
			rest_cache[idx] = rest_world.basis.orthonormalized()
			var cur_world := skel_xf * _skeleton.get_bone_global_pose(idx)
			delta_cache[idx] = cur_world.basis.orthonormalized() * (rest_cache[idx] as Basis).inverse()
		var delta: Basis = delta_cache[idx]
		var cur_bone_world := skel_xf * _skeleton.get_bone_global_pose(idx)
		var origin := cur_bone_world.origin + delta * (body_basis * (m["offset"] as Vector3))
		var basis := delta * body_basis * (m["rot"] as Basis)
		node.global_transform = Transform3D(basis.orthonormalized(), origin)


func _update_slot_count(equipped: Dictionary) -> void:
	if _manager == null or not _manager.has_method("set_slot_count"):
		return
	var total := base_slot_count
	var back_total := 0
	var extra := 0
	for item in equipped.values():
		if not (item is ItemResource) or not ("storage_space" in item):
			continue
		var storage := int(item.get("storage_space"))
		if storage <= 0:
			continue
		if "equip_slot" in item and String(item.get("equip_slot")) == "back":
			back_total = maxi(back_total, storage)
		else:
			extra += storage
	if back_total > 0:
		total = back_total
	total += extra
	_manager.call("set_slot_count", total)
