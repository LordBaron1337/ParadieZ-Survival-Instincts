extends Control


# =============================================================
# EINSTELLUNGEN - HIER WERTE AENDERN
# =============================================================

@export_group("Welcher Wert")
@export var stat_name: String = "health"   # health, hunger, thirst oder stamina

@export_group("Symbol")
@export var icon: Texture2D                # Bild fuer die Mitte, weiss auf transparent
@export var icon_size: float = 28.0
@export var tint_icon_with_ring_color: bool = true
@export var symbol_text: String = "H"      # Reserve, falls kein Icon gesetzt ist

@export_group("Aussehen")
@export var ring_color: Color = Color(0.85, 0.2, 0.2)
@export var background_color: Color = Color(0.06, 0.05, 0.04, 0.7)
@export var ring_width: float = 6.0
@export var ring_radius: float = 26.0
@export var smooth_speed: float = 6.0
@export var stamina_smooth_speed: float = 12.0 # Ausdauer reagiert schneller (passt besser zum Laufen)
@export var instant_update: bool = false        # Ring folgt dem Wert ohne Verzoegerung

@export_group("Layout")
@export var visual_offset: Vector2 = Vector2(0, -6) # Ringe etwas nach oben schieben

@export_group("Survival Stil")
@export var survival_style: bool = true     # Rustikaler Look: Leder, Bronze, weiche Platte
@export var icon_plate: bool = true         # Dunkle Platte hinter dem Symbol (bessere Lesbarkeit)
@export var segmented_fill: bool = false    # Fuellring in Segmenten statt durchgehend
@export var segment_count: int = 12
@export var segment_gap_deg: float = 3.0    # Luecke zwischen den Segmenten

@export_group("Rahmen")
@export var effect_frame: bool = true
@export var frame_color: Color = Color(0.10, 0.08, 0.06, 0.95)   # dunkles Leder
@export var frame_edge_color: Color = Color(0.62, 0.48, 0.28, 0.9) # Bronze/Messing
@export var frame_width: float = 2.5
@export var frame_gap: float = 5.0
@export var frame_shadow: bool = true
@export var frame_ticks: bool = true
@export var frame_tick_count: int = 12

@export_group("Effekte")
@export var effect_flash_on_loss: bool = true    # Rotes Aufblitzen bei Verlust
@export var effect_flash_on_gain: bool = true    # Helles Aufblitzen bei Gewinn
@export var effect_low_pulse: bool = true        # Pulsieren bei wenig
@export var effect_special: bool = true          # Der eigene Effekt pro Wert
@export var low_threshold: float = 0.25          # Ab hier gilt der Wert als niedrig
@export var pulse_speed: float = 4.0
@export var heartbeat_only_on_damage: bool = true  # Herz schlaegt nur nach Schaden
@export var heartbeat_duration: float = 4.0        # Sekunden, die es nach Schaden schlaegt


# =============================================================
# INTERNE WERTE
# =============================================================

var target_ratio: float = 1.0
var shown_ratio: float = 1.0
var last_ratio: float = 1.0
var connected: bool = false

var time_passed: float = 0.0
var flash_loss: float = 0.0    # 1.0 = frisch aufgeblitzt, sinkt auf 0
var flash_gain: float = 0.0
var heartbeat_timer: float = 0.0   # Restzeit, in der das Herz schlaegt


# =============================================================
# START
# =============================================================

func _ready() -> void:
	var extent := ring_radius + ring_width * 0.5 + frame_gap + frame_width + 16.0
	custom_minimum_size = Vector2(extent * 2.0, extent * 2.0)

	# Im Editor nicht mit dem Spieler verbinden
	if Engine.is_editor_hint():
		return

	# Einen Frame warten, damit der Player sicher in der Szene ist
	await get_tree().process_frame
	try_connect()

	# Falls es noch nicht geklappt hat: bis zu zehnmal erneut versuchen
	var tries := 0
	while not connected and tries < 10:
		await get_tree().create_timer(0.2).timeout
		try_connect()
		tries += 1

	if not connected:
		push_warning("Ring '%s': kein Node in der Gruppe player_stats gefunden." % stat_name)


func try_connect() -> void:
	if connected:
		return
	var stats := get_tree().get_first_node_in_group("player_stats")
	if stats:
		stats.stat_changed.connect(_on_stat_changed)
		connected = true
		if stats.has_method("emit_all"):
			stats.emit_all()


func _on_stat_changed(changed_name: String, value: float, max_value: float) -> void:
	if changed_name != stat_name or max_value <= 0.0:
		return
	set_stat(value, max_value)


