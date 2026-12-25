extends RefCounted

# Retargets the Quaternius Universal Animation Library clips (res://Godot/*.res)
# from the library mannequin rig (DEF-* bones) onto the hiker skeleton.
#
# Bone mapping: source bone name -> target bone name (see BONE_MAP).
# Rest pose: the library rig rests in a T-pose, the hiker rests in an A-pose.
# For every mapped bone the target rest orientation is first aligned to the
# source rest direction (shortest arc, keeps the hiker's own bone roll), then
# the source global rotation delta is applied in world/skeleton space.
# Hips translation is scaled by the leg length ratio so planted feet stay on the floor.
# Finger tracks of the library have no target bones and are dropped.
#
# Usage:
#   var rig := retargeter.prepare_target(skeleton)
#   var lib := retargeter.build_library(skeleton, "Armature/Skeleton3D")
# The baked result is saved to res://Entities/Player/Animations/PlayerAnimationLibrary.res
# with Scripts/tools/bake_player_animations.gd (run it again after changing a clip).

const SOURCE_GLB := "res://Godot/AnimationLibrary_Godot_Standard.glb"
const SOURCE_DIR := "res://Godot"
const SOURCE_SKEL_PATH := "Rig/Skeleton3D"
const SAMPLE_FPS := 30.0

const SOURCE_HIPS := "DEF-hips"
const SOURCE_ROOT := "root"

# Library clips that should loop even if the saved clip says otherwise.
# The last five are static one-pose clips; looping them holds the pose.
const FORCED_LOOP := ["Sword_Idle", "Jump", "A_TPose", "Pistol_Aim_Down", "Pistol_Aim_Neutral", "Pistol_Aim_Up"]

# Source bone (library rig) -> target bone (hiker rig).
const BONE_MAP := {
	"DEF-hips": "Hips",
	"DEF-spine.001": "Spine02",
	"DEF-spine.002": "Spine01",
	"DEF-spine.003": "Spine",
	"DEF-neck": "neck",
	"DEF-head": "Head",
	"DEF-shoulder.L": "LeftShoulder",
	"DEF-upper_arm.L": "LeftArm",
	"DEF-forearm.L": "LeftForeArm",
	"DEF-hand.L": "LeftHand",
	"DEF-shoulder.R": "RightShoulder",
	"DEF-upper_arm.R": "RightArm",
	"DEF-forearm.R": "RightForeArm",
	"DEF-hand.R": "RightHand",
	"DEF-thigh.L": "LeftUpLeg",
	"DEF-shin.L": "LeftLeg",
	"DEF-foot.L": "LeftFoot",
	"DEF-toe.L": "LeftToeBase",
	"DEF-thigh.R": "RightUpLeg",
	"DEF-shin.R": "RightLeg",
	"DEF-foot.R": "RightFoot",
	"DEF-toe.R": "RightToeBase",
}


# Names of all animation clips found in the library folder (without extension).
static func list_source_clips() -> PackedStringArray:
	var names := PackedStringArray()
	var dir := DirAccess.open(SOURCE_DIR)
	if dir == null:
		return names
	for f in dir.get_files():
		if f.ends_with(".res"):
			names.append(f.get_basename())
	names.sort()
	return names


# Builds the AnimationLibrary with every retargeted clip for the target skeleton.
static func build_library(skeleton: Skeleton3D, skel_path: String) -> AnimationLibrary:
	var tgt := prepare_target(skeleton)
	var src := _load_source_rig()
	var lib := AnimationLibrary.new()
	if skeleton == null or src.is_empty():
		return lib
	for clip_name in list_source_clips():
		var src_anim: Animation = load(SOURCE_DIR + "/" + clip_name + ".res")
		if src_anim == null:
			continue
		var anim := retarget_clip(src_anim, clip_name, src, tgt, skel_path)
		lib.add_animation(clip_name, anim)
	return lib


