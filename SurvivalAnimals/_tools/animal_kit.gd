extends RefCounted
## Shared mesh, rig and animation helpers for the SurvivalAnimals generator.
## Animal scripts extend this file.

const COLS := 4
const ROWS := 4
const UVM := 0.09
const D2R := PI / 180.0

class Buf:
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var UV := PackedVector2Array()
	var BI := PackedInt32Array()
	var BW := PackedFloat32Array()
	var IDX := PackedInt32Array()
	var cell := 0
	var bone := 0

var D := 1.0                      # detail factor (1.0 = LOD0, 0.55 = LOD1)
var cells: Dictionary = {}        # material name -> atlas cell index
var bones: Dictionary = {}        # bone name -> global rest position
var bone_parent: Dictionary = {}  # bone name -> parent bone name
var bone_order: Array = []        # bone names in add order


# ---------------------------------------------------------------- bones
func bone(bname: String, parent: String, pos: Vector3) -> void:
	bones[bname] = pos
	bone_parent[bname] = parent
	bone_order.append(bname)


func use(b: Buf, cell_name: String, bone_name: String) -> void:
	b.cell = int(cells[cell_name])
	b.bone = bone_order.find(bone_name)


func make_skeleton() -> Skeleton3D:
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	for bname in bone_order:
		var idx := sk.get_bone_count()
		sk.add_bone(bname)
		var parent: String = bone_parent[bname]
		var gpos: Vector3 = bones[bname]
		var local := gpos
		if parent != "":
			sk.set_bone_parent(idx, sk.find_bone(parent))
			local = gpos - (bones[parent] as Vector3)
		sk.set_bone_rest(idx, Transform3D(Basis(), local))
	sk.reset_bone_poses()
	return sk


func make_skin(sk: Skeleton3D) -> Skin:
	var skin := Skin.new()
	for i in sk.get_bone_count():
		var bname := sk.get_bone_name(i)
		skin.add_bind(i, Transform3D(Basis(), -(bones[bname] as Vector3)))
	return skin


# ---------------------------------------------------------------- low level mesh
func _push(b: Buf, p: Vector3, n: Vector3, u: float, v: float) -> int:
	var i := b.V.size()
	b.V.append(p)
	b.N.append(n)
	var cs := 1.0 / COLS
	var rs := 1.0 / ROWS
	var cx := b.cell % COLS
	var cy := b.cell / COLS
	var lu := lerpf(UVM, 1.0 - UVM, fposmod(u, 1.0))
	var lv := lerpf(UVM, 1.0 - UVM, fposmod(v, 1.0))
	b.UV.append(Vector2((cx + lu) * cs, (cy + lv) * rs))
	b.BI.append(b.bone)
	b.BI.append(0)
	b.BI.append(0)
	b.BI.append(0)
	b.BW.append(1.0)
	b.BW.append(0.0)
	b.BW.append(0.0)
	b.BW.append(0.0)
	return i


func _tri(b: Buf, i0: int, i1: int, i2: int) -> void:
	var p0 := b.V[i0]
	var p1 := b.V[i1]
	var p2 := b.V[i2]
	var cr := (p1 - p0).cross(p2 - p0)
	var avg := b.N[i0] + b.N[i1] + b.N[i2]
	if cr.dot(avg) > 0.0:
		b.IDX.append(i0)
		b.IDX.append(i2)
		b.IDX.append(i1)
	else:
		b.IDX.append(i0)
		b.IDX.append(i1)
		b.IDX.append(i2)


