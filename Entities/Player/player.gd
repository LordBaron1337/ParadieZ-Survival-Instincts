
extends CharacterBody3D


# =============================================================
# EINSTELLUNGEN
# =============================================================

@export_group("Bewegung")
@export var speed: float = 5.0
@export var sprint_speed: float = 8.0
@export var jump_velocity: float = 4.5

@export_group("Kamera")
@export var mouse_sensitivity: float = 0.003

@export_group("Interaction")
@export var interaction_range: float = 2.5
@export var prompt_duration: float = 1.6

@export_group("Kameraeffekt")
@export var walk_bob_amplitude: float = 0.018
@export var sprint_bob_amplitude: float = 0.035
@export var walk_bob_frequency: float = 1.7
@export var sprint_bob_frequency: float = 2.4

@export_group("Animation")
@export var anim_blend_time: float = 0.22
@export var idle_blend_time: float = 0.38
@export var walk_blend_time: float = 0.18
@export var run_blend_time: float = 0.16
@export var jump_blend_time: float = 0.1
@export var land_blend_time: float = 0.08


# =============================================================
# NODES
# =============================================================

@onready var pivot: Node3D = $CameraPivot
@onready var stats: Node = $PlayerStats
@onready var model: Node3D = get_node_or_null("hiker_rigged")
@onready var anim_player: AnimationPlayer = get_node_or_null("hiker_rigged/AnimationPlayer")
@onready var skeleton: Skeleton3D = get_node_or_null("hiker_rigged/Armature/Skeleton3D")
@onready var inventory_system: Node = get_node_or_null("InventorySystem")


# =============================================================
# INTERNE VARIABLEN
# =============================================================

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var is_sprinting: bool = false

var _pending_look: Vector2 = Vector2.ZERO
var _jump_requested: bool = false
var _camera_pivot_base_position: Vector3 = Vector3.ZERO
var _camera_bob_phase: float = 0.0

var _anim_state: String = "idle"
var _was_on_floor: bool = true
var _jump_takeoff_timer: float = 0.0
var _airborne_time: float = 0.0
var _land_recover_timer: float = 0.0
var _landing_impact: float = 0.0
var _last_vertical_speed: float = 0.0
var _rest_poses: Dictionary = {}

var _interact_target: Node = null
var _prompt_panel: PanelContainer = null
var _prompt_label: Label = null
var _prompt_timer: float = 0.0


# =============================================================
# START
# =============================================================

func _ready() -> void:
	_apply_customization()
	_build_interaction_prompt()
	_camera_pivot_base_position = pivot.position

	var gs := _get_game_settings()

	if gs:
		mouse_sensitivity = float(gs.mouse_sensitivity)

	if inventory_system == null:
		push_warning("InventorySystem wurde nicht als direktes Kind von Player gefunden.")

	# Die importierten Clips des Hiker-Modells loopen (Standard ist einmalig).
	if anim_player != null:
		for anim_name in ["walk", "run"]:
			if anim_player.has_animation(anim_name):
				anim_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR

	_setup_extra_animations()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# =============================================================
# GAME SETTINGS
# =============================================================

func _get_game_settings() -> Node:
	return get_node_or_null("/root/GameSettings")


# =============================================================
# CHARAKTERANPASSUNG
# =============================================================

func _apply_customization() -> void:
	if model == null:
		return

	var gs := _get_game_settings()

	if gs == null:
		return

	var skin: Color = (
		gs.get_skin_color()
		if gs.has_method("get_skin_color")
		else Color(0.86, 0.72, 0.62, 1.0)
	)

	var colors := {
		"jacket": gs.body_color,
		"pants": (gs.body_color as Color).darkened(0.12),
		"skin": skin,
		"visor": gs.visor_color,
		"accent": gs.accent_color,
	}

	var copies := {}

	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mat := (mi as MeshInstance3D).material_override as StandardMaterial3D

		if mat == null or not colors.has(mat.resource_name):
			continue

		if not copies.has(mat):
			copies[mat] = mat.duplicate()
			copies[mat].albedo_color = colors[mat.resource_name]

		mi.material_override = copies[mat]


# =============================================================
# INVENTARSTATUS
# =============================================================

func _inventory_is_open() -> bool:
	if inventory_system == null:
		return false

	return inventory_system.get("inventory_open") == true


# =============================================================
# PAUSIEREN
# =============================================================

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_pending_look = Vector2.ZERO
		_jump_requested = false


# =============================================================
# EINGABE
# =============================================================

func _input(event: InputEvent) -> void:

	# Das Inventar verwaltet seine eigene Eingabe.
	if _inventory_is_open():
		return

	# SPRINGEN: ausschließlich Leertaste.
	if event is InputEventKey:
		if event.physical_keycode == KEY_SPACE:
			if event.pressed and not event.echo:
				_jump_requested = true

	# INTERACT: gather the resource node in range.
	if event.is_action_pressed("interact") and not event.is_echo():
		_try_interact()

	# MAUSSTEUERUNG
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:

			var sens := mouse_sensitivity
			var smoothing := false

			var gs := _get_game_settings()

			if gs:
				sens = float(gs.mouse_sensitivity)
				smoothing = gs.mouse_smoothing_enabled == true

			var look: Vector2 = event.relative * sens

			if smoothing:
				_pending_look += look
			else:
				_apply_look(look)

	# ESC: Maus freigeben.
	if event.is_action_pressed("ui_cancel"):
		_pending_look = Vector2.ZERO
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# LINKSKLICK: Maus wieder einfangen.
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# =============================================================
# KAMERA DREHEN
# =============================================================

func _apply_look(look: Vector2) -> void:

	rotate_y(-look.x)

	var invert_y := false
	var gs := _get_game_settings()

	if gs:
		invert_y = gs.invert_y == true

	var y_dir := -1.0 if invert_y else 1.0

	pivot.rotation_degrees.x -= look.y * 57.2958 * y_dir

	pivot.rotation_degrees.x = clamp(
		pivot.rotation_degrees.x,
		-60.0,
		30.0
	)


# =============================================================
# MAUS-GLÄTTUNG
# =============================================================

