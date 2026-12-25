#!/usr/bin/env python3
"""ParadieZ Wildlands - offline world generator (numpy).

Generates the data that World/Tools/build_world.gd imports into Terrain3D:

  World/Data/height.f32      3072 x 3072 float32 heights in metres (1 px = 1 m)
  World/Data/control.bin     3072 x 3072 uint32 Terrain3D control map words
  World/Data/color.bin       3072 x 3072 RGBA8 terrain colour / wetness map
  World/Data/instances_*.bin per foliage mesh: float32 [x, z, yaw, scale, r, g, b, tilt]
  World/Data/world.json      landmarks, lakes, rivers, caves, trails, mesh table
  World/Textures/Terrain/*   Terrain3D texture sets (albedo+height, normal+roughness)

World layout (x = east, z = south, y = up, sea level = 0):
  centre      Heartland meadows (player spawn, Surveyor's Rest camp)
  north       Snow-capped mountain range with glaciers and the High Tarn
  north-east  Taiga (pines + twisted trees) around Mistwater lake
  east        Mirror Lake valley with deciduous woods and clearings
  south-east  Rocky coastline, sandy coves, islands, Broken Wreck
  south       Drowned Mire swamp with bog pools
  south-west  Sunken Temple plateau cut by the Gorge river
  west        Red canyon labyrinth and caves
  north-west  Elder Forest (giant twisted trees, Forgotten Shrine)

Run:  python World/Tools/generate_world.py
"""
import gc
import json
import math
import os
import sys
import time

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
DATA_DIR = os.path.join(ROOT, "World", "Data")
TEX_SRC_DIR = os.path.join(ROOT, "World", "Textures", "Terrain")
PREVIEW_DIR = os.path.join(ROOT, "_tmp_prev")
SETTINGS_PATH = os.path.join(DATA_DIR, "world_settings.json")


def _load_settings():
    size = 10240
    sea = 0.0
    region = 256
    if os.path.exists(SETTINGS_PATH):
        try:
            with open(SETTINGS_PATH, "r", encoding="utf-8") as f:
                s = json.load(f)
            size = int(s.get("world_size", size))
            sea = float(s.get("sea_level", sea))
            region = int(s.get("region_size", region))
        except Exception:
            pass
    return size, size // 2, sea, region


W, HALF, SEA_LEVEL, REGION_SIZE = _load_settings()

# ----------------------------------------------------------------------------
# Feature layout
# ----------------------------------------------------------------------------

BIOMES = [
    # name, anchor x, anchor z, sigma, base height, rough amp, rough freq, seed
    ("meadow", 0, 80, 430, 3.6, 1.5, 0.0055, 21),
    ("peaks", -300, -1000, 540, 66.0, 15.0, 0.0095, 22),
    ("taiga", 840, -700, 380, 34.0, 9.0, 0.007, 23),
    ("valley", 900, 120, 400, 21.0, 4.5, 0.006, 24),
    ("coast", 1180, 1020, 400, 4.2, 1.8, 0.008, 25),
    ("mire", -150, 1160, 360, 1.25, 0.8, 0.018, 26),
    ("plateau", -900, 780, 360, 86.0, 7.0, 0.008, 27),
    ("canyon", -1130, -170, 400, 60.0, 12.0, 0.009, 28),
    ("elder", -800, -800, 380, 52.0, 11.0, 0.008, 29),
]

# Mountain massifs: x, z, height, radius
PEAKS = [
    (-520, -1010, 222, 470),
    (-170, -1160, 190, 420),
    (250, -1100, 176, 380),
    (570, -1300, 212, 450),
    (-930, -1210, 178, 390),
    (-1280, -1010, 148, 320),
    (-730, -670, 138, 300),
    (110, -870, 124, 260),
    (-40, -650, 98, 210),
]

# Lakes: name, x, z, radius, level, depth, seed
LAKES = [
    {"name": "Mirror Lake", "x": 880, "z": 130, "r": 235, "level": 16.0, "depth": 15.0, "seed": 11},
    {"name": "Mistwater", "x": 640, "z": -580, "r": 150, "level": 30.0, "depth": 9.0, "seed": 12},
    {"name": "High Tarn", "x": -150, "z": -770, "r": 64, "level": 106.0, "depth": 5.0, "seed": 13},
    {"name": "Timber Pond", "x": -1080, "z": -420, "r": 55, "level": 40.0, "depth": 5.0, "seed": 14},
]

# Rivers: start -> mouth. levels = [(t in 0..1, water level in m), ...] (monotonic down)
RIVERS = [
    {
        "name": "Tarn Falls",
        "pts": [(-150, -770), (-40, -735), (110, -712), (240, -690), (360, -668), (470, -630), (560, -600), (640, -580)],
        "levels": [(0.0, 106.0), (0.28, 103.0), (0.50, 99.0), (0.53, 70.0), (0.58, 67.0), (0.82, 38.0), (0.92, 31.0), (1.0, 30.0)],
        "width": 4.5,
        "seed": 31,
    },
    {
        "name": "Mistflow",
        "pts": [(640, -580), (700, -455), (740, -320), (790, -180), (840, -60), (868, 40), (878, 120)],
        "levels": [(0.0, 30.0), (0.10, 29.0), (0.22, 27.5), (0.24, 21.0), (0.30, 20.5), (0.70, 17.4), (1.0, 16.0)],
        "width": 5.5,
        "seed": 32,
    },
    {
        "name": "Mirror outflow",
        "pts": [(1100, 140), (1175, 225), (1225, 350), (1245, 470), (1280, 590), (1310, 700), (1345, 820), (1375, 920)],
        "levels": [(0.0, 16.0), (0.30, 15.0), (0.48, 14.2), (0.50, 2.2), (0.54, 1.6), (0.80, 0.6), (1.0, 0.0)],
        "width": 5.0,
        "seed": 33,
    },
    {
        "name": "Gorge",
        "pts": [(-880, 690), (-830, 800), (-730, 890), (-610, 965), (-470, 1020), (-330, 1075), (-220, 1120), (-150, 1160)],
        "levels": [(0.0, 77.0), (0.10, 73.0), (0.17, 70.0), (0.19, 50.0), (0.24, 48.0), (0.55, 28.0), (0.75, 9.0), (0.86, 2.2), (1.0, 1.0)],
        "width": 5.0,
        "seed": 34,
    },
    {
        "name": "Northrush",
        "pts": [(480, -1300), (640, -1170), (800, -1040), (940, -880), (1050, -700), (1120, -500), (1190, -280), (1280, -60), (1350, 140), (1400, 330), (1440, 480)],
        "levels": [(0.0, 150.0), (0.12, 128.0), (0.2, 112.0), (0.22, 84.0), (0.3, 70.0), (0.55, 44.0), (0.75, 22.0), (0.9, 6.0), (0.97, 0.5), (1.0, 0.0)],
        "width": 6.0,
        "seed": 35,
    },
]

# Points of interest: name, kind, x, z, flat radius, yaw degrees
POIS = [
    ("Surveyor's Rest", "camp", -26, -22, 12, 25),
    ("Wanderer's Glade", "camp", 470, 290, 16, 115),
    ("Lakeside Camp", "camp", 1105, 235, 12, 250),
    ("Sunken Temple", "ruin", -840, 640, 20, 15),
    ("Watchtower Ruin", "tower", -560, 470, 10, 0),
    ("Forgotten Shrine", "shrine", -700, -760, 12, 80),
    ("Old Stone Circle", "circle", 449, -501, 14, 0),
    ("Mountain Shelter", "hut", -300, -430, 10, 330),
    ("Broken Wreck", "wreck", 890, 788, 11, 200),
    ("Mire Stilt Hut", "hut", -140, 1075, 10, 60),
    ("Canyon Camp", "camp", -1170, -120, 12, 40),
    ("Overlook Camp", "camp", 1085, 545, 10, 300),
]

# Caves: name, entrance x, entrance z, heading degrees (0 = +x east, 90 = +z south), length, mouth width
CAVES = [
    ("Echo Cave", -640, -1010, 20, 95, 5.5),
    ("Glacier Cave", 60, -1000, 130, 80, 5.0),
    ("Smugglers' Grotto", 1290, 1090, 310, 70, 5.0),
    ("Mossy Hollow", -1010, -700, 65, 75, 5.0),
    ("Gorge Grotto", -660, 915, 120, 60, 4.5),
    ("Frostbite Den", 430, -1260, 160, 85, 5.2),
    ("Redstone Burrow", -1260, 120, 45, 70, 4.8),
    ("Whispering Pit", -420, -530, 280, 65, 4.6),
]

# Trails connecting the spawn with the landmarks (through-points; smoothed later)
TRAILS = [
    [("Surveyor's Rest", None), ("Wanderer's Glade", None), ("Lakeside Camp", None), ("Overlook Camp", None)],
    [("Surveyor's Rest", None), ("Watchtower Ruin", None), ("Sunken Temple", None), ("Mire Stilt Hut", None)],
    [("Surveyor's Rest", None), ("Mountain Shelter", None), ("Old Stone Circle", None), ("Mistwater", None)],
    [("Surveyor's Rest", None), ("Forgotten Shrine", None)],
    [("Surveyor's Rest", None), ("Canyon Camp", None)],
    [("Lakeside Camp", None), ("Overlook Camp", None), ("Broken Wreck", None)],
    [("Old Stone Circle", None), ("Mountain Shelter", None)],
    # cave trails: connect the wilderness caves with the nearest shrine, hut or camp
    [("Forgotten Shrine", None), ((-833.9, -855.4), None)],
    [("Mire Stilt Hut", None), ("Sunken Temple", None)],
    [("Mountain Shelter", None), ((13.7, -797.2), None)],
    [("Old Stone Circle", None), ((360.0, -980.0), None)],
    [("Canyon Camp", None), ((-1130.0, -20.0), None)],
    [("Mountain Shelter", None), ((-470.0, -620.0), None)],
]
TRAIL_VIA = {
    2: [(150, -150), (250, -320)],
    4: [(-250, -150), (-520, -190), (-820, -170)],
    5: [(1250, 420), (1290, 700), (1310, 880)],
    6: [(470, -450)],
    7: [(-762, -806), (-805, -840)],
    8: [(-390, 1005), (-545, 958), (-660, 899), (-745, 780)],
    9: [(-282, -562), (-206, -676), (-112, -762)],
    10: [(500, -700), (460, -860)],
    11: [(-1210, -70)],
    12: [(-390, -500)],
}


# ----------------------------------------------------------------------------
# Noise helpers (numpy Perlin)
# ----------------------------------------------------------------------------

def _fract(v):
    return v - np.floor(v)


def _grad(ix, iy, seed, dx, dy):
    h = _fract(np.sin(ix * 127.1 + iy * 311.7 + seed * 74.7) * 43758.5453)
    ang = h * (2.0 * math.pi)
    return np.cos(ang) * dx + np.sin(ang) * dy


def noise2(x, y, freq, seed):
    """Perlin noise, about [-1, 1]."""
    px = x * freq
    py = y * freq
    xi = np.floor(px)
    yi = np.floor(py)
    xf = px - xi
    yf = py - yi
    u = xf * xf * xf * (xf * (xf * 6.0 - 15.0) + 10.0)
    v = yf * yf * yf * (yf * (yf * 6.0 - 15.0) + 10.0)
    n00 = _grad(xi, yi, seed, xf, yf)
    n10 = _grad(xi + 1.0, yi, seed, xf - 1.0, yf)
    n01 = _grad(xi, yi + 1.0, seed, xf, yf - 1.0)
    n11 = _grad(xi + 1.0, yi + 1.0, seed, xf - 1.0, yf - 1.0)
    n = (n00 * (1.0 - u) + n10 * u) * (1.0 - v) + (n01 * (1.0 - u) + n11 * u) * v
    return (n * 1.42).astype(np.float32)


def fbm(x, y, freq, octaves=4, seed=0, gain=0.5, lac=2.0):
    total = np.zeros(np.broadcast(x, y).shape, dtype=np.float32)
    amp = 1.0
    norm = 0.0
    f = freq
    for o in range(octaves):
        n = noise2(x, y, f, seed + o * 17)
        total += n * amp
        norm += amp
        amp *= gain
        f *= lac
        del n
    total /= norm
    return total


def ridged(x, y, freq, octaves=4, seed=0, gain=0.5, lac=2.0):
    """Ridged multifractal in [0, 1]; sharp crests."""
    total = np.zeros(np.broadcast(x, y).shape, dtype=np.float32)
    amp = 1.0
    norm = 0.0
    f = freq
    for o in range(octaves):
        n = noise2(x, y, f, seed + o * 19)
        np.abs(n, out=n)
        n[:] = 1.0 - n
        np.clip(n, 0.0, 1.0, out=n)
        n *= n
        total += n * amp
        norm += amp
        amp *= gain
        f *= lac
        del n
    total /= norm
    return total


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def chaikin(pts, iterations=3):
    pts = [np.array(p, dtype=np.float64) for p in pts]
    for _ in range(iterations):
        out = [pts[0]]
        for i in range(len(pts) - 1):
            p, q = pts[i], pts[i + 1]
            out.append(p * 0.75 + q * 0.25)
            out.append(p * 0.25 + q * 0.75)
        out.append(pts[-1])
        pts = out
    return [tuple(p) for p in pts]


