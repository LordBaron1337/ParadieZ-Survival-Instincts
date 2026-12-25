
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

@export_group("Kameraeffekt")
@export var walk_bob_amplitude: float = 0.018
@export var sprint_bob_amplitude: float = 0.035
@export var walk_bob_frequency: float = 1.7
@export var sprint_bob_frequency: float = 2.4

@export_group("Animation")
@export var anim_blend_time: float = 0.2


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


# =============================================================
# START
# =============================================================

func _ready() -> void:
	_apply_customization()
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
		move_and_slide()
		return

	# SCHWERKRAFT
	if not is_on_floor():
		velocity.y -= gravity * delta

	# SPRINGEN
	if _jump_requested and is_on_floor():
		velocity.y = jump_velocity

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

func _animate() -> void:
	if anim_player == null:
		return

	var ground_speed := Vector2(
		velocity.x,
		velocity.z
	).length()

	# Keine passende Sprung-/Idle-Animation vorhanden.
	# Bei Stillstand oder in der Luft zur Skelett-Restpose wechseln.
	if not is_on_floor() or ground_speed <= 0.1:

		if anim_player.is_playing():
			anim_player.stop()

			if skeleton != null:
				skeleton.reset_bone_poses()

		return

	# Die Animationsnamen des Hiker-Modells.
	var target_anim := "run" if is_sprinting else "walk"

	if anim_player.has_animation(target_anim):

		if anim_player.current_animation != target_anim:
			anim_player.play(
				target_anim,
				anim_blend_time
			)

# =============================================================
# THIRD-PERSON CAMERA BOB
# =============================================================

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