func ell(b: Buf, c: Vector3, r: Vector3, seg: int = 12, rings: int = 8, basis: Basis = Basis.IDENTITY) -> void:
	seg = maxi(4, int(round(seg * D)))
	rings = maxi(3, int(round(rings * D)))
	var base := b.V.size()
	for i in rings + 1:
		var th := PI * float(i) / rings
		var st := sin(th)
		var ct := cos(th)
		for j in seg + 1:
			var lo := TAU * float(j) / seg
			var dir := Vector3(st * cos(lo), ct, st * sin(lo))
			var p := Vector3(dir.x * r.x, dir.y * r.y, dir.z * r.z)
			var n := Vector3(dir.x / r.x, dir.y / r.y, dir.z / r.z).normalized()
			_push(b, c + basis * p, (basis * n).normalized(), float(j) / seg, float(i) / rings)
	for i in rings:
		for j in seg:
			var a := base + i * (seg + 1) + j
			var c2 := a + 1
			var d := a + seg + 1
			var e := d + 1
			_tri(b, a, c2, d)
			_tri(b, c2, e, d)


func tube(b: Buf, pts: Array, radii: Array, sides: int = 8, cap_start: bool = true, cap_end: bool = true) -> void:
	sides = maxi(4, int(round(sides * D)))
	var n := pts.size()
	var frames: Array = []
	var prev_u := Vector3.ZERO
	for k in n:
		var t: Vector3
		if k == 0:
			t = (pts[1] as Vector3) - (pts[0] as Vector3)
		elif k == n - 1:
			t = (pts[n - 1] as Vector3) - (pts[n - 2] as Vector3)
		else:
			t = (pts[k + 1] as Vector3) - (pts[k - 1] as Vector3)
		t = t.normalized()
		var u: Vector3
		if k == 0:
			var hint := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
			u = t.cross(hint).normalized()
		else:
			u = prev_u - t * prev_u.dot(t)
			if u.length() < 0.001:
				var hint2 := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
				u = t.cross(hint2)
			u = u.normalized()
		prev_u = u
		frames.append([t, u, t.cross(u).normalized()])
	var base := b.V.size()
	for k in n:
		var fr: Array = frames[k]
		var ua: Vector3 = fr[1]
		var va: Vector3 = fr[2]
		var rad: float = radii[k]
		for j in sides + 1:
			var ang := TAU * float(j) / sides
			var dir := ua * cos(ang) + va * sin(ang)
			_push(b, (pts[k] as Vector3) + dir * rad, dir, float(j) / sides, float(k) / float(n - 1))
	for k in n - 1:
		for j in sides:
			var a := base + k * (sides + 1) + j
			var c2 := a + 1
			var d := a + sides + 1
			var e := d + 1
			_tri(b, a, c2, d)
			_tri(b, c2, e, d)
	if cap_start:
		_cap(b, pts[0], radii[0], frames[0], sides, true)
	if cap_end:
		_cap(b, pts[n - 1], radii[n - 1], frames[n - 1], sides, false)


func _cap(b: Buf, p: Vector3, rad: float, fr: Array, sides: int, start: bool) -> void:
	var t: Vector3 = fr[0]
	var ua: Vector3 = fr[1]
	var va: Vector3 = fr[2]
	var nrm := -t if start else t
	var ci := _push(b, p, nrm, 0.5, 0.5)
	var ring: Array = []
	for j in sides:
		var ang := TAU * float(j) / sides
		var dir := ua * cos(ang) + va * sin(ang)
		ring.append(_push(b, p + dir * rad, nrm, 0.5, 0.5))
	for j in sides:
		_tri(b, ci, ring[j], ring[(j + 1) % sides])


func box(b: Buf, c: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY) -> void:
	var h := size * 0.5
	var axes := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
	]
	for ax in axes:
		var nrm: Vector3 = ax[0]
		var tu: Vector3 = ax[1]
		var tv: Vector3 = ax[2]
		var q: Array = []
		for sy in [-1.0, 1.0]:
			for sx in [-1.0, 1.0]:
				var lp := Vector3(nrm.x * h.x, nrm.y * h.y, nrm.z * h.z)
				lp += tu * (sx * _ext(tu, h))
				lp += tv * (sy * _ext(tv, h))
				q.append(_push(b, c + basis * lp, basis * nrm, sx * 0.5 + 0.5, sy * 0.5 + 0.5))
		_tri(b, q[0], q[1], q[2])
		_tri(b, q[1], q[3], q[2])


