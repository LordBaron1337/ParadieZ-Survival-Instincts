extends "res://SurvivalAnimals/_tools/animal_kit.gd"
## Data driven turtle builder (domed shell, short legs, retracting neck).

var sp: Dictionary = {}
var S := 0.34          # shell length scale


func f(key: String, def: float) -> float:
	return float(sp.get(key, def))


func define() -> void:
	cells = sp["cells"]
	S = f("size", 0.34)
	bone("Root", "", Vector3(0, 0, 0))
	bone("Body", "Root", Vector3(0, S * 0.34, 0))
	bone("Neck", "Body", Vector3(0, S * 0.36, -S * 0.52))
	bone("Head", "Neck", Vector3(0, S * 0.38, -S * 0.74))
	bone("Tail", "Body", Vector3(0, S * 0.30, S * 0.58))
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		bone("LegF%s_Up" % s, "Body", Vector3(sx * S * 0.42, S * 0.26, -S * 0.28))
		bone("LegF%s_Lo" % s, "LegF%s_Up" % s, Vector3(sx * S * 0.55, S * 0.06, -S * 0.30))
		bone("LegB%s_Up" % s, "Body", Vector3(sx * S * 0.40, S * 0.26, S * 0.30))
		bone("LegB%s_Lo" % s, "LegB%s_Up" % s, Vector3(sx * S * 0.53, S * 0.06, S * 0.32))


func geometry(b: Buf) -> void:
	# shell dome and rim
	use(b, "shell", "Body")
	ell(b, Vector3(0, S * 0.36, 0.0), Vector3(S * 0.58, S * 0.34, S * 0.78), 14, 8)
	use(b, "shell_rim", "Body")
	ell(b, Vector3(0, S * 0.18, 0.0), Vector3(S * 0.64, S * 0.09, S * 0.86), 14, 6)
	use(b, "belly", "Body")
	ell(b, Vector3(0, S * 0.12, 0.0), Vector3(S * 0.50, S * 0.07, S * 0.70), 12, 6)
	# scute bumps on the back
	if cells.has("shell_light"):
		use(b, "shell_light", "Body")
		for i in 3:
			for sx in [1.0, -1.0]:
				ell(b, Vector3(sx * S * 0.22, S * 0.62, -S * 0.30 + float(i) * S * 0.32), Vector3(S * 0.17, S * 0.10, S * 0.19), 8, 5)
	# neck and head
	use(b, "skin", "Neck")
	tube(b, [Vector3(0, S * 0.32, -S * 0.50), Vector3(0, S * 0.36, -S * 0.68)], [S * 0.13, S * 0.11], 8, false, false)
	use(b, "skin", "Head")
	ell(b, Vector3(0, S * 0.38, -S * 0.76), Vector3(S * 0.13, S * 0.11, S * 0.16), 10, 6)
	use(b, "beak", "Head")
	tube(b, [Vector3(0, S * 0.34, -S * 0.84), Vector3(0, S * 0.32, -S * 0.93)], [S * 0.06, S * 0.02], 6, false, true)
	use(b, "eye", "Head")
	for sx in [1.0, -1.0]:
		ell(b, Vector3(sx * S * 0.09, S * 0.43, -S * 0.80), Vector3(S * 0.03, S * 0.03, S * 0.03), 6, 4)
	# legs and tail
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		use(b, "skin", "LegF%s_Up" % s)
		ell(b, Vector3(sx * S * 0.46, S * 0.20, -S * 0.28), Vector3(S * 0.12, S * 0.10, S * 0.14), 8, 5)
		tube(b, [Vector3(sx * S * 0.46, S * 0.20, -S * 0.28), Vector3(sx * S * 0.55, S * 0.05, -S * 0.30)], [S * 0.09, S * 0.07], 6, false, false)
		use(b, "paw", "LegF%s_Lo" % s)
		ell(b, Vector3(sx * S * 0.57, S * 0.01, -S * 0.32), Vector3(S * 0.09, 0.012, S * 0.13), 8, 5)
		use(b, "skin", "LegB%s_Up" % s)
		ell(b, Vector3(sx * S * 0.44, S * 0.20, S * 0.30), Vector3(S * 0.12, S * 0.10, S * 0.14), 8, 5)
		tube(b, [Vector3(sx * S * 0.44, S * 0.20, S * 0.30), Vector3(sx * S * 0.53, S * 0.05, S * 0.32)], [S * 0.09, S * 0.07], 6, false, false)
		use(b, "paw", "LegB%s_Lo" % s)
		ell(b, Vector3(sx * S * 0.55, S * 0.01, S * 0.34), Vector3(S * 0.09, 0.012, S * 0.12), 8, 5)
	use(b, "skin", "Tail")
	tube(b, [Vector3(0, S * 0.24, S * 0.60), Vector3(0, S * 0.16, S * 0.68)], [S * 0.06, S * 0.02], 6, false, true)


