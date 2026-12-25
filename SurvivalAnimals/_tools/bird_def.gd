extends "res://SurvivalAnimals/_tools/animal_kit.gd"
## Data driven bird builder (perched rest pose with spread wings, folded by animation).
## Set `sp` before define(). Bones: Root, Body, Neck, Head, Tail1/2, WingL/R, WingTipL/R, LegL/R, FootL/R.

var sp: Dictionary = {}
var BL := 0.5          # body length
var BH := 0.24         # body height (depth)
var BY := 0.30         # body centre height
var HS := 0.10         # head size
var WL := 0.5          # wing length
var head_pos := Vector3.ZERO
var leg_len := 0.12
var tail_len := 0.2

const FOLD_Y := 78.0
const FOLD_Z := 15.0
const FOLD_TIP := 25.0


func f(key: String, def: float) -> float:
	return float(sp.get(key, def))


func st(key: String, def: String) -> String:
	return String(sp.get(key, def))


func define() -> void:
	cells = sp["cells"]
	BL = f("length", 0.5)
	BH = f("depth", 0.24)
	leg_len = f("leg", 0.12)
	HS = f("head", 0.10)
	WL = f("wing", 0.5)
	tail_len = f("tail_len", BL * 0.45)
	BY = leg_len + BH * 0.52
	var nl := f("neck", BH * 0.4)
	var neck_pos := Vector3(0, BY + BH * 0.30, -BL * 0.28)
	head_pos = neck_pos + Vector3(0, nl * 0.85, -nl * 0.55)
	bone("Root", "", Vector3(0, 0, 0))
	bone("Body", "Root", Vector3(0, BY, 0))
	bone("Neck", "Body", neck_pos)
	bone("Head", "Neck", head_pos)
	bone("Tail1", "Body", Vector3(0, BY + BH * 0.05, BL * 0.42))
	bone("Tail2", "Tail1", Vector3(0, BY + BH * 0.02, BL * 0.42 + tail_len * 0.5))
	var wx := BH * 0.42
	bone("WingL", "Body", Vector3(wx, BY + BH * 0.28, -BL * 0.12))
	bone("WingTipL", "WingL", Vector3(wx + WL * 0.5, BY + BH * 0.28, -BL * 0.12))
	bone("WingR", "Body", Vector3(-wx, BY + BH * 0.28, -BL * 0.12))
	bone("WingTipR", "WingR", Vector3(-wx - WL * 0.5, BY + BH * 0.28, -BL * 0.12))
	bone("LegL", "Body", Vector3(wx * 0.55, BY - BH * 0.50, 0.02))
	bone("FootL", "LegL", Vector3(wx * 0.55, leg_len * 0.30, 0.01))
	bone("LegR", "Body", Vector3(-wx * 0.55, BY - BH * 0.50, 0.02))
	bone("FootR", "LegR", Vector3(-wx * 0.55, leg_len * 0.30, 0.01))