func _process(delta: float) -> void:
	_update_interaction_hud(delta)
	_update_camera_bob(delta)

	if _inventory_is_open():
		_pending_look = Vector2.ZERO
		return

	if _pending_look == Vector2.ZERO:
		return

	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_pending_look = Vector2.ZERO
		return

	var gs := _get_game_settings()

	var smoothing: bool = (
		gs != null
		and gs.mouse_smoothing_enabled == true
	)

	if not smoothing:
		_apply_look(_pending_look)
		_pending_look = Vector2.ZERO
		return

	var smoothness := clampf(
		float(gs.mouse_smoothness),
		0.0,
		1.0
	)

	var follow_speed := lerpf(40.0, 5.0, smoothness)

	var step := _pending_look * (
		1.0 - exp(-follow_speed * delta)
	)

	_pending_look -= step

	if _pending_look.length() < 0.00001:
		step += _pending_look
		_pending_look = Vector2.ZERO

	_apply_look(step)


# =============================================================
# BEWEGUNG
# =============================================================

func _physics_process(delta: float) -> void:

	# Während das Inventar geöffnet ist:
	if _inventory_is_open():
		velocity = Vector3.ZERO
		is_sprinting = false
		_jump_requested = false
		_anim_state = "idle"
		if anim_player != null:
			anim_player.speed_scale = 1.0
		_play_anim("idle", idle_blend_time)
		move_and_slide()
		return

	# LANDING-IMPACT erfassen (vor move_and_slide ist velocity.y noch die Fallgeschwindigkeit)
	if not is_on_floor():
		_last_vertical_speed = velocity.y

	# SCHWERKRAFT
	if not is_on_floor():
		velocity.y -= gravity * delta

	# SPRINGEN
	if _jump_requested and is_on_floor():
		velocity.y = jump_velocity
		_anim_state = "jump_start"
		_jump_takeoff_timer = 0.14
		_airborne_time = 0.0
		_land_recover_timer = 0.0
		_landing_impact = 0.0

	_jump_requested = false

	# BEWEGUNGSEINGABE
	var input_dir := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
        "move_down"
	)

	# RICHTUNG RELATIV ZUM SPIELER
	var direction := (
		transform.basis * Vector3(
			input_dir.x,
			0.0,
			input_dir.y
		)
	).normalized()

	# SPRINT UND AUSDAUER
	var wants_sprint := (
		Input.is_action_pressed("sprint")
		and direction.length() > 0.1
		and is_on_floor()
	)

	is_sprinting = wants_sprint and stats.can_sprint()

	stats.update_stamina(is_sprinting, delta)

	if is_sprinting and not stats.can_sprint():
		is_sprinting = false

	# GESCHWINDIGKEIT
	var current_speed := (
		sprint_speed if is_sprinting else speed
	)

	if direction.length() > 0.0:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
	else:
		velocity.x = move_toward(
			velocity.x,
			0.0,
			current_speed
		)

		velocity.z = move_toward(
			velocity.z,
			0.0,
			current_speed
		)

	move_and_slide()

	_animate()


# =============================================================
# ANIMATION
# =============================================================

func _setup_extra_animations() -> void:
	if anim_player == null or skeleton == null:
		return

	_rest_poses.clear()
	for i in range(skeleton.get_bone_count()):
		var bone_name := skeleton.get_bone_name(i)
		var rest := skeleton.get_bone_rest(i)
		_rest_poses[bone_name] = {
			"pos": rest.origin,
			"rot": rest.basis.get_rotation_quaternion()
		}

	# Use the same track path root as imported clips.
	var skel_path := String(anim_player.root_node).trim_prefix("./")
	if skel_path == "" or skel_path == ".":
		skel_path = "Armature/Skeleton3D"
	# Imported clips use "Armature/Skeleton3D:Bone".
	# Ensure our path matches the actual skeleton relative to AnimationPlayer.
	var rel := String(anim_player.get_node(anim_player.root_node).get_path_to(skeleton)) if anim_player.has_node(anim_player.root_node) else ""
	if rel != "":
		skel_path = rel

	_ensure_anim("idle", _build_idle_anim(skel_path), Animation.LOOP_LINEAR)
	_ensure_anim("jump_start", _build_jump_start_anim(skel_path), Animation.LOOP_NONE)
	_ensure_anim("jump", _build_jump_air_anim(skel_path), Animation.LOOP_LINEAR)
	_ensure_anim("jump_land", _build_jump_land_anim(skel_path, 1.0), Animation.LOOP_NONE)
	_ensure_anim("jump_land_hard", _build_jump_land_anim(skel_path, 1.7), Animation.LOOP_NONE)
	_ensure_anim("jump_end", _build_jump_end_anim(skel_path), Animation.LOOP_NONE)


func _ensure_anim(anim_name: String, anim: Animation, loop_mode: int) -> void:
	if anim_player == null or anim == null:
		return
	anim.loop_mode = loop_mode
	var lib: AnimationLibrary = null
	if anim_player.has_animation_library(""):
		lib = anim_player.get_animation_library("")
	else:
		lib = AnimationLibrary.new()
		anim_player.add_animation_library("", lib)
	if lib.has_animation(anim_name):
		lib.remove_animation(anim_name)
	lib.add_animation(anim_name, anim)


func _rest_rot(bone_name: String) -> Quaternion:
	if _rest_poses.has(bone_name):
		return (_rest_poses[bone_name]["rot"] as Quaternion)
	return Quaternion.IDENTITY


func _rest_pos(bone_name: String) -> Vector3:
	if _rest_poses.has(bone_name):
		return (_rest_poses[bone_name]["pos"] as Vector3)
	return Vector3.ZERO


func _rot_track(anim: Animation, skel_path: String, bone_name: String, keys: Array) -> int:
	var track := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(track, NodePath("%s:%s" % [skel_path, bone_name]))
	anim.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
	for k in keys:
		anim.track_insert_key(track, float(k[0]), k[1])
	return track


func _pos_track(anim: Animation, skel_path: String, bone_name: String, keys: Array) -> int:
	var track := anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(track, NodePath("%s:%s" % [skel_path, bone_name]))
	anim.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
	for k in keys:
		anim.track_insert_key(track, float(k[0]), k[1])
	return track


func _q(bone_name: String, euler_deg: Vector3) -> Quaternion:
	var offset := Quaternion.from_euler(Vector3(
		deg_to_rad(euler_deg.x),
		deg_to_rad(euler_deg.y),
		deg_to_rad(euler_deg.z)
	))
	return _rest_rot(bone_name) * offset


