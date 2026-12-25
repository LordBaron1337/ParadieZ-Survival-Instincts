extends "res://SurvivalAnimals/_tools/animal_kit.gd"
## Deer (Forest) - passive quadruped. Rig, geometry and animation definition.

const ANIMAL_ID := "deer"
const DISPLAY_NAME := "Deer"
const BIOME := "Forest"


func define() -> void:
	cells = {"coat": 0, "coat_dark": 1, "belly": 2, "mane": 3, "hoof": 4, "antler": 5,
		"nose": 6, "eye": 7, "ear_in": 8, "leg": 9, "rump": 10, "ear_out": 11}
	# ---- bones (global rest positions, identity rest basis)
	bone("Root", "", Vector3(0, 0, 0))
	bone("Body", "Root", Vector3(0, 0.88, 0.06))
	bone("Neck", "Body", Vector3(0, 1.00, -0.42))
	bone("Head", "Neck", Vector3(0, 1.34, -0.76))
	bone("EarL", "Head", Vector3(0.10, 1.47, -0.80))
	bone("EarR", "Head", Vector3(-0.10, 1.47, -0.80))
	bone("Tail1", "Body", Vector3(0, 0.94, 0.58))
	bone("Tail2", "Tail1", Vector3(0, 0.88, 0.665))
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		bone("LegF%s_Up" % s, "Body", Vector3(sx * 0.125, 0.84, -0.38))
		bone("LegF%s_Lo" % s, "LegF%s_Up" % s, Vector3(sx * 0.125, 0.51, -0.40))
		bone("LegF%s_Hf" % s, "LegF%s_Lo" % s, Vector3(sx * 0.125, 0.13, -0.40))
		bone("LegB%s_Up" % s, "Body", Vector3(sx * 0.135, 0.86, 0.40))
		bone("LegB%s_Lo" % s, "LegB%s_Up" % s, Vector3(sx * 0.135, 0.52, 0.34))
		bone("LegB%s_Hf" % s, "LegB%s_Lo" % s, Vector3(sx * 0.135, 0.145, 0.44))


