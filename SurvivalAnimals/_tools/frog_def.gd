extends "res://SurvivalAnimals/_tools/animal_kit.gd"
## Data driven frog builder (short body, bulging eyes, folded hind legs, hop locomotion).

var sp: Dictionary = {}
var S := 0.16          # body length scale reference
var BY := 0.10


func f(key: String, def: float) -> float:
	return float(sp.get(key, def))


func define() -> void:
	cells = sp["cells"]
	S = f("size", 0.16)
	BY = S * 0.62
	bone("Root", "", Vector3(0, 0, 0))
	bone("Body", "Root", Vector3(0, BY, 0.02))
	bone("Head", "Body", Vector3(0, BY + S * 0.05, -S * 0.55))
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		bone("LegF%s_Up" % s, "Body", Vector3(sx * S * 0.55, BY - S * 0.05, -S * 0.30))
		bone("LegF%s_Lo" % s, "LegF%s_Up" % s, Vector3(sx * S * 0.60, 0.02, -S * 0.45))
		bone("LegB%s_Up" % s, "Body", Vector3(sx * S * 0.55, BY - S * 0.02, S * 0.22))
		bone("LegB%s_Lo" % s, "LegB%s_Up" % s, Vector3(sx * S * 0.95, BY * 0.55, S * 0.42))
		bone("LegB%s_Hf" % s, "LegB%s_Lo" % s, Vector3(sx * S * 0.95, 0.02, S * 0.12))


func geometry(b: Buf) -> void:
	use(b, "coat", "Body")
	ell(b, Vector3(0, BY, 0.02), Vector3(S * 0.62, S * 0.45, S * 0.82), 12, 8)
	use(b, "belly", "Body")
	ell(b, Vector3(0, BY - S * 0.20, 0.04), Vector3(S * 0.50, S * 0.22, S * 0.66), 10, 6)
	use(b, "coat", "Head")
	ell(b, Vector3(0, BY + S * 0.03, -S * 0.58), Vector3(S * 0.48, S * 0.36, S * 0.42), 12, 8)
	use(b, "belly", "Head")
	ell(b, Vector3(0, BY - S * 0.14, -S * 0.62), Vector3(S * 0.34, S * 0.18, S * 0.30), 8, 5)
	# eyes
	for sx in [1.0, -1.0]:
		use(b, "eye_ring", "Head")
		ell(b, Vector3(sx * S * 0.30, BY + S * 0.34, -S * 0.50), Vector3(S * 0.19, S * 0.19, S * 0.19), 8, 5)
		use(b, "eye", "Head")
		ell(b, Vector3(sx * S * 0.32, BY + S * 0.36, -S * 0.54), Vector3(S * 0.10, S * 0.10, S * 0.10), 8, 5)
	# front legs
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		use(b, "coat", "LegF" + s + "_Up")
		tube(b, [Vector3(sx * S * 0.45, BY - S * 0.10, -S * 0.34), Vector3(sx * S * 0.58, BY * 0.30, -S * 0.42)], [S * 0.09, S * 0.07], 6, true, false)
		use(b, "paw", "LegF" + s + "_Lo")
		tube(b, [Vector3(sx * S * 0.58, BY * 0.30, -S * 0.42), Vector3(sx * S * 0.62, 0.015, -S * 0.50)], [S * 0.06, S * 0.05], 6, false, false)
		ell(b, Vector3(sx * S * 0.64, 0.015, -S * 0.52), Vector3(S * 0.10, 0.012, S * 0.14), 8, 5)
		# hind legs (big folded)
		use(b, "coat", "LegB" + s + "_Up")
		ell(b, Vector3(sx * S * 0.65, BY - S * 0.02, S * 0.18), Vector3(S * 0.20, S * 0.24, S * 0.34), 10, 6)
		use(b, "coat", "LegB" + s + "_Lo")
		tube(b, [Vector3(sx * S * 0.70, BY * 0.70, S * 0.32), Vector3(sx * S * 0.95, BY * 0.30, S * 0.42)], [S * 0.11, S * 0.08], 6, false, false)
		use(b, "paw", "LegB" + s + "_Hf")
		ell(b, Vector3(sx * S * 0.98, 0.014, S * 0.22), Vector3(S * 0.16, 0.013, S * 0.30), 8, 5)