func _build_pose_anim(skel_path: String, length: float, hips_pos: Array, rot_offsets: Dictionary) -> Animation:
	# Full-skeleton clip: every bone gets a rotation track so blending from
	# walk/run never leaves stale limb poses behind.
	var a := Animation.new()
	a.length = length
	_pos_track(a, skel_path, "Hips", hips_pos)
	for i in range(skeleton.get_bone_count()):
		var bn := skeleton.get_bone_name(i)
		var keys: Array = []
		if rot_offsets.has(bn):
			var source: Array = rot_offsets[bn]
			for k in source:
				keys.append([float(k[0]), _q(bn, k[1] as Vector3)])
		else:
			keys = [[0.0, _rest_rot(bn)], [length, _rest_rot(bn)]]
		_rot_track(a, skel_path, bn, keys)
	return a


func _build_idle_anim(skel_path: String) -> Animation:
	# AAA idle: relaxed natural stance, arms close to body, subtle breathing and weight shift.
	return _build_pose_anim(skel_path, 2.8, [
		[0.0, _rest_pos("Hips") + Vector3(0.0, -0.15, 0.0)],
		[0.7, _rest_pos("Hips") + Vector3(0.45, -0.45, 0.05)],
		[1.4, _rest_pos("Hips") + Vector3(0.0, -0.10, 0.0)],
		[2.1, _rest_pos("Hips") + Vector3(-0.45, -0.45, 0.05)],
		[2.8, _rest_pos("Hips") + Vector3(0.0, -0.15, 0.0)]
	], {
		# Breathing / posture: chest opens slightly on inhale, settles on exhale.
		"Spine": [[0.0, Vector3(-0.4, 0.0, -0.3)], [0.7, Vector3(-0.8, 0.5, -0.6)], [1.4, Vector3(-0.3, 0.0, 0.0)], [2.1, Vector3(-0.8, -0.5, 0.6)], [2.8, Vector3(-0.4, 0.0, 0.3)]],
		"Spine01": [[0.0, Vector3(0.6, 0.0, 0.0)], [0.7, Vector3(1.4, 0.6, -0.5)], [1.4, Vector3(0.5, 0.0, 0.0)], [2.1, Vector3(1.4, -0.6, 0.5)], [2.8, Vector3(0.6, 0.0, 0.0)]],
		"Spine02": [[0.0, Vector3(0.8, 0.0, 0.0)], [0.7, Vector3(1.8, 0.8, -0.6)], [1.4, Vector3(0.7, 0.0, 0.0)], [2.1, Vector3(1.8, -0.8, 0.6)], [2.8, Vector3(0.8, 0.0, 0.0)]],
		"neck": [[0.0, Vector3(-0.5, 0.0, 0.0)], [0.7, Vector3(-0.9, -0.8, 0.0)], [1.4, Vector3(-0.4, 0.0, 0.0)], [2.1, Vector3(-0.9, 0.8, 0.0)], [2.8, Vector3(-0.5, 0.0, 0.0)]],
		"Head": [[0.0, Vector3(-0.8, 0.0, 0.0)], [0.7, Vector3(-1.6, 1.2, 0.4)], [1.4, Vector3(-0.6, 0.0, 0.0)], [2.1, Vector3(-1.6, -1.2, -0.4)], [2.8, Vector3(-0.8, 0.0, 0.0)]],

		# Shoulders/arms: close to torso, elbows bent, hands resting naturally by thighs.
		"LeftShoulder": [[0.0, Vector3(0.0, 0.0, -0.8)], [0.7, Vector3(0.4, 0.0, -1.6)], [1.4, Vector3(0.0, 0.0, -0.8)], [2.1, Vector3(-0.2, 0.0, -1.0)], [2.8, Vector3(0.0, 0.0, -0.8)]],
		"RightShoulder": [[0.0, Vector3(0.0, 0.0, 0.8)], [0.7, Vector3(-0.2, 0.0, 1.0)], [1.4, Vector3(0.0, 0.0, 0.8)], [2.1, Vector3(0.4, 0.0, 1.6)], [2.8, Vector3(0.0, 0.0, 0.8)]],
		"LeftArm": [[0.0, Vector3(2.0, 0.0, -19.0)], [0.7, Vector3(3.0, 0.0, -19.8)], [1.4, Vector3(2.2, 0.0, -19.0)], [2.1, Vector3(1.4, 0.0, -18.4)], [2.8, Vector3(2.0, 0.0, -19.0)]],
		"RightArm": [[0.0, Vector3(2.0, 0.0, 19.0)], [0.7, Vector3(1.4, 0.0, 18.4)], [1.4, Vector3(2.2, 0.0, 19.0)], [2.1, Vector3(3.0, 0.0, 19.8)], [2.8, Vector3(2.0, 0.0, 19.0)]],
		"LeftForeArm": [[0.0, Vector3(-12.0, 2.0, 0.0)], [0.7, Vector3(-13.0, 2.2, 0.0)], [1.4, Vector3(-12.2, 2.0, 0.0)], [2.1, Vector3(-11.2, 1.8, 0.0)], [2.8, Vector3(-12.0, 2.0, 0.0)]],
		"RightForeArm": [[0.0, Vector3(-12.0, -2.0, 0.0)], [0.7, Vector3(-11.2, -1.8, 0.0)], [1.4, Vector3(-12.2, -2.0, 0.0)], [2.1, Vector3(-13.0, -2.2, 0.0)], [2.8, Vector3(-12.0, -2.0, 0.0)]],
		"LeftHand": [[0.0, Vector3(0.0, 0.0, 1.5)], [0.7, Vector3(0.5, 0.0, 2.0)], [1.4, Vector3(0.0, 0.0, 1.2)], [2.1, Vector3(-0.2, 0.0, 1.0)], [2.8, Vector3(0.0, 0.0, 1.5)]],
		"RightHand": [[0.0, Vector3(0.0, 0.0, -1.5)], [0.7, Vector3(-0.2, 0.0, -1.0)], [1.4, Vector3(0.0, 0.0, -1.2)], [2.1, Vector3(0.5, 0.0, -2.0)], [2.8, Vector3(0.0, 0.0, -1.5)]],

		# Subtle weight shift through hips/legs (no popping).
		"LeftUpLeg": [[0.0, Vector3(0.4, 0.0, 0.3)], [0.7, Vector3(1.0, 0.0, 0.8)], [1.4, Vector3(0.3, 0.0, 0.0)], [2.1, Vector3(-0.2, 0.0, -0.4)], [2.8, Vector3(0.4, 0.0, 0.3)]],
		"RightUpLeg": [[0.0, Vector3(0.4, 0.0, -0.3)], [0.7, Vector3(-0.2, 0.0, 0.4)], [1.4, Vector3(0.3, 0.0, 0.0)], [2.1, Vector3(1.0, 0.0, -0.8)], [2.8, Vector3(0.4, 0.0, -0.3)]],
		"LeftLeg": [[0.0, Vector3(-0.6, 0.0, 0.0)], [0.7, Vector3(-1.4, 0.0, 0.0)], [1.4, Vector3(-0.4, 0.0, 0.0)], [2.1, Vector3(0.2, 0.0, 0.0)], [2.8, Vector3(-0.6, 0.0, 0.0)]],
		"RightLeg": [[0.0, Vector3(-0.6, 0.0, 0.0)], [0.7, Vector3(0.2, 0.0, 0.0)], [1.4, Vector3(-0.4, 0.0, 0.0)], [2.1, Vector3(-1.4, 0.0, 0.0)], [2.8, Vector3(-0.6, 0.0, 0.0)]],
		"LeftFoot": [[0.0, Vector3(0.2, 0.0, 0.0)], [0.7, Vector3(0.4, 0.0, 0.0)], [1.4, Vector3(0.1, 0.0, 0.0)], [2.1, Vector3(-0.1, 0.0, 0.0)], [2.8, Vector3(0.2, 0.0, 0.0)]],
		"RightFoot": [[0.0, Vector3(0.2, 0.0, 0.0)], [0.7, Vector3(-0.1, 0.0, 0.0)], [1.4, Vector3(0.1, 0.0, 0.0)], [2.1, Vector3(0.4, 0.0, 0.0)], [2.8, Vector3(0.2, 0.0, 0.0)]]
	})