func geometry(b: Buf) -> void:
	# torso
	use(b, "coat", "Body")
	ell(b, Vector3(0, 0.90, 0.04), Vector3(0.185, 0.24, 0.58), 14, 9)
	ell(b, Vector3(0, 0.96, -0.33), Vector3(0.175, 0.245, 0.27), 12, 8)
	ell(b, Vector3(0, 0.94, 0.44), Vector3(0.18, 0.215, 0.25), 12, 8)
	use(b, "coat_dark", "Body")
	ell(b, Vector3(0, 1.03, 0.0), Vector3(0.135, 0.155, 0.44), 10, 6)
	use(b, "belly", "Body")
	ell(b, Vector3(0, 0.745, -0.04), Vector3(0.135, 0.12, 0.40), 10, 6)
	ell(b, Vector3(0, 0.80, -0.42), Vector3(0.11, 0.12, 0.14), 8, 5)
	use(b, "rump", "Body")
	ell(b, Vector3(0, 0.93, 0.63), Vector3(0.10, 0.125, 0.06), 10, 6)
	# neck and mane ridge
	use(b, "coat", "Neck")
	tube(b, [Vector3(0, 0.95, -0.36), Vector3(0, 1.09, -0.51), Vector3(0, 1.27, -0.68), Vector3(0, 1.33, -0.74)],
		[0.15, 0.118, 0.095, 0.088], 10, false, false)
	use(b, "mane", "Neck")
	tube(b, [Vector3(0, 1.085, -0.40), Vector3(0, 1.225, -0.54), Vector3(0, 1.375, -0.69)], [0.04, 0.036, 0.028], 7)
	# head
	use(b, "coat", "Head")
	ell(b, Vector3(0, 1.385, -0.83), Vector3(0.098, 0.105, 0.135), 12, 8, Basis(Vector3.RIGHT, -10.0 * D2R))
	tube(b, [Vector3(0, 1.385, -0.92), Vector3(0, 1.33, -1.06), Vector3(0, 1.31, -1.11)], [0.07, 0.048, 0.036], 8, false, false)
	use(b, "belly", "Head")
	ell(b, Vector3(0, 1.292, -0.985), Vector3(0.05, 0.036, 0.08), 8, 5)
	use(b, "nose", "Head")
	ell(b, Vector3(0, 1.312, -1.118), Vector3(0.036, 0.032, 0.024), 8, 5)
	use(b, "eye", "Head")
	for sx in [1.0, -1.0]:
		ell(b, Vector3(sx * 0.083, 1.40, -0.90), Vector3(0.021, 0.023, 0.023), 8, 5)
	# ears
	var eb_l := Basis(Vector3(0, 0, 1), -0.5) * Basis(Vector3(1, 0, 0), 0.15)
	var eb_r := Basis(Vector3(0, 0, 1), 0.5) * Basis(Vector3(1, 0, 0), 0.15)
	use(b, "ear_out", "EarL")
	ell(b, Vector3(0.108, 1.49, -0.80), Vector3(0.04, 0.11, 0.016), 10, 6, eb_l)
	use(b, "ear_in", "EarL")
	ell(b, Vector3(0.103, 1.485, -0.812), Vector3(0.026, 0.082, 0.01), 8, 5, eb_l)
	use(b, "ear_out", "EarR")
	ell(b, Vector3(-0.108, 1.49, -0.80), Vector3(0.04, 0.11, 0.016), 10, 6, eb_r)
	use(b, "ear_in", "EarR")
	ell(b, Vector3(-0.103, 1.485, -0.812), Vector3(0.026, 0.082, 0.01), 8, 5, eb_r)
	# antlers
	use(b, "antler", "Head")
	for sx in [1.0, -1.0]:
		tube(b, [Vector3(sx * 0.042, 1.455, -0.82), Vector3(sx * 0.10, 1.62, -0.84), Vector3(sx * 0.17, 1.78, -0.78), Vector3(sx * 0.17, 1.90, -0.64)],
			[0.024, 0.02, 0.015, 0.007], 6)
		tube(b, [Vector3(sx * 0.10, 1.62, -0.84), Vector3(sx * 0.11, 1.74, -0.96), Vector3(sx * 0.12, 1.80, -1.02)], [0.014, 0.010, 0.004], 6)
		tube(b, [Vector3(sx * 0.168, 1.78, -0.77), Vector3(sx * 0.23, 1.88, -0.84), Vector3(sx * 0.27, 1.94, -0.86)], [0.013, 0.009, 0.004], 6)
		tube(b, [Vector3(sx * 0.058, 1.50, -0.83), Vector3(sx * 0.07, 1.57, -0.94), Vector3(sx * 0.075, 1.60, -0.99)], [0.012, 0.008, 0.003], 6)
	# tail
	use(b, "coat_dark", "Tail1")
	tube(b, [Vector3(0, 0.95, 0.57), Vector3(0, 0.91, 0.63), Vector3(0, 0.88, 0.67)], [0.055, 0.05, 0.042], 8, false, false)
	use(b, "rump", "Tail2")
	tube(b, [Vector3(0, 0.88, 0.665), Vector3(0, 0.82, 0.70), Vector3(0, 0.77, 0.71)], [0.042, 0.036, 0.016], 8, false, true)
	# legs
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		use(b, "coat", "LegF%s_Up" % s)
		ell(b, Vector3(sx * 0.125, 0.80, -0.37), Vector3(0.078, 0.15, 0.105), 10, 6)
		tube(b, [Vector3(sx * 0.125, 0.84, -0.38), Vector3(sx * 0.125, 0.68, -0.385), Vector3(sx * 0.125, 0.51, -0.40)], [0.085, 0.062, 0.046], 8, true, false)
		use(b, "leg", "LegF%s_Lo" % s)
		tube(b, [Vector3(sx * 0.125, 0.51, -0.40), Vector3(sx * 0.125, 0.32, -0.40), Vector3(sx * 0.125, 0.13, -0.40)], [0.044, 0.035, 0.033], 7, false, false)
		use(b, "hoof", "LegF%s_Hf" % s)
		tube(b, [Vector3(sx * 0.125, 0.13, -0.40), Vector3(sx * 0.125, 0.06, -0.405), Vector3(sx * 0.125, 0.0, -0.425)], [0.035, 0.042, 0.048], 7, false, true)
		use(b, "coat", "LegB%s_Up" % s)
		ell(b, Vector3(sx * 0.135, 0.80, 0.42), Vector3(0.088, 0.17, 0.13), 10, 6)
		tube(b, [Vector3(sx * 0.135, 0.86, 0.40), Vector3(sx * 0.135, 0.69, 0.37), Vector3(sx * 0.135, 0.52, 0.34)], [0.10, 0.075, 0.05], 8, true, false)
		use(b, "leg", "LegB%s_Lo" % s)
		tube(b, [Vector3(sx * 0.135, 0.52, 0.34), Vector3(sx * 0.135, 0.33, 0.40), Vector3(sx * 0.135, 0.145, 0.44)], [0.048, 0.036, 0.032], 7, false, false)
		use(b, "hoof", "LegB%s_Hf" % s)
		tube(b, [Vector3(sx * 0.135, 0.145, 0.44), Vector3(sx * 0.135, 0.07, 0.445), Vector3(sx * 0.135, 0.0, 0.43)], [0.034, 0.041, 0.047], 7, false, true)