func geometry(b: Buf) -> void:
	use(b, sp.get("back_cell", "back"), "Body")
	ell(b, Vector3(0, BY, 0), Vector3(BH * 0.45, BH * 0.50, BL * 0.50), 12, 8)
	use(b, sp.get("chest_cell", "chest"), "Body")
	ell(b, Vector3(0, BY - BH * 0.14, -BL * 0.20), Vector3(BH * 0.41, BH * 0.45, BL * 0.30), 12, 8)
	ell(b, Vector3(0, BY - BH * 0.24, BL * 0.18), Vector3(BH * 0.34, BH * 0.32, BL * 0.30), 10, 6)
	# neck and head
	use(b, sp.get("back_cell", "back"), "Neck")
	tube(b, [Vector3(0, BY + BH * 0.18, -BL * 0.22), head_pos + Vector3(0, -HS * 0.15, -HS * 0.1)],
		[maxf(BH * 0.36, HS * 0.85), HS * 0.75], 9, false, false)
	use(b, sp.get("head_cell", "head"), "Head")
	ell(b, head_pos + Vector3(0, HS * 0.05, -HS * 0.30), Vector3(HS * 0.95, HS * 0.92, HS * 1.05), 12, 8)
	# beak
	var beak := st("beak", "hooked")
	var bl := f("beak_len", HS * 1.35)
	var bw := HS * 0.32 * f("beak_w", 1.0)
	var b0 := head_pos + Vector3(0, HS * 0.0, -HS * 1.15)
	if beak == "hooked":
		use(b, sp.get("beak_cell", "beak"), "Head")
		tube(b, [b0, b0 + Vector3(0, -HS * 0.12, -bl * 0.55), b0 + Vector3(0, -HS * 0.48, -bl * 0.95)], [bw, bw * 0.75, bw * 0.22], 7, false, false)
		use(b, sp.get("beak_tip_cell", "beak_tip"), "Head")
		tube(b, [b0 + Vector3(0, -HS * 0.48, -bl * 0.95), b0 + Vector3(0, -HS * 0.85, -bl * 0.85)], [bw * 0.3, bw * 0.05], 6, false, true)
	elif beak == "straight":
		use(b, sp.get("beak_cell", "beak"), "Head")
		tube(b, [b0, b0 + Vector3(0, -HS * 0.10, -bl * 0.6), b0 + Vector3(0, -HS * 0.18, -bl)], [bw, bw * 0.65, bw * 0.18], 7, false, false)
		use(b, sp.get("beak_tip_cell", "beak_tip"), "Head")
		tube(b, [b0 + Vector3(0, -HS * 0.18, -bl), b0 + Vector3(0, -HS * 0.22, -bl * 1.1)], [bw * 0.2, bw * 0.05], 6, false, true)
	else:
		use(b, sp.get("beak_cell", "beak"), "Head")
		tube(b, [b0, b0 + Vector3(0, -HS * 0.12, -bl * 0.7)], [bw, bw * 0.35], 7, false, true)
	use(b, sp.get("beak_tip_cell", "beak_tip"), "Head")
	tube(b, [b0 + Vector3(0, -HS * 0.35, -HS * 0.35), b0 + Vector3(0, -HS * 0.42, -HS * 1.2)], [bw * 0.7, bw * 0.18], 6, false, true)
	# eye ring and eyes
	if cells.has("eye_ring"):
		use(b, "eye_ring", "Head")
		for sx in [1.0, -1.0]:
			ell(b, head_pos + Vector3(sx * HS * 0.62, HS * 0.18, -HS * 0.62), Vector3(HS * 0.30, HS * 0.30, HS * 0.18), 8, 5)
	use(b, sp.get("eye_cell", "eye"), "Head")
	for sx in [1.0, -1.0]:
		ell(b, head_pos + Vector3(sx * HS * 0.68, HS * 0.18, -HS * 0.70), Vector3(HS * 0.20, HS * 0.21, HS * 0.21), 8, 5)
	# tail fan
	use(b, sp.get("tail_cell", "tail_rufous"), "Tail1")
	ell(b, Vector3(0, BY + BH * 0.02, BL * 0.42 + tail_len * 0.18), Vector3(BH * 0.48, BH * 0.06, tail_len * 0.36), 10, 6)
	use(b, sp.get("tail_cell", "tail_rufous"), "Tail2")
	ell(b, Vector3(0, BY, BL * 0.42 + tail_len * 0.62), Vector3(BH * 0.62, BH * 0.05, tail_len * 0.42), 10, 6)
	if cells.has("tail_band"):
		use(b, "tail_band", "Tail2")
		ell(b, Vector3(0, BY - BH * 0.01, BL * 0.42 + tail_len * 0.92), Vector3(BH * 0.55, BH * 0.055, tail_len * 0.18), 10, 5)
	# wings and legs
	for side in [["L", 1.0], ["R", -1.0]]:
		var s: String = side[0]
		var sx: float = side[1]
		var wx := BH * 0.42
		use(b, sp.get("back_cell", "back"), "Wing" + s)
		ell(b, Vector3(sx * wx * 1.1, BY + BH * 0.28, -BL * 0.14), Vector3(BH * 0.30, BH * 0.18, BL * 0.22), 8, 5)
		use(b, sp.get("wing_cell", "wing"), "Wing" + s)
		ell(b, Vector3(sx * (wx + WL * 0.22), BY + BH * 0.24, -BL * 0.08), Vector3(WL * 0.30, BH * 0.10, BL * 0.34), 10, 6)
		use(b, sp.get("wing_cell", "wing"), "WingTip" + s)
		ell(b, Vector3(sx * (wx + WL * 0.72), BY + BH * 0.24, -BL * 0.06), Vector3(WL * 0.32, BH * 0.07, BL * 0.26), 10, 6)
		use(b, sp.get("wing_tip_cell", "wing_tip"), "WingTip" + s)
		for i in int(f("fingers", 4.0)):
			var ang := 0.30 + 0.22 * float(i)
			var dir := Vector3(sx * cos(ang), 0.0, sin(ang)).normalized()
			var fc := Vector3(sx * (wx + WL * 0.92), BY + BH * 0.24, -BL * 0.04) + dir * WL * 0.18
			var fb := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
			ell(b, fc, Vector3(WL * 0.17, BH * 0.035, BH * 0.09), 8, 5, fb)
		# legs
		use(b, sp.get("chest_cell", "chest"), "Leg" + s)
		ell(b, Vector3(sx * wx * 0.55, BY - BH * 0.44, 0.02), Vector3(BH * 0.20, leg_len * 0.55, BH * 0.24), 8, 5)
		var foot_y := leg_len * 0.30
		use(b, sp.get("leg_cell", "talon"), "Foot" + s)
		tube(b, [Vector3(sx * wx * 0.55, BY - BH * 0.44, 0.02), Vector3(sx * wx * 0.55, foot_y, 0.01)], [BH * 0.09, BH * 0.08], 6, false, false)
		var tb := Vector3(sx * wx * 0.55, foot_y * 0.6, 0.0)
		var toes := [[0.0, -BL * 0.12], [sx * BH * 0.16, -BL * 0.09], [-sx * BH * 0.14, -BL * 0.085], [0.0, BL * 0.09]]
		for td in toes:
			var dv := Vector3(td[0], 0.0, td[1])
			var tip := tb + dv * 0.3
			tube(b, [tb, tb + dv * 0.7 + Vector3(0, -0.004, 0), tip], [BH * 0.06, BH * 0.05, BH * 0.03], 5, false, false)
			use(b, sp.get("beak_tip_cell", "beak_tip"), "Foot" + s)
			tube(b, [tip, tip + dv * 0.3 + Vector3(0, -0.006, 0)], [BH * 0.03, 0.001], 5, false, true)
			use(b, sp.get("leg_cell", "talon"), "Foot" + s)


