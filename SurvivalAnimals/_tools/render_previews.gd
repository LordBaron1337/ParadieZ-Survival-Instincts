extends SceneTree
## Renders preview images (3 static views), animation frame strips and 512x512 icons
## for every prefab in SurvivalAnimals/<Biome>/Prefabs/.
## Run (windowed, not headless):
##   godot --path . -s res://SurvivalAnimals/_tools/render_previews.gd -- [deer fox ...]
## Writes frames to res://_tmp_animals/frames/ and images to res://SurvivalAnimals/Previews/ and Icons/.

const ROOT := "res://SurvivalAnimals"
const BIOMES := ["Forest", "Meadow", "Mountains", "Snow", "Red_Canyon", "Swamp", "Water"]
const FRAMES := 4
const VIEW_FOV := 30.0
const ICON_FOV := 26.0
const WIN := Vector2i(960, 540)

var cam: Camera3D
var cur: Node3D = null


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_tmp_animals/frames"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT + "/Previews"))
	DisplayServer.window_set_size(WIN)
	await process_frame
	await process_frame
	_setup_stage()
	for e in _entries():
		var kind: String = e["kind"]
		if not args.is_empty() and not args.has(kind):
			continue
		await _process_animal(kind, e["biome"], e["prefab"])
	quit()


func _entries() -> Array:
	var out: Array = []
	for biome in BIOMES:
		var dir := "%s/%s/Prefabs" % [ROOT, biome]
		var d := DirAccess.open(dir)
		if d == null:
			continue
		var files := d.get_files()
		files.sort()
		for f in files:
			if f.ends_with(".tscn"):
				out.append({"kind": f.get_basename(), "biome": biome, "prefab": "%s/%s" % [dir, f]})
	return out


func _body_aabb(prefab: String) -> AABB:
	var p: PackedScene = load(prefab)
	var inst := p.instantiate() as Node3D
	root.add_child(inst)
	var bb := AABB()
	var has := false
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var ab := m.get_aabb()
		bb = ab if not has else bb.merge(ab)
		has = true
	inst.queue_free()
	if not has:
		return AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1, 1))
	return bb


func _cfg(aabb: AABB, icon: bool) -> Dictionary:
	var c := aabb.get_center()
	var s := aabb.size
	var big := maxf(maxf(s.y, s.z), s.x)
	if icon:
		return {
			"target": c,
			"yaw": 36.0,
			"pitch": clampf(22.0 - big * 6.0, 6.0, 24.0),
			"dist": maxf(big * 2.1, 1.0),
			"fov": ICON_FOV,
		}
	return {
		"target": c,
		"dist": maxf(maxf(s.y * 2.0, s.z * 1.55), 1.1),
		"fov": VIEW_FOV,
	}


func _setup_stage() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.38, 0.44, 0.63)
	sm.sky_horizon_color = Color(0.90, 0.73, 0.64)
	sm.sky_curve = 0.12
	sm.ground_bottom_color = Color(0.24, 0.21, 0.17)
	sm.ground_horizon_color = Color(0.80, 0.62, 0.52)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.52, 0.45)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.85, 0.73)
	sun.light_energy = 1.6
	sun.rotation_degrees = Vector3(-24, -55, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.60, 0.68, 0.92)
	fill.light_energy = 0.45
	fill.rotation_degrees = Vector3(-35, 130, 0)
	root.add_child(fill)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.38, 0.24)
	gm.roughness = 0.95
	ground.material_override = gm
	root.add_child(ground)
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 400.0
	root.add_child(cam)
	cam.current = true


func _place_cam(target: Vector3, yaw_deg: float, pitch_deg: float, dist: float, fov: float) -> void:
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * dist
	cam.fov = fov
	cam.look_at_from_position(target + off, target, Vector3.UP)


func _pose(ap: AnimationPlayer, sk: Skeleton3D, anim_name: String, t: float) -> void:
	if ap == null or sk == null:
		return
	sk.reset_bone_poses()
	if ap.has_animation(anim_name):
		ap.play(anim_name)
		ap.seek(t, true)
		ap.pause()