func animations() -> Dictionary:
	var out := {}
	# idle
	out["idle"] = make_anim(3.2, true, 32, {
		"Body": func(t): return Vector3(0.8 * sn(t, 3.2), 0, 0),
		"Neck": func(t): return Vector3(-2.0 + 1.5 * sn(t, 3.2), 0, 0),
		"Head": func(t): return Vector3(2.0 - 1.2 * sn(t, 3.2, 0.1), 3.5 * sn(t, 3.2, 0.25), 0),
		"EarL": func(t): return Vector3(0, 0, -8.0 - 16.0 * pulse(t, 0.7, 0.07) - 10.0 * pulse(t, 2.4, 0.06)),
		"EarR": func(t): return Vector3(0, 0, 8.0 + 16.0 * pulse(t, 2.0, 0.07) + 8.0 * pulse(t, 1.1, 0.06)),
		"Tail1": func(t): return Vector3(5.0 + 4.0 * sn(t, 1.6), 7.0 * sn(t, 1.6, 0.25), 0),
		"Tail2": func(t): return Vector3(4.0, 10.0 * sn(t, 1.6, 0.4), 0),
	}, {
		"Body": func(t): return Vector3(0, -0.004 + 0.008 * sn(t, 3.2), 0),
	})
	# walk
	out["walk"] = walk_cycle(0.95, 20.0, 34.0, 30.0, 0.010)
	# run and flee (gallop)
	out["run"] = gallop_cycle(0.50, 0.85, 4.0)
	out["flee"] = gallop_cycle(0.40, 1.0, 12.0)
	# eat (grazing, nose near the ground)
	out["eat"] = make_anim(2.4, true, 24, {
		"Body": kf([[0, Vector3(-8, 0, 0)], [2.4, Vector3(-8, 0, 0)]]),
		"Neck": func(t): return Vector3(-86.0 + 4.0 * sn(t, 0.6), 0, 3.0 * sn(t, 1.2)),
		"Head": func(t): return Vector3(-26.0 + 7.0 * sn(t, 0.6, 0.2), 4.0 * sn(t, 1.2, 0.1), 0),
		"LegFL_Up": kf([[0, Vector3(24, 0, 0)], [2.4, Vector3(24, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(24, 0, 0)], [2.4, Vector3(24, 0, 0)]]),
		"LegFL_Lo": kf([[0, Vector3(-8, 0, 0)], [2.4, Vector3(-8, 0, 0)]]),
		"LegFR_Lo": kf([[0, Vector3(-8, 0, 0)], [2.4, Vector3(-8, 0, 0)]]),
		"EarL": func(t): return Vector3(0, 0, -10.0 - 12.0 * pulse(t, 1.3, 0.07)),
		"EarR": func(t): return Vector3(0, 0, 10.0 + 12.0 * pulse(t, 2.0, 0.07)),
		"Tail1": func(t): return Vector3(5.0, 8.0 * sn(t, 1.2), 0),
		"Tail2": func(t): return Vector3(4.0, 10.0 * sn(t, 1.2, 0.2), 0),
	}, {
		"Body": kf([[0, Vector3(0, -0.05, 0)], [2.4, Vector3(0, -0.05, 0)]]),
	})
	# sleep (bedded on the ground)
	out["sleep"] = make_anim(4.0, true, 12, {
		"Body": kf([[0, Vector3(2, 0, 0)], [4.0, Vector3(2, 0, 0)]]),
		"Neck": func(t): return Vector3(-48.0 + 1.5 * sn(t, 4.0), 16.0, 0),
		"Head": func(t): return Vector3(-14.0, 32.0, 16.0),
		"LegFL_Up": kf([[0, Vector3(76, 0, -6)], [4.0, Vector3(76, 0, -6)]]),
		"LegFR_Up": kf([[0, Vector3(76, 0, 6)], [4.0, Vector3(76, 0, 6)]]),
		"LegFL_Lo": kf([[0, Vector3(-132, 0, 0)], [4.0, Vector3(-132, 0, 0)]]),
		"LegFR_Lo": kf([[0, Vector3(-132, 0, 0)], [4.0, Vector3(-132, 0, 0)]]),
		"LegFL_Hf": kf([[0, Vector3(-20, 0, 0)], [4.0, Vector3(-20, 0, 0)]]),
		"LegFR_Hf": kf([[0, Vector3(-20, 0, 0)], [4.0, Vector3(-20, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(70, 0, 8)], [4.0, Vector3(70, 0, 8)]]),
		"LegBR_Up": kf([[0, Vector3(70, 0, -8)], [4.0, Vector3(70, 0, -8)]]),
		"LegBL_Lo": kf([[0, Vector3(-100, 0, 0)], [4.0, Vector3(-100, 0, 0)]]),
		"LegBR_Lo": kf([[0, Vector3(-100, 0, 0)], [4.0, Vector3(-100, 0, 0)]]),
		"LegBL_Hf": kf([[0, Vector3(-40, 0, 0)], [4.0, Vector3(-40, 0, 0)]]),
		"LegBR_Hf": kf([[0, Vector3(-40, 0, 0)], [4.0, Vector3(-40, 0, 0)]]),
		"EarL": kf([[0, Vector3(0, 0, -22)], [4.0, Vector3(0, 0, -22)]]),
		"EarR": kf([[0, Vector3(0, 0, 14)], [4.0, Vector3(0, 0, 14)]]),
		"Tail1": kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]]),
		"Tail2": kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]]),
	}, {
		"Body": func(t): return Vector3(0, -0.56 + 0.008 * sn(t, 4.0), 0.02),
	})
	append_actions(out)
	return out