# Kann auch manuell vom Player aufgerufen werden (z. B. fuer exakte Sync-Steuerung)
func set_stat(value: float, max_value: float) -> void:
	var new_ratio: float = clamp(value / max_value, 0.0, 1.0)

	# Ausdauer: keine Verlust/Gewinn-Blitze bei normalem Drain/Regen,
	# damit der Ring beim Laufen ruhig und synchron bleibt.
	if stat_name == "stamina":
		target_ratio = new_ratio
		last_ratio = new_ratio
		# Bei instant_update sofort setzen, sonst sanft im _process nachziehen.
		if instant_update:
			shown_ratio = new_ratio
			queue_redraw()
		return

	# Spruenge erkennen: Hunger und Durst aendern sich staendig ein kleines bisschen,
	# deshalb zaehlt nur eine echte Aenderung ab 4 Prozent
	var change := new_ratio - last_ratio
	if change < -0.04:
		flash_loss = 1.0
		last_ratio = new_ratio
		# Schaden am Leben loest den Herzschlag aus
		if stat_name == "health":
			heartbeat_timer = heartbeat_duration
	elif change > 0.04:
		flash_gain = 1.0
		last_ratio = new_ratio
	elif abs(change) > 0.0:
		# Langsame Aenderungen nachfuehren, ohne Blitz
		last_ratio = move_toward(last_ratio, new_ratio, 0.01)

	target_ratio = new_ratio


# =============================================================
# JEDEN FRAME
# =============================================================

func _process(delta: float) -> void:
	time_passed += delta

	# Ring zum Zielwert bewegen:
	# - Ausdauer: schnell/synchron zum Lauf (oder sofort bei instant_update)
	# - andere Werte: weich
	if instant_update:
		shown_ratio = target_ratio
	elif stat_name == "stamina":
		shown_ratio = move_toward(shown_ratio, target_ratio, stamina_smooth_speed * delta)
	else:
		shown_ratio = lerp(shown_ratio, target_ratio, clamp(smooth_speed * delta, 0.0, 1.0))

	# Blitze abklingen lassen
	flash_loss = max(flash_loss - delta * 2.5, 0.0)
	flash_gain = max(flash_gain - delta * 2.5, 0.0)

	# Herzschlag-Zeit herunterzaehlen
	heartbeat_timer = max(heartbeat_timer - delta, 0.0)

	queue_redraw()


# =============================================================
# ZEICHNEN
# =============================================================

