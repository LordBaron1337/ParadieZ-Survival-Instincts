extends Node
class_name DistantRenderEngine

## Runtime distant-rendering manager.
##
## Keeps far-away objects visible without a large frame cost by combining:
##   * distance-based LOD bias and visibility ranges,
##   * cached impostor billboards for small solid meshes,
##   * occlusion-culling participation,
##   * chunked target refresh so the main thread is not blocked.
##
## MultiMesh scatter chunks are intentionally left to their own LOD/visibility
## ranges (Proton Scatter) - touching thousands of chunks here was the main
## source of frame hitches.

@export var enabled: bool = true
@export var near_distance: float = 45.0
@export var lod_distance: float = 90.0
@export var impostor_distance: float = 220.0
@export var cull_distance: float = 1500.0
@export var update_interval: float = 4.0
@export var enable_occlusion: bool = true
@export var enable_impostors: bool = false
@export var impostor_resolution: int = 96
@export var targets_per_frame: int = 2048
@export var manage_multimesh: bool = false
@export var impostor_max_extent: float = 30.0
@export var auto_cull_from_map: bool = true

var _camera: Camera3D = null
var _targets: Array = []
var _collect_timer: float = 0.0
var _update_index: int = 0
var _impostor_cache: Dictionary = {}   # original Mesh -> impostor Mesh
var _baking: Dictionary = {}            # Mesh -> bool (queued or baking)
var _bake_queue: Array = []             # Mesh queue
var _active_bake: bool = false
var _orig_mesh: Dictionary = {}         # node instance id -> original Mesh
var _orig_vis_end: Dictionary = {}      # node instance id -> original visibility_range_end
var _mode: Dictionary = {}              # node instance id -> 0 near, 1 lod, 2 impostor
var _impostor_eligible: Dictionary = {} # node instance id -> bool


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if auto_cull_from_map:
		_apply_map_cull_distance()
	_collect_targets()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not enabled:
		return

	# Refresh the target list occasionally so late-built scatter is picked up.
	_collect_timer += delta
	if _collect_timer >= update_interval or _targets.is_empty():
		_collect_timer = 0.0
		_collect_targets()
		_update_index = 0

	_camera = _find_camera()
	if _camera == null:
		return

	_process_bake_queue()

	var n := _targets.size()
	if n == 0:
		return
	var processed := 0
	while processed < targets_per_frame and processed < n:
		var idx := _update_index % n
		var t = _targets[idx]
		if is_instance_valid(t):
			_update_target(t)
		_update_index += 1
		processed += 1


func _find_camera() -> Camera3D:
	var viewport := get_viewport()
	if viewport != null:
		var c := viewport.get_camera_3d()
		if c != null:
			return c
	var root := get_tree().current_scene
	if root == null:
		root = get_parent()
	if root != null:
		return _find_camera_recursive(root)
	return null


func _find_camera_recursive(node: Node) -> Camera3D:
	if node == self or node.has_meta("_distant_render_internal"):
		return null
	if node is Camera3D:
		return node as Camera3D
	for c in node.get_children():
		var r := _find_camera_recursive(c)
		if r != null:
			return r
	return null


func _apply_map_cull_distance() -> void:
	var path := "res://World/Data/world.json"
	if not FileAccess.file_exists(path):
		return
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (meta is Dictionary):
		return
	var world_size := float((meta as Dictionary).get("world_size", 4096))
	# Cover from the map centre to a corner, so the whole map can be seen.
	cull_distance = world_size * 0.5 * 1.414 + 100.0


func _collect_targets() -> void:
	_targets.clear()
	var root := get_tree().current_scene
	if root == null:
		root = get_parent()
	if root == null:
		return
	_gather(root)


func _gather(node: Node) -> void:
	if node == self:
		return
	if node.has_meta("_distant_render_internal"):
		return
	if node is MeshInstance3D:
		if _should_manage_mesh(node as MeshInstance3D):
			_targets.append(node)
			if node is GeometryInstance3D:
				(node as GeometryInstance3D).ignore_occlusion_culling = not enable_occlusion
	elif node is MultiMeshInstance3D and manage_multimesh:
		_targets.append(node)
		if node is GeometryInstance3D:
			(node as GeometryInstance3D).ignore_occlusion_culling = not enable_occlusion
	for c in node.get_children():
		_gather(c)


func _should_manage_mesh(mi: MeshInstance3D) -> bool:
	if mi.mesh == null:
		return false
	var lname := mi.name.to_lower()
	for w in ["sea", "lake", "pond", "water", "river", "ocean", "terrain", "sky"]:
		if lname.contains(w):
			return false
	# Skip animated/transparent materials.
	var mat := mi.material_override
	if mat == null and mi.mesh.get_surface_count() > 0:
		mat = mi.mesh.surface_get_material(0)
	if mat is ShaderMaterial:
		return false
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
	return true


func _update_target(node: Node3D) -> void:
	var dist := _camera.global_position.distance_to(node.global_position)

	if dist > cull_distance:
		node.visible = false
		return
	node.visible = true

	var id := node.get_instance_id()
	var current_mode: int = int(_mode.get(id, 0))
	var can_imp: bool = _eligible_for_impostor(node)
	var new_mode := _decide_mode(current_mode, dist, enable_impostors and can_imp)
	_mode[id] = new_mode

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if new_mode == 2:
			mi.lod_bias = 1.0
			_apply_impostor(mi)
		elif new_mode == 1:
			mi.lod_bias = 0.5
			_restore_mesh(mi)
		else:
			mi.lod_bias = 1.0
			_restore_mesh(mi)
	elif node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		if new_mode == 2:
			mmi.lod_bias = 1.0
			_apply_impostor(mmi)
		elif new_mode == 1:
			mmi.lod_bias = 0.6
			_restore_mesh(mmi)
		else:
			mmi.lod_bias = 1.0
			_restore_mesh(mmi)