def polyline_sample(pts):
    """Arc length arrays for a polyline."""
    seg = []
    cum = [0.0]
    for i in range(len(pts) - 1):
        d = math.hypot(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
        seg.append(d)
        cum.append(cum[-1] + d)
    return np.array(seg), np.array(cum)


def polyline_dist_t(X, Z, pts):
    """Distance to polyline and normalised arc parameter (0..1) at closest point."""
    seg, cum = polyline_sample(pts)
    total = max(cum[-1], 1e-6)
    best_d2 = np.full(X.shape, 1e12, dtype=np.float32)
    best_t = np.zeros(X.shape, dtype=np.float32)
    for i in range(len(pts) - 1):
        ax, az = pts[i]
        bx, bz = pts[i + 1]
        dx = bx - ax
        dz = bz - az
        l2 = dx * dx + dz * dz
        if l2 < 1e-9:
            continue
        u = np.clip(((X - ax) * dx + (Z - az) * dz) / l2, 0.0, 1.0)
        d2 = (X - (ax + u * dx)) ** 2 + (Z - (az + u * dz)) ** 2
        m = d2 < best_d2
        best_d2 = np.where(m, d2, best_d2)
        best_t = np.where(m, (cum[i] + u * seg[i]) / total, best_t)
    return np.sqrt(best_d2), best_t.astype(np.float32)


def profile(levels, t):
    ts = np.array([float(v[0]) for v in levels], dtype=np.float32)
    hs = np.array([float(v[1]) for v in levels], dtype=np.float32)
    return np.interp(t, ts, hs).astype(np.float32)


# ----------------------------------------------------------------------------
# Grid
# ----------------------------------------------------------------------------

class Grid:
    def __init__(self):
        c = np.arange(W, dtype=np.float32) - HALF
        self.x1d = c
        self.X, self.Z = np.meshgrid(c, c)       # row = z, column = x

    def bbox(self, x0, x1, z0, z1):
        xa = max(0, int(math.floor(x0 + HALF)))
        xb = min(W, int(math.ceil(x1 + HALF)) + 1)
        za = max(0, int(math.floor(z0 + HALF)))
        zb = min(W, int(math.ceil(z1 + HALF)) + 1)
        return za, zb, xa, xb


def dist_field(X, Z, cx, cz):
    return np.sqrt((X - cx) ** 2 + (Z - cz) ** 2)


# ----------------------------------------------------------------------------
# Stage 1: height field
# ----------------------------------------------------------------------------

def sea_radius(x, z):
    """Radius (m) of the south-east sea basin as a function of direction noise."""
    th = np.arctan2(z - 1560.0, x - 1600.0)
    return 1110.0 + 170.0 * noise2(np.cos(th) * 2.2, np.sin(th) * 2.2, 1.0, 71) + 70.0 * noise2(np.cos(th) * 8.0, np.sin(th) * 8.0, 1.0, 72)


def sea_shape(X, Z):
    """Sea factor 0 (land) .. 1 (open sea) for the south-east ocean."""
    cx, cz = 1600.0, 1560.0
    d = np.sqrt((X - cx) ** 2 + (Z - cz) ** 2)
    r = sea_radius(X, Z)
    dn = d / r + 0.045 * fbm(X, Z, 0.0045, 4, 73) + 0.012 * fbm(X, Z, 0.02, 2, 75)
    return smoothstep(1.03, 0.78, dn), dn


def build_height(g):
    X, Z = g.X, g.Z
    t0 = time.time()

    # ---- biome weighted base land height
    wsum = np.zeros_like(X)
    hbase = np.zeros_like(X)
    biome_w = {}
    for (name, ax, az, sigma, base, amp, freq, seed) in BIOMES:
        d2 = ((X - ax) ** 2 + (Z - az) ** 2) / (sigma * sigma)
        wgt = np.exp(-d2 * 1.6).astype(np.float32)
        biome_w[name] = wgt
        wsum += wgt
        local = base + amp * fbm(X, Z, freq, 4, seed) + 0.35 * amp * fbm(X, Z, freq * 3.1, 3, seed + 5)
        hbase += wgt * local
    h = hbase / np.maximum(wsum, 1e-6)
    wnorm = {k: (v / np.maximum(wsum, 1e-6)) for k, v in biome_w.items()}

    # ---- mountain massifs (north)
    peak_mask = np.zeros_like(X)
    mh = np.zeros_like(X)
    for (px, pz, H, R) in PEAKS:
        d = np.sqrt((X - px) ** 2 + (Z - pz) ** 2) / R
        # domain warp so massifs are not circular
        dw = d + 0.16 * fbm(X, Z, 0.0045, 3, 90 + int(px)) * np.clip(d * 1.4, 0.0, 1.0)
        bump = np.exp(-(dw ** 2.1) * 1.5).astype(np.float32)
        mh += H * bump
        peak_mask += bump
    peak_mask = np.clip(peak_mask, 0.0, 1.6)
    # ridged crest detail concentrated on the massifs
    ridge = ridged(X, Z, 0.0042, 5, 95, gain=0.5)
    detail = ridged(X, Z, 0.017, 3, 96, gain=0.5)
    mountains = mh * (0.78 + 0.30 * ridge) + (14.0 * ridge + 3.5 * detail) * np.clip(peak_mask, 0.0, 1.0)
    h += mountains

    # ---- cliff bands on the plateau / canyon rims: sharpened terraces
    terr = h * 0.5
    step = 16.0
    k = np.floor(h / step)
    fr = h / step - k
    sharp = k + smoothstep(0.38, 0.62, fr)
    terrmask = np.clip(wnorm["plateau"] + wnorm["canyon"] + 0.35 * wnorm["elder"], 0.0, 1.0)
    h = lerp(h, sharp * step, 0.45 * terrmask * smoothstep(30.0, 60.0, h) * (0.55 + 0.45 * smoothstep(-0.1, 0.3, fbm(X, Z, 0.006, 2, 91))))

    # ---- small rolling detail everywhere (kept tiny near water later)
    h += 0.55 * fbm(X, Z, 0.03, 3, 97) + 0.16 * fbm(X, Z, 0.11, 2, 98)

    print("  base+peaks built in %.1fs, raw range %.1f..%.1f" % (time.time() - t0, float(h.min()), float(h.max())), flush=True)
    gc.collect()

            # ---- lake basins
    for lk in LAKES:
        cx, cz, r0, level, depth = lk["x"], lk["z"], lk["r"], lk["level"], lk["depth"]
        R = r0 * 2.1
        za, zb, xa, xb = g.bbox(cx - R, cx + R, cz - R, cz + R)
        xs = X[za:zb, xa:xb]
        zs = Z[za:zb, xa:xb]
        dx = xs - cx
        dz = zs - cz
        th = np.arctan2(dz, dx)
        rr = np.sqrt(dx * dx + dz * dz) / (r0 * (1.0 + 0.17 * noise2(np.cos(th) * 2.4, np.sin(th) * 2.4, 1.0, lk["seed"]) + 0.075 * noise2(np.cos(th) * 8.0, np.sin(th) * 8.0, 1.0, lk["seed"] + 1)))
        sub = h[za:zb, xa:xb]
        inside = level - depth * np.clip(1.0 - rr * rr, 0.0, 1.0) + 0.35 * fbm(xs, zs, 0.05, 2, lk["seed"] + 2) * smoothstep(0.95, 0.5, rr)
        outside = level + 0.4 + (rr - 1.0) * r0 * 0.045 + 1.2 * fbm(xs, zs, 0.015, 3, lk["seed"] + 3) * smoothstep(1.0, 1.45, rr)
        target = np.where(rr < 1.0, inside, outside)
        blend = smoothstep(1.85, 0.95, rr)      # 1 inside lake, fades out by 1.85 r
        sub[:] = lerp(sub, target, blend)

    # ---- sea shaping (south-east ocean)
    sf, dn = sea_shape(X, Z)
    sea_bottom = -3.0 - 24.0 * sf + 3.0 * fbm(X, Z, 0.015, 3, 74) * sf
    h = lerp(h, sea_bottom, sf)

    # ---- rivers: valley + channel carve
    for rv in RIVERS:
        pts = chaikin(rv["pts"], 3)
        seg, cum = polyline_sample(pts)
        total = cum[-1]
        margin = 130.0
        px = [p[0] for p in pts]
        pz = [p[1] for p in pts]
        za, zb, xa, xb = g.bbox(min(px) - margin, max(px) + margin, min(pz) - margin, max(pz) + margin)
        xs = X[za:zb, xa:xb]
        zs = Z[za:zb, xa:xb]
        sub = h[za:zb, xa:xb]
        d, t = polyline_dist_t(xs, zs, pts)
        lvl = profile(rv["levels"], t)
        # local terrain height above the water level decides valley width
        above = np.maximum(sub - lvl, 0.0)
        vw = np.clip(34.0 + 0.55 * above, 34.0, 170.0)
        vw *= (0.85 + 0.3 * fbm(xs, zs, 0.012, 2, rv["seed"] + 1))
        hw = rv["width"] * (0.75 + 0.55 * np.abs(noise2(xs, zs, 0.02, rv["seed"] + 2))) + 0.004 * (lvl.max() - lvl)
        hw = np.clip(hw, 2.6, 12.0)
        # valley shoulders: pull terrain toward the river level with a smooth V shape
        vshape = smoothstep(vw, hw * 0.8, d)
        terrace = np.clip((sub - lvl) * 0.42, 0.0, 26.0) * (1.0 - smoothstep(0.0, 1.0, vshape)) * 0.0
        valley_floor = lvl + above * (1.0 - smoothstep(vw * 0.35, vw, d) * 0.86) + terrace
        sub[:] = lerp(sub, valley_floor, smoothstep(vw, vw * 0.25, d) * 0.92)
        # river bed
        depth = 1.9 * smoothstep(hw, hw * 0.15, d)
        bed = lvl - depth + 0.25 * fbm(xs, zs, 0.09, 2, rv["seed"] + 3) * smoothstep(hw * 0.5, 0.0, d)
        sub[:] = np.minimum(sub, lerp(sub, bed, smoothstep(hw * 1.9, hw * 0.8, d)))

    # ---- swamp shaping: low hummocks and bog pools
    swamp = smoothstep(0.30, 0.82, biome_w["mire"] * 1.3 + 0.15 * fbm(X, Z, 0.005, 2, 55) + 0.05 * fbm(X, Z, 0.02, 2, 56))
    if swamp.max() > 0.01:
        hum = 0.75 + 0.95 * fbm(X, Z, 0.018, 4, 26) + 0.35 * np.abs(fbm(X, Z, 0.05, 3, 27)) + 0.25 * fbm(X, Z, 0.15, 2, 28)
        hs = lerp(h, hum, swamp)
        h = hs
    print("  lakes/sea/rivers/swamp in %.1fs" % (time.time() - t0), flush=True)
    gc.collect()

    # store biome weights for texturing
    g.biome_w = {k: v.astype(np.float32) for k, v in wnorm.items()}
    g.swamp = swamp.astype(np.float32)
    g.sea_factor = sf.astype(np.float32)
    g.mountain_mask = np.clip(peak_mask, 0.0, 1.0).astype(np.float32)

    # ---- flatten POI pads (done after lakes/rivers/sea, before micro detail)
    pois = []
    for (name, kind, x, z, r, yaw) in POIS:
        pxz = _snap_poi(g, h, kind, x, z, r)
        pois.append({"name": name, "kind": kind, "x": pxz[0], "z": pxz[1], "r": r, "yaw": yaw})
    g.pois = pois
    for p in pois:
        cx, cz, r = p["x"], p["z"], p["r"]
        R = r * 3.0
        za, zb, xa, xb = g.bbox(cx - R, cx + R, cz - R, cz + R)
        xs = X[za:zb, xa:xb]
        zs = Z[za:zb, xa:xb]
        d = np.sqrt((xs - cx) ** 2 + (zs - cz) ** 2)
        sub = h[za:zb, xa:xb]
        hc = float(h[int(cz + HALF), int(cx + HALF)])
        pad = hc + (d / r) * 0.0
        wgt = smoothstep(r * 2.2, r * 0.75, d)
        sub[:] = lerp(sub, pad + (sub - hc) * 0.12, wgt)

    # ---- flatten the spawn clearing to a gentle lawn (existing resource nodes sit at y = 0)
    d0 = np.sqrt(X * X + Z * Z)
    spawn_h = 0.22
    wgt = smoothstep(58.0, 16.0, d0)
    h = lerp(h, spawn_h + 0.05 * fbm(X, Z, 0.05, 2, 5), wgt)

    # ---- micro detail again on land only (tiny, so water beds and pads stay intact)
    land = smoothstep(0.6, 2.5, h)
    h += land * (0.22 * fbm(X, Z, 0.07, 3, 99) + 0.06 * fbm(X, Z, 0.21, 2, 100))

    g.h = h.astype(np.float32)
    print("  height done in %.1fs: range %.2f .. %.2f" % (time.time() - t0, float(h.min()), float(h.max())), flush=True)
    save_height_cache(g)
    return g.h


CACHE_DIR = os.path.join(ROOT, "_tmp_prev")


def save_height_cache(g):
    os.makedirs(CACHE_DIR, exist_ok=True)
    arrays = {"h": g.h, "swamp": g.swamp, "sea_factor": g.sea_factor, "mountain_mask": g.mountain_mask}
    for k, v in g.biome_w.items():
        arrays["bw_" + k] = v
    np.savez(os.path.join(CACHE_DIR, "height_cache.npz"), **arrays)
    with open(os.path.join(CACHE_DIR, "height_cache.json"), "w") as f:
        json.dump({"pois": g.pois, "lakes": LAKES}, f)


def load_height_cache(g):
    path = os.path.join(CACHE_DIR, "height_cache.npz")
    if not os.path.exists(path):
        return False
    d = np.load(path)
    g.h = d["h"]
    g.swamp = d["swamp"]
    g.sea_factor = d["sea_factor"]
    g.mountain_mask = d["mountain_mask"]
    g.biome_w = {k[3:]: d[k] for k in d.files if k.startswith("bw_")}
    with open(os.path.join(CACHE_DIR, "height_cache.json")) as f:
        g.pois = json.load(f)["pois"]
    return True


def _snap_poi(g, h, kind, x, z, r):
    """Move a POI to nearby suitable ground (land, low slope)."""
    X = g.X
    Z = g.Z
    best = None
    hh = h
    if kind == "wreck":
        lo, hi = 0.35, 1.4
    else:
        lo, hi = 1.2, 400.0
    for rad in list(range(0, 200, 6)):
        n = 16 if rad > 0 else 1
        for i in range(n):
            ang = 2 * math.pi * i / n
            cx = int(round(x + math.cos(ang) * rad + HALF))
            cz = int(round(z + math.sin(ang) * rad + HALF))
            if not (0 <= cx < W and 0 <= cz < W):
                continue
            hc = float(h[cz, cx])
            if not (lo < hc < hi):
                continue
            if kind == "wreck":
                # must be close to the sea (sampled a few metres north-west)
                near_sea = float(h[max(0, cz - 14), max(0, cx - 10)])
                if near_sea > 0.2:
                    continue
            elif any((cx - HALF - lk["x"]) ** 2 + (cz - HALF - lk["z"]) ** 2 < (lk["r"] + 14.0) ** 2 for lk in LAKES):
                continue
            # slope check
            a = float(h[min(W - 1, cz + 4), cx])
            b = float(h[max(0, cz - 4), cx])
            c = float(h[cz, min(W - 1, cx + 4)])
            d = float(h[cz, max(0, cx - 4)])
            slope = max(abs(a - b), abs(c - d)) / 8.0
            if slope > 0.12:
                continue
            return (float(cx - HALF), float(cz - HALF))
    return (float(x), float(z))


def _slope(h):
    gy, gx = np.gradient(h.astype(np.float32))
    return np.sqrt(gx * gx + gy * gy)


# ----------------------------------------------------------------------------
# Stage 2: terrain texture sets (albedo+height RGBA, normal+roughness RGBA)
# ----------------------------------------------------------------------------

TEXTURES = [
    {"id": 0, "name": "Grass", "albedo": "grass_alb.png", "normal": "grass_nrm.png", "uv": 0.060},
    {"id": 1, "name": "ForestFloor", "albedo": "forest_alb.png", "normal": "forest_nrm.png", "uv": 0.070},
    {"id": 2, "name": "Rock", "albedo": "rock_alb.png", "normal": "rock_nrm.png", "uv": 0.036},
    {"id": 3, "name": "Snow", "albedo": "snow_alb.png", "normal": "snow_nrm.png", "uv": 0.030},
    {"id": 4, "name": "Sand", "albedo": "sand_alb.png", "normal": "sand_nrm.png", "uv": 0.085},
    {"id": 5, "name": "Mud", "albedo": "mud_alb.png", "normal": "mud_nrm.png", "uv": 0.065},
    {"id": 6, "name": "Tundra", "albedo": "tundra_alb.png", "normal": "tundra_nrm.png", "uv": 0.055},
    {"id": 7, "name": "Gravel", "albedo": "gravel_alb.png", "normal": "gravel_nrm.png", "uv": 0.050},
]
TEX_SIZE = 1024


def _pil(path, size=TEX_SIZE, mode="RGBA"):
    im = Image.open(path).convert(mode)
    if im.size[0] != size:
        im = im.resize((size, size), Image.LANCZOS)
    arr = np.asarray(im).astype(np.float32) / 255.0
    if arr.ndim == 2:
        arr = arr[..., None]
    return arr


def _normal_from_height(hgt, strength=1.0, wrap=True):
    """hgt: float 0..1 (H, W). Returns (H, W, 3) normal map RGB in 0..1."""
    hgt = hgt.astype(np.float32)
    if wrap:
        dx = (np.roll(hgt, -1, axis=1) - np.roll(hgt, 1, axis=1)) * 0.5
        dy = (np.roll(hgt, -1, axis=0) - np.roll(hgt, 1, axis=0)) * 0.5
    else:
        dx = np.gradient(hgt, axis=1)
        dy = np.gradient(hgt, axis=0)
    nx = -dx * strength * 48.0
    ny = -dy * strength * 48.0
    nz = np.ones_like(nx)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny, nz = nx / ln, ny / ln, nz / ln
    out = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5], axis=-1)
    return out


