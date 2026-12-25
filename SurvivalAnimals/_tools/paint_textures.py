"""Paint the albedo atlases for the SurvivalAnimals test batch.

Each animal gets one 512x512 atlas with a 4x4 grid of painted cells (128 px each).
Every cell is a colour swatch with painted brush strokes, blotches and (for some)
feather, bristle or antler patterns. Mesh parts map their UVs into one cell.

Run from the project root:  python SurvivalAnimals/_tools/paint_textures.py
Nothing outside SurvivalAnimals/ is written.
"""
import os
import glob
import json
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = "SurvivalAnimals"
CELL = 128
COLS = 4
ROWS = 4
ATLAS = CELL * COLS
SS = 2  # supersampling inside one cell

# ---------------------------------------------------------------- cell tables
# (name, base colour, style, pattern)
DEER_CELLS = [
    ("coat",      (134, 96, 68),   "fur",   None),
    ("coat_dark", (98, 68, 48),    "fur",   None),
    ("belly",     (212, 190, 154), "fur",   None),
    ("mane",      (88, 58, 38),    "fur",   None),
    ("hoof",      (40, 32, 28),    "skin",  None),
    ("antler",    (178, 154, 110), "flat",  "grooves"),
    ("nose",      (38, 30, 28),    "skin",  None),
    ("eye",       (16, 12, 10),    "skin",  None),
    ("ear_in",    (198, 154, 126), "fur",   None),
    ("leg",       (76, 50, 34),    "fur",   None),
    ("rump",      (228, 212, 182), "fur",   None),
    ("ear_out",   (124, 88, 60),   "fur",   None),
]

BOAR_CELLS = [
    ("coat",     (98, 80, 62),    "bristle", None),
    ("mane",     (124, 102, 76),  "bristle", "streaks"),
    ("belly",    (130, 112, 94),  "bristle", None),
    ("snout",    (158, 128, 116), "skin",    None),
    ("hoof",     (30, 26, 24),    "skin",    None),
    ("tusk",     (226, 212, 176), "flat",    None),
    ("nose",     (42, 32, 30),    "skin",    None),
    ("eye",      (14, 10, 8),     "skin",    None),
    ("ear_in",   (152, 112, 100), "skin",    None),
    ("leg",      (78, 62, 50),    "bristle", None),
    ("tail",     (82, 66, 52),    "bristle", None),
    ("hump",     (82, 64, 50),    "bristle", None),
    ("ear_out",  (90, 72, 58),    "bristle", None),
]

HAWK_CELLS = [
    ("back",       (128, 86, 52),   "feather", None),
    ("wing",       (108, 74, 48),   "feather", None),
    ("chest",      (218, 196, 158), "feather", "streaks"),
    ("head",       (94, 62, 38),    "feather", None),
    ("beak",       (216, 162, 62),  "skin",    None),
    ("beak_tip",   (48, 38, 30),    "skin",    None),
    ("talon",      (224, 178, 66),  "skin",    None),
    ("eye",        (20, 14, 10),    "skin",    None),
    ("tail_rufous", (170, 100, 54), "feather", None),
    ("tail_band",  (58, 40, 28),    "feather", None),
    ("wing_tip",   (70, 48, 32),    "feather", None),
    ("cere",       (228, 180, 70),  "skin",    None),
    ("eye_ring",   (222, 190, 90),  "skin",    None),
    ("belly",      (198, 174, 136), "feather", "streaks"),
]

ANIMALS = {
    "deer": ("Forest", DEER_CELLS),
    "boar": ("Forest", BOAR_CELLS),
    "hawk": ("Meadow", HAWK_CELLS),
}

STROKES = {"fur": 220, "bristle": 330, "feather": 170, "flat": 70, "skin": 60,
           "reptile": 190, "shell": 110}


def load_specs():
    """Read every biome spec file and return [(animal_id, biome, cells), ...]."""
    out = []
    for path in sorted(glob.glob(os.path.join(ROOT, "_tools", "specs", "*.json"))):
        with open(path, "r", encoding="utf-8") as fh:
            data = json.load(fh)
        biome = data.get("biome", "Forest")
        for a in data.get("animals", []):
            cells = []
            for c in a["cells"]:
                pat = c[3] if len(c) > 3 else None
                cells.append((c[0], tuple(c[1]), c[2], pat))
            out.append((a["id"], biome, cells))
    return out


