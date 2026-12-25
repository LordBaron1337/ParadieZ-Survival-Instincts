"""Generate fitted armor shell meshes and armor item scenes for SurvivalCharacter.

The shells are lofted from cross-sections measured on the rigged character mesh
(SurvivalCharacter/_tools body dump, character space: +X = character left, +Y = up,
+Z = front, metres). Every mesh is authored around the origin of the bone it is
attached to. Item scenes then mount each part on its own bone, so plates follow
the limb in every animation.

Outputs (inside SurvivalCharacter/ only):
  Meshes/<item>_<part>.obj            fitted mesh per armor part
  Textures/armor_<kind>_{albedo,normal,orm}.png   tileable PBR detail textures
  Materials/armor_<kind>.tres         PBR materials for steel, dark steel and leather
  Clothing/<item>.tscn                armor item scenes (per-part bone metadata)
  Icons/icon_<new item>.png           icons for the four new armor items

Run from the project root, AFTER generate_placeholder_assets.py:
  python SurvivalCharacter/_tools/generate_armor_pieces.py
"""
import math
import os
import sys

import numpy as np
from PIL import Image

ROOT = "SurvivalCharacter"
TEX = ROOT + "/Textures"
MESH = ROOT + "/Meshes"
MAT = ROOT + "/Materials"
sys.path.insert(0, os.path.join(ROOT, "_tools"))
import generate_placeholder_assets as G  # noqa: E402

U = np.array([1.0, 0.0, 0.0])   # character left
V = np.array([0.0, 0.0, 1.0])   # character front
Y = np.array([0.0, 1.0, 0.0])

# Body landmarks from the rig dump (character space, metres).
B = {
    "Hips": (0.0, 0.9916, 0.0593),
    "Spine02": (0.0, 1.1195, 0.0540),
    "Spine01": (0.0, 1.2473, 0.0486),
    "Spine": (0.0, 1.3791, 0.0431),
    "Head": (0.0, 1.5508, 0.0360),
    "LeftArm": (0.2136, 1.3971, 0.0321),
    "LeftForeArm": (0.3340, 1.1796, 0.0183),
    "LeftHand": (0.4971, 0.9699, 0.0770),
    "RightArm": (-0.2213, 1.4009, 0.0306),
    "RightForeArm": (-0.3534, 1.1718, 0.0167),
    "RightHand": (-0.5087, 0.9582, 0.0840),
    "LeftUpLeg": (0.1013, 0.8980, 0.0593),
    "LeftLeg": (0.1476, 0.5233, 0.1287),
    "LeftFoot": (0.1709, 0.1505, 0.0586),
    "RightUpLeg": (-0.1037, 0.8988, 0.0593),
    "RightLeg": (-0.1514, 0.5272, 0.1287),
    "RightFoot": (-0.1825, 0.1505, 0.0586),
}

STEEL = "armor_steel"
STEEL_D = "armor_steel_dark"
LEATHER = "armor_leather"


def normalize(v):
    v = np.asarray(v, dtype=float)
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


# ------------------------------------------------------------------ geometry
def arc_pts(c, u, v, ru, rv, a0, a1, n, endpoint=True):
    """Points on an ellipse: c + ru*cos(a)*u + rv*sin(a)*v, angles in degrees."""
    ang = np.radians(np.linspace(a0, a1, n, endpoint=endpoint))
    c = np.asarray(c, dtype=float)
    return c[None, :] + np.outer(ru * np.cos(ang), u) + np.outer(rv * np.sin(ang), v)


def loop_uv(rings, loop_closed=True, cap_start=False, cap_end=False):
    """Loft rings (list of (N,3)) into (V, F, UV). UVs are in metres."""
    rings = [np.asarray(r, dtype=float) for r in rings]
    R = len(rings)
    N = len(rings[0])
    V = np.vstack(rings)
    UV = np.zeros((len(V), 2))
    # u = mean arc length along the rings, v = distance along the loft.
    ucum = np.zeros(N)
    for i in range(R):
        d = np.linalg.norm(np.roll(rings[i], -1, axis=0) - rings[i], axis=1)
        ucum += d
    ucum /= R
    us = np.concatenate([[0.0], np.cumsum(ucum)[:-1]])
    vcum = np.zeros(R)
    for i in range(1, R):
        vcum[i] = vcum[i - 1] + np.linalg.norm(rings[i].mean(axis=0) - rings[i - 1].mean(axis=0))
    for i in range(R):
        for j in range(N):
            UV[i * N + j] = (us[j], vcum[i])
    F = []
    jn = N if loop_closed else N - 1
    for i in range(R - 1):
        for j in range(jn):
            j2 = (j + 1) % N
            a = i * N + j
            b = i * N + j2
            c = (i + 1) * N + j
            d = (i + 1) * N + j2
            F.append((a, b, c))
            F.append((b, d, c))
    if cap_start or cap_end:
        V = np.vstack([V, rings[0].mean(axis=0)[None, :], rings[-1].mean(axis=0)[None, :]])
        UV = np.vstack([UV, [[0.0, 0.0]], [[0.0, vcum[-1]]]])
        cs, ce = R * N, R * N + 1
        for j in range(jn):
            j2 = (j + 1) % N
            if cap_start:
                F.append((cs, j2, j))
            if cap_end:
                F.append((ce, (R - 1) * N + j, (R - 1) * N + j2))
    return V, F, UV


