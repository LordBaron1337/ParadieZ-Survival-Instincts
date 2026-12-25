extends "res://SurvivalAnimals/_tools/animal_kit.gd"
## Data driven fish builder. Swim cycles are exposed as walk/run/flee so the shared AI works.

var sp: Dictionary = {}
var BL := 0.6
var BH := 0.18
var BY := 0.24
var head_z := -0.2
var tail_z := 0.25


func f(key: String, def: float) -> float:
	return float(sp.get(key, def))


func define() -> void:
	cells = sp["cells"]
	BL = f("length", 0.6)
	BH = f("depth", 0.18)
	BY = BH * 0.62 + 0.02
	head_z = -BL * 0.34
	tail_z = BL * 0.30
	bone("Root", "", Vector3(0, 0, 0))
	bone("Body", "Root", Vector3(0, BY, 0))
	bone("Head", "Body", Vector3(0, BY, head_z))
	bone("Tail", "Body", Vector3(0, BY, tail_z))
	bone("TailTip", "Tail", Vector3(0, BY, BL * 0.44))


func geometry(b: Buf) -> void:
	var hw := BH * 0.42
	use(b, "back", "Body")
	ell(b, Vector3(0, BY, 0), Vector3(hw, BH * 0.5, BL * 0.48), 12, 8)
	use(b, "belly", "Body")
	ell(b, Vector3(0, BY - BH * 0.20, 0), Vector3(hw * 0.82, BH * 0.24, BL * 0.40), 10, 6)
	# head and mouth
	use(b, "back", "Head")
	ell(b, Vector3(0, BY + BH * 0.02, head_z - BL * 0.04), Vector3(hw * 0.72, BH * 0.34, BL * 0.22), 10, 6)
	var mouth := Vector3(0, BY - BH * 0.08, head_z - BL * 0.22)
	use(b, "mouth" if cells.has("mouth") else "nose", "Head")
	tube(b, [mouth + Vector3(0, 0, BL * 0.04), mouth, mouth + Vector3(0, -BH * 0.03, -BL * 0.05)], [BH * 0.11, BH * 0.09, BH * 0.04], 7, false, true)
	use(b, "eye", "Head")
	for sx in [1.0, -1.0]:
		ell(b, Vector3(sx * hw * 0.62, BY + BH * 0.14, head_z - BL * 0.02), Vector3(BH * 0.10, BH * 0.11, BH * 0.11), 8, 5)
	# gill line
	if cells.has("gill"):
		use(b, "gill", "Body")
		for sx in [1.0, -1.0]:
			ell(b, Vector3(sx * hw * 0.78, BY + BH * 0.02, head_z + BL * 0.10), Vector3(BH * 0.05, BH * 0.16, BL * 0.07), 8, 5)
	# dorsal fin
	use(b, "fin", "Body")
	ell(b, Vector3(0, BY + BH * 0.52, -BL * 0.02), Vector3(BH * 0.05, BH * 0.42, BL * 0.22), 8, 5)
	# pectoral fins
	for sx in [1.0, -1.0]:
		var fb := Basis(Vector3(0, 0, 1), sx * 0.5)
		ell(b, Vector3(sx * hw * 1.05, BY - BH * 0.12, head_z + BL * 0.16), Vector3(BL * 0.13, BH * 0.04, BL * 0.08), 8, 5, fb)
	# tail
	use(b, "back", "Tail")
	ell(b, Vector3(0, BY, tail_z + BL * 0.06), Vector3(hw * 0.42, BH * 0.30, BL * 0.12), 8, 5)
	use(b, "fin", "TailTip")
	var fin_h := BH * f("tail_fin", 0.75)
	ell(b, Vector3(0, BY, BL * 0.46), Vector3(BH * 0.04, fin_h, BL * 0.13), 8, 6)
	ell(b, Vector3(0, BY + fin_h * 0.35, BL * 0.42), Vector3(BH * 0.035, fin_h * 0.55, BL * 0.09), 6, 5)
	ell(b, Vector3(0, BY - fin_h * 0.35, BL * 0.42), Vector3(BH * 0.035, fin_h * 0.55, BL * 0.09), 6, 5)


