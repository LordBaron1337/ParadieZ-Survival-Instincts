
extends CharacterBody3D


# =============================================================
# EINSTELLUNGEN
# =============================================================

@export_group("Bewegung")
@export var speed: float = 5.0
@export var sprint_speed: float = 8.0
@export var crouch_speed: float = 0.95
@export var strafe_speed: float = 0.9
@export var walk_speed: float = 1.6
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
@export var crouch_blend_time: float = 0.14
@export var action_blend_time: float = 0.18


# =============================================================
# ANIMATIONSDATEN (Quaternius Universal Animation Library)
# =============================================================

const Retarget := preload("res://Scripts/QuaterniusAnimationHandler_final.gd")
const BAKED_ANIM_LIBRARY := "res://Entities/Player/Animations/PlayerAnimationLibrary.res"

# Locomotion / jump state -> clip name in the player AnimationPlayer.
const STATE_CLIPS := {
	"idle": "Idle",
	"walk": "Walk",
	"jog": "Jog_Fwd",
	"sprint": "Sprint",
	"strafe_left": "strafe_left",
	"strafe_right": "strafe_right",
	"crouch_down": "Crouch_Idle",
	"crouch_idle": "Crouch_Idle",
	"crouch_walk": "Crouch_Fwd",
	"crouch_up": "Idle",
	"jump_start": "Jump_Start",
	"jump": "Jump",
	"jump_land": "Jump_Land",
}
# Ground speed each locomotion clip is authored for at playback 1.0
# (measured from the planted foot of the retargeted clip).
const CLIP_GROUND_SPEED := {
	"walk": 0.9,
	"jog": 5.2,
	"sprint": 6.3,
	"crouch_walk": 0.55,
	"strafe_left": 0.65,
	"strafe_right": 0.65,
}
const CROUCH_TRANSITION_TIME := 0.3
const JUMP_LAND_CANCEL_TIME := 0.55

# Action keys for the remaining library clips.
# Stances stay active until the key is pressed again or the player moves:
#   J sit, K sword, L pistol, M spell, B fists (F attack, R aim, O alt attack, P reload).
# Loops toggle with the same key (or end when the player moves):
#   G dance, 1 talk, 2 torch, 3 driving, 4 push, 5 formal walk, 6 swim, T T-pose.
# One-shots play once and return to locomotion: U interact, X pick up, H hit chest,
#   Z hit head, Q roll, N roll (root motion clip), C kneeling fix, V death.
const ATTACK_KEY := KEY_F
const AIM_KEY := KEY_R
const ALT_ATTACK_KEY := KEY_O
const RELOAD_KEY := KEY_P
const STANCE_KEYS := {
	KEY_J: "sit",
	KEY_K: "sword",
	KEY_L: "pistol",
	KEY_M: "spell",
	KEY_B: "punch",
}
const STANCES := {
	"sit": {
		"enter": ["Sitting_Enter"],
		"idle": "Sitting_Idle",
		"move_loop": "Sitting_Talking",
		"exit": ["Sitting_Exit"],
		"cancel_on_move": false,
	},
	"sword": {
		"enter": [],
		"idle": "Sword_Idle",
		"attack": ["Sword_Attack"],
		"cancel_on_move": true,
	},
	"pistol": {
		"enter": [],
		"idle": "Pistol_Idle",
		"attack": ["Pistol_Shoot"],
		"aim_cycle": ["Pistol_Aim_Neutral", "Pistol_Aim_Up", "Pistol_Aim_Down", "Pistol_Idle"],
		"cancel_on_move": true,
	},
	"spell": {
		"enter": ["Spell_Simple_Enter"],
		"idle": "Spell_Simple_Idle",
		"attack": ["Spell_Simple_Shoot"],
		"exit": ["Spell_Simple_Exit"],
		"cancel_on_move": true,
	},
	"punch": {
		"enter": ["Punch_Enter"],
		"idle": "",
		"attack": ["Punch_Jab", "Punch_Cross"],
		"cancel_on_move": true,
	},
}
const LOOP_ACTION_KEYS := {
	KEY_G: "Dance",
	KEY_1: "Idle_Talking",
	KEY_2: "Idle_Torch",
	KEY_3: "Driving",
	KEY_4: "Push",
	KEY_5: "Walk_Formal",
	KEY_6: "Swim_Idle",
	KEY_T: "A_TPose",
}
const LOOP_ACTION_MOVE := {
	KEY_6: "Swim_Fwd",
}
const ONESHOT_ACTION_KEYS := {
	KEY_U: {"clip": "Interact", "cancel_on_move": true},
	KEY_X: {"clip": "PickUp_Table"},
	KEY_H: {"clip": "Hit_Chest"},
	KEY_Z: {"clip": "Hit_Head"},
	KEY_Q: {"clip": "Roll"},
	KEY_N: {"clip": "Roll_RM"},
	KEY_C: {"clip": "Fixing_Kneeling"},
	KEY_V: {"clip": "Death01", "hold": 0.8},
}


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
var _step_distance: float = 0.0

var _anim_state: String = "idle"
var _was_on_floor: bool = true
var _has_grounded: bool = false
var _jump_takeoff_timer: float = 0.0
var _crouch_wanted: bool = false
var _crouch_timer: float = 0.0
var _move_input: Vector2 = Vector2.ZERO
var _crouch_cam_offset: float = 0.0
var _land_recover_timer: float = 0.0
var _rest_poses: Dictionary = {}
var _rest_global_basis: Dictionary = {}

# Action / stance layer (library clips outside locomotion).
var _action_phase: String = ""
var _action_stance: String = ""
var _action_clip: String = ""
var _action_loop: String = ""
var _action_move_loop: String = ""
var _action_queue: Array = []
var _action_cancel_move: bool = true
var _action_hold: float = 0.0
var _action_hold_left: float = 0.0
var _action_step: int = 0
var _action_aim: int = 0

var _interact_target: Node = null
var _prompt_panel: PanelContainer = null
var _prompt_label: Label = null
var _prompt_timer: float = 0.0

# Multiplayer: true for network proxies of other players. They never read
# input or run their own physics; they follow network state instead.
var is_remote: bool = false
var remote_profile: Dictionary = {}