def shell_y(profile, a0, a1, thick, n=12):
    """Open curved plate around the Y axis. profile: (y, cx, cz, rx, rz)."""
    rings = []
    for (y, cx, cz, rx, rz) in profile:
        c = (cx, y, cz)
        outer = arc_pts(c, U, V, rx, rz, a0, a1, n)
        inner = arc_pts(c, U, V, max(rx - thick, 0.002), max(rz - thick, 0.002), a0, a1, n)[::-1]
        rings.append(np.vstack([outer, inner]))
    rings.append(rings[0])
    return loop_uv(rings, loop_closed=True)


def tube_y(profile, thick, n=28):
    """Closed tube shell around the Y axis. profile: (y, cx, cz, rx, rz)."""
    rings = []
    for (y, cx, cz, rx, rz) in profile:
        c = (cx, y, cz)
        outer = arc_pts(c, U, V, rx, rz, 0, 360, n, endpoint=False)
        inner = arc_pts(c, U, V, max(rx - thick, 0.002), max(rz - thick, 0.002), 0, 360, n, endpoint=False)[::-1]
        rings.append(np.vstack([outer, inner]))
    rings.append(rings[0])
    return loop_uv(rings, loop_closed=True)


def band_y(y, cx, cz, rx, rz, half_h, thick, n=28):
    """Closed strap ring around the Y axis."""
    rings = []
    for yy, dr in ((y - half_h, -thick), (y - half_h, 0.0), (y + half_h, 0.0), (y + half_h, -thick), (y - half_h, -thick)):
        rings.append(arc_pts((cx, yy, cz), U, V, rx + dr, rz + dr, 0, 360, n, endpoint=False))
    return loop_uv(rings, loop_closed=True)


def dome_y(y0, h, cx, cz, rx, rz, thick, n=32, steps=8, power=2.0):
    """Closed dome shell (helmet)."""
    rings = []
    for i in range(steps + 1):
        t = i / steps
        s = max((1.0 - t ** power) ** 0.5, 0.025)
        rings.append(arc_pts((cx, y0 + h * t, cz), U, V, rx * s, rz * s, 0, 360, n, endpoint=False))
    for i in range(steps, -1, -1):
        t = (i / steps) * 0.96
        s = max((1.0 - t ** power) ** 0.5, 0.03)
        rings.append(arc_pts((cx, y0 + (h - thick) * t, cz), U, V, max(rx * s - thick, 0.003), max(rz * s - thick, 0.003), 0, 360, n, endpoint=False)[::-1])
    rings.append(rings[0])
    return loop_uv(rings, loop_closed=True)


def shell_axis(profile, u, v, w, a0, a1, thick, n=14):
    """Curved plate around an arbitrary axis. profile: (t, center, ru, rv)."""
    rings = []
    for (t, c, ru, rv) in profile:
        cc = np.asarray(c, dtype=float) + w * t
        outer = arc_pts(cc, u, v, ru, rv, a0, a1, n)
        inner = arc_pts(cc, u, v, max(ru - thick, 0.002), max(rv - thick, 0.002), a0, a1, n)[::-1]
        rings.append(np.vstack([outer, inner]))
    rings.append(rings[0])
    return loop_uv(rings, loop_closed=True)


def tube_axis(profile, u, v, w, thick, n=28):
    rings = []
    for (t, c, ru, rv) in profile:
        cc = np.asarray(c, dtype=float) + w * t
        outer = arc_pts(cc, u, v, ru, rv, 0, 360, n, endpoint=False)
        inner = arc_pts(cc, u, v, max(ru - thick, 0.002), max(rv - thick, 0.002), 0, 360, n, endpoint=False)[::-1]
        rings.append(np.vstack([outer, inner]))
    rings.append(rings[0])
    return loop_uv(rings, loop_closed=True)


def band_axis(c, u, v, w, ru, rv, half_len, thick, n=24):
    c = np.asarray(c, dtype=float)
    rings = []
    for t, dr in ((-half_len, -thick), (-half_len, 0.0), (half_len, 0.0), (half_len, -thick), (-half_len, -thick)):
        rings.append(arc_pts(c + w * t, u, v, ru + dr, rv + dr, 0, 360, n, endpoint=False))
    return loop_uv(rings, loop_closed=True)


def strap_path(points, side, half_w, half_t):
    """Rectangular strap along a polyline."""
    pts = [np.asarray(p, dtype=float) for p in points]
    side = normalize(side)
    rings = []
    for i, p in enumerate(pts):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        t = normalize(b - a)
        nrm = normalize(np.cross(side, t))
        rings.append(np.array([p + side * half_w + nrm * half_t, p - side * half_w + nrm * half_t,
                               p - side * half_w - nrm * half_t, p + side * half_w - nrm * half_t]))
    return loop_uv(rings, loop_closed=True, cap_start=True, cap_end=True)


def oriented(pieces):
    """Fix winding and compute normals. Each piece: (V, F, UV) -> (V, N, F, UV)."""
    out = []
    for V, F, UV in pieces:
        V = np.asarray(V, dtype=float)
        F = [tuple(f) for f in F]
        centroid = V.mean(axis=0)
        # Outward test: the shell centroid is inside, so normals point away from it.
        score = 0.0
        for (a, b, c) in F:
            n = np.cross(V[b] - V[a], V[c] - V[a])
            score += float(np.dot(n, (V[a] + V[b] + V[c]) / 3.0 - centroid))
        if score < 0.0:
            F = [(a, c, b) for (a, b, c) in F]
        N = np.zeros_like(V)
        for (a, b, c) in F:
            n = np.cross(V[b] - V[a], V[c] - V[a])
            N[a] += n
            N[b] += n
            N[c] += n
        ln = np.linalg.norm(N, axis=1, keepdims=True)
        ln[ln < 1e-12] = 1.0
        N = N / ln
        out.append((V, N, F, UV))
    return out


