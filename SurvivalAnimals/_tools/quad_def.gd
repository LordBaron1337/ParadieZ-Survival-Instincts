extends "res://SurvivalAnimals/_tools/animal_kit.gd"
## Data driven quadruped builder. Set `sp` (one animal spec dictionary) before define().

var sp: Dictionary = {}

var L := 1.2
var BD := 0.55
var W := 0.45
var leg_len := 0.55
var leg_gap := 0.2
var body_y := 0.85
var head_s := 0.26
var neck_pos := Vector3.ZERO
var head_pos := Vector3.ZERO
var foot_joint_y := 0.09
var knee_y := 0.3
var tail_z := 0.55
var tail_len := 0.25


func f(key: String, def: float) -> float:
	return float(sp.get(key, def))


func st(key: String, def: String) -> String:
	return String(sp.get(key, def))


func define() -> void:
	cells = sp["cells"]
	L = f("length", 1.2)
	BD = f("depth", 0.55)
	W = BD * f("thick", 0.8)
	leg_len = f("leg", 0.55)
	leg_gap = f("leg_gap", W * 0.55)
	body_y = leg_len + BD * 0.5
	head_s = f("head", 0.26)
	tail_len = f("tail_len", L * 0.35)
	tail_z = L * 0.46
	knee_y = leg_len * 0.52
	foot_joint_y = leg_len * 0.16
	var neck_len := f("neck", 0.32)
	var pitch := deg_to_rad(f("neck_pitch", 40.0))
	neck_pos = Vector3(0, body_y + BD * 0.26, -L * 0.44)
	head_pos = neck_pos + Vector3(0, sin(pitch), -cos(pitch)) * neck_len
	bone("Root", "", Vector3(0, 0, 0))
	bone("Body", "Root", Vector3(0, body_y, 0))
	bone("Neck", "Body", neck_pos)
	bone("Head", "Neck", head_pos)
	bone("EarL", "Head", head_pos + Vector3(head_s * 0.5, head_s * 0.4, 0))
	bone("EarR", "Head", head_pos + Vector3(-head_s * 0.5, head_s * 0.4, 0))
	bone("Tail1", "Body", Vector3(0, body_y + BD * 0.10, tail_z))
	bone("Tail2", "Tail1", Vector3(0, body_y + BD * 0.02, tail_z + tail_len * 0.6))
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		bone("LegF%s_Up" % s, "Body", Vector3(sx * leg_gap, body_y - BD * 0.30, -L * 0.32))
		bone("LegF%s_Lo" % s, "LegF%s_Up" % s, Vector3(sx * leg_gap, knee_y, -L * 0.33))
		bone("LegF%s_Hf" % s, "LegF%s_Lo" % s, Vector3(sx * leg_gap, foot_joint_y, -L * 0.33))
		bone("LegB%s_Up" % s, "Body", Vector3(sx * leg_gap * 1.06, body_y - BD * 0.28, L * 0.32))
		bone("LegB%s_Lo" % s, "LegB%s_Up" % s, Vector3(sx * leg_gap * 1.06, knee_y, L * 0.30))
		bone("LegB%s_Hf" % s, "LegB%s_Lo" % s, Vector3(sx * leg_gap * 1.06, foot_joint_y, L * 0.33))


