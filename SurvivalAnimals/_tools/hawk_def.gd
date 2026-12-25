extends "res://SurvivalAnimals/_tools/animal_kit.gd"
## Hawk (Meadow) - flying predator. Rig, geometry and animation definition.
## Rest pose has the wings spread; the perched animations fold them with bone rotations.

const ANIMAL_ID := "hawk"
const DISPLAY_NAME := "Hawk"
const BIOME := "Meadow"

const FOLD_Y := 78.0
const FOLD_Z := 15.0
const FOLD_TIP := 25.0


func define() -> void:
	cells = {"back": 0, "wing": 1, "chest": 2, "head": 3, "beak": 4, "beak_tip": 5, "talon": 6,
		"eye": 7, "tail_rufous": 8, "tail_band": 9, "wing_tip": 10, "cere": 11, "eye_ring": 12, "belly": 13}
	bone("Root", "", Vector3(0, 0, 0))
	bone("Body", "Root", Vector3(0, 0.22, 0.0))
	bone("Neck", "Body", Vector3(0, 0.29, -0.12))
	bone("Head", "Neck", Vector3(0, 0.35, -0.20))
	bone("Tail1", "Body", Vector3(0, 0.22, 0.20))
	bone("Tail2", "Tail1", Vector3(0, 0.212, 0.34))
	bone("WingL", "Body", Vector3(0.10, 0.265, -0.07))
	bone("WingTipL", "WingL", Vector3(0.34, 0.265, -0.07))
	bone("WingR", "Body", Vector3(-0.10, 0.265, -0.07))
	bone("WingTipR", "WingR", Vector3(-0.34, 0.265, -0.07))
	bone("LegL", "Body", Vector3(0.055, 0.115, 0.02))
	bone("FootL", "LegL", Vector3(0.055, 0.035, 0.005))
	bone("LegR", "Body", Vector3(-0.055, 0.115, 0.02))
	bone("FootR", "LegR", Vector3(-0.055, 0.035, 0.005))


func geometry(b: Buf) -> void:
	# body
	use(b, "back", "Body")
	ell(b, Vector3(0, 0.22, 0.0), Vector3(0.105, 0.115, 0.24), 12, 8)
	use(b, "chest", "Body")
	ell(b, Vector3(0, 0.185, -0.10), Vector3(0.095, 0.105, 0.14), 12, 8)
	use(b, "belly", "Body")
	ell(b, Vector3(0, 0.155, 0.09), Vector3(0.082, 0.078, 0.16), 10, 6)
	# neck and head
	use(b, "back", "Neck")
	tube(b, [Vector3(0, 0.255, -0.11), Vector3(0, 0.30, -0.16)], [0.09, 0.07], 9, false, false)
	use(b, "head", "Head")
	ell(b, Vector3(0, 0.35, -0.20), Vector3(0.07, 0.068, 0.08), 12, 8)
	use(b, "beak", "Head")
	tube(b, [Vector3(0, 0.345, -0.255), Vector3(0, 0.333, -0.305), Vector3(0, 0.30, -0.34)], [0.032, 0.023, 0.008], 7, false, false)
	use(b, "beak_tip", "Head")
	tube(b, [Vector3(0, 0.30, -0.34), Vector3(0, 0.275, -0.345)], [0.009, 0.002], 6, false, true)
	use(b, "cere", "Head")
	ell(b, Vector3(0, 0.362, -0.255), Vector3(0.024, 0.017, 0.022), 8, 5)
	use(b, "beak_tip", "Head")
	tube(b, [Vector3(0, 0.328, -0.25), Vector3(0, 0.31, -0.315)], [0.022, 0.006], 6, true, false)
	use(b, "eye_ring", "Head")
	for sx in [1.0, -1.0]:
		ell(b, Vector3(sx * 0.05, 0.366, -0.226), Vector3(0.022, 0.023, 0.014), 8, 5)
	use(b, "eye", "Head")
	for sx in [1.0, -1.0]:
		ell(b, Vector3(sx * 0.056, 0.366, -0.232), Vector3(0.015, 0.016, 0.016), 8, 5)
	# tail fan
	use(b, "tail_rufous", "Tail1")
	ell(b, Vector3(0, 0.22, 0.27), Vector3(0.075, 0.015, 0.085), 10, 6)
	use(b, "tail_rufous", "Tail2")
	ell(b, Vector3(0, 0.213, 0.42), Vector3(0.10, 0.013, 0.105), 10, 6)
	use(b, "tail_band", "Tail2")
	ell(b, Vector3(0, 0.211, 0.475), Vector3(0.092, 0.015, 0.038), 10, 5)
	ell(b, Vector3(0, 0.209, 0.515), Vector3(0.085, 0.016, 0.022), 10, 5)
	# wings and legs
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		use(b, "back", "Wing" + s)
		ell(b, Vector3(sx * 0.11, 0.27, -0.075), Vector3(0.065, 0.032, 0.07), 8, 5)
		ell(b, Vector3(sx * 0.21, 0.268, -0.10), Vector3(0.12, 0.024, 0.05), 10, 6)
		use(b, "wing", "Wing" + s)
		ell(b, Vector3(sx * 0.22, 0.262, -0.06), Vector3(0.13, 0.02, 0.13), 12, 6)
		use(b, "wing", "WingTip" + s)
		ell(b, Vector3(sx * 0.42, 0.262, -0.058), Vector3(0.15, 0.016, 0.10), 12, 6)
		use(b, "wing_tip", "WingTip" + s)
		for i in 4:
			var ang := 0.30 + 0.22 * float(i)
			var dir := Vector3(sx * cos(ang), 0.0, sin(ang)).normalized()
			var fc := Vector3(sx * 0.50, 0.262, -0.04) + dir * 0.085
			var fb := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
			ell(b, fc, Vector3(0.085, 0.008, 0.022), 8, 5, fb)
		# legs
		use(b, "chest", "Leg" + s)
		ell(b, Vector3(sx * 0.055, 0.105, 0.02), Vector3(0.042, 0.068, 0.055), 8, 5)
		var tb := Vector3(sx * 0.055, 0.022, 0.0)
		use(b, "talon", "Foot" + s)
		tube(b, [Vector3(sx * 0.055, 0.07, 0.015), Vector3(sx * 0.055, 0.03, 0.005)], [0.019, 0.017], 6, false, false)
		var toes := [[0.0, -0.065], [sx * 0.035, -0.05], [-sx * 0.032, -0.048], [0.0, 0.05]]
		for td in toes:
			var dv := Vector3(td[0], 0.0, td[1])
			var tip := tb + dv * 0.3
			tube(b, [tb, tb + dv * 0.7 + Vector3(0, -0.004, 0), tip], [0.013, 0.011, 0.007], 5, false, false)
			use(b, "beak_tip", "Foot" + s)
			tube(b, [tip, tip + dv * 0.3 + Vector3(0, -0.006, 0)], [0.007, 0.001], 5, false, true)
			use(b, "talon", "Foot" + s)