# Target rig data: rest poses, parent indices, and the per-bone rest alignment.
static func prepare_target(skeleton: Skeleton3D) -> Dictionary:
	var count := skeleton.get_bone_count()
	var parents := []
	var rest_local_basis := []
	var rest_local_pos := []
	var rest_global_basis := []
	var rest_global_pos := []
	var names := PackedStringArray()
	for i in range(count):
		names.append(skeleton.get_bone_name(i))
		var rest := skeleton.get_bone_rest(i)
		var p := skeleton.get_bone_parent(i)
		parents.append(p)
		rest_local_basis.append(rest.basis.orthonormalized())
		rest_local_pos.append(rest.origin)
		if p >= 0:
			rest_global_basis.append((rest_global_basis[p] as Basis) * rest.basis.orthonormalized())
			rest_global_pos.append((rest_global_pos[p] as Vector3) + (rest_global_basis[p] as Basis) * rest.origin)
		else:
			rest_global_basis.append(rest.basis.orthonormalized())
			rest_global_pos.append(rest.origin)

	return {
		"names": names,
		"count": count,
		"parents": parents,
		"rest_local_basis": rest_local_basis,
		"rest_local_pos": rest_local_pos,
		"rest_global_basis": rest_global_basis,
		"rest_global_pos": rest_global_pos,
	}


# Source rig data (rest poses only, read from the library GLB).
static func _load_source_rig() -> Dictionary:
	var out := {}
	if not ResourceLoader.exists(SOURCE_GLB):
		return out
	var scene: PackedScene = load(SOURCE_GLB)
	if scene == null:
		return out
	var inst := scene.instantiate()
	var src := inst.get_node_or_null(SOURCE_SKEL_PATH) as Skeleton3D
	if src == null:
		inst.free()
		return out

	var count := src.get_bone_count()
	var parents := []
	var rest_local_rot := []
	var rest_local_pos := []
	var rest_global_basis := []
	var rest_global_pos := []
	var name_to_idx := {}
	for i in range(count):
		var nm := src.get_bone_name(i)
		name_to_idx[nm] = i
		var rest := src.get_bone_rest(i)
		var p := src.get_bone_parent(i)
		parents.append(p)
		rest_local_rot.append(rest.basis.orthonormalized().get_rotation_quaternion())
		rest_local_pos.append(rest.origin)
		if p >= 0:
			rest_global_basis.append((rest_global_basis[p] as Basis) * rest.basis.orthonormalized())
			rest_global_pos.append((rest_global_pos[p] as Vector3) + (rest_global_basis[p] as Basis) * rest.origin)
		else:
			rest_global_basis.append(rest.basis.orthonormalized())
			rest_global_pos.append(rest.origin)
	inst.free()

	out = {
		"names": name_to_idx,
		"count": count,
		"parents": parents,
		"rest_local_rot": rest_local_rot,
		"rest_local_pos": rest_local_pos,
		"rest_global_basis": rest_global_basis,
		"rest_global_pos": rest_global_pos,
	}
	return out


# Returns the per-target-bone alignment: target rest orientation turned to the
# source rest bone direction. Needs both rigs, so it is computed here.
static func _build_alignment(tgt: Dictionary, src: Dictionary) -> Dictionary:
	var result := {}
	var tgt_names: PackedStringArray = tgt["names"]
	var src_names: Dictionary = src["names"]
	var tgt_rest: Array = tgt["rest_global_basis"]
	var src_rest: Array = src["rest_global_basis"]
	for src_name in BONE_MAP.keys():
		if not src_names.has(src_name):
			continue
		var tgt_name: String = BONE_MAP[src_name]
		var ti := tgt_names.find(tgt_name)
		if ti < 0:
			continue
		var si: int = src_names[src_name]
		var t_basis: Basis = tgt_rest[ti]
		var s_basis: Basis = src_rest[si]
		var arc := Quaternion(t_basis.y.normalized(), s_basis.y.normalized())
		var aligned: Basis = Basis(arc) * t_basis
		result[ti] = {
			"src_idx": si,
			"src_rest_global_inv": s_basis.inverse(),
			"aligned_rest": aligned,
		}
	return result


