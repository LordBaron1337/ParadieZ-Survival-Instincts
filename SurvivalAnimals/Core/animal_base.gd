extends CharacterBody3D
class_name SurvivalAnimal
## Base controller for every SurvivalAnimals creature.
## Stats, drops and AI tuning come from the animal JSON (Data/<id>.json).
## States: idle, eat, sleep, wander, return, flee, chase, attack, hit, dead.

signal died(animal: SurvivalAnimal, drops: Array)

const GRAVITY := 18.0

@export var animal_id := ""

var data: Dictionary = {}
var stats: Dictionary = {}
var max_health := 50.0
var health := 50.0
var behavior := "passive"
var state := "idle"
var home := Vector3.ZERO
var target := Vector3.ZERO
var provoked := false
var dead := false

var _player: Node3D = null
var _state_time := 0.0
var _timer := 2.0
var _attack_cd := 0.0
var _hit_cooldown := 0.0
var _hover_y := 0.0
var _stuck_time := 0.0
var _anim_played := ""

@onready var anim: AnimationPlayer = get_node_or_null("AnimationPlayer")


func _ready() -> void:
	if animal_id == "":
		animal_id = String(get_meta("animal_id", "deer"))
	_load_data()
	max_health = float(stats.get("health", 50.0))
	health = max_health
	behavior = String(stats.get("behavior", "passive"))
	home = global_position
	_hover_y = global_position.y + float(stats.get("hover_height", 0.0))
	_timer = randf_range(1.5, 4.0)
	_play("idle")


func _load_data() -> void:
	var path := String(get_meta("data_path", ""))
	if path != "" and FileAccess.file_exists(path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			stats = parsed
			return
	data = {}


func _stats_vec(key: String, fallback: Vector2) -> Vector2:
	var v = stats.get(key, null)
	if v is Array and v.size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return fallback


# ---------------------------------------------------------------- animation
func _play(anim_name: String, restart: bool = false, speed: float = 1.0) -> void:
	if anim == null or not anim.has_animation(anim_name):
		return
	if _anim_played == anim_name and not restart and anim.is_playing():
		anim.speed_scale = speed
		return
	_anim_played = anim_name
	anim.speed_scale = speed
	if restart:
		anim.stop()
	anim.play(anim_name)


func _set_state(new_state: String) -> void:
	state = new_state
	_state_time = 0.0
	match state:
		"idle":
			_timer = randf_range(2.5, 6.0)
			_play("idle")
		"eat":
			_timer = randf_range(3.0, 6.0)
			_play("eat")
		"sleep":
			_timer = randf_range(8.0, 16.0)
			_play("sleep")
		"wander", "return":
			_timer = 12.0
			_play("walk")
		"flee":
			_timer = 4.0
			_play("flee" if anim != null and anim.has_animation("flee") else "run", true)
		"chase":
			_play("fly" if bool(stats.get("flying", false)) else "run", true)
		"attack":
			_timer = 1.0
			_play("attack", true)
			_attack_cd = 1.4
		"hit":
			_timer = 0.5
			_play("take_damage", true)
		"dead":
			_play("death", true)
			anim.speed_scale = 1.0


# ---------------------------------------------------------------- AI
func _find_player() -> void:
	if is_instance_valid(_player):
		return
	var tree := get_tree()
	if tree == null:
		return
	_player = tree.get_first_node_in_group("player") as Node3D
	if _player == null and tree.current_scene != null:
		_player = tree.current_scene.find_child("Player", true, false) as Node3D


func _physics_process(delta: float) -> void:
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	if dead:
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		if not bool(stats.get("flying", false)):
			velocity.y -= GRAVITY * delta
		else:
			velocity.y = move_toward(velocity.y, 0.0, 12.0 * delta)
		move_and_slide()
		return
	_find_player()
	_state_time += delta
	_timer -= delta
	var flying := bool(stats.get("flying", false))
	var detect := float(stats.get("detect_range", 15.0))
	var dist := 9999.0
	var to_player := Vector3.ZERO
	if is_instance_valid(_player):
		to_player = _player.global_position - global_position
		dist = to_player.length()

	# ---- state reactions
	if state != "attack" and state != "hit":
		if behavior == "passive":
			if dist < minf(detect * 0.65, 14.0) or health < max_health * float(stats.get("flee_at_health", 0.5)):
				if state != "flee":
					_set_state("flee")
		elif behavior == "neutral":
			if provoked and dist < detect:
				if state != "chase":
					_set_state("chase")
		elif behavior == "aggressive":
			if dist < detect:
				if state != "chase":
					_set_state("chase")
	# ---- state machine
	match state:
		"idle", "eat", "sleep":
			_velocity_ground(delta, flying)
			if _timer <= 0.0:
				_decide_next()
		"wander", "return":
			var dir := (target - global_position)
			dir.y = 0.0
			if dir.length() < 0.8 or _timer <= 0.0:
				_set_state("idle")
			else:
				_move_along(dir.normalized(), float(stats.get("walk_speed", 2.0)), delta, flying)
		"flee":
			var away := -to_player
			away.y = 0.0
			if away.length() < 0.01:
				away = -global_transform.basis.z
			away = away.normalized()
			if _stuck_time > 0.6:
				away = away.rotated(Vector3.UP, randf_range(0.6, 1.4) * (1.0 if randf() > 0.5 else -1.0))
				_stuck_time = 0.0
			_move_along(away, float(stats.get("run_speed", 6.0)), delta, flying)
			if _timer <= 0.0 and dist > detect:
				_set_state("return")
				target = home
		"chase":
			var chase_range := 2.2 if not flying else 1.8
			if dist > detect * 1.6 or not is_instance_valid(_player):
				provoked = false
				_set_state("return")
				target = home
			elif dist < chase_range and _attack_cd <= 0.0:
				_set_state("attack")
			else:
				_move_along(to_player.normalized(), float(stats.get("run_speed", 6.0)), delta, flying)
		"attack":
			_velocity_ground(delta, flying)
			if _state_time > 0.42 and _state_time - delta <= 0.42:
				_deal_damage(dist)
			if _timer <= 0.0:
				if behavior == "neutral" or behavior == "aggressive":
					_set_state("chase")
				else:
					_set_state("idle")
		"hit":
			_velocity_ground(delta, flying)
			if _timer <= 0.0:
				_set_state("flee" if behavior == "passive" else "chase")
	# ---- stay near the home point
	if state != "flee" and state != "chase" and state != "return":
		var from_home := global_position - home
		from_home.y = 0.0
		if from_home.length() > 45.0:
			target = home
			_set_state("return")
	# ---- flying altitude
	if flying and not dead:
		var want_y := _hover_y
		if state == "idle" or state == "sleep" or state == "eat":
			want_y = home.y
		velocity.y = clampf((want_y - global_position.y) * 2.5, -4.0, 4.0)
		if state == "idle" and global_position.y > home.y + 0.5:
			_play("glide" if anim != null and anim.has_animation("glide") else "fly")
	move_and_slide()
	# stuck detection while fleeing
	if state == "flee" and Vector2(velocity.x, velocity.z).length() < 0.5:
		_stuck_time += delta
	else:
		_stuck_time = 0.0


func _velocity_ground(delta: float, flying: bool) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
	if not flying:
		velocity.y -= GRAVITY * delta


func _move_along(dir: Vector3, speed: float, delta: float, flying: bool) -> void:
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not flying:
		velocity.y -= GRAVITY * delta
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 6.0, 0.0, 1.0))
	if state == "wander" or state == "return":
		_play("fly" if flying else "walk", false, clampf(speed / maxf(float(stats.get("walk_speed", 2.0)), 0.1), 0.6, 2.0))


