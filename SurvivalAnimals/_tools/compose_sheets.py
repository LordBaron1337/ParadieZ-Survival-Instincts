"""Compose preview contact sheets for every SurvivalAnimals animal.

Reads the rendered frames in _tmp_animals/frames and the view shots in
SurvivalAnimals/Previews, and writes labeled JPEG sheets to SurvivalAnimals/Previews:
  <animal>_views.jpg       front / three-quarter / side
  <animal>_animations.jpg  one row per animation, 4 frames each
  icons_<Biome>.jpg        the 512x512 icons on a checker card
Also writes downscaled review copies to _tmp_animals/review_*.jpg.
"""
import glob
import json
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = "SurvivalAnimals"
FRAMES = "_tmp_animals/frames"
REVIEW = "_tmp_animals"
NFRAMES = 4
BG = (24, 22, 20)
FG = (238, 226, 206)
ACCENT = (232, 168, 96)
BIOMES = ["Forest", "Meadow", "Mountains", "Snow", "Red_Canyon", "Swamp", "Water"]


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


F_TITLE = font(30)
F_LABEL = font(22)


def animals():
    out = []
    for biome in BIOMES:
        for p in sorted(glob.glob(os.path.join(ROOT, biome, "Data", "*.json"))):
            kind = os.path.splitext(os.path.basename(p))[0]
            with open(p, encoding="utf-8") as f:
                data = json.load(f)
            out.append((kind, biome, data.get("name", kind), data.get("animations", [])))
    return out


def compose_views(kind, name):
    tiles = []
    for v in ["front", "three_quarter", "side"]:
        p = os.path.join(ROOT, "Previews", "%s_view_%s.jpg" % (kind, v))
        if not os.path.exists(p):
            p = os.path.join(ROOT, "Previews", "%s_view_%s.png" % (kind, v))
        if os.path.exists(p):
            tiles.append(Image.open(p).convert("RGB").resize((640, 360), Image.LANCZOS))
    if not tiles:
        return False
    w = 640 * len(tiles)
    sheet = Image.new("RGB", (w, 360 + 44), BG)
    d = ImageDraw.Draw(sheet)
    d.text((16, 8), "%s - model views (LOD0)" % name, fill=FG, font=F_TITLE)
    for i, t in enumerate(tiles):
        sheet.paste(t, (i * 640, 44))
    sheet.save(os.path.join(ROOT, "Previews", "%s_views.jpg" % kind), quality=88)
    sheet.resize((1280, int(sheet.height * 1280 / sheet.width)), Image.LANCZOS).save(
        os.path.join(REVIEW, "review_%s_views.jpg" % kind), quality=85)
    return True


def compose_anims(kind, name, anims):
    order = ["idle", "walk", "run", "flee", "eat", "sleep", "attack", "take_damage", "death", "glide", "fly"]
    anims = [a for a in order if a in anims] + [a for a in anims if a not in order]
    missing = [a for a in anims if not os.path.exists(os.path.join(FRAMES, "%s_%s_0.png" % (kind, a)))]
    anims = [a for a in anims if a not in missing]
    if not anims:
        return False
    cw, ch, head = 320, 180, 34
    cols = NFRAMES
    sheet = Image.new("RGB", (cw * cols, head + len(anims) * (ch + head)), BG)
    d = ImageDraw.Draw(sheet)
    d.text((16, 4), "%s - animations (%d frames each)" % (name, cols), fill=ACCENT, font=F_TITLE)
    y = head
    for an in anims:
        d.rectangle((0, y, cw * cols, y + head), fill=(38, 34, 30))
        d.text((12, y + 4), an, fill=FG, font=F_LABEL)
        for i in range(cols):
            p = os.path.join(FRAMES, "%s_%s_%d.png" % (kind, an, i))
            if os.path.exists(p):
                im = Image.open(p).convert("RGB").resize((cw, ch), Image.LANCZOS)
                sheet.paste(im, (i * cw, y + head))
        y += head + ch
    sheet.save(os.path.join(ROOT, "Previews", "%s_animations.jpg" % kind), quality=86)
    rw = 1200
    sheet.resize((rw, int(sheet.height * rw / sheet.width)), Image.LANCZOS).save(
        os.path.join(REVIEW, "review_%s_anims.jpg" % kind), quality=84)
    return True


def checker(cell):
    card = Image.new("RGB", (cell, cell), (70, 66, 60))
    cd = ImageDraw.Draw(card)
    step = 32
    for yy in range(0, cell, step):
        for xx in range(0, cell, step):
            if (xx // step + yy // step) % 2 == 0:
                cd.rectangle((xx, yy, xx + step - 1, yy + step - 1), fill=(84, 80, 72))
    return card


def compose_icons(entries):
    per_biome = {}
    for kind, biome, _name, _a in entries:
        per_biome.setdefault(biome, []).append(kind)
    cell = 256
    all_tiles = []
    for biome in BIOMES:
        kinds = per_biome.get(biome, [])
        if not kinds:
            continue
        cols = min(4, len(kinds))
        rows = (len(kinds) + cols - 1) // cols
        sheet = Image.new("RGB", (cell * cols, 44 + (cell + 30) * rows), (48, 44, 40))
        d = ImageDraw.Draw(sheet)
        d.text((16, 8), "%s icons 512x512 RGBA (on a checker card)" % biome, fill=FG, font=F_TITLE)
        for i, kind in enumerate(kinds):
            p = os.path.join(ROOT, biome, "Icons", "icon_%s.png" % kind)
            if not os.path.exists(p):
                continue
            im = Image.open(p).convert("RGBA").resize((cell, cell), Image.LANCZOS)
            card = checker(cell)
            card.paste(im, (0, 0), im)
            x = (i % cols) * cell
            y = 44 + (i // cols) * (cell + 30)
            sheet.paste(card, (x, y))
            d.text((x + 8, y + cell + 2), kind, fill=FG, font=F_LABEL)
            all_tiles.append(im)
        sheet.save(os.path.join(ROOT, "Previews", "icons_%s.jpg" % biome), quality=88)
        sheet.resize((1200, int(sheet.height * 1200 / sheet.width)), Image.LANCZOS).save(
            os.path.join(REVIEW, "review_icons_%s.jpg" % biome), quality=85)


def main():
    os.makedirs(REVIEW, exist_ok=True)
    entries = animals()
    ok = 0
    for kind, _biome, name, anims in entries:
        if compose_views(kind, name):
            ok += 1
        compose_anims(kind, name, anims)
    compose_icons(entries)
    print("sheets done for", ok, "of", len(entries), "animals")


if __name__ == "__main__":
    main()