func _folded(rot: Dictionary, pos: Dictionary) -> void:
	rot["WingL"] = func(t): return Vector3(0.0, -FOLD_Y, -FOLD_Z)
	rot["WingTipL"] = func(t): return Vector3(0.0, -FOLD_TIP, 4.0)
	rot["WingR"] = func(t): return Vector3(0.0, FOLD_Y, FOLD_Z)
	rot["WingTipR"] = func(t): return Vector3(0.0, FOLD_TIP, -4.0)
	pos["WingL"] = func(t): return Vector3(0.022, 0.01, 0.0)
	pos["WingR"] = func(t): return Vector3(-0.022, 0.01, 0.0)


func animations() -> Dictionary:
	var out := {}
	var leg_tuck := f("leg_tuck", 68.0)
	var foot_tuck := f("foot_tuck", 35.0)
	var fly_dur := f("fly_dur", 0.52)
	var flap := f("flap", 40.0)
	var peck := f("peck", 42.0)
	var rot := {
		"Body": kf([[0, Vector3(0, 0, 0)], [3.0, Vector3(1.5, 0, 0)], [0.0, Vector3(0, 0, 0)]]),
		"Neck": func(t): return Vector3(2.0 * sn(t, 3.0), 0.0, 0.0),
		"Head": kf([[0, Vector3(0, -20, 0)], [0.7, Vector3(0, -20, 0)], [1.0, Vector3(-4, 16, 5)], [1.8, Vector3(-4, 16, 5)], [2.1, Vector3(2, -4, 0)], [3.0, Vector3(0, -20, 0)]]),
		"Tail1": func(t): return Vector3(4.0 + 2.0 * sn(t, 1.5), 0.0, 0.0),
		"Tail2": func(t): return Vector3(2.0, 6.0 * sn(t, 1.5, 0.1), 0.0),
		"LegL": kf([[0, Vector3(0, 0, 0)], [3.0, Vector3(0, 0, 0)]]),
		"LegR": kf([[0, Vector3(0, 0, 0)], [3.0, Vector3(0, 0, 0)]]),
		"FootL": kf([[0, Vector3(0, 0, 0)], [3.0, Vector3(0, 0, 0)]]),
		"FootR": kf([[0, Vector3(0, 0, 0)], [3.0, Vector3(0, 0, 0)]]),
	}
	var pos := {"Body": func(t): return Vector3(0, -0.002 + 0.004 * sn(t, 3.0), 0)}
	_folded(rot, pos)
	out["idle"] = make_anim(3.0, true, 24, rot, pos)
	out["fly"] = make_anim(fly_dur, true, 16, {
		"WingL": func(t): return Vector3(0.0, -6.0, 6.0 + flap * sn(t, fly_dur)),
		"WingTipL": func(t): return Vector3(0.0, -8.0, 2.0 + flap * 0.85 * sn(t, fly_dur, -0.10)),
		"WingR": func(t): return Vector3(0.0, 6.0, -6.0 - flap * sn(t, fly_dur)),
		"WingTipR": func(t): return Vector3(0.0, 8.0, -2.0 - flap * 0.85 * sn(t, fly_dur, -0.10)),
		"Body": func(t): return Vector3(-6.0 + 2.0 * sn(t, fly_dur, 0.25), 0.0, 0.0),
		"Neck": kf([[0, Vector3(-14, 0, 0)], [fly_dur, Vector3(-14, 0, 0)]]),
		"Head": kf([[0, Vector3(12, 0, 0)], [fly_dur, Vector3(12, 0, 0)]]),
		"Tail1": func(t): return Vector3(4.0 * sn(t, fly_dur, 0.5), 0.0, 0.0),
		"LegL": kf([[0, Vector3(leg_tuck, 0, 0)], [fly_dur, Vector3(leg_tuck, 0, 0)]]),
		"LegR": kf([[0, Vector3(leg_tuck, 0, 0)], [fly_dur, Vector3(leg_tuck, 0, 0)]]),
		"FootL": kf([[0, Vector3(foot_tuck, 0, 0)], [fly_dur, Vector3(foot_tuck, 0, 0)]]),
		"FootR": kf([[0, Vector3(foot_tuck, 0, 0)], [fly_dur, Vector3(foot_tuck, 0, 0)]]),
	}, {
		"Body": func(t): return Vector3(0, 0.02 * sn(t, fly_dur, 0.25), 0),
	})
	out["glide"] = make_anim(2.8, true, 24, {
		"WingL": func(t): return Vector3(0.0, 0.0, 8.0 + 2.0 * sn(t, 2.8)),
		"WingTipL": func(t): return Vector3(0.0, 0.0, 2.0 + 3.0 * sn(t, 2.8, -0.15)),
		"WingR": func(t): return Vector3(0.0, 0.0, -8.0 + 2.0 * sn(t, 2.8)),
		"WingTipR": func(t): return Vector3(0.0, 0.0, -2.0 + 3.0 * sn(t, 2.8, -0.15)),
		"Body": func(t): return Vector3(-4.0 + 1.5 * sn(t, 2.8, 0.2), 0.0, 5.0 * sn(t, 2.8)),
		"Neck": kf([[0, Vector3(-12, 0, 0)], [2.8, Vector3(-12, 0, 0)]]),
		"Head": kf([[0, Vector3(10, 0, 0)], [2.8, Vector3(10, 0, 0)]]),
		"Tail1": func(t): return Vector3(0.0, 4.0 * sn(t, 2.8, 0.1), 0.0),
		"LegL": kf([[0, Vector3(leg_tuck, 0, 0)], [2.8, Vector3(leg_tuck, 0, 0)]]),
		"LegR": kf([[0, Vector3(leg_tuck, 0, 0)], [2.8, Vector3(leg_tuck, 0, 0)]]),
		"FootL": kf([[0, Vector3(foot_tuck, 0, 0)], [2.8, Vector3(foot_tuck, 0, 0)]]),
		"FootR": kf([[0, Vector3(foot_tuck, 0, 0)], [2.8, Vector3(foot_tuck, 0, 0)]]),
	})
	# eat: pecking
	rot = {
		"Body": func(t): return Vector3(-6.0, 0.0, 0.0),
		"Neck": func(t): return Vector3(-16.0 - peck * maxf(0.0, sin(2.0 * TAU * t / 1.5)), 0.0, 0.0),
		"Head": func(t): return Vector3(-6.0 - peck * 0.85 * maxf(0.0, sin(2.0 * TAU * t / 1.5)), 0.0, 0.0),
		"Tail1": func(t): return Vector3(12.0 * maxf(0.0, sin(2.0 * TAU * t / 1.5)), 0.0, 0.0),
		"Tail2": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
		"LegL": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
		"LegR": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
		"FootL": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
		"FootR": kf([[0, Vector3(0, 0, 0)], [1.5, Vector3(0, 0, 0)]]),
	}
	pos = {"Body": func(t): return Vector3(0, -0.008 * maxf(0.0, sin(2.0 * TAU * t / 1.5)), 0)}
	_folded(rot, pos)
	out["eat"] = make_anim(1.5, true, 24, rot, pos)
	# sleep: head tucked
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
	_folded(rot, pos)
	out["sleep"] = make_anim(4.0, true, 8, rot, pos)
	# attack: dive strike
	out["attack"] = make_anim(0.9, false, 24, {
		"WingL": kf([[0, Vector3(0, -6, 34)], [0.25, Vector3(0, -30, 22)], [0.5, Vector3(0, -40, -4)], [0.72, Vector3(0, -6, 26)], [0.9, Vector3(0, -6, 22)]]),
		"WingTipL": kf([[0, Vector3(0, -8, 28)], [0.5, Vector3(0, -25, -12)], [0.75, Vector3(0, -8, 18)], [0.9, Vector3(0, -8, 14)]]),
		"WingR": kf([[0, Vector3(0, 6, -34)], [0.25, Vector3(0, 30, -22)], [0.5, Vector3(0, 40, 4)], [0.72, Vector3(0, 6, -26)], [0.9, Vector3(0, 6, -22)]]),
		"WingTipR": kf([[0, Vector3(0, 8, -28)], [0.5, Vector3(0, 25, 12)], [0.75, Vector3(0, 8, -18)], [0.9, Vector3(0, 8, -14)]]),
		"Body": kf([[0, Vector3(-6, 0, 0)], [0.3, Vector3(-26, 0, 0)], [0.55, Vector3(-40, 0, 0)], [0.72, Vector3(-10, 0, 0)], [0.9, Vector3(-4, 0, 0)]]),
		"Neck": kf([[0, Vector3(-14, 0, 0)], [0.3, Vector3(-26, 0, 0)], [0.55, Vector3(-34, 0, 0)], [0.72, Vector3(-8, 0, 0)], [0.9, Vector3(-14, 0, 0)]]),
		"Head": kf([[0, Vector3(12, 0, 0)], [0.3, Vector3(20, 0, 0)], [0.55, Vector3(26, 0, 0)], [0.72, Vector3(4, 0, 0)], [0.9, Vector3(12, 0, 0)]]),
		"Tail1": kf([[0, Vector3(0, 0, 0)], [0.55, Vector3(22, 0, 0)], [0.9, Vector3(0, 0, 0)]]),
		"LegL": kf([[0, Vector3(leg_tuck, 0, 0)], [0.35, Vector3(20, 0, 0)], [0.5, Vector3(-74, 0, 0)], [0.66, Vector3(-78, 0, 0)], [0.8, Vector3(20, 0, 0)], [0.9, Vector3(leg_tuck, 0, 0)]]),
		"LegR": kf([[0, Vector3(leg_tuck, 0, 0)], [0.35, Vector3(20, 0, 0)], [0.5, Vector3(-74, 0, 0)], [0.66, Vector3(-78, 0, 0)], [0.8, Vector3(20, 0, 0)], [0.9, Vector3(leg_tuck, 0, 0)]]),
		"FootL": kf([[0, Vector3(foot_tuck, 0, 0)], [0.5, Vector3(-30, 0, 0)], [0.7, Vector3(-20, 0, 0)], [0.9, Vector3(foot_tuck, 0, 0)]]),
		"FootR": kf([[0, Vector3(foot_tuck, 0, 0)], [0.5, Vector3(-30, 0, 0)], [0.7, Vector3(-20, 0, 0)], [0.9, Vector3(foot_tuck, 0, 0)]]),
	}, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.3, Vector3(0, 0.10, -0.05)], [0.55, Vector3(0, 0.02, -0.12)], [0.72, Vector3(0, 0.12, -0.03)], [0.9, Vector3(0, 0.10, 0)]]),
	})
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
	return out
