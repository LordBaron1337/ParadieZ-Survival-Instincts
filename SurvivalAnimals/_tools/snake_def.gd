extends "res://SurvivalAnimals/_tools/animal_kit.gd"
## Data driven snake builder: a bone chain along the body, slither and strike animations.

var sp: Dictionary = {}
var BL := 1.0
var TH := 0.06
var segs := 9
var BY := 0.06


func f(key: String, def: float) -> float:
	return float(sp.get(key, def))


func define() -> void:
	cells = sp["cells"]
	BL = f("length", 1.0)
	TH = f("radius", 0.06)
	segs = int(f("segments", 9.0))
	BY = TH * 1.05
	bone("Root", "", Vector3(0, 0, 0))
	bone("Body", "Root", Vector3(0, BY, 0))
	# chain from the tail end (+Z) towards the head (-Z)
	for i in segs:
		var z := BL * 0.45 - BL * 0.9 * float(i) / float(segs - 1)
		var parent := "Body" if i == 0 else "Seg%02d" % (i - 1)
		bone("Seg%02d" % i, parent, Vector3(0, BY, z))
	bone("Head", "Seg%02d" % (segs - 1), Vector3(0, BY + TH * 0.2, -BL * 0.47))
	bone("Tail", "Seg00", Vector3(0, BY, BL * 0.50))


func geometry(b: Buf) -> void:
	# body tube split into one section per bone (rigid per section, smooth radius)
	var step := BL * 0.9 / float(segs - 1)
	for i in segs - 1:
		var z0 := BL * 0.45 - step * float(i)
		var z1 := z0 - step - BL * 0.02
		var t0 := float(i) / float(segs - 1)
		use(b, "coat" if (i / 2) % 2 == 0 or not cells.has("band") else "band", "Seg%02d" % i)
		var r0 := TH * (0.8 + 0.35 * sin(PI * clampf(t0, 0.0, 1.0)))
		var r1 := TH * (0.8 + 0.35 * sin(PI * clampf(t0 + 1.0 / segs, 0.0, 1.0)))
		tube(b, [Vector3(0, BY, z0), Vector3(0, BY, z1)], [r0, r1], 8, false, false)
	# head
	use(b, "head" if cells.has("head") else "coat", "Head")
	ell(b, Vector3(0, BY + TH * 0.15, -BL * 0.49), Vector3(TH * 1.15, TH * 0.85, TH * 1.6), 10, 6)
	use(b, "eye", "Head")
	for sx in [1.0, -1.0]:
		ell(b, Vector3(sx * TH * 0.9, BY + TH * 0.45, -BL * 0.5), Vector3(TH * 0.28, TH * 0.28, TH * 0.28), 6, 4)
	if cells.has("tongue"):
		use(b, "tongue", "Head")
		tube(b, [Vector3(0, BY + TH * 0.02, -BL * 0.53), Vector3(0, BY, -BL * 0.57)], [TH * 0.10, TH * 0.02], 5, false, true)
	# tail / rattle
	use(b, "coat", "Tail")
	tube(b, [Vector3(0, BY, BL * 0.44), Vector3(0, BY, BL * 0.49)], [TH * 0.7, TH * 0.35], 7, false, false)
	if cells.has("rattle"):
		use(b, "rattle", "Tail")
		for i in 4:
			var z := BL * 0.49 + float(i) * TH * 0.55
			ell(b, Vector3(0, BY, z), Vector3(TH * 0.4, TH * 0.4, TH * 0.32), 6, 4)


func _wave(t: float, dur: float, amp: float, base: float = 0.0, spread: float = 0.55) -> Dictionary:
	var rot := {}
	rot["Head"] = func(tt): return Vector3(-6.0 * sn(tt, dur, 0.1), amp * 0.35 * sn(tt, dur, 0.2), 0.0)
	for i in segs:
		var ph := 0.2 + spread * float(i) / float(segs)
		var a := amp * (0.35 + 0.65 * float(i) / float(segs))
		rot["Seg%02d" % i] = func(tt): return Vector3(0.0, a * sn(tt, dur, ph), base)
	return rot