const NET_SYNC_INTERVAL: float = 0.05
var _net_send_timer: float = 0.0
var _net_has_state: bool = false
var _net_state_pos: Vector3 = Vector3.ZERO
var _net_state_yaw: float = 0.0
var _net_state_clip: String = ""
var _net_state_speed_scale: float = 1.0


# =============================================================
# START
# =============================================================

func _ready() -> void:
	if is_remote:
		_setup_remote_player()
		return

	_apply_customization()
	_build_interaction_prompt()
	_camera_pivot_base_position = pivot.position
	_start_game_audio()

	var gs := _get_game_settings()

	if gs:
		mouse_sensitivity = float(gs.mouse_sensitivity)

	if inventory_system == null:
		push_warning("InventorySystem wurde nicht als direktes Kind von Player gefunden.")

	_setup_extra_animations()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var cam := get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if cam != null:
		cam.current = true


# =============================================================
# MULTIPLAYER REMOTE PROXY
# =============================================================

func _setup_remote_player() -> void:
	_apply_customization(remote_profile)

	var cam := get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if cam != null:
		cam.current = false
		cam.set_process(false)
		cam.set_process_unhandled_input(false)

	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)

	if stats != null:
		stats.remove_from_group("player_stats")
		stats.set_process(false)
		stats.set_physics_process(false)

	if inventory_system != null:
		inventory_system.set_process(false)
		inventory_system.set_process_input(false)

	_setup_extra_animations()
	_build_name_tag()

	_net_state_pos = global_position
	_net_state_yaw = rotation.y


func _build_name_tag() -> void:
	var label := Label3D.new()
	label.name = "NameTag"
	label.text = str(remote_profile.get("name", "Survivor"))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.004
	label.font_size = 48
	label.outline_size = 10
	label.outline_modulate = Color(0.03, 0.035, 0.025, 0.9)
	label.no_depth_test = true
	label.position = Vector3(0.0, 2.2, 0.0)
	add_child(label)


func set_network_profile(profile: Dictionary) -> void:
	if not is_remote:
		return
	remote_profile = profile
	_apply_customization(remote_profile)
	var tag := get_node_or_null("NameTag") as Label3D
	if tag != null:
		tag.text = str(profile.get("name", "Survivor"))


func apply_network_state(state: Dictionary) -> void:
	if not is_remote:
		return

	var pos_value = state.get("pos", null)
	if pos_value is Vector3:
		_net_state_pos = pos_value
	_net_state_yaw = float(state.get("yaw", _net_state_yaw))
	_net_state_clip = str(state.get("clip", _net_state_clip))
	_net_state_speed_scale = clampf(float(state.get("speed_scale", 1.0)), 0.1, 3.0)

	if not _net_has_state:
		_net_has_state = true
		global_position = _net_state_pos
		rotation.y = _net_state_yaw

	if anim_player != null:
		if _net_state_clip != "" and _net_state_clip != anim_player.current_animation:
			if anim_player.has_animation(_net_state_clip):
				anim_player.play(_net_state_clip, 0.15)
		anim_player.speed_scale = _net_state_speed_scale


func _update_remote_player(delta: float) -> void:
	if not _net_has_state:
		return
	var weight := clampf(delta * 12.0, 0.0, 1.0)
	global_position = global_position.lerp(_net_state_pos, weight)
	rotation.y = lerp_angle(rotation.y, _net_state_yaw, weight)


func _net_send_tick(delta: float) -> void:
	if is_remote:
		return
	var network = get_node_or_null("/root/NetworkManager")
	if network == null or not network.get("online"):
		return
	_net_send_timer += delta
	if _net_send_timer < NET_SYNC_INTERVAL:
		return
	_net_send_timer = 0.0

	var clip := ""
	var speed_scale := 1.0
	if anim_player != null:
		clip = anim_player.current_animation
		speed_scale = anim_player.speed_scale

	network.call("send_local_state", {
		"pos": global_position,
		"yaw": rotation.y,
		"clip": clip,
		"speed_scale": speed_scale,
	})


# =============================================================
# GAME SETTINGS
# =============================================================

func _get_game_settings() -> Node:
	return get_node_or_null("/root/GameSettings")


# =============================================================
# CHARAKTERANPASSUNG
# =============================================================