func _build_jump_start_anim(skel_path: String) -> Animation:
	# AAA takeoff: short knee load, forward lean, natural arm drive and leg extension.
	# Compressed to 0.16s so push-off lines up with leaving the ground.
	return _build_pose_anim(skel_path, 0.16, [
		[0.0, _rest_pos("Hips") + Vector3(0.0, -0.1, 0.0)],
		[0.05, _rest_pos("Hips") + Vector3(0.0, -1.8, 0.4)],
		[0.10, _rest_pos("Hips") + Vector3(0.0, -3.2, 0.8)],
		[0.16, _rest_pos("Hips") + Vector3(0.0, 0.2, 0.1)]
	], {
		"Spine": [[0.0, Vector3(0.0, 0.0, 0.0)], [0.05, Vector3(3.0, 0.0, 0.0)], [0.10, Vector3(6.0, 0.0, 0.0)], [0.16, Vector3(-1.0, 0.0, 0.0)]],
		"Spine01": [[0.0, Vector3.ZERO], [0.05, Vector3(2.0, 0.0, 0.0)], [0.10, Vector3(4.5, 0.0, 0.0)], [0.16, Vector3(-1.0, 0.0, 0.0)]],
		"Spine02": [[0.0, Vector3.ZERO], [0.05, Vector3(1.5, 0.0, 0.0)], [0.10, Vector3(3.5, 0.0, 0.0)], [0.16, Vector3(-1.0, 0.0, 0.0)]],
		"neck": [[0.0, Vector3.ZERO], [0.10, Vector3(1.5, 0.0, 0.0)], [0.16, Vector3(-1.0, 0.0, 0.0)]],
		"Head": [[0.0, Vector3(-0.5, 0.0, 0.0)], [0.05, Vector3(1.5, 0.0, 0.0)], [0.10, Vector3(3.0, 0.0, 0.0)], [0.16, Vector3(-2.5, 0.0, 0.0)]],

		# Arms: minimal backswing, then drive forward/up for momentum (never behind back).
		"LeftShoulder": [[0.0, Vector3(0.0, 0.0, -0.8)], [0.05, Vector3(0.3, 0.0, -1.0)], [0.10, Vector3(0.8, 0.0, -1.6)], [0.16, Vector3(-0.6, 0.0, -1.0)]],
		"RightShoulder": [[0.0, Vector3(0.0, 0.0, 0.8)], [0.05, Vector3(0.3, 0.0, 1.0)], [0.10, Vector3(0.8, 0.0, 1.6)], [0.16, Vector3(-0.6, 0.0, 1.0)]],
		"LeftArm": [[0.0, Vector3(2.0, 0.0, -19.0)], [0.05, Vector3(-2.0, 0.0, -18.0)], [0.10, Vector3(-6.0, 0.0, -17.0)], [0.16, Vector3(22.0, 0.0, -14.0)]],
		"RightArm": [[0.0, Vector3(2.0, 0.0, 19.0)], [0.05, Vector3(-2.0, 0.0, 18.0)], [0.10, Vector3(-6.0, 0.0, 17.0)], [0.16, Vector3(22.0, 0.0, 14.0)]],
		"LeftForeArm": [[0.0, Vector3(-12.0, 2.0, 0.0)], [0.05, Vector3(-10.0, 2.0, 0.0)], [0.10, Vector3(-14.0, 2.0, 0.0)], [0.16, Vector3(-16.0, 2.0, 0.0)]],
		"RightForeArm": [[0.0, Vector3(-12.0, -2.0, 0.0)], [0.05, Vector3(-10.0, -2.0, 0.0)], [0.10, Vector3(-14.0, -2.0, 0.0)], [0.16, Vector3(-16.0, -2.0, 0.0)]],
		"LeftHand": [[0.0, Vector3(0.0, 0.0, 1.5)], [0.10, Vector3(0.0, 0.0, 2.0)], [0.16, Vector3(0.0, 0.0, 3.0)]],
		"RightHand": [[0.0, Vector3(0.0, 0.0, -1.5)], [0.10, Vector3(0.0, 0.0, -2.0)], [0.16, Vector3(0.0, 0.0, -3.0)]],

		# Legs: load then coordinated extension through the toes.
		"LeftUpLeg": [[0.0, Vector3(0.4, 0.0, 0.2)], [0.05, Vector3(-8.0, 0.0, 0.6)], [0.10, Vector3(-16.0, 0.0, 1.0)], [0.16, Vector3(6.0, 0.0, 0.6)]],
		"RightUpLeg": [[0.0, Vector3(0.4, 0.0, -0.2)], [0.05, Vector3(-8.0, 0.0, -0.6)], [0.10, Vector3(-16.0, 0.0, -1.0)], [0.16, Vector3(6.0, 0.0, -0.6)]],
		"LeftLeg": [[0.0, Vector3(-0.6, 0.0, 0.0)], [0.05, Vector3(10.0, 0.0, 0.0)], [0.10, Vector3(22.0, 0.0, 0.0)], [0.16, Vector3(4.0, 0.0, 0.0)]],
		"RightLeg": [[0.0, Vector3(-0.6, 0.0, 0.0)], [0.05, Vector3(10.0, 0.0, 0.0)], [0.10, Vector3(22.0, 0.0, 0.0)], [0.16, Vector3(4.0, 0.0, 0.0)]],
		"LeftFoot": [[0.0, Vector3(0.2, 0.0, 0.0)], [0.05, Vector3(-3.0, 0.0, 0.0)], [0.10, Vector3(-8.0, 0.0, 0.0)], [0.16, Vector3(-10.0, 0.0, 0.0)]],
		"RightFoot": [[0.0, Vector3(0.2, 0.0, 0.0)], [0.05, Vector3(-3.0, 0.0, 0.0)], [0.10, Vector3(-8.0, 0.0, 0.0)], [0.16, Vector3(-10.0, 0.0, 0.0)]]
	})