func _draw() -> void:
	var center := size / 2.0 + visual_offset
	var start_angle := -PI / 2.0   # Oben anfangen

	var is_low := shown_ratio <= low_threshold

	# Pulsieren: ein sanfter Wert zwischen 0 und 1
	var pulse := 0.0
	if effect_low_pulse and is_low:
		pulse = (sin(time_passed * pulse_speed) + 1.0) / 2.0

	# --- Weiche dunkle Platte hinter allem (Tiefe + Lesbarkeit) ---
	if survival_style:
		_draw_vignette(center)

	# --- Runder Rahmen ---
	if effect_frame:
		_draw_rounded_frame(center, pulse)

	# --- Hintergrund-Ring (dunkle Furche) ---
	var groove := background_color
	if survival_style:
		groove = groove.lerp(Color(0.0, 0.0, 0.0), 0.45)
	draw_arc(center, ring_radius, 0.0, TAU, 64, groove, ring_width, true)

	# --- Fuell-Ring mit Farbe je nach Effekt ---
	var fill_color := ring_color

	if effect_flash_on_loss and flash_loss > 0.0:
		fill_color = fill_color.lerp(Color(1.0, 0.25, 0.25), flash_loss * 0.8)
	if effect_flash_on_gain and flash_gain > 0.0:
		fill_color = fill_color.lerp(Color.WHITE, flash_gain * 0.7)
	if pulse > 0.0:
		fill_color = fill_color.lerp(Color.WHITE, pulse * 0.35)

	# Ausdauer flackert, wenn sie ganz leer ist
	if effect_special and stat_name == "stamina" and shown_ratio < 0.02:
		var flicker := 1.0 if int(time_passed * 10.0) % 2 == 0 else 0.3
		fill_color.a = flicker

	if shown_ratio > 0.001:
		_draw_fill_arc(center, start_angle, fill_color)

	# --- Durst: Ein Tropfen laeuft am Fuellende des Rings ---
	if effect_special and stat_name == "thirst" and shown_ratio > 0.02:
		var drop_angle := start_angle + TAU * shown_ratio
		var drop_pos := center + Vector2(cos(drop_angle), sin(drop_angle)) * ring_radius
		var drop_size := ring_width * (0.55 + 0.15 * sin(time_passed * 5.0))
		draw_circle(drop_pos, drop_size, Color(1, 1, 1, 0.85))

	# --- Dunkle Platte hinter dem Symbol ---
	if survival_style and icon_plate:
		_draw_icon_plate(center)

	# --- Symbol in der Mitte ---
	var symbol_offset := Vector2.ZERO
	var symbol_scale := 1.0
	var symbol_rotation := 0.0

	if effect_special:
		match stat_name:
			"health":
				# Herzschlag nur nach Schaden oder bei niedrigem Leben
				var beating := (not heartbeat_only_on_damage) or heartbeat_timer > 0.0 or is_low
				if beating:
					var beat_speed := 1.2 + (1.0 - shown_ratio) * 1.5
					var t := fmod(time_passed * beat_speed, 1.0)
					var beat := 0.0
					if t < 0.12:
						beat = sin(t / 0.12 * PI)
					elif t > 0.22 and t < 0.34:
						beat = sin((t - 0.22) / 0.12 * PI) * 0.7

					# Am Ende der Schlagzeit sanft ausklingen
					var fade := 1.0
					if not is_low and heartbeat_only_on_damage:
						fade = clamp(heartbeat_timer / 1.0, 0.0, 1.0)
					symbol_scale = 1.0 + beat * 0.18 * fade
			"hunger":
				# Wackeln, wenn der Hunger niedrig ist
				if is_low:
					symbol_rotation = sin(time_passed * 14.0) * 0.18
			"thirst":
				# Sanftes Auf und Ab
				symbol_offset.y = sin(time_passed * 2.5) * 1.5
			"stamina":
				# Leichtes Zittern, wenn fast leer
				if is_low:
					symbol_offset.x = sin(time_passed * 40.0) * 1.2

	draw_set_transform(center + symbol_offset, symbol_rotation, Vector2(symbol_scale, symbol_scale))

	if icon:
		var icon_rect := Rect2(-Vector2(icon_size, icon_size) / 2.0, Vector2(icon_size, icon_size))
		var icon_color := ring_color if tint_icon_with_ring_color else Color.WHITE

		# Weicher Schatten hinter dem Symbol
		draw_texture_rect(icon, Rect2(icon_rect.position + Vector2(1.2, 1.6), icon_rect.size), false, Color(0, 0, 0, 0.45))
		draw_texture_rect(icon, icon_rect, false, icon_color.lerp(Color.WHITE, pulse * 0.4))
	else:
		var font := ThemeDB.fallback_font
		var font_size := 18
		var text_size := font.get_string_size(symbol_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		draw_string(font, Vector2(-text_size.x / 2.0, text_size.y / 4.0), symbol_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color.WHITE)

	# Zeichen-Transformation zuruecksetzen
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# =============================================================
# SURVIVAL-EXTRAS
# =============================================================

# Bestimmte "Zufallszahl" pro Index: immer gleich, kein Ruckeln zwischen Frames
func _hash01(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)


# Weiche dunkle Platte hinter dem ganzen Ring
func _draw_vignette(center: Vector2) -> void:
	var r := ring_radius + ring_width * 0.5 + frame_gap + frame_width
	var steps := 6
	for i in range(steps):
		# Von außen (sehr schwach) nach innen (deutlich dunkler) uebereinander
		var t := float(i) / float(steps - 1)
		var rad := r * (1.9 - t * 0.85)
		draw_circle(center, rad, Color(0.0, 0.0, 0.0, 0.05))


# Dunkle Platte hinter dem Symbol, damit das Icon auf hellem Grund lesbar bleibt
func _draw_icon_plate(center: Vector2) -> void:
	var plate_r: float = maxf(icon_size, ring_width * 2.0) * 0.75 + 6.0

	# Weicher Rand
	for i in range(4):
		var t := float(i) / 3.0
		draw_circle(center, plate_r * (1.35 - t * 0.35), Color(0.0, 0.0, 0.0, 0.08 + t * 0.10))

	# Platte selbst
	draw_circle(center, plate_r, Color(0.04, 0.04, 0.05, 0.75))

	# Feiner Bronze-Rim
	draw_arc(center, plate_r + 1.0, 0.0, TAU, 64, Color(frame_edge_color.r, frame_edge_color.g, frame_edge_color.b, 0.35), 1.0, true)


# =============================================================
# RAHMEN-ZEICHNUNG
# =============================================================

func _draw_rounded_frame(center: Vector2, pulse: float) -> void:
	var frame_radius := ring_radius + ring_width * 0.5 + frame_gap + frame_width * 0.5
	var frame_outer := frame_radius + frame_width * 0.5

	# Weicher Schatten unter dem Rahmen
	if frame_shadow:
		draw_arc(
			center + Vector2(0.0, 2.0),
			frame_radius,
			0.0,
			TAU,
			96,
			Color(0, 0, 0, 0.4),
			frame_width + 3.0,
			true
		)

	# Dunkle Vertiefung unter dem Rahmen (gibt Tiefe wie ein eingelassener Ring)
	if survival_style:
		draw_arc(center, frame_radius, 0.0, TAU, 96, Color(0, 0, 0, 0.55), frame_width + 2.5, true)

	# Grundrahmen (Leder)
	draw_arc(center, frame_radius, 0.0, TAU, 96, frame_color, frame_width, true)

	# Feine Kantenlichter, die bei niedrigem Wert mit der Ringfarbe pulsieren
	var edge_color := frame_edge_color
	if effect_low_pulse and pulse > 0.0:
		edge_color = edge_color.lerp(ring_color, pulse * 0.45)

	# Matte Innenkante
	draw_arc(
		center,
		frame_radius - frame_width * 0.5 + 0.5,
		0.0,
		TAU,
		96,
		Color(edge_color.r, edge_color.g, edge_color.b, 0.3),
		1.0,
		true
	)

	# Metallische Außenkante
	draw_arc(
		center,
		frame_radius + frame_width * 0.5 - 0.5,
		0.0,
		TAU,
		96,
		Color(edge_color.r, edge_color.g, edge_color.b, 0.6),
		1.0,
		true
	)

	# Lichtschein von oben links, als waere der Rahmen leicht angewetzt
	if survival_style:
		draw_arc(
			center,
			frame_radius + frame_width * 0.5 - 0.5,
			-PI * 1.05,
			-PI * 0.15,
			64,
			Color(1.0, 0.95, 0.85, 0.10),
			1.5,
			true
		)

	# Optionale Tick-Markierungen am äußeren Rand
	if frame_ticks and frame_tick_count > 0:
		for i in range(frame_tick_count):
			var angle := TAU * float(i) / float(frame_tick_count) - PI / 2.0
			var tick_len := 2.5
			var tick_alpha := 0.45

			if survival_style:
				# Ungleich lange, leicht verdrehte Ticks: wirken handgemacht
				var h := _hash01(i)
				tick_len = 2.0 + h * 2.5
				if i % 3 == 0:
					tick_len += 2.0
					tick_alpha = 0.6
				tick_alpha *= 0.7 + 0.3 * _hash01(i + 57)
				angle += (_hash01(i + 91) - 0.5) * 0.05

			var dir := Vector2(cos(angle), sin(angle))
			var inner := center + dir * (frame_outer - frame_width * 0.15)
			var outer := center + dir * (frame_outer + tick_len)
			draw_line(inner, outer, Color(edge_color.r, edge_color.g, edge_color.b, tick_alpha), 1.0, true)


# =============================================================
# FUELLRING
# =============================================================

func _draw_fill_arc(center: Vector2, start_angle: float, color: Color) -> void:
	var sweep := TAU * shown_ratio

	if segmented_fill and segment_count > 1:
		# Fuellring als Kerben: jedes Segment ist ganz oder zeigt den Rest
		var seg := TAU / float(segment_count)
		var gap := deg_to_rad(segment_gap_deg)
		for i in range(segment_count):
			var s := start_angle + seg * float(i)
			var e := s + seg - gap
			var limit := start_angle + sweep
			if e <= limit - 0.001:
				draw_arc(center, ring_radius, s, e, 16, color, ring_width, true)
			else:
				var partial_end := minf(e, limit)
				if partial_end > s + 0.02:
					draw_arc(center, ring_radius, s, partial_end, 16, color, ring_width, true)
				break
	else:
		draw_arc(center, ring_radius, start_angle, start_angle + sweep, 64, color, ring_width, true)

	# Feine Glanzlinie im Fuellring (wie poliertes Metall)
	if shown_ratio > 0.06 and color.a > 0.1:
		draw_arc(
			center,
			ring_radius - ring_width * 0.22,
			start_angle,
			start_angle + sweep * 0.98,
			48,
			Color(1, 1, 1, 0.10),
			ring_width * 0.3,
			true
		)

	# Abgerundete Enden
	var cap_radius := ring_width * 0.5
	var start_pos := center + Vector2(cos(start_angle), sin(start_angle)) * ring_radius
	draw_circle(start_pos, cap_radius, color)

	if sweep < TAU - 0.001:
		var end_angle := start_angle + sweep
		var end_pos := center + Vector2(cos(end_angle), sin(end_angle)) * ring_radius
		draw_circle(end_pos, cap_radius, color)