func _folded(rot: Dictionary, pos: Dictionary, sway: float = 0.0) -> void:
	rot["WingL"] = func(t): return Vector3(0.0, -FOLD_Y, -FOLD_Z + sway * sn(t, 3.0))
	rot["WingTipL"] = func(t): return Vector3(0.0, -FOLD_TIP, 4.0)
	rot["WingR"] = func(t): return Vector3(0.0, FOLD_Y, FOLD_Z - sway * sn(t, 3.0))
	rot["WingTipR"] = func(t): return Vector3(0.0, FOLD_TIP, -4.0)
	pos["WingL"] = func(t): return Vector3(0.022, 0.01, 0.0)
	pos["WingR"] = func(t): return Vector3(-0.022, 0.01, 0.0)


func animations() -> Dictionary:
	var out := {}
	# idle: perched, alert head turns
	var rot := {
		"Body": func(t): return Vector3(0.0, 0.0, 0.0),
		"Neck": func(t): return Vector3(2.0 * sn(t, 3.0), 0.0, 0.0),
		"Head": kf([[0, Vector3(0, -20, 0)], [0.7, Vector3(0, -20, 0)], [1.0, Vector3(-4, 16, 5)], [1.8, Vector3(-4, 16, 5)],
			[2.1, Vector3(2, -4, 0)], [3.0, Vector3(0, -20, 0)]]),
		"Tail1": func(t): return Vector3(4.0 + 2.0 * sn(t, 1.5), 0.0, 0.0),
		"Tail2": func(t): return Vector3(2.0, 6.0 * sn(t, 1.5, 0.1), 0.0),
		"LegL": kf([[0, Vector3(0, 0, 0)], [3.0, Vector3(0, 0, 0)]]),
		"LegR": kf([[0, Vector3(0, 0, 0)], [3.0, Vector3(0, 0, 0)]]),
		"FootL": kf([[0, Vector3(0, 0, 0)], [3.0, Vector3(0, 0, 0)]]),
		"FootR": kf([[0, Vector3(0, 0, 0)], [3.0, Vector3(0, 0, 0)]]),
	}
	var pos := {"Body": func(t): return Vector3(0, -0.002 + 0.004 * sn(t, 3.0), 0)}
	_folded(rot, pos, 1.5)
	out["idle"] = make_anim(3.0, true, 24, rot, pos)
	# fly: flap cycle
	out["fly"] = make_anim(0.52, true, 16, {
		"WingL": func(t): return Vector3(0.0, -6.0, 6.0 + 40.0 * sn(t, 0.52)),
		"WingTipL": func(t): return Vector3(0.0, -8.0, 2.0 + 34.0 * sn(t, 0.52, -0.10)),
		"WingR": func(t): return Vector3(0.0, 6.0, -6.0 - 40.0 * sn(t, 0.52)),
		"WingTipR": func(t): return Vector3(0.0, 8.0, -2.0 - 34.0 * sn(t, 0.52, -0.10)),
		"Body": func(t): return Vector3(-6.0 + 2.0 * sn(t, 0.52, 0.25), 0.0, 0.0),
		"Neck": kf([[0, Vector3(-14, 0, 0)], [0.52, Vector3(-14, 0, 0)]]),
		"Head": kf([[0, Vector3(12, 0, 0)], [0.52, Vector3(12, 0, 0)]]),
		"Tail1": func(t): return Vector3(4.0 * sn(t, 0.52, 0.5), 0.0, 0.0),
		"Tail2": kf([[0, Vector3(0, 0, 0)], [0.52, Vector3(0, 0, 0)]]),
		"LegL": kf([[0, Vector3(68, 0, 0)], [0.52, Vector3(68, 0, 0)]]),
		"LegR": kf([[0, Vector3(68, 0, 0)], [0.52, Vector3(68, 0, 0)]]),
		"FootL": kf([[0, Vector3(35, 0, 0)], [0.52, Vector3(35, 0, 0)]]),
		"FootR": kf([[0, Vector3(35, 0, 0)], [0.52, Vector3(35, 0, 0)]]),
	}, {
		"Body": func(t): return Vector3(0, 0.02 * sn(t, 0.52, 0.25), 0),
	})
	# glide: wings held out, slow banking
	out["glide"] = make_anim(2.8, true, 24, {
		"WingL": func(t): return Vector3(0.0, 0.0, 8.0 + 2.0 * sn(t, 2.8)),
		"WingTipL": func(t): return Vector3(0.0, 0.0, 2.0 + 3.0 * sn(t, 2.8, -0.15)),
		"WingR": func(t): return Vector3(0.0, 0.0, -8.0 + 2.0 * sn(t, 2.8)),
		"WingTipR": func(t): return Vector3(0.0, 0.0, -2.0 + 3.0 * sn(t, 2.8, -0.15)),
		"Body": func(t): return Vector3(-4.0 + 1.5 * sn(t, 2.8, 0.2), 0.0, 5.0 * sn(t, 2.8)),
		"Neck": kf([[0, Vector3(-12, 0, 0)], [2.8, Vector3(-12, 0, 0)]]),
		"Head": kf([[0, Vector3(10, 0, 0)], [2.8, Vector3(10, 0, 0)]]),
		"Tail1": func(t): return Vector3(0.0, 4.0 * sn(t, 2.8, 0.1), 0.0),
		"Tail2": kf([[0, Vector3(0, 0, 0)], [2.8, Vector3(0, 0, 0)]]),
		"LegL": kf([[0, Vector3(68, 0, 0)], [2.8, Vector3(68, 0, 0)]]),
		"LegR": kf([[0, Vector3(68, 0, 0)], [2.8, Vector3(68, 0, 0)]]),
		"FootL": kf([[0, Vector3(35, 0, 0)], [2.8, Vector3(35, 0, 0)]]),
		"FootR": kf([[0, Vector3(35, 0, 0)], [2.8, Vector3(35, 0, 0)]]),
	})
	# eat: two pecks per loop
	rot = {
		"Body": func(t): return Vector3(-6.0, 0.0, 0.0),
		"Neck": func(t): return Vector3(-16.0 - 42.0 * maxf(0.0, sin(2.0 * TAU * t / 1.5)), 0.0, 0.0),
		"Head": func(t): return Vector3(-6.0 - 36.0 * maxf(0.0, sin(2.0 * TAU * t / 1.5)), 0.0, 0.0),
		"Tail1": func(t): return Vector3(12.0 * maxf(0.0, sin(2.0 * TAU * t / 1.5)), 0.0, 0.0),
		"Tail2": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
		"LegL": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
		"LegR": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
		"FootL": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
		"FootR": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
	}
	pos = {"Body": func(t): return Vector3(0, -0.008 * maxf(0.0, sin(2.0 * TAU * t / 1.5)), 0)}
	_folded(rot, pos, 0.0)
	out["eat"] = make_anim(1.5, true, 24, rot, pos)
	# sleep: head tucked into the back feathers
	rot = {
		"Body": func(t): return Vector3(2.0, 0.0, 0.0),
		"Neck": func(t): return Vector3(-18.0 + 1.5 * sn(t, 4.0), 0.0, 0.0),
		"Head": kf([[0, Vector3(-10, 68, 34)], [4.0, Vector3(-10, 68, 34)]]),
		"Tail1": func(t): return Vector3(2.0 * sn(t, 4.0), 0.0, 0.0),
		"Tail2": kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]]),
		"LegL": kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]]),
		"LegR": kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]]),
		"FootL": kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]]),
		"FootR": kf([[0, Vector3(0, 0, 0)], [4.0, Vector3(0, 0, 0)]]),
	}
	pos = {"Body": func(t): return Vector3(0, -0.025 + 0.006 * sn(t, 4.0), 0)}
	_folded(rot, pos, 0.0)
	out["sleep"] = make_anim(4.0, true, 8, rot, pos)
	append_actions(out)
	return out