func _decide_next() -> void:
	var r := randf()
	if r < 0.55:
		target = home + Vector3(randf_range(-9.0, 9.0), 0.0, randf_range(-9.0, 9.0))
		_set_state("wander")
	elif r < 0.75:
		_set_state("eat")
	elif r < 0.82:
		_set_state("sleep")
	else:
		_set_state("idle")


func _deal_damage(dist: float) -> void:
	if dist > 3.2 or not is_instance_valid(_player):
		return
	var ps := _player.get_node_or_null("Stats") as Node
	if ps == null:
		ps = _player.get_node_or_null("PlayerStats") as Node
	if ps != null and ps.has_method("damage"):
		ps.call("damage", float(stats.get("damage", 0.0)))


# ---------------------------------------------------------------- damage and death
func take_hit(amount: float, from_pos: Vector3 = Vector3.ZERO) -> void:
	if dead:
		return
	if _hit_cooldown > 0.0:
		return
	_hit_cooldown = 0.3
	health -= amount
	if health <= 0.0:
		_die()
		return
	if behavior == "neutral" or behavior == "aggressive":
		provoked = true
	_set_state("hit")
	if from_pos != Vector3.ZERO:
		var push := global_position - from_pos
		push.y = 0.0
		if push.length() > 0.01:
			velocity += push.normalized() * 2.5


func _die() -> void:
	dead = true
	health = 0.0
	_set_state("dead")
	var shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape != null:
		shape.set_deferred("disabled", true)
	var drops := roll_drops()
	died.emit(self, drops)
	await get_tree().create_timer(14.0).timeout
	queue_free()


func roll_drops() -> Array:
	var out: Array = []
	var list = stats.get("drops", [])
	for d in list:
		if not (d is Dictionary):
			continue
		if randf() <= float(d.get("chance", 1.0)):
			out.append({
				"item": String(d.get("item", "")),
				"amount": randi_range(int(d.get("min", 1)), int(d.get("max", 1))),
			})
	return out