# Retargets one library clip. Returns a new Animation with tracks that point to
# the target skeleton (path "<skel_path>:<Bone>").
static func retarget_clip(src_anim: Animation, clip_name: String, src: Dictionary, tgt: Dictionary, skel_path: String) -> Animation:
	var src_count: int = src["count"]
	var src_parents: Array = src["parents"]
	var src_rest_rot: Array = src["rest_local_rot"]
	var src_rest_pos: Array = src["rest_local_pos"]
	var src_rest_global: Array = src["rest_global_basis"]
	var src_names: Dictionary = src["names"]

	var alignment := _build_alignment(tgt, src)
	var tgt_count: int = tgt["count"]
	var tgt_parents: Array = tgt["parents"]
	var tgt_rest_local: Array = tgt["rest_local_basis"]
	var tgt_rest_pos: Array = tgt["rest_local_pos"]
	var tgt_names: PackedStringArray = tgt["names"]

	var tgt_src_of := []
	for i in range(tgt_count):
		tgt_src_of.append(-1)
	for ti in alignment.keys():
		tgt_src_of[ti] = alignment[ti]["src_idx"]

	# Source track lookup: bone index -> track index.
	var src_rot_tracks := {}
	var src_pos_tracks := {}
	for t in range(src_anim.get_track_count()):
		var path := str(src_anim.track_get_path(t))
		var colon := path.rfind(":")
		if colon < 0:
			continue
		var bone_name := path.substr(colon + 1)
		if not src_names.has(bone_name):
			# Fingers and other bones without a target bone are dropped.
			continue
		var bi: int = src_names[bone_name]
		match src_anim.track_get_type(t):
			Animation.TYPE_ROTATION_3D:
				src_rot_tracks[bi] = t
			Animation.TYPE_POSITION_3D:
				src_pos_tracks[bi] = t
	# The root bone carries root motion; it is ignored so clips stay in place.
	# The hiker root is the skeleton itself, the player controller moves the player.
	var src_root_idx: int = src_names.get(SOURCE_ROOT, -1)
	if src_root_idx >= 0:
		src_rot_tracks.erase(src_root_idx)
		src_pos_tracks.erase(src_root_idx)

	var src_hips: int = src_names[SOURCE_HIPS]
	var tgt_hips_name: String = BONE_MAP[SOURCE_HIPS]
	var tgt_hips: int = tgt_names.find(tgt_hips_name)
	var src_hips_parent: int = src_parents[src_hips]

	# Hips motion scale: target leg length / source leg length.
	var scale := _hips_scale(src, tgt)

	var length: float = src_anim.length
	var is_looping: bool = src_anim.loop_mode != Animation.LOOP_NONE or FORCED_LOOP.has(clip_name)
	var frames: int = int(round(length * SAMPLE_FPS))
	if frames < 1:
		frames = 1

	var rot_keys := []
	rot_keys.resize(tgt_count)
	for i in range(tgt_count):
		rot_keys[i] = []
	var hips_keys := []

	# Per-frame scratch buffers.
	var sg_basis: Array = []
	sg_basis.resize(src_count)
	var tg_basis: Array = []
	tg_basis.resize(tgt_count)

	for f in range(frames + 1):
		var time := minf(float(f) / SAMPLE_FPS, length)
		if is_looping and f == frames:
			# Repeat the first frame so the loop closes without a pop.
			for ti in range(tgt_count):
				var first: Array = rot_keys[ti][0]
				(rot_keys[ti] as Array).append([length, first[1]])
			var first_hips: Array = hips_keys[0]
			hips_keys.append([length, first_hips[1]])
			continue
		if is_looping:
			time = float(f) / SAMPLE_FPS

		# 1) Source rig: global rotation of every bone at this time.
		for i in range(src_count):
			var lr: Quaternion = src_rest_rot[i]
			if src_rot_tracks.has(i):
				lr = src_anim.rotation_track_interpolate(src_rot_tracks[i], time)
			var p: int = src_parents[i]
			if p >= 0:
				sg_basis[i] = sg_basis[p] * Basis(lr)
			else:
				sg_basis[i] = Basis(lr)

		# 2) Source hips position in skeleton space.
		var hips_local: Vector3 = src_rest_pos[src_hips]
		if src_pos_tracks.has(src_hips):
			hips_local = src_anim.position_track_interpolate(src_pos_tracks[src_hips], time)
		var hips_global: Vector3 = Vector3.ZERO
		if src_hips_parent >= 0:
			# Root keeps its rest transform (root motion is ignored).
			var root_rest: Vector3 = src_rest_pos[src_hips_parent]
			hips_global = root_rest + sg_basis[src_hips_parent] * hips_local
		else:
			hips_global = hips_local

		# 3) Target rig: aligned rest orientation * source delta = new global orientation.
		for ti in range(tgt_count):
			var p: int = tgt_parents[ti]
			var si: int = tgt_src_of[ti]
			if si >= 0:
				var al: Dictionary = alignment[ti]
				var delta: Basis = sg_basis[si] * (al["src_rest_global_inv"] as Basis)
				tg_basis[ti] = delta * (al["aligned_rest"] as Basis)
			else:
				var parent_basis: Basis = tg_basis[p] if p >= 0 else Basis.IDENTITY
				tg_basis[ti] = parent_basis * (tgt_rest_local[ti] as Basis)

		# 4) Convert global orientations to local pose rotations and store keys.
		for ti in range(tgt_count):
			var p: int = tgt_parents[ti]
			var local_basis: Basis = tg_basis[ti] if p < 0 else (tg_basis[p] as Basis).inverse() * (tg_basis[ti] as Basis)
			var q: Quaternion = local_basis.get_rotation_quaternion()
			var keys: Array = rot_keys[ti]
			if keys.size() > 0:
				var prev: Quaternion = keys[keys.size() - 1][1]
				if q.dot(prev) < 0.0:
					q = -q
			keys.append([time, q])

		var hips_pos: Vector3 = (tgt_rest_pos[tgt_hips] as Vector3) + scale * 100.0 * (hips_global - (src["rest_global_pos"][src_hips] as Vector3))
		hips_keys.append([time, hips_pos])

	# Build the Godot Animation resource.
	var out := Animation.new()
	out.length = length
	out.loop_mode = Animation.LOOP_LINEAR if is_looping else Animation.LOOP_NONE

	for ti in range(tgt_count):
		var track := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(track, NodePath("%s:%s" % [skel_path, tgt_names[ti]]))
		out.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		for k in rot_keys[ti]:
			out.rotation_track_insert_key(track, float(k[0]), k[1])

	var pos_track := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(pos_track, NodePath("%s:%s" % [skel_path, BONE_MAP[SOURCE_HIPS]]))
	out.track_set_interpolation_type(pos_track, Animation.INTERPOLATION_LINEAR)
	for k in hips_keys:
		out.position_track_insert_key(pos_track, float(k[0]), k[1])

	return out