def paint_cell(spec, seed):
    name, color, style, pattern = spec
    rng = random.Random(seed)
    nprng = np.random.default_rng(seed)
    S = CELL * SS
    base = np.array(color, dtype=np.float32) / 255.0

    # soft low frequency blotches
    small = rng.randint(3, 5)
    low = nprng.random((small, small)).astype(np.float32)
    low = np.asarray(Image.fromarray((low * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC),
                     dtype=np.float32) / 255.0 - 0.5
    # mid frequency mottling
    med = nprng.random((14, 14)).astype(np.float32)
    med = np.asarray(Image.fromarray((med * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC),
                     dtype=np.float32) / 255.0 - 0.5
    lum = 1.0 + low * 0.24 + med * 0.12
    grad = np.linspace(1.07, 0.93, S, dtype=np.float32)[:, None]
    rgb = np.clip(base[None, None, :] * (lum * grad)[:, :, None], 0.0, 1.0)
    im = Image.fromarray((rgb * 255).astype(np.uint8), "RGB").convert("RGBA")

    # brush strokes on a blurred layer
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(STROKES[style]):
        x0, y0 = rng.uniform(0, S), rng.uniform(0, S)
        if style == "bristle":
            ang = math.pi / 2 + rng.gauss(0, 0.10)
            ln = rng.uniform(16, 46)
        elif style == "fur":
            ang = math.pi / 2 + rng.gauss(0, 0.35)
            ln = rng.uniform(8, 24)
        elif style == "feather":
            ang = rng.choice([0.0, math.pi / 2]) + rng.gauss(0, 0.28)
            ln = rng.uniform(7, 17)
        else:
            ang = rng.uniform(0, math.pi)
            ln = rng.uniform(6, 18)
        ln *= SS
        f = 1.0 + rng.gauss(0, 0.11)
        col = tuple(int(max(0, min(255, c * 255 * f))) for c in base)
        a = int(rng.uniform(45, 125))
        pts = [(x0, y0)]
        for _k in range(3):
            pts.append((pts[-1][0] + math.cos(ang) * ln / 3 + rng.gauss(0, 1.0 * SS),
                        pts[-1][1] + math.sin(ang) * ln / 3 + rng.gauss(0, 1.0 * SS)))
        d.line(pts, fill=col + (a,), width=int(rng.uniform(2, 6) * SS), joint="curve")
    layer = layer.filter(ImageFilter.GaussianBlur(0.8 * SS))
    im = Image.alpha_composite(im, layer)

    # patterns
    d = ImageDraw.Draw(im)
    dark = tuple(int(c * 0.55) for c in base)
    if pattern == "barring":
        step = 22 * SS
        for k in range(-S, S * 2, step):
            d.line([(k, 0), (k + S, S)], fill=dark + (70,), width=4 * SS)
            d.line([(k + 5 * SS, 0), (k + 5 * SS + S, S)], fill=dark + (40,), width=2 * SS)
    elif pattern == "streaks":
        for _ in range(26):
            x = rng.uniform(0, S)
            y = rng.uniform(0, S * 0.9)
            ln = rng.uniform(8, 20) * SS
            d.line([(x, y), (x + rng.gauss(0, 1.5 * SS), y + ln)], fill=dark + (110,), width=int(rng.uniform(2, 4) * SS))
    elif pattern == "grooves":
        for k in range(0, S, 9 * SS):
            x = k + rng.gauss(0, 1.0 * SS)
            d.line([(x, -5), (x + rng.gauss(0, 2 * SS), S + 5)], fill=dark + (70,), width=2 * SS)

    out = im.convert("RGB").resize((CELL, CELL), Image.LANCZOS)
    return out


def build_atlas(cells, seed):
    atlas = Image.new("RGB", (ATLAS, ATLAS), (128, 128, 128))
    for i, spec in enumerate(cells):
        if i >= COLS * ROWS:
            break
        cell = paint_cell(spec, seed + i * 17)
        cx = (i % COLS) * CELL
        cy = (i // COLS) * CELL
        atlas.paste(cell, (cx, cy))
    return atlas


def main():
    jobs = dict(ANIMALS)
    for animal, biome, cells in load_specs():
        jobs[animal] = (biome, cells)
    for animal, (biome, cells) in jobs.items():
        folder = os.path.join(ROOT, biome, "Textures")
        os.makedirs(folder, exist_ok=True)
        atlas = build_atlas(cells, 1000 + sum(ord(c) for c in animal))
        out = os.path.join(folder, "%s_albedo.png" % animal)
        atlas.save(out)
        print("wrote", out, atlas.size, "cells:", len(cells))
        # a small zoomed preview for review
        prev_dir = os.path.join(ROOT, "Previews")
        os.makedirs(prev_dir, exist_ok=True)
        atlas.resize((1024, 1024), Image.NEAREST).save(os.path.join(prev_dir, "%s_atlas.png" % animal))


if __name__ == "__main__":
    main()
