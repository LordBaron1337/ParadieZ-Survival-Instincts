extends CharacterBody3D


# =============================================================
# EINSTELLUNGEN - HIER WERTE ÄNDERN
# =============================================================

# --- Bewegung ---
@export_group("Bewegung")
@export var speed: float = 5.0
@export var sprint_speed: float = 8.0
@export var jump_velocity: float = 4.5

# --- Kamera ---
@export_group("Kamera")
@export var mouse_sensitivity: float = 0.003

# --- Animation ---
@export_group("Animation")
@export var limb_swing_deg: float = 35.0
@export var step_rate: float = 1.6  # Schritte pro Meter


# =============================================================
# INTERNE VARIABLEN - HIER NICHTS ÄNDERN
# =============================================================

@onready var pivot: Node3D = $CameraPivot
@onready var stats: Node = $PlayerStats

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var is_sprinting: bool = false

# Prozedurale Animation: Gliedmaßen drehen um Schulter/Hüfte (y-Höhe des Gelenks).
const LIMB_PIVOTS := {
	"LeftArm": 1.23, "RightArm": 1.23,
	"LeftLeg": 0.70, "RightLeg": 0.70,
	"LeftFoot": 0.70, "RightFoot": 0.70,
}
var _base_xforms := {}
var _anim_phase: float = 0.0
var _swing: float = 0.0
var _air: float = 0.0
var _idle_time: float = 0.0


# =============================================================
# START
# =============================================================

func _ready() -> void:
	_apply_customization()
	for n in LIMB_PIVOTS.keys() + ["Body", "Head", "Visor", "Backpack"]:
		_base_xforms[n] = get_node("Model/" + n).transform
	var gs := _get_game_settings()
	if gs:
		mouse_sensitivity = float(gs.mouse_sensitivity)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_customization() -> void:
	# Apply colors from the main menu settings (autoload).
	var gs := _get_game_settings()
	if gs == null:
		return

	var body_mat := _get_mesh_material("Model/Body")
	var left_arm_mat := _get_mesh_material("Model/LeftArm")
	var right_arm_mat := _get_mesh_material("Model/RightArm")
	var left_leg_mat := _get_mesh_material("Model/LeftLeg")
	var right_leg_mat := _get_mesh_material("Model/RightLeg")
	var visor_mat := _get_mesh_material("Model/Visor")
	var pack_mat := _get_mesh_material("Model/Backpack")
	var head_mat := _get_mesh_material("Model/Head")

	var body_color: Color = gs.body_color
	var accent_color: Color = gs.accent_color
	var visor_color: Color = gs.visor_color
	var skin_color: Color = gs.get_skin_color() if gs.has_method("get_skin_color") else Color(0.86, 0.72, 0.62, 1.0)

	for mat in [body_mat, left_arm_mat, right_arm_mat]:
		if mat:
			mat.albedo_color = body_color
	# Legs slightly darker for visual depth.
	for mat in [left_leg_mat, right_leg_mat]:
		if mat:
			mat.albedo_color = body_color.darkened(0.12)
	if head_mat:
		head_mat.albedo_color = skin_color
	if visor_mat:
		visor_mat.albedo_color = visor_color
	if pack_mat:
		pack_mat.albedo_color = accent_color


func _get_mesh_material(node_path: String) -> StandardMaterial3D:
	var mi := get_node_or_null(node_path) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return null
	# Duplicate material so we don't mutate shared resources.
	var mat := mi.get_active_material(0)
	if mat == null:
		mat = mi.mesh.surface_get_material(0)
	if mat == null and "material" in mi.mesh and mi.mesh.material != null:
		mat = mi.mesh.material
	if mat is StandardMaterial3D:
		var unique_mat := mat.duplicate() as StandardMaterial3D
		mi.set_surface_override_material(0, unique_mat)
		return unique_mat
	return null

func _get_game_settings() -> Node:
	return get_node_or_null("/root/GameSettings")


# =============================================================
# EINGABE (Maus, ESC)
# =============================================================

