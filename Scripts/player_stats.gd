extends Node


# =============================================================
# SIGNALE - die Anzeigen hoeren darauf
# =============================================================

signal stat_changed(stat_name: String, value: float, max_value: float)
signal player_died
signal stamina_depleted
signal stamina_recovered


# =============================================================
# EINSTELLUNGEN - HIER WERTE AENDERN
# =============================================================

@export_group("Maximalwerte")
@export var max_health: float = 100.0
@export var max_hunger: float = 100.0
@export var max_thirst: float = 100.0
@export var max_stamina: float = 100.0

@export_group("Verbrauch pro Sekunde")
@export var hunger_drain: float = 0.15
@export var thirst_drain: float = 0.25

@export_group("Ausdauer")
@export var stamina_drain: float = 25.0        # Verbrauch pro Sekunde beim Sprinten
@export var stamina_regen: float = 20.0        # Regeneration pro Sekunde
@export var stamina_regen_delay: float = 0.8   # Pause nach dem Sprinten, bevor Regeneration startet
@export var min_stamina_to_sprint: float = 5.0 # Mindest-Ausdauer zum Starten des Sprints

@export_group("Schaden bei leerem Wert pro Sekunde")
@export var starvation_damage: float = 1.0
@export var dehydration_damage: float = 1.5

@export_group("Heilung")
@export var regen_per_second: float = 0.5
@export var regen_min_hunger: float = 50.0
@export var regen_min_thirst: float = 50.0

@export_group("Wiederbeleben")
@export var respawn_health_ratio: float = 0.6
@export var respawn_hunger_ratio: float = 0.6
@export var respawn_thirst_ratio: float = 0.6
@export var respawn_stamina_ratio: float = 1.0


# =============================================================
# INTERNE WERTE
# =============================================================

var health: float
var hunger: float
var thirst: float
var stamina: float
var is_dead: bool = false
var stamina_regen_timer: float = 0.0
var _was_sprinting: bool = false
var _damage_cause: String = ""


# =============================================================
# START
# =============================================================

func _ready() -> void:
	health = max_health
	hunger = max_hunger
	thirst = max_thirst
	stamina = max_stamina

	# Einen Frame warten, damit alle Anzeigen schon bereit sind
	await get_tree().process_frame
	emit_all()


# =============================================================
# JEDEN FRAME
# =============================================================

func _process(delta: float) -> void:
	if is_dead:
		return

	# Hunger und Durst sinken
	set_hunger(hunger - hunger_drain * delta)
	set_thirst(thirst - thirst_drain * delta)

	# Schaden, wenn etwas leer ist
	if hunger <= 0.0:
		_damage_cause = "starvation"
		set_health(health - starvation_damage * delta)
	if thirst <= 0.0:
		_damage_cause = "dehydration"
		set_health(health - dehydration_damage * delta)

	# Langsam heilen, wenn satt und nicht durstig
	if hunger >= regen_min_hunger and thirst >= regen_min_thirst:
		set_health(health + regen_per_second * delta)


# =============================================================
# AUSDAUER - SYNCHRON MIT LAUF/SPRINT-ANIMATION
# =============================================================

# WICHTIG: Diese Funktion im Player-Skript in _physics_process() aufrufen,
# und zwar mit DERSELBEN Bedingung, die auch die Lauf/Sprint-Animation steuert.
#
# Beispiel im Player:
#   var wants_sprint := Input.is_action_pressed("sprint") and direction != Vector2.ZERO and is_on_floor()
#   var is_sprinting := wants_sprint and stats.can_sprint()
#   stats.update_stamina(is_sprinting, delta)
#   # dieselbe Variable fuer die Animation nutzen:
#   animation_tree.set("parameters/conditions/run", is_sprinting)
#   animation_tree.set("parameters/conditions/idle_or_walk", not is_sprinting)
func update_stamina(is_sprinting: bool, delta: float) -> void:
	if is_dead:
		return

	if is_sprinting and stamina > 0.0:
		stamina_regen_timer = stamina_regen_delay
		set_stamina(stamina - stamina_drain * delta)
		_was_sprinting = true
		if stamina <= 0.0:
			_was_sprinting = false
			stamina_depleted.emit()
		return

	# Nicht am Sprinten: Regeneration nach kurzer Pause
	_was_sprinting = false
	if stamina_regen_timer > 0.0:
		stamina_regen_timer = max(stamina_regen_timer - delta, 0.0)
		return

	if stamina < max_stamina:
		set_stamina(stamina + stamina_regen * delta)


func can_sprint() -> bool:
	# Kleine Hysterese: Start nur mit Mindestwert, aber laufender Sprint darf bis 0 weitergehen.
	if _was_sprinting:
		return stamina > 0.0
	return stamina >= min_stamina_to_sprint


func set_stamina(value: float) -> void:
	var previous := stamina
	stamina = clamp(value, 0.0, max_stamina)
	if not is_equal_approx(previous, stamina):
		stat_changed.emit("stamina", stamina, max_stamina)
		if previous <= 0.0 and stamina > 0.0:
			stamina_recovered.emit()


# Kompatibel mit bestehendem Code: kann weiterhin direkt aufgerufen werden.
func report_stamina(value: float, max_value: float) -> void:
	max_stamina = max_value
	set_stamina(value)


# =============================================================
# WERTE SETZEN - von aussen aufrufen
# =============================================================

func set_health(value: float) -> void:
	health = clamp(value, 0.0, max_health)
	stat_changed.emit("health", health, max_health)
	if health <= 0.0 and not is_dead:
		is_dead = true
		_play_sfx("death", 1.0, 1.0, -2.0)
		player_died.emit()


func set_hunger(value: float) -> void:
	hunger = clamp(value, 0.0, max_hunger)
	stat_changed.emit("hunger", hunger, max_hunger)


func set_thirst(value: float) -> void:
	thirst = clamp(value, 0.0, max_thirst)
	stat_changed.emit("thirst", thirst, max_thirst)


# =============================================================
# HILFSFUNKTIONEN
# =============================================================

func emit_all() -> void:
	stat_changed.emit("health", health, max_health)
	stat_changed.emit("hunger", hunger, max_hunger)
	stat_changed.emit("thirst", thirst, max_thirst)
	stat_changed.emit("stamina", stamina, max_stamina)


# Zum Testen: Essen und Trinken
func eat(amount: float) -> void:
	set_hunger(hunger + amount)


func drink(amount: float) -> void:
	set_thirst(thirst + amount)


func heal(amount: float) -> void:
	set_health(health + amount)


func damage(amount: float) -> void:
	_damage_cause = "health"
	if amount > 0.0:
		_play_sfx("hurt", 0.95, 1.05, -3.0)
	set_health(health - amount)


func _play_sfx(sfx_name: String, pitch_min: float = 1.0, pitch_max: float = 1.0, volume_db: float = 0.0) -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_sfx", sfx_name, pitch_min, pitch_max, volume_db)


# =============================================================
# TOD UND WIEDERBELEBEN
# =============================================================

func get_death_cause() -> String:
	return _damage_cause


## Reset the stats after the player presses RESPAWN on the death screen.
func respawn() -> void:
	is_dead = false
	stamina_regen_timer = 0.0
	_was_sprinting = false
	_damage_cause = ""
	health = clampf(max_health * respawn_health_ratio, 1.0, max_health)
	hunger = clampf(max_hunger * respawn_hunger_ratio, 0.0, max_hunger)
	thirst = clampf(max_thirst * respawn_thirst_ratio, 0.0, max_thirst)
	stamina = clampf(max_stamina * respawn_stamina_ratio, 0.0, max_stamina)
	emit_all()
