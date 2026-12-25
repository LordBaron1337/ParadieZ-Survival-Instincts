extends StaticBody3D
class_name ResourceNode

## A gatherable world resource (tree, rock or bush).
## The player interacts with it to receive items from an InventoryManager.

signal gathered(node: ResourceNode, item: ItemResource, quantity: int)
signal depleted(node: ResourceNode)

@export var display_name: String = "Resource"
@export var item: ItemResource
@export var min_quantity: int = 1
@export var max_quantity: int = 2
@export var max_uses: int = 3
@export var respawn_time: float = 60.0
@export_enum("Tree", "Rock", "Bush") var visual_kind: int = 0
@export var required_tool: ItemResource
@export var required_tool_category: String = ""

var uses_left: int = 0

var _visual: Node3D
var _collider: CollisionShape3D
var _respawn_timer: Timer


func _ready() -> void:
	add_to_group("resource_nodes")
	uses_left = max_uses
	_build_visual()

	_respawn_timer = Timer.new()
	_respawn_timer.one_shot = true
	_respawn_timer.timeout.connect(_respawn)
	add_child(_respawn_timer)


func get_interaction_text() -> String:
	return "Gather " + display_name


## Called by the player. Returns { "ok": bool, "message": String }.
func interact(player: Node) -> Dictionary:
	if uses_left <= 0:
		return {"ok": false, "message": "%s is empty." % display_name}

	if item == null:
		return {"ok": false, "message": "%s cannot be gathered." % display_name}

	var manager := _find_inventory_manager(player)
	if manager == null:
		return {"ok": false, "message": "No inventory available."}

	if not _has_required_tool(manager):
		var tool_name := required_tool.name if required_tool != null else required_tool_category
		_play_sfx("deny", 0.95, 1.05, -9.0)
		return {"ok": false, "message": "Needs a %s." % tool_name}

	var low := maxi(min_quantity, 1)
	var high := maxi(max_quantity, low)
	var quantity := randi_range(low, high)
	var added: int = int(manager.call("add_item", item, quantity))
	if added <= 0:
		_play_sfx("deny", 0.95, 1.05, -9.0)
		return {"ok": false, "message": "Inventory is full."}

	uses_left -= 1
	if uses_left <= 0:
		_deplete()
	_broadcast_uses_left()

	_play_sfx_at(_gather_sfx_name(), global_position)
	_play_sfx("gather", 0.98, 1.02, -7.0)
	gathered.emit(self, item, added)
	return {"ok": true, "message": "+%d %s" % [added, item.name]}


func _gather_sfx_name() -> String:
	match visual_kind:
		1:
			return "hit_rock"
		2:
			return "rustle_bush"
		_:
			return "chop_wood"


func _play_sfx(sfx_name: String, pitch_min: float = 1.0, pitch_max: float = 1.0, volume_db: float = 0.0) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_sfx", sfx_name, pitch_min, pitch_max, volume_db)


func _play_sfx_at(sfx_name: String, world_position: Vector3, volume_db: float = 0.0) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_sfx_at", sfx_name, world_position, 0.92, 1.08, volume_db)


func _broadcast_uses_left() -> void:
	var network := get_node_or_null("/root/NetworkManager")
	if network == null or not network.get("online"):
		return
	_net_set_uses_left.rpc(uses_left)


@rpc("any_peer", "call_remote", "reliable")
func _net_set_uses_left(new_uses: int) -> void:
	if new_uses < uses_left:
		_play_sfx_at(_gather_sfx_name(), global_position)
	_apply_uses_left(new_uses)


func _apply_uses_left(new_uses: int) -> void:
	if new_uses == uses_left:
		return
	uses_left = new_uses
	var active := uses_left > 0
	if _visual != null:
		_visual.visible = active
	if _collider != null:
		_collider.set_deferred("disabled", not active)
	if not active and respawn_time > 0.0 and _respawn_timer != null and _respawn_timer.is_stopped():
		_respawn_timer.start(respawn_time)