func append_actions(out: Dictionary) -> void:
	# attack: dive strike with talons forward
	out["attack"] = make_anim(0.9, false, 24, {
		"WingL": kf([[0, Vector3(0, -6, 34)], [0.25, Vector3(0, -30, 22)], [0.5, Vector3(0, -40, -4)], [0.72, Vector3(0, -6, 26)], [0.9, Vector3(0, -6, 22)]]),
		"WingTipL": kf([[0, Vector3(0, -8, 28)], [0.5, Vector3(0, -25, -12)], [0.75, Vector3(0, -8, 18)], [0.9, Vector3(0, -8, 14)]]),
		"WingR": kf([[0, Vector3(0, 6, -34)], [0.25, Vector3(0, 30, -22)], [0.5, Vector3(0, 40, 4)], [0.72, Vector3(0, 6, -26)], [0.9, Vector3(0, 6, -22)]]),
		"WingTipR": kf([[0, Vector3(0, 8, -28)], [0.5, Vector3(0, 25, 12)], [0.75, Vector3(0, 8, -18)], [0.9, Vector3(0, 8, -14)]]),
		"Body": kf([[0, Vector3(-6, 0, 0)], [0.3, Vector3(-26, 0, 0)], [0.55, Vector3(-40, 0, 0)], [0.72, Vector3(-10, 0, 0)], [0.9, Vector3(-4, 0, 0)]]),
		"Neck": kf([[0, Vector3(-14, 0, 0)], [0.3, Vector3(-26, 0, 0)], [0.55, Vector3(-34, 0, 0)], [0.72, Vector3(-8, 0, 0)], [0.9, Vector3(-14, 0, 0)]]),
		"Head": kf([[0, Vector3(12, 0, 0)], [0.3, Vector3(20, 0, 0)], [0.55, Vector3(26, 0, 0)], [0.72, Vector3(4, 0, 0)], [0.9, Vector3(12, 0, 0)]]),
		"Tail1": kf([[0, Vector3(0, 0, 0)], [0.55, Vector3(22, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"Tail2": kf([[0, Vector3(0, 0, 0)], [0.55, Vector3(10, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"LegL": kf([[0, Vector3(68, 0, 0)], [0.35, Vector3(20, 0, 0)], [0.5, Vector3(-74, 0, 0)], [0.66, Vector3(-78, 0, 0)], [0.8, Vector3(20, 0, 0)], [0.9, Vector3(68, 0, 0)]]),
		"LegR": kf([[0, Vector3(68, 0, 0)], [0.35, Vector3(20, 0, 0)], [0.5, Vector3(-74, 0, 0)], [0.66, Vector3(-78, 0, 0)], [0.8, Vector3(20, 0, 0)], [0.9, Vector3(68, 0, 0)]]),
		"FootL": kf([[0, Vector3(35, 0, 0)], [0.5, Vector3(-30, 0, 0)], [0.7, Vector3(-20, 0, 0)], [0.9, Vector3(35, 0, 0)]]),
		"FootR": kf([[0, Vector3(35, 0, 0)], [0.5, Vector3(-30, 0, 0)], [0.7, Vector3(-20, 0, 0)], [0.9, Vector3(35, 0, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.3, Vector3(0, 0.10, -0.05)], [0.55, Vector3(0, 0.02, -0.12)], [0.72, Vector3(0, 0.12, -0.03)], [0.9, Vector3(0, 0.10, 0)]]),
	})
	# take damage: flinch with a half flap
	out["take_damage"] = make_anim(0.5, false, 16, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(8, 0, -12)], [0.3, Vector3(-4, 0, 6)], [0.5, Vector3(0, 0, 0)]]),
		"Neck": kf([[0, Vector3(2, 0, 0)], [0.12, Vector3(14, 0, 0)], [0.5, Vector3(2, 0, 0)]]),
		"Head": kf([[0, Vector3(0, -20, 0)], [0.12, Vector3(16, 16, 0)], [0.5, Vector3(0, -20, 0)]]),
		"WingL": kf([[0, Vector3(0, -FOLD_Y, -FOLD_Z)], [0.1, Vector3(0, -30, 25)], [0.3, Vector3(0, -60, 5)], [0.5, Vector3(0, -FOLD_Y, -FOLD_Z)]]),
		"WingR": kf([[0, Vector3(0, FOLD_Y, FOLD_Z)], [0.1, Vector3(0, 30, -25)], [0.3, Vector3(0, 60, -5)], [0.5, Vector3(0, FOLD_Y, FOLD_Z)]]),
		"WingTipL": kf([[0, Vector3(0, -FOLD_TIP, 4)], [0.1, Vector3(0, -10, 16)], [0.5, Vector3(0, -FOLD_TIP, 4)]]),
		"WingTipR": kf([[0, Vector3(0, FOLD_TIP, -4)], [0.1, Vector3(0, 10, -16)], [0.5, Vector3(0, FOLD_TIP, -4)]]),
		"Tail1": kf([[0, Vector3(4, 0, 0)], [0.12, Vector3(20, 0, 0)], [0.5, Vector3(4, 0, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, 0.05, 0.03)], [0.5, Vector3(0, 0, 0)]]),
		"WingL": kf([[0, Vector3(0.022, 0.01, 0)], [0.1, Vector3(0.04, 0.03, 0)], [0.5, Vector3(0.022, 0.01, 0)]]),
		"WingR": kf([[0, Vector3(-0.022, 0.01, 0)], [0.1, Vector3(-0.04, 0.03, 0)], [0.5, Vector3(-0.022, 0.01, 0)]]),
	})
	# death: falls over onto its side, wings splayed
	out["death"] = make_anim(1.2, false, 24, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(6, 0, 28)], [0.8, Vector3(4, 0, 84)], [1.2, Vector3(3, 0, 88)]]),
		"Neck": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-10, -15, 10)], [1.2, Vector3(-8, -25, 20)]]),
		"Head": kf([[0, Vector3(0, -10, 0)], [1.2, Vector3(-6, -20, 20)]]),
		"WingL": kf([[0, Vector3(0, -FOLD_Y, -FOLD_Z)], [0.35, Vector3(0, -25, 10)], [0.8, Vector3(0, -10, -22)], [1.2, Vector3(0, -8, -28)]]),
		"WingR": kf([[0, Vector3(0, FOLD_Y, FOLD_Z)], [0.35, Vector3(0, 25, -10)], [0.8, Vector3(0, 10, 22)], [1.2, Vector3(0, 8, 28)]]),
		"WingTipL": kf([[0, Vector3(0, -FOLD_TIP, 4)], [0.5, Vector3(0, -5, -12)], [1.2, Vector3(0, 0, -16)]]),
		"WingTipR": kf([[0, Vector3(0, FOLD_TIP, -4)], [0.5, Vector3(0, 5, 12)], [1.2, Vector3(0, 0, 16)]]),
		"Tail1": kf([[0, Vector3(0, 0, 0)], [1.2, Vector3(0, 14, 0)]]),
		"LegL": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(30, 0, 0)], [1.2, Vector3(20, 0, 0)]]),
		"LegR": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(30, 0, 0)], [1.2, Vector3(20, 0, 0)]]),
		"FootL": kf([[0, Vector3(0, 0, 0)], [1.2, Vector3(10, 0, 0)]]),
		"FootR": kf([[0, Vector3(0, 0, 0)], [1.2, Vector3(10, 0, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, 0.02, 0)], [0.8, Vector3(0, -0.10, 0.02)], [1.2, Vector3(0, -0.11, 0.02)]]),
		"WingL": kf([[0, Vector3(0.022, 0.01, 0)], [0.5, Vector3(0.0, 0.0, 0)], [1.2, Vector3(0.0, 0.0, 0)]]),
		"WingR": kf([[0, Vector3(-0.022, 0.01, 0)], [0.5, Vector3(0.0, 0.0, 0)], [1.2, Vector3(0.0, 0.0, 0)]]),
	})