func _apply_customization(profile: Dictionary = {}) -> void:
	if model == null:
		return

	var skin := Color(0.86, 0.72, 0.62, 1.0)
	var body_color := Color(0.2, 0.36, 0.52, 1.0)
	var visor_color := Color(0.08, 0.1, 0.14, 1.0)
	var accent_color := Color(0.18, 0.2, 0.24, 1.0)

	var source := profile if not profile.is_empty() else remote_profile
	if not source.is_empty():
		skin = source.get("skin", skin)
		body_color = source.get("body_color", body_color)
		visor_color = source.get("visor_color", visor_color)
		accent_color = source.get("accent_color", accent_color)
	else:
		var gs := _get_game_settings()
		if gs == null:
			return
		if gs.has_method("get_skin_color"):
			skin = gs.get_skin_color()
		body_color = gs.body_color
		visor_color = gs.visor_color
		accent_color = gs.accent_color

	var colors := {
		"jacket": body_color,
		"pants": body_color.darkened(0.12),
		"skin": skin,
		"visor": visor_color,
		"accent": accent_color,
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
	if is_remote:
		return

	# Das Inventar verwaltet seine eigene Eingabe.
	if _inventory_is_open():
		return

	# SPRINGEN: ausschließlich Leertaste.
	if event is InputEventKey:
		if event.physical_keycode == KEY_SPACE and event.pressed and not event.echo:
			if _action_stance == "sit":
				_stance_exit()
			elif not _action_is_active():
				_jump_requested = true
		# HOCKE: Strg schaltet die Hocke um (nur am Boden).
		if event.physical_keycode == KEY_CTRL and event.pressed and not event.echo:
			if _action_stance == "sit":
				_stance_exit()
			elif is_on_floor() and not _crouch_transition_locked() and not _action_is_active():
				_crouch_wanted = not _crouch_wanted
		# Aktions- und Stance-Tasten (weitere Bibliotheksclips).
		if event.pressed and not event.echo:
			_handle_action_key(event.physical_keycode)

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
	if is_remote:
		_update_remote_player(delta)
		return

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
	if is_remote:
		return

	_net_send_tick(delta)

	# Während das Inventar geöffnet ist:
	if _inventory_is_open():
		velocity = Vector3.ZERO
		is_sprinting = false
		_jump_requested = false
		_crouch_wanted = false
		_anim_state = "idle"
		_end_action()
		if anim_player != null:
			anim_player.speed_scale = 1.0
		_play_anim(STATE_CLIPS["idle"], idle_blend_time)
		move_and_slide()
		return

	# SCHWERKRAFT
	if not is_on_floor():
		velocity.y -= gravity * delta

	# SPRINGEN (nicht aus der Hocke heraus).
	if _jump_requested and is_on_floor() and not _crouch_wanted and not _anim_state.begins_with("crouch") and not _action_is_active():
		velocity.y = jump_velocity
		_anim_state = "jump_start"
		_jump_takeoff_timer = 0.14
		_land_recover_timer = 0.0
		_play_sfx("jump", 0.95, 1.05, -6.0)

	_jump_requested = false

	# BEWEGUNGSEINGABE
	var input_dir := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
        "move_down"
	)

	# Rohe Bewegungsrichtung merken (auch währen des Aufstehens für die Animationswahl).
	_move_input = input_dir

	# In der Hocke darf der Spieler langsam gehen. Nur während des Auf- oder
	# Abtauchens (crouch_down / crouch_up) steht er kurz still.
	if _anim_state == "crouch_down" or _anim_state == "crouch_up":
		input_dir = Vector2.ZERO

	# Während einer Aktion (Sitzen, Angriff, Emote ...) steht der Spieler still.
	if _action_is_active():
		input_dir = Vector2.ZERO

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
		and not _crouch_wanted
		and not _anim_state.begins_with("crouch")
	)

	is_sprinting = wants_sprint and stats.can_sprint()

	stats.update_stamina(is_sprinting, delta)

	if is_sprinting and not stats.can_sprint():
		is_sprinting = false

	# Seitliche Bewegung nutzt die eigenen Strafe-Zyklen mit passendem Tempo,
	# damit die plantenden Füße nicht rutschen.
	var strafe_input := (
		not _crouch_wanted
		and not _anim_state.begins_with("crouch")
		and absf(_move_input.x) > 0.6
		and absf(_move_input.x) > absf(_move_input.y) * 1.25
	)
	var walk_input := (
		not _crouch_wanted
		and not _anim_state.begins_with("crouch")
		and Input.is_action_pressed("walk")
		and not strafe_input
	)
	var current_speed := (
		crouch_speed if (_crouch_wanted or _anim_state.begins_with("crouch"))
		else (strafe_speed if (strafe_input or _anim_state.begins_with("strafe"))
		else (sprint_speed if is_sprinting
		else (walk_speed if walk_input else speed)))
	)

	# Abbremsen nie mit der kleinen Hock-Geschwindigkeit, damit der Spieler
	# beim Abtauchen oder Stehenbleiben schnell und sauber zur Ruhe kommt.
	var stop_speed := maxf(current_speed, speed)
	if direction.length() > 0.0:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
	else:
		velocity.x = move_toward(
			velocity.x,
			0.0,
			stop_speed
		)

		velocity.z = move_toward(
			velocity.z,
			0.0,
			stop_speed
		)

	move_and_slide()

	_update_footsteps(delta)
	_animate()


# =============================================================
# ANIMATION
# =============================================================

func _setup_extra_animations() -> void:
	if anim_player == null or skeleton == null:
		return

	_rest_poses.clear()
	_rest_global_basis.clear()
	for i in range(skeleton.get_bone_count()):
		var bone_name := skeleton.get_bone_name(i)
		var rest := skeleton.get_bone_rest(i)
		_rest_poses[bone_name] = {
			"pos": rest.origin,
			"rot": rest.basis.get_rotation_quaternion()
		}
		var parent_idx := skeleton.get_bone_parent(i)
		if parent_idx >= 0:
			var parent_name := skeleton.get_bone_name(parent_idx)
			_rest_global_basis[bone_name] = (_rest_global_basis[parent_name] as Basis) * rest.basis
		else:
			_rest_global_basis[bone_name] = rest.basis

	# Use the same track path root as imported clips.
	var skel_path := String(anim_player.root_node).trim_prefix("./")
	if skel_path == "" or skel_path == ".":
		skel_path = "Armature/Skeleton3D"
	# Imported clips use "Armature/Skeleton3D:Bone".
	# Ensure our path matches the actual skeleton relative to AnimationPlayer.
	var rel := String(anim_player.get_node(anim_player.root_node).get_path_to(skeleton)) if anim_player.has_node(anim_player.root_node) else ""
	if rel != "":
		skel_path = rel

	# 1. Retargeted Quaternius library clips (Idle, Walk, Jog_Fwd, Sprint, Crouch_*,
	#    Jump*, Sit*, Sword*, Pistol*, Spell*, Punch*, ...). They are pre-baked to
	#    BAKED_ANIM_LIBRARY; if that file is missing they are built once at load time
	#    from the clips in res://Godot (see Scripts/QuaterniusAnimationHandler_final.gd).
	var lib: AnimationLibrary = null
	if ResourceLoader.exists(BAKED_ANIM_LIBRARY):
		lib = load(BAKED_ANIM_LIBRARY) as AnimationLibrary
	if lib == null or lib.get_animation_list().is_empty():
		lib = Retarget.build_library(skeleton, skel_path)
	if lib != null:
		for clip_name in lib.get_animation_list():
			var clip: Animation = lib.get_animation(clip_name)
			_ensure_anim(clip_name, clip, clip.loop_mode)

	# 2. The old hiker walk/run clips are replaced by Walk / Jog_Fwd / Sprint.
	var default_lib := anim_player.get_animation_library("")
	if default_lib != null:
		for old_name in ["walk", "run"]:
			if default_lib.has_animation(old_name):
				default_lib.remove_animation(old_name)

	# 3. The library has no side-step clip, so the strafe cycles stay procedural.
	_ensure_anim("strafe_left", _build_strafe_anim(skel_path, -1.0), Animation.LOOP_LINEAR)
	_ensure_anim("strafe_right", _build_strafe_anim(skel_path, 1.0), Animation.LOOP_LINEAR)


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
	# Rotation delta in skeleton space, applied on top of the bone rest pose.
	# Skeleton axes: X = pitch (positive leans forward), Y = yaw (positive turns left),
	# Z = roll (positive leans right / lifts the left arm out).
	var idx := skeleton.find_bone(bone_name)
	if idx < 0:
		return _rest_rot(bone_name)
	var rest := skeleton.get_bone_rest(idx)
	var parent_global := Basis.IDENTITY
	var parent_idx := skeleton.get_bone_parent(idx)
	if parent_idx >= 0:
		parent_global = _rest_global_basis.get(skeleton.get_bone_name(parent_idx), Basis.IDENTITY)
	var delta := Basis.from_euler(Vector3(
		deg_to_rad(euler_deg.x),
		deg_to_rad(euler_deg.y),
		deg_to_rad(euler_deg.z)
	))
	var local := parent_global.inverse() * delta * parent_global * rest.basis
	return local.get_rotation_quaternion()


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