func _eligible_for_impostor(node: Node3D) -> bool:
	var id := node.get_instance_id()
	if _impostor_eligible.has(id):
		return bool(_impostor_eligible[id])
	# Auto-generated mesh pieces are too numerous to bake individually.
	if String(node.name).begins_with("@"):
		_impostor_eligible[id] = false
		return false
	var mesh := _get_mesh(node)
	var ok := true
	if mesh == null:
		ok = false
	else:
		var aabb := mesh.get_aabb()
		var max_dim := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		if max_dim <= 0.0 or max_dim > impostor_max_extent:
			ok = false
		# skip animated/transparent materials
		var mat := _get_material(node)
		if mat is ShaderMaterial:
			ok = false
		elif mat is StandardMaterial3D:
			if (mat as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				ok = false
	_impostor_eligible[id] = ok
	return ok


func _get_material(node: GeometryInstance3D) -> Material:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override != null:
			return mi.material_override
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			return mi.mesh.surface_get_material(0)
	elif node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		if mmi.material_override != null:
			return mmi.material_override
		if mmi.multimesh != null and mmi.multimesh.mesh != null and mmi.multimesh.mesh.get_surface_count() > 0:
			return mmi.multimesh.mesh.surface_get_material(0)
	return null


func _get_mesh(node: GeometryInstance3D) -> Mesh:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).mesh
	if node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		if mmi.multimesh != null:
			return mmi.multimesh.mesh
	return null


func _set_mesh(node: GeometryInstance3D, m: Mesh) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).mesh = m
	elif node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		if mmi.multimesh != null:
			mmi.multimesh.mesh = m


func _apply_impostor(node: GeometryInstance3D) -> void:
	var id := node.get_instance_id()
	if not _orig_mesh.has(id):
		_orig_mesh[id] = _get_mesh(node)
	if not _orig_vis_end.has(id):
		_orig_vis_end[id] = node.visibility_range_end

	var original: Mesh = _orig_mesh[id]
	if original == null:
		return

	if not _impostor_cache.has(original):
		if not _baking.has(original):
			_baking[original] = true
			_bake_queue.append(original)
		return

	var cached: Mesh = _impostor_cache[original]
	if _get_mesh(node) != cached:
		_set_mesh(node, cached)

	var orig_end: float = _orig_vis_end[id]
	if orig_end == 0.0:
		return
	if node.visibility_range_end < cull_distance:
		node.visibility_range_end = cull_distance


func _restore_mesh(node: GeometryInstance3D) -> void:
	var id := node.get_instance_id()
	if _orig_mesh.has(id):
		var original: Mesh = _orig_mesh[id]
		if original != null and _get_mesh(node) != original:
			_set_mesh(node, original)
	if _orig_vis_end.has(id):
		var orig_end: float = _orig_vis_end[id]
		if node.visibility_range_end != orig_end:
			node.visibility_range_end = orig_end


func _decide_mode(current_mode: int, dist: float, impostors_enabled: bool) -> int:
	const HYST := 15.0
	if not impostors_enabled:
		if dist >= lod_distance:
			return 1
		return 0
	if current_mode == 2:
		if dist < impostor_distance - HYST:
			if dist >= lod_distance + 5.0:
				return 1
			return 0
		return 2
	if current_mode == 1:
		if dist >= impostor_distance + HYST:
			return 2
		if dist < lod_distance - HYST:
			return 0
		return 1
	# current_mode == 0
	if dist >= impostor_distance + HYST:
		return 2
	if dist >= lod_distance + 5.0:
		return 1
	return 0


func _process_bake_queue() -> void:
	if _active_bake:
		return
	while not _bake_queue.is_empty():
		var original: Mesh = _bake_queue.pop_front()
		if original == null or _impostor_cache.has(original):
			_baking.erase(original)
			continue
		_active_bake = true
		_run_bake(original)
		return


func _run_bake(original: Mesh) -> void:
	if original == null or _impostor_cache.has(original):
		_baking.erase(original)
		_active_bake = false
		return

	var vp := SubViewport.new()
	vp.set_meta("_distant_render_internal", true)
	vp.size = Vector2i(impostor_resolution, impostor_resolution)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)

	var cam := Camera3D.new()
	cam.set_meta("_distant_render_internal", true)
	vp.add_child(cam)
	cam.position = Vector3(0.0, 0.0, 4.0)
	cam.look_at(Vector3.ZERO, Vector3.UP)

	var aabb := original.get_aabb()
	var center := aabb.position + aabb.size * 0.5
	var max_dim := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	var scale := 1.0
	if max_dim > 0.0:
		scale = 2.0 / max_dim

	var inst := MeshInstance3D.new()
	inst.set_meta("_distant_render_internal", true)
	inst.mesh = original
	inst.position = -center * scale
	inst.scale = Vector3.ONE * scale
	vp.add_child(inst)

	await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var img := vp.get_texture().get_image()
	var tex := ImageTexture.create_from_image(img)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	# Alpha scissor writes depth so distant impostors are occluded by closer geometry.
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var quad := QuadMesh.new()
	quad.size = Vector2(max_dim, max_dim)
	quad.material = mat

	_impostor_cache[original] = quad
	_baking.erase(original)
	_active_bake = false

	if is_instance_valid(vp):
		vp.queue_free()
