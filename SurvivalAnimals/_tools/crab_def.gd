extends "res://SurvivalAnimals/_tools/animal_kit.gd"
## Data driven crab builder (flat carapace, two claws, eight legs, sideways shuffle).

var sp: Dictionary = {}
var S := 0.36          # carapace width scale


func f(key: String, def: float) -> float:
	return float(sp.get(key, def))


func define() -> void:
	cells = sp["cells"]
	S = f("size", 0.36)
	bone("Root", "", Vector3(0, 0, 0))
	bone("Body", "Root", Vector3(0, S * 0.20, 0))
	bone("ClawL", "Body", Vector3(S * 0.34, S * 0.22, -S * 0.30))
	bone("ClawR", "Body", Vector3(-S * 0.34, S * 0.22, -S * 0.30))
	for i in 4:
		var z := -S * 0.24 + float(i) * S * 0.16
		bone("LegL%d" % i, "Body", Vector3(S * 0.44, S * 0.20, z))
		bone("LegR%d" % i, "Body", Vector3(-S * 0.44, S * 0.20, z))


func geometry(b: Buf) -> void:
	# carapace
	use(b, "shell", "Body")
	ell(b, Vector3(0, S * 0.24, 0), Vector3(S * 0.56, S * 0.20, S * 0.42), 14, 8)
	use(b, "belly", "Body")
	ell(b, Vector3(0, S * 0.15, 0), Vector3(S * 0.46, S * 0.09, S * 0.34), 10, 6)
	if cells.has("shell_light"):
		use(b, "shell_light", "Body")
		ell(b, Vector3(0, S * 0.38, -S * 0.04), Vector3(S * 0.26, S * 0.06, S * 0.20), 8, 5)
	# eye stalks
	use(b, "shell", "Body")
	for sx in [1.0, -1.0]:
		tube(b, [Vector3(sx * S * 0.13, S * 0.30, -S * 0.34), Vector3(sx * S * 0.15, S * 0.40, -S * 0.40)], [S * 0.04, S * 0.032], 6, false, false)
		use(b, "eye", "Body")
		ell(b, Vector3(sx * S * 0.15, S * 0.42, -S * 0.41), Vector3(S * 0.042, S * 0.042, S * 0.042), 8, 5)
		use(b, "shell", "Body")
	# claws
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		use(b, "shell", "Claw" + s)
		tube(b, [Vector3(sx * S * 0.30, S * 0.20, -S * 0.24), Vector3(sx * S * 0.40, S * 0.24, -S * 0.42), Vector3(sx * S * 0.44, S * 0.26, -S * 0.52)],
			[S * 0.070, S * 0.062, S * 0.075], 7, true, false)
		use(b, "claw", "Claw" + s)
		ell(b, Vector3(sx * S * 0.46, S * 0.26, -S * 0.62), Vector3(S * 0.11, S * 0.08, S * 0.15), 10, 6)
		ell(b, Vector3(sx * S * 0.43, S * 0.33, -S * 0.72), Vector3(S * 0.06, S * 0.045, S * 0.11), 8, 5)
		ell(b, Vector3(sx * S * 0.50, S * 0.20, -S * 0.70), Vector3(S * 0.05, S * 0.035, S * 0.09), 8, 5)
	# legs
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		for i in 4:
			var z := -S * 0.24 + float(i) * S * 0.16
			use(b, "leg", "Leg%s%d" % [s, i])
			var d: float = (float(i) - 1.5) * S * 0.05
			var p0 := Vector3(sx * S * 0.42, S * 0.20, z)
			var p1 := Vector3(sx * S * 0.60, S * 0.26, z + d * 0.6)
			var p2 := Vector3(sx * S * 0.70, S * 0.05, z + d)
			var p3 := Vector3(sx * S * 0.72, 0.0, z + d * 1.2)
			tube(b, [p0, p1, p2, p3], [S * 0.075, S * 0.060, S * 0.035, S * 0.015], 6, true, true)