func _ext(axis: Vector3, h: Vector3) -> float:
	return absf(axis.x) * h.x + absf(axis.y) * h.y + absf(axis.z) * h.z


func finish_mesh(b: Buf) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.V
	arr[Mesh.ARRAY_NORMAL] = b.N
	arr[Mesh.ARRAY_TEX_UV] = b.UV
	arr[Mesh.ARRAY_BONES] = b.BI
	arr[Mesh.ARRAY_WEIGHTS] = b.BW
	arr[Mesh.ARRAY_INDEX] = b.IDX
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# ---------------------------------------------------------------- animation helpers
func sn(t: float, dur: float, ph: float = 0.0, amp: float = 1.0) -> float:
	return amp * sin(TAU * (t / dur + ph))


func pulse(t: float, c: float, w: float) -> float:
	return exp(-pow((t - c) / w, 2.0))


func kf(keys: Array) -> Callable:
	return func(t: float) -> Vector3:
		if t <= float(keys[0][0]):
			return keys[0][1]
		var n := keys.size()
		if t >= float(keys[n - 1][0]):
			return keys[n - 1][1]
		for i in n - 1:
			var t0: float = keys[i][0]
			var t1: float = keys[i + 1][0]
			if t <= t1:
				var w := (t - t0) / maxf(t1 - t0, 0.0001)
				w = w * w * (3.0 - 2.0 * w)
				return (keys[i][1] as Vector3).lerp(keys[i + 1][1], w)
		return keys[n - 1][1]


func _p(bname: String) -> String:
	return "Rig/Skeleton3D:" + bname


func make_anim(dur: float, loop: bool, samples: int, rot: Dictionary, pos: Dictionary = {}) -> Animation:
	var anim := Animation.new()
	anim.length = dur
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for bname in rot:
		var fn: Callable = rot[bname]
		var tr := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(tr, NodePath(_p(bname)))
		for i in samples + 1:
			var tt := dur * float(i) / samples
			var e: Vector3 = fn.call(tt)
			var q := Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))
			anim.rotation_track_insert_key(tr, tt, q)
	for bname in pos:
		var fn2: Callable = pos[bname]
		var tr2 := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(tr2, NodePath(_p(bname)))
		# Skeleton bone position tracks are absolute local positions.
		var rest_local: Vector3 = bones[bname]
		var par: String = bone_parent[bname]
		if par != "":
			rest_local = (bones[bname] as Vector3) - (bones[par] as Vector3)
		for i in samples + 1:
			var tt2 := dur * float(i) / samples
			var v: Vector3 = fn2.call(tt2)
			anim.position_track_insert_key(tr2, tt2, rest_local + v)
	return anim