func _build_jump_air_anim(skel_path: String) -> Animation:
	# AAA airborne: stable athletic pose, arms raised naturally (not behind), slight hang-time motion.
	return _build_pose_anim(skel_path, 0.9, [
		[0.0, _rest_pos("Hips") + Vector3(0.0, 0.4, -0.1)],
		[0.225, _rest_pos("Hips") + Vector3(0.0, 0.9, -0.2)],
		[0.45, _rest_pos("Hips") + Vector3(0.0, 0.5, -0.1)],
		[0.675, _rest_pos("Hips") + Vector3(0.0, 0.8, -0.2)],
		[0.9, _rest_pos("Hips") + Vector3(0.0, 0.4, -0.1)]
	], {
		"Spine": [[0.0, Vector3(-2.5, 0.0, 0.0)], [0.225, Vector3(-4.0, 0.3, -0.3)], [0.45, Vector3(-2.0, 0.0, 0.0)], [0.675, Vector3(-3.5, -0.3, 0.3)], [0.9, Vector3(-2.5, 0.0, 0.0)]],
		"Spine01": [[0.0, Vector3(-1.5, 0.0, 0.0)], [0.225, Vector3(-2.5, 0.3, -0.2)], [0.45, Vector3(-1.0, 0.0, 0.0)], [0.675, Vector3(-2.2, -0.3, 0.2)], [0.9, Vector3(-1.5, 0.0, 0.0)]],
		"Spine02": [[0.0, Vector3(-1.0, 0.0, 0.0)], [0.225, Vector3(-1.8, 0.4, -0.3)], [0.45, Vector3(-0.8, 0.0, 0.0)], [0.675, Vector3(-1.6, -0.4, 0.3)], [0.9, Vector3(-1.0, 0.0, 0.0)]],
		"neck": [[0.0, Vector3(-1.0, 0.0, 0.0)], [0.45, Vector3(-0.5, 0.0, 0.0)], [0.9, Vector3(-1.0, 0.0, 0.0)]],
		"Head": [[0.0, Vector3(-2.5, 0.0, 0.0)], [0.225, Vector3(-3.5, 0.6, 0.0)], [0.45, Vector3(-2.0, 0.0, 0.0)], [0.675, Vector3(-3.2, -0.6, 0.0)], [0.9, Vector3(-2.5, 0.0, 0.0)]],

		# Arms: lifted for balance, elbows bent, never behind torso.
		"LeftShoulder": [[0.0, Vector3(0.0, 0.0, -1.2)], [0.45, Vector3(0.0, 0.0, -1.8)], [0.9, Vector3(0.0, 0.0, -1.2)]],
		"RightShoulder": [[0.0, Vector3(0.0, 0.0, 1.2)], [0.45, Vector3(0.0, 0.0, 1.8)], [0.9, Vector3(0.0, 0.0, 1.2)]],
		"LeftArm": [[0.0, Vector3(16.0, 0.0, -14.0)], [0.225, Vector3(20.0, 0.0, -15.0)], [0.45, Vector3(14.0, 0.0, -13.0)], [0.675, Vector3(18.0, 0.0, -14.0)], [0.9, Vector3(16.0, 0.0, -14.0)]],
		"RightArm": [[0.0, Vector3(16.0, 0.0, 14.0)], [0.225, Vector3(20.0, 0.0, 15.0)], [0.45, Vector3(14.0, 0.0, 13.0)], [0.675, Vector3(18.0, 0.0, 14.0)], [0.9, Vector3(16.0, 0.0, 14.0)]],
		"LeftForeArm": [[0.0, Vector3(-18.0, 1.5, 0.0)], [0.45, Vector3(-22.0, 1.5, 0.0)], [0.9, Vector3(-18.0, 1.5, 0.0)]],
		"RightForeArm": [[0.0, Vector3(-18.0, -1.5, 0.0)], [0.45, Vector3(-22.0, -1.5, 0.0)], [0.9, Vector3(-18.0, -1.5, 0.0)]],
		"LeftHand": [[0.0, Vector3(0.0, 0.0, 2.0)], [0.45, Vector3(0.0, 0.0, 1.0)], [0.9, Vector3(0.0, 0.0, 2.0)]],
		"RightHand": [[0.0, Vector3(0.0, 0.0, -2.0)], [0.45, Vector3(0.0, 0.0, -1.0)], [0.9, Vector3(0.0, 0.0, -2.0)]],

		# Legs: one slightly forward, one slightly back for natural airborne balance.
		"LeftUpLeg": [[0.0, Vector3(-8.0, 0.0, 1.0)], [0.225, Vector3(-12.0, 0.0, 1.5)], [0.45, Vector3(-7.0, 0.0, 1.0)], [0.675, Vector3(-10.0, 0.0, 1.2)], [0.9, Vector3(-8.0, 0.0, 1.0)]],
		"RightUpLeg": [[0.0, Vector3(-4.0, 0.0, -1.0)], [0.225, Vector3(-7.0, 0.0, -1.5)], [0.45, Vector3(-3.0, 0.0, -1.0)], [0.675, Vector3(-6.0, 0.0, -1.2)], [0.9, Vector3(-4.0, 0.0, -1.0)]],
		"LeftLeg": [[0.0, Vector3(14.0, 0.0, 0.0)], [0.225, Vector3(20.0, 0.0, 0.0)], [0.45, Vector3(12.0, 0.0, 0.0)], [0.675, Vector3(18.0, 0.0, 0.0)], [0.9, Vector3(14.0, 0.0, 0.0)]],
		"RightLeg": [[0.0, Vector3(10.0, 0.0, 0.0)], [0.225, Vector3(14.0, 0.0, 0.0)], [0.45, Vector3(8.0, 0.0, 0.0)], [0.675, Vector3(12.0, 0.0, 0.0)], [0.9, Vector3(10.0, 0.0, 0.0)]],
		"LeftFoot": [[0.0, Vector3(6.0, 0.0, 0.0)], [0.45, Vector3(9.0, 0.0, 0.0)], [0.9, Vector3(6.0, 0.0, 0.0)]],
		"RightFoot": [[0.0, Vector3(4.0, 0.0, 0.0)], [0.45, Vector3(7.0, 0.0, 0.0)], [0.9, Vector3(4.0, 0.0, 0.0)]]
	})