func geometry(b: Buf) -> void:
	# ---- torso
	use(b, "coat", "Body")
	ell(b, Vector3(0, body_y, 0.0), Vector3(W * 0.5, BD * 0.5, L * 0.5), 14, 9)
	ell(b, Vector3(0, body_y + BD * 0.04, -L * 0.29), Vector3(W * 0.52, BD * 0.52, L * 0.27), 12, 8)
	ell(b, Vector3(0, body_y + BD * 0.02, L * 0.30), Vector3(W * 0.52, BD * 0.50, L * 0.25), 12, 8)
	use(b, "belly", "Body")
	ell(b, Vector3(0, body_y - BD * 0.31, 0.0), Vector3(W * 0.42, BD * 0.30, L * 0.41), 10, 6)
	if cells.has("back"):
		use(b, "back", "Body")
		ell(b, Vector3(0, body_y + BD * 0.31, 0.0), Vector3(W * 0.40, BD * 0.30, L * 0.40), 10, 6)
	var hump := f("hump", 0.0)
	if hump > 0.0:
		use(b, sp.get("hump_cell", "coat"), "Body")
		ell(b, Vector3(0, body_y + BD * 0.34, -L * 0.20), Vector3(W * 0.48, BD * 0.5 * hump, L * 0.24), 12, 8)
	if cells.has("mane"):
		use(b, "mane", "Body")
		var mz0 := -L * 0.34
		var mz1 := L * 0.18
		tube(b, [Vector3(0, body_y + BD * 0.42, mz0), Vector3(0, body_y + BD * 0.48, (mz0 + mz1) * 0.5), Vector3(0, body_y + BD * 0.40, mz1)],
			[W * 0.10, W * 0.12, W * 0.08], 7)
	# wool fluff
	if cells.has("wool"):
		use(b, "wool", "Body")
		for i in 9:
			var a := TAU * float(i) / 9.0
			var p := Vector3(cos(a) * W * 0.55, body_y + sin(a) * BD * 0.5, -L * 0.24 + float(i % 3) * L * 0.24)
			ell(b, p, Vector3(W * 0.30, BD * 0.26, L * 0.20), 9, 5)
	# ---- neck, head, snout
	use(b, "coat", "Neck")
	tube(b, [Vector3(0, body_y + BD * 0.16, -L * 0.44), neck_pos, head_pos + Vector3(0, -head_s * 0.05, -head_s * 0.25)],
		[maxf(W * 0.42, head_s * 0.78), head_s * 0.62, head_s * 0.5], 9, false, false)
	use(b, "coat", "Head")
	ell(b, head_pos + Vector3(0, head_s * 0.14, -head_s * 0.42), Vector3(head_s * 0.46, head_s * 0.48, head_s * 0.60), 12, 8)
	var sn := f("snout", head_s * 0.75)
	var sn_r := head_s * 0.34 * f("snout_w", 1.0)
	var snout_dir := Vector3(0, -0.30, -0.95).normalized()
	var sn0 := head_pos + Vector3(0, head_s * 0.02, -head_s * 0.85)
	var sn1 := sn0 + snout_dir * sn * 0.55
	var sn2 := sn0 + snout_dir * sn
	use(b, "coat", "Head")
	tube(b, [sn0, sn1, sn2], [sn_r, sn_r * 0.82, sn_r * 0.62], 8, false, false)
	use(b, "nose", "Head")
	ell(b, sn2, Vector3(sn_r * 0.62, sn_r * 0.55, sn_r * 0.45), 8, 5)
	use(b, "belly", "Head")
	ell(b, head_pos + Vector3(0, -head_s * 0.20, -head_s * 0.62), Vector3(head_s * 0.28, head_s * 0.20, head_s * 0.32), 8, 5)
	use(b, "eye", "Head")
	for sx in [1.0, -1.0]:
		ell(b, head_pos + Vector3(sx * head_s * 0.38, head_s * 0.20, -head_s * 0.70), Vector3(head_s * 0.12, head_s * 0.13, head_s * 0.13), 8, 5)
	# ---- ears
	var ear := st("ear", "pointy")
	var es := f("ear_size", 1.0)
	if ear != "none":
		for side in [["L", 1.0], ["R", -1.0]]:
			var s: String = side[0]
			var sx: float = side[1]
			var tilt := Basis(Vector3(0, 0, 1), -sx * 0.45) * Basis(Vector3(1, 0, 0), -0.15)
			var c := head_pos + Vector3(sx * head_s * 0.55, head_s * 0.52, -head_s * 0.10)
			var r := Vector3(head_s * 0.26, head_s * 0.55, head_s * 0.09)
			if ear == "round":
				r = Vector3(head_s * 0.34, head_s * 0.34, head_s * 0.10)
			elif ear == "long":
				r = Vector3(head_s * 0.17, head_s * 0.95, head_s * 0.06)
				tilt = Basis(Vector3(0, 0, 1), -sx * 0.20) * Basis(Vector3(1, 0, 0), -0.05)
			elif ear == "tiny":
				r = Vector3(head_s * 0.18, head_s * 0.20, head_s * 0.07)
			elif ear == "deer":
				r = Vector3(head_s * 0.34, head_s * 0.85, head_s * 0.08)
				tilt = Basis(Vector3(0, 0, 1), -sx * 0.55) * Basis(Vector3(1, 0, 0), 0.2)
			r *= es
			use(b, "ear_out" if cells.has("ear_out") else "coat", "Ear" + s)
			ell(b, c, r, 10, 6, tilt)
			use(b, "ear_in", "Ear" + s)
			ell(b, c + Vector3(-sx * head_s * 0.03, 0, -head_s * 0.06), r * Vector3(0.62, 0.72, 0.45), 8, 5, tilt)
	# ---- horns
	var horn := st("horn", "none")
	if horn != "none":
		use(b, "horn", "Head")
		var hs := f("horn_size", head_s * 0.8)
		for sx in [1.0, -1.0]:
			var hb := head_pos + Vector3(sx * head_s * 0.32, head_s * 0.58, -head_s * 0.10)
			if horn == "spike":
				tube(b, [hb, hb + Vector3(sx * hs * 0.12, hs * 0.55, hs * 0.12), hb + Vector3(sx * hs * 0.20, hs * 0.95, hs * 0.28)], [head_s * 0.15, head_s * 0.10, head_s * 0.03], 6)
			elif horn == "curved":
				tube(b, [hb, hb + Vector3(sx * hs * 0.22, hs * 0.60, hs * 0.14), hb + Vector3(sx * hs * 0.34, hs * 1.02, hs * 0.40), hb + Vector3(sx * hs * 0.30, hs * 1.30, hs * 0.72)],
					[head_s * 0.17, head_s * 0.13, head_s * 0.08, head_s * 0.03], 6)
			elif horn == "cow":
				tube(b, [hb, hb + Vector3(sx * hs * 0.55, hs * 0.28, 0.0), hb + Vector3(sx * hs * 0.85, hs * 0.45, -hs * 0.10)], [head_s * 0.11, head_s * 0.07, head_s * 0.02], 6)
			elif horn == "antler" or horn == "reindeer":
				tube(b, [hb, hb + Vector3(sx * hs * 0.28, hs * 0.85, hs * 0.05), hb + Vector3(sx * hs * 0.55, hs * 1.55, hs * 0.18), hb + Vector3(sx * hs * 0.55, hs * 1.95, hs * 0.45)],
					[head_s * 0.11, head_s * 0.09, head_s * 0.06, head_s * 0.02], 6)
				tube(b, [hb + Vector3(sx * hs * 0.28, hs * 0.85, hs * 0.05), hb + Vector3(sx * hs * 0.30, hs * 1.25, -hs * 0.35), hb + Vector3(sx * hs * 0.55, hs * 1.40, -hs * 0.55)],
					[head_s * 0.06, head_s * 0.045, head_s * 0.012], 6)
				tube(b, [hb + Vector3(sx * hs * 0.45, hs * 1.25, hs * 0.12), hb + Vector3(sx * hs * 0.80, hs * 1.65, hs * 0.15), hb + Vector3(sx * hs * 0.95, hs * 1.85, hs * 0.30)],
					[head_s * 0.05, head_s * 0.035, head_s * 0.01], 6)
		if horn == "curved":
			pass
	# ---- tusks
	if bool(sp.get("tusks", false)):
		use(b, "tusk", "Head")
		for sx in [1.0, -1.0]:
			var tb := head_pos + Vector3(sx * head_s * 0.30, -head_s * 0.32, -head_s * 0.70)
			tube(b, [tb, tb + Vector3(sx * head_s * 0.12, -head_s * 0.08, -head_s * 0.30), tb + Vector3(sx * head_s * 0.10, head_s * 0.25, -head_s * 0.38)],
				[head_s * 0.09, head_s * 0.07, head_s * 0.012], 6)
	# ---- tail
	var tail := st("tail", "short")
	use(b, "coat" if not cells.has("tail_cell") else "tail_cell", "Tail1")
	var t1 := Vector3(0, body_y + BD * 0.10, tail_z)
	var t2 := Vector3(0, body_y - BD * 0.05, tail_z + tail_len * 0.55)
	var t3 := Vector3(0, body_y - BD * 0.20, tail_z + tail_len)
	if tail == "bushy" or tail == "thick":
		tube(b, [t1, t2, t3], [W * 0.20, W * 0.26, W * 0.09], 8, true, true)
	elif tail == "whip":
		tube(b, [t1, Vector3(0, body_y + BD * 0.02, tail_z + tail_len * 0.6), t3], [W * 0.09, W * 0.06, W * 0.02], 7, true, true)
	elif tail == "curly":
		tube(b, [t1, t2, t2 + Vector3(0, BD * 0.18, tail_len * 0.25), t2 + Vector3(0, BD * 0.40, tail_len * 0.05)],
			[W * 0.08, W * 0.06, W * 0.05, W * 0.02], 6, true, true)
	elif tail == "puff":
		use(b, "belly" if not cells.has("tail_cell") else "tail_cell", "Tail2")
		tube(b, [t1, t2], [W * 0.10, W * 0.09], 6, true, false)
		ell(b, t3 + Vector3(0, BD * 0.10, 0), Vector3(W * 0.16, W * 0.16, W * 0.12), 8, 5)
	elif tail == "stub":
		tube(b, [t1, t2], [W * 0.10, W * 0.05], 6, true, true)
	else:
		tube(b, [t1, t2, t3], [W * 0.12, W * 0.09, W * 0.02], 7, true, true)
	# ---- legs
	var foot := st("foot", "hoof")
	var lt := f("leg_thick", 1.0)
	var ur := maxf(W * 0.16, 0.035) * lt
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		var hip_f := Vector3(sx * leg_gap, body_y - BD * 0.30, -L * 0.32)
		var hip_b := Vector3(sx * leg_gap * 1.06, body_y - BD * 0.28, L * 0.32)
		use(b, "coat", "LegF%s_Up" % s)
		ell(b, hip_f + Vector3(0, -BD * 0.10, 0), Vector3(ur * 1.05, BD * 0.36, BD * 0.30), 9, 5)
		tube(b, [hip_f, Vector3(sx * leg_gap, knee_y, -L * 0.33)], [ur, ur * 0.72], 8, true, false)
		use(b, "coat", "LegB%s_Up" % s)
		ell(b, hip_b + Vector3(0, -BD * 0.08, 0), Vector3(ur * 1.15, BD * 0.40, BD * 0.36), 9, 5)
		tube(b, [hip_b, Vector3(sx * leg_gap * 1.06, knee_y, L * 0.30)], [ur * 1.05, ur * 0.72], 8, true, false)
		if foot == "flipper":
			use(b, "coat", "LegF%s_Lo" % s)
			ell(b, Vector3(sx * leg_gap, knee_y * 0.85, -L * 0.36), Vector3(W * 0.20, 0.03, BD * 0.34), 8, 5)
			use(b, "coat", "LegB%s_Lo" % s)
			ell(b, Vector3(sx * leg_gap * 1.06, knee_y * 0.85, L * 0.35), Vector3(W * 0.20, 0.03, BD * 0.34), 8, 5)
			continue
		use(b, "leg" if cells.has("leg") else "coat", "LegF%s_Lo" % s)
		tube(b, [Vector3(sx * leg_gap, knee_y, -L * 0.33), Vector3(sx * leg_gap, foot_joint_y, -L * 0.33)], [ur * 0.68, ur * 0.55], 7, false, false)
		use(b, "leg" if cells.has("leg") else "coat", "LegB%s_Lo" % s)
		tube(b, [Vector3(sx * leg_gap * 1.06, knee_y, L * 0.30), Vector3(sx * leg_gap * 1.06, foot_joint_y, L * 0.33)], [ur * 0.68, ur * 0.55], 7, false, false)
		# feet
		var fc := "hoof"
		if foot == "paw" or foot == "claw":
			fc = "paw" if cells.has("paw") else "hoof"
		use(b, fc, "LegF%s_Hf" % s)
		if foot == "hoof":
			tube(b, [Vector3(sx * leg_gap, foot_joint_y, -L * 0.33), Vector3(sx * leg_gap, foot_joint_y * 0.5, -L * 0.33), Vector3(sx * leg_gap, 0.0, -L * 0.335)],
				[ur * 0.56, ur * 0.62, ur * 0.70], 7, false, true)
		else:
			tube(b, [Vector3(sx * leg_gap, foot_joint_y, -L * 0.33), Vector3(sx * leg_gap, foot_joint_y * 0.4, -L * 0.33)], [ur * 0.55, ur * 0.6], 7, false, false)
			ell(b, Vector3(sx * leg_gap, 0.035, -L * 0.33 - W * 0.05), Vector3(ur * 0.8, 0.035, ur * 1.15), 8, 5)
			if foot == "claw":
				for k in 3:
					var cz := -L * 0.33 - W * 0.05 + (float(k) - 1.0) * ur * 0.45
					tube(b, [Vector3(sx * leg_gap + sx * ur * 0.3, 0.028, cz), Vector3(sx * leg_gap + sx * ur * 0.55, 0.012, cz - W * 0.06)], [ur * 0.10, 0.002], 5)
		use(b, fc, "LegB%s_Hf" % s)
		if foot == "hoof":
			tube(b, [Vector3(sx * leg_gap * 1.06, foot_joint_y, L * 0.33), Vector3(sx * leg_gap * 1.06, foot_joint_y * 0.5, L * 0.33), Vector3(sx * leg_gap * 1.06, 0.0, L * 0.325)],
				[ur * 0.56, ur * 0.62, ur * 0.70], 7, false, true)
		else:
			tube(b, [Vector3(sx * leg_gap * 1.06, foot_joint_y, L * 0.33), Vector3(sx * leg_gap * 1.06, foot_joint_y * 0.4, L * 0.33)], [ur * 0.55, ur * 0.6], 7, false, false)
			ell(b, Vector3(sx * leg_gap * 1.06, 0.035, L * 0.33 + W * 0.04), Vector3(ur * 0.8, 0.035, ur * 1.15), 8, 5)
			if foot == "claw":
				for k in 3:
					var cz2 := L * 0.33 + W * 0.04 + (float(k) - 1.0) * ur * 0.45
					tube(b, [Vector3(sx * leg_gap * 1.06 + sx * ur * 0.3, 0.028, cz2), Vector3(sx * leg_gap * 1.06 + sx * ur * 0.55, 0.012, cz2 + W * 0.06)], [ur * 0.10, 0.002], 5)