func animations() -> Dictionary:
	var out := {}
	var leg_rot := {}
	for s in ["L", "R"]:
		for i in 4:
			leg_rot["Leg%s%d" % [s, i]] = kf([[0, Vector3(0, 0, 0)], [3.0, Vector3(0, 0, 0)]])
	var rot := {
		"Body": func(t): return Vector3(0.0, 0.0, 2.0 * sn(t, 3.0)),
		"ClawL": func(t): return Vector3(4.0 + 6.0 * sn(t, 1.5), 0.0, 4.0 * sn(t, 3.0)),
		"ClawR": func(t): return Vector3(4.0 + 6.0 * sn(t, 1.5, 0.5), 0.0, -4.0 * sn(t, 3.0)),
	}
	rot.merge(leg_rot)
	out["idle"] = make_anim(3.0, true, 24, rot, {"Body": func(t): return Vector3(0, 0.005 * sn(t, 3.0), 0)})
	out["walk"] = shuffle(0.7, 16.0)
	out["run"] = shuffle(0.42, 26.0)
	out["flee"] = shuffle(0.36, 30.0)
	# eat: claws bring food to the mouth
	out["eat"] = make_anim(2.0, true, 20, {
		"Body": func(t): return Vector3(-3.0, 0.0, 0.0),
		"ClawL": func(t): return Vector3(-24.0 + 10.0 * sn(t, 0.5), -20.0, 0.0),
		"ClawR": func(t): return Vector3(-24.0 + 10.0 * sn(t, 0.5, 0.5), 20.0, 0.0),
		"LegL0": kf([[0, Vector3(0, 0, 0)], [2.0, Vector3(0, 0, 0)]]),
		"LegR0": kf([[0, Vector3(0, 0, 0)], [2.0, Vector3(0, 0, 0)]]),
		"LegL1": kf([[0, Vector3(0, 0, 0)], [2.0, Vector3(0, 0, 0)]]),
		"LegR1": kf([[0, Vector3(0, 0, 0)], [2.0, Vector3(0, 0, 0)]]),
		"LegL2": kf([[0, Vector3(0, 0, 0)], [2.0, Vector3(0, 0, 0)]]),
		"LegR2": kf([[0, Vector3(0, 0, 0)], [2.0, Vector3(0, 0, 0)]]),
		"LegL3": kf([[0, Vector3(0, 0, 0)], [2.0, Vector3(0, 0, 0)]]),
		"LegR3": kf([[0, Vector3(0, 0, 0)], [2.0, Vector3(0, 0, 0)]]),
	}, {"Body": func(t): return Vector3(0, 0.004 * sn(t, 0.5), 0)})
	# sleep: legs tucked, body low
	rot = {
		"Body": kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]]),
		"ClawL": kf([[0, Vector3(-18, -30, 0)], [4.0, Vector3(-18, -30, 0)]]),
		"ClawR": kf([[0, Vector3(-18, 30, 0)], [4.0, Vector3(-18, 30, 0)]]),
	}
	for s in ["L", "R"]:
		for i in 4:
			rot["Leg%s%d" % [s, i]] = kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]])
	out["sleep"] = make_anim(4.0, true, 8, rot, {"Body": func(t): return Vector3(0, -0.035 + 0.005 * sn(t, 4.0), 0)})
	# attack: both claws snap forward
	out["attack"] = make_anim(0.7, false, 20, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.2, Vector3(6, 0, 0)], [0.35, Vector3(-8, 0, 0)], [0.7, Vector3(0, 0, 0)]]),
		"ClawL": kf([[0, Vector3(0, 0, 0)], [0.2, Vector3(34, -10, 0)], [0.35, Vector3(-30, 24, 0)], [0.7, Vector3(0, 0, 0)]]),
		"ClawR": kf([[0, Vector3(0, 0, 0)], [0.2, Vector3(34, 10, 0)], [0.35, Vector3(-30, -24, 0)], [0.7, Vector3(0, 0, 0)]]),
		"LegL0": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, 0, 14)], [0.7, Vector3(0, 0, 0)]]),
		"LegR0": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, 0, -14)], [0.7, Vector3(0, 0, 0)]]),
		"LegL1": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, 0, 10)], [0.7, Vector3(0, 0, 0)]]),
		"LegR1": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, 0, -10)], [0.7, Vector3(0, 0, 0)]]),
		"LegL2": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, 0, 8)], [0.7, Vector3(0, 0, 0)]]),
		"LegR2": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, 0, -8)], [0.7, Vector3(0, 0, 0)]]),
		"LegL3": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, 0, 6)], [0.7, Vector3(0, 0, 0)]]),
		"LegR3": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, 0, -6)], [0.7, Vector3(0, 0, 0)]]),
	}, {"Body": kf([[0, Vector3(0, 0, 0)], [0.2, Vector3(0, 0.02, 0.04)], [0.35, Vector3(0, -0.01, -0.10)], [0.7, Vector3(0, 0, 0)]])})
	out["take_damage"] = make_anim(0.5, false, 16, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(6, 0, 16)], [0.3, Vector3(-4, 0, -8)], [0.5, Vector3(0, 0, 0)]]),
		"ClawL": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(24, -16, 0)], [0.5, Vector3(0, 0, 0)]]),
		"ClawR": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(24, 16, 0)], [0.5, Vector3(0, 0, 0)]]),
		"LegL0": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, 0, 16)], [0.5, Vector3(0, 0, 0)]]),
		"LegR0": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, 0, -16)], [0.5, Vector3(0, 0, 0)]]),
		"LegL1": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, 0, 12)], [0.5, Vector3(0, 0, 0)]]),
		"LegR1": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, 0, -12)], [0.5, Vector3(0, 0, 0)]]),
		"LegL2": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, 0, 10)], [0.5, Vector3(0, 0, 0)]]),
		"LegR2": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, 0, -10)], [0.5, Vector3(0, 0, 0)]]),
		"LegL3": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, 0, 8)], [0.5, Vector3(0, 0, 0)]]),
		"LegR3": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, 0, -8)], [0.5, Vector3(0, 0, 0)]]),
	}, {"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, -0.02, 0.05)], [0.5, Vector3(0, 0, 0)]])})
	# death: flips onto its back
	rot = {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.4, Vector3(0, 0, 60)], [0.8, Vector3(0, 0, 170)], [1.2, Vector3(0, 0, 178)]]),
		"ClawL": kf([[0, Vector3(0, 0, 0)], [1.2, Vector3(-30, -20, 0)]]),
		"ClawR": kf([[0, Vector3(0, 0, 0)], [1.2, Vector3(-30, 20, 0)]]),
	}
	for s in ["L", "R"]:
		for i in 4:
			rot["Leg%s%d" % [s, i]] = kf([[0, Vector3(0, 0, 0)], [1.2, Vector3(0, 0, 0)]])
	out["death"] = make_anim(1.2, false, 20, rot, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.4, Vector3(0, 0.05, 0)], [0.8, Vector3(0, 0.02, 0)], [1.2, Vector3(0, 0.01, 0)]]),
	})
	return out


func shuffle(dur: float, amp: float) -> Animation:
	var rot := {
		"Body": func(t): return Vector3(0.0, 0.0, 2.5 * sn(t, dur)),
		"ClawL": func(t): return Vector3(6.0, 0.0, 6.0 * sn(t, dur)),
		"ClawR": func(t): return Vector3(6.0, 0.0, -6.0 * sn(t, dur)),
	}
	for i in 4:
		var ph := 0.0 if i % 2 == 0 else 0.5
		var ph2 := 0.5 if i % 2 == 0 else 0.0
		rot["LegL%d" % i] = func(t): return Vector3(0.0, 0.0, amp * sn(t, dur, ph))
		rot["LegR%d" % i] = func(t): return Vector3(0.0, 0.0, -amp * sn(t, dur, ph2))
	return make_anim(dur, true, 14, rot, {"Body": func(t): return Vector3(0, 0.008 * cos(2.0 * TAU * t / dur), 0)})
