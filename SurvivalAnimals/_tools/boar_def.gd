extends "res://SurvivalAnimals/_tools/animal_kit.gd"
## Wild Boar (Forest) - neutral heavy quadruped. Rig, geometry and animation definition.

const ANIMAL_ID := "boar"
const DISPLAY_NAME := "Wild Boar"
const BIOME := "Forest"


func define() -> void:
	cells = {"coat": 0, "mane": 1, "belly": 2, "snout": 3, "hoof": 4, "tusk": 5, "nose": 6,
		"eye": 7, "ear_in": 8, "leg": 9, "tail": 10, "hump": 11, "ear_out": 12}
	bone("Root", "", Vector3(0, 0, 0))
	bone("Body", "Root", Vector3(0, 0.55, 0.05))
	bone("Neck", "Body", Vector3(0, 0.60, -0.36))
	bone("Head", "Neck", Vector3(0, 0.61, -0.54))
	bone("Jaw", "Head", Vector3(0, 0.475, -0.74))
	bone("EarL", "Head", Vector3(0.13, 0.79, -0.53))
	bone("EarR", "Head", Vector3(-0.13, 0.79, -0.53))
	bone("Tail1", "Body", Vector3(0, 0.60, 0.60))
	bone("Tail2", "Tail1", Vector3(0, 0.565, 0.685))
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		bone("LegF%s_Up" % s, "Body", Vector3(sx * 0.145, 0.50, -0.30))
		bone("LegF%s_Lo" % s, "LegF%s_Up" % s, Vector3(sx * 0.145, 0.30, -0.30))
		bone("LegF%s_Hf" % s, "LegF%s_Lo" % s, Vector3(sx * 0.145, 0.09, -0.31))
		bone("LegB%s_Up" % s, "Body", Vector3(sx * 0.155, 0.50, 0.36))
		bone("LegB%s_Lo" % s, "LegB%s_Up" % s, Vector3(sx * 0.155, 0.30, 0.33))
		bone("LegB%s_Hf" % s, "LegB%s_Lo" % s, Vector3(sx * 0.155, 0.09, 0.35))