func _build_jump_land_anim(skel_path: String, impact: float = 1.0) -> Animation:
	# AAA landing: foot contact, knee flex to absorb impact, forward weight catch, balance arms.
	# impact scales compression for soft vs hard landings.
	var drop := -3.4 * impact
	var knee := 30.0 * impact
	var forward := 10.0 * impact
	return _build_pose_anim(skel_path, 0.26 + 0.06 * impact, [
		[0.0, _rest_pos("Hips") + Vector3(0.0, -0.4, 0.1)],
		[0.06, _rest_pos("Hips") + Vector3(0.0, drop, 0.7 * impact)],
		[0.14, _rest_pos("Hips") + Vector3(0.0, drop * 0.62, 0.4 * impact)],
		[0.26 + 0.06 * impact, _rest_pos("Hips") + Vector3(0.0, -0.5, 0.05)]
	], {
		"Spine": [[0.0, Vector3(1.0, 0.0, 0.0)], [0.06, Vector3(3.5 + forward, 0.0, 0.0)], [0.14, Vector3(2.0 + forward * 0.6, 0.0, 0.0)], [0.26 + 0.06 * impact, Vector3(0.5, 0.0, 0.0)]],
		"Spine01": [[0.0, Vector3(1.0, 0.0, 0.0)], [0.06, Vector3(2.5 + forward * 0.8, 0.0, 0.0)], [0.14, Vector3(1.5 + forward * 0.5, 0.0, 0.0)], [0.26 + 0.06 * impact, Vector3(0.5, 0.0, 0.0)]],
		"Spine02": [[0.0, Vector3(0.5, 0.0, 0.0)], [0.06, Vector3(2.0 + forward * 0.5, 0.0, 0.0)], [0.14, Vector3(1.2 + forward * 0.3, 0.0, 0.0)], [0.26 + 0.06 * impact, Vector3(0.2, 0.0, 0.0)]],
		"neck": [[0.0, Vector3(-0.5, 0.0, 0.0)], [0.06, Vector3(2.0 * impact, 0.0, 0.0)], [0.26 + 0.06 * impact, Vector3(-0.2, 0.0, 0.0)]],
		"Head": [[0.0, Vector3(-1.0, 0.0, 0.0)], [0.06, Vector3(2.5 * impact, 0.0, 0.0)], [0.14, Vector3(1.0 * impact, 0.0, 0.0)], [0.26 + 0.06 * impact, Vector3(-0.5, 0.0, 0.0)]],

		# Arms swing slightly forward/out to balance, elbows soft.
		"LeftShoulder": [[0.0, Vector3(0.0, 0.0, -1.0)], [0.06, Vector3(1.0, 0.0, -1.4 * impact)], [0.26 + 0.06 * impact, Vector3(0.0, 0.0, -0.8)]],
		"RightShoulder": [[0.0, Vector3(0.0, 0.0, 1.0)], [0.06, Vector3(1.0, 0.0, 1.4 * impact)], [0.26 + 0.06 * impact, Vector3(0.0, 0.0, 0.8)]],
		"LeftArm": [[0.0, Vector3(10.0, 0.0, -15.0)], [0.06, Vector3(8.0 + 4.0 * impact, 0.0, -14.0)], [0.14, Vector3(6.0, 0.0, -15.0)], [0.26 + 0.06 * impact, Vector3(4.0, 0.0, -17.0)]],
		"RightArm": [[0.0, Vector3(10.0, 0.0, 15.0)], [0.06, Vector3(8.0 + 4.0 * impact, 0.0, 14.0)], [0.14, Vector3(6.0, 0.0, 15.0)], [0.26 + 0.06 * impact, Vector3(4.0, 0.0, 17.0)]],
		"LeftForeArm": [[0.0, Vector3(-14.0, 1.5, 0.0)], [0.06, Vector3(-10.0, 1.5, 0.0)], [0.26 + 0.06 * impact, Vector3(-12.0, 1.8, 0.0)]],
		"RightForeArm": [[0.0, Vector3(-14.0, -1.5, 0.0)], [0.06, Vector3(-10.0, -1.5, 0.0)], [0.26 + 0.06 * impact, Vector3(-12.0, -1.8, 0.0)]],
		"LeftHand": [[0.0, Vector3.ZERO], [0.06, Vector3(0.0, 0.0, 2.0)], [0.26 + 0.06 * impact, Vector3.ZERO]],
		"RightHand": [[0.0, Vector3.ZERO], [0.06, Vector3(0.0, 0.0, -2.0)], [0.26 + 0.06 * impact, Vector3.ZERO]],

		# Knees absorb impact, feet settle flat.
		"LeftUpLeg": [[0.0, Vector3(-5.0, 0.0, 0.5)], [0.06, Vector3(-14.0 - 8.0 * impact, 0.0, 1.0)], [0.14, Vector3(-10.0 - 4.0 * impact, 0.0, 0.8)], [0.26 + 0.06 * impact, Vector3(-2.0, 0.0, 0.2)]],
		"RightUpLeg": [[0.0, Vector3(-5.0, 0.0, -0.5)], [0.06, Vector3(-14.0 - 8.0 * impact, 0.0, -1.0)], [0.14, Vector3(-10.0 - 4.0 * impact, 0.0, -0.8)], [0.26 + 0.06 * impact, Vector3(-2.0, 0.0, -0.2)]],
		"LeftLeg": [[0.0, Vector3(9.0, 0.0, 0.0)], [0.06, Vector3(18.0 + knee, 0.0, 0.0)], [0.14, Vector3(14.0 + knee * 0.6, 0.0, 0.0)], [0.26 + 0.06 * impact, Vector3(2.0, 0.0, 0.0)]],
		"RightLeg": [[0.0, Vector3(9.0, 0.0, 0.0)], [0.06, Vector3(18.0 + knee, 0.0, 0.0)], [0.14, Vector3(14.0 + knee * 0.6, 0.0, 0.0)], [0.26 + 0.06 * impact, Vector3(2.0, 0.0, 0.0)]],
		"LeftFoot": [[0.0, Vector3(2.0, 0.0, 0.0)], [0.06, Vector3(-6.0 * impact, 0.0, 0.0)], [0.26 + 0.06 * impact, Vector3(0.5, 0.0, 0.0)]],
		"RightFoot": [[0.0, Vector3(2.0, 0.0, 0.0)], [0.06, Vector3(-6.0 * impact, 0.0, 0.0)], [0.26 + 0.06 * impact, Vector3(0.5, 0.0, 0.0)]]
	})