def _save_rgba(arr, name):
    os.makedirs(TEX_SRC_DIR, exist_ok=True)
    im = Image.fromarray(np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGBA")
    im.save(os.path.join(TEX_SRC_DIR, name))


def _blur_noise(rng, size, radius, sx=1, sy=1):
    """Low frequency random field in [0, 1] (tileable via wrap blur approx)."""
    a = rng.random((size // sx, size // sy)).astype(np.float32)
    im = Image.fromarray((a * 255).astype(np.uint8), "L")
    im = im.resize((size, size), Image.BICUBIC).filter(_GaussBlur(radius))
    out = np.asarray(im).astype(np.float32) / 255.0
    return out


def _GaussBlur(radius):
    from PIL import ImageFilter
    return ImageFilter.GaussianBlur(radius)


def make_textures():
    os.makedirs(TEX_SRC_DIR, exist_ok=True)
    rng = np.random.default_rng(7)
    demo = os.path.join(ROOT, "demo", "assets", "textures")
    tx = os.path.join(ROOT, "Textures")

    # 0 Grass: ambientCG ground037 (CC0) from the Terrain3D demo assets
    _save_rgba(_pil(os.path.join(demo, "ground037_alb_ht.png")), "grass_alb.png")
    _save_rgba(_pil(os.path.join(demo, "ground037_nrm_rgh.png")), "grass_nrm.png")
    # 2 Rock: ambientCG rock023 (CC0)
    _save_rgba(_pil(os.path.join(demo, "rock023_alb_ht.png")), "rock_alb.png")
    _save_rgba(_pil(os.path.join(demo, "rock023_nrm_rgh.png")), "rock_nrm.png")

    # 1 Forest floor: brown mud with leaves
    alb = _pil(os.path.join(tx, "brown_mud_leaves_01_diff_4k.jpg"), mode="RGB")
    disp = _pil(os.path.join(tx, "brown_mud_leaves_01_disp_4k.png"), mode="L")[..., 0]
    alb = alb * np.array([0.86, 0.80, 0.72], dtype=np.float32)     # slightly darker / cooler
    out = np.concatenate([alb, disp[..., None]], axis=-1)
    _save_rgba(out, "forest_alb.png")
    nrm = _normal_from_height(disp, 1.4)
    _save_rgba(np.concatenate([nrm[:, :, :2], np.ones_like(nrm[:, :, :1]), np.full_like(nrm[:, :, :1], 0.90)], axis=-1), "forest_nrm.png")

    # 5 Mud: farm soil
    alb = _pil(os.path.join(tx, "farm_soil_diff_4k.jpg"), mode="RGB")
    disp = _pil(os.path.join(tx, "farm_soil_disp_4k.png"), mode="L")[..., 0]
    alb = alb * np.array([0.72, 0.68, 0.62], dtype=np.float32)
    _save_rgba(np.concatenate([alb, disp[..., None]], axis=-1), "mud_alb.png")
    nrm = _normal_from_height(disp, 1.5)
    _save_rgba(np.concatenate([nrm[:, :, :2], np.ones_like(nrm[:, :, :1]), np.full_like(nrm[:, :, :1], 0.70)], axis=-1), "mud_nrm.png")

    # 7 Gravel: rocky ground 02
    alb = _pil(os.path.join(tx, "rocks_ground_02_col_4k.jpg"), mode="RGB")
    lum = alb.mean(axis=-1)
    hgt = np.asarray(Image.fromarray((lum * 255).astype(np.uint8), "L").filter(_GaussBlur(1.2))).astype(np.float32) / 255.0
    _save_rgba(np.concatenate([alb, hgt[..., None]], axis=-1), "gravel_alb.png")
    nrm = _normal_from_height(hgt, 1.6)
    _save_rgba(np.concatenate([nrm[:, :, :2], np.ones_like(nrm[:, :, :1]), np.full_like(nrm[:, :, :1], 0.92)], axis=-1), "gravel_nrm.png")

    # 6 Tundra: dry golden grass, derived from the grass set
    g_alb = _pil(os.path.join(demo, "ground037_alb_ht.png"), mode="RGB")
    dry = g_alb * np.array([1.10, 0.96, 0.55], dtype=np.float32)
    lum = dry.mean(axis=-1, keepdims=True)
    dry = np.clip(lum * 0.45 + dry * 0.55, 0.0, 1.0)
    g_h = _pil(os.path.join(demo, "ground037_alb_ht.png"), mode="RGBA")[..., 3]
    _save_rgba(np.concatenate([dry, g_h[..., None]], axis=-1), "tundra_alb.png")
    _save_rgba(_pil(os.path.join(demo, "ground037_nrm_rgh.png")), "tundra_nrm.png")

    # 3 Snow: procedural
    low = _blur_noise(rng, TEX_SIZE, 22.0)
    mid = _blur_noise(rng, TEX_SIZE, 5.0)
    fine = rng.random((TEX_SIZE, TEX_SIZE)).astype(np.float32)
    base = 0.90 + 0.05 * (low - 0.5) + 0.03 * (mid - 0.5) + 0.015 * (fine - 0.5)
    snow = np.stack([base * 0.94, base * 0.965, np.clip(base * 1.02, 0, 1)], axis=-1)
    hgt = np.clip(0.5 + 0.35 * (low - 0.5) + 0.25 * (mid - 0.5) + 0.06 * (fine - 0.5), 0, 1)
    _save_rgba(np.concatenate([snow, hgt[..., None]], axis=-1), "snow_alb.png")
    nrm = _normal_from_height(hgt, 0.55)
    _save_rgba(np.concatenate([nrm[:, :, :2], np.ones_like(nrm[:, :, :1]), np.full_like(nrm[:, :, :1], 0.52)], axis=-1), "snow_nrm.png")

    # 4 Sand: procedural with ripples and grain
    low = _blur_noise(rng, TEX_SIZE, 26.0)
    mid = _blur_noise(rng, TEX_SIZE, 6.0)
    fine = rng.random((TEX_SIZE, TEX_SIZE)).astype(np.float32)
    yy, xx = np.mgrid[0:TEX_SIZE, 0:TEX_SIZE].astype(np.float32)
    ripples = 0.5 + 0.5 * np.sin((xx * 0.044 + low * 9.0 + yy * 0.012))
    tone = 0.0 + 0.06 * (low - 0.5) + 0.04 * (mid - 0.5) + 0.035 * (fine - 0.5) + 0.03 * (ripples - 0.5)
    sand = np.stack([0.80 + tone, 0.72 + tone * 0.95, 0.56 + tone * 0.8], axis=-1)
    hgt = np.clip(0.5 + 0.30 * (mid - 0.5) + 0.20 * (ripples - 0.5) + 0.10 * (fine - 0.5), 0, 1)
    _save_rgba(np.concatenate([np.clip(sand, 0, 1), hgt[..., None]], axis=-1), "sand_alb.png")
    nrm = _normal_from_height(hgt, 0.9)
    _save_rgba(np.concatenate([nrm[:, :, :2], np.ones_like(nrm[:, :, :1]), np.full_like(nrm[:, :, :1], 0.90)], axis=-1), "sand_nrm.png")
    print("  textures written to", TEX_SRC_DIR)


# ----------------------------------------------------------------------------
# Stage 3: masks, control map, colour map
# ----------------------------------------------------------------------------

def build_masks(g):
    X, Z, h = g.X, g.Z, g.h
    gy, gx = np.gradient(h)
    slope = np.sqrt(gx * gx + gy * gy)            # rise / run
    sl = np.arctan(slope)                          # radians
    bw = g.biome_w
    swamp = g.swamp
    sf = g.sea_factor

    # ---- trails (smoothed polylines between POIs)
    poi_by_name = {p["name"]: p for p in g.pois}
    lake_by_name = {l["name"]: l for l in g.lakes}
    trails = []
    for ti, trail in enumerate(TRAILS):
        pts = []
        vias = TRAIL_VIA.get(ti, [])
        for i, (name, _) in enumerate(trail):
            if isinstance(name, (tuple, list)):
                pts.append((float(name[0]), float(name[1])))   # explicit anchor (cave mouth)
                continue
            if name in poi_by_name:
                p = poi_by_name[name]
                pts.append((p["x"], p["z"]))
            elif name in lake_by_name:
                lk = lake_by_name[name]
                pts.append((lk["x"], lk["z"]))
            if i < len(vias) and i == len(trail) - 2:
                pass
        if vias:
            pts = pts[:-1] + vias + pts[-1:]
        trails.append(chaikin(pts, 3))
    g.trails = trails
    trail_d = np.full(h.shape, 1e6, dtype=np.float32)
    for tr in trails:
        px = [p[0] for p in tr]
        pz = [p[1] for p in tr]
        za, zb, xa, xb = g.bbox(min(px) - 12, max(px) + 12, min(pz) - 12, max(pz) + 12)
        d, _ = polyline_dist_t(X[za:zb, xa:xb], Z[za:zb, xa:xb], tr)
        trail_d[za:zb, xa:xb] = np.minimum(trail_d[za:zb, xa:xb], d)

    # ---- rivers: nearest river distance / level / half width
    river_d = np.full(h.shape, 1e6, dtype=np.float32)
    river_lvl = np.zeros(h.shape, dtype=np.float32)
    river_hw = np.ones(h.shape, dtype=np.float32)
    g.rivers_dense = []
    for rv in RIVERS:
        pts = chaikin(rv["pts"], 4)
        g.rivers_dense.append({"name": rv["name"], "pts": pts, "levels": rv["levels"], "width": rv["width"], "seed": rv["seed"]})
        px = [p[0] for p in pts]
        pz = [p[1] for p in pts]
        za, zb, xa, xb = g.bbox(min(px) - 60, max(px) + 60, min(pz) - 60, max(pz) + 60)
        xs = X[za:zb, xa:xb]
        zs = Z[za:zb, xa:xb]
        d, t = polyline_dist_t(xs, zs, pts)
        lvl = profile(rv["levels"], t)
        hw = np.clip(rv["width"] * (0.75 + 0.55 * np.abs(noise2(xs, zs, 0.02, rv["seed"] + 2))) + 0.004 * 140.0, 2.6, 12.0)
        sub_d = river_d[za:zb, xa:xb]
        m = d < sub_d
        river_d[za:zb, xa:xb] = np.where(m, d, sub_d)
        river_lvl[za:zb, xa:xb] = np.where(m, lvl, river_lvl[za:zb, xa:xb])
        river_hw[za:zb, xa:xb] = np.where(m, hw, river_hw[za:zb, xa:xb])
    # rivers only matter where terrain is at/near river level
    river_near = np.clip(1.0 - river_d / (river_hw * 3.0 + 4.0), 0.0, 1.0) * (h < river_lvl + 1.2)

    # ---- lakes proximity (distance to shore, lake level)
    lake_m = np.zeros(h.shape, dtype=np.float32)     # 1 inside lake water
    lake_id = np.zeros(h.shape, dtype=np.uint8)       # 1..N lake index for fitted lake water meshes
    lake_d = np.full(h.shape, 1e6, dtype=np.float32)  # distance in m from shoreline (inside)
    lake_lvl = np.zeros(h.shape, dtype=np.float32)
    for li, lk in enumerate(LAKES):
        cx, cz, r0, level = lk["x"], lk["z"], lk["r"], lk["level"]
        R = r0 * 2.2
        za, zb, xa, xb = g.bbox(cx - R, cx + R, cz - R, cz + R)
        xs = X[za:zb, xa:xb]
        zs = Z[za:zb, xa:xb]
        dx = xs - cx
        dz = zs - cz
        th = np.arctan2(dz, dx)
        rad = r0 * (1.0 + 0.17 * noise2(np.cos(th) * 2.4, np.sin(th) * 2.4, 1.0, lk["seed"]) + 0.075 * noise2(np.cos(th) * 8.0, np.sin(th) * 8.0, 1.0, lk["seed"] + 1))
        dd = np.sqrt(dx * dx + dz * dz)
        inside = (dd < rad)
        depth_in = (rad - dd).astype(np.float32)
        sub_m = lake_m[za:zb, xa:xb]
        sub_d = lake_d[za:zb, xa:xb]
        inside_mask = inside & (h[za:zb, xa:xb] < level + 0.25)
        lake_m[za:zb, xa:xb] = np.where(inside_mask, 1.0, sub_m)
        lake_id[za:zb, xa:xb] = np.where(inside_mask, np.uint8(li + 1), lake_id[za:zb, xa:xb])
        lake_d[za:zb, xa:xb] = np.where(inside, np.minimum(sub_d, depth_in), sub_d)
        lake_lvl[za:zb, xa:xb] = np.where(inside, level, lake_lvl[za:zb, xa:xb])

    # hard water mask (no vegetation / rock / sand only)
    water = (h < SEA_LEVEL + 0.25) | (lake_m > 0.5) | ((swamp > 0.4) & (h < 0.98)) | (river_near > 0.55)

    g.slope = slope.astype(np.float32)
    g.sl = sl
    g.trail_d = trail_d
    g.river_d = river_d
    g.river_lvl = river_lvl
    g.river_hw = river_hw
    g.lake_m = lake_m
    g.lake_id = lake_id
    g.lake_d = lake_d
    g.lake_lvl = lake_lvl
    g.water = water

    # ---- POI clearing mask (0 in the middle of a POI, 1 outside)
    clear = np.ones(h.shape, dtype=np.float32)
    for p in g.pois:
        R = p["r"] * 3.0
        za, zb, xa, xb = g.bbox(p["x"] - R, p["x"] + R, p["z"] - R, p["z"] + R)
        d = np.sqrt((X[za:zb, xa:xb] - p["x"]) ** 2 + (Z[za:zb, xa:xb] - p["z"]) ** 2)
        rr = p["r"] * 0.45
        clear[za:zb, xa:xb] = np.minimum(clear[za:zb, xa:xb], smoothstep(rr, rr * 1.7, d))
    g.poi_clear = clear
    g.trail_clear = smoothstep(2.2, 4.5, trail_d)

    # ---- biome weights shorthand
    wm, wt, wv, wc, wp, wca, we, wpk, wmi = (bw[k] for k in ("meadow", "taiga", "valley", "coast", "plateau", "canyon", "elder", "peaks", "mire"))

    # ---- vegetation density fields (0..1)
    nz = lambda f, s: fbm(X, Z, f, 3, s)
    clearings = smoothstep(-0.10, 0.10, fbm(X, Z, 0.0075, 3, 203))
    g.forest_dec = np.clip(
        wv * 0.95 * (0.25 + 0.75 * smoothstep(-0.22, -0.05, fbm(X, Z, 0.0075, 3, 203)))
        + wm * smoothstep(0.06, 0.42, nz(0.011, 201)) * 0.8
        + we * 0.3 + wt * 0.22 + wc * 0.25 * smoothstep(0.05, 0.4, nz(0.012, 202)),
        0.0, 1.0).astype(np.float32)
    g.forest_con = np.clip(
        wt * (0.55 + 0.45 * nz(0.008, 204))
        + wpk * smoothstep(70.0, 110.0, h) * (1.0 - smoothstep(150.0, 185.0, h)) * 0.75
        + we * 0.22 + wca * 0.15,
        0.0, 1.0).astype(np.float32)
    g.forest_twisted = np.clip(we * (0.62 + 0.38 * nz(0.01, 205)) + wp * 0.14 + swamp * 0.14 + wv * 0.05, 0.0, 1.0).astype(np.float32)
    g.forest_dead = np.clip(swamp * 0.60 + wca * 0.25 * (0.55 + 0.45 * nz(0.02, 206)) + wp * 0.10 + wpk * smoothstep(140.0, 190.0, h) * 0.25, 0.0, 1.0).astype(np.float32)

    # ---- texture weights (before normalisation), index = TEXTURES order
    # 0 grass, 1 forest floor, 2 rock, 3 snow, 4 sand, 5 mud, 6 tundra, 7 gravel
    tw = np.zeros((8,) + h.shape, dtype=np.float32)
    steep = smoothstep(0.62, 0.95, slope)
    trail_m = smoothstep(3.6, 0.5, trail_d) * (0.75 + 0.25 * nz(0.06, 219))   # worn trail strip
    high = smoothstep(150.0, 210.0, h)
    snow_line = smoothstep(172.0, 205.0, h + 20.0 * nz(0.009, 211) + 8.0 * nz(0.03, 212))
    snow = snow_line * (1.0 - 0.92 * steep) * (1.0 - smoothstep(175.0, 235.0, h) * 0.15)
    tw[3] = snow * 2.2

    rock = steep * 1.5 + high * (0.35 + 0.65 * smoothstep(0.35, 0.75, slope)) * (1.0 - snow * 0.6)
    rock += (wpca := np.clip((wp + wca + we * 0.4), 0, 1)) * smoothstep(0.45, 0.75, slope) * 0.8
    tw[2] = rock * 1.25

    beach = smoothstep(0.02, 0.35, sf) * smoothstep(3.2, 1.3, h + 0.9 * nz(0.02, 213)) * (1.0 - steep) * smoothstep(-0.4, 0.2, h)
    lakeshore = smoothstep(1.8, 0.25, np.where(lake_d < 1e5, lake_d, 1e5) + 2.5 * nz(0.03, 214)) * (h > lake_lvl - 0.2) * smoothstep(1.4, 0.3, h - lake_lvl + 0.35 * nz(0.05, 215))
    riverbank = smoothstep(1.0, 0.35, np.clip(river_d / (river_hw * 2.2), 0, 1)) * (h > river_lvl - 0.15) * smoothstep(1.2, 0.25, np.abs(h - river_lvl)) * 0.85
    tw[4] = (beach * 1.6 + lakeshore * 1.4 + riverbank) * (1.0 - snow)

    # gravel / scree: mountain foot, rocky shores, river bars, canyon rims
    scree = smoothstep(92.0, 135.0, h) * (1.0 - smoothstep(165.0, 200.0, h)) * smoothstep(0.25, 0.55, slope) * (wmi * 0.0 + 1.0)
    tw[7] = (scree * 0.9 + riverbank * 0.9 + smoothstep(0.03, 0.3, sf) * smoothstep(0.25, 0.6, slope) * 0.8 + smoothstep(0.35, 0.6, slope) * (1.0 - steep) * 0.35) * (1.0 - snow)
    # packed earth and gravel on the trails
    tw[7] = tw[7] + trail_m * 0.55 * (h > 0.5) * (1.0 - snow)
    tw[4] = tw[4] + trail_m * 0.30 * (h > 0.5) * (1.0 - snow)

    # mud: swamp + wet forest pockets + a worn strip on the trails
    tw[5] = (swamp * 1.35 * (0.6 + 0.4 * smoothstep(0.0, 0.4, nz(0.02, 216))) + trail_m * 0.80 + g.forest_dec * g.forest_con * 0.0) * (1.0 - snow * 0.7)
    tw[5] *= (h > 0.5).astype(np.float32)

    # forest floor under deciduous / conifer canopy and elder forest
    floor = np.clip(g.forest_dec * 0.95 + g.forest_con * 0.8 + g.forest_twisted * 0.9 + we * 0.25, 0.0, 1.0)
    tw[1] = floor * 1.25 * (1.0 - steep * 0.8) * (1.0 - snow)

    # tundra (dry grass): upper meadows below the snow line, canyon & plateau tops
    tw[6] = (smoothstep(58.0, 105.0, h + 14.0 * nz(0.012, 217)) * 0.95 + wca * 0.55 + wp * 0.35 + wpk * 0.4 * smoothstep(50.0, 95.0, h)) * (1.0 - snow) * (1.0 - steep) * (1.0 - np.clip(swamp * 1.5, 0, 1))

    # grass: baseline on open low/mid land
    tw[0] = (0.45 + 0.35 * np.clip(wm + wv + wt * 0.8 + wc * 0.9 + we * 0.5, 0, 1)) * (1.0 - steep * 0.85) * (1.0 - snow) * (1.0 - np.clip(swamp * 1.2, 0, 1)) * (1.0 - floor * 0.35) * (1.0 - np.clip(beach * 1.2, 0, 1))
    # never texture under water
    dry = np.where(water, 0.0, 1.0).astype(np.float32)

    # break up edges with noise
    tw *= (1.0 + 0.35 * nz(0.05, 218))[None, :, :]
    tw[:, water] = 0.0
    tw[2, water & (h < -0.5)] = 0.3      # sea bed = rock/sand mix
    tw[4, water & (h > -6.0) & (sf > 0.2)] = 0.9
    tw[2, water & (h <= -6.0)] = 0.6
    g.tex_w = tw
    g.tw_dry = dry
    g.snow_mask = snow
    g.beach = beach

    # ---- colormap: tint (multiplies albedo) + alpha = wetness (1 = dry, lower = glossy)
    tint = np.ones(h.shape + (3,), dtype=np.float32)
    palette = {
        "meadow": (1.00, 1.00, 0.90), "peaks": (0.95, 0.97, 1.00), "taiga": (0.84, 0.92, 0.86), "valley": (0.98, 1.00, 0.88),
        "coast": (1.00, 0.98, 0.92), "mire": (0.62, 0.64, 0.50), "plateau": (0.98, 0.92, 0.82), "canyon": (1.00, 0.86, 0.72), "elder": (0.76, 0.85, 0.74),
    }
    for k, c in palette.items():
        tint *= np.power(np.array(c, dtype=np.float32), bw[k][..., None])
    # large-scale brightness variation
    var = 1.0 + 0.14 * nz(0.004, 221) + 0.07 * nz(0.017, 222)
    tint *= var[..., None]
    # rock gets warmer/redder in the canyon, cooler and darker in the north mountains
    tint = tint * (1.0 + (np.array([1.08, 0.94, 0.86], dtype=np.float32) - 1.0) * (wca * 0.9)[..., None])
    tint *= (1.0 - 0.18 * high * (1.0 - snow))[..., None]
    # trails are a warm, light packed-earth tone rather than dark mud
    tint = np.clip(tint * (1.0 + 0.30 * trail_m[..., None]), 0.25, 1.0)
    wet = np.ones(h.shape, dtype=np.float32)
    wet -= 0.45 * np.clip(smoothstep(0.5, 0.0, h), 0, 1) * np.clip(sf * 2.5 + swamp, 0, 1)
    wet -= 0.30 * riverbank
    wet -= 0.20 * swamp * smoothstep(2.0, 0.9, h)
    wet -= 0.18 * lakeshore
    g.color = np.concatenate([np.clip(tint, 0.25, 1.0), np.clip(wet, 0.35, 1.0)[..., None]], axis=-1).astype(np.float32)


def paint_control(g):
    tw = g.tex_w
    n = tw.shape[0]
    order = np.argsort(-tw, axis=0)                   # (n, H, W) best first
    base = order[0]
    best = np.take_along_axis(tw, order[0:1], axis=0)[0]
    second = np.take_along_axis(tw, order[1:2], axis=0)[0]
    overlay = order[1]
    # blend = weight of overlay relative to base (0 = base, 1 = overlay)
    denom = np.maximum(best + second, 1e-4)
    blend = np.clip((second / denom) * 1.25 + 0.16 * fbm(g.X, g.Z, 0.09, 2, 231), 0.0, 1.0)
    blend = np.where(second < 0.02, 0.0, blend)
    word = (base.astype(np.uint32) << 27) | (overlay.astype(np.uint32) << 22) | ((blend * 255.0).astype(np.uint32) << 14)
    g.control_word = word.astype(np.uint32)


def write_terrain_files(g):
    os.makedirs(DATA_DIR, exist_ok=True)
    # height (row-major float32) - used by build_world.gd and instance placement
    g.h.astype("<f4").tofile(os.path.join(DATA_DIR, "height.f32"))
    g.control_word.astype("<u4").tofile(os.path.join(DATA_DIR, "control.bin"))
    c = np.clip(g.color * 255.0 + 0.5, 0, 255).astype(np.uint8)
    c.tobytes()
    open(os.path.join(DATA_DIR, "color.bin"), "wb").write(c.tobytes())
    # per-lake basin mask (lake index 1..N) used by water_builder.gd to fit the lake water mesh
    Image.fromarray(g.lake_id, mode="L").save(os.path.join(DATA_DIR, "lake_mask.png"), compress_level=6)
    print("  terrain data written")


# ----------------------------------------------------------------------------
# Stage 4: foliage mesh table and scatter
# ----------------------------------------------------------------------------

# id, asset name, lod0 range (m), cast shadows, height offset (m)
def mesh_table():
    table = []
    def add(names, rng, shadow=True, off=0.0, prefix=None):
        for i, n in enumerate(names):
            table.append({"id": len(table), "name": n, "file": "res://FBX/%s.fbx" % n, "range": rng, "shadow": shadow, "offset": off})
    add(["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "CommonTree_5"], 420.0)
    add(["Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5"], 460.0)
    add(["TwistedTree_1", "TwistedTree_2", "TwistedTree_3", "TwistedTree_4", "TwistedTree_5"], 430.0)
    add(["DeadTree_1", "DeadTree_2", "DeadTree_3", "DeadTree_4", "DeadTree_5"], 380.0)
    add(["Bush_Common", "Bush_Common_Flowers"], 150.0, True, -0.12)
    add(["Fern_1"], 85.0, False, -0.15)
    add(["Plant_1", "Plant_1_Big"], 95.0, False, -0.05)
    add(["Plant_7", "Plant_7_Big"], 70.0, False, -0.04)
    add(["Clover_1", "Clover_2"], 65.0, False, -0.03)
    add(["Flower_3_Single", "Flower_3_Group", "Flower_4_Single", "Flower_4_Group"], 90.0, False, -0.03)
    add(["Petal_1", "Petal_2", "Petal_3", "Petal_4", "Petal_5"], 50.0, False, 0.0)
    add(["Mushroom_Common", "Mushroom_Laetiporus"], 80.0, False, -0.04)
    add(["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3", "Pebble_Round_4", "Pebble_Round_5"], 60.0, False, -0.01)
    add(["Pebble_Square_1", "Pebble_Square_2", "Pebble_Square_3", "Pebble_Square_4", "Pebble_Square_5", "Pebble_Square_6"], 60.0, False, -0.01)
    add(["RockPath_Round_Small_1", "RockPath_Round_Small_2", "RockPath_Round_Small_3", "RockPath_Round_Thin", "RockPath_Round_Wide", "RockPath_Square_Small_1", "RockPath_Square_Small_2", "RockPath_Square_Small_3", "RockPath_Square_Thin", "RockPath_Square_Wide"], 75.0, False, -0.02)
    add(["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"], 340.0, True, -0.35)
    add(["Grass_Common_Short", "Grass_Common_Tall", "Grass_Wispy_Short", "Grass_Wispy_Tall"], 80.0, False, -0.02)
    return table


def _rot_y(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], dtype=np.float64)


def _basis_from(yaw, scale, nx, ny, nz, align):
    """Yaw about up, then tilt the up axis toward the terrain normal by `align`."""
    up = np.array([0.0, 1.0, 0.0])
    n = np.array([nx, ny, nz], dtype=np.float64)
    n = n / (np.linalg.norm(n) + 1e-9)
    n = up * (1.0 - align) + n * align
    n = n / (np.linalg.norm(n) + 1e-9)
    axis = np.cross(up, n)
    s = np.linalg.norm(axis)
    c = float(np.clip(up @ n, -1.0, 1.0))
    if s < 1e-6:
        R = np.eye(3)
    else:
        axis = axis / s
        K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
        R = np.eye(3) + s * K + (1 - c) * (K @ K)
    return (R @ _rot_y(yaw)).astype(np.float32) * scale


def _normals(g):
    gy, gx = np.gradient(g.h)
    nz = 1.0 / np.sqrt(gx * gx + gy * gy + 1.0)
    return (-gx * nz).astype(np.float32), nz.astype(np.float32), (-gy * nz).astype(np.float32)


def scatter_instances(g):
    rng = np.random.default_rng(1234)
    X, Z, h = g.X, g.Z, g.h
    NX, NY, NZ = _normals(g)
    slope = g.slope
    water = g.water
    ok = (~water) & (g.poi_clear > 0.05) & (g.trail_clear > 0.05)
    not_steep = slope < 0.8
    gentle = slope < 0.55
    bw = g.biome_w

    out = {}
    counts = {}

    def add_instances(mesh_id, xs, zs, s_lo, s_hi, align=0.0, tilt=0.04, sink=0.0, yaw=None):
        n = len(xs)
        if n == 0:
            return
        ix = np.clip((xs + HALF).round().astype(np.int32), 0, W - 1)
        iz = np.clip((zs + HALF).round().astype(np.int32), 0, W - 1)
        arr = np.zeros((n, 12), dtype=np.float32)
        ya = rng.uniform(0.0, 2 * math.pi, n) if yaw is None else yaw
        sc = rng.uniform(s_lo, s_hi, n) * (1.0 + 0.0 * ya)
        nx, ny, nz = NX[iz, ix], NY[iz, ix], NZ[iz, ix]
        for i in range(n):
            b = _basis_from(ya[i], sc[i], nx[i], ny[i], nz[i], align)
            if tilt > 0.0:
                # small random lean
                ax = rng.normal(0.0, tilt, 3)
                a = np.linalg.norm(ax)
                if a > 1e-6:
                    ax = ax / a
                    th = rng.normal(0.0, tilt)
                    K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
                    R = np.eye(3) + math.sin(th) * K + (1 - math.cos(th)) * (K @ K)
                    b = (R @ b.astype(np.float64)).astype(np.float32)
            arr[i, :9] = b.ravel()
            arr[i, 9] = xs[i]
            arr[i, 10] = -sink
            arr[i, 11] = zs[i]
        out.setdefault(mesh_id, []).append(arr)
        counts[mesh_id] = counts.get(mesh_id, 0) + n

    def sample(mask, density, extra_ok=None, max_count=None):
        m = np.clip(mask, 0.0, 1.0) * ok.astype(np.float32)
        if extra_ok is not None:
            m = m * extra_ok
        total = float(m.sum())
        n = int(round(density * total))
        if max_count is not None:
            n = min(n, max_count)
        if n <= 0:
            return np.zeros(0, dtype=np.float32), np.zeros(0, dtype=np.float32)
        acc_x = []
        acc_z = []
        got = 0
        tries = 0
        while got < n and tries < 12:
            tries += 1
            need = n - got
            batch = max(need * 6, 20000)
            cx = rng.integers(0, W, batch)
            cz = rng.integers(0, W, batch)
            p = m[cz, cx]
            keep = rng.random(batch) < p
            kx = cx[keep]
            kz = cz[keep]
            if len(kx) > need:
                kx = kx[:need]
                kz = kz[:need]
            acc_x.append(kx)
            acc_z.append(kz)
            got += len(kx)
        xs = np.concatenate(acc_x).astype(np.float32) + rng.uniform(-0.5, 0.5, got).astype(np.float32) - HALF
        zs = np.concatenate(acc_z).astype(np.float32) + rng.uniform(-0.5, 0.5, got).astype(np.float32) - HALF
        return xs[:n], zs[:n]

    # neighbour mask: close to spawn, trails and POIs -> denser ground cover where the player walks
    d0 = np.sqrt(X * X + Z * Z)
    near = np.clip(1.0 - d0 / 520.0, 0.0, 1.0) ** 1.5
    near = np.maximum(near, np.clip(1.0 - g.trail_d / 70.0, 0.0, 1.0))
    near = np.maximum(near, 1.0 - g.poi_clear * 2.2)   # around POIs
    near = np.clip(near, 0.0, 1.0).astype(np.float32)

    names = {m["name"]: m["id"] for m in g.meshes}

    # ----- trees
    dec_ok = not_steep & gentle
    for i in range(1, 6):
        xs, zs = sample(g.forest_dec * (1.0 - g.forest_con * 0.35), 0.0042, dec_ok, 9000)
        add_instances(names["CommonTree_%d" % i], xs, zs, 0.85, 1.35, 0.0, 0.035, 0.25)
    for i in range(1, 6):
        xs, zs = sample(g.forest_con, 0.0052, not_steep, 11000)
        add_instances(names["Pine_%d" % i], xs, zs, 0.85, 1.4, 0.0, 0.035, 0.25)
    for i in range(1, 6):
        xs, zs = sample(g.forest_twisted, 0.0013, gentle, 3000)
        add_instances(names["TwistedTree_%d" % i], xs, zs, 0.8, 1.25, 0.0, 0.04, 0.22)
    for i in range(1, 6):
        xs, zs = sample(g.forest_dead, 0.0017, not_steep, 3500)
        add_instances(names["DeadTree_%d" % i], xs, zs, 0.75, 1.25, 0.0, 0.05, 0.32)

    # ----- bushes / ferns / plants / flowers / mushrooms
    forest_any = np.clip(g.forest_dec + g.forest_con + g.forest_twisted, 0.0, 1.0)
    open_land = np.clip(g.biome_w["meadow"] + g.biome_w["valley"] * 0.9 + g.biome_w["coast"] * 0.6 + g.biome_w["taiga"] * 0.5, 0, 1) * (1.0 - g.snow_mask) * (1.0 - g.swamp * 0.8)
    for nme in ["Bush_Common", "Bush_Common_Flowers"]:
        xs, zs = sample(forest_any * 0.55 + open_land * 0.35, 0.0075, gentle, 6000)
        add_instances(names[nme], xs, zs, 0.7, 1.3, 0.0, 0.06, 0.12)
    xs, zs = sample(forest_any * 0.9 + g.swamp * 0.5, 0.006, gentle, 5000)
    add_instances(names["Fern_1"], xs, zs, 0.45, 0.85, 0.05, 0.08, 0.1)
    for nme, dens, slo, shi in [("Plant_1", 0.0055, 0.8, 1.4), ("Plant_1_Big", 0.0018, 0.7, 1.2), ("Plant_7", 0.006, 0.7, 1.3), ("Plant_7_Big", 0.002, 0.7, 1.2)]:
        xs, zs = sample(forest_any * 0.8 + g.swamp * 0.6, dens, gentle, 6000)
        add_instances(names[nme], xs, zs, slo, shi, 0.05, 0.05, 0.03)
    for nme in ["Clover_1", "Clover_2"]:
        xs, zs = sample(open_land * (0.55 + 0.6 * near), 0.006, gentle, 5000)
        add_instances(names[nme], xs, zs, 0.8, 1.5, 0.1, 0.05, 0.02)
    flower_land = open_land * (0.35 + 0.75 * near) * smoothstep(-0.05, 0.25, fbm(X, Z, 0.008, 3, 241))
    for nme, dens, slo, shi in [("Flower_3_Single", 0.0022, 0.8, 1.4), ("Flower_3_Group", 0.0010, 0.8, 1.3), ("Flower_4_Single", 0.0022, 0.8, 1.4), ("Flower_4_Group", 0.0010, 0.8, 1.3)]:
        xs, zs = sample(flower_land + g.poi_clear * 0.0, dens, gentle, 3000)
        add_instances(names[nme], xs, zs, slo, shi, 0.06, 0.05, 0.02)
    for nme, dens, slo, shi in [("Petal_1", 0.0018, 0.8, 1.5), ("Petal_2", 0.0018, 0.8, 1.5), ("Petal_3", 0.0016, 0.8, 1.5), ("Petal_4", 0.002, 0.8, 1.5), ("Petal_5", 0.0014, 0.8, 1.5)]:
        xs, zs = sample(flower_land, dens, gentle, 2500)
        add_instances(names[nme], xs, zs, slo, shi, 0.12, 0.04, 0.01)
    for nme, dens, slo, shi in [("Mushroom_Common", 0.0018, 0.8, 1.6), ("Mushroom_Laetiporus", 0.0010, 0.7, 1.3)]:
        xs, zs = sample(forest_any + g.swamp * 0.7, dens, gentle, 3000)
        add_instances(names[nme], xs, zs, slo, shi, 0.1, 0.05, 0.02)

    # ----- grass (dense where the player walks, sparse further out)
    grass_cover = np.clip(open_land * 0.85 + g.forest_dec * 0.35 + bw["meadow"] * 0.5, 0.0, 1.0) * (1.0 - g.snow_mask) * (1.0 - g.swamp) * (slope < 0.6) * (g.tex_w[5] < 0.7) * (g.river_d > g.river_hw * 1.4 + 2.0) * (g.trail_d > 1.2) * (g.lake_d > 2.0)
    grass_cover = grass_cover * g.poi_clear
    grass_near = grass_cover * near
    for nme, dens, dens_near, slo, shi in [("Grass_Common_Short", 0.05, 0.35, 0.7, 1.3), ("Grass_Common_Tall", 0.035, 0.22, 0.65, 1.25), ("Grass_Wispy_Short", 0.03, 0.18, 0.7, 1.3), ("Grass_Wispy_Tall", 0.03, 0.18, 0.65, 1.25)]:
        xa, za = sample(grass_cover, dens, None)
        xb, zb = sample(grass_near, dens_near, None)
        xs = np.concatenate([xa, xb])
        zs = np.concatenate([za, zb])
        add_instances(names[nme], xs, zs, slo, shi, 0.25, 0.09, 0.0)

    # ----- rocks & pebbles
    rocky = np.clip(smoothstep(0.35, 0.6, slope) + g.snow_mask * 0.3 + g.biome_w["canyon"] * 0.35 + g.biome_w["peaks"] * 0.6, 0, 1) * (~g.water).astype(np.float32) * g.poi_clear * g.trail_clear
    for nme in ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"]:
        for dens, slo, shi, lim in [(0.0022, 0.9, 2.2, 3000), (0.0012, 0.5, 1.1, 2000)]:
            xs, zs = sample(rocky, dens, not_steep, lim)
            add_instances(names[nme], xs, zs, slo, shi, 0.55 if slo > 0.8 else 0.2, 0.25, 0.3 if slo > 0.8 else 0.12)
    pebble_mask = np.clip(g.beach * 1.2 + np.clip(1.0 - g.river_d / (g.river_hw * 3.5), 0, 1) * 0.8 + smoothstep(2.5, 0.0, g.trail_d) * 0.7 + np.clip(1.0 - g.lake_d / 3.0, 0, 1) * 0.7 + rocky * 0.25, 0, 1) * (~g.water).astype(np.float32)
    for i in range(1, 6):
        xs, zs = sample(pebble_mask, 0.004, gentle, 1600)
        add_instances(names["Pebble_Round_%d" % i], xs, zs, 0.8, 2.2, 0.4, 0.08, 0.02)
    for i in range(1, 7):
        xs, zs = sample(pebble_mask, 0.004, gentle, 1600)
        add_instances(names["Pebble_Square_%d" % i], xs, zs, 0.8, 2.2, 0.4, 0.08, 0.02)

    # ----- path stones along the trails
    path_names = ["RockPath_Round_Small_1", "RockPath_Round_Small_2", "RockPath_Round_Small_3", "RockPath_Round_Thin", "RockPath_Round_Wide", "RockPath_Square_Small_1", "RockPath_Square_Small_2", "RockPath_Square_Small_3", "RockPath_Square_Thin", "RockPath_Square_Wide"]
    px_list = []
    pz_list = []
    for tr in g.trails:
        seg, cum = polyline_sample(tr)
        total = cum[-1]
        s = 1.5 + rng.uniform(0, 1.5)
        while s < total - 1.5:
            i = int(np.searchsorted(cum, s)) - 1
            i = min(max(i, 0), len(tr) - 2)
            u = (s - cum[i]) / max(seg[i], 1e-6)
            x = tr[i][0] + (tr[i + 1][0] - tr[i][0]) * u
            z = tr[i][1] + (tr[i + 1][1] - tr[i][1]) * u
            # skip where the trail crosses water
            ix = int(np.clip(round(x + HALF), 0, W - 1))
            iz = int(np.clip(round(z + HALF), 0, W - 1))
            if not water[iz, ix] and slope[iz, ix] < 0.5:
                px_list.append(x + rng.normal(0, 0.5))
                pz_list.append(z + rng.normal(0, 0.5))
            s += rng.uniform(1.8, 3.4)
    px_arr = np.array(px_list, dtype=np.float32)
    pz_arr = np.array(pz_list, dtype=np.float32)
    k = len(px_arr)
    assign = rng.integers(0, len(path_names), k)
    for j, nme in enumerate(path_names):
        sel = assign == j
        if sel.any():
            add_instances(names[nme], px_arr[sel], pz_arr[sel], 0.75, 1.25, 0.25, 0.05, 0.03)

    g.counts = counts
    g.instances = {}
    for mid, chunks in out.items():
        g.instances[mid] = np.concatenate(chunks, axis=0)
    return counts


def write_instances(g):
    manifest = []
    for m in g.meshes:
        mid = m["id"]
        arr = g.instances.get(mid)
        if arr is None:
            continue
        # columns: basis(9), x, y_offset, z
        arr = np.ascontiguousarray(arr, dtype="<f4")
        manifest.append({"id": mid, "name": m["name"], "count": int(len(arr))})
        arr.tofile(os.path.join(DATA_DIR, "instances_%d.bin" % mid))
    return manifest


# ----------------------------------------------------------------------------
# Stage 5: caves, waterfalls, metadata
# ----------------------------------------------------------------------------

def place_caves(g):
    h = g.h
    gy, gx = np.gradient(h)
    out = []
    for (name, x, z, heading_deg, length, width) in CAVES:
        best = None
        for rad in range(0, 420, 8):
            n = 28 if rad > 0 else 1
            for i in range(n):
                ang = 2 * math.pi * i / n
                cx = x + math.cos(ang) * rad
                cz = z + math.sin(ang) * rad
                ix = int(round(cx + HALF))
                iz = int(round(cz + HALF))
                if not (4 <= ix < W - 4 and 4 <= iz < W - 4):
                    continue
                hv = float(h[iz, ix])
                if not (12.0 < hv < 260.0):
                    continue
                sx = float(gx[iz, ix])
                sz = float(gy[iz, ix])
                sp = math.hypot(sx, sz)
                if not (0.32 < sp < 1.8):
                    continue
                # look uphill
                ux, uz = sx / sp, sz / sp
                h_ahead = float(h[int(np.clip(iz + uz * 22, 0, W - 1)), int(np.clip(ix + ux * 22, 0, W - 1))])
                if h_ahead - hv < 5.0:
                    continue
                if g.water[iz, ix]:
                    continue
                best = (cx, cz, hv, ux, uz, sp, h_ahead - hv)
                break
            if best is not None:
                break
        if best is None:
            print("  WARNING: no cave spot for", name)
            continue
        cx, cz, hv, ux, uz, sp, rise22 = best
        out.append({"name": name, "x": round(cx, 2), "z": round(cz, 2), "y": round(hv, 2), "dir_x": round(ux, 4), "dir_z": round(uz, 4), "length": length, "width": width, "rise": round(rise22 / 22.0, 3)})
    g.caves = out


def river_water_data(g):
    out = []
    falls = []
    for rv in g.rivers_dense:
        pts = rv["pts"]
        seg, cum = polyline_sample(pts)
        total = cum[-1]
        samples = []
        step = 6.0
        s = 0.0
        while s <= total + 1e-3:
            i = int(np.searchsorted(cum, s)) - 1
            i = min(max(i, 0), len(pts) - 2)
            u = (s - cum[i]) / max(seg[i], 1e-6)
            x = pts[i][0] + (pts[i + 1][0] - pts[i][0]) * u
            z = pts[i][1] + (pts[i + 1][1] - pts[i][1]) * u
            t = s / total
            lvl = float(profile(rv["levels"], np.array([t], dtype=np.float32))[0])
            hw = float(np.clip(rv["width"] * (0.75 + 0.55 * abs(float(noise2(np.array([x], dtype=np.float32), np.array([z], dtype=np.float32), 0.02, rv["seed"] + 2)[0]))) + 0.56, 2.6, 12.0))
            samples.append((x, z, lvl, hw, s))
            s += step
        # falls: where the level drops quickly
        for k in range(len(samples) - 1):
            drop = samples[k][2] - samples[k + 1][2]
            if drop > 3.5:
                a = samples[max(0, k - 1)]
                b = samples[min(len(samples) - 1, k + 2)]
                dx, dz = b[0] - a[0], b[1] - a[1]
                ln = math.hypot(dx, dz) + 1e-6
                falls.append({"river": rv["name"], "x": round(samples[k][0], 2), "z": round(samples[k][1], 2), "top": round(samples[k][2], 2), "bottom": round(samples[min(len(samples) - 1, k + 2)][2], 2), "dir_x": round(dx / ln, 4), "dir_z": round(dz / ln, 4), "width": round(samples[k][3] * 1.5, 2)})
        out.append({"name": rv["name"], "points": [[round(x, 2), round(z, 2), round(l, 2), round(w, 2)] for (x, z, l, w, s) in samples]})
    g.river_water = out
    g.falls = falls


# ----------------------------------------------------------------------------
# Stage 4b: Proton Scatter layers - biome probability masks + layer manifest
# ----------------------------------------------------------------------------

SCATTER_DIR = os.path.join(DATA_DIR, "scatter_masks")


def _scatter_item(asset, proportion=1.0, rng=120.0, shadow=False, offset=0.0, material=""):
    """asset: plain name = baked FBX scene in World/Meshes, 'env:' = generated prop, 'glb:' = project GLB."""
    if asset.startswith("env:"):
        path = "res://World/Meshes/Env/%s.scn" % asset[4:]
    elif asset.startswith("glb:"):
        path = "res://Assets/%s.glb" % asset[4:]
    else:
        path = "res://World/Meshes/%s.scn" % asset
    return {"path": path, "proportion": proportion, "range": rng, "shadow": shadow, "offset": offset, "material": material}


def write_scatter_masks(g):
    """Writes one 8-bit probability mask per Proton Scatter layer (1 byte per metre) and the
    layer manifest (mask, target instance count, scale/rotation rules, item list, visibility
    range) into world.json. The Godot modifier World/Scatter/mask_scatter_modifier.gd samples
    these masks deterministically with the Proton Scatter global seed."""
    os.makedirs(SCATTER_DIR, exist_ok=True)
    X, Z, h = g.X, g.Z, g.h
    slope = g.slope
    water = g.water
    bw = g.biome_w
    ok = (~water) & (g.poi_clear > 0.05) & (g.trail_clear > 0.05)
    not_steep = slope < 0.8
    gentle = slope < 0.55
    ok_gen = ok & gentle
    ok_forest = ok & not_steep
    nz = lambda f, s: fbm(X, Z, f, 3, s)
    forest_dec, forest_con, forest_twisted, forest_dead = g.forest_dec, g.forest_con, g.forest_twisted, g.forest_dead
    forest_any = np.clip(forest_dec + forest_con + forest_twisted, 0.0, 1.0)
    open_land = np.clip(bw["meadow"] + bw["valley"] * 0.9 + bw["coast"] * 0.6 + bw["taiga"] * 0.5, 0, 1) * (1.0 - g.snow_mask) * (1.0 - g.swamp * 0.8)
    d0 = np.sqrt(X * X + Z * Z)
    near = np.clip(1.0 - d0 / 520.0, 0.0, 1.0) ** 1.5
    near = np.maximum(near, np.clip(1.0 - g.trail_d / 70.0, 0.0, 1.0))
    near = np.maximum(near, 1.0 - g.poi_clear * 2.2)
    near = np.clip(near, 0.0, 1.0).astype(np.float32)
    flower_land = open_land * (0.35 + 0.75 * near) * smoothstep(-0.05, 0.25, fbm(X, Z, 0.008, 3, 241))
    rocky = np.clip(smoothstep(0.35, 0.6, slope) + g.snow_mask * 0.3 + bw["canyon"] * 0.35 + bw["peaks"] * 0.6, 0, 1)
    pebble_mask = np.clip(g.beach * 1.2 + np.clip(1.0 - g.river_d / (g.river_hw * 3.5), 0, 1) * 0.8 + smoothstep(2.5, 0.0, g.trail_d) * 0.7 + np.clip(1.0 - g.lake_d / 3.0, 0, 1) * 0.7 + rocky * 0.25, 0, 1)

    # grass cover (same fields as the original scatter, thinned for Proton Scatter)
    grass_cover = np.clip(open_land * 0.85 + forest_dec * 0.35 + bw["meadow"] * 0.5, 0.0, 1.0) * (1.0 - g.snow_mask) * (1.0 - g.swamp) * (slope < 0.6) * (g.tex_w[5] < 0.7) * (g.river_d > g.river_hw * 1.4 + 2.0) * (g.trail_d > 1.2) * (g.lake_d > 2.0)
    grass_cover = (grass_cover * g.poi_clear).astype(np.float32)
    grass_near = grass_cover * near
    grass_mask = np.clip(grass_cover * (0.22 + 0.78 * near), 0.0, 1.0)

    # wetland / bank reeds: swamp pools, river shallows and lake rims, broken up by noise
    clump = np.clip(0.45 + 0.75 * nz(0.075, 261), 0.0, 1.0)
    reed = np.zeros(h.shape, dtype=np.float32)
    reed = np.maximum(reed, np.clip(g.swamp * 1.25, 0, 1) * np.clip((h + 0.25) / 0.5, 0, 1) * np.clip((1.9 - h) / 0.8, 0, 1))
    rv_edge = (g.river_d < g.river_hw * 2.0 + 1.2) & (h < g.river_lvl + 0.65) & (h > g.river_lvl - 1.3)
    reed = np.where(rv_edge, np.maximum(reed, 0.85), reed)
    lk_edge = (g.lake_d < 6.5) & (h < g.lake_lvl + 0.65) & (h > g.lake_lvl - 1.5)
    reed = np.where(lk_edge, np.maximum(reed, 0.75), reed)
    reed = reed * clump * g.poi_clear * smoothstep(1.0, 3.0, g.trail_d) * (slope < 0.45)

    # calm open water for lily pads (swamp pools, shallow lake margins)
    lily = np.clip(g.swamp * 1.1, 0, 1) * np.clip((0.75 - h) / 0.45, 0, 0.0 + 1.0) * clump
    lily = lily * g.poi_clear * (g.trail_d > 2.5)

    # steep rock: cliffs and crags on mountain flanks and canyon walls
    cliff = np.clip(smoothstep(0.55, 0.95, slope) * 0.9 + bw["peaks"] * 0.25 * smoothstep(0.3, 0.7, slope) + bw["canyon"] * 0.25, 0, 1)
    cliff = cliff * (~water) * g.poi_clear * smoothstep(2.0, 6.0, g.trail_d) * (slope < 1.9)

    # shoreline stones: beaches, river banks, lake rims
    shore = np.clip(g.beach * 1.15 + (g.river_d < g.river_hw * 2.4 + 1.0) * 0.65 + (g.lake_d < 7.0) * 0.6, 0, 1) * (~water) * g.poi_clear * g.trail_clear * (slope < 0.7)

    # deadwood on the forest floor, near the forest edge and in the swamp
    deadwood = np.clip(forest_any * 0.85 + g.swamp * 0.8 + open_land * 0.12, 0, 1) * ok_gen

    trail_stones = smoothstep(2.3, 0.2, g.trail_d) * (~water) * (g.poi_clear > 0.05) * (slope < 0.9) * (g.lake_d > 1.0)

    layers = []

    def layer(name, mask, density, cap, items, scale_min, scale_max, rng, offset, align=0.0, tilt=0.04, chunk=384.0, shadow=None, count=None, fixed_y=None, seed=None):
        m = np.nan_to_num(np.clip(mask, 0.0, 1.0)).astype(np.float32)
        q = (m * 255.0 + 0.5).astype(np.uint8)
        Image.fromarray(q, mode="L").save(os.path.join(SCATTER_DIR, name + ".png"), compress_level=6)
        n = int(round(density * float(m.sum()))) if count is None else int(count)
        n = min(n, cap)
        for it in items:
            it["offset"] = it.get("offset", 0.0)
        lay = {
            "name": name,
            "mask": "res://World/Data/scatter_masks/%s.png" % name,
            "count": n, "seed": int(seed if seed is not None else 5000 + len(layers) * 131),
            "scale_min": scale_min, "scale_max": scale_max,
            "offset": offset, "align": align, "tilt": tilt, "chunk": chunk,
            "items": items,
        }
        if fixed_y is not None:
            lay["fixed_y"] = float(fixed_y)
        layers.append(lay)
        print("    scatter %-18s count=%6d cover=%5.1f%%" % (name, n, 100.0 * float((m > 0.05).mean())))

    # ----- trees
    layer("trees_deciduous", forest_dec * (1.0 - 0.35 * forest_con) * ok_forest * gentle, 5 * 0.0042, 42000,
          [_scatter_item("CommonTree_%d" % i, 1.0, 430.0, True) for i in range(1, 6)],
          0.78, 1.42, 430.0, -0.25, align=0.0, tilt=0.035, chunk=512.0, seed=5001)
    layer("trees_conifer", forest_con * ok_forest, 5 * 0.0052, 52000,
          [_scatter_item("Pine_%d" % i, 1.0, 470.0, True) for i in range(1, 6)],
          0.78, 1.48, 470.0, -0.25, align=0.0, tilt=0.035, chunk=512.0, seed=5002)
    layer("trees_twisted", forest_twisted * ok_forest * gentle, 5 * 0.0013, 14000,
          [_scatter_item("TwistedTree_%d" % i, 1.0, 430.0, True) for i in range(1, 6)],
          0.75, 1.32, 430.0, -0.22, align=0.0, tilt=0.04, chunk=512.0, seed=5003)
    layer("trees_dead", forest_dead * ok_forest, 5 * 0.0017, 14000,
          [_scatter_item("DeadTree_%d" % i, 1.0, 390.0, True) for i in range(1, 6)],
          0.7, 1.32, 390.0, -0.32, align=0.05, tilt=0.07, chunk=512.0, seed=5004)

    # ----- bushes, ferns, plants
    layer("bushes", (forest_any * 0.55 + open_land * 0.35) * ok_gen, 2 * 0.0075, 16000,
          [_scatter_item("Bush_Common", 1.0, 160.0, True), _scatter_item("Bush_Common_Flowers", 0.9, 160.0, True)],
          0.62, 1.38, 160.0, -0.12, align=0.1, tilt=0.06, chunk=256.0, seed=5005)
    layer("ferns", (forest_any * 0.9 + g.swamp * 0.5) * ok_gen, 0.008, 14000,
          [_scatter_item("Fern_1", 1.0, 115.0)],
          0.45, 0.95, 115.0, -0.1, align=0.1, tilt=0.09, chunk=256.0, seed=5006)
    layer("plants", (forest_any * 0.8 + g.swamp * 0.6) * ok_gen, 0.0155, 16000,
          [_scatter_item("Plant_1", 55), _scatter_item("Plant_1_Big", 18), _scatter_item("Plant_7", 60), _scatter_item("Plant_7_Big", 20)],
          0.7, 1.35, 100.0, -0.03, align=0.06, tilt=0.06, chunk=256.0, seed=5007)

    # ----- meadow ground cover
    layer("clover", open_land * (0.55 + 0.6 * near) * ok_gen, 0.012, 12000,
          [_scatter_item("Clover_1", 1.0, 70.0), _scatter_item("Clover_2", 1.0, 70.0)],
          0.8, 1.5, 70.0, -0.02, align=0.15, tilt=0.05, chunk=192.0, seed=5008)
    layer("wildflowers", flower_land * ok_gen, 0.022, 9000,
          [_scatter_item("Flower_3_Single", 2.2, 95.0), _scatter_item("Flower_3_Group", 1.0, 95.0), _scatter_item("Flower_4_Single", 2.2, 95.0), _scatter_item("Flower_4_Group", 1.0, 95.0)],
          0.8, 1.4, 95.0, -0.02, align=0.06, tilt=0.06, chunk=192.0, seed=5009)
    layer("petals", flower_land * ok_gen, 0.02, 9000,
          [_scatter_item("Petal_%d" % i, p, 60.0) for i, p in zip(range(1, 6), [1.8, 1.8, 1.6, 2.0, 1.4])],
          0.8, 1.5, 60.0, -0.01, align=0.12, tilt=0.05, chunk=160.0, seed=5010)
    layer("mushrooms", (forest_any + g.swamp * 0.8) * ok_gen, 0.0028, 6000,
          [_scatter_item("Mushroom_Common", 1.8, 80.0), _scatter_item("Mushroom_Laetiporus", 1.0, 80.0)],
          0.8, 1.6, 80.0, -0.02, align=0.1, tilt=0.06, chunk=192.0, seed=5011)
    grass_count = int(round(0.55 * float(grass_cover.sum()) + 3.1 * float(grass_near.sum())))
    layer("grass", grass_mask, 0.0, 210000,
          [_scatter_item("Grass_Common_Short", 50), _scatter_item("Grass_Common_Tall", 35), _scatter_item("Grass_Wispy_Short", 30), _scatter_item("Grass_Wispy_Tall", 30)],
          0.65, 1.3, 90.0, -0.02, align=0.25, tilt=0.09, chunk=384.0, shadow=False, count=min(grass_count, 210000), seed=5012)

    # ----- rocks, cliffs, pebbles, trail stones
    layer("boulders", rocky * ok_forest, 0.0034, 9000,
          [_scatter_item("Rock_Medium_%d" % i, 1.0, 340.0, True) for i in range(1, 4)] + [_scatter_item("env:Boulder_Granite_A", 0.6, 360.0, True), _scatter_item("env:Boulder_Granite_B", 0.5, 360.0, True)],
          0.85, 2.1, 360.0, -0.3, align=0.55, tilt=0.28, chunk=384.0, seed=5013)
    layer("cliffs", cliff, 0.0007, 1400,
          [_scatter_item("env:Cliff_Spire_A", 1.0, 540.0, True), _scatter_item("env:Cliff_Spire_B", 1.0, 540.0, True), _scatter_item("env:Boulder_Granite_A", 1.2, 420.0, True)],
          0.9, 2.4, 540.0, -1.2, align=0.65, tilt=0.26, chunk=512.0, seed=5014)
    layer("pebbles", pebble_mask * ok_gen, 0.044, 20000,
          [_scatter_item("Pebble_Round_%d" % i, 1.0, 70.0) for i in range(1, 6)] + [_scatter_item("Pebble_Square_%d" % i, 1.0, 70.0) for i in range(1, 7)],
          0.8, 2.2, 70.0, -0.02, align=0.4, tilt=0.08, chunk=256.0, seed=5015)
    ts_sum = max(float(trail_stones.sum()), 1.0)
    layer("trail_stones", trail_stones, 4200.0 / ts_sum, 4200,
          [_scatter_item("RockPath_Round_Small_%d" % i, 1.0) for i in range(1, 4)] + [_scatter_item(n, 1.0) for n in ["RockPath_Round_Thin", "RockPath_Round_Wide", "RockPath_Square_Small_1", "RockPath_Square_Small_2", "RockPath_Square_Small_3", "RockPath_Square_Thin", "RockPath_Square_Wide"]],
          0.7, 1.25, 75.0, -0.03, align=0.3, tilt=0.05, chunk=256.0, seed=5016)

    # ----- forest debris
    layer("deadwood", deadwood, 0.0010, 3000,
          [_scatter_item("glb:Forest_Debris/Fallen_Log_Medium", 1.0, 180.0, True, material="bark"), _scatter_item("glb:Forest_Debris/Branch_Deadwood", 1.7, 180.0, material="bark"), _scatter_item("glb:Forest_Debris/Tree_Stump", 0.8, 180.0, True, material="bark")],
          0.8, 1.45, 180.0, -0.05, align=0.15, tilt=0.06, chunk=256.0, seed=5017)

    # ----- wetland, shoreline and water plants
    layer("reeds", reed, 0.085, 14000,
          [_scatter_item("env:Reed_Cluster_A", 1.0, 150.0), _scatter_item("env:Reed_Cluster_B", 0.8, 150.0), _scatter_item("env:Cattail_A", 0.9, 150.0)],
          0.8, 1.5, 150.0, -0.08, align=0.05, tilt=0.07, chunk=256.0, seed=5018)
    layer("shore_rocks", shore, 0.025, 6000,
          [_scatter_item("env:Boulder_Granite_A", 1.0, 220.0, True), _scatter_item("env:Boulder_Mossy_A", 1.0, 220.0, True), _scatter_item("Rock_Medium_1", 0.8, 220.0, True), _scatter_item("Pebble_Round_1", 1.4, 120.0), _scatter_item("Pebble_Square_1", 1.4, 120.0)],
          0.8, 2.0, 220.0, -0.25, align=0.5, tilt=0.2, chunk=256.0, seed=5019)
    layer("lilies", lily, 0.06, 1500,
          [_scatter_item("env:Lily_Pad_A", 1.0, 90.0), _scatter_item("env:Lily_Pad_B", 0.8, 90.0)],
          0.8, 1.5, 90.0, 0.0, align=0.0, tilt=0.0, chunk=192.0, fixed_y=0.92, seed=5020)

    g.scatter_layers = layers
    print("  scatter layers: %d, target instances: %d" % (len(layers), sum(l["count"] for l in layers)))


def find_ponds(g):
    """Finds natural closed depressions (rock basins) that can hold a small pond. A candidate is
    accepted only if a ring around it is higher than its lowest point (no spill), the basin floor
    is mostly below the spill level, and the ground just outside the rim never dips below it, so
    the water surface can never leak or float. Only a few well separated ponds are kept."""
    h = g.h
    a = h.astype(np.float32).copy()
    for _ in range(2):
        a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5.0
    mn = a.copy()
    for k in range(1, 5):
        mn = np.minimum(mn, np.roll(a, k, 0))
        mn = np.minimum(mn, np.roll(a, -k, 0))
    mn2 = mn.copy()
    for k in range(1, 5):
        mn2 = np.minimum(mn2, np.roll(mn, k, 1))
        mn2 = np.minimum(mn2, np.roll(mn, -k, 1))
    ys, xs = np.where((a == mn2) & (h > 1.5) & (h < 150) & (~g.water) & (g.trail_d > 10) & (g.poi_clear > 0.85))
    ang = np.linspace(0.0, 2.0 * math.pi, 72, endpoint=False)
    ca, sa = np.cos(ang), np.sin(ang)
    cands = []
    for iz, ix in zip(ys, xs):
        x = float(ix - HALF)
        z = float(iz - HALF)
        if abs(x) > 1440 or abs(z) > 1440:
            continue
        hc = float(h[iz, ix])
        if any((x - l["x"]) ** 2 + (z - l["z"]) ** 2 < (l["r"] * 1.5 + 30) ** 2 for l in g.lakes):
            continue
        if (x - 1600.0) ** 2 + (z - 1560.0) ** 2 < 1210.0 ** 2:
            continue
        for r in (6, 8, 11, 14, 18, 23, 29, 36):
            rx = np.clip(np.round(x + ca * (r + 1.5) + HALF).astype(int), 0, W - 1)
            rz = np.clip(np.round(z + sa * (r + 1.5) + HALF).astype(int), 0, W - 1)
            lvl = float(h[rz, rx].min())
            if lvl - hc < 0.55:
                continue
            sub = h[iz - r:iz + r + 1, ix - r:ix + r + 1]
            if sub.shape != (2 * r + 1, 2 * r + 1):
                break
            gy2, gx2 = np.mgrid[-r:r + 1, -r:r + 1]
            disk = gx2 * gx2 + gy2 * gy2 <= r * r
            if float((sub[disk] < lvl - 0.2).sum()) / float(disk.sum()) < 0.5:
                continue
            leak = False
            for rr in (r + 4, r + 6, r + 8):
                rx2 = np.clip(np.round(x + ca * rr + HALF).astype(int), 0, W - 1)
                rz2 = np.clip(np.round(z + sa * rr + HALF).astype(int), 0, W - 1)
                if float(h[rz2, rx2].min()) < lvl + 0.02:
                    leak = True
                    break
            if leak:
                continue
            depth = lvl - 0.25 - hc
            if depth < 0.45:
                continue
            cands.append({"x": round(x, 1), "z": round(z, 1), "r": int(r), "level": round(lvl - 0.2, 2), "depth": round(float(depth), 2)})
            break
    cands.sort(key=lambda c: -(c["depth"] * c["r"]))
    ponds = []
    for c in cands:
        if all((c["x"] - p["x"]) ** 2 + (c["z"] - p["z"]) ** 2 > 140.0 ** 2 for p in ponds):
            ponds.append(c)
        if len(ponds) >= 8:
            break
    g.ponds = ponds
    print("  ponds found: %d" % len(ponds))


def write_metadata(g, manifest):
    band_x = int(np.clip(round(-26 + HALF), 0, W - 1))
    # swamp water rectangle from the swamp mask
    sw = g.swamp > 0.35
    zs, xs = np.where(sw)
    swamp_rect = None
    if len(xs) > 100:
        swamp_rect = [float(xs.min() - HALF - 4), float(zs.min() - HALF - 4), float(xs.max() - HALF + 4), float(zs.max() - HALF + 4)]
    meta = {
        "world_size": W, "half": HALF, "region_size": REGION_SIZE, "sea_level": SEA_LEVEL,
        "spawn": {"x": 0.0, "z": 0.0},
        "textures": TEXTURES,
        "meshes": g.meshes,
        "lakes": [{"name": l["name"], "x": l["x"], "z": l["z"], "r": l["r"], "level": l["level"]} for l in LAKES],
        "ponds": getattr(g, "ponds", []),
        "rivers": g.river_water,
        "falls": g.falls,
        "swamp_rect": swamp_rect,
        "pois": g.pois,
        "caves": g.caves,
        "trails": [[[round(float(x), 2), round(float(z), 2)] for (x, z) in tr] for tr in g.trails],
        "scatter": getattr(g, "scatter_layers", []),
        "counts": manifest,
        "heights": {"min": float(g.h.min()), "max": float(g.h.max())},
    }
    with open(os.path.join(DATA_DIR, "world.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=1)


def _step(msg, t0):
    print("[%.1fs] %s" % (time.time() - t0, msg), flush=True)


def main():
    t0 = time.time()
    os.makedirs(DATA_DIR, exist_ok=True)
    _step("start: create grid", t0)
    g = Grid()
    if "--reuse" in sys.argv and load_height_cache(g):
        _step("height cache loaded", t0)
    else:
        _step("build height (this takes longest)...", t0)
        build_height(g)
    g.lakes = LAKES
    g.meshes = mesh_table()
    _step("write height preview", t0)
    preview_height(g)
    _step("height done", t0)

    _step("make terrain textures", t0)
    make_textures()
    _step("build masks", t0)
    build_masks(g)
    _step("paint control map", t0)
    paint_control(g)
    _step("write terrain files", t0)
    write_terrain_files(g)
    _step("terrain data written", t0)

    _step("place caves", t0)
    place_caves(g)
    _step("build river data", t0)
    river_water_data(g)
    _step("find ponds", t0)
    find_ponds(g)
    _step("write map previews", t0)
    preview_maps(g)

    _step("scatter instances", t0)
    scatter_instances(g)
    _step("write instance files", t0)
    manifest = write_instances(g)
    _step("write scatter masks", t0)
    write_scatter_masks(g)
    _step("write metadata", t0)
    write_metadata(g, manifest)
    total = sum(m["count"] for m in manifest)
    _step("done: %d instances over %d meshes" % (total, len(manifest)), t0)
    for m in manifest:
        print("    %3d %-24s %6d" % (m["id"], m["name"], m["count"]), flush=True)
    _step("finished", t0)


def preview_maps(g):
    """JPG previews of the texture/veg/water layout for development checks."""
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    step = max(1, g.h.shape[0] // 2048)
    pal = np.array([[110, 170, 70], [70, 95, 45], [140, 140, 140], [245, 248, 255], [225, 205, 150], [95, 75, 55], [190, 165, 90], [150, 145, 130]], dtype=np.float32)
    tw = g.tex_w[:, ::step, ::step]
    tot = np.maximum(tw.sum(axis=0), 1e-5)
    col = np.zeros(tw.shape[1:] + (3,), dtype=np.float32)
    for i in range(8):
        col += (tw[i] / tot)[..., None] * pal[i]
    water = g.water[::step, ::step]
    col[water] = [40, 80, 130]
    Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)).resize((768, 768), Image.LANCZOS).save(os.path.join(PREVIEW_DIR, "textures.jpg"), quality=82)
    # vegetation density
    v = np.clip(g.forest_dec[::step, ::step] * 4.0, 0, 1)[..., None] * np.array([60, 160, 60]) + np.clip(g.forest_con[::step, ::step] * 4.0, 0, 1)[..., None] * np.array([20, 90, 60]) + np.clip(g.forest_twisted[::step, ::step] * 5.0, 0, 1)[..., None] * np.array([70, 60, 30]) + np.clip(g.forest_dead[::step, ::step] * 5.0, 0, 1)[..., None] * np.array([90, 80, 70])
    v[water] = [30, 60, 100]
    Image.fromarray(np.clip(v, 0, 255).astype(np.uint8)).resize((768, 768), Image.LANCZOS).save(os.path.join(PREVIEW_DIR, "forest.jpg"), quality=82)
    del col, v, tw, tot, water
    gc.collect()


# ----------------------------------------------------------------------------
# Preview images (only for development, written to _tmp_prev/)
# ----------------------------------------------------------------------------

def write_preview(g, name, rgb):
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))
    if max(img.size) > 1024:
        img = img.resize((1024, 1024), Image.LANCZOS)
    img = img.resize((640, 640), Image.LANCZOS)
    img.save(os.path.join(PREVIEW_DIR, name.replace('.png', '.jpg')), quality=82)


def preview_height(g):
    step = max(1, g.h.shape[0] // 2048)
    h = g.h[::step, ::step]
    # hillshade from north-west
    gy, gx = np.gradient(h)
    nz = 1.0 / np.sqrt(gx * gx + gy * gy + 1.0)
    nx = -gx * nz
    ny = -gy * nz
    lx, ly, lz = -0.5, -0.5, 0.7
    shade = np.clip(nx * lx + ny * ly + nz * lz, 0.0, 1.0)
    t = np.clip(h / 380.0, 0.0, 1.0)
    col = np.stack([lerp(40, 250, t) * 0.55, lerp(80, 245, t) * 0.75, lerp(50, 250, t) * 0.65], axis=-1)
    col = col * (0.35 + 0.85 * shade[..., None])
    water = h < SEA_LEVEL
    col[water] = [30, 70, 120]
    write_preview(g, "height.png", col)

    # biome tint preview
    palette = {
        "meadow": (120, 190, 80), "peaks": (220, 220, 230), "taiga": (40, 110, 70), "valley": (110, 160, 60),
        "coast": (230, 210, 140), "mire": (90, 90, 40), "plateau": (190, 150, 90), "canyon": (200, 110, 60), "elder": (30, 80, 30),
    }
    bc = np.zeros(h.shape + (3,), dtype=np.float32)
    for k, c in palette.items():
        bc += g.biome_w[k][::step, ::step][..., None] * np.array(c, dtype=np.float32)
    bc *= (0.4 + 0.8 * shade[..., None])
    bc[g.sea_factor[::step, ::step] > 0.5] = [30, 70, 120]
    bc[g.swamp[::step, ::step] > 0.5] = bc[g.swamp[::step, ::step] > 0.5] * 0.5 + np.array([70, 80, 40]) * 0.5
    write_preview(g, "biomes.png", bc)
    del col, bc, shade, nx, ny, nz, gx, gy, t, water
    gc.collect()


# ----------------------------------------------------------------------------
# main
# ----------------------------------------------------------------------------


if __name__ == "__main__":
    main()