func animations() -> Dictionary:
	var out := {}
	var amp := f("swim_amp", 9.0)
	var t_amp := f("tail_amp", 26.0)
	out["idle"] = make_anim(2.6, true, 24, {
		"Body": func(t): return Vector3(0.0, 2.5 * sn(t, 2.6), 0.0),
		"Head": func(t): return Vector3(0.0, 3.0 * sn(t, 2.6, 0.2), 0.0),
		"Tail": func(t): return Vector3(0.0, 5.0 * sn(t, 2.6), 0.0),
		"TailTip": func(t): return Vector3(0.0, 6.0 * sn(t, 2.6, -0.1), 0.0),
	}, {
		"Body": func(t): return Vector3(0, 0.008 * sn(t, 2.6), 0),
	})
	out["walk"] = swim(0.9, amp, t_amp)
	out["run"] = swim(0.5, amp * 1.7, t_amp * 1.6)
	out["flee"] = swim(0.42, amp * 2.0, t_amp * 1.9)
	# eat: nibble at the surface, head up and down
	out["eat"] = make_anim(1.8, true, 24, {
		"Body": func(t): return Vector3(4.0 * maxf(0.0, sn(t, 0.9)), 0.0, 0.0),
		"Head": func(t): return Vector3(-12.0 * maxf(0.0, sn(t, 0.9)), 4.0 * sn(t, 0.9, 0.3), 0.0),
		"Tail": func(t): return Vector3(0.0, 10.0 * sn(t, 1.8), 0.0),
		"TailTip": func(t): return Vector3(0.0, 14.0 * sn(t, 1.8, -0.1), 0.0),
	})
	# sleep: slow drift with a gentle tail sway
	out["sleep"] = make_anim(4.0, true, 12, {
		"Body": kf([[0, Vector3(-3, 0, 0)], [4.0, Vector3(-3, 0, 0)]]),
		"Head": kf([[0, Vector3(-6, 4, 0)], [4.0, Vector3(-6, 4, 0)]]),
		"Tail": func(t): return Vector3(0.0, 4.0 * sn(t, 4.0), 0.0),
		"TailTip": func(t): return Vector3(0.0, 6.0 * sn(t, 4.0, -0.15), 0.0),
	}, {
		"Body": func(t): return Vector3(0, 0.006 * sn(t, 4.0) - 0.01, 0),
	})
	# attack: bite lunge
	out["attack"] = make_anim(0.7, false, 20, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.18, Vector3(-4, -8, 0)], [0.35, Vector3(8, 10, 0)], [0.7, Vector3(0, 0, 0)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.18, Vector3(-10, -14, 0)], [0.35, Vector3(22, 16, 0)], [0.55, Vector3(4, 4, 0)], [0.7, Vector3(0, 0, 0)]]),
		"Tail": func(t): return Vector3(0.0, 18.0 * sn(t, 0.7), 0.0),
		"TailTip": func(t): return Vector3(0.0, 24.0 * sn(t, 0.7, -0.12), 0.0),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.18, Vector3(0, 0, 0.06)], [0.35, Vector3(0, 0, -0.14)], [0.7, Vector3(0, 0, 0)]]),
	})
	out["take_damage"] = make_anim(0.5, false, 16, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(-8, 10, 14)], [0.3, Vector3(4, -6, -8)], [0.5, Vector3(0, 0, 0)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(-12, 18, 0)], [0.5, Vector3(0, 0, 0)]]),
		"Tail": func(t): return Vector3(0.0, 22.0 * sn(t, 0.5), 0.0),
		"TailTip": func(t): return Vector3(0.0, 26.0 * sn(t, 0.5, -0.1), 0.0),
	})
	out["death"] = make_anim(1.3, false, 20, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-8, 0, 90)], [1.3, Vector3(-10, 0, 92)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-10, 0, 12)], [1.3, Vector3(-6, 0, 16)]]),
		"Tail": kf([[0, Vector3(0, 0, 0)], [1.3, Vector3(0, 12, 0)]]),
		"TailTip": kf([[0, Vector3(0, 0, 0)], [1.3, Vector3(0, 16, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(0, 0.02, 0)], [1.3, Vector3(0, -0.02, 0)]]),
	})
	return out


func swim(dur: float, amp: float, t_amp: float) -> Animation:
	return make_anim(dur, true, 14, {
		"Body": func(t): return Vector3(0.0, amp * sn(t, dur), 0.0),
		"Head": func(t): return Vector3(0.0, -amp * 0.6 * sn(t, dur), 0.0),
		"Tail": func(t): return Vector3(0.0, t_amp * sn(t, dur, 0.12), 0.0),
		"TailTip": func(t): return Vector3(0.0, t_amp * 1.25 * sn(t, dur, 0.20), 0.0),
	}, {})