func _build_jump_end_anim(skel_path: String) -> Animation:
	# Recovery: settle weight and land exactly on the idle resting pose (no snap).
	return _build_pose_anim(skel_path, 0.28, [
		[0.0, _rest_pos("Hips") + Vector3(0.0, -1.2, 0.2)],
		[0.14, _rest_pos("Hips") + Vector3(0.0, -0.45, 0.05)],
		[0.28, _rest_pos("Hips") + Vector3(0.0, -0.15, 0.0)]
	], {
		"Spine02": [[0.0, Vector3(2.5, 0.0, 0.0)], [0.14, Vector3(1.5, 0.0, 0.0)], [0.28, Vector3(0.8, 0.0, 0.0)]],
		"Spine01": [[0.0, Vector3(2.0, 0.0, 0.0)], [0.14, Vector3(1.2, 0.0, 0.0)], [0.28, Vector3(0.6, 0.0, 0.0)]],
		"Spine": [[0.0, Vector3(3.0, 0.0, 0.0)], [0.14, Vector3(1.2, 0.0, -0.1)], [0.28, Vector3(-0.4, 0.0, -0.3)]],
		"neck": [[0.0, Vector3(0.5, 0.0, 0.0)], [0.14, Vector3(-0.2, 0.0, 0.0)], [0.28, Vector3(-0.5, 0.0, 0.0)]],
		"Head": [[0.0, Vector3(-1.5, 0.0, 0.0)], [0.14, Vector3(-1.0, 0.0, 0.0)], [0.28, Vector3(-0.8, 0.0, 0.0)]],
		"LeftShoulder": [[0.0, Vector3(0.0, 0.0, -1.0)], [0.28, Vector3(0.0, 0.0, -0.8)]],
		"RightShoulder": [[0.0, Vector3(0.0, 0.0, 1.0)], [0.28, Vector3(0.0, 0.0, 0.8)]],
		"LeftArm": [[0.0, Vector3(4.0, 0.0, -17.0)], [0.14, Vector3(3.0, 0.0, -18.0)], [0.28, Vector3(2.0, 0.0, -19.0)]],
		"RightArm": [[0.0, Vector3(4.0, 0.0, 17.0)], [0.14, Vector3(3.0, 0.0, 18.0)], [0.28, Vector3(2.0, 0.0, 19.0)]],
		"LeftForeArm": [[0.0, Vector3(-10.0, 1.8, 0.0)], [0.14, Vector3(-11.0, 1.9, 0.0)], [0.28, Vector3(-12.0, 2.0, 0.0)]],
		"RightForeArm": [[0.0, Vector3(-10.0, -1.8, 0.0)], [0.14, Vector3(-11.0, -1.9, 0.0)], [0.28, Vector3(-12.0, -2.0, 0.0)]],
		"LeftHand": [[0.0, Vector3.ZERO], [0.28, Vector3(0.0, 0.0, 1.5)]],
		"RightHand": [[0.0, Vector3.ZERO], [0.28, Vector3(0.0, 0.0, -1.5)]],
		"LeftUpLeg": [[0.0, Vector3(-2.0, 0.0, 0.2)], [0.14, Vector3(0.0, 0.0, 0.3)], [0.28, Vector3(0.4, 0.0, 0.3)]],
		"RightUpLeg": [[0.0, Vector3(-2.0, 0.0, -0.2)], [0.14, Vector3(0.0, 0.0, -0.3)], [0.28, Vector3(0.4, 0.0, -0.3)]],
		"LeftLeg": [[0.0, Vector3(2.0, 0.0, 0.0)], [0.14, Vector3(-0.2, 0.0, 0.0)], [0.28, Vector3(-0.6, 0.0, 0.0)]],
		"RightLeg": [[0.0, Vector3(2.0, 0.0, 0.0)], [0.14, Vector3(-0.2, 0.0, 0.0)], [0.28, Vector3(-0.6, 0.0, 0.0)]],
		"LeftFoot": [[0.0, Vector3(0.5, 0.0, 0.0)], [0.14, Vector3(0.3, 0.0, 0.0)], [0.28, Vector3(0.2, 0.0, 0.0)]],
		"RightFoot": [[0.0, Vector3(0.5, 0.0, 0.0)], [0.14, Vector3(0.3, 0.0, 0.0)], [0.28, Vector3(0.2, 0.0, 0.0)]]
	})


func _play_anim(anim_name: String, blend: float = -1.0) -> void:
	if anim_player == null or not anim_player.has_animation(anim_name):
		return
	if anim_player.current_animation == anim_name and anim_player.is_playing():
		return
	anim_player.play(anim_name, blend)