# Hips translation scale: hiker leg length / library leg length.
static func _hips_scale(src: Dictionary, tgt: Dictionary) -> float:
	var s_names: Dictionary = src["names"]
	var s_pos: Array = src["rest_global_pos"]
	var t_names: PackedStringArray = tgt["names"]
	var t_pos: Array = tgt["rest_global_pos"]
	var s_len: float = (
		((s_pos[s_names["DEF-shin.L"]] as Vector3) - (s_pos[s_names["DEF-thigh.L"]] as Vector3)).length()
		+ ((s_pos[s_names["DEF-foot.L"]] as Vector3) - (s_pos[s_names["DEF-shin.L"]] as Vector3)).length()
	)
	var t_len: float = (
		((t_pos[t_names.find("LeftLeg")] as Vector3) - (t_pos[t_names.find("LeftUpLeg")] as Vector3)).length()
		+ ((t_pos[t_names.find("LeftFoot")] as Vector3) - (t_pos[t_names.find("LeftLeg")] as Vector3)).length()
	)
	if s_len <= 0.0 or t_len <= 0.0:
		return 1.0
	# Source rest positions are in meters, hiker rest positions are in centimeters.
	# Result is a dimensionless ratio (about 0.92) and the hips offset uses * 100 below.
	return t_len / (s_len * 100.0)