func _input(event: InputEvent) -> void:

	# Mouse Look
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:

			# Player horizontal drehen
			rotate_y(-event.relative.x * mouse_sensitivity)

			# CameraPivot vertikal drehen (optional invertiert)
			var invert_y := false
			var gs := _get_game_settings()
			if gs:
				invert_y = bool(gs.invert_y)
			var y_dir := -1.0 if invert_y else 1.0
			pivot.rotation_degrees.x -= event.relative.y * mouse_sensitivity * 57.2958 * y_dir

			# Kamera begrenzen
			pivot.rotation_degrees.x = clamp(
				pivot.rotation_degrees.x,
				-60.0,
				30.0
			)

	# ESC - Maus freigeben
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Linksklick - Maus wieder einfangen
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# =============================================================
# BEWEGUNG (jeder Physik-Frame)
# =============================================================

func _physics_process(delta: float) -> void:

	# --- Schwerkraft ---
	if not is_on_floor():
		velocity.y -= gravity * delta

	# --- Springen ---
	elif Input.is_action_just_pressed("ui_accept"):
		velocity.y = jump_velocity

	# --- Eingabe lesen ---
	var input_dir := Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	# --- Richtung relativ zur Spieler-Drehung ---
	var direction := (
		transform.basis * Vector3(input_dir.x, 0, input_dir.y)
	).normalized()

	# --- Sprint und Ausdauer ---
	var wants_sprint := Input.is_action_pressed("sprint") and direction.length() > 0.1 and is_on_floor()
	is_sprinting = wants_sprint and stats.can_sprint()
	stats.update_stamina(is_sprinting, delta)
	# Wenn wir mitten im Sprint keine Ausdauer mehr haben, sofort abbrechen.
	if is_sprinting and not stats.can_sprint():
		is_sprinting = false

	# --- Geschwindigkeit setzen ---
	var current_speed := sprint_speed if is_sprinting else speed
	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed

	move_and_slide()
	_animate(delta)


# =============================================================
# ANIMATION (prozedural, ohne Skelett)
# =============================================================

func _animate(delta: float) -> void:
	var ground_speed := Vector2(velocity.x, velocity.z).length()
	var on_floor := is_on_floor()

	# Schrittphase läuft mit zurückgelegter Strecke -> Füße rutschen nicht.
	if on_floor:
		_anim_phase = fmod(_anim_phase + ground_speed * step_rate * PI * delta, TAU)
	var target_swing := clampf(ground_speed / speed, 0.0, 1.0) * deg_to_rad(limb_swing_deg)
	if is_sprinting:
		target_swing *= 1.3
	_swing = lerpf(_swing, target_swing if on_floor else 0.0, 1.0 - exp(-10.0 * delta))
	_air = lerpf(_air, 0.0 if on_floor else 1.0, 1.0 - exp(-8.0 * delta))
	_idle_time += delta

	var s := sin(_anim_phase) * _swing
	# Luft-Pose: Arme leicht hoch/zur Seite, Beine angewinkelt.
	var arm_air := deg_to_rad(-25.0) * _air
	var angles := {
		"LeftArm": -s + arm_air, "RightArm": s + arm_air,
		"LeftLeg": s + deg_to_rad(20.0) * _air, "RightLeg": -s - deg_to_rad(10.0) * _air,
	}
	angles["LeftFoot"] = angles["LeftLeg"]
	angles["RightFoot"] = angles["RightLeg"]

	for n in angles:
		var base: Transform3D = _base_xforms[n]
		var pivot_pos := Vector3(base.origin.x, LIMB_PIVOTS[n], base.origin.z)
		var rot := Basis(Vector3.RIGHT, angles[n])
		get_node("Model/" + n).transform = Transform3D(rot * base.basis, pivot_pos + rot * (base.origin - pivot_pos))

	# Oberkörper: Wippen beim Gehen, Atmen im Stand.
	var bob := absf(cos(_anim_phase)) * 0.04 * (_swing / maxf(deg_to_rad(limb_swing_deg), 0.001))
	var breathe := sin(_idle_time * 2.0) * 0.008 * (1.0 - clampf(ground_speed, 0.0, 1.0))
	for n in ["Body", "Head", "Visor", "Backpack"]:
		var base: Transform3D = _base_xforms[n]
		get_node("Model/" + n).transform = base.translated(Vector3(0, bob + breathe, 0))