def mirror_x(pieces):
    return [(np.column_stack([-V[:, 0], V[:, 1], V[:, 2]]), F, UV) for (V, F, UV) in pieces]


def bake(pieces, origin):
    o = np.asarray(origin, dtype=float)
    return [(V - o, F, UV) for (V, F, UV) in pieces]


# ------------------------------------------------------------------ item builders
# Each builder returns a list of parts: {"name", "bone", "material", "pieces": [(V,F,UV)]}.

def part(name, bone, material, pieces):
    return {"name": name, "bone": bone, "material": material, "pieces": pieces}


def _pair(left_parts, right_parts, left_bone, right_bone):
    """Bake left parts around left_bone, mirror right parts around right_bone."""
    out = []
    for p in left_parts:
        out.append(part("L_" + p["name"], left_bone, p["material"], bake(p["pieces"], B[left_bone])))
    for p in right_parts:
        out.append(part("R_" + p["name"], right_bone, p["material"], bake(mirror_x(p["pieces"]), B[right_bone])))
    return out


def build_helmet():
    # Open-face helmet: round dome above the eyebrows, leather rim band and a
    # flared steel neck guard at the back and sides. The face stays free.
    y0, h, cz, rx, rz = 1.728, 0.140, 0.082, 0.129, 0.151
    dome = dome_y(y0, h, 0.0, cz, rx, rz, 0.012, power=2.0, steps=8)
    rim = band_y(y0 + 0.004, 0.0, cz, rx + 0.006, rz + 0.006, 0.016, 0.012)
    neck = shell_y([(1.736, 0.0, cz, rx + 0.006, rz + 0.006),
                    (1.700, 0.0, cz - 0.003, rx + 0.015, rz + 0.015),
                    (1.650, 0.0, cz - 0.008, rx + 0.024, rz + 0.026),
                    (1.605, 0.0, cz - 0.012, rx + 0.028, rz + 0.032)],
                   188, 352, 0.010, n=16)
    crest_pts = []
    for deg in range(45, 136, 15):
        a = math.radians(deg)
        crest_pts.append((0.0, y0 + (h + 0.010) * math.sin(a), cz + (rz + 0.010) * math.cos(a)))
    crest = strap_path(crest_pts, U, 0.015, 0.006)
    brow = band_y(y0 - 0.002, 0.0, cz, rx + 0.010, rz + 0.010, 0.011, 0.010)
    return [
        part("Shell", "Head", STEEL, bake([dome, crest, neck], B["Head"])),
        part("RimBand", "Head", LEATHER, bake([rim], B["Head"])),
        part("Brow", "Head", STEEL_D, bake([brow], B["Head"])),
    ]


def build_armor_vest():
    # Front and back plates separately: the jacket front reaches z = 0.25 at the
    # chest while the back stays near z = -0.12 (the built-in pack sits behind it).
    front_prof = [(1.070, 0.0, 0.030, 0.212, 0.226),
                  (1.150, 0.0, 0.030, 0.222, 0.224),
                  (1.250, 0.0, 0.030, 0.228, 0.223),
                  (1.350, 0.0, 0.028, 0.226, 0.206),
                  (1.420, 0.0, 0.026, 0.206, 0.184),
                  (1.462, 0.0, 0.030, 0.150, 0.152)]
    back_prof = [(1.070, 0.0, 0.022, 0.205, 0.156),
                 (1.150, 0.0, 0.022, 0.216, 0.162),
                 (1.250, 0.0, 0.022, 0.222, 0.166),
                 (1.350, 0.0, 0.020, 0.220, 0.160),
                 (1.420, 0.0, 0.020, 0.196, 0.146),
                 (1.462, 0.0, 0.024, 0.142, 0.124)]
    front = shell_y(front_prof, 90 - 52, 90 + 52, 0.012, n=12)
    back = shell_y(back_prof, -90 - 52, -90 + 52, 0.012, n=12)
    # Raised sternum strip.
    strip_prof = [(y, cx, cz, rx + 0.014, rz + 0.014) for (y, cx, cz, rx, rz) in front_prof]
    strip = shell_y(strip_prof, 90 - 7, 90 + 7, 0.011, n=4)
    # Chest straps.
    s1 = shell_y([(1.150, 0, 0.030, 0.231, 0.234), (1.184, 0, 0.030, 0.232, 0.233)], 90 - 53, 90 + 53, 0.010, n=12)
    s2 = shell_y([(1.310, 0, 0.028, 0.237, 0.221), (1.344, 0, 0.028, 0.237, 0.217)], 90 - 53, 90 + 53, 0.010, n=12)
    # Shoulder straps over the trapezius.
    sh_l = strap_path([(0.100, 1.425, 0.212), (0.100, 1.472, 0.140), (0.100, 1.499, 0.040),
                       (0.100, 1.486, -0.040), (0.100, 1.440, -0.100), (0.100, 1.390, -0.140)], U, 0.030, 0.009)
    sh_r = strap_path([(-0.100, 1.425, 0.212), (-0.100, 1.472, 0.140), (-0.100, 1.499, 0.040),
                       (-0.100, 1.486, -0.040), (-0.100, 1.440, -0.100), (-0.100, 1.390, -0.140)], U, 0.030, 0.009)
    return [
        part("ChestPlate", "Spine01", STEEL, bake([front], B["Spine01"])),
        part("BackPlate", "Spine01", STEEL, bake([back], B["Spine01"])),
        part("SternumStrip", "Spine01", STEEL_D, bake([strip], B["Spine01"])),
        part("ChestStraps", "Spine01", LEATHER, bake([s1, s2], B["Spine01"])),
        part("ShoulderStraps", "Spine01", LEATHER, bake([sh_l, sh_r], B["Spine01"])),
    ]


