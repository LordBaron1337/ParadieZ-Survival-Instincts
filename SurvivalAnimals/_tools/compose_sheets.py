"""Compose preview contact sheets for the SurvivalAnimals test batch.

Reads the rendered frames in _tmp_animals/frames and the view shots in
SurvivalAnimals/Previews, and writes labeled JPEG sheets to SurvivalAnimals/Previews:
  <animal>_views.jpg       front / three-quarter / side
  <animal>_animations.jpg  one row per animation, 6 frames each
  test_batch_icons.jpg     the three 512x512 icons on a neutral card
Also writes downscaled review copies to _tmp_animals/review_*.jpg.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = "SurvivalAnimals"
FRAMES = "_tmp_animals/frames"
REVIEW = "_tmp_animals"
ANIMALS = [("deer", "Forest", "Deer"), ("boar", "Forest", "Wild Boar"), ("hawk", "Meadow", "Hawk")]
BG = (24, 22, 20)
FG = (238, 226, 206)
ACCENT = (232, 168, 96)


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:
        return ImageFont.load_default()


F_TITLE = font(30)
F_LABEL = font(22)


def load_anims(kind, biome):
    with open(os.path.join(ROOT, biome, "Data", kind + ".json"), encoding="utf-8") as f:
        return json.load(f)


def compose_views(kind, name):
    tiles = []
    for v in ["front", "three_quarter", "side"]:
        p = os.path.join(ROOT, "Previews", "%s_view_%s.png" % (kind, v))
        if not os.path.exists(p):
            p = os.path.join(ROOT, "Previews", "%s_view_%s.jpg" % (kind, v))
        if os.path.exists(p):
            tiles.append(Image.open(p).convert("RGB").resize((640, 360), Image.LANCZOS))
    if not tiles:
        return
    w = 640 * len(tiles)
    sheet = Image.new("RGB", (w, 360 + 44), BG)
    d = ImageDraw.Draw(sheet)
    d.text((16, 8), "%s - model views (LOD0)" % name, fill=FG, font=F_TITLE)
    for i, t in enumerate(tiles):
        sheet.paste(t, (i * 640, 44))
    sheet.save(os.path.join(ROOT, "Previews", "%s_views.jpg" % kind), quality=88)
    sheet.resize((1280, int(sheet.height * 1280 / sheet.width)), Image.LANCZOS).save(
        os.path.join(REVIEW, "review_%s_views.jpg" % kind), quality=85)


def compose_anims(kind, biome, name):
    data = load_anims(kind, biome)
    anims = data.get("animations", [])
    order = ["idle", "walk", "run", "flee", "eat", "sleep", "attack", "take_damage", "death", "fly", "glide"]
    anims = [a for a in order if a in anims] + [a for a in anims if a not in order]
    cw, ch, head = 320, 180, 34
    cols = 6
    sheet = Image.new("RGB", (cw * cols, head + len(anims) * (ch + head)), BG)
    d = ImageDraw.Draw(sheet)
    d.text((16, 4), "%s - animations (6 frames each)" % name, fill=ACCENT, font=F_TITLE)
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


def compose_icons():
    cell = 512
    sheet = Image.new("RGB", (cell * 3, cell + 44), (48, 44, 40))
    d = ImageDraw.Draw(sheet)
    d.text((16, 8), "Test batch icons 512x512 RGBA (shown on a card)", fill=FG, font=F_TITLE)
    for i, (kind, biome, _n) in enumerate(ANIMALS):
        p = os.path.join(ROOT, biome, "Icons", "icon_%s.png" % kind)
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert("RGBA")
        # checker background so transparency is visible
        card = Image.new("RGB", (cell, cell), (70, 66, 60))
        cd = ImageDraw.Draw(card)
        for yy in range(0, cell, 32):
            for xx in range(0, cell, 32):
                if (xx // 32 + yy // 32) % 2 == 0:
                    cd.rectangle((xx, yy, xx + 31, yy + 31), fill=(84, 80, 72))
        card.paste(im, (0, 0), im)
        sheet.paste(card, (i * cell, 44))
    sheet.save(os.path.join(ROOT, "Previews", "test_batch_icons.jpg"), quality=88)
    sheet.resize((1200, int(sheet.height * 1200 / sheet.width)), Image.LANCZOS).save(
        os.path.join(REVIEW, "review_icons.jpg"), quality=85)


def main():
    os.makedirs(REVIEW, exist_ok=True)
    for kind, biome, name in ANIMALS:
        compose_views(kind, name)
        compose_anims(kind, biome, name)
    compose_icons()
    print("sheets done")


if __name__ == "__main__":
    main()