func _set_anim_state(new_state: String) -> void:
	if _anim_state == new_state:
		return
	_anim_state = new_state
	if new_state == "jump_land" or new_state == "jump_end":
		var clip := _landing_clip() if new_state == "jump_land" else "jump_end"
		_land_recover_timer = anim_player.get_animation(clip).length if anim_player.has_animation(clip) else 0.28


func _animate() -> void:
	if anim_player == null:
		return

	var ground_speed := Vector2(velocity.x, velocity.z).length()
	var moving := ground_speed > 0.65
	var delta := get_physics_process_delta_time()

	# Jump/fall state transitions driven by physics time (robust across clip switches).
	if not is_on_floor():
		_airborne_time += delta
		_land_recover_timer = 0.0
		if _anim_state == "jump_start":
			_jump_takeoff_timer -= delta
			if _jump_takeoff_timer <= 0.0:
				_set_anim_state("jump")
		elif _anim_state != "jump":
			_set_anim_state("jump")
		_was_on_floor = false
	else:
		if not _was_on_floor:
			# Landed: impact intensity comes from fall speed for soft/hard landings.
			_landing_impact = clampf((-_last_vertical_speed - 3.5) / 5.0, 0.65, 1.55)
			_airborne_time = 0.0
			_jump_takeoff_timer = 0.0
			_set_anim_state("jump_land")
		_was_on_floor = true

		match _anim_state:
			"jump_land", "jump_end":
				_land_recover_timer -= delta
				if _land_recover_timer <= 0.0:
					_set_anim_state("jump_end" if _anim_state == "jump_land" else _locomotion_state(moving))
			"jump_start":
				_jump_takeoff_timer -= delta
				if _jump_takeoff_timer <= 0.0:
					_set_anim_state(_locomotion_state(moving))
			"jump":
				# Fallback if floor contact was detected late.
				_set_anim_state("jump_land")
			_:
				_set_anim_state(_locomotion_state(moving))

	# Smooth locomotion playback speed for natural idle -> walk -> run -> sprint transitions.
	_update_playback_speed(delta, ground_speed)

	# Select animation for current state.
	match _anim_state:
		"jump_start":
			_play_anim("jump_start", jump_blend_time)
		"jump":
			_play_anim("jump", 0.16)
		"jump_land":
			_play_anim(_landing_clip(), land_blend_time)
		"jump_end":
			_play_anim("jump_end", 0.18)
		"run":
			_play_anim("run", run_blend_time)
		"walk":
			_play_anim("walk", walk_blend_time)
		_:
			if anim_player.has_animation("idle"):
				_play_anim("idle", idle_blend_time)
			elif anim_player.is_playing():
				anim_player.stop()
				if skeleton != null:
					skeleton.reset_bone_poses()


func _update_playback_speed(delta: float, ground_speed: float) -> void:
	if anim_player == null:
		return
	var target := 1.0
	match _anim_state:
		"walk":
			target = clampf(ground_speed / maxf(speed, 0.01), 0.85, 1.05)
		"run":
			target = clampf(ground_speed / maxf(sprint_speed * 0.72, 0.01), 0.95, 1.28)
	anim_player.speed_scale = lerpf(anim_player.speed_scale, target, clampf(delta * 8.0, 0.0, 1.0))


func _locomotion_state(moving: bool) -> String:
	if not moving:
		return "idle"
	return "run" if is_sprinting else "walk"


func _landing_clip() -> String:
	return "jump_land_hard" if _landing_impact >= 1.15 else "jump_land"

# =============================================================
# THIRD-PERSON CAMERA BOB
# =============================================================

# =============================================================
# RESOURCE INTERACTION
# =============================================================

func _build_interaction_prompt() -> void:
	var layer := CanvasLayer.new()
	layer.name = "InteractionHUD"
	layer.layer = 5
	add_child(layer)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractPrompt"
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_prompt_panel)
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -170.0
	_prompt_panel.offset_right = 170.0
	_prompt_panel.offset_top = -110.0
	_prompt_panel.offset_bottom = -68.0

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.045, 0.04, 0.82)
	style.border_color = Color(0.62, 0.48, 0.28, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	_prompt_panel.add_theme_stylebox_override("panel", style)

	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.add_theme_font_size_override("font_size", 18)
	_prompt_label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.82, 1.0))
	_prompt_panel.add_child(_prompt_label)

	_prompt_panel.visible = false


func _update_interaction_hud(delta: float) -> void:
	if _prompt_timer > 0.0:
		_prompt_timer -= delta

	if _inventory_is_open():
		_interact_target = null
		_prompt_panel.visible = false
		return

	_update_interact_target()

	if _interact_target != null and _prompt_timer <= 0.0:
		var text: String = str(_interact_target.call("get_interaction_text"))
		_prompt_label.text = "E  " + text

	_prompt_panel.visible = _interact_target != null or _prompt_timer > 0.0


func _update_interact_target() -> void:
	var best: Node = null
	var best_distance: float = interaction_range

	for node in get_tree().get_nodes_in_group("resource_nodes"):
		if not is_instance_valid(node):
			continue
		if not node.has_method("interact"):
			continue
		if int(node.get("uses_left")) <= 0:
			continue
		var distance := global_position.distance_to((node as Node3D).global_position)
		if distance <= best_distance:
			best = node
			best_distance = distance

	_interact_target = best


func _try_interact() -> void:
	if _inventory_is_open():
		return
	if _interact_target == null or not is_instance_valid(_interact_target):
		return

	var result: Dictionary = _interact_target.call("interact", self)
	_prompt_label.text = str(result.get("message", ""))
	_prompt_timer = prompt_duration
	_update_interact_target()
	_prompt_panel.visible = true


func _update_camera_bob(delta: float) -> void:

	if pivot == null:
		return

	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var target_offset: float = 0.0

	var should_bob := (
		is_on_floor()
		and horizontal_speed > 0.2
		and not _inventory_is_open()
	)

	if should_bob:
		var frequency := sprint_bob_frequency if is_sprinting else walk_bob_frequency
		var amplitude := sprint_bob_amplitude if is_sprinting else walk_bob_amplitude
		_camera_bob_phase += delta * TAU * frequency
		target_offset = sin(_camera_bob_phase) * amplitude
	else:
		_camera_bob_phase = 0.0

	var current_offset := pivot.position.y - _camera_pivot_base_position.y
	var blend := 1.0 - exp(-12.0 * delta)
	pivot.position.y = _camera_pivot_base_position.y + lerpf(current_offset, target_offset, blend)