func geometry(b: Buf) -> void:
	use(b, "coat", "Body")
	ell(b, Vector3(0, 0.56, 0.0), Vector3(0.24, 0.27, 0.55), 14, 9)
	ell(b, Vector3(0, 0.55, 0.38), Vector3(0.22, 0.23, 0.25), 12, 8)
	use(b, "hump", "Body")
	ell(b, Vector3(0, 0.70, -0.26), Vector3(0.215, 0.25, 0.30), 12, 8)
	use(b, "belly", "Body")
	ell(b, Vector3(0, 0.385, 0.02), Vector3(0.175, 0.145, 0.44), 10, 6)
	use(b, "mane", "Body")
	tube(b, [Vector3(0, 0.88, -0.24), Vector3(0, 0.90, -0.06), Vector3(0, 0.87, 0.10), Vector3(0, 0.81, 0.26)], [0.05, 0.065, 0.055, 0.028], 7)
	# neck, head, snout
	use(b, "coat", "Neck")
	tube(b, [Vector3(0, 0.62, -0.34), Vector3(0, 0.625, -0.52)], [0.17, 0.155], 10, false, false)
	use(b, "coat", "Head")
	ell(b, Vector3(0, 0.61, -0.68), Vector3(0.155, 0.17, 0.21), 12, 8)
	use(b, "hump", "Head")
	ell(b, Vector3(0, 0.685, -0.74), Vector3(0.115, 0.045, 0.075), 8, 5)
	use(b, "coat", "Head")
	tube(b, [Vector3(0, 0.575, -0.82), Vector3(0, 0.52, -0.97), Vector3(0, 0.505, -1.03)], [0.115, 0.08, 0.066], 9, false, false)
	use(b, "snout", "Head")
	ell(b, Vector3(0, 0.503, -1.04), Vector3(0.064, 0.062, 0.022), 10, 6)
	use(b, "nose", "Head")
	for sx in [0.024, -0.024]:
		ell(b, Vector3(sx, 0.505, -1.058), Vector3(0.014, 0.012, 0.006), 6, 4)
	use(b, "eye", "Head")
	for sx in [1.0, -1.0]:
		ell(b, Vector3(sx * 0.132, 0.64, -0.75), Vector3(0.016, 0.018, 0.018), 8, 5)
	# jaw and tusks
	use(b, "coat", "Jaw")
	tube(b, [Vector3(0, 0.47, -0.76), Vector3(0, 0.445, -0.96)], [0.07, 0.045], 7, false, false)
	use(b, "snout", "Jaw")
	ell(b, Vector3(0, 0.445, -0.97), Vector3(0.045, 0.03, 0.05), 8, 5)
	use(b, "tusk", "Jaw")
	for sx in [1.0, -1.0]:
		tube(b, [Vector3(sx * 0.075, 0.47, -0.93), Vector3(sx * 0.10, 0.50, -1.0), Vector3(sx * 0.105, 0.57, -1.01), Vector3(sx * 0.095, 0.62, -0.985)],
			[0.022, 0.019, 0.014, 0.005], 6)
	# ears
	var eb_l := Basis(Vector3(0, 0, 1), -0.55) * Basis(Vector3(1, 0, 0), -0.30)
	var eb_r := Basis(Vector3(0, 0, 1), 0.55) * Basis(Vector3(1, 0, 0), -0.30)
	for side in [["L", 1.0, eb_l], ["R", -1.0, eb_r]]:
		var s: String = side[0]
		var sx: float = side[1]
		var eb: Basis = side[2]
		use(b, "ear_out", "Ear" + s)
		ell(b, Vector3(sx * 0.13, 0.80, -0.53), Vector3(0.052, 0.10, 0.022), 10, 6, eb)
		use(b, "ear_in", "Ear" + s)
		ell(b, Vector3(sx * 0.125, 0.795, -0.546), Vector3(0.034, 0.074, 0.012), 8, 5, eb)
	# tail
	use(b, "tail", "Tail1")
	tube(b, [Vector3(0, 0.60, 0.60), Vector3(0, 0.585, 0.66), Vector3(0, 0.565, 0.685)], [0.032, 0.026, 0.02], 7, false, false)
	use(b, "tail", "Tail2")
	tube(b, [Vector3(0, 0.565, 0.685), Vector3(0.01, 0.545, 0.715), Vector3(0.03, 0.535, 0.73)], [0.02, 0.014, 0.007], 6, false, true)
	# legs
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		use(b, "coat", "LegF%s_Up" % s)
		ell(b, Vector3(sx * 0.145, 0.44, -0.30), Vector3(0.085, 0.14, 0.12), 10, 6)
		tube(b, [Vector3(sx * 0.145, 0.50, -0.30), Vector3(sx * 0.145, 0.40, -0.30), Vector3(sx * 0.145, 0.30, -0.30)], [0.095, 0.075, 0.06], 8, true, false)
		use(b, "leg", "LegF%s_Lo" % s)
		tube(b, [Vector3(sx * 0.145, 0.30, -0.30), Vector3(sx * 0.145, 0.19, -0.302), Vector3(sx * 0.145, 0.09, -0.31)], [0.055, 0.046, 0.044], 7, false, false)
		use(b, "hoof", "LegF%s_Hf" % s)
		tube(b, [Vector3(sx * 0.145, 0.09, -0.31), Vector3(sx * 0.145, 0.04, -0.315), Vector3(sx * 0.145, 0.0, -0.33)], [0.045, 0.052, 0.058], 7, false, true)
		use(b, "coat", "LegB%s_Up" % s)
		ell(b, Vector3(sx * 0.155, 0.43, 0.37), Vector3(0.09, 0.15, 0.14), 10, 6)
		tube(b, [Vector3(sx * 0.155, 0.50, 0.36), Vector3(sx * 0.155, 0.40, 0.345), Vector3(sx * 0.155, 0.30, 0.33)], [0.10, 0.08, 0.062], 8, true, false)
		use(b, "leg", "LegB%s_Lo" % s)
		tube(b, [Vector3(sx * 0.155, 0.30, 0.33), Vector3(sx * 0.155, 0.19, 0.34), Vector3(sx * 0.155, 0.09, 0.35)], [0.055, 0.046, 0.044], 7, false, false)
		use(b, "hoof", "LegB%s_Hf" % s)
		tube(b, [Vector3(sx * 0.155, 0.09, 0.35), Vector3(sx * 0.155, 0.04, 0.35), Vector3(sx * 0.155, 0.0, 0.335)], [0.045, 0.052, 0.058], 7, false, true)