def _arm_frame(side):
    sh = np.array([0.214 if side > 0 else -0.2213, 1.398, 0.0315])
    elbow = np.array([0.334 if side > 0 else -0.3534, 1.180, 0.0183])
    w = normalize(elbow - sh)
    out_hint = np.array([side * 1.0, 0.9, 0.0])
    u = normalize(out_hint - w * np.dot(out_hint, w))
    v = normalize(np.cross(w, u))
    return sh, elbow, w, u, v


def build_shoulder():
    sh, elbow, w, u, v = _arm_frame(1)
    prof = [(-0.080, sh, 0.060, 0.070),
            (-0.050, sh, 0.096, 0.094),
            (-0.010, sh, 0.118, 0.108),
            (0.040, sh, 0.116, 0.104),
            (0.095, sh, 0.104, 0.094),
            (0.150, sh, 0.092, 0.084),
            (0.190, sh, 0.082, 0.076)]
    cap = shell_axis(prof, u, v, w, -108, 108, 0.012, n=14)
    band = band_axis(sh + w * 0.160, u, v, w, 0.100, 0.090, 0.018, 0.010)
    # Raised central ridge along the cap.
    ridge = shell_axis([(t, c, ru + 0.009, rv + 0.012) for (t, c, ru, rv) in prof[1:6]], u, v, w, -11, 11, 0.011, n=4)
    left = [part("Plate", "LeftArm", STEEL, [cap, ridge]), part("Strap", "LeftArm", LEATHER, [band])]
    right = [part("Plate", "RightArm", STEEL, [cap, ridge]), part("Strap", "RightArm", LEATHER, [band])]
    return _pair(left, right, "LeftArm", "RightArm")


def build_forearm():
    elbow = np.array(B["LeftForeArm"])
    wrist = np.array(B["LeftHand"])
    w = normalize(wrist - elbow)
    out_hint = np.array([1.0, 0.7, 0.0])
    u = normalize(out_hint - w * np.dot(out_hint, w))
    v = normalize(np.cross(w, u))
    prof = [(0.050, elbow, 0.086, 0.080),
            (0.100, elbow, 0.080, 0.074),
            (0.170, elbow, 0.071, 0.066),
            (0.235, elbow, 0.062, 0.058)]
    guard = shell_axis(prof, u, v, w, -150, 150, 0.010, n=18)
    ridge = shell_axis([(t, c, ru + 0.008, rv + 0.010) for (t, c, ru, rv) in prof], u, v, w, -10, 10, 0.010, n=4)
    b1 = band_axis(elbow + w * 0.085, u, v, w, 0.092, 0.084, 0.016, 0.009)
    b2 = band_axis(elbow + w * 0.200, u, v, w, 0.076, 0.070, 0.016, 0.009)
    left = [part("Guard", "LeftForeArm", STEEL, [guard, ridge]), part("Straps", "LeftForeArm", LEATHER, [b1, b2])]
    right = [part("Guard", "RightForeArm", STEEL, [guard, ridge]), part("Straps", "RightForeArm", LEATHER, [b1, b2])]
    return _pair(left, right, "LeftForeArm", "RightForeArm")


def build_gloves():
    wrist = np.array(B["LeftHand"])
    w = normalize(np.array([0.56, 0.86, 0.09]) - wrist)
    out_hint = np.array([1.0, 0.6, 0.0])
    u = normalize(out_hint - w * np.dot(out_hint, w))
    v = normalize(np.cross(w, u))
    cuff = band_axis(wrist - w * 0.005, u, v, w, 0.063, 0.065, 0.032, 0.009)
    prof = [(0.008, wrist, 0.065, 0.052),
            (0.035, wrist, 0.072, 0.057),
            (0.070, wrist, 0.070, 0.055),
            (0.088, wrist, 0.062, 0.048)]
    plate = shell_axis(prof, u, v, w, -62, 62, 0.009, n=12)
    left = [part("Cuff", "LeftHand", LEATHER, [cuff]), part("KnucklePlate", "LeftHand", STEEL_D, [plate])]
    right = [part("Cuff", "RightHand", LEATHER, [cuff]), part("KnucklePlate", "RightHand", STEEL_D, [plate])]
    return _pair(left, right, "LeftHand", "RightHand")


THIGH_PROF = [(0.835, 0.110, 0.100, 0.104, 0.136),
              (0.780, 0.114, 0.103, 0.112, 0.130),
              (0.690, 0.120, 0.105, 0.114, 0.128),
              (0.630, 0.126, 0.104, 0.112, 0.123),
              (0.575, 0.128, 0.100, 0.104, 0.120)]
