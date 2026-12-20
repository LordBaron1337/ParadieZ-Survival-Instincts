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
@export var limb_swing_deg: float = 25.0
@export var step_rate: float = 1.6  # Schritte pro Meter


# =============================================================
# INTERNE VARIABLEN - HIER NICHTS ÄNDERN
# =============================================================

@onready var pivot: Node3D = $CameraPivot
@onready var stats: Node = $PlayerStats

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var is_sprinting: bool = false

# Prozedurale Animation: Gelenke (Hüfte, Knie, Schulter, Ellbogen) sind Node3D-Pivots im Modell.
@onready var upper: Node3D = $Model/Upper
@onready var head: Node3D = $Model/Upper/Head
@onready var _upper_y: float = upper.position.y
var _anim_phase: float = 0.0
var _swing: float = 0.0
var _air: float = 0.0
var _idle_time: float = 0.0


# =============================================================
# START
# =============================================================

func _ready() -> void:
	_apply_customization()
	var gs := _get_game_settings()
	if gs:
		mouse_sensitivity = float(gs.mouse_sensitivity)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_customization() -> void:
	# Farben aus dem Hauptmenü. Teile teilen sich Materialien; resource_name ist der Schlüssel.
	var gs := _get_game_settings()
	if gs == null:
		return
	var skin: Color = gs.get_skin_color() if gs.has_method("get_skin_color") else Color(0.86, 0.72, 0.62, 1.0)
	var colors := {
		"jacket": gs.body_color, "pants": (gs.body_color as Color).darkened(0.12),
		"skin": skin, "visor": gs.visor_color, "accent": gs.accent_color,
	}
	var copies := {}  # Original -> Kopie, damit geteilte Ressourcen nicht verändert werden.
	for mi in $Model.find_children("*", "MeshInstance3D", true, false):
		var mat := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if mat == null or not colors.has(mat.resource_name):
			continue
		if not copies.has(mat):
			copies[mat] = mat.duplicate()
			copies[mat].albedo_color = colors[mat.resource_name]
		mi.material_override = copies[mat]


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
	var gait := _swing / maxf(deg_to_rad(limb_swing_deg), 0.001)  # 0 = Stand, 1 = Gehen, 1.3 = Sprint

	# Beine: Hüfte schwingt, Knie beugt sich, während das Bein nach vorne schwingt.
	for side in [["Left", 1.0], ["Right", -1.0]]:
		var dir: float = side[1]
		var leg: Node3D = get_node("Model/%sLeg" % side[0])
		leg.rotation.x = s * dir + deg_to_rad(35.0 if dir > 0 else 10.0) * _air
		var lift := maxf(0.0, cos(_anim_phase) * dir) * gait
		leg.get_node("Knee").rotation.x = -(0.05 + lift + 0.9 * _air)

		# Arme: gegengleich zu den Beinen, leicht abgespreizt, Ellbogen beim Laufen stärker gebeugt.
		var arm: Node3D = get_node("Model/Upper/%sArm" % side[0])
		arm.rotation = Vector3(-s * dir - deg_to_rad(25.0) * _air, 0.0, -0.08 * dir)
		arm.get_node("Elbow").rotation.x = 0.2 + 0.6 * clampf(gait - 0.5, 0.0, 1.0) + 0.5 * _air

	# Oberkörper: Wippen, Gegenrotation zu den Hüften, Vorlage beim Sprint, Atmen im Stand.
	var bob := absf(cos(_anim_phase)) * 0.035 * gait
	var breathe := sin(_idle_time * 2.0) * 0.006 * (1.0 - clampf(ground_speed, 0.0, 1.0))
	upper.position.y = _upper_y + bob + breathe - 0.02 * gait
	upper.rotation = Vector3(-0.06 * gait, 0.12 * s, 0.0)
	# Kopf folgt dem Kamerablick nach oben/unten.
	head.rotation.x = lerpf(head.rotation.x, pivot.rotation.x * 0.5 - upper.rotation.x, 1.0 - exp(-10.0 * delta))