func animations() -> Dictionary:
	var out := {}
	out["idle"] = make_anim(3.2, true, 20, {
		"Neck": func(t): return Vector3(-2.0 + 2.0 * sn(t, 3.2), 3.0 * sn(t, 3.2, 0.2), 0),
		"Head": func(t): return Vector3(1.5 * sn(t, 3.2, 0.3), 4.0 * sn(t, 3.2, 0.4), 0),
		"Tail": kf([[0, Vector3(0, 0, 0)], [3.2, Vector3(0, 0, 0)]]),
	}, {"Body": func(t): return Vector3(0, 0.004 * sn(t, 3.2), 0)})
	out["walk"] = make_anim(1.5, true, 16, {
		"LegFL_Up": func(t): return Vector3(18.0 * sn(t, 1.5), 0, 0),
		"LegFR_Up": func(t): return Vector3(18.0 * sn(t, 1.5, 0.5), 0, 0),
		"LegBL_Up": func(t): return Vector3(18.0 * sn(t, 1.5, 0.5), 0, 0),
		"LegBR_Up": func(t): return Vector3(18.0 * sn(t, 1.5, 0.0), 0, 0),
		"Body": func(t): return Vector3(1.0 * sn(t, 1.5, 0.25), 0, 1.5 * sn(t, 1.5, 0.1)),
		"Neck": func(t): return Vector3(-2.0, 2.0 * sn(t, 1.5), 0),
		"Head": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
		"Tail": func(t): return Vector3(0, 6.0 * sn(t, 1.5), 0),
	}, {"Body": func(t): return Vector3(0, -0.004 + 0.006 * cos(2.0 * TAU * t / 1.5), 0)})
	out["run"] = make_anim(0.9, true, 14, {
		"LegFL_Up": func(t): return Vector3(30.0 * sn(t, 0.9), 0, 0),
		"LegFR_Up": func(t): return Vector3(30.0 * sn(t, 0.9, 0.5), 0, 0),
		"LegBL_Up": func(t): return Vector3(30.0 * sn(t, 0.9, 0.5), 0, 0),
		"LegBR_Up": func(t): return Vector3(30.0 * sn(t, 0.9, 0.0), 0, 0),
		"Body": func(t): return Vector3(2.0 * sn(t, 0.9, 0.25), 0, 2.0 * sn(t, 0.9, 0.1)),
		"Neck": kf([[0, Vector3(-8, 0, 0)], [0.9, Vector3(-8, 0, 0)]]),
		"Tail": func(t): return Vector3(0, 8.0 * sn(t, 0.9), 0),
	}, {"Body": func(t): return Vector3(0, 0.012 * cos(2.0 * TAU * t / 0.9), 0)})
	out["flee"] = out["run"]
	out["eat"] = make_anim(2.2, true, 20, {
		"Neck": func(t): return Vector3(-16.0 + 3.0 * sn(t, 0.7), 6.0 * sn(t, 2.2), 0),
		"Head": func(t): return Vector3(-10.0 + 6.0 * maxf(0.0, sn(t, 0.7)), 0, 0),
		"Body": kf([[0, Vector3(-2, 0, 0)], [2.2, Vector3(-2, 0, 0)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [2.2, Vector3(0, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [2.2, Vector3(0, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [2.2, Vector3(0, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [2.2, Vector3(0, 0, 0)]]),
		"Tail": kf([[0, Vector3(0, 0, 0)], [2.2, Vector3(0, 0, 0)]]),
	}, {"Body": func(t): return Vector3(0, -0.01, 0)})
	# sleep: neck and legs pulled in
	out["sleep"] = make_anim(4.0, true, 10, {
		"Neck": kf([[0, Vector3(-20, 0, 0)], [4.0, Vector3(-20, 0, 0)]]),
		"Head": kf([[0, Vector3(-16, 0, 0)], [4.0, Vector3(-16, 0, 0)]]),
		"LegFL_Up": kf([[0, Vector3(34, 0, 6)], [4.0, Vector3(34, 0, 6)]]),
		"LegFR_Up": kf([[0, Vector3(34, 0, -6)], [4.0, Vector3(34, 0, -6)]]),
		"LegBL_Up": kf([[0, Vector3(34, 0, -6)], [4.0, Vector3(34, 0, -6)]]),
		"LegBR_Up": kf([[0, Vector3(34, 0, 6)], [4.0, Vector3(34, 0, 6)]]),
		"Tail": kf([[0, Vector3(-14, 0, 0)], [4.0, Vector3(-14, 0, 0)]]),
	}, {
		"Body": func(t): return Vector3(0, -0.012 + 0.004 * sn(t, 4.0), 0),
		"Neck": kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]]),
	})
	out["attack"] = make_anim(0.8, false, 20, {
		"Neck": kf([[0, Vector3(-2, 0, 0)], [0.25, Vector3(-22, 0, 0)], [0.42, Vector3(18, 0, 0)], [0.8, Vector3(-2, 0, 0)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-20, 0, 0)], [0.42, Vector3(22, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(16, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(16, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(14, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(14, 0, 0)], [0.8, Vector3(0, 0, 0)]]),
		"Tail": kf([[0, Vector3(0, 0, 0)], [0.42, Vector3(0, 10, 0)], [0.8, Vector3(0, 0, 0)]]),
	}, {"Body": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(0, 0, 0.04)], [0.42, Vector3(0, 0, -0.10)], [0.8, Vector3(0, 0, 0)]])})
	out["take_damage"] = make_anim(0.5, false, 16, {
		"Neck": kf([[0, Vector3(-2, 0, 0)], [0.12, Vector3(-26, 0, 0)], [0.5, Vector3(-2, 0, 0)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(-14, 0, 0)], [0.5, Vector3(0, 0, 0)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(28, 0, 0)], [0.5, Vector3(0, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(28, 0, 0)], [0.5, Vector3(0, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(28, 0, 0)], [0.5, Vector3(0, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(28, 0, 0)], [0.5, Vector3(0, 0, 0)]]),
	}, {"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, -0.02, 0.05)], [0.5, Vector3(0, 0, 0)]])})
	# death: tips over onto its back
	out["death"] = make_anim(1.3, false, 20, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.4, Vector3(6, 0, 40)], [0.8, Vector3(3, 0, 150)], [1.3, Vector3(2, 0, 158)]]),
		"Neck": kf([[0, Vector3(-2, 0, 0)], [1.3, Vector3(-18, -10, 20)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [1.3, Vector3(-12, -16, 24)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [1.3, Vector3(-20, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [1.3, Vector3(-10, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [1.3, Vector3(-24, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [1.3, Vector3(-14, 0, 0)]]),
	}, {"Body": kf([[0, Vector3(0, 0, 0)], [0.4, Vector3(0, 0.04, 0)], [0.8, Vector3(0, -0.02, 0.02)], [1.3, Vector3(0, -0.01, 0.02)]])})
	return out