SHIN_PROF = [(0.475, 0.143, 0.078, 0.094, 0.114),
             (0.400, 0.150, 0.060, 0.096, 0.104),
             (0.320, 0.154, 0.050, 0.092, 0.100),
             (0.250, 0.158, 0.048, 0.090, 0.100),
             (0.200, 0.162, 0.046, 0.086, 0.096)]


def build_leg_armor():
    thigh = shell_y(THIGH_PROF, 90 - 100, 90 + 100, 0.012, n=14)
    thigh_ridge = shell_y([(y, cx, cz, rx + 0.009, rz + 0.012) for (y, cx, cz, rx, rz) in THIGH_PROF[1:4]], 90 - 12, 90 + 12, 0.010, n=4)
    shin = shell_y(SHIN_PROF, 90 - 95, 90 + 95, 0.011, n=14)
    shin_ridge = shell_y([(y, cx, cz, rx + 0.008, rz + 0.010) for (y, cx, cz, rx, rz) in SHIN_PROF[0:4]], 90 - 10, 90 + 10, 0.010, n=4)
    t1 = band_y(0.795, 0.114, 0.103, 0.122, 0.140, 0.016, 0.009)
    t2 = band_y(0.640, 0.125, 0.104, 0.118, 0.130, 0.016, 0.009)
    s1 = band_y(0.420, 0.148, 0.066, 0.100, 0.112, 0.016, 0.009)
    s2 = band_y(0.270, 0.158, 0.049, 0.094, 0.104, 0.016, 0.009)
    # Per-leg parts: plates follow the thigh (UpLeg) and the shin (Leg).
    out = []
    thigh_left = [part("ThighPlate", "LeftUpLeg", STEEL, [thigh, thigh_ridge])]
    thigh_right = [part("ThighPlate", "RightUpLeg", STEEL, [thigh, thigh_ridge])]
    shin_left = [part("ShinPlate", "LeftLeg", STEEL, [shin, shin_ridge])]
    shin_right = [part("ShinPlate", "RightLeg", STEEL, [shin, shin_ridge])]
    straps_left = [part("ThighStraps", "LeftUpLeg", LEATHER, [t1, t2]), part("ShinStraps", "LeftLeg", LEATHER, [s1, s2])]
    straps_right = [part("ThighStraps", "RightUpLeg", LEATHER, [t1, t2]), part("ShinStraps", "RightLeg", LEATHER, [s1, s2])]
    out += _pair(thigh_left, thigh_right, "LeftUpLeg", "RightUpLeg")
    out += _pair(shin_left, shin_right, "LeftLeg", "RightLeg")
    out += _pair(straps_left[:1], straps_right[:1], "LeftUpLeg", "RightUpLeg")
    out += _pair(straps_left[1:], straps_right[1:], "LeftLeg", "RightLeg")
    return out


def build_knee_pads():
    prof = [(0.445, 0.146, 0.072, 0.098, 0.110),
            (0.485, 0.138, 0.086, 0.100, 0.112),
            (0.525, 0.130, 0.096, 0.102, 0.114),
            (0.565, 0.127, 0.100, 0.104, 0.116),
            (0.605, 0.125, 0.103, 0.110, 0.120),
            (0.640, 0.122, 0.104, 0.109, 0.120)]
    pad = shell_y(prof, 90 - 68, 90 + 68, 0.012, n=14)
    boss_prof = [(0.505, 0.133, 0.093, 0.116, 0.128), (0.545, 0.128, 0.099, 0.118, 0.130), (0.590, 0.126, 0.102, 0.120, 0.132)]
    boss = shell_y(boss_prof, 90 - 38, 90 + 38, 0.010, n=10)
    s1 = band_y(0.448, 0.146, 0.072, 0.094, 0.106, 0.016, 0.009)
    s2 = band_y(0.655, 0.121, 0.106, 0.112, 0.122, 0.016, 0.009)
    left = [part("Pad", "LeftLeg", STEEL, [pad]), part("Boss", "LeftLeg", STEEL_D, [boss]), part("Straps", "LeftLeg", LEATHER, [s1, s2])]
    right = [part("Pad", "RightLeg", STEEL, [pad]), part("Boss", "RightLeg", STEEL_D, [boss]), part("Straps", "RightLeg", LEATHER, [s1, s2])]
    return _pair(left, right, "LeftLeg", "RightLeg")