func animations() -> Dictionary:
	var out := {}
	out["idle"] = make_anim(2.6, true, 24, {
		"Body": func(t): return Vector3(0.8 * sn(t, 2.6), 0, 0),
		"Head": func(t): return Vector3(-2.0 + 2.5 * sn(t, 1.3), 4.0 * sn(t, 2.6, 0.2), 0),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [2.6, Vector3(0, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [2.6, Vector3(0, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [2.6, Vector3(0, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [2.6, Vector3(0, 0, 0)]]),
		"LegBL_Lo": kf([[0, Vector3(0, 0, 0)], [2.6, Vector3(0, 0, 0)]]),
		"LegBR_Lo": kf([[0, Vector3(0, 0, 0)], [2.6, Vector3(0, 0, 0)]]),
	}, {
		"Body": func(t): return Vector3(0, 0.004 * sn(t, 2.6), 0),
	})
	out["walk"] = hop(0.55, 0.05, 26.0)
	out["run"] = hop(0.34, 0.10, 40.0)
	out["flee"] = hop(0.30, 0.12, 44.0)
	# eat: head dips, throat pulses
	out["eat"] = make_anim(1.8, true, 20, {
		"Head": func(t): return Vector3(-14.0 - 8.0 * maxf(0.0, sn(t, 0.6)), 6.0 * sn(t, 1.8), 0),
		"Body": func(t): return Vector3(-3.0, 0, 0),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [1.8, Vector3(0, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [1.8, Vector3(0, 0, 0)]]),
	}, {"Body": func(t): return Vector3(0, 0.006 * sn(t, 0.6), 0)})
	# sleep: flattened out
	out["sleep"] = make_anim(4.0, true, 8, {
		"Body": kf([[0, Vector3(2, 0, 0)], [4.0, Vector3(2, 0, 0)]]),
		"Head": kf([[0, Vector3(-8, 10, 0)], [4.0, Vector3(-8, 10, 0)]]),
		"LegFL_Up": kf([[0, Vector3(24, 0, 0)], [4.0, Vector3(24, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(24, 0, 0)], [4.0, Vector3(24, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(20, 0, 0)], [4.0, Vector3(20, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(20, 0, 0)], [4.0, Vector3(20, 0, 0)]]),
		"LegBL_Lo": kf([[0, Vector3(-40, 0, 0)], [4.0, Vector3(-40, 0, 0)]]),
		"LegBR_Lo": kf([[0, Vector3(-40, 0, 0)], [4.0, Vector3(-40, 0, 0)]]),
	}, {"Body": func(t): return Vector3(0, -0.035 + 0.006 * sn(t, 4.0), 0)})
	# attack: jump lunge with open mouth (head thrust)
	out["attack"] = make_anim(0.8, false, 20, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-14, 0, 0)], [0.45, Vector3(16, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-18, 0, 0)], [0.45, Vector3(24, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-30, 0, 0)], [0.45, Vector3(30, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-30, 0, 0)], [0.45, Vector3(30, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.45, Vector3(-20, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [0.45, Vector3(-20, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
	}, {"Body": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(0, -0.02, 0.05)], [0.45, Vector3(0, 0.16, -0.20)], [0.62, Vector3(0, 0.02, -0.10)], [0.8, Vector3(0, 0, 0)]])})
	out["take_damage"] = make_anim(0.45, false, 16, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.1, Vector3(6, 0, 14)], [0.3, Vector3(-4, 0, -6)], [0.45, Vector3(0, 0, 0)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.1, Vector3(16, 20, 0)], [0.45, Vector3(0, 0, 0)]]),
	}, {"Body": kf([[0, Vector3(0, 0, 0)], [0.1, Vector3(0, -0.02, 0.06)], [0.45, Vector3(0, 0, 0)]])})
	# death: belly up
	out["death"] = make_anim(1.2, false, 20, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(6, 0, 88)], [1.2, Vector3(4, 0, 92)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-14, 20, 0)], [1.2, Vector3(-10, 26, 0)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.6, Vector3(-26, 0, 0)], [1.2, Vector3(-18, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [0.6, Vector3(-16, 0, 0)], [1.2, Vector3(-8, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [0.6, Vector3(-36, 0, 0)], [1.2, Vector3(-26, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [0.6, Vector3(-20, 0, 0)], [1.2, Vector3(-12, 0, 0)]]),
	}, {"Body": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(0, -0.03, 0)], [1.2, Vector3(0, -0.04, 0)]])})
	return out


func hop(dur: float, height: float, leg: float) -> Animation:
	return make_anim(dur, true, 12, {
		"LegBL_Up": func(t): return Vector3(-leg * maxf(0.0, cos(TAU * t / dur)), 0, 0)
		,
		"LegBR_Up": func(t): return Vector3(-leg * maxf(0.0, cos(TAU * t / dur)), 0, 0),
		"LegBL_Lo": func(t): return Vector3(leg * 1.1 * maxf(0.0, cos(TAU * t / dur)), 0, 0),
		"LegBR_Lo": func(t): return Vector3(leg * 1.1 * maxf(0.0, cos(TAU * t / dur)), 0, 0),
		"LegFL_Up": func(t): return Vector3(leg * 0.5 * maxf(0.0, cos(TAU * t / dur)), 0, 0),
		"LegFR_Up": func(t): return Vector3(leg * 0.5 * maxf(0.0, cos(TAU * t / dur)), 0, 0),
		"Body": func(t): return Vector3(-6.0 * maxf(0.0, sin(TAU * t / dur)), 0, 0),
		"Head": func(t): return Vector3(4.0 * maxf(0.0, sin(TAU * t / dur)), 0, 0),
	}, {
		"Body": func(t): return Vector3(0, height * maxf(0.0, sin(TAU * t / dur)), 0),
	})