## Walk cycle on four legs (bound names LegF<L|R>_Up/Lo/Hf and LegB<L|R>_Up/Lo/Hf).
func walk_cycle(dur: float, amp: float, flex_f: float, flex_b: float, bob: float) -> Animation:
	var rot := {}
	for i in 2:
		var s := "L" if i == 0 else "R"
		var ph_f := 0.0 if i == 0 else 0.5
		var ph_b := 0.5 if i == 0 else 0.0
		rot["LegF%s_Up" % s] = func(t): return Vector3(sn(t, dur, ph_f, amp), 0, 0)
		rot["LegF%s_Lo" % s] = func(t): return Vector3(-flex_f * maxf(0.0, cos(TAU * (t / dur + ph_f))), 0, 0)
		rot["LegF%s_Hf" % s] = func(t): return Vector3(-flex_f * 0.45 * maxf(0.0, cos(TAU * (t / dur + ph_f))), 0, 0)
		rot["LegB%s_Up" % s] = func(t): return Vector3(sn(t, dur, ph_b, amp), 0, 0)
		rot["LegB%s_Lo" % s] = func(t): return Vector3(flex_b * maxf(0.0, cos(TAU * (t / dur + ph_b))), 0, 0)
		rot["LegB%s_Hf" % s] = func(t): return Vector3(-flex_b * 0.35 * maxf(0.0, cos(TAU * (t / dur + ph_b))), 0, 0)
	rot["Body"] = func(t): return Vector3(1.2 * sn(t, dur, 0.25), 0, 0.8 * sn(t, dur, 0.0))
	rot["Neck"] = func(t): return Vector3(-3.0 + 2.0 * sn(t, dur, 0.5), 0, 0)
	rot["Head"] = func(t): return Vector3(2.5 - 2.0 * sn(t, dur, 0.5), 0, 0)
	rot["Tail1"] = func(t): return Vector3(6.0, 0, 7.0 * sn(t, dur, 0.0))
	rot["Tail2"] = func(t): return Vector3(4.0, 0, 10.0 * sn(t, dur, 0.15))
	rot["EarL"] = func(t): return Vector3(0, 0, -8.0 + 3.0 * sn(t, dur * 0.5, 0.0))
	rot["EarR"] = func(t): return Vector3(0, 0, 8.0 + 3.0 * sn(t, dur * 0.5, 0.1))
	var pos := {}
	pos["Body"] = func(t): return Vector3(0, -0.006 + bob * cos(2.0 * TAU * t / dur), 0)
	return make_anim(dur, true, 16, rot, pos)


## Gallop / run cycle on four legs. power scales the stride, head_down lowers the neck.
func gallop_cycle(dur: float, power: float, head_down: float) -> Animation:
	var rot := {}
	for i in 2:
		var s := "L" if i == 0 else "R"
		var ph_f := 0.46 if i == 0 else 0.54
		var ph_b := 0.02 if i == 0 else 0.10
		rot["LegF%s_Up" % s] = func(t): return Vector3(sn(t, dur, ph_f, 36.0 * power) + 6.0 * power, 0, 0)
		rot["LegF%s_Lo" % s] = func(t): return Vector3(-10.0 - 52.0 * power * maxf(0.0, cos(TAU * (t / dur + ph_f))), 0, 0)
		rot["LegF%s_Hf" % s] = func(t): return Vector3(-18.0 * power * maxf(0.0, cos(TAU * (t / dur + ph_f))), 0, 0)
		rot["LegB%s_Up" % s] = func(t): return Vector3(sn(t, dur, ph_b, 38.0 * power) - 4.0, 0, 0)
		rot["LegB%s_Lo" % s] = func(t): return Vector3(8.0 + 46.0 * power * maxf(0.0, cos(TAU * (t / dur + ph_b))), 0, 0)
		rot["LegB%s_Hf" % s] = func(t): return Vector3(-14.0 * power * maxf(0.0, cos(TAU * (t / dur + ph_b))), 0, 0)
	rot["Body"] = func(t): return Vector3(-3.0 * power + sn(t, dur, 0.15, 5.0 * power), 0, 0)
	rot["Neck"] = func(t): return Vector3(-12.0 * power - head_down + 4.0 * sn(t, dur, 0.3), 0, 0)
	rot["Head"] = func(t): return Vector3(8.0 * power + 3.0 * sn(t, dur, 0.45), 0, 0)
	rot["Tail1"] = func(t): return Vector3(28.0 + 6.0 * power + sn(t, dur * 0.5, 0.0, 10.0), 0, 0)
	rot["Tail2"] = func(t): return Vector3(18.0 + sn(t, dur * 0.5, 0.2, 12.0), 0, 0)
	rot["EarL"] = func(t): return Vector3(20.0 + 5.0 * power, 0, -14.0)
	rot["EarR"] = func(t): return Vector3(20.0 + 5.0 * power, 0, 14.0)
	var pos := {}
	pos["Body"] = func(t): return Vector3(0, -0.03 * power + 0.05 * power * absf(sin(TAU * t / dur + 0.4)), 0)
	return make_anim(dur, true, 16, rot, pos)