func _mirror_pose(rot_offsets: Dictionary) -> Dictionary:
	# Mirror a pose across the body: swap left and right bones, flip yaw and roll.
	var out := {}
	for bn in rot_offsets.keys():
		var out_name: String = bn
		if out_name.begins_with("Left"):
			out_name = "Right" + out_name.substr(4)
		elif out_name.begins_with("Right"):
			out_name = "Left" + out_name.substr(5)
		var keys: Array = []
		for k in rot_offsets[bn]:
			var v: Vector3 = k[1]
			keys.append([float(k[0]), Vector3(v.x, -v.y, -v.z)])
		out[out_name] = keys
	return out


func _build_strafe_anim(skel_path: String, side: float) -> Animation:
	# Side step cycle, 0.68s loop (two steps of 0.34s). side -1 = strafe left (-X), +1 = right.
	# (The model faces -Z, so its left side is local -X.)
	# Root-motion design: the planted foot drifts back by 22 cm during its 0.34s stance,
	# which matches a sideways speed of 0.65 m/s at playback 1.0 (see strafe_speed and the
	# playback scaling). So the planted foot stays on the ground without sliding.
	# Feet stay on their own side of the body (each foot moves between 10 cm and 32 cm
	# from the center line), so the legs never cross. Hips sway toward the stance leg and
	# dip on each plant, feet stay flat with heel peel at push-off and toes up before
	# landing, and the torso and head stay turned slightly into travel.
	# The left version is mirrored for the right one so both sides match.
	var t0 := 0.0
	var t1 := 0.085
	var t2 := 0.17
	var t3 := 0.255
	var t4 := 0.34
	var t5 := 0.425
	var t6 := 0.51
	var t7 := 0.595
	var t8 := 0.68
	var length := 0.68
	var hips_left: Array = [
		[t0, Vector3(2.0, -1.5, 0.0)],
		[t1, Vector3(3.5, -2.0, 0.0)],
		[t2, Vector3(4.0, -3.1, 0.0)],
		[t3, Vector3(3.0, -4.2, 0.0)],
		[t4, Vector3(2.0, -4.4, 0.0)],
		[t5, Vector3(3.5, -2.7, 0.0)],
		[t6, Vector3(4.0, -2.2, 0.0)],
		[t7, Vector3(3.0, -2.1, 0.0)],
		[t8, Vector3(2.0, -1.5, 0.0)]
	]
	var hips_pos: Array = []
	for k in hips_left:
		var v: Vector3 = k[1]
		hips_pos.append([float(k[0]), _rest_pos("Hips") + Vector3(v.x * side, v.y, v.z)])
	var r := {
		"Hips": [[t0, Vector3(2.5, 4.0, -2.0)], [t1, Vector3(2.5, 4.0, -1.2)], [t2, Vector3(2.5, 4.0, -0.6)], [t3, Vector3(2.5, 4.0, -1.2)], [t4, Vector3(2.5, 4.0, -2.0)], [t5, Vector3(2.5, 4.0, -1.2)], [t6, Vector3(2.5, 4.0, -0.6)], [t7, Vector3(2.5, 4.0, -1.2)], [t8, Vector3(2.5, 4.0, -2.0)]],
		"Spine": [[t0, Vector3(2.0, -1.5, -1.5)], [t1, Vector3(1.8, -1.5, -1.8)], [t2, Vector3(1.5, -1.5, -2.5)], [t3, Vector3(1.8, -1.5, -1.8)], [t4, Vector3(2.0, -1.5, -1.5)], [t5, Vector3(1.8, -1.5, -1.8)], [t6, Vector3(1.5, -1.5, -2.5)], [t7, Vector3(1.8, -1.5, -1.8)], [t8, Vector3(2.0, -1.5, -1.5)]],
		"Spine01": [[t0, Vector3(1.0, -1.0, -0.8)], [t1, Vector3(0.9, -1.0, -1.0)], [t2, Vector3(0.8, -1.0, -1.3)], [t3, Vector3(0.9, -1.0, -1.0)], [t4, Vector3(1.0, -1.0, -0.8)], [t5, Vector3(0.9, -1.0, -1.0)], [t6, Vector3(0.8, -1.0, -1.3)], [t7, Vector3(0.9, -1.0, -1.0)], [t8, Vector3(1.0, -1.0, -0.8)]],
		"Spine02": [[t0, Vector3(-0.2, -0.6, -0.4)], [t1, Vector3(-0.3, -0.6, -0.5)], [t2, Vector3(-0.4, -0.6, -0.6)], [t3, Vector3(-0.3, -0.6, -0.5)], [t4, Vector3(-0.2, -0.6, -0.4)], [t5, Vector3(-0.3, -0.6, -0.5)], [t6, Vector3(-0.4, -0.6, -0.6)], [t7, Vector3(-0.3, -0.6, -0.5)], [t8, Vector3(-0.2, -0.6, -0.4)]],
		"neck": [[t0, Vector3(0.5, -1.0, 0.5)], [t1, Vector3(0.5, -0.9, 0.55)], [t2, Vector3(0.5, -0.8, 0.6)], [t3, Vector3(0.5, -0.9, 0.55)], [t4, Vector3(0.5, -1.0, 0.5)], [t5, Vector3(0.5, -0.9, 0.55)], [t6, Vector3(0.5, -0.8, 0.6)], [t7, Vector3(0.5, -0.9, 0.55)], [t8, Vector3(0.5, -1.0, 0.5)]],
		"Head": [[t0, Vector3(1.0, -2.0, -0.3)], [t1, Vector3(1.0, -1.8, -0.25)], [t2, Vector3(1.0, -1.6, -0.2)], [t3, Vector3(1.0, -1.8, -0.25)], [t4, Vector3(1.0, -2.0, -0.3)], [t5, Vector3(1.0, -1.8, -0.25)], [t6, Vector3(1.0, -1.6, -0.2)], [t7, Vector3(1.0, -1.8, -0.25)], [t8, Vector3(1.0, -2.0, -0.3)]],
		"LeftShoulder": [[t0, Vector3(0.0, 0.0, 0.6)], [t1, Vector3(0.0, 0.0, 0.8)], [t2, Vector3(0.0, 0.0, 1.0)], [t3, Vector3(0.0, 0.0, 0.8)], [t4, Vector3(0.0, 0.0, 0.6)], [t5, Vector3(0.0, 0.0, 0.8)], [t6, Vector3(0.0, 0.0, 1.0)], [t7, Vector3(0.0, 0.0, 0.8)], [t8, Vector3(0.0, 0.0, 0.6)]],
		"RightShoulder": [[t0, Vector3(0.0, 0.0, -0.6)], [t1, Vector3(0.0, 0.0, -0.4)], [t2, Vector3(0.0, 0.0, -0.2)], [t3, Vector3(0.0, 0.0, -0.4)], [t4, Vector3(0.0, 0.0, -0.6)], [t5, Vector3(0.0, 0.0, -0.4)], [t6, Vector3(0.0, 0.0, -0.2)], [t7, Vector3(0.0, 0.0, -0.4)], [t8, Vector3(0.0, 0.0, -0.6)]],
		"LeftArm": [[t0, Vector3(2.0, 0.0, -11.0)], [t1, Vector3(0.5, 0.0, -9.5)], [t2, Vector3(-1.0, 0.0, -9.0)], [t3, Vector3(0.0, 0.0, -10.0)], [t4, Vector3(1.5, 0.0, -11.5)], [t5, Vector3(0.5, 0.0, -10.0)], [t6, Vector3(-1.0, 0.0, -9.5)], [t7, Vector3(0.0, 0.0, -10.5)], [t8, Vector3(2.0, 0.0, -11.0)]],
		"RightArm": [[t0, Vector3(-2.0, 0.0, 14.0)], [t1, Vector3(-0.5, 0.0, 12.5)], [t2, Vector3(1.0, 0.0, 12.0)], [t3, Vector3(0.0, 0.0, 13.0)], [t4, Vector3(-1.5, 0.0, 14.5)], [t5, Vector3(-0.5, 0.0, 13.0)], [t6, Vector3(1.0, 0.0, 12.5)], [t7, Vector3(0.0, 0.0, 13.5)], [t8, Vector3(-2.0, 0.0, 14.0)]],
		"LeftForeArm": [[t0, Vector3(-24.0, 0.0, 0.0)], [t1, Vector3(-27.0, 0.0, 0.0)], [t2, Vector3(-30.0, 0.0, 0.0)], [t3, Vector3(-27.0, 0.0, 0.0)], [t4, Vector3(-24.0, 0.0, 0.0)], [t5, Vector3(-27.0, 0.0, 0.0)], [t6, Vector3(-30.0, 0.0, 0.0)], [t7, Vector3(-27.0, 0.0, 0.0)], [t8, Vector3(-24.0, 0.0, 0.0)]],
		"RightForeArm": [[t0, Vector3(-20.0, 0.0, 0.0)], [t1, Vector3(-23.0, 0.0, 0.0)], [t2, Vector3(-26.0, 0.0, 0.0)], [t3, Vector3(-23.0, 0.0, 0.0)], [t4, Vector3(-20.0, 0.0, 0.0)], [t5, Vector3(-23.0, 0.0, 0.0)], [t6, Vector3(-26.0, 0.0, 0.0)], [t7, Vector3(-23.0, 0.0, 0.0)], [t8, Vector3(-20.0, 0.0, 0.0)]],
		"LeftHand": [[t0, Vector3(1.0, 0.0, 0.0)], [t1, Vector3(0.5, 0.0, 0.15)], [t2, Vector3(0.0, 0.0, 0.3)], [t3, Vector3(0.5, 0.0, 0.15)], [t4, Vector3(1.0, 0.0, 0.0)], [t5, Vector3(0.5, 0.0, 0.15)], [t6, Vector3(0.0, 0.0, 0.3)], [t7, Vector3(0.5, 0.0, 0.15)], [t8, Vector3(1.0, 0.0, 0.0)]],
		"RightHand": [[t0, Vector3(1.0, 0.0, 0.0)], [t1, Vector3(1.2, 0.0, -0.15)], [t2, Vector3(1.4, 0.0, -0.3)], [t3, Vector3(1.2, 0.0, -0.15)], [t4, Vector3(1.0, 0.0, 0.0)], [t5, Vector3(1.2, 0.0, -0.15)], [t6, Vector3(1.4, 0.0, -0.3)], [t7, Vector3(1.2, 0.0, -0.15)], [t8, Vector3(1.0, 0.0, 0.0)]],
		"LeftUpLeg": [[t0, Vector3(-2.0, 0.0, -5.5)], [t1, Vector3(-8.0, 0.0, -4.0)], [t2, Vector3(-14.0, 0.0, -0.4)], [t3, Vector3(-8.0, 0.0, 6.3)], [t4, Vector3(0.0, 0.0, 12.1)], [t5, Vector3(-2.0, 0.0, 5.2)], [t6, Vector3(-2.0, 0.0, -0.6)], [t7, Vector3(-2.0, 0.0, -3.3)], [t8, Vector3(-2.0, 0.0, -5.5)]],
		"RightUpLeg": [[t0, Vector3(0.0, 0.0, 6.5)], [t1, Vector3(-2.0, 0.0, 0.3)], [t2, Vector3(-2.0, 0.0, -4.6)], [t3, Vector3(-3.0, 0.0, -7.9)], [t4, Vector3(-8.0, 0.0, -11.6)], [t5, Vector3(-8.0, 0.0, -8.9)], [t6, Vector3(-14.0, 0.0, -5.6)], [t7, Vector3(-8.0, 0.0, 1.2)], [t8, Vector3(0.0, 0.0, 6.5)]],
		"LeftLeg": [[t0, Vector3(14.0, 0.0, 0.0)], [t1, Vector3(26.0, 0.0, 0.0)], [t2, Vector3(44.0, 0.0, 0.0)], [t3, Vector3(28.0, 0.0, 0.0)], [t4, Vector3(8.0, 0.0, 0.0)], [t5, Vector3(9.0, 0.0, 0.0)], [t6, Vector3(10.0, 0.0, 0.0)], [t7, Vector3(11.0, 0.0, 0.0)], [t8, Vector3(14.0, 0.0, 0.0)]],
		"RightLeg": [[t0, Vector3(6.0, 0.0, 0.0)], [t1, Vector3(8.0, 0.0, 0.0)], [t2, Vector3(10.0, 0.0, 0.0)], [t3, Vector3(10.0, 0.0, 0.0)], [t4, Vector3(24.0, 0.0, 0.0)], [t5, Vector3(26.0, 0.0, 0.0)], [t6, Vector3(44.0, 0.0, 0.0)], [t7, Vector3(28.0, 0.0, 0.0)], [t8, Vector3(6.0, 0.0, 0.0)]],
		"LeftFoot": [[t0, Vector3(6.0, 0.0, 7.5)], [t1, Vector3(4.0, 0.0, 5.2)], [t2, Vector3(0.0, 0.0, 1.0)], [t3, Vector3(-5.0, 0.0, -5.1)], [t4, Vector3(-2.0, 0.0, -10.1)], [t5, Vector3(-2.0, 0.0, -4.0)], [t6, Vector3(-2.0, 0.0, 1.2)], [t7, Vector3(5.0, 0.0, 4.5)], [t8, Vector3(6.0, 0.0, 7.5)]],
		"RightFoot": [[t0, Vector3(-2.0, 0.0, -4.5)], [t1, Vector3(-2.0, 0.0, 0.9)], [t2, Vector3(-2.0, 0.0, 5.2)], [t3, Vector3(5.0, 0.0, 9.1)], [t4, Vector3(6.0, 0.0, 13.6)], [t5, Vector3(4.0, 0.0, 10.1)], [t6, Vector3(0.0, 0.0, 6.2)], [t7, Vector3(-5.0, 0.0, 0.0)], [t8, Vector3(-2.0, 0.0, -4.5)]]
	}
	if side < 0.0:
		r = _mirror_pose(r)
	return _build_pose_anim(skel_path, length, hips_pos, r)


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
	if new_state == "jump_land":
		var clip: String = STATE_CLIPS["jump_land"]
		_land_recover_timer = anim_player.get_animation(clip).length if anim_player.has_animation(clip) else 1.2
	if new_state == "crouch_down" or new_state == "crouch_up":
		_crouch_timer = CROUCH_TRANSITION_TIME