def _boot_parts(kind):
    winter = kind == "winter"
    top = 0.300 if winter else 0.262
    # Shaft around the ankle / lower calf.
    shaft_prof = [(0.112, 0.164, 0.050, 0.094, 0.106),
                  (0.170, 0.163, 0.048, 0.092, 0.104),
                  (0.235, 0.162, 0.048, 0.088, 0.100),
                  (top, 0.161, 0.048, 0.086, 0.098)]
    shaft = tube_y(shaft_prof, 0.011, n=28)
    pieces = [shaft]
    if winter:
        pieces.append(band_y(top - 0.022, 0.161, 0.048, 0.096, 0.108, 0.026, 0.012))
        pieces.append(band_y(0.160, 0.163, 0.050, 0.101, 0.112, 0.016, 0.010))
    else:
        pieces.append(band_y(0.195, 0.163, 0.049, 0.096, 0.108, 0.015, 0.009))
    # Foot shell along Z (heel -> toe), elliptical sections in the XY plane.
    secs = [(-0.050, 0.174, 0.074, 0.040, 0.044),
            (-0.020, 0.174, 0.074, 0.063, 0.066),
            (0.040, 0.174, 0.072, 0.070, 0.074),
            (0.110, 0.174, 0.064, 0.071, 0.064),
            (0.190, 0.174, 0.056, 0.069, 0.054),
            (0.260, 0.174, 0.050, 0.064, 0.046),
            (0.300, 0.174, 0.046, 0.052, 0.036),
            (0.318, 0.174, 0.044, 0.030, 0.020)]
    rings = []
    for (z, cx, cy, rx, ry) in secs:
        rings.append(arc_pts((cx, cy, z), U, Y, rx, ry, 0, 360, 30, endpoint=False))
    foot = loop_uv(rings, loop_closed=True, cap_start=True, cap_end=True)
    # Sole slab.
    sole_prof = [(-0.055, 0.174, 0.020, 0.044), (-0.020, 0.174, 0.020, 0.068), (0.040, 0.174, 0.020, 0.075),
                 (0.110, 0.174, 0.018, 0.076), (0.190, 0.174, 0.016, 0.074), (0.260, 0.174, 0.015, 0.069),
                 (0.305, 0.174, 0.014, 0.055), (0.322, 0.174, 0.013, 0.030)]
    sole_rings = []
    for (z, cx, cy, r) in sole_prof:
        sole_rings.append(arc_pts((cx, cy, z), U, Y, r, 0.013, 0, 360, 24, endpoint=False))
    sole = loop_uv(sole_rings, loop_closed=True, cap_start=True, cap_end=True)
    # Toe cap: low steel guard over the front top of the foot.
    toe_prof = [(0.245, (0.174, 0.050, 0.0), 0.070, 0.044),
                (0.270, (0.174, 0.047, 0.0), 0.066, 0.040),
                (0.298, (0.174, 0.045, 0.0), 0.055, 0.032),
                (0.320, (0.174, 0.044, 0.0), 0.030, 0.019)]
    toe_rings = []
    for (z, (cx, cy, _), rx, ry) in toe_prof:
        toe_rings.append(arc_pts((cx, cy, z), U, Y, rx, ry, 0, 360, 24, endpoint=False))
    toe = loop_uv(toe_rings, loop_closed=True, cap_start=True, cap_end=True)
    left = [part("Foot", "LeftFoot", LEATHER, [foot]), part("Sole", "LeftFoot", STEEL_D, [sole]), part("ToeCap", "LeftFoot", STEEL, [toe])]
    right = [part("Foot", "RightFoot", LEATHER, [foot]), part("Sole", "RightFoot", STEEL_D, [sole]), part("ToeCap", "RightFoot", STEEL, [toe])]
    out = _pair(left, right, "LeftFoot", "RightFoot")
    # The shaft sits on the shin bone so it stays on the calf when the foot bends.
    out += _pair([part("Shaft", "LeftLeg", LEATHER, pieces)], [part("Shaft", "RightLeg", LEATHER, pieces)], "LeftLeg", "RightLeg")
    return out


def build_hiking_boots():
    return _boot_parts("hiking")


def build_winter_boots():
    return _boot_parts("winter")


ITEMS = {
    "helmet": (build_helmet, "Head"),
    "armor_vest": (build_armor_vest, "Spine01"),
    "shoulder_armor": (build_shoulder, "LeftArm"),
    "forearm_guards": (build_forearm, "LeftForeArm"),
    "gloves": (build_gloves, "LeftHand"),
    "leg_armor": (build_leg_armor, "LeftUpLeg"),
    "knee_pads": (build_knee_pads, "LeftLeg"),
    "hiking_boots": (build_hiking_boots, "LeftFoot"),
    "winter_boots": (build_winter_boots, "LeftFoot"),
}