func animations() -> Dictionary:
	var out := {}
	# idle: breathing, ear flicks, tail swish
	out["idle"] = make_anim(3.2, true, 32, {
		"Body": func(t): return Vector3(1.0 * sn(t, 3.2), 0, 0.6 * sn(t, 1.6)),
		"Neck": func(t): return Vector3(-2.0 + 2.0 * sn(t, 3.2), 0, 0),
		"Head": func(t): return Vector3(3.0 - 1.5 * sn(t, 3.2, 0.1), 5.0 * sn(t, 3.2, 0.25), 0),
		"Jaw": func(t): return Vector3(4.0 * maxf(0.0, sn(t, 3.2, 0.5)), 0, 0),
		"EarL": func(t): return Vector3(0, 0, -8.0 - 18.0 * pulse(t, 0.8, 0.07) - 10.0 * pulse(t, 2.5, 0.06)),
		"EarR": func(t): return Vector3(0, 0, 8.0 + 18.0 * pulse(t, 2.1, 0.07)),
		"Tail1": func(t): return Vector3(8.0, 12.0 * sn(t, 1.6), 0),
		"Tail2": func(t): return Vector3(6.0, 16.0 * sn(t, 1.6, 0.2), 0),
	}, {
		"Body": func(t): return Vector3(0, -0.004 + 0.008 * sn(t, 3.2), 0),
	})
	out["walk"] = walk_cycle(1.1, 18.0, 30.0, 26.0, 0.008)
	out["run"] = gallop_cycle(0.56, 0.82, 6.0)
	out["flee"] = gallop_cycle(0.48, 0.95, 12.0)
	# eat: rooting with the snout near the ground
	out["eat"] = make_anim(2.2, true, 24, {
		"Body": func(t): return Vector3(-4.0 + 1.5 * sn(t, 0.55), 0, 3.0 * sn(t, 1.1)),
		"Neck": func(t): return Vector3(-34.0 + 4.0 * sn(t, 0.55), 4.0 * sn(t, 1.1), 0),
		"Head": func(t): return Vector3(-26.0 + 7.0 * sn(t, 0.55, 0.2), 5.0 * sn(t, 0.55, 0.1), 0),
		"Jaw": func(t): return Vector3(-6.0 + 16.0 * maxf(0.0, sn(t, 0.55, 0.5)), 0, 0),
		"LegFL_Up": kf([[0, Vector3(10, 0, 0)], [2.2, Vector3(10, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(10, 0, 0)], [2.2, Vector3(10, 0, 0)]]),
		"Tail1": func(t): return Vector3(6.0, 14.0 * sn(t, 1.1), 0),
		"Tail2": func(t): return Vector3(4.0, 18.0 * sn(t, 1.1, 0.2), 0),
		"EarL": func(t): return Vector3(0, 0, -8.0 - 14.0 * pulse(t, 1.2, 0.07)),
		"EarR": func(t): return Vector3(0, 0, 8.0 + 14.0 * pulse(t, 1.8, 0.07)),
	}, {
		"Body": func(t): return Vector3(0, -0.03, 0),
	})
	# sleep: lying flat on the belly, legs tucked
	out["sleep"] = make_anim(4.0, true, 12, {
		"Body": kf([[0, Vector3(1, 0, 0)], [4.0, Vector3(1, 0, 0)]]),
		"Neck": func(t): return Vector3(-30.0 + 1.5 * sn(t, 4.0), 0, 0),
		"Head": func(t): return Vector3(-20.0, 0, 8.0),
		"Jaw": kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]]),
		"LegFL_Up": kf([[0, Vector3(52, 0, -10)], [4.0, Vector3(52, 0, -10)]]),
		"LegFR_Up": kf([[0, Vector3(52, 0, 10)], [4.0, Vector3(52, 0, 10)]]),
		"LegFL_Lo": kf([[0, Vector3(-112, 0, 0)], [4.0, Vector3(-112, 0, 0)]]),
		"LegFR_Lo": kf([[0, Vector3(-112, 0, 0)], [4.0, Vector3(-112, 0, 0)]]),
		"LegFL_Hf": kf([[0, Vector3(-24, 0, 0)], [4.0, Vector3(-24, 0, 0)]]),
		"LegFR_Hf": kf([[0, Vector3(-24, 0, 0)], [4.0, Vector3(-24, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(56, 0, 12)], [4.0, Vector3(56, 0, 12)]]),
		"LegBR_Up": kf([[0, Vector3(56, 0, -12)], [4.0, Vector3(56, 0, -12)]]),
		"LegBL_Lo": kf([[0, Vector3(-104, 0, 0)], [4.0, Vector3(-104, 0, 0)]]),
		"LegBR_Lo": kf([[0, Vector3(-104, 0, 0)], [4.0, Vector3(-104, 0, 0)]]),
		"LegBL_Hf": kf([[0, Vector3(-30, 0, 0)], [4.0, Vector3(-30, 0, 0)]]),
		"LegBR_Hf": kf([[0, Vector3(-30, 0, 0)], [4.0, Vector3(-30, 0, 0)]]),
		"EarL": kf([[0, Vector3(0, 0, -22)], [4.0, Vector3(0, 0, -22)]]),
		"EarR": kf([[0, Vector3(0, 0, 22)], [4.0, Vector3(0, 0, 22)]]),
		"Tail1": kf([[0, Vector3(-10, 0, 0)], [4.0, Vector3(-10, 0, 0)]]),
		"Tail2": kf([[0, Vector3(-6, 0, 0)], [4.0, Vector3(-6, 0, 0)]]),
	}, {
		"Body": func(t): return Vector3(0, -0.27 + 0.008 * sn(t, 4.0), 0),
	})
	append_actions(out)
	return out