func _crouch_transition_locked() -> bool:
	# Ignore crouch toggles during the short sit-down / stand-up transitions,
	# so a transition always finishes on its target pose.
	return _anim_state == "crouch_down" or _anim_state == "crouch_up"


func _animate() -> void:
	if anim_player == null:
		return

	var ground_speed := Vector2(velocity.x, velocity.z).length()
	var moving := ground_speed > 0.65
	var delta := get_physics_process_delta_time()

	# Library action / stance clips own the body while they run.
	if _action_update(delta, _move_input.length() > 0.15):
		return

	# Jump/fall state transitions driven by physics time (robust across clip switches).
	if not is_on_floor():
		_land_recover_timer = 0.0
		if _anim_state == "jump_start":
			_jump_takeoff_timer -= delta
			if _jump_takeoff_timer <= 0.0:
				_set_anim_state("jump")
		elif _anim_state != "jump" and _anim_state != "jump_start" and _anim_state != "jump_land" and _has_grounded:
			# Walked off a ledge without jumping: continue with the airborne loop.
			_set_anim_state("jump")
		if _has_grounded:
			_was_on_floor = false
	else:
		_has_grounded = true
		if not _was_on_floor:
			# Landed: Jump_Land absorbs the fall, then the state recovers.
			_jump_takeoff_timer = 0.0
			_set_anim_state("jump_land")
			_play_sfx("land", 0.92, 1.06, -5.0)
		_was_on_floor = true

		match _anim_state:
			"jump_land":
				_land_recover_timer -= delta
				var land_clip: String = STATE_CLIPS["jump_land"]
				var land_len: float = anim_player.get_animation(land_clip).length if anim_player.has_animation(land_clip) else 1.2
				# Keep moving after landing: leave the absorb phase early.
				if _land_recover_timer <= 0.0 or (moving and _land_recover_timer <= land_len - JUMP_LAND_CANCEL_TIME):
					if _crouch_wanted:
						_set_anim_state("crouch_down")
					else:
						_set_anim_state(_locomotion_state(moving))
			"jump_start":
				_jump_takeoff_timer -= delta
				if _jump_takeoff_timer <= 0.0:
					_set_anim_state(_locomotion_state(moving))
			"jump":
				# Fallback if floor contact was detected late.
				_set_anim_state("jump_land")
			"crouch_down":
				_crouch_timer -= delta
				if _crouch_timer <= 0.0:
					if not _crouch_wanted:
						_set_anim_state("crouch_up")
					else:
						_set_anim_state("crouch_walk" if moving else "crouch_idle")
			"crouch_idle":
				if not _crouch_wanted:
					_set_anim_state("crouch_up")
				elif moving:
					_set_anim_state("crouch_walk")
			"crouch_walk":
				if not _crouch_wanted:
					_set_anim_state("crouch_up")
				elif not moving:
					_set_anim_state("crouch_idle")
			"crouch_up":
				_crouch_timer -= delta
				if _crouch_timer <= 0.0:
					if _crouch_wanted:
						_set_anim_state("crouch_down")
					else:
						var has_input := _move_input.length() > 0.1
						if has_input:
							# Sprint wieder erlauben, sobald der Spieler steht.
							is_sprinting = Input.is_action_pressed("sprint") and stats.can_sprint()
						_set_anim_state(_locomotion_state(moving or has_input))
			_:
				if _crouch_wanted:
					_set_anim_state("crouch_down")
				else:
					_set_anim_state(_locomotion_state(moving))

	# Smooth locomotion playback speed for natural idle -> walk -> jog -> sprint transitions.
	_update_playback_speed(delta, ground_speed)

	# Select animation for current state.
	match _anim_state:
		"jump_start":
			_play_anim(STATE_CLIPS["jump_start"], jump_blend_time)
		"jump":
			_play_anim(STATE_CLIPS["jump"], 0.18)
		"jump_land":
			_play_anim(STATE_CLIPS["jump_land"], land_blend_time)
		"crouch_down":
			_play_anim(STATE_CLIPS["crouch_down"], CROUCH_TRANSITION_TIME)
		"crouch_idle":
			_play_anim(STATE_CLIPS["crouch_idle"], 0.18)
		"crouch_up":
			_play_anim(STATE_CLIPS["crouch_up"], CROUCH_TRANSITION_TIME)
		"crouch_walk":
			_play_anim(STATE_CLIPS["crouch_walk"], 0.18)
		"sprint":
			_play_anim(STATE_CLIPS["sprint"], 0.22)
		"strafe_left", "strafe_right":
			_play_anim(STATE_CLIPS[_anim_state], 0.20)
		"jog":
			_play_anim(STATE_CLIPS["jog"], run_blend_time)
		"walk":
			_play_anim(STATE_CLIPS["walk"], walk_blend_time)
		_:
			if anim_player.has_animation(STATE_CLIPS["idle"]):
				_play_anim(STATE_CLIPS["idle"], idle_blend_time)
			elif anim_player.is_playing():
				anim_player.stop()
				if skeleton != null:
					skeleton.reset_bone_poses()


