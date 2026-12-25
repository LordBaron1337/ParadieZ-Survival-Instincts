extends Node

## Validation probe: opens the real game scene, waits for the terrain and Proton Scatter, prints
## scatter statistics, saves screenshots of representative world areas and tests player movement
## on the terrain collider.
##
## Run:  godot --path . res://World/Tools/world_probe.tscn --resolution 1280x720
## Optional: -- --only=02_dense_forest   (single screenshot name filter)

const OUT_DIR := "res://World/Screenshots"
const META_PATH := "res://World/Data/world.json"
const HEIGHT_PATH := "res://World/Data/height.f32"
const WORLD_SIZE := 10240
const HALF := 5120.0

var heights := PackedFloat32Array()
var cam: Camera3D
var main: Node


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	heights = FileAccess.get_file_as_bytes(HEIGHT_PATH).to_float32_array()
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().process_frame

	# ---- wait for terrain regions
	var terrain := main.get_node_or_null("Terrain3D")
	var regions := 0
	for i in 900:
		await get_tree().process_frame
		if terrain != null:
			regions = int(terrain.data.get_region_count())
			if regions > 0:
				break
	print("PROBE terrain regions=", regions, " height_range=", terrain.data.get_height_range() if terrain != null else "n/a")

	# ---- wait for Proton Scatter (threaded build)
	var world := main.get_node_or_null("World")
	var scatter_root: Node = world.get_node_or_null("WorldScatter") if world != null else null
	var scatters: Array = []
	if scatter_root != null:
		for c in scatter_root.get_children():
			if c.has_signal("build_completed"):
				scatters.append(c)
	var t0 := Time.get_ticks_msec()
	while scatters.size() > 0:
		await get_tree().process_frame
		var done := 0
		for s in scatters:
			if int(s.get("build_version")) > 0:
				done += 1
		if done == scatters.size():
			break
		if Time.get_ticks_msec() - t0 > 40000:
			print("PROBE scatter build timeout after ", done, "/", scatters.size())
			break
	# let the multimeshes settle
	for i in 6:
		await get_tree().process_frame
	print("PROBE scatter build time ms=", Time.get_ticks_msec() - t0, " nodes=", scatters.size())
	var grand_total := 0
	for s in scatters:
		var tl: Variant = s.get("transforms")
		var n_transforms := 0
		if tl != null and tl.has_method("size"):
			n_transforms = int(tl.call("size"))
		var outputs: Node = s.get_node_or_null("ScatterOutput")
		var mmis := 0
		var instances := 0
		var max_dev := 0.0
		var min_y := 1e9
		var max_y := -1e9
		if outputs != null:
			for c in outputs.find_children("*", "MultiMeshInstance3D", true, false):
				var mmi: MultiMeshInstance3D = c
				mmis += 1
				if mmi.multimesh != null:
					instances += mmi.multimesh.instance_count
					for k in mini(mmi.multimesh.instance_count, 12):
						var wt: Transform3D = mmi.global_transform * mmi.multimesh.get_instance_transform(k)
						var gh := _height_at(wt.origin.x, wt.origin.z)
						min_y = minf(min_y, wt.origin.y - gh)
						max_y = maxf(max_y, wt.origin.y - gh)
		grand_total += instances
		print("PROBE scatter %-18s seed=%s transforms=%d mmis=%d instances=%d first_y_delta=[%.2f..%.2f]" % [String(s.name), str(s.get("global_seed")), n_transforms, mmis, instances, min_y if mmis > 0 else 0.0, max_y if mmis > 0 else 0.0])
	print("PROBE scatter total instances=", grand_total)

	# ---- screenshots
	for n in ["HUD", "PauseMenu", "DeathScreen"]:
		var ui := main.get_node_or_null(n)
		if ui != null and ui is CanvasLayer:
			(ui as CanvasLayer).visible = false
		elif ui != null and ui is Control:
			(ui as Control).visible = false
	cam = Camera3D.new()
	cam.name = "ProbeCam"
	cam.fov = 68.0
	cam.near = 0.08
	cam.far = 3600.0
	main.add_child(cam)
	cam.make_current()
	for v in _views(meta):
		if only != "" and not String(v["name"]).contains(only):
			continue
		var c: Array = v["cam"]
		var l: Array = v["look"]
		var cy: float = float(c[2]) if c.size() > 2 and c[2] != null else 0.0
		var ly: float = float(l[2]) if l.size() > 2 and l[2] != null else 0.0
		var cpos := Vector3(float(c[0]), _height_at(float(c[0]), float(c[1])) + cy, float(c[1]))
		var lpos := Vector3(float(l[0]), _height_at(float(l[0]), float(l[1])) + ly, float(l[1]))
		if v.has("abs_cam_y"):
			cpos.y = float(v["abs_cam_y"])
		if v.has("abs_look_y"):
			lpos.y = float(v["abs_look_y"])
		cam.global_position = cpos
		cam.look_at(lpos, Vector3.UP)
		for k in 24:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := ProjectSettings.globalize_path(OUT_DIR + "/" + String(v["name"]) + ".png")
		var err := img.save_png(path)
		print("PROBE shot ", v["name"], " -> ", path, " err=", err)
	if only != "":
		get_tree().quit(0)
		return

	# ---- player movement + terrain collision test
	cam.queue_free()
	await get_tree().process_frame
	var player := main.get_node_or_null("Player")
	if player == null:
		print("PROBE player missing")
		get_tree().quit(1)
		return
	var pcam := player.find_child("Camera3D", true, false) as Camera3D
	if pcam != null:
		pcam.make_current()
	for i in 10:
		await get_tree().physics_frame
	var start: Vector3 = player.global_position
	var ground0 := _height_at(start.x, start.z)
	Input.action_press("move_up")
	for i in 150:
		await get_tree().physics_frame
	Input.action_release("move_up")
	for i in 5:
		await get_tree().physics_frame
	var end: Vector3 = player.global_position
	var ground1 := _height_at(end.x, end.z)
	print("PROBE player start=", start, " end=", end, " moved=", snappedf(start.distance_to(end), 0.01), " start_above_ground=", snappedf(start.y - ground0, 0.01), " end_above_ground=", snappedf(end.y - ground1, 0.01), " on_floor=", player.call("is_on_floor"))
	print("PROBE done")
	get_tree().quit(0)


