extends Node

## Performance probe: opens the real game scene, waits for terrain + scatter, then samples
## Performance monitors at representative camera views. Writes a JSON report.
##
## Run: godot --path . res://World/Tools/world_perf.tscn --resolution 1280x720 -- --out=res://World/Perf/baseline.json

const OUT_DEFAULT := "res://World/Perf/perf.json"
const META_PATH := "res://World/Data/world.json"
const HEIGHT_PATH := "res://World/Data/height.f32"
const WORLD_SIZE := 10240
const HALF := 5120.0

var heights := PackedFloat32Array()
var cam: Camera3D
var main: Node

func _ready() -> void:
	var out_path := OUT_DEFAULT
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_path.get_base_dir()))
	heights = FileAccess.get_file_as_bytes(HEIGHT_PATH).to_float32_array()
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(META_PATH))
	await get_tree().process_frame
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await get_tree().process_frame

	var terrain := main.get_node_or_null("Terrain3D")
	for i in 900:
		await get_tree().process_frame
		if terrain != null and int(terrain.data.get_region_count()) > 0:
			break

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
		if Time.get_ticks_msec() - t0 > 60000:
			break
	for i in 10:
		await get_tree().process_frame

	for n in ["HUD", "PauseMenu", "DeathScreen"]:
		var ui := main.get_node_or_null(n)
		if ui != null:
			if ui is CanvasLayer or ui is Control:
				ui.visible = false

	cam = Camera3D.new()
	cam.name = "PerfCam"
	cam.fov = 68.0
	cam.near = 0.08
	cam.far = 3600.0
	main.add_child(cam)
	cam.make_current()

	var views: Array = _views(meta)
	var report: Dictionary = {"views": {}}
	for v in views:
		var c: Array = v["cam"]
		var l: Array = v["look"]
		var cpos := Vector3(float(c[0]), _height_at(float(c[0]), float(c[1])) + float(c[2] if c.size() > 2 else 0.0), float(c[1]))
		var lpos := Vector3(float(l[0]), _height_at(float(l[0]), float(l[1])) + float(l[2] if l.size() > 2 else 0.0), float(l[1]))
		if v.has("abs_cam_y"):
			cpos.y = float(v["abs_cam_y"])
		if v.has("abs_look_y"):
			lpos.y = float(v["abs_look_y"])
		cam.global_position = cpos
		cam.look_at(lpos, Vector3.UP)
		for i in 45:
			await get_tree().process_frame
		var acc := {
			"frames": 0.0,
			"fps": 0.0,
			"process_ms": 0.0,
			"physics_ms": 0.0,
			"draw_calls": 0.0,
			"objects": 0.0,
			"primitives": 0.0,
			"video_mem_mb": 0.0,
			"static_mem_mb": 0.0,
		}
		for i in 90:
			await get_tree().process_frame
			acc["frames"] += 1.0
			acc["fps"] += Performance.get_monitor(Performance.TIME_FPS)
			acc["process_ms"] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			acc["physics_ms"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			acc["draw_calls"] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			acc["objects"] += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			acc["primitives"] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			acc["video_mem_mb"] += Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0)
			acc["static_mem_mb"] += Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
		var n: float = float(acc["frames"])
		var row := {
			"fps": acc["fps"] / n,
			"frame_ms": 1000.0 / max(acc["fps"] / n, 0.001),
			"process_ms": acc["process_ms"] / n,
			"physics_ms": acc["physics_ms"] / n,
			"draw_calls": int(round(acc["draw_calls"] / n)),
			"objects": int(round(acc["objects"] / n)),
			"primitives": int(round(acc["primitives"] / n)),
			"video_mem_mb": acc["video_mem_mb"] / n,
			"static_mem_mb": acc["static_mem_mb"] / n,
		}
		report["views"][String(v["name"])] = row
		print("PERF ", v["name"], " fps=", snappedf(row["fps"], 0.1), " frame_ms=", snappedf(row["frame_ms"], 0.1), " draw_calls=", row["draw_calls"], " objects=", row["objects"], " video_mem_mb=", snappedf(row["video_mem_mb"], 0.1))

	var text := JSON.stringify(report, "\t")
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()
	print("PERF report written: ", out_path)
	get_tree().quit(0)

func _height_at(x: float, z: float) -> float:
	if heights.is_empty():
		return 0.0
	var ix := clampi(roundi(x + HALF), 0, WORLD_SIZE - 1)
	var iz := clampi(roundi(z + HALF), 0, WORLD_SIZE - 1)
	return heights[iz * WORLD_SIZE + ix]

func _views(meta: Dictionary) -> Array:
	return [
		{"name": "01_meadow_camp", "cam": [-8.0, 24.0, 3.2], "look": [-30.0, -24.0, 2.2]},
		{"name": "02_dense_forest", "cam": [1106.9, 283.4, 2.6], "look": [1098.0, 400.0, 1.5]},
		{"name": "06_swamp_mire", "cam": [-150.0, 1100.0, 4.0], "look": [-190.0, 1215.0, 1.0]},
		{"name": "07_mountains", "cam": [420.0, -700.0, 26.0], "look": [250.0, -1100.0, 10.0]},
		{"name": "04_lake_mirror", "cam": [1110.0, 240.0, 4.0], "look": [930.0, 150.0, 2.0]},
		{"name": "09_coast_wreck", "cam": [918.0, 722.0, 4.0], "look": [888.0, 788.0, 1.5]},
		{"name": "11_canyon", "cam": [-1092.0, -74.0, 6.0], "look": [-1170.0, -122.0, 3.0]},
		{"name": "05_river_gorge", "cam": [-478.0, 1029.0, 3.0], "look": [-392.0, 1052.0, 1.2]},
	]