func _update_playback_speed(delta: float, ground_speed: float) -> void:
	if anim_player == null:
		return
	var target := 1.0
	if CLIP_GROUND_SPEED.has(_anim_state):
		# Scale the clip so the planted foot matches the real ground speed (no sliding).
		var natural: float = CLIP_GROUND_SPEED[_anim_state]
		match _anim_state:
			"walk":
				target = clampf(ground_speed / natural, 0.85, 1.9)
			"jog":
				target = clampf(ground_speed / natural, 0.9, 1.35)
			"sprint":
				target = clampf(ground_speed / natural, 0.95, 1.45)
			"crouch_walk":
				target = clampf(ground_speed / natural, 0.85, 1.9)
			_:
				target = clampf(ground_speed / natural, 0.85, 1.6)
	anim_player.speed_scale = lerpf(anim_player.speed_scale, target, clampf(delta * 8.0, 0.0, 1.0))


func _locomotion_state(moving: bool) -> String:
	if not moving:
		return "idle"
	if is_sprinting:
		return "sprint"
	# Clear side input: use the dedicated strafe cycles.
	if absf(_move_input.x) > 0.6 and absf(_move_input.x) > absf(_move_input.y) * 1.25:
		return "strafe_left" if _move_input.x < 0.0 else "strafe_right"
	if Input.is_action_pressed("walk"):
		return "walk"
	return "jog"