func _height_at(x: float, z: float) -> float:
	if heights.is_empty():
		return 0.0
	var ix := clampi(roundi(x + HALF), 0, WORLD_SIZE - 1)
	var iz := clampi(roundi(z + HALF), 0, WORLD_SIZE - 1)
	return heights[iz * WORLD_SIZE + ix]


func _views(meta: Dictionary) -> Array:
	var out: Array = [
		{"name": "01_meadow_camp", "cam": [-8.0, 24.0, 3.2], "look": [-30.0, -24.0, 2.2]},
		{"name": "02_dense_forest", "cam": [1106.9, 283.4, 2.6], "look": [1098.0, 400.0, 1.5]},
		{"name": "03_taiga_pines", "cam": [760.0, -460.0, 6.0], "look": [640.0, -580.0, 1.0]},
		{"name": "04_lake_mirror", "cam": [1110.0, 240.0, 4.0], "look": [930.0, 150.0, 2.0]},
		{"name": "05_river_gorge", "cam": [-478.0, 1029.0, 3.0], "look": [-392.0, 1052.0, 1.2]},
		{"name": "06_swamp_mire", "cam": [-150.0, 1100.0, 4.0], "look": [-190.0, 1215.0, 1.0]},
		{"name": "07_mountains", "cam": [420.0, -700.0, 26.0], "look": [250.0, -1100.0, 10.0]},
		{"name": "09_coast_wreck", "cam": [918.0, 722.0, 4.0], "look": [888.0, 788.0, 1.5]},
		{"name": "11_canyon", "cam": [-1092.0, -74.0, 6.0], "look": [-1170.0, -122.0, 3.0]},
	]
	# trail view: along the main trail from the spawn camp to the glade
	var trails: Array = meta.get("trails", [])
	if trails.size() > 0 and (trails[0] as Array).size() > 16:
		var tr: Array = trails[0]
		var a: Array = tr[6]
		var b: Array = tr[15]
		out.append({"name": "08_forest_trail", "cam": [float(a[0]), float(a[1]), 2.6], "look": [float(b[0]), float(b[1]), 1.2]})
	# first natural pond (if the generator found one)
	var ponds: Array = meta.get("ponds", [])
	if ponds.size() > 0:
		var pd: Dictionary = ponds[0]
		var px := float(pd["x"])
		var pz := float(pd["z"])
		var pr := float(pd["r"])
		out.append({"name": "13_pond", "cam": [px + pr + 9.0, pz + pr + 6.0, 2.6], "look": [px, pz, 0.4]})
	# cave mouth
	for cv in meta.get("caves", []):
		if String(cv.get("name", "")) == "Echo Cave":
			var cx := float(cv["x"])
			var cz := float(cv["z"])
			var cdx := float(cv["dir_x"])
			var cdz := float(cv["dir_z"])
			# the cave mouth is on an uphill slope facing (dir); stand downhill of it
			out.append({"name": "12_echo_cave", "cam": [cx - cdx * 26.0 - cdz * 8.0, cz - cdz * 26.0 + cdx * 8.0, 3.0], "look": [cx + cdx * 2.0, cz + cdz * 2.0, 2.0]})
	return out