# ---------------------------------------------------------------- animations
func animations() -> Dictionary:
	var out := {}
	var walk_dur := f("walk_dur", 0.95)
	var amp := f("walk_amp", 20.0)
	var bob := f("walk_bob", 0.010)
	out["idle"] = make_anim(f("idle_dur", 3.0), true, 24, {
		"Body": func(t): return Vector3(0.9 * sn(t, f("idle_dur", 3.0)), 0, 0.5 * sn(t, 1.5)),
		"Neck": func(t): return Vector3(-2.0 + 1.6 * sn(t, f("idle_dur", 3.0)), 0, 0),
		"Head": func(t): return Vector3(2.0 - 1.3 * sn(t, f("idle_dur", 3.0), 0.1), 5.0 * sn(t, f("idle_dur", 3.0), 0.3), 0),
		"EarL": func(t): return Vector3(0, 0, -6.0 - 14.0 * pulse(t, 0.8, 0.07)),
		"EarR": func(t): return Vector3(0, 0, 6.0 + 14.0 * pulse(t, 2.1, 0.07)),
		"Tail1": func(t): return Vector3(5.0, 8.0 * sn(t, 1.5), 0),
		"Tail2": func(t): return Vector3(4.0, 10.0 * sn(t, 1.5, 0.2), 0),
	}, {
		"Body": func(t): return Vector3(0, -0.004 + 0.007 * sn(t, f("idle_dur", 3.0)), 0),
	})
	out["walk"] = walk_cycle(walk_dur, amp, f("flex_f", 32.0), f("flex_b", 28.0), bob)
	out["run"] = gallop_cycle(f("run_dur", 0.52), f("run_power", 0.85), 4.0)
	out["flee"] = gallop_cycle(f("flee_dur", 0.42), f("flee_power", 1.0), 12.0)
	# eat: dip the neck towards the ground and nibble
	var dip := f("eat_dip", 60.0)
	out["eat"] = make_anim(f("eat_dur", 2.4), true, 24, {
		"Body": kf([[0, Vector3(-4, 0, 0)], [f("eat_dur", 2.4), Vector3(-4, 0, 0)]]),
		"Neck": func(t): return Vector3(-dip + 4.0 * sn(t, 0.6), 0, 3.0 * sn(t, 1.2)),
		"Head": func(t): return Vector3(-dip * 0.35 + 8.0 * sn(t, 0.6, 0.2), 4.0 * sn(t, 1.2, 0.1), 0),
		"LegFL_Up": kf([[0, Vector3(14, 0, 0)], [f("eat_dur", 2.4), Vector3(14, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(14, 0, 0)], [f("eat_dur", 2.4), Vector3(14, 0, 0)]]),
		"LegFL_Lo": kf([[0, Vector3(-6, 0, 0)], [f("eat_dur", 2.4), Vector3(-6, 0, 0)]]),
		"LegFR_Lo": kf([[0, Vector3(-6, 0, 0)], [f("eat_dur", 2.4), Vector3(-6, 0, 0)]]),
		"Tail1": func(t): return Vector3(5.0, 8.0 * sn(t, 1.2), 0),
		"Tail2": func(t): return Vector3(4.0, 10.0 * sn(t, 1.2, 0.2), 0),
	}, {
		"Body": kf([[0, Vector3(0, -0.02, 0)], [f("eat_dur", 2.4), Vector3(0, -0.02, 0)]]),
	})
	# sleep: bedded down, legs folded
	var drop := -(leg_len * 0.62 + BD * 0.10)
	out["sleep"] = make_anim(f("sleep_dur", 4.0), true, 10, {
		"Body": kf([[0, Vector3(2, 0, 0)], [f("sleep_dur", 4.0), Vector3(2, 0, 0)]]),
		"Neck": func(t): return Vector3(-46.0 + 1.5 * sn(t, f("sleep_dur", 4.0)), 16.0, 0),
		"Head": kf([[0, Vector3(-14, 30, 14)], [f("sleep_dur", 4.0), Vector3(-14, 30, 14)]]),
		"LegFL_Up": kf([[0, Vector3(74, 0, -6)], [f("sleep_dur", 4.0), Vector3(74, 0, -6)]]),
		"LegFR_Up": kf([[0, Vector3(74, 0, 6)], [f("sleep_dur", 4.0), Vector3(74, 0, 6)]]),
		"LegFL_Lo": kf([[0, Vector3(-128, 0, 0)], [f("sleep_dur", 4.0), Vector3(-128, 0, 0)]]),
		"LegFR_Lo": kf([[0, Vector3(-128, 0, 0)], [f("sleep_dur", 4.0), Vector3(-128, 0, 0)]]),
		"LegFL_Hf": kf([[0, Vector3(-20, 0, 0)], [f("sleep_dur", 4.0), Vector3(-20, 0, 0)]]),
		"LegFR_Hf": kf([[0, Vector3(-20, 0, 0)], [f("sleep_dur", 4.0), Vector3(-20, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(68, 0, 8)], [f("sleep_dur", 4.0), Vector3(68, 0, 8)]]),
		"LegBR_Up": kf([[0, Vector3(68, 0, -8)], [f("sleep_dur", 4.0), Vector3(68, 0, -8)]]),
		"LegBL_Lo": kf([[0, Vector3(-96, 0, 0)], [f("sleep_dur", 4.0), Vector3(-96, 0, 0)]]),
		"LegBR_Lo": kf([[0, Vector3(-96, 0, 0)], [f("sleep_dur", 4.0), Vector3(-96, 0, 0)]]),
		"LegBL_Hf": kf([[0, Vector3(-36, 0, 0)], [f("sleep_dur", 4.0), Vector3(-36, 0, 0)]]),
		"LegBR_Hf": kf([[0, Vector3(-36, 0, 0)], [f("sleep_dur", 4.0), Vector3(-36, 0, 0)]]),
		"EarL": kf([[0, Vector3(0, 0, -20)], [f("sleep_dur", 4.0), Vector3(0, 0, -20)]]),
		"EarR": kf([[0, Vector3(0, 0, 20)], [f("sleep_dur", 4.0), Vector3(0, 0, 20)]]),
		"Tail1": kf([[0, Vector3(0, 0, 0)], [f("sleep_dur", 4.0), Vector3(0, 0, 0)]]),
		"Tail2": kf([[0, Vector3(0, 0, 0)], [f("sleep_dur", 4.0), Vector3(0, 0, 0)]]),
	}, {
		"Body": func(t): return Vector3(0, drop + 0.008 * sn(t, f("sleep_dur", 4.0)), 0.02),
	})
	_actions(out, drop)
	return out


func _actions(out: Dictionary, drop: float) -> void:
	var atk := st("attack", "bite")
	var dur := 0.85
	var rot := {}
	var pos := {}
	if atk == "butt":
		rot["Body"] = kf([[0, Vector3(-2, 0, 0)], [0.2, Vector3(4, 0, 0)], [0.38, Vector3(-14, 0, 0)], [0.55, Vector3(-8, 0, 0)], [dur, Vector3(-2, 0, 0)]])
		rot["Neck"] = kf([[0, Vector3(-4, 0, 0)], [0.2, Vector3(20, 0, 0)], [0.38, Vector3(-32, 0, 0)], [0.55, Vector3(-14, 0, 0)], [dur, Vector3(-4, 0, 0)]])
		rot["Head"] = kf([[0, Vector3(0, 0, 0)], [0.2, Vector3(14, 0, 0)], [0.38, Vector3(-26, 0, 0)], [0.5, Vector3(16, 0, 0)], [dur, Vector3(0, 0, 0)]])
		pos["Body"] = kf([[0, Vector3(0, 0, 0)], [0.2, Vector3(0, 0.02, 0.05)], [0.38, Vector3(0, -0.03, -0.12)], [dur, Vector3(0, 0, 0)]])
	elif atk == "charge":
		rot["Body"] = kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-10, 0, 0)], [0.45, Vector3(8, 0, 0)], [0.65, Vector3(4, 0, 0)], [dur, Vector3(0, 0, 0)]])
		rot["Neck"] = kf([[0, Vector3(-2, 0, 0)], [0.25, Vector3(-24, 0, 0)], [0.45, Vector3(22, 0, 0)], [0.65, Vector3(8, 0, 0)], [dur, Vector3(-2, 0, 0)]])
		rot["Head"] = kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-20, 0, 0)], [0.45, Vector3(28, 0, 0)], [dur, Vector3(0, 0, 0)]])
		pos["Body"] = kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(0, -0.03, 0.06)], [0.45, Vector3(0, 0.03, -0.24)], [0.65, Vector3(0, 0, -0.12)], [dur, Vector3(0, 0, 0)]])
	elif atk == "swipe":
		rot["Body"] = kf([[0, Vector3(0, 0, 0)], [0.22, Vector3(-4, 20, 4)], [0.42, Vector3(-2, -22, -6)], [dur, Vector3(0, 0, 0)]])
		rot["Neck"] = kf([[0, Vector3(-2, 0, 0)], [0.22, Vector3(6, -14, 0)], [0.42, Vector3(-4, 16, 0)], [dur, Vector3(-2, 0, 0)]])
		rot["Head"] = kf([[0, Vector3(0, 0, 0)], [0.22, Vector3(4, -18, 0)], [0.42, Vector3(0, 20, 0)], [dur, Vector3(0, 0, 0)]])
		rot["LegFL_Up"] = kf([[0, Vector3(0, 0, 0)], [0.22, Vector3(-58, 0, -18)], [0.42, Vector3(-40, 0, 10)], [dur, Vector3(0, 0, 0)]])
		rot["LegFL_Lo"] = kf([[0, Vector3(0, 0, 0)], [0.22, Vector3(38, 0, 0)], [0.42, Vector3(10, 0, 0)], [dur, Vector3(0, 0, 0)]])
		pos["Body"] = kf([[0, Vector3(0, 0, 0)], [0.22, Vector3(0, 0.02, -0.06)], [0.42, Vector3(0, 0, -0.02)], [dur, Vector3(0, 0, 0)]])
	else:
		rot["Body"] = kf([[0, Vector3(0, 0, 0)], [0.22, Vector3(-6, 0, 0)], [0.42, Vector3(4, 0, 0)], [dur, Vector3(0, 0, 0)]])
		rot["Neck"] = kf([[0, Vector3(-2, 0, 0)], [0.22, Vector3(16, 0, 0)], [0.42, Vector3(-30, 0, 0)], [0.6, Vector3(-6, 0, 0)], [dur, Vector3(-2, 0, 0)]])
		rot["Head"] = kf([[0, Vector3(0, 0, 0)], [0.22, Vector3(18, 0, 0)], [0.42, Vector3(-18, 0, 0)], [0.6, Vector3(10, 0, 0)], [dur, Vector3(0, 0, 0)]])
		pos["Body"] = kf([[0, Vector3(0, 0, 0)], [0.22, Vector3(0, 0.01, 0.04)], [0.42, Vector3(0, -0.01, -0.10)], [dur, Vector3(0, 0, 0)]])
	rot["EarL"] = kf([[0, Vector3(0, 0, -6)], [0.42, Vector3(26, 0, -18)], [dur, Vector3(0, 0, -6)]])
	rot["EarR"] = kf([[0, Vector3(0, 0, 6)], [0.42, Vector3(26, 0, 18)], [dur, Vector3(0, 0, 6)]])
	out["attack"] = make_anim(dur, false, 24, rot, pos)
	# take damage
	out["take_damage"] = make_anim(0.5, false, 16, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(5, 0, 9)], [0.3, Vector3(-3, 0, -4)], [0.5, Vector3(0, 0, 0)]]),
		"Neck": kf([[0, Vector3(-2, 0, 0)], [0.12, Vector3(14, 0, 0)], [0.3, Vector3(-8, 0, 0)], [0.5, Vector3(-2, 0, 0)]]),
		"Head": kf([[0, Vector3(2, 0, 0)], [0.12, Vector3(16, 18, 0)], [0.3, Vector3(-6, -8, 0)], [0.5, Vector3(2, 0, 0)]]),
		"EarL": kf([[0, Vector3(0, 0, -6)], [0.12, Vector3(30, 0, -24)], [0.5, Vector3(0, 0, -6)]]),
		"EarR": kf([[0, Vector3(0, 0, 6)], [0.12, Vector3(30, 0, 24)], [0.5, Vector3(0, 0, 6)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(16, 0, 0)], [0.35, Vector3(0, 0, 0)]]),
		"LegFL_Lo": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(-20, 0, 0)], [0.35, Vector3(0, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [0.14, Vector3(-12, 0, 0)], [0.36, Vector3(0, 0, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, -0.02, 0.07)], [0.5, Vector3(0, 0, 0)]]),
	})
	# death: collapse onto the side
	var body_roll := 84.0
	out["death"] = make_anim(1.6, false, 24, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(8, 0, 18)], [0.8, Vector3(4, 0, body_roll)], [1.6, Vector3(3, 0, body_roll + 4)]]),
		"Neck": kf([[0, Vector3(-2, 0, 0)], [0.4, Vector3(-24, 0, 10)], [1.0, Vector3(-16, -18, 22)], [1.6, Vector3(-14, -18, 24)]]),
		"Head": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-10, 10, 10)], [1.6, Vector3(-6, -24, 26)]]),
		"EarL": kf([[0, Vector3(0, 0, -6)], [0.4, Vector3(24, 0, -20)], [1.6, Vector3(10, 0, -26)]]),
		"EarR": kf([[0, Vector3(0, 0, 6)], [0.4, Vector3(24, 0, 20)], [1.6, Vector3(10, 0, 22)]]),
		"LegFL_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(26, 0, 0)], [1.6, Vector3(14, 0, 0)]]),
		"LegFR_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(8, 0, 0)], [1.6, Vector3(2, 0, 0)]]),
		"LegFL_Lo": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-36, 0, 0)], [1.6, Vector3(-20, 0, 0)]]),
		"LegFR_Lo": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(-14, 0, 0)], [1.6, Vector3(-6, 0, 0)]]),
		"LegBL_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(20, 0, 0)], [1.6, Vector3(10, 0, 0)]]),
		"LegBR_Up": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(4, 0, 0)], [1.6, Vector3(0, 0, 0)]]),
		"LegBL_Lo": kf([[0, Vector3(0, 0, 0)], [0.5, Vector3(22, 0, 0)], [1.6, Vector3(16, 0, 0)]]),
		"Tail1": kf([[0, Vector3(5, 0, 0)], [1.6, Vector3(0, 20, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.35, Vector3(0, drop * 0.3, 0.03)], [0.8, Vector3(0, drop, 0.04)], [1.6, Vector3(0, drop - 0.02, 0.04)]]),
	})