# =============================================================
# ACTIONS / STANCES (library clips outside locomotion)
# =============================================================

func _action_is_active() -> bool:
	return _action_phase != ""


func _handle_action_key(key: int) -> void:
	if anim_player == null or skeleton == null:
		return

	# Stance keys toggle sit / sword / pistol / spell / fists.
	if STANCE_KEYS.has(key):
		var stance: String = STANCE_KEYS[key]
		if _action_stance == stance:
			_stance_exit()
		elif _action_phase == "":
			if is_on_floor():
				_stance_enter(stance)
		elif _action_stance != "":
			_end_action()
			if is_on_floor():
				_stance_enter(stance)
		return

	# Context attack: F. Punches alternate Jab / Cross while the fists stance is active.
	if key == ATTACK_KEY:
		if _action_stance != "" and _action_phase == "rest":
			_stance_attack()
		elif _action_phase == "" and is_on_floor():
			_start_oneshot("Punch_Jab", false)
		return

	# Pistol aim cycle: R steps through Idle / Neutral / Up / Down.
	if key == AIM_KEY:
		if _action_stance == "pistol" and _action_phase == "rest":
			_stance_pistol_aim()
		return

	# Root-motion sword attack variant: O.
	if key == ALT_ATTACK_KEY:
		if _action_stance == "sword" and _action_phase == "rest":
			_stance_play("Sword_Attack_RM")
		elif _action_phase == "" and is_on_floor():
			_start_oneshot("Sword_Attack_RM", false)
		return

	# Pistol reload: P.
	if key == RELOAD_KEY:
		if _action_stance == "pistol" and _action_phase == "rest":
			_stance_play("Pistol_Reload")
		elif _action_phase == "" and is_on_floor():
			_start_oneshot("Pistol_Reload", false)
		return

	# One-shot actions.
	if ONESHOT_ACTION_KEYS.has(key):
		if _action_phase == "" and is_on_floor():
			var def: Dictionary = ONESHOT_ACTION_KEYS[key]
			_start_oneshot(String(def["clip"]), bool(def.get("cancel_on_move", false)), float(def.get("hold", 0.0)))
		return

	# Loop actions: press again (or move) to end them.
	if LOOP_ACTION_KEYS.has(key):
		var clip: String = LOOP_ACTION_KEYS[key]
		if _action_phase == "rest" and _action_stance == "" and _action_loop == clip:
			_end_action()
			return
		if _action_phase == "" and is_on_floor():
			_start_loop(clip, String(LOOP_ACTION_MOVE.get(key, "")), not LOOP_ACTION_MOVE.has(key))


