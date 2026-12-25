extends Node3D
class_name SurvivalEquipSystem
## Equip system for SurvivalCharacter items.
##
## Reads InventoryManager.equipped_items and shows the matching item scene on the
## skeleton bone named in the scene metadata (metadata/attach_bones). Also sets the
## inventory slot count from the equipped backpack.

## Slots without a backpack.
@export var base_slot_count: int = 20

var _manager: Node = null
var _skeleton: Skeleton3D = null
var _mounts: Array = []  # [{ "node": Node3D, "bone": int, "local": Transform3D }]


func _ready() -> void:
	_manager = get_tree().root.find_child("InventoryManager", true, false)
	var model := get_parent().get_node_or_null("hiker_rigged")
	if model != null:
		_skeleton = model.get_node_or_null("Armature/Skeleton3D") as Skeleton3D
	if _manager != null and _manager.has_signal("equipment_changed"):
		_manager.connect("equipment_changed", _on_equipment_changed)
	call_deferred("_refresh")


func _on_equipment_changed() -> void:
	_refresh()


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


func _refresh() -> void:
	for child in get_children():
		child.queue_free()
	_mounts.clear()

	if _manager == null:
		_manager = get_tree().root.find_child("InventoryManager", true, false)
	if _skeleton == null:
		var model := get_parent().get_node_or_null("hiker_rigged")
		if model != null:
			_skeleton = model.get_node_or_null("Armature/Skeleton3D") as Skeleton3D

	if _manager != null:
		var equipped: Dictionary = _manager.get("equipped_items")
		for slot in equipped.keys():
			var item = equipped[slot]
			if item is ItemResource:
				_add_item_mounts(item)
		_update_slot_count(equipped)
	_update_mount_transforms()


func _add_item_mounts(item: ItemResource) -> void:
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

	var bones := String(proto.get_meta("attach_bones", "Spine")).split(",")
	var offset: Vector3 = proto.get_meta("attach_offset", Vector3.ZERO)
	var rot_deg: Vector3 = proto.get_meta("attach_rotation_deg", Vector3.ZERO)
	var local := Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), offset)

	for bone_name in bones:
		var idx := _skeleton.find_bone(bone_name.strip_edges())
		if idx < 0:
			continue
		var node: Node3D = proto
		if bones.size() > 1:
			node = proto.duplicate() as Node3D
		add_child(node)
		_mounts.append({"node": node, "bone": idx, "local": local})
	if bones.size() > 1:
		proto.queue_free()


func _process(_delta: float) -> void:
	_update_mount_transforms()


func _update_mount_transforms() -> void:
	if _skeleton == null:
		return
	var skel_xf := _skeleton.global_transform
	# Body orientation only: item offsets stay predictable in player space.
	var body_basis := skel_xf.basis.orthonormalized()
	for m in _mounts:
		var node: Node3D = m["node"]
		if not is_instance_valid(node):
			continue
		var bone_global := skel_xf * _skeleton.get_bone_global_pose(int(m["bone"]))
		var mount_xf := Transform3D(body_basis, bone_global.origin)
		node.global_transform = mount_xf * (m["local"] as Transform3D)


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