func animations() -> Dictionary:
	var out := {}
	var rot := _wave(0.0, 3.0, 6.0, 0.0, 0.5)
	rot["Head"] = func(t): return Vector3(0.0, 10.0 * sn(t, 3.0, 0.2), 0.0)
	rot["Tail"] = func(t): return Vector3(0.0, 8.0 * sn(t, 3.0, 0.1), 0.0)
	out["idle"] = make_anim(3.0, true, 24, rot, {"Body": func(t): return Vector3(0, 0.004 * sn(t, 3.0), 0)})
	out["walk"] = make_anim(1.6, true, 24, _wave(0.0, 1.6, 14.0))
	out["run"] = make_anim(0.8, true, 20, _wave(0.0, 0.8, 24.0))
	out["flee"] = make_anim(0.62, true, 20, _wave(0.0, 0.62, 30.0))
	# eat: head rises and dips
	out["eat"] = make_anim(2.0, true, 20, {
		"Head": func(t): return Vector3(-18.0 * maxf(0.0, sn(t, 1.0)), 6.0 * sn(t, 2.0), 0.0),
		"Tail": func(t): return Vector3(0.0, 10.0 * sn(t, 2.0), 0.0),
	})
	# sleep: coiled
	rot = {}
	for i in segs:
		rot["Seg%02d" % i] = kf([[0, Vector3(0, 26.0, 0)], [4.0, Vector3(0, 26.0, 0)]])
	rot["Head"] = kf([[0, Vector3(-8, 30, 0)], [4.0, Vector3(-8, 30, 0)]])
	rot["Tail"] = kf([[0, Vector3(0, 20, 0)], [4.0, Vector3(0, 20, 0)]])
	out["sleep"] = make_anim(4.0, true, 8, rot, {"Body": func(t): return Vector3(0, 0.005 * sn(t, 4.0) - 0.01, 0)})
	# attack: rear back, then strike forward
	rot = {}
	for i in segs:
		var k := float(i) / float(segs)
		rot["Seg%02d" % i] = kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(-6.0 * k, 8.0 * k, 0)], [0.42, Vector3(4.0 * k, -6.0 * k, 0)], [0.75, Vector3(0, 0, 0)]])
	rot["Head"] = kf([[0, Vector3(-4, 0, 0)], [0.25, Vector3(26, 0, 0)], [0.42, Vector3(-26, 0, 0)], [0.75, Vector3(-4, 0, 0)]])
	rot["Tail"] = kf([[0, Vector3(0, 0, 0)], [0.42, Vector3(0, -16, 0)], [0.75, Vector3(0, 0, 0)]])
	out["attack"] = make_anim(0.75, false, 24, rot, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.25, Vector3(0, 0.04, 0.10)], [0.42, Vector3(0, -0.01, -0.22)], [0.6, Vector3(0, 0, -0.12)], [0.75, Vector3(0, 0, 0)]]),
	})
	# take damage
	rot = {}
	for i in segs:
		var k2 := float(i) / float(segs)
		rot["Seg%02d" % i] = kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(6.0 * k2, -10.0 * k2, 0)], [0.35, Vector3(0, 4.0 * k2, 0)], [0.5, Vector3(0, 0, 0)]])
	rot["Head"] = kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(-20, 20, 0)], [0.35, Vector3(6, -8, 0)], [0.5, Vector3(0, 0, 0)]])
	out["take_damage"] = make_anim(0.5, false, 16, rot, {"Body": kf([[0, Vector3(0, 0, 0)], [0.12, Vector3(0, 0.03, 0.06)], [0.5, Vector3(0, 0, 0)]])})
	# death: body relaxes and rolls
	rot = {}
	for i in segs:
		rot["Seg%02d" % i] = kf([[0, Vector3(0, 0, 0)], [0.6, Vector3(0, 12.0 * float(i) / float(segs), 0)], [1.2, Vector3(0, 16.0 * float(i) / float(segs), 0)]])
	rot["Head"] = kf([[0, Vector3(0, 0, 0)], [1.2, Vector3(-18, 0, 0)]])
	rot["Tail"] = kf([[0, Vector3(0, 0, 0)], [1.2, Vector3(0, -12, 0)]])
	out["death"] = make_anim(1.2, false, 20, rot, {
		"Body": kf([[0, Vector3(0, 0, 0)], [0.6, Vector3(0, -0.005, 0.04)], [1.2, Vector3(0, -0.012, 0.04)]]),
	})
	return out