func _has_required_tool(manager: Node) -> bool:
	if required_tool == null and required_tool_category.is_empty():
		return true

	var slots = manager.get("inventory_slots")
	if slots == null:
		return false

	for slot in slots:
		var held = slot.get("item", null)
		if held == null:
			continue
		if required_tool != null and held == required_tool:
			return true
		if not required_tool_category.is_empty() and held.category == required_tool_category:
			return true
	return false


func _find_inventory_manager(player: Node) -> Node:
	if player != null and player.get_parent() != null:
		var sibling := player.get_parent().get_node_or_null("InventoryManager")
		if sibling != null:
			return sibling

	var scene := get_tree().current_scene
	if scene != null:
		var found := scene.find_child("InventoryManager", true, false)
		if found != null:
			return found

	return get_tree().root.find_child("InventoryManager", true, false)


func _deplete() -> void:
	uses_left = 0
	if _visual != null:
		_visual.visible = false
	if _collider != null:
		_collider.set_deferred("disabled", true)
	depleted.emit(self)
	if respawn_time > 0.0 and _respawn_timer != null:
		_respawn_timer.start(respawn_time)


func _respawn() -> void:
	if not is_inside_tree():
		return
	uses_left = max_uses
	if _visual != null:
		_visual.visible = true
	if _collider != null:
		_collider.set_deferred("disabled", false)
	_broadcast_uses_left()


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	_collider = CollisionShape3D.new()
	_collider.name = "CollisionShape3D"
	add_child(_collider)

	match visual_kind:
		1:
			_build_rock()
		2:
			_build_bush()
		_:
			_build_tree()


func _build_tree() -> void:
	var trunk_mat := _make_material(Color(0.30, 0.20, 0.12))
	var leaf_mat := _make_material(Color(0.16, 0.34, 0.14))

	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 2.8
	trunk_mesh.radial_segments = 10
	trunk_mesh.rings = 3
	trunk.mesh = trunk_mesh
	trunk.material_override = trunk_mat
	trunk.position = Vector3(0.0, 1.4, 0.0)
	_visual.add_child(trunk)

	var crown_offsets := [
		Vector3(0.0, 3.4, 0.0),
		Vector3(0.35, 2.9, 0.15),
		Vector3(-0.3, 3.0, -0.2),
	]
	var crown_scales := [1.45, 1.05, 0.95]
	for i in crown_offsets.size():
		var crown := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.9
		sphere.height = 1.8
		sphere.radial_segments = 10
		sphere.rings = 5
		crown.mesh = sphere
		crown.material_override = leaf_mat
		crown.position = crown_offsets[i]
		crown.scale = Vector3.ONE * float(crown_scales[i])
		_visual.add_child(crown)

	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 3.2
	_collider.shape = shape
	_collider.position = Vector3(0.0, 1.6, 0.0)


func _build_rock() -> void:
	var rock_mat := _make_material(Color(0.46, 0.45, 0.44))

	var rock := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.7
	sphere.height = 1.2
	sphere.radial_segments = 8
	sphere.rings = 4
	rock.mesh = sphere
	rock.material_override = rock_mat
	rock.position = Vector3(0.0, 0.4, 0.0)
	rock.scale = Vector3(1.2, 0.8, 1.0)
	rock.rotation_degrees = Vector3(0.0, 25.0, 0.0)
	_visual.add_child(rock)

	var shape := SphereShape3D.new()
	shape.radius = 0.65
	_collider.shape = shape
	_collider.position = Vector3(0.0, 0.4, 0.0)


func _build_bush() -> void:
	var bush_mat := _make_material(Color(0.20, 0.38, 0.16))

	for offset in [Vector3(0.0, 0.45, 0.0), Vector3(0.38, 0.35, 0.1), Vector3(-0.32, 0.34, -0.15)]:
		var leaf := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.55
		sphere.height = 1.0
		sphere.radial_segments = 8
		sphere.rings = 4
		leaf.mesh = sphere
		leaf.material_override = bush_mat
		leaf.position = offset
		leaf.scale = Vector3(1.15, 0.85, 1.15)
		_visual.add_child(leaf)

	var shape := SphereShape3D.new()
	shape.radius = 0.55
	_collider.shape = shape
	_collider.position = Vector3(0.0, 0.45, 0.0)


func _make_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	mat.metallic = 0.0
	return mat