func append_actions(out: Dictionary) -> void:
	# attack: charge lunge with an upward tusk sweep
	out["attack"] = make_anim(0.9, false, 24, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-10, 0, 0)], [0.45, Vector3(8, 0, 0)], [0.65, Vector3(4, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"Neck": kf([[0, Vector3(-2, 0, 0)], [0.25, Vector3(-26, 0, 0)], [0.45, Vector3(26, 0, 0)], [0.65, Vector3(10, 0, 0)], [0.9, Vector3(-2, 0, 0)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-22, 0, 0)], [0.45, Vector3(32, 0, 0)], [0.65, Vector3(8, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"Jaw": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-14, 0, 0)], [0.45, Vector3(22, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.45, Vector3(26, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [0.45, Vector3(26, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"LegFL_Lo": kf([[0, Vector3(0, 0, 0)], [0.45, Vector3(-30, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"LegFR_Lo": kf([[0, Vector3(0, 0, 0)], [0.45, Vector3(-30, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(16, 0, 0)], [0.45, Vector3(-14, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(16, 0, 0)], [0.45, Vector3(-14, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"EarL": kf([[0, Vector3(0, 0, -8)], [0.45, Vector3(34, 0, -22)], [0.9, Vector3(0, 0, -8)]]),
		"EarR": kf([[0, Vector3(0, 0, 8)], [0.45, Vector3(34, 0, 22)], [0.9, Vector3(0, 0, 8)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(0, -0.04, 0.07)], [0.45, Vector3(0, 0.05, -0.28)], [0.65, Vector3(0, 0.0, -0.16)], [0.9, Vector3(0, 0, 0)]]),
	})
	# take damage
	out["take_damage"] = make_anim(0.5, false, 16, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(5, 0, 8)], [0.3, Vector3(-3, 0, -4)], [0.5, Vector3(0, 0, 0)]]),
		"Neck": kf([[0, Vector3(-2, 0, 0)], [0.12, Vector3(12, 0, 0)], [0.3, Vector3(-10, 0, 0)], [0.5, Vector3(-2, 0, 0)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(14, 16, 0)], [0.3, Vector3(-8, -8, 0)], [0.5, Vector3(0, 0, 0)]]),
		"EarL": kf([[0, Vector3(0, 0, -8)], [0.12, Vector3(32, 0, -26)], [0.5, Vector3(0, 0, -8)]]),
		"EarR": kf([[0, Vector3(0, 0, 8)], [0.12, Vector3(32, 0, 22)], [0.5, Vector3(0, 0, 8)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(14, 0, 0)], [0.35, Vector3(0, 0, 0)]]),
		"LegFL_Lo": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(-20, 0, 0)], [0.35, Vector3(0, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [0.14, Vector3(-12, 0, 0)], [0.36, Vector3(0, 0, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, -0.03, 0.08)], [0.5, Vector3(0, 0, 0)]]),
	})
	# death: tips over onto its side
	out["death"] = make_anim(1.5, false, 24, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.4, Vector3(8, 0, 20)], [0.85, Vector3(4, 0, 82)], [1.5, Vector3(3, 0, 86)]]),
		"Neck": kf([[0, Vector3(-2, 0, 0)], [0.4, Vector3(-18, 0, 8)], [1.0, Vector3(-12, -14, 20)], [1.5, Vector3(-10, -14, 22)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-8, 8, 10)], [1.5, Vector3(-4, -20, 24)]]),
		"Jaw": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-16, 0, 0)], [1.5, Vector3(-10, 0, 0)]]),
		"EarL": kf([[0, Vector3(0, 0, -8)], [0.4, Vector3(24, 0, -20)], [1.5, Vector3(10, 0, -26)]]),
		"EarR": kf([[0, Vector3(0, 0, 8)], [0.4, Vector3(24, 0, 20)], [1.5, Vector3(10, 0, 22)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(24, 0, 0)], [1.5, Vector3(14, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(8, 0, 0)], [1.5, Vector3(2, 0, 0)]]),
		"LegFL_Lo": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-30, 0, 0)], [1.5, Vector3(-20, 0, 0)]]),
		"LegFR_Lo": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-12, 0, 0)], [1.5, Vector3(-6, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(20, 0, 0)], [1.5, Vector3(10, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(4, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
		"LegBL_Lo": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(20, 0, 0)], [1.5, Vector3(14, 0, 0)]]),
		"Tail1": kf([[0, Vector3(8, 0, 0)], [1.5, Vector3(0, 20, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.4, Vector3(0, -0.10, 0.03)], [0.85, Vector3(0, -0.26, 0.05)], [1.5, Vector3(0, -0.29, 0.05)]]),
	})