func _capture(path: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img.get_width() > WIN.x:
		img.resize(WIN.x, WIN.y, Image.INTERPOLATE_LANCZOS)
	img.save_jpg(path, 0.92)


func _anim_name(ap: AnimationPlayer, wanted: String, fallback := "idle") -> String:
	if ap.has_animation(wanted):
		return wanted
	return fallback


func _process_animal(kind: String, biome: String, prefab_path: String) -> void:
	var packed: PackedScene = load(prefab_path)
	if packed == null:
		push_error("cannot load " + prefab_path)
		return
	var body := _body_aabb(prefab_path)
	var cfg := _cfg(body, false)
	cur = packed.instantiate() as Node3D
	root.add_child(cur)
	cur.set_physics_process(false)
	await process_frame
	await process_frame
	var sk := cur.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	var ap := cur.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var target: Vector3 = cfg["target"]
	var views := [["front", 0.0, 8.0], ["three_quarter", 35.0, 10.0], ["side", 90.0, 8.0]]
	for v in views:
		_pose(ap, sk, "idle", 0.0)
		_place_cam(target, v[1], v[2], cfg["dist"], cfg["fov"])
		await _capture("%s/Previews/%s_view_%s.jpg" % [ROOT, kind, v[0]])
	var data_path := "%s/%s/Data/%s.json" % [ROOT, biome, kind]
	var data = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	var order: Array = []
	if data is Dictionary:
		order = data.get("animations", [])
	for an in order:
		if not ap.has_animation(an):
			continue
		var a: Animation = ap.get_animation(an)
		var dur := a.length
		var loop := a.loop_mode != Animation.LOOP_NONE
		for i in FRAMES:
			var t := dur * float(i) / float(FRAMES) if loop else dur * float(i) / float(FRAMES - 1)
			_pose(ap, sk, an, t)
			_place_cam(target, 52.0, 12.0, cfg["dist"], cfg["fov"])
			await _capture("res://_tmp_animals/frames/%s_%s_%d.png" % [kind, an, i])
	cur.queue_free()
	await process_frame
	await process_frame
	await _render_icon(kind, biome, prefab_path, body)
	print("rendered ", kind)


func _render_icon(kind: String, biome: String, prefab_path: String, body: AABB) -> void:
	var cfg := _cfg(body, true)
	var sv := SubViewport.new()
	sv.size = Vector2i(512, 512)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.60, 0.52)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	sv.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.86, 0.72)
	key.light_energy = 1.9
	key.rotation_degrees = Vector3(-32, -40, 0)
	sv.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.62, 0.70, 0.95)
	fill.light_energy = 0.6
	fill.rotation_degrees = Vector3(-20, 140, 0)
	sv.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.78, 0.55)
	rim.light_energy = 1.3
	rim.rotation_degrees = Vector3(-10, 175, 0)
	sv.add_child(rim)
	var inst := (load(prefab_path) as PackedScene).instantiate() as Node3D
	sv.add_child(inst)
	inst.set_physics_process(false)
	var icam := Camera3D.new()
	icam.fov = float(cfg["fov"])
	icam.near = 0.05
	icam.far = 200.0
	var tgt: Vector3 = cfg["target"]
	var yaw := deg_to_rad(float(cfg["yaw"]))
	var pitch := deg_to_rad(float(cfg["pitch"]))
	var off := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * float(cfg["dist"])
	sv.add_child(icam)
	icam.look_at_from_position(tgt + off, tgt, Vector3.UP)
	icam.current = true
	await process_frame
	await process_frame
	var sk := inst.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	var ap := inst.get_node_or_null("AnimationPlayer") as AnimationPlayer
	var anim := _anim_name(ap, "glide", "idle")
	_pose(ap, sk, anim, 0.0)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = sv.get_texture().get_image()
	img.save_png("%s/%s/Icons/icon_%s.png" % [ROOT, biome, kind])
	print("icon ", kind, " ", img.get_size())
	sv.queue_free()
	await process_frame