func append_actions(out: Dictionary) -> void:
	# attack: antler head-butt
	out["attack"] = make_anim(0.8, false, 24, {
		"Body": kf([[0, Vector3(-2, 0, 0)], [0.2, Vector3(4, 0, 0)], [0.38, Vector3(-14, 0, 0)], [0.52, Vector3(-8, 0, 0)], [0.8, Vector3(-2, 0, 0)]]),
		"Neck": kf([[0, Vector3(-4, 0, 0)], [0.2, Vector3(22, 0, 0)], [0.38, Vector3(-38, 0, 0)], [0.52, Vector3(-16, 0, 0)], [0.8, Vector3(-4, 0, 0)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.2, Vector3(14, 0, 0)], [0.38, Vector3(-32, 0, 0)], [0.5, Vector3(18, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.2, Vector3(-12, 0, 0)], [0.38, Vector3(22, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [0.2, Vector3(-12, 0, 0)], [0.38, Vector3(22, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegFL_Lo": kf([[0, Vector3(0, 0, 0)], [0.38, Vector3(-26, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegFR_Lo": kf([[0, Vector3(0, 0, 0)], [0.38, Vector3(-26, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegBL_Lo": kf([[0, Vector3(0, 0, 0)], [0.38, Vector3(20, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegBR_Lo": kf([[0, Vector3(0, 0, 0)], [0.38, Vector3(20, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"EarL": kf([[0, Vector3(0, 0, -8)], [0.38, Vector3(24, 0, -16)], [0.8, Vector3(0, 0, -8)]]),
		"EarR": kf([[0, Vector3(0, 0, 8)], [0.38, Vector3(24, 0, 16)], [0.8, Vector3(0, 0, 8)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.2, Vector3(0, 0.02, 0.05)], [0.38, Vector3(0, -0.04, -0.14)], [0.55, Vector3(0, -0.01, -0.08)], [0.8, Vector3(0, 0, 0)]]),
	})
	# take damage: quick flinch
	out["take_damage"] = make_anim(0.5, false, 16, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(5, 0, 9)], [0.3, Vector3(-3, 0, -4)], [0.5, Vector3(0, 0, 0)]]),
		"Neck": kf([[0, Vector3(-2, 0, 0)], [0.12, Vector3(14, 0, 0)], [0.3, Vector3(-8, 0, 0)], [0.5, Vector3(-2, 0, 0)]]),
		"Head": kf([[0, Vector3(2, 0, 0)], [0.12, Vector3(16, 18, 0)], [0.3, Vector3(-6, -8, 0)], [0.5, Vector3(2, 0, 0)]]),
		"EarL": kf([[0, Vector3(0, 0, -8)], [0.12, Vector3(30, 0, -24)], [0.5, Vector3(0, 0, -8)]]),
		"EarR": kf([[0, Vector3(0, 0, 8)], [0.12, Vector3(30, 0, 24)], [0.5, Vector3(0, 0, 8)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(16, 0, 0)], [0.35, Vector3(0, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [0.16, Vector3(-14, 0, 0)], [0.38, Vector3(0, 0, 0)]]),
		"LegFL_Lo": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(-20, 0, 0)], [0.35, Vector3(0, 0, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, -0.02, 0.08)], [0.5, Vector3(0, 0, 0)]]),
	})
	# death: collapses onto its side
	out["death"] = make_anim(1.6, false, 24, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(8, 0, 18)], [0.8, Vector3(4, 0, 80)], [1.6, Vector3(3, 0, 84)]]),
		"Neck": kf([[0, Vector3(-2, 0, 0)], [0.4, Vector3(-26, 0, 10)], [1.0, Vector3(-16, -18, 22)], [1.6, Vector3(-14, -18, 24)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-10, 10, 10)], [1.6, Vector3(-6, -24, 26)]]),
		"EarL": kf([[0, Vector3(0, 0, -8)], [0.4, Vector3(24, 0, -20)], [1.6, Vector3(10, 0, -26)]]),
		"EarR": kf([[0, Vector3(0, 0, 8)], [0.4, Vector3(24, 0, 20)], [1.6, Vector3(10, 0, 22)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(28, 0, 0)], [1.6, Vector3(16, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(10, 0, 0)], [1.6, Vector3(4, 0, 0)]]),
		"LegFL_Lo": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-40, 0, 0)], [1.6, Vector3(-24, 0, 0)]]),
		"LegFR_Lo": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-14, 0, 0)], [1.6, Vector3(-8, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(22, 0, 0)], [1.6, Vector3(12, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(6, 0, 0)], [1.6, Vector3(0, 0, 0)]]),
		"LegBL_Lo": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(24, 0, 0)], [1.6, Vector3(18, 0, 0)]]),
		"Tail1": kf([[0, Vector3(5, 0, 0)], [1.6, Vector3(0, 20, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, -0.16, 0.04)], [0.8, Vector3(0, -0.50, 0.06)], [1.6, Vector3(0, -0.54, 0.06)]]),
	})