# ------------------------------------------------------------------ textures + materials
def fft_noise(n, beta, seed):
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((n, n)))
    fx = np.fft.fftfreq(n)[None, :]
    fy = np.fft.fftfreq(n)[:, None]
    k = np.sqrt(fx * fx + fy * fy)
    k[0, 0] = 1.0
    f /= (k ** beta)
    f[0, 0] = 0
    out = np.real(np.fft.ifft2(f))
    return (out - out.min()) / (out.max() - out.min() + 1e-9)


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return np.clip((n * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)


def scratches(n, count, seed, length=60, width=1):
    rng = np.random.default_rng(seed)
    img = np.zeros((n, n))
    for _ in range(count):
        x, y = rng.uniform(0, n, 2)
        ang = rng.uniform(0, math.pi)
        ln = rng.uniform(length * 0.4, length)
        for s in range(int(ln)):
            xx = int(x + math.cos(ang) * s) % n
            yy = int(y + math.sin(ang) * s) % n
            img[yy, xx] = 1.0
            for w in range(1, width):
                img[(yy + w) % n, xx] = max(img[(yy + w) % n, xx], 0.6)
    return img


def save_rgb(arr, path):
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").save(path)


def make_textures():
    os.makedirs(TEX, exist_ok=True)
    n = 512
    specs = {
        # kind: (albedo rgb, rough base, rough noise, metal base, metal noise, bump strength, scratch count)
        "steel": ((132, 136, 143), 0.50, 0.08, 0.80, 0.10, 6.0, 14),
        "steel_dark": ((88, 92, 100), 0.57, 0.08, 0.78, 0.10, 8.0, 18),
        "leather": ((84, 59, 41), 0.80, 0.05, 0.0, 0.0, 10.0, 6),
    }
    for kind, (col, rb, rn, mb, mn, bump, nscr) in specs.items():
        fine = fft_noise(n, 1.2, 11 + len(kind))
        coarse = fft_noise(n, 2.4, 31 + len(kind))
        scr = scratches(n, nscr, 51 + len(kind))
        if kind == "leather":
            # grain: fine bumps only, low contrast
            height = 0.6 * fine + 0.4 * fft_noise(n, 0.7, 77)
        else:
            height = 0.45 * fine + 0.25 * coarse + 0.3 * scr
        # albedo: base colour with light mottling, lighter on scratches / worn edges
        shade = 0.90 + 0.18 * coarse
        alb = np.dstack([col[0] * shade, col[1] * shade, col[2] * shade])
        alb += scr[..., None] * (np.array([30.0, 31.0, 34.0]) if kind != "leather" else np.array([16.0, 11.0, 7.0]))
        save_rgb(alb, "%s/armor_%s_albedo.png" % (TEX, kind))
        save_rgb(normal_from_height(height, bump), "%s/armor_%s_normal.png" % (TEX, kind))
        ao = 1.0 - 0.18 * (1.0 - coarse)
        rough = np.clip(rb + (fine - 0.5) * rn + scr * 0.14, 0.05, 1.0)
        if kind == "leather":
            metal = np.zeros_like(fine)
        else:
            metal = np.clip(mb + (coarse - 0.5) * mn - scr * 0.35, 0.0, 1.0)
        orm = np.dstack([ao, rough, metal])
        save_rgb(orm * 255.0, "%s/armor_%s_orm.png" % (TEX, kind))
    print("textures written for: steel, steel_dark, leather")


def write_materials():
    os.makedirs(MAT, exist_ok=True)
    for kind, name, tint in (("steel", "armor_steel", Color_tint(1.0, 1.0, 1.0)),
                             ("steel_dark", "armor_steel_dark", Color_tint(1.0, 1.0, 1.0)),
                             ("leather", "armor_leather", Color_tint(1.0, 1.0, 1.0))):
        text = (
            '[gd_resource type="StandardMaterial3D" load_steps=4 format=3]\n\n'
            '[ext_resource type="Texture2D" path="res://SurvivalCharacter/Textures/armor_%s_albedo.png" id="1_albedo"]\n'
            '[ext_resource type="Texture2D" path="res://SurvivalCharacter/Textures/armor_%s_normal.png" id="2_normal"]\n'
            '[ext_resource type="Texture2D" path="res://SurvivalCharacter/Textures/armor_%s_orm.png" id="3_orm"]\n\n'
            '[resource]\n'
            'resource_name = "%s"\n'
            'albedo_texture = ExtResource("1_albedo")\n'
            'metallic = 1.0\n'
            'metallic_texture = ExtResource("3_orm")\n'
            'metallic_texture_channel = 2\n'
            'roughness = 1.0\n'
            'roughness_texture = ExtResource("3_orm")\n'
            'roughness_texture_channel = 1\n'
            'normal_enabled = true\n'
            'normal_scale = 1.0\n'
            'normal_texture = ExtResource("2_normal")\n'
            'ao_enabled = true\n'
            'ao_light_affect = 0.6\n'
            'ao_texture = ExtResource("3_orm")\n'
            'ao_texture_channel = 0\n'
            'uv1_scale = Vector3(2.5, 2.5, 2.5)\n'
        ) % (kind, kind, kind, name)
        open(os.path.join(MAT, name + ".tres"), "w", encoding="utf-8", newline="\n").write(text)


def Color_tint(r, g, b):
    return (r, g, b)


# ------------------------------------------------------------------ OBJ + scene writing
def write_obj(path, pieces):
    """pieces: [(V, N, F, UV)] merged into one OBJ mesh."""
    voff = 0
    vlines, vtlines, vnlines, flines = [], [], [], []
    for (V, N, F, UV) in pieces:
        for i in range(len(V)):
            vlines.append("v %.5f %.5f %.5f" % (V[i, 0], V[i, 1], V[i, 2]))
            vtlines.append("vt %.5f %.5f" % (UV[i, 0], UV[i, 1]))
            vnlines.append("vn %.5f %.5f %.5f" % (N[i, 0], N[i, 1], N[i, 2]))
        for (a, b, c) in F:
            flines.append("f %d/%d/%d %d/%d/%d %d/%d/%d" % (
                voff + a + 1, voff + a + 1, voff + a + 1,
                voff + b + 1, voff + b + 1, voff + b + 1,
                voff + c + 1, voff + c + 1, voff + c + 1))
        voff += len(V)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("# fitted armor shell, character space metres, origin at the attach bone\n")
        f.write("\n".join(vlines) + "\n")
        f.write("\n".join(vtlines) + "\n")
        f.write("\n".join(vnlines) + "\n")
        f.write("\n".join(flines) + "\n")


def write_scene(iid, parts, folder="Clothing"):
    lines = ['[gd_scene load_steps=%d format=3]' % (1 + len(parts) * 2), ""]
    for i in range(len(parts)):
        lines.append('[ext_resource type="ArrayMesh" path="res://SurvivalCharacter/Meshes/%s_%d.obj" id="mesh_%d"]' % (iid, i, i))
        lines.append('[ext_resource type="Material" path="res://SurvivalCharacter/Materials/%s.tres" id="mat_%d"]' % (parts[i]["material"], i))
    lines.append("")
    name = "ARMATURE_FITTED_" + "".join(w.capitalize() for w in iid.split("_"))
    bones = ",".join(sorted(set(p["bone"] for p in parts)))
    lines += [
        '[node name="%s" type="Node3D"]' % name,
        "metadata/placeholder = true",
        'metadata/fitted_mesh = true',
        'metadata/item_id = "%s"' % iid,
        'metadata/attach_bones = "%s"' % bones,
        "metadata/attach_offset = Vector3(0, 0, 0)",
        "metadata/attach_rotation_deg = Vector3(0, 0, 0)",
        'metadata/generator_prompt = "Fitted 3D armor shell for SurvivalCharacter item %s. Replace the OBJ meshes in SurvivalCharacter/Meshes/%s_*.obj and keep the per-part attach_bone metadata."' % (iid, iid),
        "",
    ]
    for i, p in enumerate(parts):
        lines += [
            '[node name="%s" type="MeshInstance3D" parent="."]' % p["name"],
            'mesh = ExtResource("mesh_%d")' % i,
            'material_override = ExtResource("mat_%d")' % i,
            'metadata/attach_bone = "%s"' % p["bone"],
            "metadata/attach_offset = Vector3(0, 0, 0)",
            "metadata/attach_rotation_deg = Vector3(0, 0, 0)",
            "",
        ]
    path = os.path.join(ROOT, folder, iid + ".tscn")
    open(path, "w", encoding="utf-8", newline="\n").write("\n".join(lines))


# ------------------------------------------------------------------ icons for the new items
def _icon_draw_new():
    OUT = G.OUT
    S = G.SS
    LW = G.LW

    def icon_shoulder_armor(d):
        for x0 in (96, 262):
            d.pieslice(G.S(x0, 150, x0 + 164, 380), 180, 360, fill=G.METAL, outline=OUT, width=LW)
            G.rr(d, (x0 - 6, 300, x0 + 170, 350), 18, G.METAL_D)
            G.ell(d, (x0 + 66, 190, x0 + 98, 222), G.METAL_D, width=6)
        G.rr(d, (200, 340, 322, 384), 16, G.LEATHER_D)
        G.rr(d, (236, 352, 286, 372), 6, G.METAL)

    def icon_forearm_guards(d):
        for x0, s in ((140, 1), (292, -1)):
            pts = [(x0, 150), (x0 + 84, 150), (x0 + 84 - s * 14, 420), (x0 + 6, 420)]
            G.poly(d, pts, G.METAL)
            G.poly(d, [(x0 + 34, 150), (x0 + 56, 150), (x0 + 52, 420), (x0 + 30, 420)], G.METAL_D)
            for y in (220, 300, 370):
                G.rr(d, (x0 - 6, y, x0 + 92, y + 22), 8, G.LEATHER_D)
                G.rr(d, (x0 + 32, y + 2, x0 + 54, y + 20), 5, G.METAL)

    def icon_leg_armor(d):
        G.poly(d, [(150, 96), (250, 96), (252, 260), (214, 430), (126, 430)], G.METAL)
        G.poly(d, [(280, 96), (380, 96), (404, 430), (316, 430), (278, 260)], G.METAL)
        for y in (200, 330):
            G.rr(d, (132, y, 252, y + 24), 8, G.LEATHER_D)
            G.rr(d, (286, y, 406, y + 24), 8, G.LEATHER_D)
            G.rr(d, (180, y + 3, 204, y + 21), 5, G.METAL_D)
            G.rr(d, (334, y + 3, 358, y + 21), 5, G.METAL_D)
        G.line(d, [(200, 110), (204, 190)], G.METAL_D, 8)
        G.line(d, [(330, 110), (326, 190)], G.METAL_D, 8)

    def icon_knee_pads(d):
        for x0 in (108, 272):
            G.ell(d, (x0, 120, x0 + 140, 330), G.METAL)
            G.ell(d, (x0 + 34, 152, x0 + 106, 260), G.METAL_D, width=LW)
            G.ell(d, (x0 + 56, 178, x0 + 84, 206), G.METAL, width=6)
            G.rr(d, (x0 - 16, 300, x0 + 156, 338), 14, G.LEATHER_D)
            G.rr(d, (x0 - 16, 378, x0 + 156, 416), 14, G.LEATHER_D)
            G.rr(d, (x0 + 56, 312, x0 + 84, 388), 8, G.LEATHER)

    return {
        "shoulder_armor": icon_shoulder_armor,
        "forearm_guards": icon_forearm_guards,
        "leg_armor": icon_leg_armor,
        "knee_pads": icon_knee_pads,
    }


def write_new_icons():
    draw = _icon_draw_new()
    for iid, fn in draw.items():
        img, d = G.canvas()
        fn(d)
        img = img.resize((G.SIZE, G.SIZE), Image.LANCZOS)
        img.save(os.path.join(ROOT, "Icons", "icon_%s.png" % iid))
        print("icon:", iid)


def main():
    os.makedirs(MESH, exist_ok=True)
    make_textures()
    write_materials()
    total_parts = 0
    for iid, (fn, primary_bone) in ITEMS.items():
        parts = fn()
        for i, p in enumerate(parts):
            obj = os.path.join(MESH, "%s_%d.obj" % (iid, i))
            write_obj(obj, oriented(p["pieces"]))
            total_parts += 1
        write_scene(iid, parts)
        print("armor item: %-18s parts=%d bones=%s" % (iid, len(parts), ",".join(sorted(set(p["bone"] for p in parts)))))
    write_new_icons()
    print("armor meshes written:", total_parts)


if __name__ == "__main__":
    main()