func _stance_enter(stance: String) -> void:
	var def: Dictionary = STANCES[stance]
	_reset_action()
	_action_stance = stance
	_action_loop = String(def.get("idle", ""))
	_action_move_loop = String(def.get("move_loop", ""))
	_action_cancel_move = bool(def.get("cancel_on_move", true))
	_action_queue = (def.get("enter", []) as Array).duplicate()
	_anim_state = "action"
	_crouch_wanted = false
	is_sprinting = false
	if not _action_queue.is_empty():
		_action_phase = "queue"
		_action_play(_action_queue.pop_front())
	else:
		_action_phase = "rest"
		_action_rest(false)


func _stance_exit() -> void:
	if _action_stance == "":
		return
	var def: Dictionary = STANCES[_action_stance]
	_action_stance = ""
	_action_loop = ""
	_action_move_loop = ""
	_action_cancel_move = false
	_action_clip = ""
	_action_queue = (def.get("exit", []) as Array).duplicate()
	if _action_queue.is_empty():
		_end_action()
	else:
		_action_phase = "exit"
		_action_play(_action_queue.pop_front())


func _stance_play(clip: String) -> void:
	# One-shot inside a stance (attack, reload, alt attack); returns to the stance rest.
	_action_queue = [clip]
	_action_phase = "queue"
	_action_play(_action_queue.pop_front())


func _stance_attack() -> void:
	var def: Dictionary = STANCES[_action_stance]
	var attacks: Array = def.get("attack", [])
	if attacks.is_empty():
		return
	var clip: String = attacks[_action_step % attacks.size()]
	_action_step += 1
	_stance_play(clip)


func _stance_pistol_aim() -> void:
	var cycle: Array = STANCES["pistol"].get("aim_cycle", [])
	if cycle.is_empty():
		return
	_action_loop = String(cycle[_action_aim % cycle.size()])
	_action_aim += 1


func _start_oneshot(clip: String, cancel_on_move: bool, hold: float = 0.0) -> void:
	_reset_action()
	_action_cancel_move = cancel_on_move
	_action_hold = hold
	_action_queue = [clip]
	_action_phase = "queue"
	_anim_state = "action"
	_crouch_wanted = false
	is_sprinting = false
	_action_play(_action_queue.pop_front())


func _start_loop(clip: String, move_loop: String, cancel_on_move: bool) -> void:
	_reset_action()
	_action_loop = clip
	_action_move_loop = move_loop
	_action_cancel_move = cancel_on_move
	_action_phase = "rest"
	_anim_state = "action"
	_crouch_wanted = false
	is_sprinting = false
	_action_rest(false)


func _reset_action() -> void:
	_action_phase = ""
	_action_stance = ""
	_action_clip = ""
	_action_loop = ""
	_action_move_loop = ""
	_action_queue = []
	_action_cancel_move = true
	_action_hold = 0.0
	_action_hold_left = 0.0
	_action_step = 0
	_action_aim = 0


func _end_action() -> void:
	_reset_action()


func _action_play(clip: String) -> void:
	_action_clip = clip
	if anim_player != null and anim_player.has_animation(clip):
		anim_player.speed_scale = 1.0
		anim_player.play(clip, action_blend_time)


func _action_update(delta: float, moving: bool) -> bool:
	if _action_phase == "":
		return false
	if not is_on_floor():
		# Walking off a ledge ends any action; the normal jump/air state takes over.
		_end_action()
		return false
	match _action_phase:
		"queue", "exit":
			# One-shots like Interact end early when the player starts to move.
			if moving and _action_cancel_move and _action_stance == "":
				_end_action()
				return false
			if _action_clip != "" and anim_player.current_animation == _action_clip and anim_player.is_playing():
				return true
			_action_clip = ""
			if not _action_queue.is_empty():
				_action_play(_action_queue.pop_front())
				return true
			if _action_phase == "exit":
				_end_action()
				return false
			if _action_loop != "" or _action_stance != "":
				_action_phase = "rest"
				return _action_rest(moving)
			if _action_hold > 0.0:
				_action_phase = "hold"
				_action_hold_left = _action_hold
				return true
			_end_action()
			return false
		"hold":
			_action_hold_left -= delta
			if _action_hold_left <= 0.0:
				_end_action()
				return false
			return true
		"rest":
			return _action_rest(moving)
	return false


func _action_rest(moving: bool) -> bool:
	if moving and _action_cancel_move:
		_end_action()
		return false
	var clip := _action_loop
	if _action_move_loop != "" and moving:
		clip = _action_move_loop
	if clip == "":
		# Stance without an idle loop (fists): keep holding the last pose (guard).
		return true
	if _action_clip != clip:
		_action_play(clip)
	return true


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

	# Interact clip when standing still; moving cancels it.
	if is_on_floor() and not _action_is_active() and _move_input.length() < 0.2:
		_start_oneshot("Interact", true)


func _audio_manager() -> Node:
	return get_node_or_null("/root/AudioManager")


func _start_game_audio() -> void:
	var audio := _audio_manager()
	if audio != null:
		audio.call("play_game_audio")


func _play_sfx(sfx_name: String, pitch_min: float = 1.0, pitch_max: float = 1.0, volume_db: float = 0.0) -> void:
	var audio := _audio_manager()
	if audio != null:
		audio.call("play_sfx", sfx_name, pitch_min, pitch_max, volume_db)


func _update_footsteps(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or speed < 0.6:
		_step_distance = 0.0
		return

	_step_distance += speed * delta
	var crouching := _crouch_wanted or _anim_state.begins_with("crouch")
	var stride := 1.5 if crouching else (2.6 if is_sprinting else 2.0)
	if _step_distance < stride:
		return

	_step_distance = 0.0
	var volume := -14.0 if crouching else (-8.0 if is_sprinting else -11.0)
	_play_sfx("footstep", 0.92, 1.08, volume)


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

	# Lower the camera with the body in the crouch (smooth, no snap).
	var crouch_target := -0.34 if (_crouch_wanted or _anim_state.begins_with("crouch")) else 0.0
	var crouch_blend := 1.0 - exp(-9.0 * delta)
	_crouch_cam_offset = lerpf(_crouch_cam_offset, crouch_target, crouch_blend)

	var current_offset := pivot.position.y - _camera_pivot_base_position.y
	var blend := 1.0 - exp(-12.0 * delta)
	pivot.position.y = _camera_pivot_base_position.y + lerpf(current_offset, target_offset + _crouch_cam_offset, blend)
